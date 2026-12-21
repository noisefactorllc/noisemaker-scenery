#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float approach;
uniform float altitude;
uniform float heat;
uniform float glaze;
uniform float focus;
uniform float motes;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D clayTex;
uniform highp sampler2D hillsTex;
uniform highp sampler2D bedTex;
uniform highp sampler2D blockTex;
uniform highp sampler2D ceilingTex;
uniform highp sampler2D flameTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float turnTime() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
float gradeY(float z) { return 0.117*z; }
vec3 camera() {
    float t = turnTime();
    float z = -0.041+0.79*(approach-0.5)+0.071*sin(2.0*t);
    return vec3(0.503+0.399*(travel-0.5),1.213+0.371*(altitude-0.5)+gradeY(z),z);
}

vec3 viewRay(vec2 uv) {
    float t = turnTime();
    float narrow = 1.0-smoothstep(0.69,1.41,resolution.x/resolution.y);
    vec2 lens = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.397);
    vec2 yz = turn(vec2(lens.y,1.076-0.427*narrow),-0.087+0.013*cos(2.0*t));
    vec2 xz = turn(vec2(lens.x,yz.y),0.163+0.031*sin(t)+0.022*narrow);
    return normalize(vec3(xz.x,yz.x,max(0.003,xz.y)));
}

float kilnID(float z) { return clamp(floor((z-3.481)/3.371+0.5),0.0,4.0); }
vec3 mouth(float k) {
    float z = 3.481+3.371*k;
    return vec3(-1.761,gradeY(z)+1.113,z);
}
vec3 flameTint() { return vec3(1.0,0.211,0.017); }
float glow(float k) {
    float t = turnTime();
    float f = 0.131*sin(t*8.0+k*2.71)+0.071*cos(t*13.0-k*1.71)+0.037*sin(t*19.0+k*9.17);
    return (0.51+1.19*heat+f)*(0.701+0.19*cos(3.511*k)+0.121*bell(k*9.1));
}

vec4 clayAt(vec2 p) {
    vec2 q = abs(fract(p/9.0)*2.0-vec2(1.0))*958.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(clayTex,i,0),texelFetch(clayTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(clayTex,i+ivec2(0,1),0),texelFetch(clayTex,i+ivec2(1,1),0),f.x),f.y);
}
vec4 flameAt(vec2 p) {
    vec2 q = clamp(p*252.0+vec2(255.5,0.5),vec2(0.0),vec2(510.999,494.999));
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(flameTex,i,0),texelFetch(flameTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(flameTex,i+ivec2(0,1),0),texelFetch(flameTex,i+ivec2(1,1),0),f.x),f.y);
}
float sideOf(float x) { return 2.0*step(0.0,x)-1.0; }
float reciprocal(float x) { return sideOf(x)/max(0.00000001,abs(x)); }
vec3 inverseRay(vec3 d) {
    return (2.0*step(vec3(0.0),d)-vec3(1.0))/max(abs(d),vec3(0.00000001));
}
float fireSpread(float z, float k) {
    float offset = z-mouth(k).z;
    if (k==0.0 && offset<0.0) { return 1.0; }
    if (k==4.0 && offset>0.0) { return 1.0; }
    return 1.0-smoothstep(1.171,1.6855,abs(offset));
}
vec3 flameLight(vec3 p, vec3 n, vec3 ray, vec3 albedo, float wet) {
    float k = kilnID(p.z);
    vec3 source = mouth(k);
    vec3 delta = source-p;
    float dist = dot(delta,delta);
    vec3 lightDir = delta*inversesqrt(max(dist,0.00001));
    vec3 r = reflect(ray,n);
    float align = sat(dot(lightDir,r));
    float spread = fireSpread(p.z,k);
    float power = glow(k)*0.917*spread/(0.79+dist);
    vec3 sky = vec3(0.481,0.521,0.617)*(0.31+0.61*sat(0.47+0.53*n.y));
    float ambient = 0.871+0.219*smoothstep(0.13,1.71,1.591-p.x);
    vec3 c = albedo*sky*ambient;
    c += flameTint()*power*(albedo*(0.431+1.31*sat(dot(n,lightDir)))+vec3(wet*pow(align,17.0)*1.71));
    c += vec3(0.211,0.237,0.279)*ambient*wet*pow(sat(dot(r,normalize(vec3(0.041,0.491,1.0)))),11.71);
    return c;
}

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = inverseRay(ray);
    for (int g = 0; g < 20; g++) {
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 t0g = (lo.xyz-eye)*inv;
        vec3 t1g = (hi.xyz-eye)*inv;
        vec3 entry = min(t0g,t1g);
        vec3 exitT = max(t0g,t1g);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 rel = eye-texelFetch(poseTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(poseTex,ivec2(1,i),0);
            vec4 v = texelFetch(poseTex,ivec2(2,i),0);
            vec4 w = texelFetch(poseTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 extent = vec3(u.w,v.w,w.w);
            vec3 invLocal = inverseRay(d);
            vec3 c0 = (-extent-o)*invLocal;
            vec3 c1 = (extent-o)*invLocal;
            vec3 a = min(c0,c1);
            vec3 b = max(c0,c1);
            float nearT = max(a.x,max(a.y,a.z));
            float farT = min(b.x,min(b.y,b.z));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}

vec4 hearth(vec3 eye, vec3 ray, float start, float stopT, vec3 back, float id) {
    float depth = stopT;
    vec3 c = back;
    float t = turnTime();
    for (int j = 0; j < 8; j++) {
        float k = float(j);
        float u = float(j % 3) - 1.0;
        float row = floor(k / 3.0);
        vec3 base = vec3(-0.831 + 0.201 * u, -0.811 + 0.207 * row, 0.071 * sin(3.71 * k));
        vec3 dir = normalize(vec3(0.181 * cos(k * 9.11), 0.167 * sin(k * 4.931) - 0.311, 1.0));
        if (row == 1.0) {
            base = vec3(-0.817, -0.609 + 0.057 * u, 0.237 * u);
            dir = normalize(vec3(1.0, -0.119 + 0.211 * cos(4.71 * k), 0.171 * u));
        }
        vec3 o = eye - base;
        float rad = 0.101 + 0.017 * sin(1.731 * k);
        float len = 0.367 + 0.071 * cos(11.71 * k);
        if (row==1.0) { len = 0.289+0.041*u; }
        float side = dot(o, dir);
        float slope = dot(ray, dir);
        vec3 v = ray - dir * slope;
        vec3 a = o - dir * side;
        float A = max(dot(v, v), 0.000001);
        float B = dot(v, a);
        float h = B * B - A * (dot(a, a) - rad * rad);
        if (h < 0.0) { continue; }
        float root = sqrt(h);
        float inv = mix(-1.0, 1.0, step(0.0, slope)) / max(abs(slope), 0.000001);
        float cap = -side * inv - abs(inv) * len;
        float s = max(cap, (-B - root) / A);
        if (s >= depth || s < start || s > min((-B + root) / A, -side * inv + abs(inv) * len)) { continue; }
        depth = s;
        vec3 n = normalize(a + v * s + vec3(0.000001));
        if (cap >= s) { n = -mix(-1.0, 1.0, step(0.0, slope)) * dir; }
        vec3 p = eye + ray * s;
        // Alligator-charred deep black bark cracked by glowing incandescent ember grids.
        float along = dot(p-base,dir);
        vec3 lateral = normalize(cross(dir,vec3(0.0,1.0,0.0)));
        vec3 up = cross(lateral,dir);
        float nx = dot(lateral,n);
        float ny = dot(up,n);
        float around = atan(ny,sideOf(nx)*max(abs(nx),0.000001));
        vec2 bark = vec2(along*17.71+0.117*sin(around*3.0+4.11*along),around*1.90985932);
        vec4 coal = clayAt(vec2(along * 1.45, p.y * 1.8 + 0.65 * p.z));
        vec4 crackTex = clayAt(vec2(along * 5.2, p.y * 6.4 + p.z * 3.1));
        float gridCrack = smoothstep(0.62, 0.86, coal.w) * (0.45 + 0.55 * smoothstep(0.35, 0.78, crackTex.y));
        vec2 seam = abs(fract(bark+vec2(0.917*coal.y+0.311*crackTex.w+0.49*crackTex.y,0.671*crackTex.x+0.69*coal.x))-vec2(0.5));
        float fault = smoothstep(0.347,0.491,max(seam.x,seam.y)+0.217*(coal.y-0.51)+0.149*crackTex.w);
        float charcoal = 0.033+0.961*pow(sat(1.0-1.571*max(seam.x,seam.y)),0.47);
        float end = sat(abs(dot(dir,n)));
        float radial = length(a+v*s)/rad;
        float rings = sin(radial*39.71+coal.x*11.19+crackTex.z*4.71);
        float tips = smoothstep(0.71,0.98,rings)*0.11+0.371*gridCrack+0.371*crackTex.w*coal.z+0.131*radial*radial*crackTex.z;
        gridCrack = mix((1.0-0.971*fault)*(0.11*gridCrack+charcoal),tips,end);
        float heatZone = smoothstep(0.17,0.83,0.71*coal.y+0.19*coal.x+0.29*crackTex.y);
        gridCrack *= (0.079+0.921*heatZone)*(0.177+0.719*crackTex.z+0.29*coal.x);
        float underGlow = (1.0 - smoothstep(-0.55, 0.18, n.y)) * 0.65;
        float emberPulse = 0.71 + 0.18 * sin(t * 6.0 + k * 2.3 + along * 8.0);
        float rim = pow(sat(1.0 + dot(ray, n)), 3.2);
        vec3 charredWood = vec3(0.011,0.008,0.006)*(0.4+0.8*coal.z);
        float ashCover = smoothstep(0.371,0.711,coal.x+0.111*crackTex.z-0.071*coal.z);
        charredWood += vec3(0.391,0.219,0.153)*ashCover*sat(n.y+0.291)*(1.0-fault)*crackTex.z;
        vec3 emberRed = vec3(2.45, 0.24, 0.012);
        vec3 emberGold = vec3(4.31, 1.013, 0.079);
        vec3 emberCol = mix(emberRed, emberGold, smoothstep(0.55, 0.94, gridCrack + underGlow * 0.45));
        c = charredWood + emberCol * (gridCrack * 1.311 + underGlow * 0.091 + rim * 0.119) * emberPulse * glow(id);
    }
    float stepT = min(2.81,max(0.0,depth-start))/23.0;
    vec3 sum = vec3(0.0);
    float tau = 1.0;
    for (int j = 0; j<23; j++) {
        vec3 q = eye+ray*(start+(float(j)+0.5)*stepT);
        float y = q.y+0.917;
        float a = q.x+0.751;
        float shear = 0.051*sin(3.0*t+id+3.31*y);
        float u = 0.61*q.z+0.871*a+shear;
        vec4 fire = flameAt(vec2(u,y));
        float side = clayAt(vec2(1.37*q.x+0.47*q.z+id,0.91*y-9.0*fract(time))).y;
        float plume = fire.x-5.71*sq(a+0.097)+0.41*(side-0.491);
        float shell = bell((plume-0.079)*27.71)+fire.z*bell(4.1*a);
        float core = smoothstep(0.07,0.81,plume);
        float density = smoothstep(0.0,0.33,y-0.211)+0.217;
        if (depth<stopT) { density *= 0.033; }
        density *= fire.w*(smoothstep(-0.077,0.31,plume)*0.73+0.71*shell);
        vec3 hue = mix(vec3(2.517,0.191,0.003),vec3(7.731,2.41,0.031),core);
        hue += vec3(7.711,2.711,0.079)*shell+vec3(3.791,3.11,0.561)*sq(core);
        float opacity = 1.0-exp(-stepT*(5.71+6.71*heat)*density);
        sum += hue*opacity*tau;
        tau *= 1.0-opacity;
    }
    return vec4(c*tau+sum*glow(id)*0.87,depth);
}
vec3 brick(vec3 p, vec3 n, vec3 ray, vec2 uv, vec2 pattern, float age) {
    vec4 m = clayAt(uv * 0.771);
    vec4 s = clayAt(uv * 3.11);
    vec2 t = pattern;
    t.x += 0.491 * floor(t.y);
    vec2 cellId = floor(t);
    vec2 edge = abs(fract(t) - vec2(0.5));
    float joint = 0.5 - max(edge.x, edge.y);
    float seed = hashCell(cellId);
    // Softer natural hand-laid mortar crevices.
    float erosion = smoothstep(0.008, 0.068, joint + 0.16 * (s.y - 0.51) + 0.045 * (m.z - 0.5));
    float cool = sat(m.x * 1.55 - 0.36 + 0.12 * seed);
    vec3 kilnBrick = mix(vec3(0.24, 0.072, 0.028), vec3(0.38, 0.21, 0.125), seed);
    kilnBrick = mix(kilnBrick, vec3(0.048, 0.038, 0.034), sat(0.72 * cool + age));
    kilnBrick *= (0.58 + 0.68 * s.z) * (0.48 + 0.78 * s.y);
    // Subtle dark-green damp kiln moss tucked along cool mortar seams.
    vec3 mortarMoss = mix(vec3(0.065, 0.055, 0.044), vec3(0.036, 0.072, 0.018), smoothstep(0.45, 0.80, m.x));
    vec3 base = mix(mortarMoss, kilnBrick, 0.32 + 0.68 * erosion);
    base += vec3(0.26, 0.25, 0.20) * smoothstep(0.72, 0.85, m.y + 0.12 * s.z);
    vec3 tRef = vec3(0.0, 1.0, 0.0);
    if (abs(n.y) > 0.8) { tRef = vec3(1.0, 0.0, 0.0); }
    vec3 tangent = normalize(cross(n, tRef));
    vec3 b = cross(n, tangent);
    vec3 g = normalize(n + (s.y - 0.5) * tangent * 0.68 + (s.x - 0.5) * b * 0.74 + (0.90 - erosion) * tangent * 0.36);
    float wet = sat(m.x + 0.34 * s.y - 0.36);
    return flameLight(p, g, ray, base, wet) * (0.46 + 0.54 * erosion);
}

float bend(float z) {
    float front = -0.331+0.317*sin(0.67*z+0.71)+0.191*sin(z*1.031);
    float farLane = -0.219+0.791*sin(z*0.671)+0.39*cos(z*0.39-1.0);
    return mix(front,farLane,smoothstep(5.0,11.0,z));
}
vec3 pavingFinish(vec3 p, vec3 n, vec3 ray, vec4 bed) {
    vec4 s = clayAt(p.xz*1.71);
    vec4 m = clayAt(p.xz*0.591);
    vec4 wear = clayAt(vec2(4.71*p.x,3.171*p.z));
    float h = bed.x;
    float seed = bed.y;
    float margin = bed.z;
    float shMask = smoothstep(0.191,0.671,bed.w);
    float age = smoothstep(0.451,1.047,abs(p.x-bend(p.z))+0.31*(m.x-0.57));
    vec3 clay = mix(vec3(0.139,0.041,0.019),vec3(0.397,0.201,0.103),seed);
    clay = mix(clay,vec3(0.077,0.073,0.069),smoothstep(0.61,0.83,s.x+0.51*(m.y-0.39)));
    vec3 stone = mix(vec3(0.061,0.041,0.029),vec3(0.191,0.219,0.021),smoothstep(0.441,0.67,m.x));
    age = max(age,smoothstep(0.381,0.891,p.x+0.281*(m.y-0.5))*(1.0-smoothstep(7.1,16.9,p.z)));
    clay = mix(clay,stone,0.91*age);
    clay *= 0.63+0.93*wear.y;
    clay += vec3(0.31,0.31,0.231)*smoothstep(0.69,0.877,0.619*wear.y+0.39*s.z);
    clay *= (0.317+0.91*s.x+0.391*wear.z)*(0.47+0.53*margin);
    vec3 shCol = mix(vec3(0.061,0.131,0.121),vec3(0.261,0.179,0.093),fract(seed*7.13));
    vec3 g = normalize(n+0.231*(wear.xyz-vec3(0.5)));
    vec3 c = flameLight(p,g,ray,mix(clay,shCol,shMask),0.07);
    float puddle = smoothstep(0.31,0.671,m.y+0.13*s.y-0.171*age-0.137*wear.w);
    vec3 smoothN = normalize(vec3(0.113*(s.y-0.5),1.0,0.071*(s.x-0.5)-0.117));
    vec3 r = reflect(ray,normalize(mix(g,smoothN,puddle*0.93)));
    vec3 wet = vec3(0.193,0.227,0.271)*smoothstep(0.11,0.41,r.y);
    wet *= (0.39+0.71*m.x)*smoothstep(-0.11,0.41,r.z);
    float k = kilnID(p.z);
    vec3 lamp = mouth(k)-p;
    float reflected = sat(dot(normalize(lamp),r));
    float attenuation = fireSpread(p.z,k);
    vec3 lobes = vec3(1.19,0.271,0.011)*glow(k)*attenuation;
    wet += lobes*(0.73*pow(reflected,47.0)+4.31*pow(reflected,173.0));
    if (r.x< -0.11) {
        float flight = (-2.51-p.x)/r.x;
        vec3 landing = p+flight*r;
        float id = kilnID(landing.z);
        vec3 u = landing-mouth(id);
        vec4 fire = flameAt(vec2(u.z,u.y+0.917));
        float slit = smoothstep(-0.913,-0.719,u.y);
        wet += vec3(9.171,2.831,0.31)*glow(id)*fire.y*slit;
    }
    float sheet = smoothstep(0.019,0.037,h+0.007*(wear.y-0.511));
    float pool = (1.0-sheet)*smoothstep(0.117,0.571,n.y)*smoothstep(0.19,0.57,m.x);
    float reflection = pow(sat(1.0+dot(ray,smoothN)),2.0);
    float glimmer = smoothstep(0.43,0.731,0.571*s.y+0.71*wear.z-0.39*wear.w);
    float skyGate = smoothstep(0.21,0.71,r.y+0.271*r.z)*(1.0-smoothstep(0.279,0.513,abs(r.x+0.11)));
    float water = pool*0.73+glimmer*puddle*skyGate;
    wet += vec3(0.231,0.251,0.271)*sq(water)*sq(glimmer)*(0.23+0.81*reflection);
    float shine = sat(puddle+shMask+0.31*s.w);
    c += wet*(1.07*shine+0.31*pool)*(0.07+0.93*margin)*(0.37+0.63*sq(sat(1.0+dot(ray,g))));
    float glint = sq(sat(n.y))*smoothstep(0.55,0.79,0.69*s.y+0.37*wear.z);
    c += vec3(0.117,0.137,0.157)*(0.31+0.91*puddle+0.93*shMask)*glint;
    c += vec3(0.19,0.161,0.137)*wear.w*wear.z*sat(n.y)*shMask;
    float valley = smoothstep(4.1,14.7,p.z);
    float sun = smoothstep(0.17,0.69,0.51*m.x+0.41*s.x+0.29*m.y);
    c += vec3(0.311,0.249,0.167)*valley*sun*sq(sat(n.y));
    c *= 0.591+0.671*sq(m.x)+0.29*wear.y;
    c += vec3(0.137,0.131,0.121)*wear.w*wear.z*sat(n.y)*age;
    c *= 0.211+0.789*margin;
    c *= 0.49+0.51*sat(0.21+0.79*n.y);
    c *= 0.73 + 0.27 * smoothstep(0.017, 0.43, 1.139 - p.x);
    float stack = abs(fract((p.z - 5.147) / 3.371 + 0.5) - 0.5);
    c *= 1.0 - 0.72 * smoothstep(4.61, 5.2, p.z) * (1.0 - smoothstep(0.06, 0.19, stack)) * (1.0 - smoothstep(-1.41, -0.71, p.x));
    c *= 1.0 - 0.74 * bell(length(p.xz - vec2(-1.191, 6.317)) * 3.717);
    c += vec3(0.079,0.091,0.111)*sq(wear.y)*glimmer*sq(sat(n.y));
    float moss = smoothstep(0.41,0.711,0.51*m.x+0.71*s.y+0.13*wear.w-0.231*wear.z);
    c += age*vec3(0.291,0.301,0.031)*moss*sq(wear.y)*sat(n.y+0.19);
    c += vec3(1.03,0.301,0.011)*glow(k)*attenuation*sq(sat(r.y))*bell(2.71*(p.x+1.41))*sat(n.y)*glimmer;
    return c;
}

// A ray crosses a bilinear patch as a quadratic. Keep the entering
// root even when a ray starts in the opposite half of a saddle.
float entering(float a, float b, float c) {
    float det = b*b-4.0*a*c;
    if (det<0.0) { return 131.0; }
    float s = sqrt(det);
    if (b<0.0) { return 2.0*c/max(0.000000001,s-b); }
    if (a< -0.000000001) { return (-b-s)/(2.0*a); }
    return 131.0;
}
float road(vec3 eye, vec3 ray, float limit) {
    vec2 freq = vec2(80.0,48.0);
    vec2 vel = ray.xz*freq;
    vec2 advance = step(vec2(0.0),vel);
    vec2 inv = vec2(1.0)/max(vec2(0.0000001),abs(vel));
    float start = eye.y-gradeY(eye.z);
    float rise = ray.y-0.117*ray.z;
    float desc = 0.121*ray.z-rise;
    if (desc<=0.0) { return limit; }
    float d = max(0.0,(start-0.433-0.121*eye.z)/desc);
    for (int j = 0; j<1984; j++) {
        if (d>=limit) { break; }
        vec2 q = (eye.xz+d*ray.xz)*freq+vec2(192.0,0.0);
        vec2 lo = mix(ceil(q)-vec2(1.0),floor(q),advance);
        if (lo.x<0.0 || lo.x>382.0 || lo.y>=1535.0) { break; }
        if (lo.y<0.0) { d = -eye.z/ray.z+0.00001; continue; }
        ivec2 cell = ivec2(lo);
        vec2 edge = abs((floor(lo/8.0)+advance)*8.0-q)*inv;
        float stepT = min(edge.x,edge.y);
        float y = start+d*rise;
        if (y+min(0.0,rise)*stepT>texelFetch(ceilingTex,cell/8,0).x) {
            d += stepT+0.0000071;
            continue;
        }
        vec4 h = texelFetch(blockTex,cell,0);
        vec2 f = q-lo;
        edge = abs(advance-f)*inv;
        stepT = min(edge.x,edge.y);
        vec2 slope = h.yz-vec2(h.x);
        float twist = h.w-h.z-slope.x;
        float c = y-h.x-dot(slope,f)-twist*f.x*f.y;
        if (c<=0.0) { return d; }
        float b = rise-dot(slope,vel)-twist*dot(f.yx,vel);
        float hit = entering(-twist*vel.x*vel.y,b,c);
        if (hit>=0.0 && hit<=stepT) { return min(limit,d+hit); }
        d += stepT+0.0000071;
    }
    return limit;
}
vec4 paving(vec3 eye, vec3 ray, vec4 hit) {
    float d = road(eye,ray,hit.w);
    if (d>=hit.w) { return hit; }
    vec3 p = eye+ray*d;
    vec2 q = clamp(p.xz*vec2(80.0,48.0)+vec2(192.0,0.0),vec2(0.0),vec2(382.999,1534.999));
    ivec2 ij = ivec2(q);
    vec2 f = fract(q);
    vec4 h = texelFetch(blockTex,ij,0);
    float x = mix(h.x-h.y,h.z-h.w,f.y);
    float z = mix(h.x-h.z,h.y-h.w,f.x);
    vec3 normal = normalize(vec3(80.0*x,1.0,48.0*z-0.117));
    vec4 bed = mix(mix(texelFetch(bedTex,ij,0),texelFetch(bedTex,ij+ivec2(1,0),0),f.x),
                   mix(texelFetch(bedTex,ij+ivec2(0,1),0),texelFetch(bedTex,ij+ivec2(1),0),f.x),f.y);
    return vec4(pavingFinish(p,normal,ray,bed),d);
}
vec4 firebox(vec3 eye, vec3 ray, vec4 hit) {
    if (ray.x> -0.001) { return hit; }
    float depth = (-1.761-eye.x)/ray.x;
    if (depth>hit.w) { return hit; }
    vec3 p = eye+depth*ray;
    if (p.z>18.1) { return hit; }
    float rise = p.y-gradeY(p.z);
    if (rise>2.639) {
        vec2 o = vec2(eye.x+2.794,eye.y-gradeY(eye.z)-2.639);
        vec2 v = vec2(ray.x,ray.y-0.117*ray.z);
        float a = dot(v,v);
        float b = dot(o,v);
        float h = b*b-a*(dot(o,o)-1.033*1.033);
        if (h<0.0) { return hit; }
        depth = (-b-sqrt(h))/a;
        p = eye+depth*ray;
        if (p.z>18.1 || depth>=hit.w) { return hit; }
    }
    float k = kilnID(p.z);
    vec3 q = p-mouth(k);
    vec2 radial = vec2(q.z,max(0.0,q.y));
    float r = length(radial);
    if (r>1.493 || q.y< -0.917) {
        float u = max(p.y-gradeY(p.z)-2.639,0.0);
        vec3 n = normalize(vec3(p.x+2.794,u,-0.117*u));
        vec2 uv = vec2(p.z,p.y-gradeY(p.z)-q.x);
        vec3 c = brick(p,n,ray,uv,uv*vec2(2.75,5.71),0.111);
        vec4 stone = clayAt(uv*1.91);
        vec4 fines = clayAt(uv*5.71);
        float weather = smoothstep(0.461,0.671,0.61*stone.x+0.39*fines.y);
        float dapple = smoothstep(0.417,0.793,stone.y+0.317*(fines.z-0.51));
        c *= 0.341+0.731*stone.z+0.411*weather;
        c += vec3(0.317,0.289,0.231)*weather*dapple*sq(fines.z);
        c += vec3(0.167,0.171,0.031)*smoothstep(0.541,0.781,0.71*clayAt(uv*0.61).x+0.27*stone.y)*dapple;
        c += vec3(0.491,0.397,0.321)*stone.w*sq(fines.y);
        c *= 0.71+0.63*dapple;
        return vec4(c,depth);
    }
    vec3 start = mouth(k);
    vec3 ro = eye-start;
    vec3 n = vec3(1.0,0.0,0.0);
    float reach = depth;
    float enter = depth;
    for (int j = 0; j<5; j++) {
        float layer = float(j);
        float rad = 1.317-0.161*min(layer,3.0);
        float t = (-0.097*layer-ro.x)/ray.x;
        vec3 here = ro+ray*t;
        if (length(vec2(max(here.y,0.0),here.z))>=rad) {
            reach = t;
            n = vec3(1.0,0.0,0.0);
            break;
        }
        float endX = 0.097*(layer+1.0);
        if (j==4) { endX = 1.913; enter = t; }
        reach = (-endX-ro.x)/ray.x;
        vec3 farP = ro+ray*reach;
        if (farP.y< -0.917 || length(vec2(max(farP.y,0.0),farP.z))>rad) {
            float a = dot(ray.yz,ray.yz);
            float b = dot(ro.yz,ray.yz);
            float disc = b*b-a*(dot(ro.yz,ro.yz)-rad*rad);
            float top = (-b+sqrt(max(0.0,disc)))/max(a,0.0000001);
            float side = (sideOf(ray.z)*rad-ro.z)*reciprocal(ray.z);
            float floorT = (-0.917-ro.y)*reciprocal(ray.y);
            if (ray.y<0.0 && floorT>t && floorT<reach) { reach = floorT; n = vec3(0.0,1.0,0.0); }
            if (ro.y+side*ray.y<=0.0 && side>t && side<reach) { reach=side; n=vec3(0.0,0.0,-1.0); }
            if (ro.y+top*ray.y>0.0 && top>t && top<reach) { reach=top; n=normalize(vec3(0.0,-ro.yz-top*ray.yz)); }
            break;
        }
    }
    if (reach>hit.w) { return hit; }
    vec3 wall = ro+reach*ray;
    vec3 wp = eye+ray*reach;
    vec2 axis = vec2(wall.z,max(0.0,wall.y));
    float angle = atan(axis.y,sideOf(axis.x)*max(abs(axis.x),0.000001));
    float radius = length(axis);
    vec2 pattern = vec2(angle*6.37,(radius-0.834)*6.21);
    if (wall.y<0.0) { pattern.x = wall.y*6.311; }
    vec2 patina = vec2(wall.z,wall.y);
    if (n.x<0.71) {
        float arc = angle*0.811;
        if (wall.y<0.0) { arc = wall.y; }
        patina = vec2(wall.x,arc);
        if (n.y>0.97 && wall.y<0.0) { patina.y = wall.z; }
        pattern = patina*vec2(3.911,6.371);
    }
    vec3 c = brick(wp,n,ray,patina,pattern,0.09);
    vec2 grid = pattern+vec2(0.491*floor(pattern.y),0.0);
    vec2 joint = abs(fract(grid)-vec2(0.5));
    vec4 wear = clayAt(1.61*patina);
    float recess = smoothstep(0.373,0.467,max(joint.x,joint.y)+0.51*(wear.x-0.47));
    float ash = smoothstep(0.47,0.81,0.511*wear.y+0.271*wear.x+0.221*wear.z);
    float nearFire = smoothstep(0.271,0.691,-wall.x);
    float face = sat(0.49-0.43*n.z+0.37*n.y);
    float breakage = sat(1.0-0.81*recess+0.14*wear.w);
    float brickLight = hashCell(floor(grid));
    float score = bell(31.71*(joint.y-0.461))*wear.w;
    float state = 0.431+0.411*brickLight+0.319*wear.x;
    float spore = smoothstep(0.711,0.831,0.37*wear.z+0.47*wear.y+0.19*wear.w);
    float rim = smoothstep(0.66,1.0,breakage)*bell(23.71*(radius-1.311));
    c *= (0.29+0.29*nearFire)*(0.31+0.91*wear.z)*breakage;
    c += vec3(0.157,0.129,0.091)*ash*breakage;
    float light = glow(k)*nearFire*face*(0.31+0.691*breakage)*(0.039+0.91*wear.y)*(0.39+0.91*wear.z);
    float spall = smoothstep(0.19,0.83,wear.x+0.47*(wear.y-0.5)+0.27*(wear.z-0.5));
    light *= 0.11+1.531*spall;
    c += vec3(1.357,0.211,0.021)*light*(0.19+0.89*wear.z)*sat(0.67-0.75*wall.y);
    c += vec3(0.21,0.091,0.021)*glow(k)*sq(sat(1.23-radius))*breakage;
    c += flameTint()*(0.017+0.097*sat(-wall.x))*glow(k)*sat(1.19-0.71*radius);
    c *= 0.63+0.71*wear.z;
    c += vec3(0.091,0.073,0.051)*smoothstep(0.391,0.83,ash+0.19*wear.z)*spall;
    c *= state*(0.419+0.891*sq(sat(wear.x+0.113)));
    c += vec3(0.371,0.29,0.231)*spore;
    c += vec3(0.21,0.083,0.037)*(rim+0.417*score)*brickLight;
    c += vec3(0.179,0.041,0.007)*sat(1.0+wall.x)*glow(k)*nearFire;
    float front = sat(1.0+wall.x*2.37);
    vec4 salt = clayAt((patina+0.437*patina.yx)*2.071);
    float crust = smoothstep(0.37,0.831,0.67*salt.y+0.39*wear.y);
    float broken = sat(0.11+0.37*breakage+0.73*crust);
    c += vec3(0.119,0.097,0.083)*sq(salt.z)*broken*front;
    c += vec3(0.151,0.087,0.041)*glow(k)*crust*sat(1.93-radius)*face;
    c += vec3(0.51,0.41,0.31)*wear.w*sq(salt.y)*front;
    c += vec3(0.319,0.061,0.003)*glow(k)*broken*sat(wear.z+0.43*salt.y)*sat(-1.93*wall.x)*sat(1.537-radius);
    c *= 0.777+0.633*crust;
    float edge = clamp((radius-0.834)/0.161,0.0,3.999);
    float proud = smoothstep(0.17,0.491,fract(edge)+0.091*(wear.x-0.5));
    float cavity = 1.0-smoothstep(0.017,0.171,fract(edge)+0.131*(wear.y-0.511));
    float soot = smoothstep(0.371,0.891,wear.x+0.311*(salt.z-0.411));
    float tip = bell(9.71*(fract(edge)-0.871+0.31*(salt.y-0.47)));
    float inset = sat(1.0+2.21*wall.x)*sat(n.x);
    float occ = mix(0.77,0.397+0.47*proud+0.11*soot,inset);
    float fine = smoothstep(0.273,0.819,0.37*wear.x+0.41*salt.y+0.31*wear.z);
    float lost = smoothstep(0.079,0.193,abs(fract(pattern.x+0.051*salt.y)-0.5));
    c *= mix(1.11,0.731+0.39*fine,lost);
    c += vec3(0.261,0.119,0.039)*sat(0.53-0.51*n.y)*spall*sq(1.0-recess)*glow(k);
    c *= occ*(0.41+0.59*breakage)*(1.0-0.53*cavity*front);
    c += vec3(0.207,0.119,0.071)*tip*inset*broken;
    c += vec3(0.371,0.067,0.007)*glow(k)*nearFire*(0.27+0.83*wear.z)*sat(1.27-radius);
    if (wall.x< -0.381) {
        return hearth(ro,ray,max(enter,depth-0.31/ray.x),reach,c,k);
    }
    return vec4(c,reach);
}

vec3 chimney(float id) {
    float z = 12.291+5.17*id;
    return vec3(-2.379+0.191*id,5.631+0.117*z-0.217*id,z);
}
// Integrate the smoke in world space, front to back within each
// column. Each chimney or vent is clipped by the nearest solid.
vec3 ash(vec3 eye, vec3 ray, vec3 bg, float stopT) {
    if (ray.y<0.043 || ray.x>0.41) { return bg; }
    vec3 color = bg;
    float t = turnTime();
    for (int i = 0; i<5; i++) {
        float k = float(i);
        vec3 origin = chimney(1.0-k);
        float width = 0.29;
        if (i>=2) {
            float z = 11.741-3.371*(k-2.0);
            origin = vec3(-1.781,gradeY(z)+2.577,z);
            width = 0.117;
        }
        float middle = (origin.z-eye.z)/ray.z;
        float rise = eye.y+ray.y*middle-origin.y;
        if (rise< -1.37 || middle>stopT+2.61) { continue; }
        float spread = width+max(0.0,rise)*0.431;
        float off = eye.x+ray.x*middle-origin.x-0.637*rise;
        if (abs(off)>4.91*spread+1.31) { continue; }
        vec3 sum = vec3(0.0);
        float tr = 1.0;
        float path = min(2.61,2.73*spread+0.47);
        float stride = path*0.125;
        for (int j = 0; j<16; j++) {
            float d = middle-path+stride*(float(j)+0.5);
            if (d>stopT+stride) { break; }
            vec3 p = eye+ray*d-origin;
            float h = max(0.0,p.y);
            float f = 0.31*sin(2.0*t-1.311*h+k)+0.231*cos(3.0*t+3.31*h+k);
            vec2 crosswind = p.xz-vec2(0.41+f,0.217)*h;
            float r = width+0.377*h;
            float radial = length(crosswind)/r;
            if (radial>2.47) { continue; }
            vec2 st = vec2(crosswind.x+0.397*p.z+k*1.071,0.517*h+0.291*crosswind.y-9.0*fract(time));
            vec4 curls = clayAt(0.67*crosswind+vec2(0.49*h,0.437*h-9.0*fract(time)));
            st += 0.61*(curls.xy-vec2(0.5));
            vec4 wind = clayAt(st);
            vec4 eddy = clayAt(vec2(crosswind.y,0.0)+2.0*st+0.43*(wind.yx-vec2(0.5)));
            float mist = smoothstep(0.51,0.761,0.57*wind.x+0.37*eddy.x+0.137*eddy.y+0.37*curls.x-0.19*radial);
            float envelope = (1.0-smoothstep(0.0,2.391,radial))*smoothstep(-0.07,0.117,p.y);
            float plume = mist*envelope*(1.0-smoothstep(0.37,3.61,h));
            float a = 1.0-exp(-2.371*stride*plume*smoothstep(-stride,0.0,stopT-d));
            vec3 light = mix(vec3(0.119,0.091,0.093),vec3(1.731,1.531,1.391),sat(1.171*eddy.x+0.19*h-0.21*wind.x));
            if (i>=2) { a *= 0.397*heat; light *= vec3(1.0,0.941,0.891); }
            sum += tr*a*light;
            tr *= 1.0-a;
        }
        color = tr*color+sum;
    }
    return color;
}
vec3 workshopWall(vec3 q, vec3 st, vec4 m) {
    vec2 local = vec2(q.x + q.z, q.y);
    float planks = 0.65 + 0.35 * sin(local.y * 28.0 + 1.4 * m.x);
    vec2 cell = fract(local * vec2(0.54, 0.72) + vec2(0.5));
    vec2 panel = abs(cell - vec2(0.5));
    float beam = smoothstep(0.42, 0.475, max(panel.x, panel.y));
    float shojiBox = 1.0 - smoothstep(0.26, 0.30, max(panel.x, panel.y));
    vec2 lattice = abs(fract(local * vec2(7.5, 5.2)) - vec2(0.5));
    float paper = shojiBox * (1.0 - smoothstep(0.32, 0.42, max(lattice.x, lattice.y)));
    // Charred dark-cedar siding & warm cream plaster gable panels with lantern-lit shoji panes.
    vec3 timber = vec3(0.075, 0.052, 0.038) * planks * (0.65 + 0.65 * m.x);
    vec3 plaster = vec3(0.54, 0.47, 0.38) * (0.62 + 0.45 * m.y);
    vec3 wall = mix(timber, plaster, smoothstep(-0.12, 0.36, st.y) * 0.78);
    wall = mix(wall, vec3(0.042, 0.028, 0.022), max(beam, shojiBox));
    wall += vec3(0.92, 0.56, 0.22) * paper * (0.45 + 0.55 * heat);
    return wall;
}

vec3 horizon(vec2 p) {
    vec2 q = clamp(p*vec2(1280.0,384.0)-vec2(0.5),vec2(0.0),vec2(1278.999,382.999));
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(hillsTex,i,0),texelFetch(hillsTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(hillsTex,i+ivec2(0,1),0),texelFetch(hillsTex,i+ivec2(1,1),0),f.x),f.y).rgb;
}
vec4 buildings(vec3 eye, vec3 ray) {
    vec3 hit = trace(eye,ray,47.0);
    if (hit.y<0.0) {
        vec2 st = (ray.xy/max(0.001,ray.z)+vec2(1.313,0.0))/vec2(2.19,0.911);
        return vec4(horizon(st),hit.x);
    }
    vec3 p = eye+hit.x*ray;

    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex,ivec2(0,i),0);
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 rel = p-origin.xyz;
    vec3 q = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    vec3 size = vec3(u.w,v.w,w.w);
    vec3 st = q/size;
    float key = origin.w;

    vec3 edge = size-abs(q);
    vec3 normal = u.xyz*sideOf(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sideOf(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sideOf(q.z); }

    vec2 tex = q.xy;
    if (edge.x<min(edge.y,edge.z)) { tex = q.zy; }
    if (edge.y<min(edge.z,edge.x)) { tex = q.xz; }
    if (key==5.0) {
        vec4 stain = clayAt(tex*1.73);
        vec4 moss = clayAt(tex.yx*4.71);
        vec3 mortar = brick(p,normal,ray,tex,tex*vec2(3.27,6.71),0.11);
        vec3 green = vec3(0.191,0.207,0.039)*sq(stain.x)*(0.31+0.91*moss.z);
        float chips = smoothstep(0.471,0.791,0.611*moss.x+0.471*stain.z);
        float top = sat(normal.y+0.471*chips+0.29*moss.w);
        float corner = min(max(edge.x,edge.y),min(max(edge.y,edge.z),max(edge.z,edge.x)));
        mortar *= 0.371+0.831*stain.z;
        mortar += green*chips+vec3(0.51,0.29,0.111)*chips*top*stain.w;
        mortar += vec3(0.271,0.193,0.137)*(1.0-smoothstep(0.0,0.017,corner))*sq(stain.y);
        float z = mouth(kilnID(p.z)).z;
        float facing = sat(normal.y+0.33*normal.x);
        float depth = abs(p.y-gradeY(z)-0.19);
        float edgeT = smoothstep(0.51,0.91,stain.y+0.21*moss.w);
        mortar += vec3(0.23,0.197,0.171)*edgeT*sq(moss.z);
        float direct = glow(kilnID(p.z))*exp(-abs(p.z-z)*1.31-3.71*depth);
        mortar += vec3(1.617,0.437,0.091)*direct*(0.061+0.931*facing)*stain.z;
        mortar *= 0.491+0.71*stain.y;
        vec4 fleck = clayAt(vec2(p.z+p.x,p.y-p.z*0.19)*4.71);
        float raised = smoothstep(0.37,0.691,stain.x+0.29*(fleck.z-0.47));
        mortar += vec3(0.341,0.261,0.137)*sq(moss.y)*raised*(0.31+0.57*facing);
        mortar += vec3(1.711,0.47,0.079)*direct*(0.31+0.93*top)*sq(fleck.z);
        mortar += vec3(0.31,0.279,0.227)*fleck.w*moss.y;
        float joint = abs(fract(p.z*3.271-0.47+0.171*moss.x)-0.5);
        float cavity = smoothstep(0.427,0.501,joint+0.097*(stain.y-0.23))*sat(normal.x+normal.y);
        mortar *= (1.0-0.811*cavity)*(0.49+0.81*fleck.z+0.571*stain.x);
        mortar += vec3(0.931,0.391,0.137)*sq(raised)*direct*pow(sat(0.119+normal.y),3.0);
        return vec4(mortar,hit.x);
    }
    if (key==3.0) {
        vec3 stone = brick(p,normal,ray,tex,tex*vec2(3.911,7.91),0.0);
        if (i==7) {
            vec4 glazeDust = clayAt(tex*1.319);
            stone *= 0.61+0.97*glazeDust.x;
            stone += vec3(0.271,0.191,0.119)*sq(glazeDust.y)*sat(normal.y+0.231);
            float foot = min(length(p.xz-vec2(1.469,1.511))-0.237,length(p.xz-vec2(1.373,2.261))-0.237);
            foot = min(foot,min(length(p.xz-vec2(1.433,3.047))-0.29,length(p.xz-vec2(0.996,2.661))-0.069));
            stone *= 0.37+0.63*smoothstep(0.0,0.153,foot);
        }
        if (i>=48 && i<56) {
            vec2 unit = vec2(tex.x*4.0,tex.y*11.11);
            unit.x += 0.5*floor(unit.y);
            vec2 groove = abs(fract(unit)-vec2(0.5));
            float edgeLight = smoothstep(0.391,0.493,groove.y);
            vec4 speck = clayAt(tex*1.117);
            stone *= 0.191+1.131*speck.z;
            stone += vec3(0.241,0.171,0.117)*(edgeLight+speck.w)*sat(0.31+normal.x);
            stone *= 0.63+1.57*sat(normal.x);
        }
        return vec4(stone,hit.x);
    }
    vec4 m = clayAt(tex*vec2(1.631,0.31));
    vec3 c = vec3(0.091,0.037,0.017)*(0.31+1.91*m.x)*(0.41+0.71*m.y);
    if (key==4.0) { c = workshopWall(q,st,m); }
    if (key==2.0) {
        float ridge = sin(51.117*tex.x);
        c = vec3(0.091,0.081,0.071)*(0.51+0.41*ridge);
        normal = normalize(normal+u.xyz*ridge*0.619);
    }
    vec4 knots = clayAt(tex*vec2(6.71,1.37));
    if (key==1.0) {
        float grain = 0.43+0.59*cos(tex.x*111.71+11.11*m.x+3.33*knots.x);
        c *= 0.81+0.47*grain+0.71*knots.y;
        c += vec3(0.231,0.179,0.11)*smoothstep(0.49,0.79,0.39*m.y+0.47*knots.y+0.21*knots.w);
        float trim = smoothstep(0.93,0.997,max(max(abs(st.y*st.z),abs(st.x*st.z)),abs(st.x*st.y)));
        c += vec3(0.173,0.097,0.041)*trim;
    }
    c = flameLight(p,normal,ray,c,0.13)*(1.211+0.41*knots.z);
    if (key==2.0) {
        float crisp = bell((fract(3.17*tex.y)-0.091)*11.31);
        c += vec3(0.491,0.53,0.63)*sat(0.17+normal.y)*(crisp+sq(knots.y))*knots.x;
        c += vec3(0.211,0.191,0.163)*knots.y*smoothstep(0.951,0.999,abs(st.z));
    }
    if (key==4.0) { c += vec3(0.61,0.471,0.313)*sq(sat(st.y))*m.x; }
    if (key==1.0) { c += vec3(0.37,0.23,0.119)*sq(knots.z)*knots.y*sat(0.411+0.511*normal.y-0.31*normal.x); }
    return vec4(c,hit.x);
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 scene = buildings(eye,ray);
    scene = paving(eye,ray,scene);
    scene = firebox(eye,ray,scene);
    float haze = 0.0171*(0.87+0.611*clayAt((ray.xy+vec2(0.071*sin(turnTime()),0.081*cos(turnTime())))*vec2(2.171,5.171)).y);
    float mist = 1.0-exp(-haze*max(scene.w-6.311,0.0));
    vec3 veil = mix(scene.rgb,vec3(0.691,0.743,0.839),mist);
    return vec4(ash(eye,ray,veil,scene.w),scene.w);
}

void main() { fragColor = draw(v_texCoord); }

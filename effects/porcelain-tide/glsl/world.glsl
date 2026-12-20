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
uniform float azure;
uniform float dunes;
uniform float breach;
uniform float lift;
uniform float gilt;
uniform float sunburst;
uniform float spindrift;
uniform float focus;
uniform highp sampler2D saltTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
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

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float lap() { return 6.28318530718*fract(time); }
float wrap(float z) { return z-64.0*floor(z/64.0); }
float runZ() { return 64.0*fract(travel); }
float cycle(float n) { return n-5.0*floor(n/5.0); }

vec3 camera() {
    float t = lap();
    float sway = 0.67*sin(2.0*t)+0.12*sin(5.0*t);
    return vec3(sway+1.358*(approach-0.5),1.306+1.06*(altitude-0.5)+0.085*sin(3.0*t),0.0);
}

vec3 viewRay(vec2 uv) {
    float t = lap();
    float up = 1.0-smoothstep(0.56,1.61,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    p = turn(p,0.041*sin(2.0*t)+0.019*sin(5.0*t));
    vec2 yz = turn(vec2(p.y,0.94-0.321*up+0.033*cos(t)),-0.097-0.046*sin(2.0*t+0.3));
    vec2 xz = turn(vec2(p.x,yz.y),0.079*sin(2.0*t)+0.061*(approach-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 daylight() {
    return normalize(vec3(0.817+0.134*sin(lap()),0.553+0.023*cos(lap()),1.0));
}
float gauss(float d) { return exp(-d*d); }

// Position the five wheel-thrown rims along a closed route. A moving
// coordinate frame keeps the same vessel visible until it passes behind.
vec4 kettle(float i) {
    float t = lap();
    float x = 1.11*sin(i*4.51)+0.47*cos(i*6.78);
    float y = -0.191-0.41*lift*(0.5-0.5*sin(t+i));
    float z = 6.43+12.8*i+1.456*sin(4.01*i);
    float r = 4.97+0.724*cos(4.53*i)+0.24*sin(t+i);
    if (i == 0.0) { x = -0.262; r = 5.69; y = 0.081; z = 5.46; }
    if (i == 1.0) { z = 15.18; r = 5.642; x = -0.49; }
    if (i == 2.0) { z = 27.73; y -= 0.486; }
    if (i == 3.0) { r += 0.526; }
    return vec4(x,y,z,r);
}
vec4 band(float i) {
    float t = lap();
    float w = 1.412+0.358*cos(8.5*i);
    float halfZ = 0.453+0.121*sin(9.27*i);
    float yaw = 0.308*cos(3.07*i+0.35)+0.076*sin(t+2.91*i);
    float lean = 0.154*cos(4.41*i)+0.085*lift*sin(2.0*t+3.33*i);
    if (i == 1.0) { yaw = 0.493; lean = -0.22; }
    if (i == 2.0) { yaw = -0.054; w *= 0.61; }
    if (i == 3.0) { yaw = -0.328; lean = 0.32; }
    return vec4(w,halfZ,yaw,lean);
}
float rupture(float i) {
    if (i == 1.0) { return 0.139+0.184*sin(lap()+0.2); }
    if (i == 2.0) { return -1.21+0.081*cos(lap()*2.0); }
    return 0.671*cos(3.89*i)-0.182*sin(7.2*i)+0.172*sin(lap()*2.0+2.55*i);
}
float aperture(float i) {
    if (i == 3.0) { return 0.431+0.204*breach; }
    return 0.097+0.246*breach+0.063*sin(3.0*lap()+1.123*i);
}
vec3 toArc(vec3 p, vec4 frame) {
    vec2 a = turn(p.xz,frame.z);
    return vec3(a.x,turn(vec2(p.y,a.y),frame.w));
}
vec3 fromArc(vec3 p, vec4 frame) {
    vec2 a = turn(p.yz,-frame.w);
    return vec3(turn(vec2(p.x,a.y),-frame.z),a.x).xzy;
}

float tileNoise(vec2 p, float count) {
    vec2 q = vec2(p.x,p.y*count/64.0);
    vec2 i = floor(q);
    vec2 u = fract(q);
    u = u*u*(vec2(3.0)-2.0*u);
    float j = i.y-count*floor(i.y/count);
    float k = j+1.0-count*floor((j+1.0)/count);
    return mix(mix(hashCell(vec2(i.x,j)),hashCell(vec2(i.x+1.0,j)),u.x),
               mix(hashCell(vec2(i.x,k)),hashCell(vec2(i.x+1.0,k)),u.x),u.y);
}

float ergs(vec2 p) {
    float crosswind = tileNoise(vec2(0.146*p.x,p.y),6.0);
    float u = p.y*0.09817477;
    float bank = smoothstep(2.21,10.91,abs(p.x)+1.93*crosswind);
    float dune = 0.5+0.5*sin(0.854*p.x+4.0*u+4.11*crosswind);
    float drift = tileNoise(vec2(0.436*p.x,p.y),22.0);
    float h = 0.213*(drift-0.34)+0.322*(crosswind-0.53);
    h += bank*(0.36+1.23*dunes)*(0.145+0.947*sq(dune)+0.692*crosswind);
    h += 0.023*sin(3.561*p.x+12.0*u+4.2*drift);
    return h;
}

vec3 airlight(vec3 col, float z) {
    float mist = 1.0-exp(-0.000239*max(z-5.0,0.0)*max(z-5.0,0.0));
    mist *= 0.843;
    return mix(col,vec3(0.673,0.822,1.18),mist);
}
vec3 firmament(vec3 ray) {
    vec2 q = ray.xy/ray.z;
    vec2 p = q+vec2(0.023*sin(lap()),0.0);
    float t = lap();
    vec2 wind = vec2(0.143*sin(t),0.037*cos(t));
    vec2 uv = p/max(p.y+0.22,0.175);
    float wisps = fbm(uv*vec2(2.28,12.71)+wind);
    float swirl = fbm(uv*vec2(5.737,24.97)+vec2(0.61*wisps)+wind);
    float clouds = smoothstep(0.562,0.989,0.517*wisps+0.654*swirl);
    float blue = smoothstep(-0.092,0.51,ray.y);
    vec3 top = mix(vec3(0.062,0.178,0.611),vec3(0.006,0.065,0.347),azure);
    vec3 col = mix(vec3(0.307,0.628,1.187),top,sqrt(blue));
    col += vec3(0.692,0.714,0.698)*clouds;
    if (p.y < 0.155) {
        vec2 m = vec2(p.x*4.026,1.31);
        float h = 0.058-0.086*gauss((p.x-0.098)*2.31)+0.058*abs(fbm(m)-0.52);
        h += 0.047*(fbm(m*2.14)-0.49)+0.018*(fbm(m*10.89)-0.53);
        float drop = h-p.y;
        float folds = fbm(vec2(61.39*p.x+42.7*drop,53.357*p.y));
        float light = smoothstep(0.328,0.69,folds+0.163*fbm(vec2(m.x,p.y*25.7)));
        float spur = fbm(vec2(p.x*121.37-126.0*drop,78.16*p.y));
        light = sat(light*(0.31+spur)+0.47*smoothstep(0.31,0.97,spur));
        vec3 snow = mix(vec3(0.097,0.177,0.351),vec3(1.461,1.392,1.527),light);
        col = mix(col,snow,smoothstep(-0.001,0.001,drop));
        col = mix(col,vec3(0.673,0.822,1.18),1.0-smoothstep(0.0,0.028,p.y));
    }
    return col;
}

vec3 star(vec3 ray) {
    vec3 sun = daylight();
    float d = length(ray-sun);
    vec2 q = ray.xy/ray.z-sun.xy/sun.z;
    float a = atan(q.y,q.x+0.000001);
    float streak = pow(sq(cos(7.0*a+0.41)),6.0);
    float flare = 0.036/(0.042+5.19*d*d)+8.34*gauss(d/0.022);
    flare += 1.33*streak*exp(-d*19.8)+0.36*gauss(d*6.45);
    return vec3(1.0,0.861,0.684)*flare*sunburst;
}

vec4 flatland(vec2 p) {
    vec2 u = vec2(clamp(383.5+p.x*17.0,0.0,766.99),(p.y+runZ())*14.0-0.5);
    vec2 f = fract(u);
    int j = int(floor(u.y));
    j = (j+896)%896;
    ivec2 a = ivec2(int(u.x),j);
    ivec2 b = ivec2(a.x,(j+1)%896);
    vec4 h = mix(texelFetch(saltTex,a,0),texelFetch(saltTex,a+ivec2(1,0),0),f.x);
    vec4 k = mix(texelFetch(saltTex,b,0),texelFetch(saltTex,b+ivec2(1,0),0),f.x);
    return mix(h,k,f.y);
}

float floorHit(vec3 eye, vec3 ray) {
    if (ray.y > 0.39) { return 132.0; }
    float d = 0.16;
    float last = d;
    for (int i = 0; i < 87; i++) {
        vec3 p = eye+ray*d;
        if (p.z > 58.0 || abs(p.x) > 22.33 || p.y > 5.21) { break; }
        float h = flatland(p.xz).x;
        if (p.y < h) {
            for (int j = 0; j < 6; j++) {
                float m = 0.5*(d+last);
                vec3 q = eye+ray*m;
                if (q.y < flatland(q.xz).x) { d = m; } else { last = m; }
            }
            return 0.5*(d+last);
        }
        last = d;
        d += max(0.031+0.026*d,0.487*(p.y-h));
    }
    return 132.0;
}

vec3 crystal(vec3 p, vec3 ray, float d) {
    vec4 g = flatland(p.xz);
    float e = 0.025+d*0.0021;
    vec2 a = vec2(e,0.0);
    float dx = flatland(p.xz+a).x-flatland(p.xz-a).x;
    float dz = flatland(p.xz+a.yx).x-flatland(p.xz-a.yx).x;
    float z = p.z+runZ();
    float s = 0.09817477*z;
    float grain = tileNoise(vec2(96.8*p.x,z),6876.0);
    float dust = tileNoise(vec2(267.4*p.x,z),16931.0);
    float wave = 21.13*p.x+273.0*s+12.3*g.z+1.92*g.w+66.2*sin(0.187*p.x+2.0*s+0.083*g.z);
    float small = cos(2.0*wave+0.061*sin(74.0*s)+0.6);
    float ripples = (sin(wave)+0.254*small)*(1.0-smoothstep(2.1,8.72,d));
    vec3 normal = normalize(vec3(-dx,2.0*e,-dz)+e*vec3(0.256,0.0,0.452)*ripples);
    float key = sat(0.944*dot(normal,daylight())+0.231);
    float bed = (0.435+0.381*grain+0.343*dust+0.114*g.w+0.12*ripples);
    float sheen = pow(sat(0.571*grain+0.641*dust),16.0);
    float flashes = sq(0.51+0.485*sin(2.0*lap()+grain*13.4+p.x*11.9+s*317.0));
    vec3 pearl = vec3(0.156,0.195,0.385)+vec3(1.388,1.148,1.003)*key*(1.0-0.961*g.y);
    pearl *= bed;
    pearl += vec3(2.685,2.157,1.856)*sheen*flashes*(1.0-0.8*g.y);
    float bank = smoothstep(15.1,22.31,abs(p.x));
    return airlight(mix(pearl,vec3(0.673,0.822,1.18),bank),p.z);
}

// Petals are nested rosettes. Ink pools in the hollows and wicks into
// the edge of the porcelain. Stamen filaments meet a gilded seed head.
vec3 peony(vec3 base, vec2 p, float seed) {
    float r = length(p);
    if (r > 1.049) { return base; }
    float a = atan(p.y,p.x+0.00001);
    vec3 result = base;
    for (int j = 0; j < 5; j++) {
        float i = float(j);
        float n = 13.0-i*2.0;
        float b = a*n+41.18*seed+2.414*i+1.94*r;
        float petal = 0.883+0.112*cos(b)+0.034*sin(3.0*b+seed)+0.02*sin(17.0*a);
        float scale = 1.0-i*0.179;
        float q = r/scale;
        float margin = petal-q;
        float line = gauss((margin-0.016)/0.037);
        float pool = 0.5+0.5*cos(37.0*b/n+4.61*petal+6.31*r);
        float veins = 0.5+0.5*sin(116.0*a+10.3*r+4.14*pool);
        float white = smoothstep(0.281,0.996,q+0.115*pool)*sat(0.736+0.386*sin(3.0*b/n+seed*74.62)+0.177*veins);
        vec3 hue = mix(vec3(0.003,0.013,0.134),vec3(0.588,0.672,1.065),sq(white));
        hue += vec3(0.044,0.077,0.202)*veins*pool;
        hue *= 1.0-0.851*line;
        result = mix(result,hue,smoothstep(-0.008,0.025,margin));
    }
    float center = 0.124+0.043*cos(14.0*a);
    result = mix(result,vec3(0.011,0.003,0.024),1.0-smoothstep(0.086,0.156,r));
    result += vec3(2.697,1.282,0.19)*gauss((r-center)/0.023)*pow(sq(cos(7.0*a)),5.0);
    return result;
}

// Comb the wash into a breaking wave around an off-centre eye.
// The outline, foam and hairlines share the same curved field.
vec3 scrollwork(vec3 base, vec2 p, float id) {
    vec2 q = p-vec2(0.084+0.132*id,-0.318);
    float r = length(q);
    if (r > 0.81) { return base; }
    vec2 w = turn(q,-5.91*exp(-r*3.04));
    float line = w.y+0.028*sin(11.41*w.x+id)+0.102*sin(3.49*w.x);
    float inside = 1.0-smoothstep(-0.02,0.004,line);
    float edge = gauss(line/0.009);
    float tail = 1.0-smoothstep(0.31,0.793,r);
    float stripe = sin(89.91*line+14.21*w.x+sin(83.1*line+6.931*w.x));
    float thin = sin(141.61*line+18.49*w.x);
    vec3 cobalt = vec3(0.005,0.023,0.166);
    vec3 foam = vec3(0.891,0.917,0.976);
    vec3 wash = mix(cobalt,foam,smoothstep(0.157,1.56,stripe+0.284*thin+0.212));
    vec3 ink = mix(base,wash,inside*tail);
    ink = mix(ink,cobalt,edge*tail);
    float dotline = fract(22.9*w.x)-0.5;
    float bead = length(vec2(dotline*0.042,line-0.021-0.007*cos(59.8*w.x)));
    float border = 1.0-smoothstep(0.009,0.016,bead);
    ink = mix(ink,mix(foam,cobalt,smoothstep(0.006,0.011,bead)),border*tail);
    return ink;
}

vec3 painted(vec2 uv, float seed) {
    float seep = noise2(uv*71.82);
    vec2 p = uv+vec2(0.009*seep)+vec2(seed*6.47,0.0);
    float k = floor(p.x/2.78);
    p = vec2(p.x-k*2.78-1.39,p.y);
    float id = hashCell(vec2(k,floor(seed*72.0)));
    float side = 1.0;
    if (id > 0.54) { side = -1.0; }
    p = vec2(p.x,side*p.y);
    vec3 blue = vec3(0.004,0.016,0.136);
    vec3 milk = vec3(1.108,1.006,0.937)*(0.893+0.17*seep);
    float vine = p.y-0.26*sin(3.11*p.x)-0.039*sin(11.86*p.x);
    float curveA = abs(vine);
    float twig = abs(vine-0.138*sin(7.46*p.x+0.459));
    float ink = 1.0-smoothstep(0.012,0.021,min(curveA,1.96*twig));
    vec3 base = mix(milk,blue,ink);
    // Leaves on alternating sides of the stem with a comb of lateral veins.
    for (int j = 0; j < 2; j++) {
        float s = 2.0*float(j)-1.0;
        float rank = floor(p.x*4.13+0.61*s);
        float x = (rank+0.5-0.61*s)/4.13;
        float wide = hashCell(vec2(rank,s));
        vec2 anchor = vec2(x,0.26*sin(3.11*x));
        vec2 q = turn(p-anchor,-s*(0.501+0.74*wide));
        float t = q.x/(0.149+0.119*wide);
        float keel = q.y+0.202*q.x*sin(t*3.14);
        float w = 0.053*sin(3.14*sat(t))*(0.571+wide);
        float vein = pow(sq(cos(107.0*q.x-87.21*abs(keel))),3.0);
        vec3 leaf = blue+vec3(0.19,0.211,0.281)*(0.24+0.55*vein+0.843*gauss(keel/0.006));
        base = mix(base,leaf,smoothstep(0.0,0.011,w-abs(keel)));
    }
    base = scrollwork(base,p,id);
    if (p.y > 0.174) { base = scrollwork(base,vec2(0.546-p.x,-p.y-0.087),1.0-id); }
    base = peony(base,(p-vec2(-0.471,-0.142))/(0.421+0.259*id),id);
    base = peony(base,(p-vec2(0.713,0.244))/0.227,id+0.17);
    base = peony(base,(p-vec2(0.987,-0.079))/0.133,id+0.31);
    return base;
}

float craquelure(vec2 uv) {
    vec2 p = uv+vec2(0.141*noise2(uv*3.7),0.171*noise2(uv*2.51))+vec2(0.017*noise2(uv*19.9));
    vec2 a = floor(p);
    vec2 f = fract(p);
    float first = 5.0;
    float nextD = 5.0;
    for (int j = 0; j < 9; j++) {
        vec2 offset = vec2(float(j%3),float(j/3))-vec2(1.0);
        vec2 id = a+offset;
        vec2 delta = offset+vec2(0.168)+0.673*vec2(hashCell(id),hashCell(id+vec2(8.0,14.0)))-f;
        float d = dot(delta,delta);
        nextD = min(nextD,max(first,d));
        first = min(first,d);
    }
    return sqrt(nextD)-sqrt(first);
}
vec3 ceramic(vec2 uv, vec3 n, vec3 rd, float seed, float lip, float depth, bool rim, bool broken) {
    float glaze = fbm(uv*13.4);
    float grain = noise2(uv*141.9);
    float age = craquelure(uv*4.27+vec2(seed));
    float seam = craquelure(uv*0.942);
    float w = 0.009+0.021*gilt;
    float metal = 1.0-smoothstep(w*0.52,w+0.003,min(seam,lip*0.63));
    float crack = 1.0-smoothstep(0.001,0.017,age);
    vec3 col = vec3(0.003,0.009,0.091)*(0.62+1.24*glaze);
    if (!rim) { col = painted(uv,seed); }
    else { col += vec3(0.004,0.013,0.143)*glaze*sq(grain); }
    float skin = 0.071;
    if (broken) {
        skin = 0.368;
        col = vec3(0.856,0.847,0.838)*sq(0.683+0.611*grain);
        metal *= 0.19;
    }
    vec3 sun = daylight();
    vec3 normal = normalize(n+skin*vec3(glaze-0.5,grain-0.51,age-0.24));
    float light = sat(dot(normal,sun));

    vec3 silver = vec3(0.851,0.809,0.853)+vec3(1.732,1.375,1.068)*light;
    vec3 ray = reflect(rd,normal);
    float fresnel = pow(1.0-sat(-dot(normal,rd)),4.48);
    float sky = smoothstep(-0.021,0.064,ray.y);
    float glint = pow(sat(dot(ray,sun)),96.0);
    vec3 shade = col*silver*(0.747+0.38*glaze+0.169*grain-0.314*crack);
    shade += vec3(0.082,0.178,0.45)*(0.058+fresnel)*(0.167+sky);
    shade += vec3(1.271,1.162,0.975)*(0.126*sq(fresnel)+4.6*glint);
    vec3 gold = vec3(1.08,0.429,0.018)*(0.119+0.516*grain+0.732*glaze+light);
    gold += vec3(3.17,1.784,0.613)*sq(grain)*sat(0.53+0.37*cos(64.4*seam+7.17*glaze));
    gold *= 0.113+1.053*gilt;
    float shine = pow(sat(1.03*grain),7.0)*sq(sin(97.0*seam+glaze));
    gold += vec3(5.6,3.7,1.46)*shine;
    float streak = gauss((ray.y+0.273*ray.x+0.168)/0.051);
    float scratch = gauss((glaze-0.561)/0.062)*gauss((grain-0.692)/0.117);
    shade += vec3(0.268,0.409,0.798)*streak*(0.218+0.72*glaze);
    shade += vec3(1.09,0.983,0.761)*scratch*(0.137+fresnel*0.81);
    return mix(shade,gold,metal);
}

float fractureEdge(vec3 q, float seed) {
    vec2 p = vec2(length(q.xy),q.z);
    return 0.236*(noise2(p*2.921+vec2(seed))-0.5)+0.076*(noise2(p*16.41)-0.5)+0.017*(noise2(p*56.7)-0.5);
}

// Intersect the slab and outer cylinder, cut away the inner cylinder,
// then test each broken end. This works on the underside, even at grazing
// angles, and keeps the blue glaze in perspective at close range.
vec3 archHit(vec3 eye, vec3 rd, float limit) {
    vec3 hit = vec3(limit,-1.0,0.0);
    for (int j = 0; j < 5; j++) {
        float i = float(j);
        vec4 vessel = kettle(i);
        float z = wrap(vessel.z-runZ()+4.0)-4.0;
        if (z < -3.7 || z-3.7 > hit.x*rd.z) { continue; }
        vec4 frame = band(i);
        vec3 o = toArc(eye-vec3(vessel.xy,z),frame);
        vec3 d = toArc(rd,frame);
        float axial = 1.0/(d.z+0.0000001);
        float t0 = -o.z*axial-frame.y*abs(axial);
        float t1 = -o.z*axial+frame.y*abs(axial);
        if (t0 > hit.x || t1 < 0.0) { continue; }
        float inv = 1.0/max(0.0000001,dot(d.xy,d.xy));
        float mid = -dot(o.xy,d.xy)*inv;
        vec2 delta = o.xy+d.xy*mid;
        float rr = dot(delta,delta);
        float out2 = sq(vessel.w)-rr;
        if (out2 < 0.0) { continue; }
        float inner = vessel.w-frame.x;
        float dx = sqrt(out2*inv);
        float lo = max(t0,mid-dx);
        float hi = min(t1,mid+dx);
        if (lo > hi || hi <= 0.0 || lo >= hit.x) { continue; }
        float hole = sqrt(max(sq(inner)-rr,0.0)*inv);
        for (int k = 0; k < 2; k++) {
            float s = float(k)*2.0-1.0;
            float angle = rupture(i)+s*aperture(i);
            vec3 endFace = vec3(s*cos(angle),-s*sin(angle),0.24*s);
            float bias = 0.153*sin(i*4.39+s*2.573);
            float rate = dot(endFace,d);
            float cut = (bias-0.173-dot(endFace,o))/(rate+0.0000001);
            float entry = lo;
            float last = hi;
            if (rate > 0.0) { entry = max(entry,cut); }
            else { last = min(last,cut); }
            if (entry > mid-hole && entry < mid+hole) { entry = mid+hole; }
            if (entry >= last || entry <= 0.01 || entry >= hit.x) { continue; }
            // Displace the clipped plane through the depth of the rim.
            // Skip the bore if a chip opens onto the inner glaze.
            vec3 q = o+d*entry;
            if (dot(endFace,q)-bias < 0.173) {
                bool found = false;
                for (int m = 0; m < 26; m++) {
                    float gap = bias+fractureEdge(q,i)-dot(endFace,q);
                    if (gap < 0.002) { found = true; break; }
                    entry += max(0.003,gap*0.48);
                    if (entry > mid-hole && entry < mid+hole) { entry = mid+hole; }
                    if (entry >= last || entry >= hit.x) { break; }
                    q = o+d*entry;
                }
                if (!found) { continue; }
            }
            if (q.y < -1.3) { continue; }
            hit = vec3(entry,i,s);
        }
    }
    return hit;
}

vec3 archColor(vec3 p, vec3 ray, vec3 hit) {
    float i = hit.y;
    vec4 vessel = kettle(i);
    float z = wrap(vessel.z-runZ()+4.0)-4.0;
    vec4 frame = band(i);
    vec3 q = toArc(p-vec3(vessel.xy,z),frame);
    float r = length(q.xy);
    float a = atan(q.x,q.y);
    float s = hit.z;
    float angle = rupture(i)+s*aperture(i);
    vec3 endFace = vec3(s*cos(angle),-s*sin(angle),0.24*s);
    float cut = dot(q,endFace)-0.153*sin(i*4.39+s*2.573);
    float wall = min(vessel.w-r,r-vessel.w+frame.x);
    float zEnd = frame.y-abs(q.z);
    float edge = min(wall,zEnd);
    bool side = wall < zEnd;
    bool torn = edge > 0.0002 && cut < 0.176;
    vec3 face = vec3(0.0,0.0,sign(q.z));
    vec3 radial = vec3(q.xy/r,0.0)*sign(r-vessel.w+0.5*frame.x);
    float blend = smoothstep(-0.038,0.038,zEnd-wall);
    vec3 n = normalize(mix(face,radial,blend));
    float lip = wall;
    vec2 uv = vec2(a*(vessel.w-frame.x*0.5),r-vessel.w+0.5*frame.x);
    if (side) {
        lip = zEnd;
        uv = vec2(uv.x,q.z);
    }
    if (torn) {
        float unit = 0.006;
        vec3 e = vec3(unit,0.0,0.0);
        vec3 grad = vec3(fractureEdge(q+e,i),fractureEdge(q+e.yxz,i),fractureEdge(q+e.yzx,i))-vec3(fractureEdge(q,i));
        n = normalize(grad-unit*endFace);
        uv = vec2(r,q.z);
        lip = 0.12;
    }
    vec3 normal = fromArc(n,frame);
    vec3 col = ceramic(uv,normal,ray,i*0.231+0.174,lip,hit.x,side,torn);
    float foot = smoothstep(0.0,0.588,p.y-flatland(p.xz).x);
    col *= 0.59+0.41*foot;
    return airlight(col,p.z);
}

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 31; g++) {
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
            vec3 invLocal = vec3(1.0)/(d+vec3(1e-8));
            vec3 m = -o*invLocal;
            vec3 r = abs(invLocal)*extent;
            vec3 a = m-r;
            vec3 b = m+r;
            float nearT = max(a.x,max(a.y,a.z));
            float farT = min(b.x,min(b.y,b.z));
            // Clip the two bevel families and the sloping termination.
            vec3 face = vec3(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.64+o.z*0.46);
            vec3 rate = vec3(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.64+d.z*0.46);
            vec3 halfSize = vec3(vec2(0.55*extent.x+0.74*extent.z),extent.y-0.31*extent.x);
            vec3 t0 = (-halfSize-face)/(rate+vec3(1e-8));
            vec3 t1 = (halfSize-face)/(rate+vec3(1e-8));
            vec3 ins = min(t0,t1);
            vec3 outs = max(t0,t1);
            nearT = max(nearT,max(ins.x,max(ins.y,ins.z)));
            farT = min(farT,min(outs.x,min(outs.y,outs.z)));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}

vec3 chipColor(vec3 p, vec3 ray, vec3 hit) {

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
    vec3 normal = u.xyz*sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sign(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sign(q.z); }

    float cut = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    float tip = q.y+q.x*0.64+q.z*0.46;
    if (size.y-0.31*size.x-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = sign(tip)*normalize(v.xyz+0.64*u.xyz+0.46*w.xyz);
    }

    bool rim = abs(dot(normal,w.xyz)) < 0.817;
    float lip = min(edge.x,edge.y);
    if (rim) { lip = edge.z; }
    vec2 paintedUV = q.xy+vec2(key*11.37,0.0);
    if (i == 192) { paintedUV = q.xy*0.696+vec2(-0.53,-0.323); }
    if (rim) { paintedUV = vec2(q.x+q.y,q.z); }
    vec3 c = ceramic(paintedUV,normal,ray,key,lip,hit.x,rim,false);
    if (i >= 180) {
        float gap = p.y-flatland(p.xz).x;
        c *= 0.387+0.613*smoothstep(0.0,0.278,gap);
    }
    return airlight(c,p.z);
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float ground = floorHit(eye,ray);
    vec3 arch = archHit(eye,ray,ground);
    vec3 shard = trace(eye,ray,arch.x);
    vec3 p = eye+ray*shard.x;
    vec3 col = vec3(0.0);
    if (shard.y >= 0.0) {
        col = chipColor(p,ray,shard);
    } else if (arch.y >= 0.0) {
        col = archColor(p,ray,arch);
    } else if (ground < 130.0) {
        col = crystal(p,ray,ground);
        if (ground < 37.0) {
            // Trace dry ceramic shards from the salt toward the sun.
            vec3 towardSun = trace(p,daylight(),7.8);
            if (towardSun.y >= 0.0) {
                float mask = (1.0-smoothstep(6.1,7.8,towardSun.x))*(1.0-smoothstep(18.0,37.0,ground));
                mask *= smoothstep(0.0,0.141,towardSun.z);
                col *= mix(vec3(1.0),vec3(0.203,0.265,0.517),mask);
            }
        }
    } else {
        col = firmament(ray)+star(ray);
    }
    // A distant vessel dissolves into the same piece of sky as the
    // salt below it. The whole body vanishes before the pose wraps.
    if (shard.x < 131.0) {
        float haze = max(smoothstep(37.0,53.0,p.z),smoothstep(16.42,22.26,abs(p.x)));
        if (haze > 0.0) {
            col = mix(col,firmament(ray)+star(ray),haze);
        }
    }
    return vec4(col,shard.x);
}

void main() { fragColor = draw(v_texCoord); }

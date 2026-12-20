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
uniform float erosion;
uniform float vents;
uniform float current;
uniform float plumes;
uniform float sunlight;
uniform float focus;
uniform float snow;
uniform highp sampler2D bedTex;
uniform highp sampler2D faunaTex;
uniform highp sampler2D tilesTex;
uniform highp sampler2D waveTex;
uniform highp sampler2D fluxTex;
uniform highp sampler2D raysTex;
in vec2 v_texCoord;
out vec4 fragColor;

vec4 waveLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(waveTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(waveTex,a,0),texelFetch(waveTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(waveTex,a+ivec2(0,1),0),texelFetch(waveTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 bedLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(bedTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(bedTex,a,0),texelFetch(bedTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(bedTex,a+ivec2(0,1),0),texelFetch(bedTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 fluxLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(fluxTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(fluxTex,a,0),texelFetch(fluxTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(fluxTex,a+ivec2(0,1),0),texelFetch(fluxTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 raysLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(raysTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(raysTex,a,0),texelFetch(raysTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(raysTex,a+ivec2(0,1),0),texelFetch(raysTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}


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

float tau() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    float z = 3.091*approach-0.49;
    float x = 0.964*(travel-0.29)+0.137*sin(2.0*t)-0.101*z;
    return vec3(x,0.931+0.672*altitude+0.057*sin(3.0*t),z);
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.57,1.45,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.19);
    p = turn(p,0.049*sin(t)-0.021*cos(2.0*t));
    vec2 yz = turn(vec2(p.y,0.938-0.194*tall),0.118+0.058*altitude-0.051*sin(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.011+0.103*approach-0.069*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float spine(float z) {
    return 3.931*cos(0.143*z+0.271)-2.031;
}
float trench(float z) {
    return -0.024*z+0.127*sin(1.237*z);
}
float smoothMin(float a, float b, float r) {
    float h = max(r-abs(a-b),0.0);
    return min(a,b)-0.25*h*h/r;
}

vec4 seabed(vec2 p) {
    vec2 g = vec2(383.5+p.x/(0.0123+0.0041*p.y),log(0.5*(p.y+3.1))/0.00489-0.5);
    g = clamp(g,vec2(0.0),vec2(766.99,702.99));
    return bedLinear((g+vec2(0.5))/vec2(768.0,704.0));
}
float hazeNoise(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 4; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

vec3 marine(vec3 c, float d) {
    vec3 absorption = exp(-vec3(0.162,0.104,0.071)*d);
    vec3 haze = vec3(0.002,0.062,0.138)*(1.0-exp(-0.16*d));
    return c*absorption+haze;
}

// A single direction in air defines both Snell's window and the
// underwater beam axis. The horizontal wave train repeats in world space.
vec3 airSun() { return normalize(vec3(0.142,0.747,1.0)); }
vec3 subSun() { return -refract(-airSun(),vec3(0.0,1.0,0.0),0.75); }
vec2 slopeSun() { return subSun().xz/subSun().y; }
vec2 seaUV(vec2 p) {
    return (fract(p/vec2(6.0,9.0))*vec2(384.0,576.0)+vec2(1.0))/vec2(386.0,578.0);
}

vec4 waveAt(vec2 p) { return waveLinear(seaUV(p)); }

float causticAt(vec2 p, float depth) {
    vec2 uv = (fract(p/vec2(6.0,9.0))*vec2(240.0,360.0)+vec2(1.0))/vec2(242.0,362.0);
    vec2 flux = fluxLinear(uv).xy;
    return mix(flux.x,flux.y,smoothstep(1.29,3.227,depth));
}

// Search across the visible displacement interval before refining the
// first crossing. A nearer crest can hide the underside of the next one.
float seaHit(vec3 eye, vec3 ray) {
    if (ray.y<0.035) { return 25.0; }
    float nearD = (3.456-0.322-eye.y)/ray.y;
    float farD = min(14.1,(3.456+0.322-eye.y)/ray.y);
    if (nearD>farD) { return 25.0; }
    float a = nearD;
    float b = nearD;
    bool found = false;
    for (int j = 1; j<=18; j++) {
        b = mix(nearD,farD,float(j)/18.0);
        vec3 p = eye+ray*b;
        if (p.y>3.456+waveAt(p.xz).x) { found = true; break; }
        a = b;
    }
    if (!found) { return 25.0; }
    for (int j = 0; j<6; j++) {
        float mid = (a+b)*0.5;
        vec3 p = eye+ray*mid;
        if (p.y>3.456+waveAt(p.xz).x) { b = mid; } else { a = mid; }
    }
    return 0.5*(a+b);
}

// Distances in the wave field measure 2.75 scene units. Filter the
// capillary slopes as the footprint lengthens on a grazing line of sight.
vec3 undertow(vec3 p, vec3 ray) {
    vec4 g = waveAt(p.xz);
    vec4 cap = waveAt(3.0*p.xz+vec2(1.27,0.17));
    vec4 fine = waveAt(9.0*p.xz);
    vec2 slope = g.yz+0.31*cap.yz+0.16*smoothstep(0.14,0.71,ray.y)*fine.yz;
    vec3 n = normalize(vec3(slope.x,-1.0,slope.y));
    vec3 outRay = refract(ray,n,1.3333333);
    vec3 reflection = reflect(ray,n);
    float c = sat(-dot(ray,n));
    float k = 1.0-1.7777778*(1.0-c*c);
    float disk = smoothstep(0.0,0.077,k)*(0.98-0.98*pow(1.0-sqrt(max(0.0,k)),5.0));
    float flash = pow(sat(dot(outRay,airSun())),113.0);
    float mirror = bell(1.47*(reflection.y+0.15));
    float net = causticAt(p.xz+reflection.xz*2.18,2.81);
    float lace = bell((c-0.629)*12.13)*(0.37+2.63*cap.w);
    float clear = 0.178+1.27*bell(0.509*(p.x-0.49))*bell(0.38*(p.z-6.43));
    float light = (0.057+0.54*mirror)*(0.167+0.277*net)+1.817*lace+disk*(1.19+8.3*flash);
    return clear/(1.0+0.155*light)*(vec3(0.047,1.27,2.61)*light+vec3(0.36,1.06,1.29)*sq(light))*sunlight;
}
float caustic(vec3 p) {
    float depth = 3.456-p.y/2.75;
    vec2 q = p.xz/2.75+depth*slopeSun();
    float flux = causticAt(q,depth);
    return 0.438+0.293*flux+0.191*min(flux*flux,9.0);
}
vec3 deep(vec3 p, vec3 ray, float top) {
    vec3 farWater = mix(vec3(0.001,0.018,0.041),vec3(0.002,0.081,0.177),bell(3.1*ray.y));
    if (top>=38.63) { return farWater; }
    return farWater+undertow(p/2.75,ray)*(1.0-smoothstep(21.4,38.63,top));
}

vec3 daylight(vec2 uv, float dist) {
    if (dist<1.58) { return vec3(0.0); }
    vec4 light = raysLinear(uv);
    vec4 visible = smoothstep(vec4(1.58,4.0,8.0,15.0),vec4(7.0,13.0,22.0,33.0),vec4(dist));
    float power = dot(light,visible);
    return vec3(0.093,2.267,4.71)*power;
}
float hitBed(vec3 eye, vec3 ray) {
    if (ray.y > 0.351) { return 99.0; }
    float d = 0.131;
    float last = d;
    for (int i = 0; i < 74; i++) {
        vec3 p = eye+ray*d;
        if (p.z >= 43.9 || (ray.y+0.024*ray.z >= 0.0 && p.y+0.024*p.z > 1.87)) { break; }
        float gap = p.y-seabed(p.xz).x;
        if (gap < 0.0) {
            for (int j = 0; j < 5; j++) {
                float m = 0.5*(last+d);
                vec3 q = eye+ray*m;
                if (q.y > seabed(q.xz).x) { last = m; } else { d = m; }
            }
            return d;
        }
        last = d;
        d += max(0.021+0.0177*d,0.431*gap);
    }
    return 99.0;
}
vec3 gravel(vec3 p, vec3 ray, float t, float dist) {
    vec2 e = vec2(0.009+0.0017*dist,0.0);
    vec4 g = seabed(p.xz);
    float dx = seabed(p.xz-e).x-seabed(p.xz+e).x;
    float dz = seabed(p.xz-e.yx).x-seabed(p.xz+e.yx).x;
    vec2 q = p.xz+vec2(0.49*p.y,-0.21*p.y);
    float grit = noise2(q*169.2);
    float crumbs = noise2(q*59.271);
    vec3 n = normalize(vec3(dx,2.0*e.x,dz)+e.x*vec3(grit-0.5,0.0,crumbs-0.5));
    vec3 l = subSun();
    float k = sat(dot(n,l));
    float gleam = pow(sat(dot(l,reflect(ray,n))),23.0);
    float dark = smoothstep(0.284,0.471,g.y);
    float fragment = smoothstep(0.75,0.93,crumbs)*sq(grit);
    vec3 sand = mix(vec3(0.287,0.517,0.841),vec3(0.031,0.041,0.047),dark);
    sand *= (0.476+0.927*grit+0.671*crumbs)*g.y*sq(k);
    sand += vec3(0.371,0.651,1.131)*gleam*sq(crumbs)*(0.481+dark);
    sand += vec3(1.13,0.831,0.41)*fragment*(0.111+0.991*k);
    sand *= (0.361+sunlight*caustic(p))*smoothstep(-0.121,0.411,abs(p.x-spine(p.z)));
    float shelf = smoothstep(1.21,3.734,abs(p.x-spine(p.z)+0.111*p.z));
    float wash = sq(1.0-shelf)*(0.176+0.95*fbm(p.xz*2.977))*(0.184+0.441*g.w+0.67*grit);
    sand += vec3(0.194,0.329,0.411)*wash*(0.531+0.651*sq(k))*smoothstep(0.551,1.331,abs(p.x-spine(p.z)));
    return sand;
}

float calcite(vec3 p) {
    vec2 offset = vec2(41.0,73.0)*floor(p.z);
    float h = fract(p.z);
    return mix(noise2(p.xy+offset),noise2(p.xy+offset+vec2(41.0,73.0)),h*h*(3.0-2.0*h));
}

// Two offset lattices seed rounded cavities. The gradient points into
// the pore and turns the specular lobe along its exposed mineral rim.
vec4 cancellous(vec3 p) {
    vec4 best = vec4(0.0,0.0,0.0,1.0);
    for (int j = 0; j<2; j++) {
        vec3 loc = p+vec3(0.5*float(j));
        vec3 cell = floor(loc);
        float key = hashCell(cell.xy+vec2(cell.z*73.0+float(j)*211.0,cell.z*13.0));
        vec3 delta = fract(loc)-vec3(0.5)-0.191*(fract(vec3(31.31,73.77,15.23)*key)-vec3(0.5));
        float r = 0.081+0.239*key*key;
        float t = length(delta)-r;
        if (t<best.w) { best = vec4(-delta*(1.0-smoothstep(0.024,0.081,t)),t); }
    }
    return best;
}

// Elliptical arch segments, individually broken, leaning and thinning toward their tips.
vec2 ribDistance(vec3 q, vec4 shape, float side) {
    vec2 uv = vec2(side*q.x,q.y)/shape.xy;
    vec2 r = normalize(max(uv,vec2(0.0001)));
    if (r.x < shape.z) { r = vec2(shape.z,sqrt(1.0-sq(shape.z))); }
    float taper = 1.0-0.57*sq(r.y);
    float width = shape.w*taper*(0.93+0.08*sin(27.4*r.y+side*7.3*r.x));
    vec2 delta = vec2(q.x*side,q.y)-shape.xy*r;
    float d = length(vec3(delta,q.z*1.289))-width;
    return vec2(d,r.y);
}
vec4 ribs(vec3 eye, vec3 ray, float limit) {
    vec4 result = vec4(0.0,0.0,0.0,limit);
    for (int i = 0; i < 24; i++) {
        float f = float(i);
        float k = float(i/2);
        float side = fract(f*0.5)*4.0-1.0;
        float a = hashCell(vec2(f,22.0));
        float b = hashCell(vec2(f,32.0));
        float z = 3.411+3.71*k+0.461*b;
        if (z > eye.z+result.a*ray.z+1.54) { break; }
        if (i == 1) { z += 1.439; }
        float bend = 0.114*(a-0.5);
        float lean = 0.269+0.264*b;
        float shrink = 1.0-0.029*k;
        float r = 0.274+0.136*a;
        if (i == 0) { r = 0.479; }
        float x = spine(z)*0.627;
        float shatter = 0.131+0.626*sq(a);
        if (i == 1) { shatter = 0.771; }
        if (i == 2) { shatter = 0.159; }
        if (i == 3) { shatter = 0.318; }
        vec4 shape = vec4(shrink*(3.49+0.671*a),shrink*(3.861+0.416*b),shatter,r*shrink);
        vec3 o = eye-vec3(x,trench(z)-0.231,z);
        vec3 local = vec3(o.xy,o.z-lean*o.y-bend*o.x);
        vec3 dir = vec3(ray.xy,ray.z-lean*ray.y-bend*ray.x);
        if (dir.z < 0.071) { continue; }
        float middle = -local.z/dir.z;
        float span = 0.917*r*shrink/dir.z;
        if (middle+span < 0.1 || middle-span >= result.a) { continue; }
        vec3 close = local+middle*dir;
        if (close.x*side < -0.491 || close.y < -0.761) { continue; }
        if (abs(length(close.xy/shape.xy)-1.0)*min(shape.x,shape.y) > span+r) { continue; }
        float d = max(0.064,middle-span);
        for (int j = 0; j < 18; j++) {
            vec3 q = local+d*dir;
            float gap = ribDistance(q,shape,side).x;
            if (gap < 0.042) {
                if (d<7.83 && erosion>0.001) {
                    float pore = cancellous((eye+d*ray)*5.378).w;
                    gap += 0.034*erosion*(1.0-smoothstep(-0.19,0.031,pore))*(1.0-smoothstep(5.1,7.83,d));
                }
                float rough = noise2(vec2(q.x+q.z*0.371,q.y+q.z*0.75)*17.19);
                gap += 0.021*(rough-0.4);
            }
            if (gap < 0.0017+d*0.00027) {
                float h = 0.0089;
                vec3 e = vec3(h,0.0,0.0);
                float s = ribDistance(q,shape,side).x;
                vec3 m = vec3(ribDistance(q+e,shape,side).x,ribDistance(q+e.yxz,shape,side).x,ribDistance(q+e.yzx,shape,side).x)-vec3(s);
                vec3 norm = normalize(vec3(m.x-bend*m.z,m.y-lean*m.z,m.z));
                result = vec4(norm,d);
                break;
            }
            d += gap*0.609;
            if (d > middle+span || d >= result.a) { break; }
        }
    }
    return result;
}
float vertebra(vec3 p) {
    float id = floor(p.z/1.138);
    float z = (id+0.5)*1.138;
    vec3 q = p-vec3(spine(z),trench(z)+0.031,z);
    q.x += 0.31*q.z;
    q.z -= 0.227*q.y;
    q.y -= 0.064*cos(z*0.918);
    q.x += 0.033*sin(4.223*q.y+z*3.125);
    float disc = length(q*vec3(0.84,1.0,1.07))-0.386;
    vec3 crest = q-vec3(0.0,clamp(q.y,0.117,0.736),0.0);
    float tower = length(crest*vec3(1.061,1.0,0.726))-0.117-0.101*bell(3.561*q.y);
    vec3 wing = q;
    wing.x = abs(q.x);
    wing.y += 0.397*sq(q.x)-0.269;
    float process = length(vec3(wing.x-clamp(wing.x,0.0,0.911),wing.y,wing.z*0.491))-0.109;
    float bone = smoothMin(smoothMin(disc,tower,0.264),process,0.187);
    vec3 socket = vec3(abs(q.x)-0.644,q.y+0.056,q.z);
    float hollow = length(socket.xy)-0.154;
    float channel = length(vec2(q.x,q.y-0.461))-0.041;
    float pocket = min(hollow,channel);
    return -smoothMin(-bone,pocket,0.054);
}
vec4 spire(vec3 eye, vec3 ray, vec4 back) {
    vec4 hit = back;
    float slope = ray.y+0.024*ray.z;
    float high = eye.y+eye.z*0.024-1.134;
    if (slope >= 0.0 && high >= 0.0) { return hit; }
    float d = 0.09;
    if (high > 0.0) { d = max(d,-high/slope); }
    for (int i = 0; i < 91; i++) {
        vec3 p = eye+ray*d;
        if (p.z > 34.1 || d > hit.a || (slope > 0.0 && high+d*slope > 0.0)) { break; }
        float lateral = abs(p.x-spine(p.z));
        float bound = max(lateral-1.39,p.y-trench(p.z)-1.167);
        if (bound > 0.21) { d += bound*0.667; continue; }
        float s = vertebra(p);
        if (s < 0.061) { s += 0.029*erosion*(noise2(vec2(p.x+0.361*p.z,p.y-0.517*p.z)*10.91)-0.467); }
        if (s < 0.003+d*0.00039) {
            vec3 e = vec3(0.006,0.0,0.0);
            s = vertebra(p);
            vec3 norm = normalize(vec3(vertebra(p+e),vertebra(p+e.yxz),vertebra(p+e.yzx))-vec3(s));
            hit = vec4(norm,d);
            break;
        }
        d += 0.713*min(s,0.876);
    }
    return hit;
}
vec3 ivory(vec3 p, vec3 normal, vec3 ray, float d, float t) {

    float low = calcite(p*3.47);
    float mid = calcite(p*17.31);
    float patches = 0.533*low+0.347*mid+0.12*calcite(p*53.14);
    float fibers = calcite(p*vec3(47.8,23.81,33.71)+vec3(1.71*patches));
    float grit = calcite(p*184.93);
    float c = calcite(p*21.71+vec3(fibers*0.213));
    float pit = smoothstep(0.661,0.811,c+0.27*(mid-0.47));
    float dent = smoothstep(0.6,0.76,fibers*0.63+0.49*grit);
    vec3 grain = vec3(c-0.5,grit-0.5,fibers-0.5);
    vec4 rimPit = cancellous(p*5.378);
    vec4 finePit = cancellous(p*20.49+vec3(0.358*mid));
    float boneMask = erosion*(1.0-smoothstep(5.1,10.21,d));
    float socket = boneMask*(1.0-smoothstep(-0.156,0.021,rimPit.w));
    float shell = bell((rimPit.w+0.018)*12.03)*boneMask*(1.0-smoothstep(0.024,0.081,rimPit.w));
    float honey = (1.0-smoothstep(-0.11,0.063,finePit.w))*boneMask;
    vec3 gradient = 3.61*shell*rimPit.xyz+3.17*boneMask*bell(finePit.w*11.03)*finePit.xyz;
    vec3 n = normalize(normal+gradient-normal*dot(normal,gradient)+grain*(0.19+0.34*dent+0.33*pit)*erosion);
    float lower = 1.0-smoothstep(0.21,1.491,p.y+0.013*p.z);
    float crust = smoothstep(0.691,0.883,patches+0.044*lower+0.083*grit);
    vec3 material = mix(vec3(0.914,0.856,0.697),vec3(0.116,0.043,0.017),crust);
    float cavity = max(max(pit*0.49,dent*0.616)*erosion,max(socket,0.89*honey));
    float rust = smoothstep(0.524,0.708,patches+0.086*lower+0.085*shell);
    material *= mix(vec3(1.09,1.044,0.896),vec3(0.621,0.303,0.122),rust*erosion);
    material += vec3(0.327,0.364,0.311)*shell;
    float porous = smoothstep(0.531,0.741,low+0.071*fibers);
    material *= 1.0-0.321*porous;
    material *= (0.44+0.598*grit+0.291*fibers)*(1.0-0.967*cavity);
    vec3 l = subSun();
    float light = sat(dot(n,l));
    float rim = sq(1.0-sat(-dot(n,ray)));
    float ao = smoothstep(0.0,0.359,p.y-trench(p.z)+0.057);
    float weave = caustic(p);
    vec3 spec = vec3(0.017,0.651,1.734)*(rim*light+0.33*sq(light))*weave;
    vec3 lamp = normalize(vec3(-0.291,0.431,-0.85));
    vec3 col = material*(vec3(0.138,0.211,0.281)*(0.41+sq(light))+vec3(0.354,1.396,2.073)*light*sunlight*weave);
    col += material*vec3(1.65,1.23,0.899)*sq(sat(dot(lamp,n)))*exp(-0.111*d);
    col += vec3(0.091,0.497,0.791)*material*sat(n.y+0.29)*bell((p.y-2.3)*0.87);
    col += vec3(0.063,0.824,1.863)*rim*sat(n.y+0.41)*grit;
    col += spec*(1.0-cavity)*(0.411+0.491*sunlight);
    col += vec3(0.837,1.197,1.76)*pow(sat(dot(l,reflect(ray,n))),16.0)*fibers;
    float shine = pow(sat(dot(n,normalize(l-ray))),mix(98.0,14.0,sat(0.53*porous+cavity)));
    col += vec3(0.637,1.28,1.65)*shine*shell*weave;
    return col*(0.173+0.827*ao)*(1.0-0.793*cavity);
}

vec4 fish(vec3 eye, vec3 ray, vec4 a, vec4 b, vec4 hit, float i, float t) {
    vec3 center = 0.5*(a.xyz+b.xyz);
    vec3 dir = normalize(b.xyz-a.xyz);
    vec3 right = normalize(cross(dir,vec3(0.0,1.0,0.0)));
    vec3 up = cross(right,dir);
    vec3 v = center-eye;
    vec3 o = vec3(dot(v,dir),dot(v,up),dot(v,right));
    vec3 d = vec3(dot(ray,dir),dot(ray,up),dot(ray,right));
    float mid = dot(o,d);
    if (mid < 0.0 || mid > hit.a+2.0*a.w || length(o-d*mid) > a.w*1.71) { return hit; }
    vec3 scale = vec3(1.0,3.817,5.891);
    vec3 rd = scale*d;
    vec3 ro = scale*o;
    float depth = dot(ro,rd)/dot(rd,rd);
    vec3 q = rd*depth-ro;
    float gap = sq(a.w)-dot(q,q);
    if (gap > 0.0) {
        float z = depth-sqrt(gap/dot(rd,rd));
        if (z < hit.a) {
            vec3 n = (rd*z-ro)/a.w;
            float shimmer = pow(sat(0.81*n.y+0.51*sin(i+3.0*t)),6.0);
            vec3 silver = vec3(0.023,0.296,0.783)*(0.31+sq(n.y)+0.671*n.y);
            silver += vec3(1.413,2.981,4.631)*shimmer;
            silver *= 1.0-0.94*bell(13.71*length(n.xy-vec2(0.711,0.217)));
            return vec4(mix(hit.rgb,marine(silver,z),0.88),z);
        }
    }
    float flap = 0.451*sin(7.0*t+i);
    if (abs(d.z+d.x*flap) < 0.001) { return hit; }
    float z = (o.z+flap*(o.x-a.w*0.831))/(d.z+d.x*flap);
    vec2 tail = (d.xy*z-o.xy)/a.w;
    float x = -tail.x-0.838;
    if (x > 0.0 && x < 0.477+0.47*abs(tail.y) && abs(tail.y) < 0.661*x+0.031 && z < hit.a) {
        return vec4(mix(hit.rgb,vec3(0.129,0.413,0.781),0.63),z);
    }
    return hit;
}
vec4 colonies(vec3 eye, vec3 ray, vec4 behind, float t) {
    vec4 hit = behind;
    ivec2 tile = clamp(ivec2(floor(32.0*ray.xy/ray.z))+ivec2(48,40),ivec2(0),ivec2(95,79));
    for (int g = 5; g >= 0; g--) {
        float farZ = eye.z+hit.a*ray.z;
        if (g == 5 && farZ < 7.24) { continue; }
        if (g >= 2 && g < 5 && (farZ < 10.27 || ray.y < 0.0 || ray.x < 0.0)) { continue; }
        vec4 mask = texelFetch(tilesTex,tile+ivec2(96*g,0),0);
        if (dot(mask,vec4(1.0)) < 0.5) { continue; }
        for (int k = 0; k < 4; k++) {
            uint bits = uint(mask[k]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                uint first = bits & (~bits+1u);
                int slot = int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                int i = g*96+k*24+slot;
                vec4 a = texelFetch(faunaTex,ivec2(0,i),0);
                vec4 b = texelFetch(faunaTex,ivec2(1,i),0);
                float f = float(i);
                if (g >= 2 && g < 5) {
                    hit = fish(eye,ray,a,b,hit,f,t);
                    continue;
                }
                if (a.z-eye.z > hit.a*ray.z+1.747) { continue; }
                vec3 p = a.xyz-eye;
                vec3 axis = b.xyz-a.xyz;
                vec3 tangent = axis-ray*dot(ray,axis);
                float u = sat(-dot(p,tangent)/max(dot(tangent,tangent),0.00001));
                vec3 v = p+axis*u;
                if (i < 192 && u < 0.99 && length(v-ray*dot(ray,v)) > 2.93*b.w) { continue; }
                if (i < 192 && u > 0.99 && length(v-ray*dot(ray,v)) > 2.56*b.w) { continue; }
                if (i < 192) {
                    vec3 bend = vec3(0.027*sin(3.18*f+t),0.014,0.037*cos(4.211*f+t));
                    vec3 curve = tangent+(bend-ray*dot(ray,bend))*(4.0-8.0*u);
                    vec3 start = v+4.0*u*(1.0-u)*bend;
                    u = sat(u-dot(curve,start)/max(0.0001,dot(curve,curve)));
                    v = p+axis*u+4.0*u*(1.0-u)*bend;
                }
                float z = dot(v,ray);
                vec3 gap = z*ray-v;
                float radius = length(gap);
                if (g == 5) {
                    if (z < 0.0 || z > hit.a+a.w || radius > a.w*1.29) { continue; }
                    vec3 pt = eye+z*ray;
                    float shell = noise2(pt.xy*4.61);
                    float grain = noise2(pt.xy*19.37);
                    float width = mix(a.w,b.w,u)*(0.341+0.768*shell+0.214*grain);
                    if (radius < width) {
                        float dist = z-sqrt(max(0.0,sq(width)-sq(radius)));
                        if (dist < hit.a) {
                            vec3 n = normalize(dist*ray-v);
                            float rim = sq(1.0-sat(-dot(n,ray)));
                            vec3 stone = vec3(0.211,0.191,0.146)*grain*shell*sat(n.y+0.71);
                            stone += vec3(1.821,3.61,5.361)*rim*grain*sq(shell);
                            stone += vec3(0.394,0.447,0.516)*sq(grain)*shell;
                            hit = vec4(marine(stone,dist)*0.906,dist);
                        }
                    }
                    continue;
                }
                if (z < -0.131 || z > hit.a+0.43 || radius > b.w*2.51) { continue; }
                float wrinkle = noise2(vec2(39.71*u,f));
                float girth = a.w*(0.47+0.276*wrinkle+0.23*sq(1.0-u));
                if (radius < girth) {
                    float dist = z-sqrt(max(0.0,sq(girth)-sq(radius)));
                    if (dist < hit.a && dist > 0.09) {
                        vec3 n = normalize(dist*ray-v);
                        float fold = noise2(vec2(n.x*13.741+n.z*11.471,u*123.61));
                        float rib = (0.51+0.211*sin(u*171.0+1.871*sin(u*91.1)+2.37*n.x))*(0.417+0.37*wrinkle+0.841*fold);
                        float lit = sat(dot(n,vec3(-0.61,0.54,-0.361)));
                        vec3 shade = vec3(1.164,0.817,0.519)*(0.317+1.37*lit)*rib;
                        shade += vec3(0.083,0.101,0.141)*sat(n.y+0.21);
                        shade *= 0.17+0.83*smoothstep(0.0,0.49,u);
                        hit = vec4(marine(shade,dist),dist);
                    }
                }
                vec3 center = b.xyz-eye;
                float mid = dot(center,ray);
                if (mid < 0.04 || mid > hit.a+0.319 || length(center-mid*ray) > 2.14*b.w) { continue; }
                vec3 up = normalize(axis);
                vec3 right = normalize(cross(up,vec3(0.0,0.0,1.0)));
                vec3 lateral = cross(right,up);
                for (int l = 0; l < 9; l++) {
                    float m = float(l);
                    float phi = m*2.399963+f+sin(t)*0.074;
                    vec3 side = right*cos(phi)+lateral*sin(phi);
                    float wave = current*0.33*sin(3.0*t+f+m);
                    vec3 stem = normalize(up*(0.91+0.617*sin(m+f))+side*(0.866+wave));
                    float s = dot(stem,ray);
                    float v0 = sat((s*mid-dot(stem,center))/(max(0.0001,1.0-s*s)*b.w*1.831));
                    vec3 arch = up*1.79;
                    for (int it = 0; it < 2; it++) {
                        vec3 branch = center+b.w*(stem*1.831*v0+arch*v0*(1.0-v0));
                        vec3 grad = stem*1.831+arch*(1.0-2.0*v0);
                        grad -= ray*dot(grad,ray);
                        v0 = sat(v0-dot(grad,branch)/(b.w*max(0.001,dot(grad,grad))));
                    }
                    vec3 pos = center+b.w*(stem*1.831*v0+arch*v0*(1.0-v0));
                    float depth = dot(pos,ray);
                    if (depth >= hit.a || depth <= 0.023) { continue; }
                    vec3 q = (depth*ray-pos)/b.w;
                    float spread = sin(3.1415926*v0);
                    float radial = length(q);
                    if (radial > 0.127+0.348*spread) { continue; }
                    float radiusB = 0.043+0.236*spread*(1.0-v0*0.33);
                    float rim = radial/radiusB;
                    if (rim > 1.0) { continue; }
                    float barb = noise2(vec2(16.73*rim+v0*2.174,f+m*7.11+v0*4.23));
                    float fiber = abs(fract(8.17*rim+v0*1.813+barb*0.581)-0.5);
                    float foot = sat(9.3*depth/(b.w*resolution.y));
                    float edge = 0.469-rim*0.217;
                    float alpha = 1.0-smoothstep(edge-0.101,edge+0.071,fiber);
                    float coverage = mix(alpha,0.816-0.281*rim,foot)*(1.0-smoothstep(0.724,1.0,rim));
                    float glint = pow(sat(barb*1.14),7.0);
                    vec3 plume = vec3(3.716,0.009,0.007)*(0.156+0.717*barb)*(0.084+sq(v0+0.183))*plumes;
                    plume += vec3(0.631,0.271,0.109)*sq(rim)*glint;
                    plume += vec3(0.027,0.161,0.319)*sq(rim)*v0*0.71;
                    hit = vec4(mix(hit.rgb,marine(plume,depth),coverage),mix(hit.a,depth,step(0.579,coverage)));
                }
            }
        }
    }
    return hit;
}

vec3 ink(vec3 eye, vec3 ray, vec4 hit, float t) {
    vec3 col = hit.rgb;
    float farZ = eye.z+hit.a*ray.z;
    if (farZ < 8.50 || ray.y < -0.323) { return col; }
    for (int i = 15; i >= 0; i--) {
        if (8.5+2.67*float(i) > farZ) { continue; }
        vec4 tip = texelFetch(faunaTex,ivec2(1,480+6*i),0);
        float z = (tip.z-eye.z)/ray.z;
        if (z > hit.a) { continue; }
        vec3 p = eye+z*ray-tip.xyz;
        if (p.y < -0.191) { continue; }
        float width = 0.191+0.212*p.y;
        float x = p.x+0.231*sin(2.36*p.y+t)+0.109*p.y;
        if (abs(x) > 2.49*width) { continue; }
        vec2 q = vec2(x/max(width,0.89),1.541*log(1.1+p.y));
        vec2 shift = vec2(0.871*sin(t),0.67*cos(t));
        float eddy = hazeNoise(q*1.581+shift);
        float plume = hazeNoise(q*3.9+vec2(1.731*eddy)+shift*2.0);
        float depth = smoothstep(0.14,0.47,eddy*0.68+plume*0.51-0.249*sq(x/width));
        float strength = smoothstep(-0.183,0.114,p.y)*depth*smoothstep(0.0,1.28,hit.a-z);
        vec3 cloud = vec3(0.002,0.016,0.039)*(0.11+0.71*plume);
        cloud += vec3(0.087,0.221,0.391)*sq(1.0-depth)*eddy;
        col = mix(col,cloud,strength*0.853);
    }
    return col;
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float t = tau();
    float floorT = hitBed(eye,ray);
    vec4 hit = ribs(eye,ray,floorT);
    hit = spire(eye,ray,hit);
    vec3 p = eye+hit.a*ray;
    vec3 color = vec3(0.0);
    if (hit.a < floorT) {
        color = marine(ivory(p,hit.xyz,ray,hit.a,t),hit.a);
    } else if (floorT < 98.0) {
        color = marine(gravel(p,ray,t,floorT),floorT);
    } else {
        float top = seaHit(eye/2.75,ray)*2.75;
        color = deep(eye+ray*top,ray,top);
        hit.a = min(hit.a,mix(top,min(99.0,(9.504-eye.y)/max(0.02,ray.y)),smoothstep(32.73,38.63,top)));
    }
    vec4 object = colonies(eye,ray,vec4(color,hit.a),t);
    vec3 ambient = ink(eye,ray,object,t);
    return vec4(ambient+daylight(uv,object.a),object.a);
}

void main() { fragColor = draw(v_texCoord); }

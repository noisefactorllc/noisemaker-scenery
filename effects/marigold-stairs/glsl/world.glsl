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
uniform float turquoise;
uniform float sunlight;
uniform float focus;
uniform float motes;
uniform highp sampler2D stoneTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D tilesTex;
uniform highp sampler2D rigTex;
uniform highp sampler2D binsTex;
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

float phase() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = phase();
    return vec3(-1.191+1.317*(travel-0.5),1.231+0.387*(altitude-0.5),1.431*(approach-0.5)+0.111*sin(t*2.0));
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    float portrait = 1.0-smoothstep(0.661,1.491,resolution.x/resolution.y);
    vec2 gate = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.281);
    vec2 yz = turn(vec2(gate.y,1.071-0.283*portrait),-0.171+0.031*cos(t));
    vec2 xz = turn(vec2(gate.x,yz.y),0.071+0.041*sin(t)-0.111*portrait);
    return normalize(vec3(xz.x,yz.x,max(0.001,xz.y)));
}

vec4 mineral(vec2 p) {
    vec2 q = abs(fract(p/14.0)*2.0-vec2(1.0));
    return texelFetch(stoneTex,ivec2(q*895.99),0);
}
vec3 sunshine() { return normalize(vec3(-0.73,0.91,-0.37+0.11*cos(phase()))); }

vec3 limestone(vec3 p, vec3 n, vec3 ray, vec2 tex, float ornament) {
    vec4 grain = mineral(tex*2.211);
    vec4 vein = mineral(tex*0.611);
    vec2 field = tex*vec2(1.337,2.031);
    field.x += 0.431*floor(field.y);
    vec2 rim = abs(fract(field)-vec2(0.5));
    float crack = smoothstep(0.451,0.497,max(rim.x,rim.y)+0.159*(grain.y-0.5));
    float tone = hashCell(floor(field));
    float face = 1.0-0.49*crack;
    vec3 sandstone = mix(vec3(0.431,0.159,0.041),vec3(0.911,0.531,0.231),0.391*tone+0.811*vein.x);
    if (ornament>0.5) {
        vec2 unit = fract(tex*vec2(4.171,4.171))-vec2(0.5);
        float spike = atan(unit.y,unit.x);
        float rose = length(unit)+0.039*cos(8.0*spike);
        float detail = 0.31*bell((rose-0.271)*47.1)+0.41*bell((rose-0.411)*37.1);
        face = 1.311-detail-0.123*crack;
    }
    float damp = 1.0-smoothstep(-0.231,0.761,p.y+0.51*(vein.y-0.5));
    vec3 base = mix(sandstone,vec3(0.047,0.119,0.051),damp);
    base *= face*(0.391+0.591*vein.y+0.561*grain.z)*(0.531+0.871*grain.y);
    vec3 tangent = normalize(cross(n,vec3(0.711,0.411,0.299)));
    vec3 b = cross(n,tangent);
    vec3 rough = normalize(n+0.541*(grain.y-0.5)*tangent+0.417*(grain.x-0.5)*b+0.191*(grain.z-0.5)*vec3(1.0));
    vec3 sun = sunshine();
    float incident = sat(dot(rough,sun));
    vec3 entry = p+sun*((9.711-p.y)/sun.y);
    vec4 canopy = mineral(entry.xz+vec2(0.137*sin(phase()),0.119*cos(phase())));
    float shaft = smoothstep(-13.71,-9.971,entry.x);
    shaft = mix(0.11,1.0,shaft)*smoothstep(0.251,0.619,canopy.x+0.071*canopy.y);
    float interior = 1.0-smoothstep(16.1,19.9,p.z);
    float bounce = 0.317+0.61*sat(0.59+n.y);
    vec3 sky = vec3(0.319,0.351,0.391)*bounce;
    vec3 c = base*(sky+vec3(0.281,0.159,0.067))*(0.471+0.717*interior);
    c += base*vec3(4.371,3.031,1.911)*incident*shaft*(0.211+1.317*sunlight)*interior;
    c += vec3(0.719,0.291,0.041)*pow(sat(dot(reflect(ray,rough),sun)),31.0)*shaft;
    vec2 lace = tex*0.591+vec2(0.171*sin(phase()),0.191*cos(phase()));
    vec4 whirl = mineral(0.7*lace);
    float caustic = mineral(lace+0.217*whirl.xy).w;
    caustic *= 0.311+1.211*whirl.x;
    float low = (1.0-smoothstep(0.071,0.399,p.y))*smoothstep(4.51,8.31,p.z);
    float reach = exp(-max(0.0,p.y)*0.971);
    c += vec3(0.017,0.511,0.391)*(0.071+1.731*caustic)*reach*(0.061+0.871*turquoise)*(1.0-interior+low*interior*0.281);
    return c;
}
vec3 skyAt(vec3 ray) {
    vec3 sun = sunshine();
    float wisps = fbm(ray.xy*vec2(3.91,11.17));
    return vec3(0.117,0.731,1.371)*(0.631+0.491*wisps)+vec3(0.311,0.331,0.241)*pow(sat(dot(ray,sun)),3.7);
}
// Clip each staircase strip to its depth interval before stepping through treads.
vec4 stairwell(vec3 eye, vec3 ray, vec4 prior) {
    vec4 hit = prior;
    vec3 normal = vec3(0.0);
    float reach = hit.w;
    float bevel = 0.0;
    float side = sign(ray.x);
    float vx = max(abs(ray.x),0.00001);
    float vz = max(ray.z,0.00001);
    for (int i = 0; i<4; i++) {
        float id = float(i);
        float front = 4.211+1.191*id;
        float t = (front-side*eye.x)/vx;
        if (t>reach) { break; }
        float stopT = min(min(reach,t+1.191/vx),(21.117-eye.z)/vz);
        float ht = 2.691*id;
        for (int j = 0; j<24; j++) {
            if (t>=stopT) { break; }
            vec3 p = eye+t*ray;
            float index = floor((p.z+3.211)/0.407);
            float unit = 24.0*fract((index+12.0*id)/24.0);
            float stepN = min(unit,24.0-unit);
            float y = ht+0.379+0.211*stepN;
            if (i==3) { y = 9.471; }
            float next = min(stopT,((index+1.0)*0.407-3.211-eye.z)/vz);
            float top = (eye.y-y)/max(-ray.y,0.000001);
            vec3 n = vec3(-side,0.0,0.0);
            if (j!=0) { n = vec3(0.0,0.0,-1.0); }
            float d = t;
            if (p.y>y) {
                if (ray.y<0.0 && top>=t && top<next) {
                    d = top;
                    n = vec3(0.0,1.0,0.0);
                } else { t = next+0.000031; continue; }
            }
            normal = n;
            reach = d;
            bevel = 1.0-smoothstep(0.0011,0.031,abs(y-eye.y-d*ray.y));
            break;
        }
    }
    // Broad landing descending from the viewer's left.
    for (int j = 0; j<6; j++) {
        float k = float(j);
        vec3 hi = vec3(-3.211+k*0.791,1.047-0.199*k,4.471-k*0.091);
        vec3 lo = vec3(-4.271,-0.291,0.217);
        vec3 inv = vec3(1.0)/(ray+vec3(0.0000001));
        vec3 a = (lo-eye)*inv;
        vec3 b = (hi-eye)*inv;
        vec3 nearP = min(a,b);
        vec3 farP = max(a,b);
        float d = max(max(nearP.x,nearP.y),nearP.z);
        if (d<=0.0 || d>=reach || d>min(min(farP.x,farP.y),farP.z)) { continue; }
        reach = d;
        normal = vec3(0.0,1.0,0.0);
        if (d==nearP.x) { normal = vec3(-sign(ray.x),0.0,0.0); }
        if (d==nearP.z) { normal = vec3(0.0,0.0,-1.0); }
        vec3 q = eye+ray*d;
        bevel = (1.0-smoothstep(0.003,0.027,hi.x-q.x))*(1.0-smoothstep(0.003,0.027,hi.y-q.y));
    }
    if (reach>=hit.w) { return hit; }
    vec3 p = eye+reach*ray;
    vec2 uv = p.zy;
    if (normal.y>0.5) { uv = p.zx; }
    if (normal.z< -0.5) { uv = p.xy; }
    vec3 c = limestone(p,normal,ray,uv,0.0);
    if (p.z<=4.471 && normal.y>0.5 && p.x<0.8) {
        float j = round((1.047-p.y)/0.199)-1.0;
        if (j>=0.0 && j<4.0) {
            float shadow = 0.0;
            for (int i = 0; i<20; i++) {
                vec4 bead = texelFetch(rigTex,ivec2(20*int(j)+i,18),0);
                vec2 shift = vec2(0.711,0.37)*bead.w;
                vec2 d = p.xz-bead.xz-shift;
                shadow = max(shadow,exp(-dot(d,d)*0.519/(bead.w*bead.w)));
            }
            c *= 1.0-0.771*shadow;
            if (j==0.0) {
                float d = min(length(p.xz-vec2(-2.937,3.391)),length(p.xz-vec2(-2.62,3.172)));
                c *= 0.371+0.629*smoothstep(0.051,0.191,d);
            }
        }
    }
    if (normal.y<0.5) { c *= 0.691; }
    return vec4(c*(1.0+0.911*bevel),reach);
}

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));

    vec2 q = ray.xy/(abs(ray.xy)+vec2(max(0.00001,ray.z)));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(40.0,32.0))),ivec2(0),ivec2(79,63));
    if (eye.y<0.001) { cell.y += 64; }
    for (int g = 0; g<3; g++) {
        vec4 words = texelFetch(tilesTex,cell+ivec2(80*g,0),0);
        if (dot(vec4(1.0),words)<0.5) { continue; }
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j < 20; j++) {
                if (bits==0u) { break; }
                int i = 80*g+20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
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
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    }
    return best;
}

vec4 eaves(vec3 eye, vec3 ray, vec4 prior) {
    vec3 hit = trace(eye,ray,prior.w);
    if (hit.y<0.0) { return prior; }
    vec3 p = eye+ray*hit.x;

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

    vec2 tex = p.xy;
    if (edge.x<min(edge.y,edge.z)) { tex = p.zy; }
    if (edge.y<min(edge.x,edge.z)) { tex = p.xz; }
    float uCarve = tex.x*3.711;
    float vCarve = tex.y*4.711;
    float fret = sin(6.28318*uCarve)*cos(6.28318*vCarve);
    vec3 carved = normalize(normal+vec3(0.237*sin(57.11*tex.x),0.217*fret,0.0));
    vec3 c = limestone(p,carved,ray,tex,1.0);
    float trim = smoothstep(0.81,0.951,max(abs(st.x*st.z),max(abs(st.y*st.z),abs(st.x*st.y))));
    float inner = 0.71+0.19*cos(17.91*tex.x+sin(13.71*tex.y));
    c *= (0.581+0.571*inner+trim)*(0.937+0.151*normal.y);
    if (key==3.0) { c *= 0.891; }
    return vec4(c,hit.x);
}

vec4 rigging(vec3 ray, vec4 bg, int mirror, float clipT) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    float nearest = bg.a+clipT;
    vec3 eye = camera();
    if (mirror>0) { eye.y = -eye.y; cell.y += 46; }
    vec3 normal = vec3(0.0,1.0,0.0);
    vec3 point = vec3(0.0);
    float seed = 0.0;
    int kind = -1;
    for (int i = 0; i < 18; i++) {
        vec4 words = texelFetch(binsTex,cell+ivec2(56*i,0),0);
        if (dot(vec4(1.0),words)<0.5) { continue; }
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                int k = 20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 a = texelFetch(rigTex,ivec2(k,2*i),0);
                vec4 b = texelFetch(rigTex,ivec2(k,2*i+1),0);
                a -= vec4(eye,0.0);
                b -= vec4(eye,0.0);
                float tip = b.w;

                vec3 axis = b.xyz-a.xyz;
                vec3 proj = axis-ray*dot(ray,axis);
                float s = sat(-dot(proj,a.xyz)/max(0.000001,dot(proj,proj)));
                vec3 c = a.xyz+s*axis;
                float d = dot(ray,c);
                float w = mix(a.w,tip,s);
                vec3 delta = ray*d-c;
                float h = w*w-dot(delta,delta);
                if (h>0.0 && d-w < nearest && d > 0.1) {
                    if (i<10 || (i>=10 && k>1 && (k-2)%13>0 && (k-2)%13!=2)) {
                        vec3 uvw = eye+ray*(d-sqrt(h));
                        vec4 bud = mineral(8.31*(uvw.xy+0.731*uvw.zy));
                        float dimple = 0.31*bud.y;
                        if (i>=10) {
                            vec2 leafUV = (uvw.xy+0.69*uvw.zy)*11.117;
                            vec2 l = fract(leafUV)-vec2(0.5);
                            float tips = dot(l,l)*1.41;
                            dimple = 1.43*tips-0.11+1.391*(bud.x-0.391)+0.31*bud.y;
                        }
                        h -= dimple*w*w;
                        if (h<=0.0) { continue; }
                    }
                    float hit = d-sqrt(h);
                    if (hit < nearest && hit>clipT) {

                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = eye+ray*hit;
                        seed = hashCell(vec2(float(i),float(k)));
                        kind = i;
                        if (i>=10 && (k<=1 || (k-2)%13==0 || (k-2)%13==2)) { kind = 20; }
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }
    vec4 grain = mineral(point.xy*8.0+point.z*vec2(0.47,3.711));
    float wrap = sat(0.5+0.5*dot(normal,sunshine()));
    float glow = smoothstep(0.19,0.79,normal.y+0.317*grain.y);
    vec3 tint = vec3(0.431,0.279,0.091);
    if (kind==20) {
        tint *= (0.211+grain.x)*vec3(0.691,0.541,0.411);
    } else if (kind>=10) {
        tint = mix(vec3(0.019,0.051,0.003),vec3(0.297,0.481,0.071),sat(0.719*seed+grain.x-0.371));
        tint *= (0.591+glow*1.871)*(0.319+grain.y*grain.y*3.51);
    } else {
        float a = atan(normal.y,normal.x);
        float pleat = sin(11.0*a+21.0*normal.z+seed*41.0+11.0*grain.x);
        float petal = sin(41.0*normal.z+3.191*pleat+17.0*grain.y);
        float floret = sat(0.411+0.329*pleat+0.271*petal+0.531*(grain.y-0.5));
        float gold = smoothstep(0.47,0.54,0.57*seed+0.43*sin(point.x*4.117+point.z+float(kind)));
        tint = mix(vec3(1.381,0.109,0.001),vec3(1.571,0.871,0.017),gold);
        tint *= 0.181+1.491*floret;
        tint += vec3(0.319,0.079,0.011)*floret;
    }
    vec3 c = tint*(0.371+3.211*wrap*wrap+1.171*glow);
    return vec4(c,nearest-clipT);
}

// Recessed courts and cusped sandstone openings. A column has a flared foot,
// incised shaft, bell capital and springing, repeated on deeper galleries.
float pierRadius(float y) {
    float radius = 0.127+0.017*cos(y*2.731);
    radius += 0.071*(1.0-smoothstep(0.47,0.611,y));
    radius += 0.093*(1.0-smoothstep(0.113,0.211,y));
    radius += 0.097*smoothstep(1.371,1.717,y);
    radius += 0.039*bell((y-0.51)*44.1)+0.057*bell((y-1.651)*29.11);
    return radius;
}
float opening(vec2 q) {
    float x = abs(q.x);
    float y = q.y;
    float col = 1.263-x-pierRadius(y);
    float rise = max(y-1.891,0.0);
    if (rise<=0.0) { return col; }
    float a = atan(rise,x);
    float crown = 1.011-0.071*abs(sin(9.0*a));
    return min(col,crown-length(vec2(x,rise)));
}
vec4 court(vec3 eye, vec3 ray, float limit) {
    float depth = limit;
    vec3 c = vec3(0.0);
    for (int i = 0; i<5; i++) {
        float k = float(i);
        float z = 16.731+2.141*k;
        float t = (z-eye.z)/max(0.00001,ray.z);
        if (t>=limit) { break; }
        vec3 p = eye+ray*t;
        float width = 3.911;
        if (i>=2) { width = 9.311; }
        if (abs(p.x)>width || p.y>9.711+0.811*smoothstep(1.0,2.0,k)) { continue; }
        float ly = max(0.0,p.y);
        float tier = min(2.0,floor(ly/3.211));
        float y = ly-tier*3.211;
        float col = clamp(floor(p.x/2.526+0.5),-1.0,1.0);
        if (i>=2) { col = floor(p.x/2.526+0.5); }
        vec2 q = vec2(p.x-col*2.526,y);
        float arch = opening(q);
        vec3 n = vec3(0.0,0.0,-1.0);
        float carved = 0.0;
        if (i==4 || (i>=2 && tier==2.0)) { arch = -0.51; }
        if (arch>0.0) {
            vec2 farP = q+ray.xy*(0.491/ray.z);
            if (opening(farP)>0.0) { continue; }
            float lo = 0.0;
            float hi = 0.491/ray.z;
            for (int j = 0; j<5; j++) {
                float s = (lo+hi)*0.5;
                if (opening(q+s*ray.xy)>0.0) { lo=s; } else { hi=s; }
            }
            t += hi;
            p = eye+ray*t;
            vec2 at = q+hi*ray.xy;
            float h = opening(at);
            vec2 grad = vec2(opening(at+vec2(0.011,0.0))-h,opening(at+vec2(0.0,0.011))-h);
            n = normalize(vec3(grad,-0.00031));
            carved = 1.0;
        } else if (i<4) {
            float offset = abs(q.x)-1.263;
            if (y<1.891) {
                n = normalize(vec3(sign(q.x)*offset/pierRadius(y),0.0,-1.0));
            }
            float band = abs(arch+0.119);
            float relief = bell(band*41.11)+0.619*bell((band-0.069)*87.1);
            n = normalize(n+vec3(0.39*relief,0.47*sin(57.11*y)*smoothstep(1.439,1.711,y),0.0));
            if (y>1.431 || y<0.411) { carved = 1.0; }
        }
        if (t>=limit) { continue; }
        vec2 tex = p.xy+vec2(0.61,0.047)*p.z;
        c = limestone(p,n,ray,tex,carved);
        float shaft = 0.571+0.431*bell((abs(q.x)-1.263)*11.71);
        float upper = smoothstep(1.57,2.111,y);
        c *= mix(shaft,1.0,upper);
        float rim = bell((arch+0.037)*73.17)+0.591*bell((arch+0.131)*81.17);
        c *= 1.0+rim*0.931;
        c *= 1.0-0.61*bell((y-2.931)*13.111);
        if (i==0) { c *= 1.613; }
        if (abs(p.x)>3.87 && i<4) { c *= 0.59; }
        depth = t;
        break;
    }
    if (depth>=limit) { c = skyAt(ray); }
    return vec4(c,depth);
}
vec4 vista(vec3 eye, vec3 ray, float limit) {
    vec4 hit = stairwell(eye,ray,vec4(vec3(0.0),limit));
    hit = eaves(eye,ray,hit);
    if (eye.z+ray.z*hit.w>=16.731) {
        vec4 wall = court(eye,ray,hit.w);
        if (wall.w<hit.w || hit.w>=limit) { hit = wall; }
    } else if (hit.w>=limit) { hit = vec4(skyAt(ray),limit); }
    return hit;
}

// Paired diyas on the landing, polished lower bowl with a pool of oil.
vec3 lamp(float k) {
    return vec3(-2.937+0.317*k,0.848,3.391-0.219*k);
}
vec4 lamps(vec3 eye, vec3 ray, vec4 hit) {
    vec4 nearest = hit;
    vec3 light = vec3(0.0);
    for (int j = 0; j<2; j++) {
        float id = float(j);
        vec3 base = lamp(id);
        vec3 o = eye-base;
        float nearT = dot(-o,ray);
        if (nearT>nearest.w+0.43 || length(o+ray*nearT)>0.391) { continue; }
        vec3 centre = vec3(0.0,0.091,0.0);
        vec3 scale = vec3(1.0,1.381,1.0);
        vec3 d = scale*ray;
        vec3 v = scale*(o-centre);
        float a = dot(d,d);
        float b = dot(d,v);
        float disc = b*b-a*(dot(v,v)-0.131*0.131);
        if (disc>=0.0) {
            float t = (-b-sqrt(disc))/a;
            float cap = (centre.y-o.y)/min(ray.y,-0.00001);
            float t1 = (sqrt(disc)-b)/a;
            bool inside = t<cap;
            t = max(t,cap);
            if (t<t1 && t>0.0 && t<nearest.w) {
                vec3 pt = o+ray*t;
                vec3 n = normalize((pt-centre)*scale*scale);
                float lip = bell((pt.y-0.081)*157.0)+bell((pt.y-0.031)*219.0);
                vec3 patina = vec3(0.741,0.231,0.051)*(0.121+lip*1.317+1.317*pow(sat(dot(n,sunshine())),11.0));
                if (inside) { patina = vec3(0.117,0.031,0.009)+vec3(2.111,0.651,0.191)*smoothstep(0.113,0.124,length(pt.xz)); }
                float angle = atan(pt.x,pt.z);
                float dotwork = bell((pt.y-0.061-0.009*cos(23.0*angle))*291.0);
                patina += vec3(1.511,0.511,0.129)*dotwork;
                if (!inside) { patina *= 0.211+1.471*mineral(pt.xy*17.11+pt.zy*11.31).y; }
                nearest = vec4(patina,t);
            }
        }
        vec3 fire = o-vec3(0.051,0.137,-0.021);
        float depth = dot(-fire,ray);
        vec3 rel = fire+depth*ray;
        float flicker = sin(13.0*phase()+id*4.21)+0.57*sin(19.0*phase());
        if (depth<nearest.w+0.219) {
            float visibility = smoothstep(-0.219,0.027,nearest.w-depth);
            rel.x -= 0.111*rel.y*flicker;
            float radius = max(0.003,0.011-0.131*rel.y);
            float hot = dot(rel.xz,rel.xz)/(radius*radius)+sq(rel.y/(0.057+0.007*flicker));
            light += vec3(6.771,3.711,0.911)*exp(-hot*0.719)*smoothstep(-0.046,-0.027,rel.y)*visibility;
            light += vec3(0.471,0.091,0.007)*exp(-dot(rel,rel)*101.91)*visibility;
        }
    }
    return vec4(nearest.rgb+light,nearest.w);
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float level = min(71.0,eye.y/max(0.00001,-ray.y));
    vec4 hit = vista(eye,ray,level);
    hit = rigging(ray,hit,0,0.0);
    if (ray.x<0.0) { hit = lamps(eye,ray,hit); }
    vec3 c = hit.rgb;
    if (hit.w>=level && level<71.0) {
        vec3 p = eye+level*ray;
        float t = phase();
        vec4 m = mineral(p.xz*0.711+vec2(0.171*cos(t),0.111*sin(t)));
        vec4 s = mineral(p.xz*vec2(0.311,2.317)-vec2(0.071*cos(t),0.137*sin(t)));
        vec3 n = normalize(vec3(0.071*(m.y-0.5),1.0,0.107*(s.y-0.5)));
        vec3 r = reflect(ray,n);
        r.y = max(0.001,r.y);
        r = normalize(r);
        float cut = eye.y/r.y;
        vec3 src = vec3(eye.x,-eye.y,eye.z)+r*cut+vec3(0.0,0.0001,0.0);
        vec4 other = vista(src,r,71.0);
        vec3 reflected = rigging(r,other,1,cut).rgb;
        float fresnel = 0.211+0.771*pow(sat(1.0+dot(n,ray)),4.11);
        vec3 pool = mix(vec3(0.013,0.091,0.079),vec3(0.009,0.291,0.251),turquoise);
        pool *= 0.37+0.671*m.x;
        pool += vec3(0.377,1.711,0.719)*mineral(0.581*p.xz+m.xy*0.197+vec2(0.211*sin(t),0.137*cos(t))).w*exp(-0.27*max(p.z-3.3,0.0));
        c = mix(pool,reflected,fresnel);
    }
    // Sun shafts shaped by gaps in the canopy.
    vec3 light = sunshine();
    float span = min(hit.w,17.0);
    float shafts = 0.0;
    for (int j = 0; j<9; j++) {
        float d = span*(float(j)+0.5)/9.0;
        vec3 q = eye+ray*d;
        vec3 entry = q+light*((9.71-q.y)/light.y);
        vec4 strand = mineral(0.591*entry.xz+vec2(0.071*sin(phase()),0.081*cos(phase())));
        float col = smoothstep(0.427,0.731,strand.x+0.21*strand.y)*bell((entry.x+9.411)*0.691);
        shafts += col*bell((entry.z-7.17)*0.41)*smoothstep(1.171,5.11,q.y);
    }
    c += vec3(1.671,1.019,0.331)*shafts*sunlight*span*0.0171;
    return vec4(c,hit.w);
}

void main() { fragColor = draw(v_texCoord); }

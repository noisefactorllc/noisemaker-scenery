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
uniform float wind;
uniform float spray;
uniform float daylight;
uniform float caustics;
uniform float breakers;
uniform float cloudsHigh;
uniform float focus;
uniform highp sampler2D seaTex;
uniform highp sampler2D coralTex;
uniform highp sampler2D peaksTex;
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

float tau() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    return vec3(2.71*(travel-0.5),0.797+0.646*altitude+0.117*sin(4.0*t),2.7*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.61,1.4,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.11);
    p = turn(p,0.021*sin(3.0*t)+0.015*sin(t));
    vec2 yz = turn(vec2(p.y,0.941-0.303*tall),0.031+0.017*sin(t)+0.011*sin(5.0*t)-0.142*tall);
    vec2 xz = turn(vec2(p.x,yz.y),0.179*(travel-0.5)+0.067*sin(t)-0.251*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec4 vessel(int i, float t) {
    float f = float(i);
    float a = hashCell(vec2(3.0,f));
    float b = hashCell(vec2(7.0,f));
    float z = 47.0+12.71*(f-2.0)+23.0*a;
    float x = z*(0.537+0.081*(f-2.0))+5.1*sin(t*2.0+f);
    float yaw = 0.33+0.151*b;
    if (i == 0) {
        x = 1.69+0.419*sin(t)+0.314*sin(2.0*t);
        z = 8.071+0.361*sin(2.0*t)+0.441*cos(t);
        yaw = -0.224+0.116*sin(t+0.21);
    }
    if (i == 1) {
        x = -12.31+1.671*sin(t+0.39);
        z = 23.61+2.35*sin(t*2.0+1.7);
        yaw = 0.51+0.28*cos(t);
    }
    return vec4(x,0.039*sin(4.0*t+f)+0.021*cos(7.0*t+3.0*f),z,yaw);
}
vec3 boatRay(vec3 p, vec4 boat, float a) {
    vec2 q = turn(p.xz,-boat.w);
    return vec3(turn(vec2(q.x,p.y),a),q.y);
}
vec2 edges(float v) {
    return vec2(-2.34+4.951*v+0.294*v*(1.0-v),0.919+0.481*v+1.211*v*v*v+0.201*v*(1.0-v));
}
float tension(float u, float v) {
    return 0.481+((0.246+0.117*v)*(1.0-v))*4.0*u*(1.0-u);
}
float panel(float u, float v, float t) {
    float s = sin(3.142*u)*(1.0-v);
    return -s*(0.277+0.264*wind+0.037*sin(t*4.0+v*7.419))-0.21*v;
}
// Invert the billowing surface in boat space. The seams, batten ends,
// rope trim and woven band follow the sail as it fills and goes slack.
vec4 cloth(vec3 o, vec3 d, vec4 h, int i, float t) {
    if (abs(d.z) < 0.012) { return h; }
    float dist = -o.z/d.z;
    vec2 p = o.xy+d.xy*dist;
    if (p.y < -0.187 || p.y > 5.13 || abs(p.x) > 3.74 || dist > h.a+1.84 || dist < 0.0) { return h; }
    float v = sat((p.y-0.59)*0.2695);
    float u = 0.5;
    for (int k = 0; k < 4; k++) {
        vec2 ab = edges(v);
        u = sat((p.x-ab.x)/max(0.001,ab.y-ab.x));
        dist = (panel(u,v,t)-o.z)/d.z;
        p = o.xy+d.xy*dist;
        v = sat((p.y-tension(u,v))*0.2695);
    }
    vec2 edge = edges(v);
    float y = p.y-tension(u,v)-3.71*v;
    float margin = min(p.x-edge.x,edge.y-p.x);
    float trim = min(margin,3.71*v);
    if (y > 0.012 || y < -0.012 || margin < -0.013 || dist < 0.01 || dist >= h.a) { return h; }
    float a = v+0.032*sin(v*6.28+0.73*u);
    float band = abs(a-0.261);

    vec3 base = vec3(3.371,0.151,0.008);
    if (i == 1) { base = vec3(3.271,1.113,0.019); }
    if (i > 1) { base = mix(vec3(1.41,0.011,0.013),vec3(2.41,0.971,0.089),hashCell(vec2(float(i),9.0))); }
    vec3 pearl = vec3(3.18,2.176,1.06);
    if ((u > 0.891 || abs(v-0.841) < 0.034 || v > 0.941) && i != 1) { base = pearl; }
    float seam = abs(fract(12.0*u)-0.5);
    float batten = abs(fract(6.0*v+0.5)-0.5);
    float weave = noise2(vec2(457.0*u,331.0*v));
    float fold = noise2(vec2(u*58.0+v*0.631,5.81*v));
    float light = 0.613+0.41*sin(u*3.1415)+0.31*fold+0.193*(weave-0.5);
    light *= 0.83+0.27*smoothstep(0.0,0.437,seam);
    light *= 0.59+0.41*(1.0-smoothstep(0.437,0.497,seam));
    vec3 paint = base;
    if (band < 0.108 && u < 0.891) {
        vec2 tile = vec2(8.0*u,(a-0.261)*7.41);
        if (band > 0.079) { tile *= 3.0; }
        vec2 q = abs(fract(tile+vec2(0.0,0.5))-vec2(0.5));
        float diamond = q.x+q.y;
        float petal = abs(length(vec2(min(q.x,q.y)*2.71,max(q.x,q.y)-0.26))-0.163);
        float gold = 1.0-smoothstep(0.022,0.043,min(abs(diamond-0.51),min(petal,abs(q.x-q.y)*3.1)));
        if (band > 0.101 || abs(band-0.08) < 0.006) { gold = 1.0; }
        paint = mix(vec3(0.286,0.026,0.008),pearl*0.88,gold);
    }
    float shirr = noise2(vec2(211.0*u,6.41*v+fold*0.591));
    paint *= light*(0.736+0.47*shirr+0.13*weave);
    paint += vec3(1.047,0.316,0.031)*sq(sq(1.0-u))*sat(1.71-2.0*v);
    paint *= 1.0-0.411*bell(19.17*(batten-0.013));
    if (batten < 0.024 || trim < 0.028) {
        float m = min(trim*31.0,batten*33.0);
        paint = vec3(0.221,0.043,0.014)*(0.41+0.72*weave)+vec3(1.0,0.63,0.31)*bell(4.0*(m-0.316));
        if (seam > 0.377) { paint = mix(paint,pearl,0.574); }
    }
    return vec4(paint,dist);
}
vec3 timber(vec3 p, vec3 n, vec3 ray) {
    float grain = noise2(vec2(p.x*6.37,(p.y+p.z)*167.91));
    float light = sat(dot(n,vec3(0.71,0.63,-0.286)));
    vec3 dark = vec3(0.044,0.014,0.009);
    vec3 varnish = vec3(0.621,0.113,0.021);
    vec3 wood = mix(dark,varnish,sq(sq(grain)))*(0.14+1.6*light);
    vec3 r = reflect(ray,n);
    return wood+vec3(0.017,0.071,0.117)*(0.11+0.72*sat(r.y))+vec3(2.73,2.31,1.73)*pow(sat(dot(r,normalize(vec3(0.84,0.59,0.11)))),73.0);
}
vec4 hull(vec3 eye, vec3 d, vec4 h, int i) {
    vec3 o = eye;
    vec3 scale = vec3(3.68,0.304,0.44);
    if (i == 1) {
        o += vec3(1.48,0.071,2.018);
        scale = vec3(1.617,0.189,0.161);
    }
    vec3 ta = (-scale*vec3(1.0,2.46,1.0)-o)/d;
    vec3 tb = (scale*vec3(1.0,2.46,1.0)-o)/d;
    vec3 front = min(ta,tb);
    vec3 back = max(ta,tb);
    float z = max(0.001,max(front.x,max(front.y,front.z)));
    float end = min(h.a,min(back.x,min(back.y,back.z)));
    for (int k = 0; k < 18; k++) {
        if (z > end) { break; }
        vec3 p = o+z*d;
        float f = p.x/scale.x;
        float up = 0.584*f*f+0.783*sq(f*f);
        float y = p.y/scale.y-up;
        float taper = 1.0-0.903*sq(f);
        vec2 q = vec2(y,p.z/scale.z/taper);
        float r = length(q);
        float tip = 1.0-smoothstep(0.803,1.0,abs(f));
        float gap = max(r-1.0,max(y-0.85,0.81-y-1.93*tip));
        if (gap < 0.012) {
            vec3 n = normalize(vec3(-f*q.x*0.22,q.x,q.y/taper));
            if (y > 0.831) { n = normalize(vec3(-0.29*f,1.0,0.0)); }
            vec3 c = timber(p,n,d);
            if (y > 0.595) { c = c*2.041+vec3(0.534,0.157,0.036)*(0.17+1.26*sat(n.y)); }
            if (y > 0.819) { c = mix(c,vec3(0.051,0.023,0.011),1.0-smoothstep(0.267,0.419,abs(q.y))); }
            return vec4(c,z);
        }
        z += max(0.003,0.631*gap*min(scale.y,taper*scale.z));
    }
    return h;
}
vec4 spar(vec3 o, vec3 d, vec4 h, vec3 a, vec3 b, float r) {
    vec3 axis = b-a;
    vec3 p = a-o;
    vec3 proj = axis-d*dot(d,axis);
    float u = sat(-dot(p,proj)/max(dot(proj,proj),0.00001));
    vec3 v = p+axis*u;
    float z = dot(v,d);
    vec3 delta = z*d-v;
    float gap = r*r-dot(delta,delta);
    if (gap < 0.0 || z > h.a+r) { return h; }
    float dist = z-sqrt(gap);
    vec3 n = normalize(dist*d-v);
    vec3 c = timber(o+dist*d,n,d)*1.71;
    if (u < 0.14 || u > 0.86) { c = vec3(0.96,0.569,0.183)*(0.317+0.341*sin(u*199.7)+0.616*sat(n.y)); }
    if (dist > h.a || dist <= 0.0) { return h; }
    return vec4(c,dist);
}
vec4 regatta(vec3 eye, vec3 ray, vec4 scene, float t, int count) {
    vec4 hit = scene;
    for (int i = 0; i < 9; i++) {
        if (i >= count) { break; }
        vec4 boat = vessel(i,t);
        vec3 w = boat.xyz-eye;
        float mid = dot(w,ray);
        vec3 delta = w-mid*ray;
        if (mid > hit.a+5.81 || dot(delta,delta) > 32.1) { continue; }
        float rock = 0.026*sin(t*4.0+float(i)*2.311)+0.019*sin(2.0*t);
        vec3 o = boatRay(-w,boat,rock);
        vec3 d = boatRay(ray,boat,rock);
        vec4 obj = vec4(vec3(0.0),hit.a);
        obj = cloth(o,d,obj,i,t);
        obj = hull(o,d,obj,0);
        if (i < 2) {
            obj = hull(o,d,obj,1);
            for (int k = 0; k < 2; k++) {
                float x = float(k)*1.99-2.361;
                vec3 a = vec3(x,0.237,0.03);
                vec3 b = vec3(x-0.139,0.41,-1.431);
                vec3 c = vec3(x-0.048,0.047,-2.018);
                obj = spar(o,d,obj,a,b,0.06);
                obj = spar(o,d,obj,b,c,0.059);
            }
            obj = spar(o,d,obj,vec3(0.873,0.14,0.0),vec3(0.871,0.56,0.0),0.043);
            obj = spar(o,d,obj,vec3(-2.32,0.19,0.0),vec3(-2.34,0.58,0.0),0.034);
            obj = spar(o,d,obj,vec3(1.521,0.214,-0.184),vec3(1.563,2.721,-0.131),0.0117);
            obj = spar(o,d,obj,vec3(-3.19,0.443,0.0),vec3(2.611,4.191,-0.21),0.0091);
        }
        if (obj.a < hit.a) {
            hit = vec4(mix(obj.rgb,vec3(0.247,0.627,1.06),1.0-exp(-max(0.0,obj.a-11.1)*0.0064)),obj.a);
        }
    }
    return hit;
}

// A flight of white terns, each banking on a different beat above the lagoon.
vec3 terns(vec2 p, vec3 skyColor, float t) {
    vec3 col = skyColor;
    if (p.y < 0.133 || p.x < 0.249) { return col; }
    for (int i = 0; i < 6; i++) {
        float f = float(i);
        float a = hashCell(vec2(f,6.0));
        float b = hashCell(vec2(f,14.0));
        float phase = t+f*0.57;
        vec2 center = vec2(0.597+0.247*sin(phase)+0.126*b,0.211+0.051*cos(phase)+0.131*a);
        vec2 q = turn(p-center,0.411*cos(phase)+0.31*sin(phase*2.0));
        float size = 0.014+0.009*b;
        q /= size;
        float flap = 0.18+0.26*sin(6.0*t+13.1*b);
        float w = abs(q.x);
        float ridge = w*flap+0.171*sin(3.27*w);
        float d = abs(q.y-ridge)-0.083*(1.0-w*w);
        d = min(d,length(q*vec2(1.0,0.46))-0.097);
        float alpha = (1.0-smoothstep(-0.033,0.027,d))*(1.0-smoothstep(0.931,1.0,w));
        vec3 wing = mix(vec3(0.039,0.079,0.146),vec3(3.071,3.231,2.97),smoothstep(-0.052,0.011,q.y-ridge+0.057));
        col = mix(col,wing,alpha);
    }
    return col;
}

vec3 sky(vec2 p, float t) {
    float h = max(p.y,0.0);
    vec3 c = mix(vec3(0.286,0.811,1.527),vec3(0.006,0.151,0.514),1.0-exp(-5.73*h));
    vec2 q = p+vec2(0.039+0.024*sin(t),0.0);
    float f = fbm(q*8.91+vec2(0.171*sin(t),0.193*cos(t)));
    float g = fbm(q*36.1+vec2(1.61*f));
    float density = (0.159+0.151*cloudsHigh)*bell(4.08*q.x)+0.071+0.141*(f-0.487)+0.091*(g-0.5)+0.041*bell((p.x-0.66)*8.31)-abs(q.y-0.117);
    float tone = sat(0.561+1.281*(q.y-0.201)-density*0.936+1.031*(g-0.417)+0.084*sin(14.3*p.x)+0.177*f);
    vec3 clouds = mix(vec3(0.209,0.376,0.566),vec3(2.031,1.819,1.641),sq(tone));
    float edge = smoothstep(-0.003,0.006,density);
    float light = 0.481*bell((density-0.009)*24.1)*sat(g+q.x)*smoothstep(0.073,0.344,q.y);
    clouds += light*vec3(2.29,1.831,1.47);
    return mix(c,clouds,edge*smoothstep(0.014,0.086,p.y));
}

vec4 relief(vec2 p) {
    vec2 a = p*768.0+vec2(407.5,200.5);
    ivec2 b = ivec2(floor(a));
    if (b.x < 0 || b.y < 0 || b.x >= 767 || b.y >= 383) { return vec4(-0.1); }
    vec2 f = fract(a);
    vec4 lo = mix(texelFetch(peaksTex,b,0),texelFetch(peaksTex,b+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(peaksTex,b+ivec2(0,1),0),texelFetch(peaksTex,b+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}
vec3 jungle(vec3 eye, vec2 p, vec3 c, float t) {
    if (p.y > 0.391 || p.x > 0.33 || p.x < -0.901) { return c; }
    vec3 origin = eye*0.0021+vec3(0.171,0.0,-1.0);
    vec3 d = vec3(p,1.0);
    float z = 0.741;
    for (int i = 0; i < 79; i++) {
        vec3 v = origin+d*z;
        if (v.z > 0.236) { break; }
        vec4 a = relief(v.xz);
        float delta = v.y-a.x;
        if (delta <= 0.0) {
            float low = z-0.009;
            for (int j = 0; j < 4; j++) {
                float mid = 0.5*(z+low);
                vec3 q = origin+d*mid;
                if (q.y < relief(q.xz).x) { z = mid; } else { low = mid; }
            }
            v = origin+d*z;
            a = relief(v.xz);
            vec2 e = vec2(0.0027,0.0);
            vec2 slope = vec2(relief(v.xz-e).x-relief(v.xz+e).x,relief(v.xz-e.yx).x-relief(v.xz+e.yx).x);
            vec3 n = normalize(vec3(slope.x,0.0063,slope.y));
            float lit = sat(dot(n,vec3(0.811,0.56,-0.167)));
            float shadow = 1.0;
            float radius = 0.0031;
            for (int j = 0; j < 8; j++) {
                float caster = relief(v.xz+radius*vec2(0.914,-0.19)).x;
                shadow = min(shadow,smoothstep(-0.166,0.29,0.741+(v.y-caster)/radius));
                radius *= 1.649;
            }
            float foliage = noise2(943.0*vec2(v.x+0.19*v.z,v.y-0.53*v.z));
            vec3 forest = mix(vec3(0.013,0.091,0.011),vec3(0.341,0.386,0.013),sat(a.z+foliage*0.661-0.48));
            vec3 rock = vec3(0.497,0.271,0.136)*(0.38+a.w);
            vec3 land = mix(forest,rock,smoothstep(0.124,0.201,v.y-0.109*n.y+0.069*(foliage-0.5)));
            land *= (0.119+2.079*lit*(0.071+0.887*shadow))*(0.57+0.651*foliage);
            land += vec3(0.011,0.079,0.154)*(0.49+1.72*(z-0.73)+0.71*a.z);
            float belt = fbm((p+vec2(0.029*sin(t),0.0))*vec2(16.3,83.0));
            float fog = smoothstep(0.509,0.904,belt)*bell((p.y-0.126)*21.1)*smoothstep(0.79,1.0,z);
            return mix(land,vec3(1.36,1.913,2.171),fog);
        }
        z += clamp(delta*0.156,0.0037,0.0171);
    }
    return c;
}
vec4 coast(vec3 eye, vec3 d, vec4 back, float t) {
    vec4 hit = back;
    for (int i = 0; i < 14; i++) {
        float f = float(i);
        float a = hashCell(vec2(f,5.0));
        float b = hashCell(vec2(f,42.0));
        float z = 22.1+f*3.04;
        float x = -22.91-0.137*z+1.91*a;
        float height = 5.81+7.31*b;
        float dist = (z-eye.z)/d.z;
        if (dist >= hit.a) { break; }
        vec2 q = eye.xy+dist*d.xy-vec2(x,0.23);
        float u = q.y/height;
        float lean = 1.71+6.071*a+0.89*sin(f*3.19);
        if (abs(q.x-lean) > 6.81 || u < 0.0) { continue; }
        vec2 p = q-vec2(lean,height);
        if (length(p) < 6.31) {
            for (int j = 0; j < 12; j++) {
                float k = float(j);
                float c = hashCell(vec2(k,f));
                float dir = 4.0*fract(0.5*k)-1.0;
                float run = 1.31+4.01*c;
                float s = dir*p.x/run;
                if (s < 0.0 || s > 1.0) { continue; }
                float rise = 2.97-0.971*floor(k*0.5)+0.61*c+0.27*wind*sin(t*2.0+k);
                float y = p.y-s*(rise+1.73*(1.0-s));
                float width = (0.423+0.273*c)*sqrt(4.0*s*(1.0-s));
                float pinna = 61.0*s+y*(1.7+1.331*s)+noise2(vec2(s*17.0,f))*1.64;
                float tooth = fract(pinna);
                width *= 0.19+0.91*noise2(vec2(floor(pinna),k+f));
                if (y < -width || y > width*0.29 || (tooth < 0.136 && abs(y) > 0.041)) { continue; }
                vec3 leaf = mix(vec3(0.004,0.029,0.006),vec3(0.877,0.831,0.057),sq(tooth)*(0.249+1.13*c)*sat(s+0.37+0.331*dir));
                if (abs(y) < 0.039) { leaf = vec3(0.56,0.316,0.071); }
                hit = vec4(leaf,dist);
                break;
            }
        }
        float trunk = q.x-lean*u*(1.561-0.561*u);
        float w = 0.254-0.147*u;
        if (abs(trunk) < w && u < 1.01) {
            float lit = sat(0.37+0.71*trunk/w);
            hit = vec4(vec3(0.871,0.461,0.196)*lit*(0.47+0.29*sin(q.y*33.17)),dist);
        }
    }
    return hit;
}
vec4 island(vec3 eye, vec3 d, float t) {
    vec2 p = d.xy/d.z;
    vec3 c = vec3(0.009,0.194,0.317);
    if (p.y > -0.004) { c = jungle(eye,p,terns(p,sky(p,t),t),t); }
    vec4 hit = vec4(c,500.0);
    if (p.x < -0.216 && p.y < 0.176) {
        float h = -0.079*sat(-p.x-0.241);
        if (p.y > h && p.y < 0.047+0.236*(-p.x-0.26)) {
            float a = fbm(p*91.7);

            if (p.y < h+0.026*sat(-p.x-0.341)+0.001*sin(p.x*23.73)) { hit = vec4(vec3(3.741,2.311,1.09)*(0.267+1.177*a+0.261*noise2(p*397.7)),27.0); }
            else if (p.y < h+smoothstep(0.216,0.604,-p.x)*(0.061+0.041*noise2(vec2(p.x*27.61,1.0))+0.019*noise2(vec2(p.x*93.71,1.0))+0.014*noise2(vec2(p.x*281.7,2.0)))) { hit = vec4(mix(vec3(0.016,0.057,0.011),vec3(0.371,0.471,0.009),sq(sat(2.37*a+0.516*noise2(p*597.0)-0.81))),39.0); }
        }
    }
    if (p.x < -0.061) { hit = coast(eye,d,hit,t); }
    return hit;
}

vec3 swell(vec2 p) {
    vec2 g = fract(p/vec2(12.0,8.0))*vec2(768.0,512.0);
    ivec2 a = ivec2(floor(g));
    ivec2 b = (a+ivec2(1))%ivec2(768,512);
    vec2 f = fract(g);
    vec3 u = mix(texelFetch(seaTex,a,0),texelFetch(seaTex,ivec2(b.x,a.y),0),f.x).xyz;
    vec3 v = mix(texelFetch(seaTex,ivec2(a.x,b.y),0),texelFetch(seaTex,b,0),f.x).xyz;
    return mix(u,v,f.y)*(0.56+0.607*wind);
}

float roller(vec2 p, float t) {
    float across = p.x+1.721+0.21*sin(t*2.0);
    float ridge = p.y-2.071-0.601*sq(across)-0.411*cos(t)-0.079*sin(5.0*across+t*3.0);
    return bell(ridge*4.6)*bell(across*0.81)*breakers;
}
float waveY(vec2 p, float stepX) {
    return swell(p+vec2(stepX,0.0)).x+0.146*roller(p,tau());
}
float surface(vec3 eye, vec3 ray, float stepX) {
    if (ray.y >= -0.0013) { return 501.0; }
    float z = (eye.y-0.321)/(-ray.y);
    float last = z;
    for (int i = 0; i < 19; i++) {
        vec3 p = eye+ray*z;
        float y = p.y-waveY(p.xz,stepX);
        if (y < 0.002) {
            for (int k = 0; k < 4; k++) {
                float m = 0.5*(z+last);
                vec3 pm = eye+ray*m;
                if (pm.y > waveY(pm.xz,stepX)) { last = m; } else { z = m; }
            }
            return z;
        }
        last = z;
        z += max(0.016+0.00051*z,y/(0.136-ray.y));
    }
    return z;
}
float periodic(vec2 p, float n) {
    vec2 q = p*n/12.0;
    float x = fract(q.x/n);
    float s = smoothstep(0.29,0.71,x);
    q.x = 1.0+x*n;
    return mix(noise2(q),noise2(q-vec2(n,0.0)),s);
}

vec4 outcrop(vec2 p) {
    vec2 g = fract(p/vec2(12.0,8.0))*vec2(864.0,576.0);
    ivec2 a = ivec2(floor(g));
    ivec2 b = (a+ivec2(1))%ivec2(864,576);
    vec2 f = fract(g);
    vec4 u = mix(texelFetch(coralTex,a,0),texelFetch(coralTex,ivec2(b.x,a.y),0),f.x);
    vec4 v = mix(texelFetch(coralTex,ivec2(a.x,b.y),0),texelFetch(coralTex,b,0),f.x);
    return mix(u,v,f.y);
}
vec3 shallows(vec3 start, vec3 bent, float t) {
    vec3 d = bent/(-min(-0.3,bent.y));
    float z = start.y+0.281;
    vec3 p = start;
    vec4 reef = vec4(0.0);
    for (int k = 0; k < 17; k++) {
        p = start+z*d;
        reef = outcrop(p.xz);
        float gap = p.y-reef.x;
        if (gap < 0.002) { break; }
        z += clamp(gap*0.501,0.003,0.094);
    }
    float e = 0.0139;
    vec3 n = normalize(vec3(reef.x-outcrop(p.xz+vec2(e,0.0)).x,e,reef.x-outcrop(p.xz+vec2(0.0,e)).x));
    float sun = sat(dot(n,vec3(0.63,0.73,0.241)));
    float shade = smoothstep(-0.137,0.037,p.y-outcrop(p.xz+vec2(0.09,0.03)).x);
    float grain = periodic(p.xz,473.0);
    vec3 sand = vec3(0.047,0.941,0.817)*(0.611+0.419*reef.z+0.261*grain);
    vec3 coral = mix(vec3(0.014,0.146,0.061),vec3(0.597,0.377,0.039),smoothstep(0.5,0.84,reef.w));
    coral *= sq(0.317+0.861*reef.z+0.537*grain);
    float web = periodic(p.xz+vec2(0.607*swell(p.xz+vec2(0.1,0.2)).x),26.0);
    float net = periodic(p.xz+vec2(0.087*web),42.0);
    float filigree = bell((0.671*web+0.511*net-0.583)*33.7);
    vec3 light = vec3(1.491,1.417,0.811)*filigree*sat(net*2.871)*sun;
    vec3 base = mix(sand,coral,smoothstep(0.041,0.41,reef.y));
    return base*(0.197+shade*sun*(0.86+caustics*2.17*light))+vec3(0.004,0.141,0.151);
}
float wake(vec3 p, float t, float g) {
    float s = 0.0;
    for (int i = 0; i < 2; i++) {
        vec4 b = vessel(i,t);
        vec2 k = turn(p.xz-b.xz,-b.w);
        for (int j = 0; j < 2; j++) {
            vec2 q = k;
            float w = 0.41;
            float l = 3.431;
            if (j == 1) { q += vec2(1.36,1.836); w = 0.19; l = 1.691; }
            float d = l-q.x;
            float ridge = abs(q.y)-w*sat(d*1.07)-0.289*d;
            float f = 0.941*bell((ridge+g*0.13)/(0.106+0.109*abs(d)))*exp(-abs(d)*0.107);
            f += 1.61*bell(q.y*1.417)*bell((d-0.64)*1.161);
            f += 0.81*bell(abs(q.y)*1.233)*bell((d-2.0*l)*0.327);
            s = max(s,f*smoothstep(-0.39,0.241,d));
        }
    }
    return s;
}
vec3 lagoon(vec3 eye, vec3 ray, float dist, float t) {
    vec3 p = eye+ray*dist;
    vec2 q = p.xz+vec2(t*1.909859317,0.0);
    vec3 h = swell(q);
    vec2 slope = 0.671*h.yz+0.121*swell(q*3.0).yz;
    float channel = roller(p.xz,t);
    if (channel > 0.0001) {
        vec2 e = vec2(0.009,0.0);
        slope += 12.71*(vec2(roller(p.xz+e,t),roller(p.xz+e.yx,t))-vec2(channel));
    }
    vec3 n = normalize(vec3(-slope.x,1.0,-slope.y));
    vec3 r = reflect(ray,n);
    vec3 col = vec3(0.006,0.263,0.376);
    if (dist < 33.0) {
        vec3 bent = refract(ray,n,0.751);

        col = mix(shallows(vec3(q.x,p.y,q.y),bent,t),col,smoothstep(3.0,17.0,dist));
    }
    float fres = 0.041+0.729*pow(1.0-sat(-dot(n,ray)),4.0);
    vec3 reflectance = mix(vec3(0.069,0.301,0.743),vec3(0.931,1.341,1.741),sat(0.57-r.y+0.54*r.x));
    if (dist < 12.61 && r.y > 0.0 && r.z > 0.13) {
        vec4 reflection = regatta(p,r,vec4(reflectance,200.0),t,2);
        if (reflection.a > 0.0 && reflection.a < 199.0) { reflectance = reflection.rgb; fres = 0.647+0.236*fres; }
    }
    vec4 b = vessel(0,t);
    vec2 shadow = turn(p.xz-b.xz,-b.w);
    col *= 1.0-0.54*bell((shadow.x+0.77)*0.389)*bell((shadow.y+0.531)*1.07);
    col = mix(col,reflectance,fres);
    float m = periodic(q,61.0);
    float g = periodic(q+vec2(0.117*h.x),183.0);
    float w = wake(p,t,m);
    float tissue = abs(g+0.14*m-0.571);
    float foam = smoothstep(0.584,0.691,0.361*w+0.26*m+0.31*g+1.134*h.x+(0.163+0.41*channel)*bell(tissue*27.1)+0.391*channel);
    col = mix(col,vec3(2.731,3.017,3.11)*(0.496+0.711*g),sat(spray*foam*(0.317+0.97*g)));
    float glint = pow(sat(dot(r,normalize(vec3(0.71,0.294,0.71)))),389.0);
    col += vec3(7.71,6.631,4.734)*glint;
    col += vec3(0.131,0.54,0.613)*sat(w)*sq(m)*spray;
    return mix(col,vec3(0.011,0.116,0.321),smoothstep(19.1,71.3,dist));
}

// Droplet trajectories start at the bow and the back of each float.
// The cell index is the emitter, not the position of the droplet.
vec3 spindrift(vec3 eye, vec3 ray, vec4 hit, float t) {
    vec3 glow = vec3(0.0);
    vec4 b = vessel(0,t);
    for (int i = 0; i < 3; i++) {
        float f = float(i);
        vec2 source = vec2(2.691,-0.311);
        if (i == 1) { source = vec2(-3.27,-0.143); }
        if (i == 2) { source = vec2(-2.821,-2.031); }
        vec2 base = b.xz+turn(source,b.w);
        float nearT = (base.y-eye.z)/ray.z;
        vec2 proj = eye.xy+nearT*ray.xy;
        if (abs(proj.x-base.x+0.397) > 2.13 || proj.y > 1.034 || proj.y < -0.311) { continue; }
        for (int k = 0; k < 4; k++) {
            float m = float(k);
            float z = base.y-0.076-0.177*m;
            float depth = (z-eye.z)/ray.z;
            if (depth > hit.a+0.014) { continue; }
            vec2 p = eye.xy+ray.xy*depth-vec2(base.x,0.0);
            float x = p.x+0.124+0.133*m;
            float s = 0.097+0.093*sin(4.0*t+f+2.31*x)+0.047*m;
            float crest = s*bell((x-0.137)*1.416);
            vec2 q = vec2(x,p.y-crest);
            float weight = bell(q.y*7.831)*bell(x*1.831)*smoothstep(-0.079,0.069,p.y);
            vec2 uv = q*vec2(38.0,47.0)+vec2(43.0*f+72.0*m+3.31*sin(3.0*t+m),11.27*m-1.91*cos(t*4.0+f));
            uv += vec2(noise2(q*6.913),noise2(7.17*q))*1.71;
            vec2 cell = floor(uv);
            float a = hashCell(cell);
            vec2 delta = fract(uv)-vec2(0.5)-(vec2(a,hashCell(cell+vec2(4.0)))-vec2(0.5))*0.841;
            float flicker = 0.201+0.811*sin(t*5.0+a*31.3+f);
            float gleam = exp(-dot(delta,delta)*(14.31+36.0*a))*sat(flicker);
            glow += vec3(7.09,8.11,9.136)*gleam*weight;
        }
    }
    return glow;
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float t = tau();
    float z = surface(eye,ray,t*1.909859317);
    vec4 hit = vec4(0.0,0.0,0.0,z);
    if (ray.y > -0.091) {
        vec4 shore = island(eye,ray,t);
        if (shore.a < hit.a) { hit = shore; }
    }
    hit = regatta(eye,ray,hit,t,9);
    if (hit.a == z) { hit = vec4(lagoon(eye,ray,z,t),z); }
    return vec4(hit.rgb+spray*spindrift(eye,ray,hit,t),hit.a);
}

void main() { fragColor = draw(v_texCoord); }

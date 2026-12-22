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
uniform highp sampler2D boundTex;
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
    return vec3(1.917*(travel-0.5),0.711+0.517*altitude+0.117*sin(4.0*t),1.717*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.61,1.4,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.11);
    p = turn(p,0.021*sin(3.0*t)+0.015*sin(t));
    vec2 yz = turn(vec2(p.y,0.917-0.341*tall),0.009+0.013*sin(t)+0.009*sin(5.0*t)-0.142*tall);
    vec2 xz = turn(vec2(p.x,yz.y),0.111*(travel-0.5)+0.039*sin(t)-0.251*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// Clip the ray to each block. Within a cell the gap from the water
// is quadratic in distance, including at grazing angles.
float surface(vec3 eye, vec3 ray, float stepX) {
    if (ray.y>= -0.0013) { return 501.0; }
    float slope = -ray.y;
    float plane = eye.y/slope;
    if (slope<0.017) { return plane; }
    vec2 start = (eye.xz+vec2(stepX,0.0))*64.0;
    vec2 walk = ray.xz*64.0;
    vec2 dir = step(vec2(0.0),walk);
    vec2 inv = (dir*2.0-vec2(1.0))/max(abs(walk),vec2(0.000001));
    float s = (eye.y-0.469)/slope;
    if (s*ray.z>4.31 || s*ray.x>0.79) { s = (eye.y-0.181)/slope; }
    for (int stepIndex = 0; stepIndex<68; stepIndex++) {
        vec2 local = start+s*walk;
        vec2 base = floor((local+0.00029*(dir-vec2(0.5)))/8.0);
        vec2 exitAt = ((base+dir)*8.0-start)*inv;
        float end = min(exitAt.x,exitAt.y);
        ivec2 cell = (ivec2(base)+ivec2(96,64)*16)%ivec2(96,64);
        vec2 caps = texelFetch(boundTex,cell,0).xy;
        bool nearWave = s*ray.z<6.0 && abs(s*ray.x)<5.69;
        float cap = caps.x;
        if (nearWave) { cap = caps.y; }
        float t = max(s,(eye.y-cap)/slope);
        if (t<=end) {
            for (int j = 0; j<17; j++) {
                if (t>end) { break; }
                vec2 at = start+t*walk;
                vec2 tile = floor(at+0.00031*(dir-vec2(0.5)));
                vec2 farP = (tile+dir-start)*inv;
                float hi = min(end,min(farP.x,farP.y));
                ivec2 loCell = (ivec2(tile)+ivec2(768,512)*16)%ivec2(768,512);
                ivec2 hiCell = (loCell+ivec2(1))%ivec2(768,512);
                vec4 a = texelFetch(seaTex,loCell,0);
                vec4 b = texelFetch(seaTex,ivec2(hiCell.x,loCell.y),0);
                vec4 c = texelFetch(seaTex,ivec2(loCell.x,hiCell.y),0);
                vec4 d = texelFetch(seaTex,hiCell,0);
                vec4 h = vec4(a.x,b.x,c.x,d.x);
                if (nearWave) { h += 0.271*vec4(a.w,b.w,c.w,d.w); }
                float height = eye.y-t*slope;
                if (eye.y-hi*slope<=max(max(h.x,h.y),max(h.z,h.w))) {
                    vec2 p = at-tile;
                    vec2 g = vec2(h.y,h.z)-vec2(h.x);
                    float crossTerm = h.x-h.y-h.z+h.w;
                    float cc = height-h.x-dot(g,p)-crossTerm*p.x*p.y;
                    float bb = -slope-dot(g,walk)-crossTerm*dot(p,walk.yx);
                    float aa = -crossTerm*walk.x*walk.y;
                    if (cc<=0.0) { return t; }
                    float disc = bb*bb-4.0*aa*cc;
                    if (disc>=0.0) {
                        float denom = sqrt(disc)-bb;
                        if (denom>0.0) {
                            float dt = 2.0*cc/denom;
                            if (dt<=hi-t+0.000002) { return t+dt; }
                        }
                    }
                }
                t = hi+0.000003;
            }
        }
        s = end+0.000005;
    }
    return plane;
}
vec4 draw(vec2 uv) {
    float d = surface(camera(),viewRay(uv),tau()*1.909859317);
    return vec4(d,0.0,0.0,1.0);
}

void main() { fragColor = draw(v_texCoord); }

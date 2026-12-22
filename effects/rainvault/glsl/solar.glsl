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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float wind;
uniform float runnel;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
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

float sq(float a) { return a*a; }

vec3 sun() { return normalize(vec3(0.613,0.554,1.0)); }

// Clip the fitted river stones by bedding and oblique joint planes.
// The same cuts apply below the surface and in the canopy shadow pass.
vec4 joint(int side, float seed) {
    if (side==0) { return vec4(0.28,1.0,0.17,0.74+0.18*seed); }
    if (side==1) { return vec4(0.75,0.17,0.68,0.76+0.19*seed); }
    if (side==2) { return vec4(-0.69,0.61,-0.51,0.92-0.13*seed); }
    return vec4(0.38,0.53,-0.84,0.97-0.27*seed);
}
vec2 brokenStone(vec3 p,vec3 d,float entry,float exitT,float seed) {
    vec2 slab = vec2(entry,exitT);
    for (int j = 0; j<4; j++) {
        vec4 cut = joint(j,seed);
        float delta = cut.w-dot(cut.xyz,p);
        float slope = dot(cut.xyz,d);
        if (abs(slope)<0.0000001) {
            if (delta<0.0) { return vec2(1.0,-1.0); }
        } else if (slope<0.0) {
            slab.x = max(slab.x,delta/slope);
        } else {
            slab.y = min(slab.y,delta/slope);
        }
    }
    return slab;
}

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = (2.0*step(vec3(0.0),ray)-vec3(1.0))/max(abs(ray),vec3(0.0000001));
    for (int g = 0; g < 35; g++) {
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
            vec3 a = o/extent;
            vec3 b = d/extent;
            float scale = 1.0/dot(b,b);
            float mid = -dot(a,b)*scale;
            vec3 foot = a+b*mid;
            float r2 = 1.0-dot(foot,foot);
            if (r2 <= 0.0) { continue; }
            float halfT = sqrt(r2*scale);
            float nearT = mid-halfT;
            float farT = mid+halfT;
            if (g>=18 && g<32 && nearT<best.x) {
                vec2 slab = brokenStone(foot,b,-halfT,halfT,fract(texelFetch(poseTex,ivec2(0,i),0).w));
                nearT = mid+slab.x;
                farT = mid+slab.y;
            }
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}

// Orthographic canopy extinction. A second channel admits pools of light
// through high, wind-driven foliage even where there is no visible trunk.
vec4 draw(vec2 pixel) {
    vec2 xy = (pixel-vec2(288.0,220.5))*0.045333333;
    vec3 dir = sun()/sun().z;
    vec3 hit = trace(vec3(xy,0.0)+dir*36.0,-dir,40.0);
    float t = 6.28318530718*fract(time);
    vec2 q = xy+0.16*wind*vec2(cos(t),sin(t*2.0));
    float leaves = fbm(2.8*q)+0.24*noise2(q*23.0);
    float gap = exp(-sq((q.x+2.67)*0.47)-sq((q.y+1.86)*0.46));
    float light = smoothstep(0.57,0.77,leaves+0.23*gap);
    return vec4(36.0-hit.x,light,0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

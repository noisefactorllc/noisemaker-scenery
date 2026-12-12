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
uniform float rift;
uniform float sunHeight;
uniform float dust;
uniform float wind;
uniform float ash;
uniform float unfold;
uniform float upheaval;
uniform float particles;
uniform float focus;
uniform float aperture;
out vec4 fragColor;

uniform highp sampler2D blockTex;
uniform highp sampler2D boundsTex;

// Intersect tight group bounds before projecting a ray into each solid.
// Return the entry distance and block index. A negative index means sky.
vec2 city(vec3 eye, vec3 ray, float limit) {
    vec2 best = vec2(limit,-1.0);
    vec3 inv = vec3(1.0)/(ray+vec3(0.0000001));
    for (int g = 0; g < 16; g++) {
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 a = (lo.xyz-eye)*inv;
        vec3 b = (hi.xyz-eye)*inv;
        vec3 entry = min(a,b);
        vec3 leave = max(a,b);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(leave.x,min(leave.y,leave.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 p = eye-texelFetch(blockTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(blockTex,ivec2(1,i),0);
            vec4 v = texelFetch(blockTex,ivec2(2,i),0);
            vec4 w = texelFetch(blockTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,p),dot(v.xyz,p),dot(w.xyz,p));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 size = vec3(u.w,v.w,w.w);
            vec3 reciprocal = vec3(1.0)/(d+vec3(0.0000001));
            vec3 front = -o*reciprocal-size*abs(reciprocal);
            vec3 back = -o*reciprocal+size*abs(reciprocal);
            float t = max(front.x,max(front.y,front.z));
            if (t > 0.001 && t < best.x && t <= min(back.x,min(back.y,back.z))) {
                best = vec2(t,float(i));
            }
        }
    }
    return best;
}

// Look back from the disc along the light direction. A snapped frustum
// keeps the shadow grid fixed in world space as the camera passes through.
vec4 draw(vec2 pixel) {
    vec2 solar = vec2(0.201,0.113+0.30*sunHeight);
    vec2 base = (pixel-vec2(256.0,128.0))*0.125;
    base.x += floor((travel-0.5)*576.0)*0.125;
    vec3 eye = vec3(base+solar*128.0,128.0);
    float depth = 128.0-city(eye,-vec3(solar,1.0),144.0).x;
    return vec4(depth,0.0,0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

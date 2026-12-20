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
uniform float arc;
uniform float drift;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
out vec4 fragColor;

vec3 sun() { return normalize(vec3(0.21,0.29,1.0)); }

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 11; g++) {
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
            // Analytic tapered icicle, apex at the lower end.
            vec3 a = o/extent;
            vec3 b = d/extent;
            float radius = 0.5+0.5*a.y;
            float aa = dot(b.xz,b.xz)-0.25*b.y*b.y;
            float ab = dot(a.xz,b.xz)-radius*0.5*b.y;
            float det = ab*ab-aa*(dot(a.xz,a.xz)-radius*radius);
            if (det < 0.0 || aa < 0.00001) { continue; }
            float nearT = (-ab-sqrt(det))/aa;
            float farT = nearT+2.0*sqrt(det)/aa;
            if (abs(a.y+nearT*b.y) > 1.0) { continue; }
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}

// Parallel solar rays through an orthographic slice shared by surfaces and mist.
vec4 draw(vec2 pixel) {
    vec3 axis = sun()/sun().z;
    vec3 start = vec3((pixel-vec2(256.0,128.0))*0.077,0.0)+axis*142.0;
    vec3 hit = trace(start,-axis,150.0);
    return vec4(142.0-hit.x,hit.z,0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

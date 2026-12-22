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
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
out vec4 fragColor;

float lap() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = lap();
    float sway = 0.67*sin(2.0*t)+0.12*sin(5.0*t);
    return vec3(sway+1.358*(approach-0.5),1.306+1.06*(altitude-0.5)+0.085*sin(3.0*t),0.0);
}

vec3 daylight() {
    return normalize(vec3(0.817+0.134*sin(lap()),0.553+0.023*cos(lap()),1.0));
}

// Clip the full box of each chip to both the eye's frustum and the
// sun's orthographic grid. Pack complete membership in exact float words.
bool overlaps(vec3 a, vec3 b, vec2 lo, vec2 hi, vec3 axis, bool light) {
    if (light) {
        vec2 first = a.xz-b.y*axis.xz;
        vec2 last = b.xz-a.y*axis.xz;
        return first.x<=hi.x && first.y<=hi.y && last.x>=lo.x && last.y>=lo.y;
    }
    if (b.z<=0.0) { return false; }
    vec2 start = lo*max(0.0,a.z);
    vec2 stop = lo*b.z;
    vec2 x = b.xy*(vec2(1.0)-abs(lo))-min(start,stop);
    vec2 y = max(hi*max(0.0,a.z),hi*b.z)-a.xy*(vec2(1.0)-abs(hi));
    return min(min(x.x,x.y),min(y.x,y.y))>= -0.00091;
}
vec4 draw(vec2 pixel) {
    ivec2 address = ivec2(floor(pixel));
    bool light = address.y>=64;
    vec2 tile = vec2(float(address.x%80),float(address.y%64));
    vec2 lo = tile/vec2(40.0,32.0)-vec2(1.0);
    vec2 hi = lo+vec2(1.0/40.0,1.0/32.0);
    vec3 axis = daylight();
    axis = axis/axis.y;
    vec3 eye = camera();
    if (light) {
        eye = vec3(0.0);
        lo = tile-vec2(40.0,13.0);
        hi = lo+vec2(1.0);
        if (address.x%80==0) { lo.x = -1000.0; }
        if (address.x%80==79) { hi.x = 1000.0; }
        if (address.y==64) { lo.y = -1000.0; }
        if (address.y==127) { hi.y = 1000.0; }
    }
    vec4 words = vec4(0.0);
    int startGroup = (address.x/80)*8;
    for (int lane = 0; lane<4; lane++) {
        uint bits = 0u;
        for (int halfWord = 0; halfWord<2; halfWord++) {
            int g = startGroup+2*lane+halfWord;
            if (g>=31) { break; }
            vec3 a = texelFetch(boundsTex,ivec2(0,g),0).xyz-eye;
            vec3 b = texelFetch(boundsTex,ivec2(1,g),0).xyz-eye;
            if (!overlaps(a,b,lo,hi,axis,light)) { continue; }
            for (int j = 0; j<12; j++) {
                int i = g*12+j;
                vec3 p = texelFetch(poseTex,ivec2(0,i),0).xyz-eye;
                vec4 u = texelFetch(poseTex,ivec2(1,i),0);
                vec4 v = texelFetch(poseTex,ivec2(2,i),0);
                vec4 w = texelFetch(poseTex,ivec2(3,i),0);
                vec3 extent = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w+vec3(0.002);
                if (overlaps(p-extent,p+extent,lo,hi,axis,light)) { bits = bits | (1u<<uint(12*halfWord+j)); }
            }
        }
        words[lane] = float(bits);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

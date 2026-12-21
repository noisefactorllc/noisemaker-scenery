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
uniform float weathering;
uniform float rain;
uniform float focus;
uniform float lamps;
uniform highp sampler2D rigTex;
out vec4 fragColor;

float cycle() { return fract(time)*6.28318530718; }
vec3 camera() {
    float t = cycle();
    return vec3(0.351+0.537*(travel-0.5),0.871+0.319*(altitude-0.5)+0.027*sin(4.0*t),2.117*(approach-0.5)+0.231*sin(2.0*t));
}
// The inboard ends of the shores and the shell use this same quadratic section.

vec4 draw(vec2 pixel) {
    int tree = int(pixel.x)/56;
    vec2 intervals = vec2(28.0,23.0);
    float reflected = floor(pixel.y/46.0);
    vec3 eye = camera();
    eye.y *= 1.0-2.0*reflected;
    vec2 tile = floor(pixel)-vec2(56.0*float(tree),46.0*reflected);
    vec2 lo = tile/intervals-vec2(1.0);
    vec2 hi = lo+vec2(1.0)/intervals;
    vec2 low = vec2(1.0)-abs(lo);
    vec2 high = vec2(1.0)-abs(hi);
    vec2 h = sqrt(high*high+hi*hi);
    vec2 l = sqrt(low*low+lo*lo);
    vec4 words = vec4(0.0);
    for (int lane = 0; lane < 4; lane++) {
        uint mask = 0u;
        for (int j = 0; j < 20; j++) {
            int k = 20*lane+j;
            vec4 a = texelFetch(rigTex,ivec2(k,2*tree),0);
            vec4 b = texelFetch(rigTex,ivec2(k,2*tree+1),0);
            a -= vec4(eye,0.0);
            b -= vec4(eye,0.0);
            if (max(a.z+a.w,b.z+b.w)<0.0 || min(a.z-a.w,b.z-b.w)>91.0) { continue; }
            vec2 nearL = max(a.xy*low-a.z*lo+l*a.w,b.xy*low-b.z*lo+l*b.w);
            vec2 nearR = max(a.z*hi-a.xy*high+h*a.w,b.z*hi-b.xy*high+h*b.w);
            if (min(min(nearL.x,nearL.y),min(nearR.x,nearR.y))> -0.021) {
                mask = mask | (1u<<uint(j));
            }
        }
        words[lane] = float(mask);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

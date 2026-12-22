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
uniform highp sampler2D poseTex;
out vec4 fragColor;

float phase() { return fract(time)*6.28318530718; }
vec3 camera() {
    float t = phase();
    return vec3(-1.111+0.779*(travel-0.5),1.277+0.319*(altitude-0.5),1.017*(approach-0.5)-0.371+0.111*sin(t*2.0));
}

// Tile lists for the real and reflected camera. Orthogonal box extents
// project onto each of the four tile planes separately.
vec4 draw(vec2 pixel) {
    int tree = int(pixel.x)/80;
    vec2 intervals = vec2(40.0,32.0);
    float reflected = floor(pixel.y/64.0);
    vec3 eye = camera();
    eye.y *= 1.0-2.0*reflected;
    vec2 tile = floor(pixel)-vec2(80.0*float(tree),64.0*reflected);
    vec2 lo = tile/intervals-vec2(1.0);
    vec2 hi = lo+vec2(1.0)/intervals;
    vec2 low = vec2(1.0)-abs(lo);
    vec2 high = vec2(1.0)-abs(hi);
    vec4 words = vec4(0.0);
    for (int lane = 0; lane < 4; lane++) {
        uint mask = 0u;
        for (int j = 0; j < 20; j++) {
            int k = 80*tree+20*lane+j;
            vec3 o = texelFetch(poseTex,ivec2(0,k),0).xyz-eye;
            vec4 u = texelFetch(poseTex,ivec2(1,k),0);
            vec4 v = texelFetch(poseTex,ivec2(2,k),0);
            vec4 w = texelFetch(poseTex,ivec2(3,k),0);
            vec3 r = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w;
            vec2 nearL = o.xy*low-o.z*lo+low*r.xy+abs(lo)*r.z;
            vec2 nearR = o.z*hi-o.xy*high+high*r.xy+abs(hi)*r.z;
            if (min(min(nearL.x,nearL.y),min(nearR.x,nearR.y))> -0.011) {
                mask = mask | (1u<<uint(j));
            }
        }
        words[lane] = float(mask);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

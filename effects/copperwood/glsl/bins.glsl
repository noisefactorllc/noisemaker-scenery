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
uniform float spread;
uniform float twist;
uniform highp sampler2D boundsTex;
out vec4 fragColor;

vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(0.28*sin(phase)+0.69*(travel-0.5),1.07+0.53*altitude,1.11*(approach-0.5));
}

// Conservative azimuth and elevation intervals in x/(abs(x)+z), y/(abs(y)+z).
vec4 draw(vec2 pixel) {
    vec2 size = vec2(48.0,36.0);
    vec2 l = floor(pixel)/size-vec2(1.0);
    vec2 h = l+vec2(1.0)/size;
    vec3 eye = camera();
    vec4 words = vec4(0.0);
    for (int lane = 0; lane < 4; lane++) {
        uint mask = 0u;
        for (int j = 0; j < 15; j++) {
            int g = lane*15+j;
            vec3 lo = texelFetch(boundsTex,ivec2(0,g),0).xyz-eye;
            vec3 hi = texelFetch(boundsTex,ivec2(1,g),0).xyz-eye;
            vec2 nearL = hi.xy*(vec2(1.0)-abs(l))-min(l*lo.z,l*hi.z);
            vec2 nearR = max(h*lo.z,h*hi.z)-lo.xy*(vec2(1.0)-abs(h));
            if (hi.z>0.0 && min(min(nearL.x,nearL.y),min(nearR.x,nearR.y)) > -0.009) {
                mask = mask | (1u<<uint(j));
            }
        }
        words[lane] = float(mask);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

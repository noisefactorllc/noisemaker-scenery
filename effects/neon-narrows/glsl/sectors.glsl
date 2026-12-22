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
uniform float neon;
uniform float windows;
uniform float vapor;
uniform float traffic;
uniform float rain;
uniform float focus;
uniform highp sampler2D blocksTex;
out vec4 fragColor;

float tau() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    return vec3(1.397*(travel-0.5)+0.143*sin(2.0*t),1.921+1.064*altitude+0.079*sin(t),1.217*(approach-0.5));
}

// Each word holds a conservative list of facades for a horizontal fan of rays.
vec4 draw(vec2 pixel) {
    float left = (floor(pixel.x)-256.0)/192.0;
    float right = left+1.0/192.0;
    if (pixel.x < 1.0) { left = -20.0; }
    if (pixel.x > 511.0) { right = 20.0; }
    vec3 eye = camera();
    vec4 mask = vec4(0.0);
    int page = int(pixel.y);
    for (int k = 0; k < 4; k++) {
        uint bits = 0u;
        for (int j = 0; j < 24; j++) {
            int i = page*96+k*24+j;
            vec4 box = texelFetch(blocksTex,ivec2(0,i),0);
            vec2 q = box.xy-eye.xz;
            if (q.x+box.z < left*q.y-abs(left)*box.w-0.021*q.y) { continue; }
            if (q.x-box.z > right*q.y+abs(right)*box.w+0.021*q.y) { continue; }
            bits = bits | (1u << uint(j));
        }
        mask[k] = float(bits);
    }
    return mask;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

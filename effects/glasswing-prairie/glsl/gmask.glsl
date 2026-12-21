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
uniform float gust;
uniform float furl;
uniform highp sampler2D grangeTex;
out vec4 fragColor;

// Each channel stores an exact mask for a run of windblown culms.
vec4 draw(vec2 pixel) {
    int line = int(pixel.y);
    float x = floor(pixel.x);
    vec4 bits = vec4(0.0);
    for (int j = 0; j < 4; j++) {
        uint mask = 0u;
        for (int k = 0; k < 12; k++) {
            vec4 b = texelFetch(grangeTex,ivec2(12*j+k,line),0);
            if (x+1.001 >= b.x*128.0 && x-0.001 <= b.y*128.0) {
                mask = mask | (1u << uint(2*k));
            }
            if (x+1.001 >= b.z*128.0 && x-0.001 <= b.w*128.0) {
                mask = mask | (2u << uint(2*k));
            }
        }
        bits[j] = float(mask);
    }
    return bits;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform highp sampler2D boundsTex;
out vec4 fragColor;

// Exact integer masks per slope interval, split into float channels.
vec4 draw(vec2 pixel) {
    int row = int(pixel.y);
    int group = row%3;
    int axis = (row/3)%2;
    float f = floor(pixel.x);
    vec4 result = vec4(0.0);
    for (int j = 0; j < 4; j++) {
        uint word = 0u;
        for (int k = 0; k < 24; k++) {
            int i = group*96+j*24+k;
            if (i >= 252) { break; }
            vec4 bounds = texelFetch(boundsTex,ivec2(row/6,i),0);
            if (f+1.001 >= bounds[axis]*512.0 && f-0.001 <= bounds[axis+2]*512.0) {
                word = word | (1u << uint(k));
            }
        }
        result[j] = float(word);
    }
    return result;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

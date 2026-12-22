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
uniform float heave;
uniform float wash;
uniform highp sampler2D spanTex;
out vec4 fragColor;

vec4 draw(vec2 pixel) {
    vec2 lo = floor(pixel)/vec2(48.0)-vec2(2.0,1.5);
    vec2 hi = lo+vec2(1.0/48.0);
    vec4 mask = vec4(0.0);
    for (int i = 0; i<4; i++) {
        uint word = 0u;
        for (int j = 0; j<20; j++) {
            vec4 arc = texelFetch(spanTex,ivec2(i*20+j,0),0);
            if (hi.x>=arc.x && hi.y>=arc.y && lo.x<=arc.z && lo.y<=arc.w) {
                word = word | (1u<<uint(j));
            }
        }
        mask[i] = float(word);
    }
    return mask;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

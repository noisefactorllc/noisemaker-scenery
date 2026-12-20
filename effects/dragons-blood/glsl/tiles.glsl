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
uniform float spread;
uniform float wind;
uniform float veil;
uniform float resin;
uniform float sunset;
uniform float focus;
uniform float motes;
uniform highp sampler2D forksTex;
out vec4 fragColor;

vec4 draw(vec2 pixel) {
    float group = floor(pixel.x/128.0);
    vec2 lo = (floor(pixel)-vec2(group*128.0+64.0,40.0))*0.03125;
    vec2 hi = lo+vec2(0.03125);
    vec4 mask = vec4(0.0);
    for (int c = 0; c < 4; c++) {
        uint flags = 0u;
        for (int j = 0; j < 24; j++) {
            int i = int(group)*96+c*24+j;
            if (i >= 1746) { break; }
            vec4 box = texelFetch(forksTex,ivec2(2,i),0);
            if (box.z >= lo.x && box.x < hi.x && box.w >= lo.y && box.y < hi.y) {
                flags = flags | (1u << uint(j));
            }
        }
        mask[c] = float(flags);
    }
    return mask;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

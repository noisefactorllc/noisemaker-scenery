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
uniform float curl;
uniform float pulse;
uniform highp sampler2D boundsTex;
out vec4 fragColor;

vec4 draw(vec2 pixel) {
    int page = int(pixel.x)/40;
    float x = (pixel.x-float(page)*40.0-20.0)/14.0;
    vec4 masks = vec4(0.0);
    for (int k = 0; k<4; k++) {
        uint bits = 0u;
        for (int j = 0; j<24; j++) {
            vec4 p = texelFetch(boundsTex,ivec2(96*page+24*k+j,int(pixel.y)),0);
            float radius = 0.041+abs(p.y)*0.0054;
            if (p.w<0.061) { radius += 0.061; }
            if (abs(p.x-x)<radius) { bits = bits | (1u << uint(j)); }
        }
        masks[k] = float(bits);
    }
    return masks;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

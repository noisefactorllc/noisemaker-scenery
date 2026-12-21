#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float drift;
uniform float altitude;
uniform float sunbeam;
uniform float clarity;
uniform float caustics;
uniform float ripples;
uniform float foliage;
uniform float mist;
uniform highp sampler2D hullTex;
out vec4 fragColor;

// One exact bit per root per angular tile, for direct and reflected rays.
vec4 draw(vec2 pixel) {
    int layer = int(pixel.y)/80;
    vec2 tile = vec2(floor(pixel.x),float(int(pixel.y)%80));
    vec4 membership = vec4(0.0);
    for (int k = 0; k<3; k++) {
        float bits = 0.0;
        for (int j = 15; j>=0; j--) {
            vec4 rect = texelFetch(hullTex,ivec2(k*16+j,layer),0);
            vec2 gap = min(tile-rect.xy,rect.zw-tile);
            bits = 2.0*bits+step(0.0,min(gap.x,gap.y));
        }
        membership[k] = bits;
    }
    return membership;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

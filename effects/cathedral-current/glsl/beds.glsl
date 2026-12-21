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
uniform float pulse;
uniform float tide;
uniform float radiance;
uniform float sunlight;
uniform float coral;
uniform float particles;
uniform float focus;
uniform highp sampler2D binTex;
out vec4 fragColor;

// Project the live branch bounds into a screen grid. Pack the banks in
// separate channels, preserving all overlaps even between distant roots.
vec4 draw(vec2 pixel) {
    int band = int(pixel.y);
    float x = (pixel.x-192.0)/55.5;
    vec4 field = vec4(0.0);
    for (int i = 0; i<2; i++) {
        uint rows = 0u;
        float z = 3.417-1.211*float(i);
        int base = int(floor((x+1.65*(travel-0.5)/z)/0.231))+10;
        for (int j = -3; j<=3; j++) {
            int cell = base+j;
            if (cell<0 || cell>=20) { continue; }
            int row = i*20+cell;
            vec4 masks = texelFetch(binTex,ivec2(row,band),0);
            vec4 cols = texelFetch(binTex,ivec2(row,int(pixel.x)+128),0);
            uint overlap = (uint(masks.x)&uint(cols.x)) | (uint(masks.y)&uint(cols.y)) | (uint(masks.z)&uint(cols.z));
            if (overlap!=0u) { rows = rows | (1u<<uint(cell)); }
        }
        field[i] = float(rows);
    }
    return field;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

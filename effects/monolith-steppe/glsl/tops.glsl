#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float sunlight;
uniform float clouds;
uniform float wind;
uniform float lichen;
uniform float haze;
uniform highp sampler2D rootsTex;
out vec4 fragColor;

// A row can intersect the pixel only between the lowest root
// and the highest plume in its footprint. Keep bounds in world units.
vec4 draw(vec2 pixel) {
    int cell = int(pixel.x);
    int row = int(pixel.y);
    float bottom = 97.0;
    float top = -97.0;
    for (int k = -2; k<=1; k++) {
        int i = cell+k;
        if (i<0 || i>=64) { continue; }
        vec2 root = texelFetch(rootsTex,ivec2(i,row),0).xy;
        if (root.y<0.029) { continue; }
        bottom = min(bottom,root.x-0.0191);
        top = max(top,root.x+root.y+0.0191);
    }
    return vec4(bottom,top,0.0,0.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

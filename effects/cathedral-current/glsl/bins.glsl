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
uniform highp sampler2D branchTex;
out vec4 fragColor;

// Intersect separate row and column masks in the two consumers.
// A capsule touching a tile must overlap both projected intervals.
vec4 draw(vec2 pixel) {
    int row = int(pixel.x);
    bool horizontal = pixel.y>128.0;
    float axis = (pixel.y-92.0)/111.0;
    if (horizontal) { axis = (pixel.y-320.0)/55.5; }
    vec4 field = vec4(0.0);
    float aa = 0.00872;
    if (horizontal) { aa = 0.0132; }
    for (int k = 0; k<3; k++) {
        uint mask = 0u;
        for (int j = 0; j<21; j++) {
            int node = 1+k*21+j;
            vec4 a = texelFetch(branchTex,ivec2(node/2,row),0);
            vec4 b = texelFetch(branchTex,ivec2(node,row),0);
            float r = max(a.w,b.w*(1.0+0.691*step(32.0,float(node))));
            vec2 span = vec2(a.y,b.y);
            if (horizontal) { span = vec2(a.x,b.x); }
            if (axis+aa<min(span.x,span.y)-r || axis-aa>max(span.x,span.y)+r) { continue; }
            mask = mask | (1u<<uint(j));
        }
        field[k] = float(mask);
    }
    return field;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

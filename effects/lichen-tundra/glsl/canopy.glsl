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
uniform float aurora;
uniform float lichen;
uniform float foliage;
uniform float ripples;
uniform float stars;
uniform highp sampler2D stemsTex;
out vec4 fragColor;

// Min/max of all possible stems at each depth plane, including
// the horizontal neighbours reached by the longest bent sedges.
vec4 draw(vec2 pixel) {
    ivec2 a = ivec2(pixel);
    float lo = 100.0;
    float hi = -9.0;
    for (int i = -3; i<=3; i++) {
        ivec2 q = ivec2(clamp(a.x+i,0,511),a.y);
        vec4 f = texelFetch(stemsTex,q,0);
        if (f.x<0.0) { continue; }
        float h = 0.013+0.023*f.z;
        if (f.w>2.5) { h = 0.019+0.073*f.z*f.z; }
        lo = min(lo,f.x);
        hi = max(hi,f.x+h);
    }
    return vec4(lo,hi,0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

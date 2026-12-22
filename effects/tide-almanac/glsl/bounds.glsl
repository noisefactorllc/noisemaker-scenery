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
uniform highp sampler2D poseTex;
out vec4 fragColor;

// Forward bound for a ray moving out to sea. Raised cap edges are
// covered by the tilt allowance.
vec4 draw(vec2 pixel) {
    int row = int(pixel.y);
    float right = -97.0;
    float top = -97.0;
    for (int j = row; j<36; j++) {
        for (int i = 0; i<56; i++) {
            float h = texelFetch(poseTex,ivec2(i,j),0).x;
            if (h> -1.71) { right = max(right,float(i)-26.81); }
            top = max(top,h+0.071);
        }
    }
    return vec4(right,top,0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

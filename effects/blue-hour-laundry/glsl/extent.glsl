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
uniform float wind;
uniform float lamps;
uniform float wetness;
uniform float twilight;
uniform float focus;
uniform float motes;
uniform highp sampler2D loomTex;
out vec4 fragColor;

vec3 camera() {
    float t = 6.28318531*fract(time);
    return vec3(0.16*(travel-0.5)+0.071*sin(2.0*t),1.46+0.33*(altitude-0.5)+0.038*sin(3.0*t),0.681*(approach-0.5)-0.521);
}

vec4 draw(vec2 pixel) {
    int k = int(floor(pixel.x));
    int y = int(floor(pixel.y));
    int sheet = y/6;
    int row = y-sheet*6;
    vec3 eye = camera();
    vec2 lo = vec2(99.0);
    vec2 hi = vec2(-99.0);
    for (int i = 0; i < 5; i++) {
        for (int j = 0; j < 5; j++) {
            vec3 p = texelFetch(loomTex,ivec2(4*k+i,25*sheet+4*row+j),0).xyz-eye;
            vec2 h = p.xy/p.z;
            lo = min(lo,h);
            hi = max(hi,h);
        }
    }
    return vec4(lo,hi);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

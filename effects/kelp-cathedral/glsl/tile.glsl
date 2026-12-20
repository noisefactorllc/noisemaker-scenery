#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float surge;
uniform float altitude;
uniform float sunrays;
uniform float kelpGlow;
uniform float clarity;
uniform float school;
uniform float plankton;
uniform highp sampler2D poseTex;
out vec4 fragColor;

// Project a conservative box around each swimmer into a grid of ray
// slopes. Split the mask so each integer survives the float round trip.
vec4 draw(vec2 pixel) {
    vec2 aim = (pixel-vec2(60.0,32.0))/40.0;
    float t = 6.28318530718*fract(time);
    vec2 eye = vec2((surge-0.5)*1.25+0.18*sin(t),2.05+(altitude-0.5)*1.2+0.08*cos(t));
    uint lo = 0u;
    uint hi = 0u;
    for (int i = 0; i<34; i++) {
        vec4 fish = texelFetch(poseTex,ivec2(i,0),0);
        vec2 r = abs(eye+aim*fish.z-fish.xy);
        vec2 b = vec2(1.66,1.19)*fish.w+vec2(0.0126*fish.z);
        if (r.x<b.x && r.y<b.y) {
            if (i<17) { lo |= 1u<<uint(i); }
            else { hi |= 1u<<uint(i-17); }
        }
    }
    return vec4(float(lo),float(hi),0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

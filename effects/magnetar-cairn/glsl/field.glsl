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
uniform float umbra;
uniform float storm;
uniform float corona;
uniform float current;
uniform float flux;
uniform float lift;
uniform float mercury;
uniform float roughness;
uniform float dustfall;
uniform float focus;
uniform highp sampler2D debrisTex;
out vec4 fragColor;

float clockPhase() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = clockPhase();
    float x = 2.18*(travel-0.5)+0.366*sin(2.0*t);
    float y = 1.465+1.76*(altitude-0.5)+0.072*sin(t*3.0);
    float z = 2.99*(approach-0.5);
    return vec3(x,y,z);
}

// Bin conservative perspective bounds in ray-slope space.
vec4 draw(vec2 pixel) {
    int g = int(floor(pixel.x/96.0));
    vec2 lo = (floor(pixel)-vec2(float(g)*96.0+48.0,40.0))*0.03125;
    vec2 hi = lo+vec2(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    vec2 a = sqrt(vec2(1.0)+lo*lo);
    vec2 b = sqrt(vec2(1.0)+hi*hi);
    vec3 eye = camera();
    vec4 mask = vec4(0.0);
    for (int k = 0; k < 4; k++) {
        uint bits = 0u;
        for (int j = 0; j < 24; j++) {
            int i = g*96+k*24+j;
            vec4 item = texelFetch(debrisTex,ivec2(0,i),0);
            if (item.w < 0.001) { continue; }
            vec3 rel = item.xyz-eye;
            float r = 1.56*item.w;
            // Signed distances to the tile's four side planes.
            if (i >= 288) { r = item.w; }
            vec2 below = rel.xy-lo*rel.z+r*a;
            vec2 above = hi*rel.z-rel.xy+r*b;
            if (min(min(below.x,below.y),min(above.x,above.y)) >= -0.0001) {
                bits = bits | (1u << uint(j));
            }
        }
        mask[k] = float(bits);
    }
    return mask;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

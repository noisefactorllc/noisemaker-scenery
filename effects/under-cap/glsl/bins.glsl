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
uniform float filaments;
uniform float fluting;
uniform float spread;
uniform float undulation;
uniform float transmission;
uniform float dew;
uniform float veil;
uniform float focus;
uniform float aperture;
uniform float drift;
uniform highp sampler2D beadsTex;
out vec4 fragColor;

float phase() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = phase();
    float z = (approach-0.5)*1.131;
    return vec3(-0.133+0.761*(travel-0.5)+0.117*sin(2.0*t),0.611+0.381*altitude-0.091*cos(t),z);
}
vec4 draw(vec2 pixel) {
    int halfIndex = int(pixel.x)/96;
    vec3 eye = camera();
    vec2 tile = (pixel-vec2(48.0+96.0*float(halfIndex),16.0))/24.0;
    vec4 packedWords = vec4(0.0);
    for (int c = 0; c < 4; c++) {
        uint bits = 0u;
        for (int j = 0; j < 14; j++) {
            int i = 56*halfIndex+14*c+j;
            vec4 bead = texelFetch(beadsTex,ivec2(i,0),0);
            vec3 v = bead.xyz-eye;
            vec2 delta = abs(v.xy-v.z*tile);
            if (max(delta.x,delta.y) < 0.021*v.z+3.71*bead.w) {
                bits = bits | (1u<<uint(j));
            }
        }
        packedWords[c] = float(bits);
    }
    return packedWords;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

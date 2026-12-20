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
uniform float sunlight;
uniform float flowers;
uniform float wind;
uniform float clouds;
uniform float chop;
uniform highp sampler2D sprigsTex;
out vec4 fragColor;

vec4 draw(vec2 pixel) {
    int groupId = int(pixel.x)/64;
    vec2 q = floor(pixel)-vec2(64.0*float(groupId),0.0);
    vec2 lo = q/vec2(32.0,24.0)-vec2(1.0);
    vec2 hi = lo+vec2(1.0)/vec2(32.0,24.0);
    vec2 l = vec2(1.0)-abs(lo);
    vec2 h = vec2(1.0)-abs(hi);
    vec4 words = vec4(0.0);
    for (int i = 0; i<4; i++) {
        uint bits = 0u;
        for (int j = 0; j<20; j++) {
            int k = 80*groupId+20*i+j;
            vec3 p = texelFetch(sprigsTex,ivec2(k,0),0).xyz;
            vec3 e = texelFetch(sprigsTex,ivec2(k,1),0).xyz;
            if (p.z+e.z<0.0) { continue; }
            vec2 nearL = (p.xy+e.xy)*l-p.z*lo+abs(lo)*e.z;
            vec2 nearR = p.z*hi-(p.xy-e.xy)*h+abs(hi)*e.z;
            if (min(min(nearL.x,nearL.y),min(nearR.x,nearR.y))>=-0.0003*(1.0+altitude)) { bits = bits | (1u<<uint(j)); }
        }
        words[i] = float(bits);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float revolve;
uniform float tide;
uniform float basalt;
uniform float rain;
uniform float patina;
uniform float ember;
uniform float storm;
uniform highp sampler2D reefTex;
out vec4 fragColor;

float tauTime() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = tauTime();
    return vec3(1.671*(travel-0.5)+0.091*cos(2.0*t),0.641+0.417*altitude+0.037*sin(2.0*t),1.191*(approach-0.5));
}

vec4 draw(vec2 pixel) {
    int groupId = int(pixel.x)/52;
    vec2 q = floor(pixel)-vec2(52.0*float(groupId),0.0);
    vec2 lo = q/vec2(26.0,21.0)-vec2(1.0);
    vec2 hi = lo+vec2(1.0)/vec2(26.0,21.0);
    vec2 l = vec2(1.0)-abs(lo);
    vec2 h = vec2(1.0)-abs(hi);
    vec3 eye = camera();
    vec4 words = vec4(0.0);
    for (int i = 0; i<4; i++) {
        uint bits = 0u;
        for (int j = 0; j<20; j++) {
            int k = 80*groupId+20*i+j;
            vec3 p = texelFetch(reefTex,ivec2(k,0),0).xyz-eye;
            vec3 e = texelFetch(reefTex,ivec2(k,2),0).xyz;
            vec2 nearL = (p.xy+e.xy)*l-p.z*lo+abs(lo)*e.z;
            vec2 nearR = p.z*hi-(p.xy-e.xy)*h+abs(hi)*e.z;
            if (min(min(nearL.x,nearL.y),min(nearR.x,nearR.y))>=-0.001) { bits=bits|(1u<<uint(j)); }
        }
        words[i]=float(bits);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

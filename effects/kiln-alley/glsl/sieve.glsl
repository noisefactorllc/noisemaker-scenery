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
uniform float heat;
uniform float glaze;
uniform float focus;
uniform float motes;
uniform highp sampler2D latheTex;
out vec4 fragColor;

float turnTime() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
float gradeY(float z) { return 0.117*z; }
vec3 camera() {
    float t = turnTime();
    float z = -0.041+0.79*(approach-0.5)+0.071*sin(2.0*t);
    return vec3(0.503+0.399*(travel-0.5),1.213+0.371*(altitude-0.5)+gradeY(z),z);
}

vec4 draw(vec2 pixel) {
    vec2 lo = floor(pixel)/vec2(64.0,46.0)-vec2(1.0);
    vec2 hi = lo+vec2(1.0/64.0,1.0/46.0);
    vec2 low = vec2(1.0)-abs(lo);
    vec2 high = vec2(1.0)-abs(hi);
    vec4 words = vec4(0.0);
    for (int lane = 0; lane < 4; lane++) {
        uint mask = 0u;
        for (int j = 0; j < 20; j++) {
            int k = 20*lane+j;
            vec4 a = texelFetch(latheTex,ivec2(0,k),0);
            vec4 b = texelFetch(latheTex,ivec2(1,k),0);
            vec3 p = a.xyz-camera();
            float r = 1.1*a.w;
            vec2 n = (p.xy+vec2(r,b.x*1.01))*low-p.z*lo+abs(lo)*r;
            vec2 f = p.z*hi-(p.xy-vec2(r,0.0))*high+abs(hi)*r;
            if (min(min(n.x,n.y),min(f.x,f.y))>=0.0) { mask = mask | (1u<<uint(j)); }
        }
        words[lane] = float(mask);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float wind;
uniform float runnel;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

// The creek crosses the fallen shelf before bending toward the clearing.
float course(float z) {
    return 0.125*z+0.043*z*z/(1.0+0.034*z)+0.39*sin(z*0.89-0.6)-0.54;
}

vec4 draw(vec2 pixel) {
    vec2 p = (pixel-vec2(207.0,32.0))*0.033;
    float seam = fbm(p*1.4);
    float gravel = fbm(p*13.1);
    float x = abs(p.x-course(p.y));
    float shore = x-0.88+(seam-0.5)*0.82+0.24*sin(p.y*1.8);
    float bed = -0.119+0.021*p.y+0.12*(seam-0.5);
    float h = min(0.032,bed)+smoothstep(-0.26,1.96,shore)*(0.18+0.54*seam);
    h += (gravel-0.5)*(0.047+0.041*smoothstep(-0.16,0.64,shore));
    return vec4(h,gravel,seam,shore);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

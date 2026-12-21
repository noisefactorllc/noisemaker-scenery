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
uniform float alpenglow;
uniform float snow;
uniform float clarity;
uniform float ripples;
uniform float mist;
uniform highp sampler2D bedTex;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += vec3(dot(p3, p3.yzx + vec3(33.33)));
    return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
               mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float tarnCenterX(float z) {
    float a = z*(TAU/PERIOD_Z);
    return 0.62*sin(a)-0.28*cos(2.0*a+0.7);
}

vec4 bedSurvey(vec2 xz) {
    float u = clamp((xz.x+14.4)/0.045-0.5,0.0,638.999);
    float v = clamp(wrapMod(xz.y/0.0375-0.5,640.0),0.0,639.99994);
    int ix = int(u);
    int iy = int(v);
    int jy = (iy+1)%640;
    return mix(mix(texelFetch(bedTex,ivec2(ix,iy),0),texelFetch(bedTex,ivec2(ix+1,iy),0),fract(u)),
               mix(texelFetch(bedTex,ivec2(ix,jy),0),texelFetch(bedTex,ivec2(ix+1,jy),0),fract(u)),fract(v));
}

// Seed the banks in world space. The terrain sample under each trunk is
// shared by the reflected and direct rays, including across the loop seam.
vec4 draw(vec2 pixel) {
    vec2 cell = floor(pixel)-vec2(9.0,0.0);
    float a = hash21(cell+vec2(18.14,0.73));
    float b = hash21(cell*vec2(3.71,6.13)+vec2(0.7,0.31));
    float c = hash21(cell.yx+vec2(12.7,9.21));
    vec2 pos = (cell+vec2(0.25)+vec2(a,b)*0.50)*1.5;
    float y = bedSurvey(pos).x;
    float bank = abs(pos.x-tarnCenterX(pos.y));
    float cluster = noise2(vec2(abs(pos.x)*0.52,0.21*pos.y));
    float h = (1.3+3.25*c)*(0.64+0.66*cluster);
    if (bank<5.84 || y<0.18 || c<0.20+0.18*a || (bank<7.3 && b<0.52)) { return vec4(0.0); }
    return vec4(pos.x,y-0.17,pos.y,h);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

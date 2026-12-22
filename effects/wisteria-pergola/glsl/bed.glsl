#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float blossom;
uniform float sunbeams;
uniform float breeze;
uniform float moss;
uniform float petals;
uniform float drift;
uniform float warmth;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float residue(float x, float p) { return x-p*floor(x/p); }
// Only integral row names come through here. Division followed by
// fract can round a row down by one after the walk wraps.

float bendX(float z) {
    float a = z*0.2617993878;
    return 1.117*sin(a)-0.351*cos(2.0*a+0.45);
}

float field(vec2 p, float period) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    float y = i.y-period*floor(i.y/period);
    float z = y+1.0;
    if (z>=period) { z=0.0; }
    return mix(mix(hashCell(vec2(i.x,y)),hashCell(vec2(i.x+1.0,y)),f.x),
               mix(hashCell(vec2(i.x,z)),hashCell(vec2(i.x+1.0,z)),f.x),f.y);
}
float periodic(vec2 p, float freq) { return field(p*freq,24.0*freq); }

vec4 draw(vec2 pixel) {
    vec2 xz = (pixel-vec2(256.0,0.0))/32.0;
    float z = xz.y;
    float dx = xz.x-bendX(z);
    float x = abs(dx);
    float seed = 3.0*step(0.0,dx);
    float a = periodic(xz,1.0);
    float b = periodic(xz,3.0);
    float c = periodic(xz,9.0);
    float d = periodic(xz,23.0);
    float thicket = smoothstep(1.39,5.93,x);
    float earth = 0.033+0.019*b+0.099*a+0.041*c+0.027*d;
    earth += thicket*(0.831+1.071*a+0.48*b+0.211*c+0.187*d);
    float kerb = 1.341+0.049*(a-0.5)+0.03*(b-0.5);
    float w = abs(x-kerb);
    vec2 paving = vec2(dx*1.43,z*1.75);
    float row = floor(paving.y);
    float block = hashCell(vec2(residue(row,42.0),1.0));
    paving.x += block+0.11*b+0.18*fract(row*0.5);
    float id = hashCell(vec2(floor(paving.x),residue(row,42.0)));
    vec2 gaps = abs(fract(paving)-vec2(0.5));
    float chipped = 0.041*(d-0.5)+0.02*(c-0.5);
    float joint = min(0.5-max(gaps.x,gaps.y),0.643-length(gaps))+chipped;
    float stone = smoothstep(0.001,0.065,joint);
    float grade = 0.006+0.019*a+0.021*b+0.009*c+0.014*d;
    float h = grade+stone*(0.031+0.016*id);
    float layer = 0.0;
    if (x>kerb-0.14) {
        float course = z*2.0+0.23*seed;
        float f = hashCell(vec2(seed,residue(floor(course),48.0)));
        float rim = min(0.124-w,0.25-0.5*abs(fract(course)-0.5))+0.39*chipped;
        h = mix(max(0.048,earth*smoothstep(kerb-0.169,kerb+0.14,x)),0.221+0.037*f+0.019*c+0.008*d,smoothstep(-0.017,0.026,rim));
        layer = smoothstep(kerb+0.089,kerb+0.171,x);
        id = f;
        stone = 0.731+0.181*b;
    }
    return vec4(h,stone,layer,id);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

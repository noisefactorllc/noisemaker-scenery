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
uniform float spray;
uniform float daylight;
uniform float caustics;
uniform float breakers;
uniform float cloudsHigh;
uniform float focus;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

// Match the corner hashes in both axes of the repeating reef bed.
float periodic(vec2 p, float n) {
    vec2 period = vec2(n,floor(0.66666667*n+0.5));
    vec2 q = p*period/vec2(12.0,8.0);
    vec2 cell = floor(q);
    vec2 lo = cell-period*floor(cell/period);
    vec2 hi = lo+vec2(1.0);
    hi -= period*floor(hi/period);
    vec2 f = fract(q);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(lo),hashCell(vec2(hi.x,lo.y)),f.x),
               mix(hashCell(vec2(lo.x,hi.y)),hashCell(hi),f.x),f.y);
}

vec4 draw(vec2 pixel) {
    vec2 p = (pixel-vec2(0.5))/72.0;
    float s = periodic(p,11.0);
    float rock = periodic(p+vec2(0.241*s),18.0);
    float b = periodic(p,47.0);
    float g = periodic(p+vec2(0.07*b),121.0);
    float sand = periodic(p,281.0);
    float coral = smoothstep(0.637,0.796,s*0.58+0.34*rock+0.194*b+0.119*g);
    float h = -1.047+0.114*s+0.019*b+0.006*g+0.001*sand;
    h += coral*(0.37+0.079*g+0.077*b+0.047*sand);
    return vec4(h,coral,b,g);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float bloom;
uniform float fracture;
uniform float fissure;
uniform float power;
uniform float current;
uniform float spores;
uniform float focus;
uniform float hue;
uniform float gloss;
uniform float halo;
uniform float trailIntensity;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

// Each spark follows its own looping orbit, with independent phases,
// frequencies and direction. Adjacent search regions overlap so sparks
// can cross their boundaries without clipping the head or its wake.
vec2 orbit(vec2 id, float a, float b, float phase) {
    float r = hashCell(id+vec2(43.0,97.0));
    float s = hashCell(id+vec2(89.0,13.0));
    vec2 rate = floor(vec2(5.0)+11.0*vec2(r,s));
    vec2 arc = sin(rate*phase+6.2831853*vec2(a,b));
    return 0.49*arc+0.14*sin(phase*vec2(2.0,3.0)+6.2831853*vec2(s,r));
}


// Cache adjacent samples together. A spark and its wake use the same
// trajectory, including when the history reaches across the loop seam.
vec4 draw(vec2 pixel) {
    vec2 cell = floor(pixel);
    float bandRow = floor(cell.y/128.0);
    float halfBand = floor(cell.x/64.0);
    float age = 2.0*bandRow+halfBand;
    vec2 id = cell-vec2(64.0*halfBand,128.0*bandRow);
    float a = hashCell(id+vec2(7.0,39.0));
    float b = hashCell(id+vec2(61.0,11.0));
    float phase = 6.28318530718*fract(time)-age*0.016;
    return vec4(orbit(id,a,b,phase),orbit(id,a,b,phase-0.016));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

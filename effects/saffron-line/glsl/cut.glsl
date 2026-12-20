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
uniform float curve;
uniform float snowline;
uniform float sunburst;
uniform float gold;
uniform float windage;
uniform float needles;
uniform float focus;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float saw(float p, float size) { return p-floor(p/size)*size; }
float ridge(float p, float width) { return exp(-sq(p/width)); }

float periodic(vec2 p, float cells) {
    vec2 q = vec2(p.x,p.y*cells/48.0);
    vec2 f = fract(q);
    f = f*f*(vec2(3.0)-2.0*f);
    vec2 a = floor(q);
    float y = saw(a.y,cells);
    float z = saw(a.y+1.0,cells);
    return mix(mix(hashCell(vec2(a.x,y)),hashCell(vec2(a.x+1.0,y)),f.x),
               mix(hashCell(vec2(a.x,z)),hashCell(vec2(a.x+1.0,z)),f.x),f.y);
}

// Bake the track cut in coordinates relative to the rail centreline.
// Heights repeat exactly where the last sleeper meets the first.
vec4 draw(vec2 pixel) {
    float x = (pixel.x-272.0)*0.047;
    float z = pixel.y/16.0;
    float slope = periodic(vec2(0.641*x,z),19.0);
    float lip = periodic(vec2(2.117*x,z),65.0);
    float stone = periodic(vec2(x*5.71,z),161.0);
    float talus = abs(2.0*stone-1.0);
    float grit = periodic(vec2(x*16.3,z),430.0);
    float bed = 0.031*(grit-0.5)+0.013*(stone-0.43);
    float right = smoothstep(1.29,2.12,x+0.318*(lip-0.52));
    float rise = 0.281+(x-1.58)*1.131+0.794*(slope-0.413);
    rise += (0.291*talus+0.397*lip+0.094*grit-0.214);
    float shoulder = 0.081+0.247*lip+0.112*talus;
    float bank = -0.056-1.269*max(0.0,-x-1.38)+shoulder;
    float h = mix(bed,rise,right);
    h = mix(h,bank,1.0-smoothstep(-2.04,-1.2,x+(lip-0.5)*0.434));
    return vec4(h,slope,lip,talus);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

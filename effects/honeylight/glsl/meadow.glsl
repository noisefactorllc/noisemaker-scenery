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
uniform float breeze;
uniform float opening;
uniform float sunlight;
uniform float hover;
uniform float flutter;
uniform float pollen;
uniform float focus;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 p) {
    vec2 q = p;
    float a = 0.52;
    float h = 0.0;
    for (int i = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2(3.75);
        a *= 0.5;
    }
    return h;
}

float sq(float x) {
    return x*x;
}

vec2 unit(float a) {
    return vec2(cos(a),sin(a));
}

float ink(float d, float aa) {
    return 1.0-smoothstep(-aa,aa,d);
}

float glow(float r, float s) {
    return 1.0/(1.0+sq(r/s));
}

float scaleView() {
    return max(1.0/resolution.y,1.12/resolution.x);
}

vec2 view(vec2 pixel) {
    return (pixel-0.5*resolution)*scaleView();
}

vec2 meadow(vec2 pix) {
    float width = smoothstep(0.76,1.68,resolution.x/resolution.y);
    float lens = (0.84+0.16*width)*(0.86+0.28*approach);
    return view(pix)/lens+vec2((0.13+0.23*width)*(travel-0.5),0.14*(altitude-0.5));
}
vec2 flower() {
    return vec2(0.213+0.092*(breeze-0.5),-0.125+0.022*sin(12.566371*fract(time)));
}

vec4 draw(vec2 uv) {
    vec2 p = meadow(uv*resolution);
    float t = 6.2831853*fract(time);
    vec2 sun = p-vec2(0.49,0.34);
    float sunBreak = fbm(p*vec2(4.8,3.4)+0.23*unit(t));
    vec3 c = mix(vec3(0.003,0.011,0.013),vec3(0.091,0.153,0.047),smoothstep(0.16,0.92,sunBreak+0.27*p.y));
    float openingLight = smoothstep(-0.07,0.52,p.x+0.41*sunBreak);
    c = mix(c,vec3(0.68,0.318,0.067),smoothstep(0.57,1.28,sunBreak+0.59*p.y)*openingLight);
    // Circles of confusion on distant seed heads.
    for (int i = 0; i<8; i++) {
        float l = float(i);
        float s = 3.2+0.96*l;
        vec2 q = (p-vec2(travel*0.24,0.07*altitude)/(1.0+l))*s+vec2(19.3*l,63.0*l);
        q.x += 0.07*sin(t*2.0+l);
        float h = hashCell(floor(q));
        vec2 d = fract(q)-vec2(0.41+0.18*h,0.48+0.079*sin(73.0*h));
        float r = length(d)-0.095-0.155*h;
        float soft = 0.035+0.132*focus+0.04*(1.0-h);
        vec3 light = mix(vec3(0.11,0.176,0.041),vec3(1.0,0.636,0.24),h);
        c += light*sq(sq(h))*(0.163*ink(r,soft)+0.023*glow(r,soft*0.55)*ink(r-0.089,0.053))*(0.75+0.25*sin(3.0*t+l));
    }
    c *= (0.37+0.49*openingLight)*0.71+0.23*smoothstep(-0.4,0.33,p.y+0.32*sunBreak);
    c += vec3(1.1,0.49,0.126)*glow(length(sun),0.126)*(0.34+sunlight);
    return vec4(c,1.0);
}

void main() { fragColor = draw(v_texCoord); }

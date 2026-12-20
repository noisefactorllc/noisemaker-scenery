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
uniform float twist;
uniform float lightning;
uniform float sunbreak;
uniform float wind;
uniform float focus;
uniform float motes;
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
float rut(vec2 p) {
    float x = p.x+0.293*p.y+0.057*sin(1.24*p.y)-0.051;
    return abs(abs(x)-0.356);
}
float keyLight(vec2 p, float t) {
    float ray = 0.24*p.x-0.77*p.y+sin(0.713*p.y+0.27*p.x)+0.62*sin(t*2.0);
    float v = 0.39+0.29*sin(ray+t)+0.41*noise2(p*0.33+vec2(sin(t),cos(t)));
    float level = smoothstep(0.49,0.89,v);
    float ridge = exp(-sq(0.16*(p.x-13.1))-sq(0.37*(p.y-19.2)));
    return (0.31+0.81*max(level,ridge))*(0.181+0.96*sunbreak);
}

vec4 draw(vec2 pixel) {
    float t = fract(time)*6.28318531;
    float i = floor(pixel.y);
    float key = hashCell(vec2(i,31.0));
    float z = 0.941+0.098*i+0.078*key+0.00154*i*i;
    float cell = floor(pixel.x)-468.0;
    float root = (cell+0.5-71.0*key)/13.71;
    float seed = hashCell(vec2(cell,i));
    float id = hashCell(vec2(cell,i+151.0));
    float arc = hashCell(vec2(cell,i+207.0));
    float row = smoothstep(0.094,0.206,rut(vec2(root,z)));
    float height = (0.26+0.28*seed+0.404*id)*row;
    float sunlight = keyLight(vec2(root,z),t);
    return vec4(seed,arc,height,sunlight);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

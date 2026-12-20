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
uniform float sunset;
uniform float lightning;
uniform float rain;
uniform float spines;
uniform float wind;
uniform float blossoms;
uniform float petals;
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

float bell(float x) { return exp(-x*x); }
float wash(float z) {
    return 1.514+0.139*z+1.43*sin(0.412*z-1.141)+0.775*sin(0.891*z+0.671);
}
float groundLevel(vec2 p) {
    float bank = 1.0-bell((p.x-wash(p.y))/(0.48+0.039*p.y));
    float ridge = smoothstep(0.2,14.21,p.y);
    float farH = 0.487*fbm(0.142*p)+0.561*noise2(0.223*p+vec2(8.187));
    float h = -0.175*p.y+0.112*sin(0.772*p.y+2.19*p.x);
    h += 0.076*noise2(p*3.53)+0.158*noise2(p*1.41);
    h += (0.211+0.551*ridge)*bank-0.327;
    h += 0.119*abs(p.x)*(0.781+farH*0.36);
    h += ridge*(0.987+0.069*p.y)*(farH-0.47);
    return h;
}

vec4 draw(vec2 pixel) {
    float z = 2.0*exp(pixel.y*0.005936)-3.5;
    float x = (pixel.x-320.0)*(0.01572+0.0042*z);
    vec2 p = vec2(x,z);
    float h = groundLevel(p);
    float grit = noise2(p*31.6);
    float wet = abs(x-wash(z))/(0.171+z*0.022+0.148*grit);
    float seep = smoothstep(2.7,6.81,z)*(1.0-smoothstep(0.86,1.07,wet));
    float stone = noise2(p*7.589);
    h += (1.0-seep)*(0.042*grit+0.12*sq(stone));
    return vec4(h,seep,stone,grit);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

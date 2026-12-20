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

float hill(vec2 p) {
    float x = p.x;
    float z = p.y;
    float base = 0.071*sin(0.71*x-0.41*z)-0.045*sin(1.26*z+0.76*x);
    float valley = 0.38*sin(0.35*x+0.39*z)+0.48*sin(0.143*x-0.293*z+1.7);
    valley += 0.11*sin(0.74*x+0.83*z+0.91*sin(x*0.36));
    valley += 1.91*(noise2(p*vec2(0.071,0.16))-0.51)+0.39*(fbm(p*0.171)-0.5);
    float loft = smoothstep(21.0,51.0,z);
    float h = mix(base,-2.41+valley+loft*0.95,smoothstep(4.7,13.0,z));
    float ridge = exp(-sq((z-19.7+0.31*(x-11.9))*0.31)-sq((x-13.1)*0.134));
    h = mix(h,-0.37+0.091*(x-11.6)+0.071*sin(x*0.53),ridge);
    return h+0.014*noise2(p*2.27)-1.34*smoothstep(52.1,67.9,max(abs(x),z));
}

vec4 draw(vec2 pixel) {
    vec2 p = (pixel-vec2(256.0,11.0))*vec2(0.25,0.19);
    float h = hill(p);
    float ax = (hill(p+vec2(0.086,0.0))-hill(p-vec2(0.086,0.0)))/0.172;
    float az = (hill(p+vec2(0.0,0.086))-hill(p-vec2(0.0,0.086)))/0.172;
    return vec4(h,ax,az,0.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

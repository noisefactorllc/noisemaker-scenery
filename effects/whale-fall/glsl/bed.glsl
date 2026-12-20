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
uniform float erosion;
uniform float vents;
uniform float current;
uniform float plumes;
uniform float sunlight;
uniform float focus;
uniform float snow;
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

float spine(float z) {
    return 3.931*cos(0.143*z+0.271)-2.031;
}
float trench(float z) {
    return -0.024*z+0.127*sin(1.237*z);
}
float smoothMin(float a, float b, float r) {
    float h = max(r-abs(a-b),0.0);
    return min(a,b)-0.25*h*h/r;
}

vec4 draw(vec2 pixel) {
    float z = 2.0*exp(pixel.y*0.00489)-3.1;
    float x = (pixel.x-384.0)*(0.0123+0.0041*z);
    vec2 q = vec2(x,z);
    float bed = fbm(q*1.169);
    float shelf = smoothstep(2.171,4.611,abs(x-spine(z)+0.111*z));
    float rubble = noise2(q*5.77);
    float grit = noise2(q*37.71);
    float rock = 0.847*sq(bed)+0.102*rubble+0.061*sq(grit);
    float stone = 1.0-smoothstep(0.131,0.452,abs(x-spine(z)));
    float h = trench(z)+0.105*(bed-0.5)+0.007*grit+0.034*rubble;
    h += (0.227+1.296*shelf)*(1.0-0.87*stone)*rock-0.117;
    float shoal = smoothstep(0.381,0.679,noise2(q*2.731))*(0.059+0.089*rubble);
    h += shoal*(1.0-stone);
    return vec4(h,rock+0.371*shoal,rubble,grit);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

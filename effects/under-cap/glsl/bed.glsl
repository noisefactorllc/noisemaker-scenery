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
uniform float filaments;
uniform float fluting;
uniform float spread;
uniform float undulation;
uniform float transmission;
uniform float dew;
uniform float veil;
uniform float focus;
uniform float aperture;
uniform float drift;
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
    for (int i = 0; i < 5; i++) {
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

vec4 draw(vec2 pixel) {
    vec2 p = vec2((pixel.x-448.0)*0.0167,pixel.y*0.0247-1.07);
    float fine = fbm(p*5.83);
    float patchy = fbm(p*vec2(1.13,1.73));
    float chips = noise2(37.11*p);
    float channel = abs(p.x+0.411+0.29*sin(p.y*1.11));
    float rise = smoothstep(0.091,2.971,channel);
    float h = -0.091+0.73*rise+0.571*(patchy-0.5)+0.261*(fine-0.377)+0.069*(chips-0.47);
    h += 0.21*sin(p.y*1.17)*rise;
    h -= 0.421*(1.0-smoothstep(0.0,2.11,p.y))*exp(-sq(p.x*1.317));
    return vec4(h,patchy,fine,chips);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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

float sq(float a) { return a*a; }

float bell(float x) { return exp(-x*x); }
float wash(float z) {
    return 0.73+0.159*z+(0.21+0.043*z)*sin(1.23*z-0.11)+0.291*sin(0.614*z+0.71)+0.084*sin(3.23*z+0.27);
}
float groundLevel(vec2 p) {
    float bank = 1.0-bell((p.x-wash(p.y))/(0.48+0.039*p.y));
    float ridge = smoothstep(0.2,14.21,p.y);
    float farH = 0.487*fbm(0.142*p)+0.561*noise2(0.223*p+vec2(8.187));
    float h = -0.152*p.y+0.112*sin(0.772*p.y+2.19*p.x);
    h += 0.076*noise2(p*3.53)+0.158*noise2(p*1.41);
    h += (0.191+0.431*ridge)*bank-0.327;
    h += 0.144*abs(p.x)*(0.781+farH*0.36);
    h += ridge*(0.987+0.069*p.y)*(farH-0.47);
    return h;
}

vec4 draw(vec2 pixel) {
    float z = 2.0*exp(pixel.y*0.005936)-3.5;
    float x = (pixel.x-320.0)*(0.01572+0.0042*z);
    vec2 p = vec2(x,z);
    float h = groundLevel(p);
    float grit = noise2(p*31.6);
    float across = abs(x-wash(z));
    float width = max(0.081,0.053+z*0.011+0.091*grit+0.079*sin(z*3.1)+0.051*noise2(p*2.7));
    float wet = across/width;
    float seep = smoothstep(1.49,3.77,z)*(1.0-smoothstep(0.81,1.073,wet));
    float stone = noise2(p*7.589);
    float strata = fbm(vec2(x-0.61*z,z+0.31*x)*3.18);
    float outcrop = smoothstep(0.46,0.77,strata)*smoothstep(0.61,1.39,wet);
    h += (1.0-seep)*(0.046*grit+0.079*sq(stone)+0.16*outcrop);
    float stream = -0.104*z-0.095+0.041*sin(z*1.641);
    float edge = smoothstep(0.77,1.83,wet);
    float bank = stream+edge*(0.083*stone+0.037*grit+0.021);
    float path = 1.0-smoothstep(1.17,3.77,wet);
    h = mix(h,mix(bank,max(h,bank),edge),path*smoothstep(0.73,2.41,z));
    float cobble = smoothstep(0.501,0.761,noise2(vec2(4.71*x,4.11*z))+0.111*grit)*path*smoothstep(1.0,2.37,z);
    h += 0.113*cobble;
    seep *= 1.0-smoothstep(0.071,0.37,cobble);
    return vec4(h,seep,stone,grit);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

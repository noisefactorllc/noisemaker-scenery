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
uniform float heat;
uniform float glaze;
uniform float focus;
uniform float motes;
uniform highp sampler2D clayTex;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float turnTime() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
float gradeY(float z) { return 0.117*z; }
vec3 camera() {
    float t = turnTime();
    float z = -0.041+0.79*(approach-0.5)+0.071*sin(2.0*t);
    return vec3(0.503+0.399*(travel-0.5),1.213+0.371*(altitude-0.5)+gradeY(z),z);
}

vec4 clayAt(vec2 p) {
    vec2 q = abs(fract(p/9.0)*2.0-vec2(1.0))*958.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(clayTex,i,0),texelFetch(clayTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(clayTex,i+ivec2(0,1),0),texelFetch(clayTex,i+ivec2(1,1),0),f.x),f.y);
}
vec4 draw(vec2 pixel) {
    vec2 uv = pixel/vec2(1280.0,384.0);
    vec2 q = uv*vec2(2.19,0.911)-vec2(1.313,0.0);
    float t = turnTime();
    vec3 c = vec3(1.117,1.491,1.731)*(1.191-0.57*q.y);
    for (int i = 0; i<4; i++) {
        float k = float(i);
        float x = q.x+0.009*k*camera().x;
        float n = noise2(vec2(4.711*x,43.39*k));
        float edge = 0.581-0.079*k+0.133*n+0.031*noise2(vec2(71.1*x,k));
        float skip = sin(17.13*x+2.391*k);
        float need = 0.039*hashCell(vec2(floor(x*139.71),k));
        float pine = 1.0-abs(fract(x*139.71)-0.5)*2.0;
        float h = q.y-edge-0.081*skip;
        vec4 mist = clayAt(vec2(x*1.91+0.131*sin(t),q.y*9.711+0.117*cos(t))+vec2(k*2.41));
        float fog = smoothstep(0.39,0.79,mist.x-h*3.171-0.131);
        vec3 woods = vec3(0.147,0.231,0.217)*(0.71+0.67*mist.y);
        vec3 air = mix(vec3(0.857,0.891,0.957),woods,0.31*k);
        c = mix(c,air,smoothstep(-0.001,0.001,need*pine-h));
        c += fog*vec3(0.139,0.171,0.211);
    }
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

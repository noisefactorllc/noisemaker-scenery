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
uniform float flowers;
uniform float breeze;
uniform float sunlight;
uniform float petals;
uniform float wetness;
uniform float lamps;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float season() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float street(float z) {
    float a = 6.28318530718 * fract(z / 40.0);
    return 0.78 * sin(a - 0.17) + 0.14 * cos(a * 2.0 + 1.271);
}

vec3 camera() {
    float z = 40.0*fract(travel);
    return vec3(street(z)-0.711+1.291*(approach-0.5),0.974+0.966*altitude+0.039*sin(4.0*season()),z);
}
vec4 draw(vec2 pixel) {
    float id = floor(pixel.x);
    float seed = hashCell(vec2(id,3.0));
    float randomZ = hashCell(vec2(id,181.0));
    float cycle = 2.0+floor(4.0*hashCell(vec2(id,51.0)));
    float life = fract(seed+fract(time)*cycle);
    float angle = 6.28318531*life;
    float sway = season()*3.0+11.7*seed;
    float z = 40.0*randomZ+0.481*cos(sway)+0.417*sin(angle*2.0);
    float x = 9.7*(hashCell(vec2(id,41.0))-0.5)+street(z);
    x += 0.317*cos(angle*2.0)+breeze*(1.7*life+0.617*sin(sway+angle));
    float y = 4.71-4.591*life+0.143*sin(angle*3.0+sway);
    vec3 eye = camera();
    float dz = 40.0*fract((z-eye.z+3.0)/40.0)-3.0;
    float alpha = smoothstep(0.0,0.11,life)*(1.0-smoothstep(0.87,1.0,life));
    alpha *= smoothstep(0.41,1.3,dz)*(1.0-smoothstep(22.0,34.0,dz));
    return vec4(x-eye.x,y-eye.y,dz,alpha);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

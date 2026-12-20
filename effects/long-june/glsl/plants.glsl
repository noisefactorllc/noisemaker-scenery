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
uniform float wind;
uniform float bloom;
uniform float sunset;
uniform float motes;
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

// Store the moving receptacle, corolla axis, root and joint once per plant.
vec4 draw(vec2 pixel) {
    float t = fract(time)*6.28318531;
    float i = floor(pixel.y);
    float k = floor(i*0.5);
    float signX = 1.0-4.0*fract(i*0.5);
    float a = hashCell(vec2(i,13.0));
    float b = hashCell(vec2(i,37.0));
    float c = hashCell(vec2(i,79.0));
    float z = 10.0*fract((k+0.73*b)/18.0+0.09-fract(time))-0.51;
    float x = signX*(0.39+1.41*sq(a));
    float r = 0.045+0.107*sq(c);
    float h = 0.38+0.74*b;
    if (fract(k*0.25) == 0.0) {
        x = signX*(0.42+0.23*c);
        r = 0.171+0.089*a;
        h = 0.49+0.33*c;
    }
    if (i == 0.0) { x = 0.62; z = 10.0*fract(0.151-fract(time))-0.51; h = 0.59; r = 0.34; }
    float u = 3.0*t+1.31*x+1.1*k;
    float swing = wind*(0.13*sin(u)+0.081*cos(t*2.0+7.4*c));
    float lean = 0.091*(a-0.47)+swing;
    float bow = -0.036-0.54*a;
    if (r > 0.19) { bow = -0.74; }
    vec3 axis = normalize(vec3(-0.33*signX+lean,0.61+0.46*b,bow));
    vec3 root = vec3(x,-0.16,z);
    vec3 joint = vec3(x+0.26*lean,0.46*h,z+0.071*cos(u));
    vec3 tip = vec3(x+lean,h+0.31*swing,z+0.074*sin(u));
    if (pixel.x < 1.0) { return vec4(tip,r); }
    if (pixel.x < 2.0) { return vec4(axis,a); }
    if (pixel.x < 3.0) { return vec4(joint,b); }
    return vec4(root,c);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

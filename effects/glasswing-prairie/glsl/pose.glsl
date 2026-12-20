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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float gust;
uniform float furl;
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

// Store the local frame and the surface key once per solid.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718*fract(time);
    float g = floor(pixel.y/9.0);
    float j = floor(pixel.y)-g*9.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    float z = 2.56+g*0.761;
    float x = (seed-0.5)*z*1.49;
    if (g == 0.0) { x = 0.91; }
    float sway = gust*0.44*sin(t*2.0+0.47*z)+0.16;
    vec3 stem = vec3(sway,1.0,0.12);
    vec3 foot = vec3(x,-0.13,z);
    float h = 1.17+1.16*hashCell(vec2(g,31.1));
    vec3 center = foot+stem*h*0.5;
    vec3 direction = stem;
    vec3 extent = vec3(0.022,h*length(stem)*0.56,0.022);
    float yaw = seed-0.48;
    key = 2.0;
    if (j > 0.0 && j < 5.0) {
        float wing = 1.0-4.0*fract(j*0.5);
        float u = wing*(0.33+0.86*furl+0.41*a);
        direction = normalize(vec3(u+sway,1.62-0.41*j,0.71*(c-0.5)));
        extent = vec3(0.13+0.11*b,0.32+0.19*a,0.023);
        center = foot+stem*h+direction*extent.y*0.83;
        key = a;
    } else if (j >= 5.0) {
        direction = normalize(stem+vec3(a-0.5,0.0,c-0.5));
        center = foot+stem*h*(0.71+j*0.033);
        extent = vec3(0.048,0.091,0.039);
        key = 1.5;
    }
    vec3 axis = normalize(direction);
    vec3 right = normalize(cross(axis,vec3(sin(yaw),0.0,cos(yaw))));
    vec3 front = cross(right,axis);
    if (pixel.x < 1.0) { return vec4(center,key); }
    if (pixel.x < 2.0) { return vec4(right,extent.x); }
    if (pixel.x < 3.0) { return vec4(axis,extent.y); }
    return vec4(front,extent.z);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

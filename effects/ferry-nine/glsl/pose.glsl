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
uniform float traffic;
uniform float wave;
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
    float g = floor(pixel.y/11.0);
    float j = floor(pixel.y)-g*11.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    float row = floor(g*0.5);
    float angle = j*2.39996+seed*6.28;
    vec3 direction = vec3(0.0,1.0,0.0);
    float yaw = angle;
    vec3 extent = vec3(1.0);
    vec3 center = vec3(0.0);
    float x = (g-11.5)*3.18;
    float z = 16.2+0.37*x;
    center = vec3(x,4.37,z);
    extent = vec3(1.71,0.36,2.5);
    yaw = -0.354;
    if (j >= 1.0) {
    float u = x+0.35*(j-6.0);
    float left = 0.029*sq(min(abs(x-1.59),14.0));
    float rightY = 0.029*sq(min(abs(x+1.59),14.0));
    float rise = (rightY-left)/3.18;
    float mid = 0.5*(left+rightY)+1.13+0.11*wave;
    float h = mid+(u-x)*rise;
    center = vec3(u,4.51+0.5*h,z-2.28+0.37*(u-x));
    extent = vec3(0.038,h*0.5,0.046);
    if (j == 1.0) {
    extent = vec3(0.11,1.61*sqrt(1.1369+rise*rise),0.092);
    center = vec3(x,4.51+mid,z-2.28);
    direction = vec3(1.0,rise,0.37);
    key = 2.0;
    }
    }
    if (j == 2.0 && (g == 8.0 || g == 15.0)) {
    center = vec3(x,5.87,z);
    extent = vec3(0.53,7.0,2.49);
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

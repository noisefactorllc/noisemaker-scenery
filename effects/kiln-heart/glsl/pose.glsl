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
uniform float incline;
uniform float lift;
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
    float g = floor(pixel.y/12.0);
    float j = floor(pixel.y)-g*12.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    float yaw = 0.0;
    vec3 center = vec3(0.0);
    vec3 direction = vec3(0.0,1.0,0.0);
    vec3 extent = vec3(1.0);
    if (g < 16.0) {
        float tier = floor(g*0.25);
        float theta = 1.57079633*(g-tier*4.0+j/12.0)+t*(1.0-4.0*fract(tier*0.5))+0.26*tier;
        float r = 1.44+tier*1.16;
        float tilt = 0.71*(incline-0.48)*sin(tier*2.16+0.74)+0.084*cos(t+tier);
        vec3 radial = vec3(cos(theta),sin(theta)*sin(tilt),sin(theta)*cos(tilt));
        vec3 tangent = vec3(-sin(theta),cos(theta)*sin(tilt),cos(theta)*cos(tilt));
        center = vec3(0.0,3.51+tier*1.17+lift*1.18,13.71)+radial*r;
        direction = tangent;
        yaw = 1.570796-theta;
        extent = vec3(0.41,0.061*r,0.42);
        key = tier;
    } else {
        float z = 4.1+floor((g-16.0)*0.5)*4.69;
        center = vec3(side*6.81,5.1,z);
        extent = vec3(0.74,6.17,0.77);
        if (j >= 1.0 && j < 6.0) {
            center.x += (j-3.0)*0.47;
            extent = vec3(0.13,6.46,0.91);
        } else if (j >= 6.0) {
            center.y = (j-6.0)*1.97;
            extent = vec3(1.21,0.17,2.39);
        }
        key = 5.0;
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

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
uniform float shutter;
uniform float lamps;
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

    // Walled lane and stepped hilltop citadel. Keep the stair clear.
    float row = floor(g*0.5);
    float z = 3.1+row*4.4;
    float x = side*(4.82+seed*3.6)+1.54*sin(z*0.24);
    float h = 2.68+row*0.79+3.21*seed;
    if (side < 0.0 && row > 0.0) { x -= row*1.86; h *= 0.92; }
    if (row > 6.0) { x = 5.0+side*(row-6.0)*3.61; h = 9.34+8.7*seed; }
    float yaw = 0.17*(seed-0.5);
    vec3 direction = vec3(0.0,1.0,0.0);
    vec3 center = vec3(x,h*0.5-0.53,z);
    vec3 extent = vec3(2.84,h*0.5+0.51,2.32);
    key = seed;
    if (j == 1.0) {
        center = vec3(x-side*2.03,0.64*h,z-1.24);
        extent = vec3(0.94,h*0.69,1.37);
    } else if (j == 2.0) {
        center = vec3(x+side*3.37,0.0,z+1.7);
        extent = vec3(2.7,1.37*h,2.19);
    } else if (j == 3.0) {
        center = vec3(x,h-0.21,z);
        extent = vec3(2.98,0.11,2.51);
    } else if (j == 4.0) {
        center = vec3(x-side*2.68,h*0.46,z-1.17);
        extent = vec3(1.24,0.065,1.89);
        direction = vec3(-side*0.31,1.0,0.08);
        key = 2.0+a;
    } else if (j > 4.0) {
        center = vec3(x-2.37+(j-5.0)*1.53,h,z-2.16);
        extent = vec3(0.21,0.32,0.17);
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

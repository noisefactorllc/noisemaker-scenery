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
uniform float wind;
uniform float runnel;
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
    float g = floor(pixel.y/15.0);
    float j = floor(pixel.y)-g*15.0;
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

    // A tapered bole, exposed roots and lateral sprays under a moving crown.
    float z = 3.6+2.68*row+seed*1.69;
    float x = side*(3.06+seed*6.1+0.065*row);
    if (g == 1.0) { x = -3.3; }
    if (g == 4.0) { x = 4.4; }
    if (g > 27.0) { x *= 0.89; }
    float size = 0.36+0.98*hashCell(vec2(g,13.0));
    vec3 foot = vec3(x,-0.6,z);
    vec3 bole = vec3((seed-0.57)*0.19,1.0,(size-0.91)*0.13);
    vec3 spoke = vec3(cos(angle),0.0,sin(angle));
    direction = bole;
    extent = vec3(size,40.0,size);
    center = foot+bole*14.0;
    if (j > 0.0 && j < 6.0) {
        center = foot+spoke*size*0.91+vec3(0.0,1.28,0.0);
        direction = vec3(0.0,1.0,0.0)-spoke*(0.91+0.74*c);
        extent = vec3(0.42*size,1.4+size*1.45,0.38*size);
        yaw = 0.0;
    }
    if (j >= 6.0) {
        float rise = 4.37+6.47*a+row*0.17;
        float shift = wind*sin(angle+t*2.0+z)*0.43;
        center = foot+bole*rise+spoke*(1.1+c)+vec3(shift,shift*0.47,0.0);
        extent = vec3(0.78+1.56*b,0.064+0.43*c,0.97);
        direction = vec3(0.88*(a-0.5),1.0,0.4*(b-0.5));
        key = 2.0+b;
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

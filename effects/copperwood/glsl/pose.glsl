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
uniform float spread;
uniform float twist;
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
    float g = floor(pixel.y/18.0);
    float j = floor(pixel.y)-g*18.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    float row = floor(g*0.5);
    float z = 3.64+row*3.39+seed*2.1;
    float x = side*(2.21+3.1*seed)+1.51*sin(z*0.34);
    float h = 3.11+seed*3.14;
    float angle = j*2.39996+seed*6.28+twist*1.39;
    vec3 spoke = vec3(cos(angle),0.0,sin(angle));
    vec3 base = vec3(x,-0.26,z);
    float yaw = 1.570796-angle;
    vec3 direction = vec3(0.14*sin(z),1.0,0.04);
    vec3 extent = vec3(0.83,1.02*h,0.81);
    vec3 center = base+direction*h*0.46;
    if (j >= 1.0 && j < 6.0) {
        direction = normalize(spoke+vec3(0.0,-0.39,0.0));
        center = base+vec3(0.0,0.81,0.0)+direction*0.79;
        extent = vec3(0.34,1.92,0.41);
    } else if (j >= 6.0) {
        center = base+direction*h*(0.57+0.047*(j-6.0));
        direction = normalize(spoke*(0.79+1.61*spread)+vec3(0.0,0.97+0.46*a,0.0));
        center += direction*1.14;
        extent = vec3(0.49+0.38*c,1.41+b*0.57,0.051);
        key = 1.0+a;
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

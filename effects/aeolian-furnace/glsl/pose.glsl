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
uniform float pitch;
uniform float heat;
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
    float g = floor(pixel.y/19.0);
    float j = floor(pixel.y)-g*19.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    // Swept vanes built from contiguous chords of a rotating curved blade.
    float z = 8.1+g*3.71;
    float x = side*(4.1+seed*0.36*z);
    if (g == 0.0) { x = -3.19; }
    float r = 2.34+1.39*seed;
    vec3 hub = vec3(x,r*1.39+0.46,z);
    float yaw = 0.0;
    vec3 direction = vec3(0.0,1.0,0.0);
    vec3 center = hub;
    vec3 extent = r*vec3(0.139,0.139,0.18);
    key = 2.0;
    if (j < 15.0) {
        float blade = floor(j/5.0);
        float radial = (j-5.0*blade)*0.2;
        float spin = blade*2.0943951+t*(1.0+floor(seed*2.0))+seed*6.28;
        float a0 = spin+0.79*sq(radial);
        float a1 = spin+0.79*sq(radial+0.2);
        vec3 p0 = radial*vec3(cos(a0),sin(a0),pitch*0.21);
        vec3 p1 = (radial+0.2)*vec3(cos(a1),sin(a1),pitch*0.21);
        center += 0.5*r*(p0+p1);
        direction = p1-p0;
        extent = r*vec3((0.074+0.046*pitch)*(1.0-0.91*radial),length(direction)*0.56,0.017);
        key = radial;
    } else if (j > 15.0) {
        float theta = 2.0943951*j;
        vec3 foot = vec3(x+0.86*cos(theta),-0.41,z+0.74*sin(theta)+0.43);
        vec3 support = hub+vec3(0.0,0.0,0.44);
        center = 0.5*(foot+support);
        direction = support-foot;
        extent = vec3(0.089,0.5*length(direction)+0.13,0.094);
        key = 3.0;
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

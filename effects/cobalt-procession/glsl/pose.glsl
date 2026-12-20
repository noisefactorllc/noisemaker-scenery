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
uniform float ascend;
uniform float bankAngle;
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
    float g = floor(pixel.y/4.0);
    float j = floor(pixel.y)-g*4.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    // The next stair replaces the previous one behind the eye.
    float stepZ = 32.0*fract(g/32.0-fract(time))-2.0;
    float u = g*0.19634954;
    float x = 3.41*sin(u);
    float y = stepZ*0.191+0.051*ascend*cos(3.0*t+u*3.0);
    vec3 center = vec3(x,y,stepZ*1.14);
    float yaw = 0.49*cos(u);
    vec3 direction = vec3(bankAngle*0.091*sin(u),1.0,0.024*cos(2.0*u+2.0*t));
    vec3 extent = vec3(1.91,0.159,0.721);
    key = 0.0;
    if (j == 1.0) {
        center.y += 0.124;
        center += vec3(-sin(yaw)*0.649,0.0,-cos(yaw)*0.649);
        extent = vec3(1.94,0.03,0.063);
        key = 1.0;
    } else if (j > 1.0) {
        float edge = 2.0*j-5.0;
        float h = 0.27+1.91*step(0.91,cos(u*8.0));
        center += vec3(edge*cos(yaw)*1.81,h*0.5,-edge*sin(yaw)*1.81);
        extent = vec3(0.117,h*0.5,0.117);
        key = 2.0;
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

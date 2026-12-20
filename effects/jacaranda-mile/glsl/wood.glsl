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
    float a = 6.28318530718*fract(z/40.0);
    return 0.91*sin(a-0.17)+0.481*cos(a*2.0+1.271);
}
vec3 camera() {
    float z = 40.0*fract(travel);
    return vec3(street(z)+1.351*(approach-0.5),1.091+1.071*altitude+0.039*sin(4.0*season()),z);
}

vec3 trunk(float k, float id, float signX) {
    float u = k/4.0;
    float x = 0.281*sin(k*1.319+id*1.1)*u-signX*0.37*u;
    float y = 2.931+0.719*hashCell(vec2(id,171.0));
    return vec3(x,y*u-0.117,u*0.471*sin(id*31.0+k*0.571));
}
vec3 bough(float k, float id, float side, float v) {
    float seed = id*7.3+k*1.89;
    float pitch = 0.171+0.319*hashCell(vec2(k,id+21.0));
    vec3 start = trunk(3.0+step(1.5,k),id,side);
    vec3 dir = vec3(0.0);
    if (k < 0.5) { dir = vec3(-side*4.31,1.973,0.911); }
    else if (k < 1.5) { dir = vec3(-side*2.787,2.141,-3.91); }
    else if (k < 2.5) { dir = vec3(-side*2.819,3.231,3.761); }
    else if (k < 3.5) { dir = vec3(side*1.671,3.31,-2.711); }
    else { dir = vec3(side*1.91,3.571,2.911); }
    vec3 curl = vec3(0.219*cos(seed+v*13.7),pitch*sin(v*4.37)+0.19*sin(seed)*sin(v*6.28),0.211*sin(3.01*seed+v*9.11));
    curl += vec3(1.27*sin(seed*3.31),0.93*sin(seed),0.719*cos(seed))*v;
    return start+v*dir+curl*smoothstep(0.0,0.23,v);
}
vec3 twig(float k, float j, float id, float side, float u) {
    float r = hashCell(vec2(id+3.0*j,11.0+k));
    float az = 2.3971*j+1.91*k+id*3.11;
    float v = 0.25+floor(0.5*j)*0.25;
    vec3 start = bough(k,id,side,v);
    vec3 dir = vec3(cos(az),0.31+0.711*r,sin(az))*(0.91+1.311*r);
    float wind = breeze*sin(2.0*season()+id*3.17+1.391*k);
    return start+dir*u+vec3(0.141*wind,0.051*cos(az+season()),0.041*wind)*u*u;
}
// Grow the same hierarchy on each side of the seam. Segment endpoints
// are stored relative to the eye to preserve precision at the nearest tree.
vec4 draw(vec2 pixel) {
    int tree = int(pixel.y)/2;
    int order = tree%8;
    float id = float(order);
    float side = 2.0*float(order%2)-1.0;
    float z = 6.811+10.0*float(order/2)+side*0.431+1.317*(hashCell(vec2(id,11.0))-0.5);
    float x = street(z)+side*(4.811+0.31*hashCell(vec2(id,3.0)));
    vec3 eye = camera();
    float dz = 40.0*fract((z-eye.z+8.0)/40.0)-8.0+40.0*float(tree/8);
    vec3 root = vec3(x-eye.x,-eye.y,dz);
    int index = int(pixel.x);
    float end = float(int(pixel.y)%2);
    vec3 p = vec3(0.0);
    float size = 0.0;
    if (index < 4) {
        float k = float(index)+end;
        p = trunk(k,id,side);
        size = 0.517-0.067*k+0.273*bell(k*1.57);
    } else if (index < 24) {
        float k = float((index-4)/4);
        float v = (float(index%4)+end)*0.25;
        p = bough(k,id,side,v);
        size = 0.241-0.201*v+0.037*hashCell(vec2(id,k+3.0));
    } else if (index < 64) {
        float k = float((index-24)/8);
        float j = float(index%8);
        p = twig(k,j,id,side,end);
        size = 0.073-0.051*end;
        if (end > 0.5) { size = 0.79+0.531*hashCell(vec2(j+id*17.31,k+7.0)); }
    } else {
        float k = float((index-64)%5);
        float j = 2.0*floor(float(index-64)/5.0);
        vec3 dir = vec3(sin(17.71*k+j),0.391,cos(id*7.19+j));
        p = twig(k,j,id,side,0.61)+dir*(0.971*end);
        size = 0.039;
        if (end > 0.5) { size = 0.611+0.371*hashCell(vec2(id,float(index))); }
    }
    return vec4(root+p,size);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

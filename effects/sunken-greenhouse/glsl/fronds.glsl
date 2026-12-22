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
uniform float foliage;
uniform float daylight;
uniform float steam;
uniform float ripple;
uniform float focus;
uniform float motes;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sq(float a) { return a*a; }

float season() { return 6.28318530718*fract(time); }

vec3 bole(float u) {
    float a = u*6.91;
    return vec3(2.87-3.211*sq(u)+0.231*sin(a),-0.31+6.61*u+0.29*sin(a*1.71),9.671-1.913*u+0.39*cos(a*0.87));
}
vec4 branch(int k, float t, float u) {
    float id = float(k/8);
    float a = hashCell(vec2(id,1.13));
    float b = hashCell(vec2(id,3.31));
    float r = 0.079+0.543*(1.0-u);
    vec3 p = bole(u);
    if (id>0.0) {
        float phi = 2.399*id+0.711;
        float start = 0.37+0.521*b;
        if (id<5.0) { start = 0.071; }
        vec3 root = bole(start);
        float depth = (1.77+2.13*a)*u;
        vec2 dir = vec2(sin(phi),cos(phi));
        vec2 d = depth*dir+vec2(dir.y,-dir.x)*(sin(9.71*u+id)-sin(id))*0.171;
        float y = 1.91*sq(u)+0.219*sin(13.19*u+id)*u;
        if (id<5.0) { y = -0.437*u+0.13*sin(4.71*u); d *= 0.51; }
        if (id==9.0) { d = vec2(-2.711*u,-1.691*u); y = 0.27*sin(u*7.0)+1.411*u; }
        p = root+vec3(d.x,y,d.y);
        r = 0.023+(0.127+0.161*a)*sq(1.0-u);
    }
    if (id>=20.0) {
        float z = 1.611+3.71*floor((id-20.0)*0.31);
        float x = 5.911*(a-0.5);
        float roof = 3.551+3.281*sqrt(max(0.0,1.0-sq(x/3.281)));
        float len = 1.73+3.319*b;
        float sway = 0.11*sin(t+id+u*1.17)*u+0.013*sin(9.71*u);
        p = vec3(x+sway,roof+0.071-u*len,z+0.051*sin(5.0*u+id)*u);
        r = (0.051+0.067*b)*(1.07-0.71*u);
    }
    return vec4(p,r);
}
// Arched rachis. Each rosette unfurls independently in a patch of wall or masonry.
vec4 draw(vec2 pixel) {
    int k = int(pixel.x);
    float id = floor(pixel.y/2.0);
    if (id>=12.0) {
        int index = int(id-12.0)*80+k;
        return branch(index,season(),(float(k%8)+floor(pixel.y-2.0*id))*0.125);
    }
    float j = id*80.0+float(k);
    float g = floor(j/10.0);
    float h = floor(g*0.5);
    float side = float(int(g)%2)*2.0-1.0;
    float s = hashCell(vec2(g,39.0));
    float v = hashCell(vec2(g,31.0));
    float a = hashCell(vec2(j,41.0));
    float b = hashCell(vec2(j,91.0));
    float c = hashCell(vec2(j,51.0));
    float u = hashCell(vec2(g,61.0));
    float t = season();
    float z = 0.84+h*0.459+0.37*s;
    float y = 0.211;
    float x = 2.937;
    float extent = 0.253+0.221*u;
    if (v>0.37) { y = 0.937; x = 3.011; }
    if (int(h)%5==1) { extent *= 1.91; }
    if (int(h)%7==4) { y = 3.41; x = 3.169; }
    if (h==3.0 && side<0.0) { y = 0.93; x = 3.091; z = 3.17; extent = 0.54; }
    float az = 2.399*j+0.071*sin(t+g*1.31);
    float len = extent*(0.67+0.491*a)*(0.81+0.37*foliage);
    vec3 base = vec3(side*x,y-0.031,z);
    if (side<0.0 && h<3.0) {
        base = vec3(-3.017,0.197+0.131*h,0.781+0.417*h);
        len *= 0.939;
    }
    if (side<0.0 && h==3.0) {
        base = vec3(-3.031,0.919,2.811);
        len = 0.411+0.63*a;
        if (j<64.0) { az = 0.057+0.379*(j-60.0)+0.071*cos(t); len += 0.119; }
    }
    if (h>=40.0) {
        float u0 = 0.219+0.571*s;
        float v0 = floor(u0*8.0)*0.125;
        base = mix(bole(v0),bole(v0+0.125),fract(8.0*u0));
        len = (0.371+0.71*a)*(0.731+0.37*foliage);
    }
    if (h>=36.0 && h<40.0) {
        base = vec3(2.931*side,0.171,0.49+0.57*(h-36.0));
        len = 0.17+0.33*a;
    }
    if (pixel.y-2.0*id<1.0) { return vec4(base,len); }
    float rise = 1.071+1.679*b+0.17*sin(az+2.0*t);
    float droop = 1.73+0.571*c;
    if (y<0.5) { droop = min(droop,rise+0.271); }
    return vec4(cos(az),sin(az),rise,droop);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float flight;
uniform float wingbeat;
uniform float silkTint;
uniform float lanterns;
uniform float mist;
uniform float ripples;
uniform float motes;
uniform float focus;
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

float bank(vec2 p) {
    float x = abs(p.x+0.071*sin(2.11*p.y+0.029*p.x));
    float coast = x-0.627-0.087*sin(p.y*1.761)+0.074*cos(p.y*4.81);
    float h = 0.537*coast+0.163*max(0.0,x-1.311);
    float rocks = noise2(p*vec2(3.367,2.714))+0.43*noise2(p*11.91);
    return h+0.306*(rocks-0.697)+0.041*cos(5.81*x+2.311*p.y);
}

vec3 fiddle(float seed, float u, float t) {
    vec2 q = vec2(0.091*u,0.681*u);
    if (u > 0.481) {
        float v = (u-0.481)/0.519;
        float theta = 9.611*v;
        float r = 0.119*exp(-1.971*v);
        q = vec2(0.162+0.01*v-r*cos(theta),0.328+r*sin(theta));
    }
    float motion = 0.021*u*sin(3.0*t+seed*4.73);
    float size = 0.791+0.231*cos(1.67*seed);
    float x = -1.047+seed*0.131;
    float z = 1.231+0.116*seed;
    float h = bank(vec2(x,z));
    return vec3(x+size*q.x+motion,h-0.036+q.y*size,z-0.041*u+motion);
}

// Low branches overhang the water. Long veins converge at the tips of the leaves.
vec3 overhang(float k, float u, float t) {
    float s = 2.0*k-1.0;
    float x = s*(1.791-1.04*u+0.13*sin(u*4.711));
    float y = 1.861-0.391*u+0.041*cos(7.81*u)+0.031*u*sin(t*2.0+k*1.41);
    float z = 1.191+1.91*k+u*0.471;
    if (k > 0.5) { y += 1.313; x *= 2.114; }
    return vec3(x,y,z);
}
vec4 draw(vec2 pixel) {
    float i = floor(pixel.y);
    float t = 6.28318531*fract(time);
    if (i >= 384.0) {
        float j = i-384.0;
        float k = floor(j/48.0);
        float u = fract(j/48.0)*48.0;
        if (u < 12.0) {
            if (pixel.x < 1.0) { return vec4(overhang(k,u/12.0,t),0.023-0.001*u); }
            return vec4(overhang(k,(u+1.0)/12.0,t),-1.0);
        }
        float a = hashCell(vec2(i,46.0));
        float b = hashCell(vec2(i,23.0));
        float v = (u-12.0+0.951*a)/36.0;
        vec3 root = overhang(k,v,t);
        float theta = 2.431*i+0.173*sin(t*2.0+3.14159*v);
        float size = (0.231+0.36*b)*(1.0+0.471*k);
        vec3 tip = root+size*normalize(vec3(0.791*cos(theta),-0.441-0.83*b,sin(theta)));
        if (pixel.x < 1.0) { return vec4(root,size*(0.19+0.111*a)); }
        return vec4(tip,a);
    }
    if (i >= 192.0 && i < 288.0) {
        float k = floor((i-192.0)/48.0);
        float u = fract(i/48.0);
        vec3 foot = fiddle(k,u,t);
        vec3 end = fiddle(k,u+1.0/48.0,t);
        if (pixel.x < 1.0) { return vec4(foot,0.0191-0.009*u); }
        return vec4(end,0.33+0.31*k);
    }
    if (i >= 288.0) {
        float a = hashCell(vec2(i,57.0));
        float b = hashCell(vec2(i,31.0));
        float c = hashCell(vec2(i,171.0));
        float side = -1.0;
        if (i > 355.5) { side = 1.0; }
        float x = side*(0.621+0.469*a);
        float z = 0.81+1.39*b;
        float h = bank(vec2(x,z));
        vec3 foot = vec3(x,h-0.041,z);
        vec3 tip = vec3(x+0.067*cos(i*3.7)+0.016*sin(2.0*t+11.0*b),h+0.033+0.146*c,z+0.039*a);
        if (pixel.x < 1.0) { return vec4(foot,0.0031+0.012*sq(a)); }
        return vec4(tip,b);
    }
    float group = floor(i/8.0);
    float order = i-8.0*group;
    float k = floor(group*0.5);
    float side = 1.0-4.0*fract(0.5*group);
    float a = hashCell(vec2(i,73.0));
    float b = hashCell(vec2(i,9.0));
    float c = hashCell(vec2(i,11.0));
    float id = hashCell(vec2(group,319.0));
    float z = 1.54+1.461*k+0.179*k*k+(b-0.51)*(1.311+0.12*k);
    float x = side*(0.741+id*0.491+0.611*a+0.061*k);
    float h = (0.143+0.247*b)*(0.891+0.49*c);
    float r = (0.036+0.059*c)*(0.891+0.61*b);
    if (k == 0.0 && side < 0.0) { z += 1.046; x -= 0.173; }
    if (group == 0.0) {
        z = 1.103+0.871*c;
        x = 1.019+0.651*b;
        if (order == 0.0) { x = 1.311; z = 1.721; r = 0.207; h = 0.564; }
        if (order == 1.0) { x = 1.239; z = 1.939; r = 0.166; h = 0.431; }
        if (order == 2.0) { x = 1.131; z = 1.771; r = 0.103; h = 0.291; }
    }
    float y = bank(vec2(x,z));
    vec3 base = vec3(x,y-0.249,z);
    vec3 cap = vec3(x-side*h*(0.111+0.37*a),y+h,z+h*0.27*(c-0.31));
    if (pixel.x < 1.0) { return vec4(base,r); }
    return vec4(cap,c);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

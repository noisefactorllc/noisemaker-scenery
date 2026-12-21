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
uniform float gust;
uniform float furl;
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

const float TAU = 6.28318530718;
float bell(float x) { return exp(-x*x); }
vec3 sun() { return normalize(vec3(0.136,0.135,1.0)); }

float heightAt(vec2 p) {
    float h = noise2(0.419*p)*0.14+0.04*noise2(p*2.1);
    float range = smoothstep(3.0,14.0,p.y);
    float rolling = 0.45*sin(p.x*0.33+p.y*0.43)+0.21*sin(p.x*0.738-p.y*0.17);
    return h+0.024*p.x-0.043*p.y+range*rolling;
}
// Each culm grows from the ground along a bowed axis with independent
// azimuth and lean. Late seed heads sit on the most exposed ground.
vec4 draw(vec2 pixel) {
    float t = TAU*fract(time);
    float j = floor(pixel.x);
    float row = floor(pixel.y/3.0);
    float part = floor(pixel.y)-3.0*row;
    vec2 id = vec2(j,row+17.0);
    float seed = hashCell(id);
    float a = hashCell(id+vec2(0.0,175.0));
    float b = hashCell(id+vec2(0.0,339.0));
    float c = hashCell(id+vec2(133.0,41.0));
    float r = row+0.78*a;
    float z = 1.091+r*(0.127+0.0146*r);
    float x = ((j+0.92*b)/96.0-0.5)*(2.31*z+1.08);
    float wind = 0.63*sin(t*2.0+0.827*z-1.18*x)+0.37*sin(3.0*t-0.58*z+2.317*x);
    float breeze = 0.153+gust*wind*0.473;
    float patchy = noise2(vec2(1.76*x,1.49*z));
    float h = (0.46+0.531*c+0.32*patchy)*(1.0+0.128*sin(1.46*x+0.863*z));
    float yaw = (b-0.5)*0.91;
    float drift = (a-0.5)*0.221;
    float rootLean = (seed-0.49)*0.862;
    float curve = (b-0.476)*0.874+breeze+0.091*c;
    float width = (0.0119+0.016*a)*(1.0+0.062*row);
    if (row > 6.0 && row < 21.0 && seed > 0.892) { seed = 0.943+0.496*(seed-0.892); }
    bool oat = seed > 0.942;
    if (oat) {
        width = (0.027+0.026*c)*(1.0+0.049*row);
        h *= 1.225+0.138*a;
        curve += 0.18*seed;
    }
    if (row < 5.0) {
        h *= 0.68+0.156*patchy;
        yaw *= 0.48;
        drift *= 0.59;
        if (row == 1.0 && j >= 11.0 && j <= 14.0) {
            h = 1.079+0.392*c;
            x = -1.82+0.17*(j-11.0);
            curve = 0.57+breeze*0.38+0.14*a;
            rootLean = -0.132+0.188*b;
            width = 0.043+0.023*a;
            seed = 0.38+0.38*a;
            b = 0.933;
        }
        if (j == 34.0 && row == 3.0) {
            h = 2.095;
            x = -1.635;
            rootLean = -0.051;
            curve = 0.565+breeze*0.21;
            width = 0.066;
            seed = 0.963;
        }
        if (j == 55.0 && row == 4.0) {
            h = 2.193;
            x = -0.921;
            rootLean = 0.073;
            curve = 0.343+breeze*0.654;
            width = 0.047;
            seed = 0.964;
        }
        if (j == 82.0 && row == 3.0) {
            h = 1.83;
            x = 0.596;
            curve = 0.38*breeze+0.315;
            rootLean = -0.068;
            width = 0.034;
            seed = 0.975;
        }
        if (row < 3.0 && a > 0.45 && j > 14.0 && seed < 0.91) {
            width *= 1.7;
            curve += 0.227+0.397*wind;
            rootLean *= 0.73;
            h *= 1.218;
            b = 0.81+0.17*c;
        }
    }
    if (part < 0.5) { return vec4(x,heightAt(vec2(x,z))-0.026,z,h); }
    if (part < 1.5) { return vec4(cos(yaw),sin(yaw),drift,width); }
    return vec4(rootLean*h,curve*h,seed,b);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float sunset;
uniform float lightning;
uniform float rain;
uniform float spines;
uniform float wind;
uniform float blossoms;
uniform float petals;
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

float tau() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float flash() {
    float t = tau();
    float a = pow(sat(0.5+0.5*cos(t)),41.0);
    float b = pow(sat(0.5+0.5*cos(t-2.74)),74.0);
    float c = pow(sat(0.5+0.5*cos(t-4.22)),35.0);
    return (a+0.83*b+0.51*c)*lightning;
}
vec3 camera() {
    float t = tau();
    float x = 1.61*(travel-0.5)+0.067*sin(2.0*t);
    float z = 1.88*(approach-0.5)+0.118*cos(3.0*t);
    return vec3(x,0.653+1.52*altitude+0.027*sin(3.0*t),z);
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float up = 1.0-smoothstep(0.56,1.43,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.23);
    p = turn(p,0.019*sin(2.0*t)-0.016*sin(t));
    vec2 yz = turn(vec2(p.y,0.971-0.289*up),0.032+0.088*altitude-0.014*cos(3.0*t));
    vec2 xz = turn(vec2(p.x,yz.y),0.19*(travel-0.5)-0.026*sin(t)-0.102*up);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.263,0.052+0.061*sunset,1.0)); }
float forkX() { return 0.335+0.077*sin(tau())+0.116*(cos(tau())-1.0); }

// Each secondary channel starts at a sample of the parent. Evaluate
// the geometry once per elevation instead of once per sky fragment.
float crack(float y, float id) {
    return fbm(vec2(y*16.71+id*4.73,67.41*id+0.251*sin(tau())));
}
float leader(float y) {
    return forkX()+0.086*y+0.117*(crack(y,0.0)-0.5)+0.0034*sin(197.1*y)+0.0012*sin(509.91*y);
}
vec4 draw(vec2 pixel) {
    float h = (pixel.y-0.5)/1248.0;
    float i = floor(pixel.x);
    float r = hashCell(vec2(i,5.0));
    float s = hashCell(vec2(i,13.5));
    float k = hashCell(vec2(i,21.3));
    float side = 4.0*fract(i*0.5)-1.0;
    float y = 0.124+0.373*r;
    float len = 0.057+0.214*s;
    float v = (y-h)/len;
    float x = leader(y);
    float jitter = 0.156*(crack(h,i)-crack(y,i));
    float bend = side*len*(0.227+1.41*k);
    float u = x+bend*v+jitter;
    float gain = smoothstep(-0.011,0.021,v)*(1.0-smoothstep(0.28,1.0,v));
    if (i == 0.0) { return vec4(leader(h),1.0,0.0,0.0); }
    float small = (u-x)*1.134-0.053*(crack(h,i+6.0)-crack(y,i+6.0));
    return vec4(u,gain,x+small,gain*0.54);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

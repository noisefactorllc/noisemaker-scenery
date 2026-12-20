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
uniform highp sampler2D bedTex;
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

vec4 silt(vec2 p) {
    vec2 g = vec2(319.5+p.x/(0.01572+0.0042*p.y),log(0.5*(p.y+3.5))/0.005936-0.5);
    g = clamp(g,vec2(0.0),vec2(638.99,638.99));
    ivec2 a = ivec2(floor(g));
    vec2 f = fract(g);
    vec4 lo = mix(texelFetch(bedTex,a,0),texelFetch(bedTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(bedTex,a+ivec2(0,1),0),texelFetch(bedTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 draw(vec2 pixel) {
    float t = tau();
    float i = floor(pixel.y);
    float a = hashCell(vec2(i,9.0));
    float b = hashCell(vec2(i,17.0));
    float c = hashCell(vec2(i,32.0));
    float s = 1.0-4.0*fract(0.5*i);
    float z = 1.483+5.73*sq(a);
    float x = s*(0.497+0.635*z*b);
    float r = 0.03+0.107*sq(c);
    float h = 0.27+0.258*b;
    if (i >= 138.0) {
        float j = i-138.0;
        float level = floor(j/18.0);
        float index = j-level*18.0;
        float f = floor(index/6.0);
        float lane = index-f*6.0;
        float side = (lane-2.5)/2.5;
        float px = 3.041;
        float pz = 4.61;
        if (f > 0.5) { px = -3.811; pz = 7.862; }
        if (f > 1.5) { px = -2.027; pz = 4.26; }
        float bend = (side*0.68+0.61*(a-0.5))*(1.0+abs(side)*0.11);
        float jr = hashCell(vec2(index,55.0));
        float sep = 0.28+0.095*jr;
        vec2 base = vec2(px+0.417*side,pz+(jr-0.5)*0.556);
        vec3 foot = vec3(base.x,silt(base).x-0.071,base.y);
        vec3 center = foot+vec3(side*0.227,sep*(1.0-0.34*abs(side)),(jr-0.5)*0.19)*(level+0.601);
        vec3 axis = normalize(vec3(bend,0.97,0.269*(b-0.5)));
        if (pixel.x < 1.0) { return vec4(center,0.192+0.075*c); }
        if (pixel.x < 2.0) { return vec4(axis,level); }
        return vec4(center,b);
    }
    bool purple = i >= 108.0;
    if (purple) { r *= 0.513; h += 0.217; }
    if (i == 0.0) { x = -0.486; z = 1.013; r = 0.237; h = 0.319; }
    if (i == 1.0) { x = -0.929; z = 1.442; r = 0.19; h = 0.441; }
    if (i == 2.0) { x = 1.315; z = 2.33; r = 0.091; h = 0.349; }
    if (i == 108.0) { x = -0.859; z = 1.812; r = 0.101; h = 0.927; }
    if (i == 109.0) { x = -0.141; z = 2.321; r = 0.11; h = 0.617; }
    vec3 root = vec3(x,silt(vec2(x,z)).x-0.034,z);
    float gust = wind*(0.143*sin(t*2.0+0.78*x+1.65*z)+0.048*cos(t*3.0+5.49*c));
    vec3 axis = normalize(vec3(0.31*(b-0.45)+gust,0.811,-0.383+0.304*a));
    vec3 joint = root+vec3(gust*0.354,0.454*h,0.031*cos(t+4.21*c));
    vec3 tip = root+vec3(gust*h,0.999*h-0.54*gust*gust,0.046*sin(2.0*t+i));
    if (pixel.x < 1.0) { return vec4(tip,r); }
    if (pixel.x < 2.0) { return vec4(axis,b); }
    if (pixel.x < 3.0) { return vec4(joint,c); }
    return vec4(root,a);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

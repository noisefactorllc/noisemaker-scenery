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
uniform float rain;
uniform float lanterns;
uniform float mist;
uniform float wind;
uniform float focus;
uniform highp sampler2D patchTex;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    uint h = (uint(int(floor(p.x*71.0+4.0)))*1597334677u) ^ (uint(int(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return float(h^(h>>16u))*2.32830643654e-10;
}

float pathX(float z) {
    float a = z*(TAU/PERIOD_Z);
    return 0.807*sin(a+0.21)-0.339*cos(2.0*a+0.32)+0.16*sin(3.0*a-1.13);
}
vec3 camera(float t) {
    float z = fract(time)*PERIOD_Z+1.46*(approach-0.5);
    float bob = 0.026*sin(4.0*t);
    return vec3(pathX(z)+0.63*(travel-0.5),1.473+0.37*(altitude-0.5)+bob,z);
}

float heightAt(vec2 p) {
    vec2 q = vec2(clamp(p.x*53.333333+319.5,0.0,638.999),clamp(wrapMod(p.y/0.025-0.5,960.0),0.0,959.9999));
    vec4 c = texelFetch(patchTex,ivec2(q),0);
    vec2 f = fract(q);
    return mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}

// Root fern crowns in the same displaced bed as the stones. The
// second pair of rows stores the base, radius, seed and arch height.
vec4 crownAt(int id, float row) {
    float z = floor(camera(TAU*fract(time)).z*1.5)+float(id/32-12);
    vec2 key = vec2(float(id%32-16),wrapMod(z,36.0));
    float a = hash21(key+vec2(12.0,3.0));
    float b = hash21(key+vec2(38.0,6.0));
    vec2 root = (vec2(key.x,z)+vec2(0.19)+vec2(a,b)*0.62)/vec2(1.38,1.5);
    float x = abs(root.x-pathX(root.y));
    if (x<1.682 || x>4.91 || b<0.062 || abs(root.x)>5.94) { return vec4(0.0); }
    if (row>3.0) { return vec4(key,a,b); }
    float radius = 0.247+0.335*a;
    return vec4(root.x,heightAt(root),root.y,radius);
}

// A stand consists of multiple staggered rows on each side of the
// winding path. Store root, lean and tip once for every visibility pass.
vec4 draw(vec2 pixel) {
    int id = int(pixel.x);
    if (pixel.y>2.0) { return crownAt(id,pixel.y); }
    int station = id/32-4;
    float side = float(2*(id%2)-1);
    float row = float((id%32)/2);
    float t = TAU*fract(time);
    float sector = floor(camera(t).z*2.0)+float(station);
    vec2 key = vec2((1.0+row)*side,wrapMod(sector,48.0));
    float a = hash21(key);
    float b = hash21(key+vec2(31.0,9.0));
    float c = hash21(key+vec2(48.0,1.0));
    float z = (sector+0.092+0.816*a)*0.5;
    float x = pathX(z)+side*(2.82+row*0.452+0.38*b);
    float radius = 0.037+0.051*c;
    if (row<1.0 && b<0.39) { radius = 0.0; }
    if (pixel.y<1.0) { return vec4(x,0.027,z,radius); }
    float gust = 0.27*wind*sin(t+z*TAU/8.0+0.48*x);
    float lean = side*(0.32-0.963*a-0.59*b)+gust;
    float tipZ = z+(hash21(key+vec2(9.0,18.0))-0.49)*1.35+0.22*wind*sin(t+8.0*c);
    return vec4(x+lean,10.62,tipZ,0.53*radius);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

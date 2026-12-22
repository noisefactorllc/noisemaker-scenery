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
uniform float umbra;
uniform float storm;
uniform float corona;
uniform float current;
uniform float flux;
uniform float lift;
uniform float mercury;
uniform float roughness;
uniform float dustfall;
uniform float focus;
uniform highp sampler2D bedTex;
uniform highp sampler2D crestTex;
uniform highp sampler2D spanTex;
in vec2 v_texCoord;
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
    for (int i = 0; i < 4; i++) {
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

float bell(float x) { return exp(-x*x); }
float clockPhase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = clockPhase();
    float x = 2.18*(travel-0.5)+0.366*sin(2.0*t);
    float y = 1.614+0.761*(altitude-0.5)+0.053*sin(t*3.0);
    float z = 2.99*(approach-0.5);
    return vec3(x,y,z);
}

vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float up = 1.0-smoothstep(0.62,1.55,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.188);
    p = turn(p,0.032*sin(2.0*t+0.451));
    vec2 yz = turn(vec2(p.y,0.967-0.437*up-0.061*(approach-0.5)),-0.003+0.064*(altitude-0.5)+0.024*cos(t+0.17));
    vec2 xz = turn(vec2(p.x,yz.y),0.127*(travel-0.5)+0.079*up+0.056*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
float ridge(float d, float w) { return exp(-sq(d/w)); }

vec3 eclipseAxis(float t) {
    return normalize(vec3(0.342+0.026*cos(t),0.332+0.019*sin(t),1.0));
}

float distanceAt(float z) { return 0.191+z*(0.0131+0.000241*z); }
vec4 sampleBed(int ix, int iz, float u) {
    ivec2 q = ivec2(ix,clamp(iz,0,511));
    return mix(texelFetch(bedTex,q,0),texelFetch(bedTex,q+ivec2(1,0),0),u);
}

// Angular bounds let empty slabs pass without touching the fine sections.
// Once a crossing is found, intersect the height chord in world space.
vec4 draw(vec2 uv) {
    vec3 rd = viewRay(uv);
    vec3 eye = camera();
    float flatLen = length(rd.xz);
    float slope = rd.y/max(flatLen,0.00001);
    float theta = atan(rd.x,rd.z);
    float x = clamp(1536.0*(theta/2.431+0.5)-0.5,1.0,1533.999);
    int ix = int(x);
    float u = fract(x);
    vec4 bound = texelFetch(spanTex,ivec2(ix,0),0);
    if (slope>bound.w) { return vec4(202.0,x,0.0,0.0); }
    int first = 0;
    if (slope>bound.x) { first = 8; }
    if (slope>bound.y) { first = 16; }
    if (slope>bound.z) { first = 24; }
    for (int j = first; j<32; j++) {
        vec4 high = max(texelFetch(crestTex,ivec2(ix,j),0),texelFetch(crestTex,ivec2(ix+1,j),0));
        if (slope>high.w) { continue; }
        for (int i = 0; i<16; i++) {
            if (slope>high[i/4]) { continue; }
            int z = j*16+i;
            vec4 p = sampleBed(ix,z,u);
            if (slope>p.x) { continue; }
            float r = distanceAt(float(z)+0.5);
            float r0 = distanceAt(float(z)-0.5);
            vec4 prev = sampleBed(ix,z-1,u);
            float y0 = eye.y+slope*r0-prev.w;
            float y1 = eye.y+slope*r-p.w;
            float k = sat(y0/max(0.000001,y0-y1));
            return vec4(mix(r0,r,k)/flatLen,x,float(z)-1.0+k,mix(prev.y,p.y,k));
        }
    }
    return vec4(202.0,x,0.0,0.0);
}

void main() { fragColor = draw(v_texCoord); }

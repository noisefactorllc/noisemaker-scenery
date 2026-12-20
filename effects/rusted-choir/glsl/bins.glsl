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
uniform float corrosion;
uniform float mistDepth;
uniform float wetness;
uniform float cutting;
uniform float sprayMist;
uniform float focus;
uniform highp sampler2D embersTex;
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

float clockPhase() { return 6.28318530718*fract(time); }
float yard() { return 48.0*fract(travel); }
float saw(float z, float scale) { return z-scale*floor(z/scale); }
float center(float z, float scale) { return z-scale*floor(z/scale+0.5); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = clockPhase();
    return vec3((approach-0.5)*0.831+0.037*sin(5.0*t),1.011+0.571*altitude+0.013*sin(16.0*t),yard());
}
vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float narrow = 1.0-smoothstep(0.51,1.76,resolution.x/resolution.y);
    vec2 f = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.31);
    f = turn(f,0.0071*sin(7.0*t)+0.0061*sin(13.0*t));
    vec2 yz = turn(vec2(f.y,0.939-0.271*narrow),-0.117-0.021*cos(2.0*t)-0.071*narrow);
    vec2 xz = turn(vec2(f.x,yz.y),0.097*(approach-0.5)+0.011*cos(3.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float rustNoise(vec2 p, float cells) {
    vec2 q = vec2(p.x,p.y*cells/48.0);
    vec2 f = fract(q);
    f = f*f*(vec2(3.0)-2.0*f);
    vec2 a = floor(q);
    float y = saw(a.y,cells);
    float z = saw(a.y+1.0,cells);
    return mix(mix(hashCell(vec2(a.x,y)),hashCell(vec2(a.x+1.0,y)),f.x),
               mix(hashCell(vec2(a.x,z)),hashCell(vec2(a.x+1.0,z)),f.x),f.y);
}
float rustLayer(vec2 p, float cells) {
    return 0.51*rustNoise(p,cells)+0.271*rustNoise(vec2(p.x*2.1,p.y),cells*2.0)
        +0.143*rustNoise(vec2(p.x*4.31,p.y),cells*4.0)+0.073*rustNoise(vec2(p.x*8.911,p.y),cells*8.0);
}
float arcZ(float t) { return 12.61+0.93*sin(2.0*t); }
float arcY(float t) { return 5.617+0.717*cos(2.0*t)+0.147*sin(6.0*t); }
float arcPower(float t) {
    return cutting*(0.871+0.117*sin(22.0*t)+0.17*sin(51.0*t)+0.061*cos(7.0*t));
}
vec3 arcSource(float z, float t) {
    return vec3(5.571,arcY(t),z);
}

vec4 draw(vec2 pixel) {
    float t = clockPhase();
    vec3 eye = camera();
    int groupIndex = int(pixel.x)/24;
    int row = int(pixel.y)/24;
    int cluster = row/2;
    bool mirror = row-2*cluster == 1;
    if (mirror) { eye.y = -eye.y; }
    float z = saw(arcZ(t)-eye.z+1.0,24.0)-1.0+24.0*float(cluster);
    if (z < 1.31 || z > 45.01) { return vec4(0.0); }
    vec2 tile = (pixel-24.0*vec2(float(groupIndex),float(row)))*0.4375-vec2(6.5,8.5);
    vec3 src = arcSource(z+eye.z,t)-eye;
    vec4 words = vec4(0.0);
    for (int c = 0; c < 4; c++) {
        uint bits = 0u;
        for (int i = 0; i < 20; i++) {
            int id = groupIndex*80+20*c+i;
            vec3 p = texelFetch(embersTex,ivec2(id,0),0).xyz+src;
            if (p.z < 0.071) { continue; }
            vec2 uv = p.xy*(z/p.z)-src.xy;
            vec2 gap = abs(uv-tile);
            float bound = 0.231+(0.241+0.0061*z)*max(1.0,z/p.z);
            if (mirror) { bound += 0.017*z; }
            if (max(gap.x,gap.y) < bound) { bits = bits | (1u << uint(i)); }
        }
        words[c] = float(bits);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

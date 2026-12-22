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
uniform float orbHeight;
uniform float orbit;
uniform highp sampler2D boundsTex;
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

float tau() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }

vec3 camera() {
    float a = tau();
    return vec3(2.631*(travel-0.5)+0.451*sin(2.0*a),1.071+1.141*altitude,3.271*(approach-0.5));
}
vec3 source() {
    return vec3(0.513,4.141+1.971*orbHeight,13.1);
}
vec3 viewRay(vec2 uv) {
    float phase = tau();
    float tall = 1.0-smoothstep(0.61,1.37,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.201);
    film = turn(film,0.017*sin(phase)+0.017*sin(3.0*phase));
    vec3 offset = source()-camera();
    float yaw = atan(offset.x,offset.z)-0.193+0.211*tall+0.045*sin(phase)+0.057*sin(2.0*phase);
    float pitch = atan(offset.y,length(offset.xz))-0.117-0.051*tall;
    vec2 yz = turn(vec2(film.y,0.989-0.369*tall),-pitch);
    vec2 xz = turn(vec2(film.x,yz.y),-yaw);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// Compactify the slopes of the camera and downward light hemispheres.
// Reject an AABB only if it lies wholly beyond a separating plane.
vec4 draw(vec2 pixel) {
    bool solar = pixel.y>=64.0;
    int groupId = int(pixel.x)/96;
    vec3 eye = camera();
    if (solar) { eye = source(); }
    vec2 grid = vec2(48.0,32.0);
    vec2 tile = floor(pixel)-vec2(float(groupId)*96.0,64.0*step(64.0,pixel.y));
    vec2 lo = tile/grid-vec2(1.0);
    vec2 hi = lo+vec2(1.0)/grid;
    vec2 low = vec2(1.0)-abs(lo);
    vec2 high = vec2(1.0)-abs(hi);
    vec4 words = vec4(0.0);
    for (int lane = 0; lane<4; lane++) {
        uint mask = 0u;
        for (int k = 0; k<24; k++) {
            int j = 96*groupId+lane*24+k;
            vec3 center = texelFetch(boundsTex,ivec2(0,j),0).xyz-eye;
            vec3 ext = texelFetch(boundsTex,ivec2(1,j),0).xyz;
            if (solar) {
                center = vec3(center.x,center.z,-center.y);
                ext = ext.xzy;
            }
            if (center.z+ext.z< -0.001) { continue; }
            vec2 left = (center.xy+ext.xy)*low-center.z*lo+abs(lo)*ext.z;
            vec2 right = center.z*hi+abs(hi)*ext.z-(center.xy-ext.xy)*high;
            if (min(min(left.x,left.y),min(right.x,right.y))> -0.001) {
                mask = mask | (1u<<uint(k));
            }
        }
        words[lane] = float(mask);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

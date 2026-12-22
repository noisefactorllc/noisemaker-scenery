#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float blossom;
uniform float sunbeams;
uniform float breeze;
uniform float moss;
uniform float petals;
uniform float drift;
uniform float warmth;
uniform highp sampler2D sprigsTex;
uniform highp sampler2D latticeTex;
out vec4 fragColor;

float clockPhase() { return 6.28318530718*fract(time); }

// Only integral row names come through here. Division followed by
// fract can round a row down by one after the walk wraps.

float walk() { return 24.0*fract(travel); }

float bendX(float z) {
    float a = z*0.2617993878;
    return 1.117*sin(a)-0.351*cos(2.0*a+0.45);
}

vec3 camera() {
    float t = clockPhase();
    return vec3(bendX(walk())+0.72*(drift-0.5)+0.055*sin(t),1.48+0.032*cos(2.0*t),0.0);
}

// Four exact 24-bit candidate sets per tile, two garden rows per
// texel. Open the outer tile edges for extra-wide and portrait lenses.
vec4 draw(vec2 pixel) {
    int layer = int(pixel.y)/48;
    vec2 tile = vec2(floor(pixel.x)-40.0,floor(pixel.y)-float(48*layer)-24.0);
    vec2 lo = tile*vec2(0.0625,0.0625)-vec2(0.0003);
    vec2 hi = lo+vec2(0.0631,0.0631);
    if (tile.x<=-40.0) { lo.x=-256.0; }
    if (tile.x>=39.0) { hi.x=256.0; }
    if (tile.y<=-24.0) { lo.y=-256.0; }
    if (tile.y>=23.0) { hi.y=256.0; }
    vec3 eye = camera();
    uint a = 0u;
    uint b = 0u;
    uint c = 0u;
    uint d = 0u;
    for (int j = 0; j<96; j++) {
        vec3 mid = vec3(0.0);
        vec3 rad = vec3(0.0);
        if (layer<24) {
            int id = layer*96+j;
            vec4 p = texelFetch(sprigsTex,ivec2(0,id),0);
            vec4 q = texelFetch(sprigsTex,ivec2(1,id),0);
            mid = p.xyz+vec3(0.0,0.5*q.y,0.0);
            float tie = texelFetch(sprigsTex,ivec2(2,id),0).z;
            mid += vec3(0.5*tie,0.0,0.5*tie*q.z);
            float halfW = 0.5*(q.x+abs(tie))+abs(q.w)+0.019;
            rad = vec3(halfW,0.5*abs(q.y),halfW*abs(q.z));
        } else {
            int id = (layer-24)*96+j;
            mid = texelFetch(latticeTex,ivec2(0,id),0).xyz;
            vec4 u = texelFetch(latticeTex,ivec2(1,id),0);
            vec4 v = texelFetch(latticeTex,ivec2(2,id),0);
            vec4 w = texelFetch(latticeTex,ivec2(3,id),0);
            rad = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w;
        }
        vec3 s = mid-eye-rad-vec3(0.002);
        vec3 t = mid-eye+rad+vec3(0.002);
        if (t.z<=0.0) { continue; }
        vec2 l = lo*max(0.0,s.z);
        vec2 h = hi*max(0.0,s.z);
        vec2 low = min(l,lo*t.z);
        vec2 high = max(h,hi*t.z);
        if (t.x<low.x || t.y<low.y || s.x>high.x || s.y>high.y) { continue; }
        uint bit = 1u << uint(j%24);
        if (j<24) { a |= bit; }
        else if (j<48) { b |= bit; }
        else if (j<72) { c |= bit; }
        else { d |= bit; }
    }
    return vec4(float(a),float(b),float(c),float(d));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

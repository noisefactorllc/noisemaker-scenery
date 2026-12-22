#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float orbit;
uniform float track;
uniform float altitude;
uniform float starlight;
uniform float lamps;
uniform float brass;
uniform float polish;
uniform float motes;
uniform highp sampler2D poseTex;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;

float clockPhase() { return TAU*fract(time); }

vec3 radial(float az) { return vec3(sin(az),0.0,cos(az)); }

// Both the wall lining and the furniture use the same wrapped bay index.

vec3 camera() {
    float ang = 0.74*(orbit-0.5);
    return -6.52*radial(-ang)+vec3(0.0,2.29+0.83*(altitude-0.5)+0.051*sin(clockPhase()),0.0);
}

vec3 ahead(vec3 eye) {
    return normalize(vec3(0.0,3.294+0.24*(altitude-0.5),0.0)-eye);
}

// Project a conservative box into the view and the floor mirror.
vec4 draw(vec2 pixel) {
    int i = int(pixel.y);
    vec4 c = texelFetch(poseTex,ivec2(0,i),0);
    if (pixel.x<1.0) { return c; }
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 r = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w+vec3(0.0001);
    if (pixel.x<2.0) { return vec4(r,0.0); }
    vec3 eye = camera();
    vec3 fwd = ahead(eye);
    vec3 right = normalize(vec3(fwd.z,0.0,-fwd.x));
    vec3 up = cross(fwd,right);
    if (pixel.x<4.0) {
        if (pixel.x>3.0) { c.y = -c.y; }
        vec3 p = c.xyz-eye;
        return vec4(dot(p,right),dot(p,up),dot(p,fwd),0.0);
    }
    return vec4(dot(abs(right),r),dot(abs(up),r),dot(abs(fwd),r),0.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float canopy;
uniform float sunbeams;
uniform float leaves;
uniform float mist;
uniform float warmth;
uniform highp sampler2D branchTex;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 32.0;

float trail(float z) {
    float a = z*TAU/PERIOD_Z;
    return 1.66*sin(a-0.16)-0.691*cos(2.0*a+0.62)+0.236*cos(3.0*a+0.74);
}
vec3 walker() {
    float z = PERIOD_Z*fract(travel);
    float t = TAU*fract(time);
    float x = trail(z)+1.18*(drift-0.5)+0.045*sin(2.0*t);
    return vec3(x,1.371+0.051*cos(3.0*t)+0.67*(altitude-0.5),z);
}
bool bearing(int id) {
    int s = id%64;
    if (s<32) { return s==3 || (s>=8 && (s-8)%3>0); }
    return s%8>=3;
}
float extent(int id) {
    if (id%64>=32) { return 1.19; }
    return 0.785;
}

// Maximal angular distance from the plane of the branch. Project the
// ellipsoidal support of the canopy on the same plane as its limb.
vec4 draw(vec2 pixel) {
    ivec2 index = ivec2(int(pixel.x),2*int(pixel.y));
    vec3 eye = walker();
    vec4 a = texelFetch(branchTex,index,0)-vec4(eye,0.0);
    vec4 b = texelFetch(branchTex,index+ivec2(0,1),0)-vec4(eye,0.0);
    vec3 normal = cross(a.xyz,b.xyz);
    vec2 stepSize = normal.xy/vec2(20.0,19.8);
    float pad = dot(abs(stepSize),vec2(0.501));
    float wide = length(normal);
    float support = max((a.w+0.003)*wide/max(0.001,a.z-a.w),(b.w+0.003)*wide/max(0.001,b.z-b.w));
    int id = index.x+1536*int(pixel.y);
    float z = min(a.z-a.w,b.z-b.w);
    if (bearing(id)) {
        float f = extent(id);
        z = min(z,b.z-f);
        float width = length(normal*vec3(1.0,0.56,1.0))*(f+0.003);
        support = max(support,width/max(0.001,b.z-f));
    }
    if (z<0.025) { return vec4(0.0,0.0,0.0,1.0); }
    return vec4(stepSize,normal.z,pad+support);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

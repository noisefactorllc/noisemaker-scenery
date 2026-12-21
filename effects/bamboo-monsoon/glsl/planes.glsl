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
uniform highp sampler2D stemTex;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float pathX(float z) {
    float a = z*(TAU/PERIOD_Z);
    return 0.807*sin(a+0.21)-0.339*cos(2.0*a+0.32)+0.16*sin(3.0*a-1.13);
}
vec3 camera(float t) {
    float z = fract(time)*PERIOD_Z+1.46*(approach-0.5);
    float bob = 0.026*sin(4.0*t);
    return vec3(pathX(z)+0.63*(travel-0.5),1.473+0.37*(altitude-0.5)+bob,z);
}
// Every ray through the centreline lies in the plane of the cane and
// the camera. Expand that plane by the radius at the nearest possible
// depth, then by the support of a whole tile in the plane normal.
vec4 draw(vec2 pixel) {
    int id = int(pixel.x);
    vec3 eye = camera(TAU*fract(time));
    if (pixel.y>1.0) { eye.y = -eye.y; }
    vec4 a = texelFetch(stemTex,ivec2(id,0),0)-vec4(eye,0.0);
    vec4 b = texelFetch(stemTex,ivec2(id,1),0)-vec4(eye,0.0);
    float z = min(a.z-a.w,b.z-b.w);
    if (z<0.025) { return vec4(0.0,0.0,0.0,1.0); }
    vec3 normal = cross(a.xyz,b.xyz);
    vec2 stepSize = normal.xy/vec2(22.5,21.6);
    float pad = dot(abs(stepSize),vec2(0.501));
    float width = (max(a.w,b.w)+0.003)*length(normal)/z;
    return vec4(stepSize,normal.z,pad+width);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

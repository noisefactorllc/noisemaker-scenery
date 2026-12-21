#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float rapids;
uniform float maple;
uniform float mist;
uniform float sunbeams;
uniform float leaves;
uniform float warmth;
uniform highp sampler2D branchTex;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 36.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }

float gorgeX(float z) {
    float a = z*TAU/PERIOD_Z;
    return 0.71*sin(a)-0.36*cos(2.0*a+0.35)+0.13*cos(4.0*a);
}

vec3 boat() {
    float z = fract(travel)*PERIOD_Z;
    float t = TAU*fract(time);
    return vec3(gorgeX(z)+1.15*(sat(drift)-0.5)+0.091*sin(t),1.08+0.045*cos(2.0*t),z);
}
// Bound the entire limb including the leaf cluster at its tip.
vec2 projectBox(vec3 p, float r) {
    vec2 q = p.xy+vec2(r);
    vec2 ratio = q/max(vec2(0.025),vec2(p.z)-sign(q)*r);
    return clamp(ratio*vec2(0.3125,0.45)+vec2(0.5),vec2(0.0),vec2(0.99999));
}
vec4 draw(vec2 pixel) {
    int id = int(pixel.x);
    vec3 eye = boat();
    vec4 a = texelFetch(branchTex,ivec2(id,0),0)-vec4(eye,0.0);
    vec4 b = texelFetch(branchTex,ivec2(id,1),0)-vec4(eye,0.0);
    if (id%64>=32 || id%64==3) { b.w = 0.674; }
    if (max(a.z+a.w,b.z+b.w)<0.0) { return vec4(72.0,48.0,-1.0,-1.0); }
    float pad = 0.012;
    vec2 lo = min(projectBox(a.xyz,-a.w-pad),projectBox(b.xyz,-b.w-pad));
    vec2 hi = max(projectBox(a.xyz,a.w+pad),projectBox(b.xyz,b.w+pad));
    // At a crossing of the near plane, project the entire box. The
    // closest endpoint alone need not be the extremum in either axis.
    if (min(a.z-a.w,b.z-b.w)<0.04) {
        vec2 mn = min(a.xy-vec2(a.w+pad),b.xy-vec2(b.w+pad));
        vec2 mx = max(a.xy+vec2(a.w+pad),b.xy+vec2(b.w+pad));
        float farZ = max(a.z+a.w,b.z+b.w)+pad;
        lo = projectBox(vec3(mn,farZ),0.0)*step(vec2(0.0),mn);
        hi = mix(projectBox(vec3(mx,farZ),0.0),vec2(0.99999),step(vec2(0.0),mx));
    }
    return floor(vec4(lo,hi)*vec4(72.0,48.0,72.0,48.0));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

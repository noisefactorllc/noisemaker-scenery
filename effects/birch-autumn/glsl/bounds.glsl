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
// Bound the entire limb including the leaf cluster at its tip.
vec2 projectBox(vec3 p, float r) {
    vec2 q = p.xy+vec2(r);
    vec2 ratio = q/max(vec2(0.025),vec2(p.z)-sign(q)*r);
    return clamp(ratio*vec2(0.3125,0.45)+vec2(0.5),vec2(0.0),vec2(0.99999));
}
vec4 draw(vec2 pixel) {
    int id = int(pixel.x)+1536*int(pixel.y);
    vec3 eye = walker();
    vec4 a = texelFetch(branchTex,ivec2(id%1536,(id/1536)*2+0),0)-vec4(eye,0.0);
    vec4 b = texelFetch(branchTex,ivec2(id%1536,(id/1536)*2+1),0)-vec4(eye,0.0);
    float full = b.w;
    if (bearing(id)) { full = extent(id); }
    if (max(a.z+a.w,b.z+full)<0.0) { return vec4(64.0,44.0,-1.0,-1.0); }
    float pad = 0.012;
    float canopyY = full*0.56;
    vec3 lowTip = b.xyz+vec3(0.0,full-max(b.w,canopyY),0.0);
    vec3 highTip = b.xyz-vec3(0.0,full-max(b.w,canopyY),0.0);
    vec2 lo = min(projectBox(a.xyz,-a.w-pad),projectBox(lowTip,-full-pad));
    vec2 hi = max(projectBox(a.xyz,a.w+pad),projectBox(highTip,full+pad));
    b.w = full;
    // At a crossing of the near plane, project the entire box. The
    // closest endpoint alone need not be the extremum in either axis.
    if (min(a.z-a.w,b.z-b.w)<0.04) {
        vec2 mn = min(a.xy-vec2(a.w+pad),b.xy-vec2(b.w+pad));
        vec2 mx = max(a.xy+vec2(a.w+pad),b.xy+vec2(b.w+pad));
        float farZ = max(a.z+a.w,b.z+b.w)+pad;
        lo = projectBox(vec3(mn,farZ),0.0)*step(vec2(0.0),mn);
        hi = mix(projectBox(vec3(mx,farZ),0.0),vec2(0.99999),step(vec2(0.0),mx));
    }
    return floor(vec4(lo,hi)*vec4(64.0,44.0,64.0,44.0));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

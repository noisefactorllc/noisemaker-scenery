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
uniform float wind;
uniform float ember;
uniform highp sampler2D grainsTex;
out vec4 fragColor;

float sq(float a) { return a*a; }

vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(0.823*(travel-0.5)+0.127*sin(phase),0.933+0.274*altitude+0.21*sq(approach),1.071*(approach-0.5));
}


// Bound each kernel and its wind-driven awn in camera slope space.
// The projected convex hull includes the tip even when the rachis folds.
vec4 draw(vec2 pixel) {
    int j = int(pixel.x)*3;
    int head = int(pixel.y);
    vec3 eye = camera();
    vec4 root = texelFetch(grainsTex,ivec2(j,head),0);
    vec3 a = root.xyz-eye;
    vec3 b = texelFetch(grainsTex,ivec2(j+1,head),0).xyz-eye;
    vec3 c = b;
    if (head<12) { c = texelFetch(grainsTex,ivec2(j+2,head),0).xyz-eye; }
    float z = min(a.z,min(b.z,c.z));
    float pad = max(0.00076,root.w);
    if (z<pad+0.004) { return vec4(-100.0,-100.0,100.0,100.0); }
    vec2 lo = min(a.xy/a.z,min(b.xy/b.z,c.xy/c.z));
    vec2 hi = max(a.xy/a.z,max(b.xy/b.z,c.xy/c.z));
    vec2 diff = (vec2(1.0)+max(abs(lo),abs(hi)))*(0.0042+pad/(z-pad));
    return vec4(lo-diff,hi+diff);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

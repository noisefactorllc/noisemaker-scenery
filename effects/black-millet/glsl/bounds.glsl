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
uniform highp sampler2D poseTex;
out vec4 fragColor;

float sq(float a) { return a*a; }

vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(0.823*(travel-0.5)+0.127*sin(phase),0.933+0.274*altitude+0.21*sq(approach),1.071*(approach-0.5));
}

// Project the control hull into ray slope coordinates. All stems lean
// into the wind independently, so bounds follow their live endpoints.
vec4 draw(vec2 pixel) {
    int i = int(pixel.y);
    vec3 eye = camera();
    vec4 a = texelFetch(poseTex,ivec2(0,i),0);
    vec3 b = texelFetch(poseTex,ivec2(1,i),0).xyz-eye;
    vec3 c = texelFetch(poseTex,ivec2(2,i),0).xyz-eye;
    vec3 p = a.xyz-eye;
    float z = min(p.z,min(b.z,c.z));
    if (z<0.11) { return vec4(-100.0,-100.0,100.0,100.0); }
    vec2 l = min(min(p.xy/p.z,b.xy/b.z),c.xy/c.z);
    vec2 h = max(max(p.xy/p.z,b.xy/b.z),c.xy/c.z);
    float pad = a.w;
    if (i%4==1) { pad *= 3.37; }
    vec2 extra = vec2(0.0035)+(vec2(1.0)+max(abs(h),abs(l)))*(pad/max(0.11,z-pad));
    return vec4(l-extra,h+extra);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

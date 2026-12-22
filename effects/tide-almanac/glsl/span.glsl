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
uniform float heave;
uniform float wash;
uniform highp sampler2D arcTex;
out vec4 fragColor;

float phaseAngle() { return fract(time)*6.28318530718; }

vec3 camera() {
    float t = phaseAngle();
    return vec3(1.61*(travel-0.05)+0.107*sin(t),2.271+0.681*(altitude-0.37)+0.051*sin(3.0*t),2.371*(approach-0.5));
}

// Project each complete flight strand for tile rejection. Keep the
// perspective scale at each drop's depth and pad for focus blur.
vec4 draw(vec2 pixel) {
    int j = int(pixel.x);
    vec3 eye = camera();
    vec2 lo = vec2(3.0);
    vec2 hi = vec2(-3.0);
    for (int i = 0; i<32; i++) {
        vec4 drop = texelFetch(arcTex,ivec2(i,j),0);
        if (drop.w<=0.00001) { continue; }
        vec3 rel = drop.xyz-eye;
        vec2 centre = rel.xy/rel.z;
        float reach = length(rel);
        float focal = 7.0*focus+1.811;
        float blur = 0.0021*max(focal,abs(reach-focal));
        float pad = drop.w+blur+0.691*reach/min(resolution.y,resolution.x*1.19);
        vec2 size = (vec2(1.0)+abs(centre))*pad/max(0.00001,rel.z-pad)+vec2(0.0001);
        lo = min(lo,centre-size);
        hi = max(hi,centre+size);
    }
    return vec4(lo,hi);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

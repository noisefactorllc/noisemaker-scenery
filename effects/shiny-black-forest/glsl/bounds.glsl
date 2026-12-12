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
uniform float bloom;
uniform float fracture;
uniform float fissure;
uniform float power;
uniform float current;
uniform float spores;
uniform float focus;
uniform float hue;
uniform float gloss;
uniform float halo;
uniform float trailIntensity;
uniform highp sampler2D shapeTex;
out vec4 fragColor;

// Tight world bounds follow the moving children. Both primary rays and
// reflections can skip an entire branch without losing detached fragments.
vec4 draw(vec2 pixel) {
    int row = int(pixel.y);
    vec3 lo = vec3(1000.0);
    vec3 hi = vec3(-1000.0);
    // The upper level groups whole crowns and neighbouring root clusters.
    // Bound each group by its moving spheres in the same pass as the leaves.
    if (row >= 172) {
        int begin = (row-172)*240;
        int end = begin+240;
        if (row >= 177) {
            begin = 1200+(row-177)*52;
            end = min(begin+52,1486);
        }
        for (int i = begin; i < end; i++) {
            vec4 sphere = texelFetch(shapeTex,ivec2(0,i),0);
            vec3 radius = vec3(sqrt(sphere.w)+0.002);
            lo = min(lo,sphere.xyz-radius);
            hi = max(hi,sphere.xyz+radius);
        }
        if (pixel.x < 1.0) { return vec4(lo,0.0); }
        return vec4(hi,0.0);
    }

    int first = row*8;
    int count = 8;
    if (row >= 150) { first = 1200+(row-150)*13; count = 13; }
    for (int j = 0; j < 13; j++) {
        if (j >= count) { break; }
        int i = first+j;
        vec3 center = texelFetch(shapeTex,ivec2(0,i),0).xyz;
        vec4 U = texelFetch(shapeTex,ivec2(1,i),0);
        vec4 V = texelFetch(shapeTex,ivec2(2,i),0);
        vec4 W = texelFetch(shapeTex,ivec2(3,i),0);
        float shear = 0.39*sin(13.0*U.w);
        vec3 side = (U.xyz-shear*V.xyz)*W.w;
        vec3 tip = V.xyz*V.w*V.w-side*(shear*W.w);
        vec3 extent = max(abs(tip),max(abs(side*W.w),abs(W.xyz)*(W.w*W.w/1.9881)))+vec3(0.002);
        lo = min(lo,center-extent);
        hi = max(hi,center+extent);
    }
    if (pixel.x < 1.0) { return vec4(lo,0.0); }
    return vec4(hi,0.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

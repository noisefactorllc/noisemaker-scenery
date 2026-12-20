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
uniform float runnel;
uniform highp sampler2D boundsTex;
uniform highp sampler2D bowerTex;
out vec4 fragColor;

vec3 camera() {
    return vec3(0.96*(travel-0.5),0.575+0.28*(altitude-0.5),1.7*(approach-0.5));
}

// Cull entire families in slope space. The pencil through a tile is bounded
// by its slopes at both depth endpoints. Keep partially overlapping cells.
bool touches(vec3 a, vec3 b, vec2 center) {
    if (b.z <= 0.0) { return false; }
    vec2 radius = vec2(0.021,0.026);
    vec2 left = (center-radius);
    vec2 right = (center+radius);
    vec2 lo = min(left*a.z,left*b.z);
    vec2 hi = max(right*a.z,right*b.z);
    return b.x >= lo.x && b.y >= lo.y && a.x <= hi.x && a.y <= hi.y;
}

vec4 draw(vec2 pixel) {
    vec2 slope = (pixel-vec2(64.0,32.0))*vec2(0.04,0.05);
    vec3 eye = camera();
    uint woodLo = 0u;
    uint woodHi = 0u;
    uint leafLo = 0u;
    uint leafHi = 0u;
    for (int g = 0; g < 35; g++) {
        vec3 a = texelFetch(boundsTex,ivec2(0,g),0).xyz-eye;
        vec3 b = texelFetch(boundsTex,ivec2(1,g),0).xyz-eye;
        if (touches(a,b,slope)) {
            if (g < 18) { woodLo |= (1u << uint(g)); }
            else { woodHi |= (1u << uint(g-18)); }
        }
        if (g < 32) {
            vec3 c = texelFetch(bowerTex,ivec2(0,g),0).xyz-eye;
            vec3 d = texelFetch(bowerTex,ivec2(1,g),0).xyz-eye;
            if (touches(c,d,slope)) {
                if (g < 16) { leafLo |= (1u << uint(g)); }
                else { leafHi |= (1u << uint(g-16)); }
            }
        }
    }
    return vec4(float(woodLo),float(woodHi),float(leafLo),float(leafHi));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

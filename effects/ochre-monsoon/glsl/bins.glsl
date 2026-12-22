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
uniform float shutter;
uniform float lamps;
uniform highp sampler2D boundsTex;
out vec4 fragColor;

vec3 camera() {
    float t = 6.28318530718*fract(time);
    return vec3(0.373*(travel-0.5)-0.19,1.564+0.357*(altitude-0.5)+0.019*cos(4.0*t),0.811*(approach-0.5)-0.241);
}

vec3 sun() { return normalize(vec3(-0.51,0.217,1.0)); }
// Tile the direct view, the parallel shadow projection.
// Reject an AABB only if it lies wholly beyond a separating plane.
vec4 draw(vec2 pixel) {
    bool solar = pixel.y>=64.0;
    int groupId = int(pixel.x)/96;
    vec3 eye = camera();
    if (solar) { eye = vec3(0.0); }
    vec2 grid = vec2(48.0,32.0);
    vec2 tile = floor(pixel)-vec2(float(groupId)*96.0,64.0*floor(pixel.y/64.0));
    vec2 lo = tile/grid-vec2(1.0);
    vec2 hi = lo+vec2(1.0)/grid;
    vec2 low = vec2(1.0)-abs(lo);
    vec2 high = vec2(1.0)-abs(hi);
    vec4 words = vec4(0.0);
    for (int lane = 0; lane<4; lane++) {
        uint mask = 0u;
        for (int k = 0; k<24; k++) {
            int j = 96*groupId+lane*24+k;
            vec3 center = texelFetch(boundsTex,ivec2(0,j),0).xyz-eye;
            vec3 ext = texelFetch(boundsTex,ivec2(1,j),0).xyz;
            if (solar) {
                vec2 tilt = sun().xy/sun().z;
                vec2 pos = center.xy-tilt*center.z;
                vec2 reach = ext.xy+abs(tilt)*ext.z;
                vec2 diff = abs(pos-(tile+vec2(0.5)-vec2(32.0,16.0))*0.616)-reach;
                if (max(diff.x,diff.y)<0.313) { mask = mask | (1u<<uint(k)); }
                continue;
            }
            if (center.z+ext.z< -0.001) { continue; }
            vec2 left = (center.xy+ext.xy)*low-center.z*lo+abs(lo)*ext.z;
            vec2 right = center.z*hi+abs(hi)*ext.z-(center.xy-ext.xy)*high;
            if (min(min(left.x,left.y),min(right.x,right.y))> -0.001) {
                mask = mask | (1u<<uint(k));
            }
        }
        words[lane] = float(mask);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

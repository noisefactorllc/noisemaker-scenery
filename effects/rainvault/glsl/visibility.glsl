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
uniform highp sampler2D poseTex;
uniform highp sampler2D frondsTex;
out vec4 fragColor;

vec3 camera() {
    return vec3(0.791*(travel-0.5),0.839+0.37*(altitude-0.5),1.37*(approach-0.5));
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

// This part of the atlas holds individual members within the visible
// families. Keep all leaves, including both ends of the curved blade.
vec4 members(vec2 pixel) {
    int page = (int(pixel.y)/64)-1;
    vec2 slope = (vec2(pixel.x,pixel.y-float(page+1)*64.0)-vec2(64.0,32.0))*vec2(0.04,0.05);
    vec3 eye = camera();
    bool leaf = page>=5;
    int count = 12;
    if (leaf) { count = 9; page -= 5; }
    vec4 word = vec4(0.0);
    for (int lane = 0; lane<4; lane++) {
        uint bits = 0u;
        for (int part = 0; part<2; part++) {
            int g = page*8+2*lane+part;
            if (g>=35) { break; }
            vec3 a = vec3(0.0);
            vec3 b = vec3(0.0);
            if (leaf) {
                a = texelFetch(bowerTex,ivec2(0,g),0).xyz-eye;
                b = texelFetch(bowerTex,ivec2(1,g),0).xyz-eye;
            } else {
                a = texelFetch(boundsTex,ivec2(0,g),0).xyz-eye;
                b = texelFetch(boundsTex,ivec2(1,g),0).xyz-eye;
            }
            if (!touches(a,b,slope)) { continue; }
            for (int k = 0; k<count; k++) {
                int i = g*count+k;
                vec3 p = vec3(0.0);
                vec4 u = vec4(0.0);
                vec4 v = vec4(0.0);
                vec4 w = vec4(0.0);
                if (leaf) {
                    p = texelFetch(frondsTex,ivec2(0,i),0).xyz-eye;
                    u = texelFetch(frondsTex,ivec2(1,i),0);
                    v = texelFetch(frondsTex,ivec2(2,i),0);
                    w = texelFetch(frondsTex,ivec2(3,i),0);
                } else {
                    p = texelFetch(poseTex,ivec2(0,i),0).xyz-eye;
                    u = texelFetch(poseTex,ivec2(1,i),0);
                    v = texelFetch(poseTex,ivec2(2,i),0);
                    w = texelFetch(poseTex,ivec2(3,i),0);
                }
                vec3 extent = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w+vec3(0.002);
                if (touches(p-extent,p+extent,slope)) { bits = bits | (1u << uint(k+part*count)); }
            }
        }
        word[lane] = float(bits);
    }
    return word;
}
vec4 draw(vec2 pixel) {
    if (pixel.y>=64.0) { return members(pixel); }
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

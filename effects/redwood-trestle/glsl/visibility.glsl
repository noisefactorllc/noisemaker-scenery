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
uniform float sunbeams;
uniform float mist;
uniform float foliage;
uniform float water;
uniform float warmth;
uniform highp sampler2D bowerTex;
uniform highp sampler2D frondsTex;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }

// Gently meandering coastal redwood ravine creek centerline.
float creekCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

vec3 camera() {
    float t = TAU*fract(time);
    float zScroll = fract(travel)*PERIOD_Z;
    float swayX = (sat(drift)-0.5)*1.45+0.14*sin(t);
    float altY = 1.27+(sat(altitude)-0.5)*0.75+0.04*cos(2.0*t);
    return vec3(creekCenterX(zScroll)+swayX,altY,zScroll);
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

// Additional pages use one word per rosette. Bound both ends of
// the entire drooping frond, including its wind excursion.
vec4 blades(vec2 pixel) {
    int page = int(pixel.y)/64-1;
    vec2 slope = (pixel-vec2(64.0,32.0+64.0*float(page+1)))*vec2(0.04,0.05);
    vec3 eye = camera();
    vec4 word = vec4(0.0);
    for (int lane = 0; lane<4; lane++) {
        int g = 4*page+lane;
        vec3 lo = texelFetch(bowerTex,ivec2(0,g),0).xyz-eye;
        vec3 hi = texelFetch(bowerTex,ivec2(1,g),0).xyz-eye;
        if (!touches(lo,hi,slope)) { continue; }
        uint bits = 0u;
        for (int j = 0; j<15; j++) {
            int i = g*15+j;
            vec4 root = texelFetch(frondsTex,ivec2(0,i),0);
            vec3 p = root.xyz-eye;
            vec4 u = texelFetch(frondsTex,ivec2(1,i),0);
            vec4 v = texelFetch(frondsTex,ivec2(2,i),0);
            vec4 w = texelFetch(frondsTex,ivec2(3,i),0);
            // In local coordinates the ribbon is a parabola, always
            // above its chord. Project its box along the tile pencil.
            float rise = w.w*u.w;
            p += w.xyz*rise;
            vec3 r = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*rise+vec3(0.002);
            if (!touches(p-r,p+r,slope)) { continue; }
            vec3 n = cross(u.xyz,vec3(slope,1.0));
            float radius = abs(dot(n,v.xyz))*v.w+abs(dot(n,w.xyz))*rise;
            radius += dot(abs(n.xy),vec2(0.021,0.026))*(p.z+r.z)+0.002;
            if (abs(dot(n,p))<=radius) { bits |= 1u << uint(j); }
        }
        word[lane] = float(bits);
    }
    return word;
}

vec4 draw(vec2 pixel) {
    if (pixel.y>=64.0) { return blades(pixel); }
    vec2 slope = (pixel-vec2(64.0,32.0))*vec2(0.04,0.05);
    vec3 eye = camera();
    uint closeLo = 0u;
    uint closeHi = 0u;
    uint backLo = 0u;
    uint backHi = 0u;
    for (int g = 0; g < 88; g++) {
        vec3 c = texelFetch(bowerTex,ivec2(0,g),0).xyz-eye;
        vec3 d = texelFetch(bowerTex,ivec2(1,g),0).xyz-eye;
        if (touches(c,d,slope)) {
            uint bit = 1u << uint(g%22);
            if (g < 22) { closeLo |= bit; }
            else if (g < 44) { closeHi |= bit; }
            else if (g < 66) { backLo |= bit; }
            else { backHi |= bit; }
        }
    }
    return vec4(float(closeLo),float(closeHi),float(backLo),float(backHi));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

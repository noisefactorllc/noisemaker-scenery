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
uniform float flowers;
uniform float breeze;
uniform float sunlight;
uniform float petals;
uniform float wetness;
uniform float lamps;
uniform highp sampler2D woodTex;
out vec4 fragColor;

float season() { return 6.28318530718*fract(time); }
float street(float z) {
    float a = 6.28318530718 * fract(z / 40.0);
    return 0.78 * sin(a - 0.17) + 0.14 * cos(a * 2.0 + 1.271);
}

vec3 camera() {
    float z = 40.0*fract(travel);
    return vec3(street(z)-0.711+1.291*(approach-0.5),0.974+0.966*altitude+0.039*sin(4.0*season()),z);
}
vec4 draw(vec2 pixel) {
    int tree = int(pixel.x)/56;
    vec2 intervals = vec2(28.0,23.0);
    float mirrorEye = step(46.0,pixel.y);
    vec2 tile = floor(pixel)-vec2(56.0*float(tree),46.0*mirrorEye);
    float dy = 2.0*camera().y*mirrorEye;
    vec2 lo = tile/intervals-vec2(1.0);
    vec2 hi = lo+vec2(1.0)/intervals;
    vec2 low = vec2(1.0)-abs(lo);
    vec2 high = vec2(1.0)-abs(hi);
    vec2 h = sqrt(high*high+hi*hi);
    vec2 l = sqrt(low*low+lo*lo);
    vec4 words = vec4(0.0);
    for (int lane = 0; lane < 4; lane++) {
        uint mask = 0u;
        for (int j = 0; j < 24; j++) {
            int k = 24*lane+j;
            vec4 a = texelFetch(woodTex,ivec2(k,2*tree),0);
            vec4 b = texelFetch(woodTex,ivec2(k,2*tree+1),0);
            a.y += dy;
            b.y += dy;
            if (k>=44 && k<90) { b.w *= 0.73+0.391*flowers; }
            if (max(a.z+a.w,b.z+b.w)<0.0 || min(a.z-a.w,b.z-b.w)>64.0) { continue; }
            vec2 nearL = max(a.xy*low-a.z*lo+l*a.w,b.xy*low-b.z*lo+l*b.w);
            vec2 nearR = max(a.z*hi-a.xy*high+h*a.w,b.z*hi-b.xy*high+h*b.w);
            if (min(min(nearL.x,nearL.y),min(nearR.x,nearR.y))> -0.021) {
                mask = mask | (1u<<uint(j));
            }
        }
        words[lane] = float(mask);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

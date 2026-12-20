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
uniform float erosion;
uniform float vents;
uniform float current;
uniform float plumes;
uniform float sunlight;
uniform float focus;
uniform float snow;
uniform highp sampler2D faunaTex;
out vec4 fragColor;

float tau() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    float z = 3.091*approach-0.49;
    float x = 0.964*(travel-0.29)+0.137*sin(2.0*t)-0.101*z;
    return vec3(x,0.931+0.672*altitude+0.057*sin(3.0*t),z);
}
vec4 draw(vec2 pixel) {
    int page = int(floor(pixel.x/96.0));
    vec2 lo = (floor(pixel)-vec2(96.0*float(page)+48.0,40.0))*0.03125;
    vec2 hi = lo+vec2(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    vec2 a = sqrt(vec2(1.0)+lo*lo);
    vec2 b = sqrt(vec2(1.0)+hi*hi);
    vec4 bins = vec4(0.0);
    vec3 eye = camera();
    for (int k = 0; k < 4; k++) {
        uint bits = 0u;
        for (int j = 0; j < 24; j++) {
            int i = page*96+k*24+j;
            vec4 root = texelFetch(faunaTex,ivec2(0,i),0);
            vec3 r = root.xyz-eye;
            vec3 s = texelFetch(faunaTex,ivec2(1,i),0).xyz-eye;
            float width = 1.36*root.w;
            if (i < 192) { width = root.w*9.12; }
            vec2 below = max(r.xy-lo*r.z,s.xy-lo*s.z)+a*width;
            vec2 above = max(hi*r.z-r.xy,hi*s.z-s.xy)+b*width;
            if (min(min(below.x,below.y),min(above.x,above.y)) >= -0.0001) {
                bits = bits | (1u << uint(j));
            }
        }
        bins[k] = float(bits);
    }
    return bins;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

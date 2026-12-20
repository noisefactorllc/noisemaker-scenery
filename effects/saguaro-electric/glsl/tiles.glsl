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
uniform float sunset;
uniform float lightning;
uniform float rain;
uniform float spines;
uniform float wind;
uniform float blossoms;
uniform float petals;
uniform float focus;
uniform highp sampler2D ribsTex;
uniform highp sampler2D budsTex;
out vec4 fragColor;

float tau() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = tau();
    float x = 1.61*(travel-0.5)+0.067*sin(2.0*t);
    float z = 1.88*(approach-0.5)+0.118*cos(3.0*t);
    return vec3(x,0.653+1.52*altitude+0.027*sin(3.0*t),z);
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
            if (page >= 6) {
                int u = i-576;
                vec4 bud = texelFetch(budsTex,ivec2(0,u),0);
                vec3 e = bud.xyz-eye;
                vec3 m = texelFetch(budsTex,ivec2(2,u),0).xyz-eye;
                vec3 p = texelFetch(budsTex,ivec2(3,u),0).xyz-eye;
                float size = max(1.82*bud.w+0.017,0.164);
                float stem = size;
                if (u < 138 && bud.z < 3.51) { stem = max(stem,0.381); }
                vec2 backMin = max(m.xy-lo*m.z,p.xy-lo*p.z);
                vec2 backMax = max(hi*m.z-m.xy,hi*p.z-p.xy);
                vec2 q = min(max(e.xy-lo*e.z+a*size,backMin+a*stem),max(hi*e.z-e.xy+b*size,backMax+b*stem));
                if (min(q.x,q.y) >= -0.0001) { bits = bits | (1u << uint(j)); }
                continue;
            }
            vec4 root = texelFetch(ribsTex,ivec2(0,i),0);
            vec3 r = root.xyz-eye;
            vec3 s = texelFetch(ribsTex,ivec2(1,i),0).xyz-eye;
            float width = 1.21*root.w;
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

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
uniform float sunlight;
uniform float flowers;
uniform float wind;
uniform float clouds;
uniform float chop;
uniform highp sampler2D townTex;
out vec4 fragColor;

float wave() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = wave();
    return vec3(0.791*(travel-0.5)+0.121*sin(2.0*t),1.761+0.41*(altitude-0.5)-0.17*(approach-0.5),1.57*(approach-0.5)-0.621);
}
vec3 sunshine() { return normalize(vec3(-0.871,0.713,-0.239)); }

// Project the bounding boxes along sunlight. The wall, staircase and
// lower village share the same caster list in this orthographic frame.
vec4 draw(vec2 pixel) {
    int page = int(pixel.x)/96;
    vec2 q = floor(pixel)-vec2(96.0*float(page),0.0);
    vec2 lo = q*vec2(0.25,0.5)-vec2(14.0,7.0);
    vec2 hi = lo+vec2(0.25,0.5);
    vec2 l = sunshine().yz/sunshine().x;
    vec4 words = vec4(0.0);
    for (int i = 0; i<4; i++) {
        uint bits = 0u;
        for (int j = 0; j<20; j++) {
            int k = 80*page+20*i+j;
            vec3 p = texelFetch(townTex,ivec2(k,0),0).xyz+camera();
            vec3 e = texelFetch(townTex,ivec2(k,1),0).xyz;
            vec2 mid = p.yz-p.x*l;
            vec2 radius = e.yz+e.x*abs(l)+vec2(0.011);
            vec2 dist = min(mid+radius-lo,hi-mid+radius);
            if (min(dist.x,dist.y)>0.0) { bits=bits|(1u<<uint(j)); }
        }
        words[i] = float(bits);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

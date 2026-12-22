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
uniform float curve;
uniform float snowline;
uniform float sunburst;
uniform float gold;
uniform float windage;
uniform float needles;
uniform float focus;
uniform highp sampler2D rootsTex;
out vec4 fragColor;

float clockPhase() { return 6.28318530718*fract(time); }
float lineZ() { return 48.0*fract(travel); }

vec3 camera() {
    float t = clockPhase();
    float sway = sin(6.0*t+0.61)*0.025+sin(t*4.0)*0.037;
    return vec3(-0.218+0.38*(approach-0.5)+sway,1.34+0.51*(altitude-0.5)+0.013*sin(t*8.0),0.0);
}

vec4 draw(vec2 pixel) {
    vec2 lo = (floor(pixel)-vec2(48.0,40.0))*0.03125;
    vec2 hi = lo+vec2(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    vec3 eye = camera();
    vec4 mask = vec4(0.0);
    // Interleave the banks in camera order. Begin in the cell at
    // the wrap, so every candidate at the near end is visited.
    int start = (int(floor((lineZ()+45.74)*0.5)))%24;
    for (int k = 0; k < 4; k++) {
        uint bits = 0u;
        for (int j = 0; j < 24; j++) {
            int rank = k*6+j/4;
            int i = (j%4)*24+(start+rank)%24;
            vec4 tree = texelFetch(rootsTex,ivec2(0,i),0);
            vec3 rel = tree.xyz-eye;
            float span = 0.229*tree.w;
            float nearD = max(0.001,rel.z-span);
            float farD = rel.z+span;
            if (farD < 0.03 || rel.z > 44.0) { continue; }
            vec2 a = rel.xy-vec2(span,0.031*tree.w);
            vec2 b = rel.xy+vec2(span,1.023*tree.w);
            vec2 bot = min(a/nearD,a/farD);
            vec2 top = max(b/nearD,b/farD);
            if (bot.x < hi.x && bot.y < hi.y && top.x >= lo.x && top.y >= lo.y) {
                bits = bits | (1u << uint(j));
            }
        }
        mask[k] = float(bits);
    }
    return mask;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

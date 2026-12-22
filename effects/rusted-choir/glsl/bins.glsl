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
uniform float corrosion;
uniform float mistDepth;
uniform float wetness;
uniform float cutting;
uniform float sprayMist;
uniform float focus;
uniform highp sampler2D embersTex;
out vec4 fragColor;

float clockPhase() { return 6.28318530718*fract(time); }
float yard() { return 48.0*fract(travel); }
float saw(float z, float scale) { return z-scale*floor(z/scale); }

vec3 camera() {
    float t = clockPhase();
    return vec3((approach-0.5)*0.831+0.037*sin(5.0*t),1.011+0.571*altitude+0.013*sin(16.0*t),yard());
}

float arcZ(float t) { return 12.61+0.93*sin(2.0*t); }
float arcY(float t) { return 5.617+0.717*cos(2.0*t)+0.147*sin(6.0*t); }

vec3 arcSource(float z, float t) {
    return vec3(5.571,arcY(t),z);
}

vec4 draw(vec2 pixel) {
    float t = clockPhase();
    vec3 eye = camera();
    int groupIndex = int(pixel.x)/24;
    int row = int(pixel.y)/24;
    int cluster = row/2;
    bool mirror = row-2*cluster == 1;
    if (mirror) { eye.y = -eye.y; }
    float z = saw(arcZ(t)-eye.z+1.0,24.0)-1.0+24.0*float(cluster);
    if (z < 1.31 || z > 45.01) { return vec4(0.0); }
    vec2 tile = (pixel-24.0*vec2(float(groupIndex),float(row)))*0.4375-vec2(6.5,8.5);
    vec3 src = arcSource(z+eye.z,t)-eye;
    vec4 words = vec4(0.0);
    for (int c = 0; c < 4; c++) {
        uint bits = 0u;
        for (int i = 0; i < 20; i++) {
            int id = groupIndex*80+20*c+i;
            vec3 p = texelFetch(embersTex,ivec2(id,0),0).xyz+src;
            if (p.z < 0.071) { continue; }
            vec2 uv = p.xy*(z/p.z)-src.xy;
            vec2 gap = abs(uv-tile);
            float bound = 0.231+(0.241+0.0061*z)*max(1.0,z/p.z);
            if (mirror) { bound += 0.017*z; }
            if (max(gap.x,gap.y) < bound) { bits = bits | (1u << uint(i)); }
        }
        words[c] = float(bits);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float glide;
uniform float altitude;
uniform float sunrise;
uniform float mist;
uniform float ripples;
uniform float foliage;
uniform float clouds;
uniform float shimmer;
uniform highp sampler2D orchardTex;
out vec4 fragColor;

float season() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = season();
    return vec3(3.71*(glide-0.5)+0.27*sin(t),7.231+1.97*(altitude-0.5)+0.107*cos(t),0.0);
}

// A horizontal mirror preserves azimuth. One set of angular bins covers
// both paths, even where the eye is reflected about a different level.
vec4 draw(vec2 pixel) {
    float slope = (pixel.x-96.0)*(1.51/96.0);
    int g = int(pixel.y)%3;
    int slice = int(pixel.y)/3;
    float angle = (float(slice)-0.5)*0.041-1.0;
    vec3 eye = camera();
    // Mirror rows index the virtual eye height and rising ray slope.
    // Intersect those bits with the all-elevations azimuth mask.
    if (slice>=33) {
        angle = pixel.x*0.007;
        eye.y = (float(slice-33)+0.5)*0.5-10.0;
    }
    vec4 result = vec4(0.0);
    for (int lane = 0; lane<4; lane++) {
        uint bits = 0u;
        for (int j = 0; j<20; j++) {
            int k = g*80+lane*20+j;
            vec4 plant = texelFetch(orchardTex,ivec2(k,0),0);
            float radius = plant.w*0.591;
            float mid = 0.341*plant.w;
            float tall = 0.571*plant.w;
            if (k<20) {
                radius = plant.w*0.633;
                mid = 0.671*plant.w;
                tall = 0.677*plant.w+0.139;
            }
            float d = plant.x-eye.x-plant.z*slope;
            float dy = plant.y+mid-eye.y-plant.z*angle;
            float band = tall+radius*(abs(angle)+0.021)+plant.z*0.021+0.001;
            if (slice>=33) {
                float r = tall+0.251+plant.z*0.00351+radius*(angle+0.00351);
                if (abs(dy)<r) { bits = bits | (1u<<uint(j)); }
                continue;
            }
            if ((slice==0 || abs(dy)<band) && abs(d)<=radius*(0.009+sqrt(1.0+slope*slope))+plant.z*0.008) { bits = bits | (1u<<uint(j)); }
        }
        result[lane] = float(bits);
    }
    return result;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

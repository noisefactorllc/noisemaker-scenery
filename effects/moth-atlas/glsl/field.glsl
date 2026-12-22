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
uniform float flight;
uniform float wingbeat;
uniform float silkTint;
uniform float lanterns;
uniform float mist;
uniform float ripples;
uniform float motes;
uniform float focus;
uniform highp sampler2D bedTex;
out vec4 fragColor;

float phase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float a = phase();
    return vec3(0.179*(travel-0.5)+0.041*sin(2.0*a),0.304+0.091*(altitude-0.5)+0.018*sin(a*3.0),0.413*(approach-0.5));
}
// Index fungi twice, from the eye and from its mirror below the waterline.
vec4 draw(vec2 pixel) {
    int g = int(floor(pixel.x/96.0));
    float above = floor(pixel.y/80.0);
    vec2 lo = (floor(pixel)-vec2(float(g)*96.0+48.0,80.0*above+24.0))*0.03125;
    vec2 hi = lo+vec2(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -0.749) { lo.y = -99.0; }
    if (hi.y > 1.749) { hi.y = 99.0; }
    vec3 eye = camera();
    eye.y *= 1.0-2.0*above;
    vec4 mask = vec4(0.0);
    for (int k = 0; k < 4; k++) {
        uint bits = 0u;
        for (int j = 0; j < 24; j++) {
            int i = g*96+k*24+j;
            vec4 stalk = texelFetch(bedTex,ivec2(0,i),0);
            vec4 cap = texelFetch(bedTex,ivec2(1,i),0);
            vec3 a = stalk.xyz-eye;
            vec3 b = cap.xyz-eye;
            vec2 u = a.xy/max(0.0001,a.z);
            vec2 w = b.xy/max(0.0001,b.z);
            float r = 1.531*stalk.w;
            if (g>1) { r = 1.331*stalk.w; }
            vec2 padding = r*(vec2(1.0)+abs(w))/max(0.031,b.z-r);
            float footWidth = r;
            if (g<2) { footWidth = 0.781*stalk.w; }
            vec2 bark = footWidth*(vec2(1.0)+abs(u))/max(0.031,a.z-footWidth);
            vec2 bot = min(u-bark,w-padding);
            vec2 top = max(u+bark,w+padding);
            if (min(a.z-footWidth,b.z-r)<0.029) { bot = vec2(-100.0); top = vec2(100.0); }
            if (bot.x < hi.x && bot.y < hi.y && top.x >= lo.x && top.y >= lo.y) {
                bits = bits | (1u << uint(j));
            }
        }
        mask[k] = float(bits);
    }
    return mask;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

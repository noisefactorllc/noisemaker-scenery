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
uniform float curtain;
uniform float braid;
uniform float power;
uniform float beacon;
uniform float ripples;
uniform float wind;
uniform float snow;
uniform float focus;
uniform highp sampler2D weatherTex;
in vec2 v_texCoord;
out vec4 fragColor;

float phaseAngle() {
    return 6.28318530718*fract(time);
}

float zoom() {
    return mix(0.92,1.16,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.277+0.055*altitude)*resolution)*span/resolution.y;
}

vec4 field(vec2 p) {
    vec2 g = fract(p)*512.0;
    ivec2 i = ivec2(floor(g));
    ivec2 j = (i+ivec2(1)) & ivec2(511);
    vec2 f = fract(g);
    return mix(mix(texelFetch(weatherTex,i,0),texelFetch(weatherTex,ivec2(j.x,i.y),0),f.x),
               mix(texelFetch(weatherTex,ivec2(i.x,j.y),0),texelFetch(weatherTex,j,0),f.x),f.y);
}

// All heights on a ray share the same folded curtain. Store the two
// emitting layers by horizontal view coordinate and depth along the sheet.
vec4 draw(vec2 uv) {
    float ph = phaseAngle();
    float warp = 0.46*braid+0.13;
    float x0 = projectView(uv*resolution).x+0.08*(travel-0.5);
    float s = uv.y;
    float u = (x0+0.068*sin(4.0*x0+ph))*(1.0-0.52*s)-0.13*s;
    float a = 5.8*u+ph+0.9*sin(8.0*u-2.0*ph);
    float x = u+0.076*warp*sin(2.6*(a-ph)+5.0*ph)+0.19*sin(ph);
    float baseY = 0.20+0.15*curtain+0.092*sin(a)+0.043*sin(14.0*u-2.0*ph)+0.019*sin(29.0*u+ph)+0.036*field(vec2(u*0.63,0.09*sin(ph))).r;
    float origin = baseY+0.58*s;
    float fold = origin+0.083+0.058*sin((a-ph)*1.55+2.0*ph+1.7);
    float ray = field(vec2(x*1.41+0.025*cos(ph),0.08*x+0.013*sin(ph))).r;
    float striation = field(vec2(4.2*x+0.018*sin(2.0*ph),0.44)).r;
    float thread = field(vec2(x*12.2,0.16*cos(2.0*ph))).r;
    float energy = (0.11+3.15*ray*ray)*(0.17+2.23*striation*striation);
    energy *= 0.44+1.17*thread;
    return vec4(origin,fold,energy*exp(-5.2*s),s);
}

void main() { fragColor = draw(v_texCoord); }

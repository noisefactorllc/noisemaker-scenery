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
uniform highp sampler2D sheetTex;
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

// Integrate the light in a narrow green lower layer and a violet canopy.
vec4 draw(vec2 uv) {
    vec2 p = projectView(uv*resolution);
    p.x += 0.08*(travel-0.5);
    vec3 sky = mix(vec3(0.10,0.30,0.43),vec3(0.004,0.01,0.058),smoothstep(0.0,0.54,p.y));
    float ph = phaseAngle();
    vec3 light = vec3(0.0);
    int column = int(uv.x*float(textureSize(sheetTex,0).x));
    for (int i = 0; i < 72; i++) {
        vec4 fold = texelFetch(sheetTex,ivec2(column,i),0);
        float s = fold.w;
        float band = exp(-89.0*abs(p.y-fold.x))+0.58*exp(-77.0*abs(p.y-fold.y));
        vec3 tint = mix(vec3(0.014,1.27,0.44),vec3(0.013,0.83,0.94),smoothstep(0.02,0.22,s));
        tint = mix(tint,vec3(0.62,0.06,1.3),smoothstep(0.15,0.45,s));
        light += 0.63*tint*fold.z*band;
    }
    vec2 drift = vec2(sin(ph),cos(ph));
    float veil = field(vec2(p.x*0.23,p.y*1.78)+0.04*drift).r;
    float streak = field(vec2(p.x*0.68,p.y*3.4)+0.08*drift).r;
    sky += vec3(0.12,0.18,0.25)*smoothstep(0.43,0.85,0.74*veil+0.26*streak);
    sky += (0.12+0.95*power)*light;
    return vec4(sky,1.0);
}

void main() { fragColor = draw(v_texCoord); }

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
    return mix(1.083,1.346,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.211+0.052*altitude)*resolution)*span/resolution.y;
}

vec4 field(vec2 p) {
    vec2 g = fract(p)*512.0;
    ivec2 i = ivec2(floor(g));
    ivec2 j = (i+ivec2(1)) & ivec2(511);
    vec2 f = fract(g);
    return mix(mix(texelFetch(weatherTex,i,0),texelFetch(weatherTex,ivec2(j.x,i.y),0),f.x),
               mix(texelFetch(weatherTex,ivec2(i.x,j.y),0),texelFetch(weatherTex,j,0),f.x),f.y);
}

// Store only the foreground haze and auroral emission. The sky gradient
// belongs behind the lunar disc and is resolved in the summits pass.
vec4 draw(vec2 uv) {
    vec2 p = projectView(uv*resolution);
    p.x += 0.08*(travel-0.5);
    float ph = phaseAngle();
    // Only the portion above the fjord enters the mountain composite.
    if (p.y < -0.012) { return vec4(0.0,0.0,0.0,1.0); }
    vec3 light = vec3(0.0);
    int column = int(uv.x*float(textureSize(sheetTex,0).x));
    for (int i = 0; i < 72; i++) {
        vec4 fold = texelFetch(sheetTex,ivec2(column,i),0);
        float s = fold.w;
        float band = exp(-92.0*max(0.0,p.y-fold.x)-34.0*max(0.0,fold.x-p.y))+0.46*exp(-62.0*abs(p.y-fold.y));
        vec3 tint = mix(vec3(0.014,1.27,0.44),vec3(0.013,0.83,0.94),smoothstep(0.02,0.22,s));
        tint = mix(tint,vec3(0.44,0.134,0.77),smoothstep(0.15,0.45,s));
        light += 0.63*tint*fold.z*band;
    }
    vec2 drift = vec2(sin(ph),cos(ph));
    float veil = field(vec2(p.x*0.23,p.y*1.78)+0.04*drift).r;
    float streak = field(vec2(p.x*0.68,p.y*3.4)+0.08*drift).r;
    float frost = smoothstep(0.39,0.83,0.58*veil+0.42*streak);
    float cloud = field(vec2(0.46*p.x,4.8*p.y)+0.22*(vec2(veil,streak)-vec2(0.5))+0.047*drift).r;
    vec3 air = vec3(0.14,0.178,0.233)*frost*(0.17+0.98*cloud)*(1.0-smoothstep(0.23,0.61,p.y));
    // Resolve separated rays and a pink lower edge at the front of the
    // curtain. Fan rays towards a common magnetic zenith above the frame.
    vec4 nearFold = texelFetch(sheetTex,ivec2(column,0),0);
    if (nearFold.w>0.5) { nearFold = texelFetch(sheetTex,ivec2(column,71),0); }
    float dy = p.y-nearFold.x;
    float rayX = p.x*(1.0-0.17*p.y)+0.057*sin(ph)+0.031*p.y;
    vec2 fibre = field(vec2(rayX*3.36+0.018*cos(ph*2.0),0.62+0.016*sin(ph))).rg;
    float ray = smoothstep(0.33,0.87,0.24*fibre.x+0.76*fibre.y);
    float hem = exp(-205.0*abs(dy+0.006));
    float fall = smoothstep(-0.028,0.026,dy)*exp(-10.0*max(0.0,dy));
    float density = 0.4+min(1.31,nearFold.z);
    light *= 0.53+1.24*ray;
    light += density*vec3(0.93,0.061,0.48)*hem*(0.22+0.92*ray);
    light += density*mix(vec3(0.09,0.92,0.56),vec3(0.53,0.14,0.87),smoothstep(0.0,0.19,dy))*fall*ray;
    air += (0.026+0.181*power)*light;
    return vec4(air,1.0);
}

void main() { fragColor = draw(v_texCoord); }

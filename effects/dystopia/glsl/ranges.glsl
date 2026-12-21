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
uniform float rift;
uniform float sunHeight;
uniform float dust;
uniform float wind;
uniform float ash;
uniform float unfold;
uniform float upheaval;
uniform float particles;
uniform float focus;
uniform float aperture;
out vec4 fragColor;

// Integer avalanche keeps the same masonry and rock field on both backends.
float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float strata(vec2 origin) {
    vec2 p = origin;
    float v = 0.0;
    float a = 0.52;
    for (int i = 0; i < 5; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

// One row per distant range. The view direction along X is shared
// by all pixels in a screen column, even on a portrait canvas.
vec4 draw(vec2 pixel) {
    float orbit = sin(6.28318530718*fract(time));
    float eyeX = (travel-0.5)*72.0;
    float film = (pixel.x/resolution.x-0.5)*max(resolution.x/resolution.y,1.37);
    float viewX = (film-0.002*eyeX+0.09*orbit)/1.13;
    float k = floor(pixel.y);
    float x = viewX+eyeX/(165.0-32.0*k)+k*9.3;
    float ridge = strata(vec2(5.0*x,12.0+k));
    float ruins = hashCell(vec2(floor(x*230.0),k));
    float tower = pow(ruins,8.0);
    float shelf = strata(vec2(6.3*x-0.45*k,12.1-k));
    float mesa = smoothstep(0.51,0.583,shelf);
    float escarpment = 0.051*mesa*(1.0-0.3*k);
    float edge = 0.18*ridge-0.051-0.023*k+0.028*tower;
    edge += escarpment+0.036*smoothstep(0.34,0.78,shelf);
    return vec4(x,edge,tower,shelf);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

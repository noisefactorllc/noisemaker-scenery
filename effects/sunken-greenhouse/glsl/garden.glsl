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
uniform float foliage;
uniform float daylight;
uniform float steam;
uniform float ripple;
uniform float focus;
uniform float motes;
out vec4 fragColor;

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

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float season() { return 6.28318530718*fract(time); }

vec4 draw(vec2 pixel) {
    vec2 q = pixel/768.0;
    vec2 p = q*9.0;
    vec2 drift = vec2(sin(season()),cos(season()))*0.071;
    float rough = fbm(p);
    float patina = fbm(turn(p,1.3)*3.91+vec2(rough*1.7));
    float hedge = fbm(p*2.091+vec2(0.23,9.73)+drift);
    float mass = (hedge-0.5)+(rough-0.5)*0.491+0.171*(patina-0.5);
    vec2 uv = turn(p,0.71)*vec2(14.0,24.0);
    float seed = hashCell(floor(uv));
    float leaf = smoothstep(0.21,0.44,length(fract(uv)-vec2(0.5)));
    return vec4(rough,patina,mass+0.201*seed-0.13*leaf,hashCell(floor(pixel)));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

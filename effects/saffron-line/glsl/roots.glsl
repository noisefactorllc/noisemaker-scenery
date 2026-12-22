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
uniform highp sampler2D cutTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float lineZ() { return 48.0*fract(travel); }
float curveX(float z) {
    return 0.0043*z*z*(0.58+0.89*curve);
}

float saw(float p, float size) { return p-floor(p/size)*size; }

vec4 slopeData(float x, float z) {
    vec2 g = vec2(clamp(x/0.047+271.5,0.0,638.99),16.0*(z+lineZ())-0.5);
    vec2 f = fract(g);
    int y = int(saw(floor(g.y),768.0));
    ivec2 a = ivec2(int(g.x),y);
    ivec2 b = ivec2(int(g.x),(y+1)%768);
    vec4 c = mix(texelFetch(cutTex,a,0),texelFetch(cutTex,a+ivec2(1,0),0),f.x);
    vec4 d = mix(texelFetch(cutTex,b,0),texelFetch(cutTex,b+ivec2(1,0),0),f.x);
    return mix(c,d,f.y);
}

// Store tree axes once. Trees wrap well beyond the far fog bank and
// fall behind the eye before being recycled.
vec4 draw(vec2 pixel) {
    int id = int(floor(pixel.y));
    int row = id/24;
    float k = float(id%24);
    float seed = hashCell(vec2(k,float(row)));
    float age = hashCell(vec2(k+11.0,float(row)));
    float a = 2.0*k+0.19+1.51*age;
    float x = 2.876+seed*1.482;
    float h = 2.51+4.16*age;
    if (row == 1) { x = 4.651+seed*2.308; h *= 1.57; }
    if (row == 2) {
        x = -2.638-2.076*seed;
        h = 1.32+2.73*age;
        if (id%8 == 1) {
            x = -3.14;
            h = 7.413;
            a = 2.0*k+1.63;
        }
    }
    if (row == 3) { x = -6.711-5.03*seed; h = 3.76+2.18*age; }
    float z = saw(a-lineZ()+2.26,48.0)-2.26;
    float y = slopeData(x,z).x-0.207;
    return vec4(curveX(z)+x,y,z,h);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

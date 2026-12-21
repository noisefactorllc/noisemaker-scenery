#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float icebergs;
uniform float glacierBlue;
uniform float ripples;
uniform float twilight;
uniform float warmth;
uniform highp sampler2D groupTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float wrapMod(float x, float m) { return x-m*floor(x/m); }
float bell(float x) { return exp(-x*x); }
float phase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = phase();
    return vec3(9.672+24.0*fract(travel)-0.713*sin(t),0.881+altitude*0.673+0.037*cos(2.0*t),0.07*sin(t));
}

// Conservative projected bounds. The mirror eye has the same XZ origin.
vec4 draw(vec2 pixel) {
    vec3 eye = camera();
    float az = (pixel.x/1536.0-0.5)*2.24-0.479;
    uint large = 0u;
    uint small = 0u;
    // Secondary rays leave any point on the swash. Bin their origins
    // independently of the eye, splitting left and right travel.
    float row = floor(pixel.x/128.0);
    float startX = (pixel.x-128.0*row)*0.1875;
    float startZ = row*0.375;
    uint leftBits = 0u;
    uint rightBits = 0u;
    float slope = tan(az);
    float span = max(abs(tan(az+0.00075)-slope),abs(tan(az-0.00075)-slope));
    for (int k = 0; k<45; k++) {
        vec3 pos = texelFetch(groupTex,ivec2(0,k),0).xyz;
        vec3 box = texelFetch(groupTex,ivec2(1,k),0).xyz;
        float dz = pos.z-eye.z;
        float x = wrapMod(eye.x+slope*dz-pos.x+12.0,24.0)-12.0;
        float allowance = box.x+abs(slope)*box.z+(abs(dz)+box.z)*span;
        if (abs(x)<=allowance+0.002 || az< -1.51) {
            if (k<21) { large |= 1u<<uint(k); }
            else { small |= 1u<<uint(k-21); }
        }
        if (k>=21 && pos.z+box.z>=startZ-0.002 && pos.z-box.z<=startZ+3.377) {
            float rel = startX-pos.x;
            float reach = box.x+1.597;
            if (abs(wrapMod(rel+10.5,24.0)-12.0)<=reach) { leftBits |= 1u<<uint(k-21); }
            if (abs(wrapMod(rel+13.5,24.0)-12.0)<=reach) { rightBits |= 1u<<uint(k-21); }
        }
    }
    return vec4(float(large),float(small),float(leftBits),float(rightBits));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

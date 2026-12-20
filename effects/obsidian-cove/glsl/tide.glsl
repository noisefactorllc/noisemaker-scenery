#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float surf;
uniform float foam;
uniform float basalt;
uniform float horizonGlow;
uniform float mist;
uniform float exposure;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float wrapMod(float x, float m) { return x-m*floor(x/m); }
float bell(float x) { return exp(-x*x); }
float course() {
    return 48.0*fract(travel)-3.2*sin(6.28318530718*fract(travel));
}
float noise2Z(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    float y0 = wrapMod(i.y, repY);
    float y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2(i.x, y0)), hashCell(vec2(i.x + 1.0, y0)), u.x),
        mix(hashCell(vec2(i.x, y1)), hashCell(vec2(i.x + 1.0, y1)), u.x),
        u.y
    );
}

float fbm3Z(vec2 p, float repY) {
    float v = 0.0;
    float a = 0.52;
    vec2 q = p;
    float r = repY;
    for (int i = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

// Sweeping black-sand beach centerline curving gently along the sea-cave arcade
float coveCenterX(float pzLin) {
    float a = pzLin * (6.28318530718 / 24.0);
    return 0.72 * sin(a) - 0.24 * cos(2.0 * a + 0.4);
}

// Mirror-wet sloping volcanic black sand shore descending into Atlantic surf on the right
float beachHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cx = coveCenterX(pzLin);
    float dx = xz.x - cx;
    float slope = -0.062 * clamp(dx,-4.5,6.0) + 0.08 * smoothstep(-3.4, -1.2, -dx);
    float undul = (noise2Z(vec2(xz.x * 0.75, pzLin * 0.5), 12.0) - 0.5) * 0.055;
    return -0.22 + slope + undul;
}

// Rolling North Atlantic surf heightfield surging onto the volcanic beach
float surfHeight(vec2 xz, float zScroll, float t) {
    float pzLin = xz.y + zScroll;
    float cx = coveCenterX(pzLin);
    float dx = xz.x - cx;
    float sAmp = 0.45 + 0.75 * sat(surf);
    float shoreFade = smoothstep(-0.2, 2.2, dx);
    float k1 = 6.28318530718 / 8.0;
    float k2 = 6.28318530718 / 4.0;
    float rollA = sin(dx * 1.45 - pzLin * k1 + t * 5.0);
    float rollB = sin(dx * 2.45 - pzLin * k2 + t * 7.0 + 1.2);
    float swash = sin(dx * 0.95 + pzLin * (6.28318530718 / 12.0) + t) * 0.055;
    float crestA = sq(max(0.0, 0.55 + 0.45 * rollA));
    float crestB = sq(max(0.0, 0.50 + 0.50 * rollB));
    float chop = (noise2Z(vec2(xz.x * 2.2 + 0.25 * sin(t), pzLin * 2.0), 48.0) - 0.5) * 0.07;
    return -0.34 + swash + shoreFade * sAmp * (0.165 * crestA + 0.09 * crestB + chop);
}


// Heights are periodic along the shore. The axes here are beach space.
vec4 draw(vec2 pixel) {
    vec2 p = (pixel-vec2(0.5))/16.0-vec2(9.0,0.0);
    float t = 6.28318530718*fract(time);
    return vec4(surfHeight(p,0.0,t),beachHeight(p,0.0),0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

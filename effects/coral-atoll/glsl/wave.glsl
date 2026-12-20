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
uniform float sunbeams;
uniform float caustics;
uniform float coral;
uniform float clarity;
uniform float surface;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float wrapMod(float x, float m) { return x-m*floor(x/m); }
float bell(float x) { return exp(-x*x); }
float phase() { return 6.28318530718*fract(time); }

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

// Curved caustic folds drift across the sand and feed the upper interface.
vec4 draw(vec2 pixel) {
    vec2 p = (pixel-vec2(1.0))/64.0;
    float t = phase();
    float swell = 0.77+0.54*surface;
    float ax = p.x*5.181+2.792527*p.y+1.115*sin(1.3962634*p.y-t+p.x);
    float bx = p.y*6.2831853-2.27*p.x+0.83*sin(p.x*4.3+0.698132*p.y+t);
    float a = sin(ax+0.92*cos(bx+t)-t)+0.46*sin(1.711*p.x-9.773844*p.y-t);
    float b = sin(bx+0.81*cos(ax-2.0*t)+t)+0.39*cos(p.x*7.54+4.886922*p.y+2.0*t);
    vec2 dim = vec2(cos(phase()),sin(phase()));
    float detail = fbm3Z(p*3.0+dim*1.79,27.0)-0.42;
    float sparkle = noise2Z(22.0*p+dim*5.0,198.0);
    float x = bell((a+b*0.51+detail*0.47-0.64)*8.2);
    float y = bell((b-a*0.53+detail*0.55-0.26)*10.3);
    float caustic = (x+y)*(0.75+detail)+0.27*bell((b+a*0.42-0.77)*7.8);
    return vec4(caustic,swell*(a*0.18+0.59*detail),swell*(b*0.14+0.58*detail+sparkle*0.13),sparkle);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

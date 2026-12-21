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
uniform float eruption;
uniform float wind;
uniform float charge;
uniform float river;
uniform float shimmer;
uniform float embers;
uniform highp sampler2D sceneTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 p) {
    vec2 q = p;
    float a = 0.52;
    float h = 0.0;
    for (int i = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2(3.75);
        a *= 0.5;
    }
    return h;
}

float sat(float a) {
    return clamp(a,0.0,1.0);
}

float sq(float x) {
    return x*x;
}

vec2 unit(float a) {
    return vec2(cos(a),sin(a));
}

vec2 spin(vec2 p, float a) {
    vec2 cs = unit(a);
    return vec2(dot(vec2(cs.x,-cs.y),p),dot(cs.yx,p));
}

float ink(float d, float aa) {
    return 1.0-smoothstep(-aa,aa,d);
}

float glow(float r, float s) {
    return 1.0/(1.0+sq(r/s));
}

float scaleView() {
    return max(1.0/resolution.y,1.12/resolution.x);
}

vec2 view(vec2 pixel) {
    return (pixel-0.5*resolution)*scaleView();
}

vec3 film(vec3 c) {
    vec3 x = max(c,vec3(0.0));
    vec3 mapped = x*(x*2.51+vec3(0.03))/(x*(2.43*x+vec3(0.59))+vec3(0.14));
    return sqrt(clamp(mapped,vec3(0.0),vec3(1.0)));
}

vec2 summit(vec2 pixel) {
    return view(pixel)/(0.85+0.34*approach)+vec2(0.279*(travel-0.5),0.091*(altitude-0.5)+0.076);
}
float blast(float t) {
    return 0.31+0.39*eruption+0.45*sq(sq(0.5+0.5*cos(3.0*t-0.24)));
}

vec4 draw(vec2 pixel) {
    vec2 p = summit(pixel);
    float t = 6.2831853*fract(time);
    vec3 c = texelFetch(sceneTex,ivec2(pixel),0).rgb;

    for (int j = 0; j<8; j++) {
        float k = float(j);
        float s = 3.1+1.87*k;
        vec2 q = spin(p,-0.45+wind)*s+vec2(0.34*k*travel,-fract(time)*(3.0+floor(k/4.0)*3.0))+0.43*unit(t*2.0+k);
        vec2 id = floor(q);
        float r = hashCell(vec2(id.x+31.0*k,3.0*fract(id.y/3.0)+0.15));
        vec2 d = fract(q)-vec2(0.5+0.21*sin(83.0*r),0.43+0.24*cos(55.0*r));
        float a = 0.003+0.016*sq(1.0-k/8.0);
        float wobble = 0.033*sin(t*(3.0+k)+r*64.0);
        d.x += wobble;
        float spinRate = 4.0+floor(r*8.0);
        vec2 fleck = spin(d,t*spinRate+71.0*r);
        float core = length(fleck*vec2(1.49,0.69));
        float bright = (0.72*glow(core,a*0.7)+0.39*glow(length(d),1.77*a))*ink(length(d)-0.17,0.051);
        if (k<2.0) {
            float chip = ink(core-a*(0.51+0.14*sin(8.0*t+r)),0.64*a);
            c *= 1.0-chip*(0.35+0.48*r);
            bright += 0.48*glow(core-a,0.29*a);
        }
        c += vec3(1.27,0.149,0.008)*embers*sq(sq(r))*bright*(0.51+0.48*sin(4.0*t+51.0*r));
    }
    return vec4(film(c*1.21),1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

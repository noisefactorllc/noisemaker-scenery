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
uniform float revolve;
uniform float tide;
uniform float basalt;
uniform float rain;
uniform float patina;
uniform float ember;
uniform float storm;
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

float sq(float a) { return a*a; }
// The tide scours the lower joints more deeply than the exposed crowns.
vec4 draw(vec2 pixel) {
    vec2 p = pixel/768.0*vec2(14.0,15.0)-vec2(7.0,1.0);
    float crust = fbm(p*3.31);
    float grit = noise2(p*57.0);
    vec2 warp = vec2(crust-0.5,noise2(p*3.71)-0.5);
    float scale = 0.67+0.39*smoothstep(3.0,7.11,p.y);
    vec2 q = vec2(1.13*p.x+0.217*p.y,1.39*p.y-0.317*p.x)*scale+warp*0.119;
    q += 0.091*vec2(sin(2.37*p.y+1.73*p.x),sin(1.73*p.x));
    vec2 id = floor(q);
    float best = 100.0;
    float second = 100.0;
    vec2 key = vec2(0.0);
    for (int i = 0; i<9; i++) {
        vec2 cell = id+vec2(float(i%3),float(i/3))-vec2(1.0);
        vec2 h = vec2(hashCell(cell),hashCell(cell+vec2(3.0,127.0)));
        vec2 delta = q-cell-vec2(0.251)-h*0.497;
        float d = dot(delta,delta);
        second = min(second,max(best,d));
        if (d<best) { best = d; key = cell; }
    }
    float a = hashCell(key+vec2(23.0,19.0));
    float b = hashCell(key+vec2(117.0,31.0));
    float rim = sqrt(second)-sqrt(best);
    float crack = 1.0-smoothstep(0.019,0.097,rim);
    float edge = 1.0-smoothstep(0.011,0.27,rim);
    float beach = 0.041+0.191*a+0.031*basalt-0.071*smoothstep(0.53,0.93,b);
    float inlet = 1.0-smoothstep(0.649,0.917,abs(p.x-0.551-0.179*p.y-0.137*sin(2.37*p.y)+0.071*warp.x));
    float shelf = beach+0.017*(crust-0.5)-0.019*edge-0.091*crack;
    shelf += 0.003*grit-0.317*inlet-0.021*sq(sin(3.119*p.y));
    shelf -= smoothstep(7.31,12.31,p.y)*0.511+smoothstep(3.91,5.71,-p.x)*0.41;
    return vec4(shelf,crust,b,edge);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

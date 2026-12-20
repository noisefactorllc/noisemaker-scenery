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
uniform float spread;
uniform float wind;
uniform float veil;
uniform float resin;
uniform float sunset;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float plateau(vec2 p) {
    float z = p.y;
    float edge = 4.06+0.69*sin(p.y*0.571)+0.91*sin(p.y*0.24+0.6);
    return 0.041-0.057*p.x+0.086*sin(p.x*0.76+z*0.81)+0.069*cos(z*0.49)-3.91*smoothstep(edge,edge+1.3,p.x);
}
float karst(vec2 p) {
    float x = p.x-0.19-0.071*p.y-0.41*sin(p.y*0.69+0.73);
    float bank = smoothstep(0.26,1.21,abs(x));
    float small = noise2(p*11.0);
    float rock = noise2(p*vec2(1.56,1.11)+vec2(0.116*small));
    float shelf = noise2(p*3.67);
    float crack = smoothstep(0.12,0.36,abs(rock-0.42));
    float fall = smoothstep(0.0,7.4,max(-p.x-16.3,p.y-26.3));
    return plateau(p)-7.11*fall+0.019*small+0.081*shelf+bank*(0.093*rock+0.27*crack+0.061*small+0.089*shelf)*smoothstep(0.51,1.91,distance(p,vec2(-2.86,7.53)));
}

vec4 draw(vec2 px) {
    vec2 p = (px-vec2(699.0,124.0))*0.028;
    p.x += 1.37*min(p.x+10.0,0.0);
    p.y += 2.41*max(p.y-18.0,0.0);
    float h = karst(p);
    return vec4(h,0.0,0.0,0.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float umbra;
uniform float storm;
uniform float corona;
uniform float current;
uniform float flux;
uniform float lift;
uniform float mercury;
uniform float roughness;
uniform float dustfall;
uniform float focus;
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



// A meander whose wavelength increases down-valley.
float bend(float z) {
    float arm = 1.5-0.68*exp(-sq((z-3.67)*1.35))+0.31*sin(3.05*z);
    float curve = 2.08*cos(0.824*z+1.842)+0.949*cos(0.375*z-0.412);
    return mix(arm,curve,smoothstep(4.39,8.86,z));
}

vec2 channel(vec2 p) {
    float width = 0.816+0.16*cos(1.427*p.y)+0.12*sin(p.y*0.43)+0.008*p.y;
    return vec2(p.x-bend(p.y),width);
}
// Perspective-spaced terrain. The stream and dry banks share one surface,
// including the travelling magnetic pressure wave down the center.
vec4 draw(vec2 pixel) {
    float z = 2.5*exp(0.00561*pixel.y)-4.0;
    float x = (pixel.x-384.0)*(0.016+0.0041*z);
    vec2 p = vec2(x,z);
    float t = 6.28318530718*fract(time);
    vec2 c = channel(p);
    float foot = fbm(p*0.514);
    float chips = noise2(p*8.375);
    float grit = noise2(p*23.24);
    float ridge = abs(c.x)-c.y+(chips-0.44)*0.073+(foot-0.5)*0.471;
    float k = smoothstep(-0.018,0.231,ridge);
    float hummock = 0.067+0.076*sin(x*1.09+0.91*z)+0.56*(foot-0.39);
    float debris = 0.042*chips+0.053*sq(grit)+0.063*noise2(p*4.14);
    float gravel = max(0.037,hummock*smoothstep(0.0,1.69,ridge))+debris;
    gravel += 0.19*sq(noise2(p*2.01))*smoothstep(0.14,0.69,ridge);
    float wave = sin(1.99*z+0.94*c.x-2.0*t);
    float wavelet = sin(5.83*z-3.3*c.x+3.0*t);
    float surface = 0.15+(0.033+0.094*flux)*sq(0.5+0.5*wave)+0.022*wavelet;
    surface += 0.048*sq(c.x/max(0.55,c.y))*exp(-sq(ridge*2.8));
    float level = mix(surface,gravel,k);
    return vec4(level,ridge,c.x,foot);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

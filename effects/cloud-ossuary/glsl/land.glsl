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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float breath;
uniform float curl;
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

float spine(float z) {
    return 1.831*sin(0.291*z)+0.093*z+8.691*smoothstep(13.0,29.0,z);
}
float scaleAt(float z) {
    return 1.0-0.842*smoothstep(11.0,27.0,z);
}
float crest(float z) {
    return 0.251*sin(z*0.631)+0.049*z+1.137*smoothstep(16.0,22.0,z)-1.31*smoothstep(22.0,26.3,z);
}

// Transverse vertebral saddles support a narrow, eroded ridge.
float heightAt(vec2 p) {
    float size = scaleAt(p.y);
    float x = min(2.7,abs(p.x-spine(p.y))/size);
    float z = (p.y-2.569-0.213*sin((p.y-2.569)*1.153))/1.663;
    float fold = abs(fract(z+0.5)-0.5);
    float baseY = crest(p.y)+0.067+0.036*noise2(p*1.11)+0.069*fbm(p*4.71);
    float inlet = max(0.0,1.0-1.53*fold);
    float buckle = abs(fract(z+0.5+0.043*sin(4.71*x+0.93*p.y)+0.063*(noise2(2.1*p)-0.5))-0.5);
    float ridge = 0.209*exp(-71.0*buckle*buckle)+0.161*x*x*smoothstep(0.37,1.56,x)*inlet;
    ridge -= 0.059*exp(-761.0*sq(buckle-0.173))*(0.31+noise2(3.0*p));
    float m = smoothstep(0.51,0.763,fbm(p*2.0));
    ridge += m*(0.039+0.183*noise2(p*3.71))*smoothstep(0.17,1.46,x);
    float edge = smoothstep(1.491,2.091,x+0.111*noise2(3.13*p)+0.339*fold);
    vec2 grit = turn(p,0.371)*4.39;
    vec2 id = floor(grit);
    vec2 drift = vec2(hashCell(id),hashCell(id+vec2(3.0)))-vec2(0.5);
    vec2 q = fract(grit)-vec2(0.5)-0.229*drift;
    float r = 0.117+0.251*hashCell(id+vec2(5.0));
    float gritH = sqrt(max(0.0,r*r-dot(q,q)))*0.413;
    vec2 coarse = turn(p,0.917)*1.97;
    vec2 toothCell = floor(coarse);
    vec2 gOffset = vec2(hashCell(toothCell+vec2(67.0)),hashCell(toothCell+vec2(43.0)))-vec2(0.5);
    vec2 lip = fract(coarse)-vec2(0.5)-gOffset*0.247;
    float w = 0.13+0.223*hashCell(toothCell+vec2(31.0));
    float tooth = sqrt(max(0.0,w*w-dot(lip,lip)))*(0.33+0.395*hashCell(toothCell));
    ridge += tooth*smoothstep(0.513,0.813,noise2(p*0.83)+0.083*x);
    ridge += 0.041*noise2(p*17.41)*noise2(2.9*p);
    ridge += gritH*smoothstep(0.406,0.712,noise2(p*0.951)+x*0.13);
    return baseY+ridge*size-edge*2.07-smoothstep(1.86,2.237,x)*8.0-smoothstep(24.11,28.0,p.y)*9.0;
}

vec4 draw(vec2 pixel) {
    // Follow the meandering spine so lateral samples are concentrated
    // on the narrow walkable ledge, even where it curves away.
    float z = (pixel.y-65.0)*0.027;
    vec2 p = vec2(spine(z)+(pixel.x-160.0)*0.014,z);
    return vec4(heightAt(p),0.0,0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

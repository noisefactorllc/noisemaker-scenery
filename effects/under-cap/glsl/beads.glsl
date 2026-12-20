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
uniform float filaments;
uniform float fluting;
uniform float spread;
uniform float undulation;
uniform float transmission;
uniform float dew;
uniform float veil;
uniform float focus;
uniform float aperture;
uniform float drift;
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

float phase() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }

float curl(float a, float t) {
    return 0.127*sin(5.0*a+0.331*sin(t))+0.091*cos(8.0*a-0.471)+0.061*cos(13.0*a+0.31*sin(2.0*t))+0.043*sin(21.0*a);
}
float border(float a) {
    return 2.24+0.171*sin(3.0*a-0.971)+0.089*cos(7.0*a-1.31)+0.071*sin(13.0*a+1.0);
}
float azimuth(vec2 v) { return atan(v.y,v.x+0.0000001); }

vec4 cluster(int i) {
    if (i == 0) { return vec4(1.391,0.0,4.071,1.0); }
    if (i == 1) { return vec4(-4.391,0.361,7.81,0.721); }
    if (i == 2) { return vec4(-3.117,0.071,9.711,0.61); }
    if (i == 3) { return vec4(-1.61,0.0,13.761,0.391); }
    if (i == 4) { return vec4(1.91,0.0,16.671,0.741); }
    return vec4(5.171,0.0,9.11,0.631);
}
vec3 curved(vec3 p, float id, float t) {
    float u = smoothstep(0.0,3.31,p.y);
    float s = 1.0-2.0*step(0.5,id);
    float lean = u*(0.27*s+0.139*sin(t+id)+0.139*sin(2.117*p.y+id));
    return vec3(p.x+lean,p.y,p.z-0.111*u*sin(t+id));
}

vec4 draw(vec2 pixel) {
    float t = phase();
    float idx = floor(pixel.x);
    float id = floor(idx/56.0);
    float u = idx-56.0*id;
    vec4 seed = cluster(int(id));
    float rand = hashCell(vec2(idx,17.0));
    float size = 0.013+0.073*sq(rand);
    float a = 6.28318530718*(u+0.53*hashCell(vec2(idx,8.0)))/56.0;
    float phi = a-2.13*id;
    float r = border(a)*(0.851+0.257*spread)-0.027+0.191*size;
    float y = 2.891+curl(a,t)*(0.47+0.81*undulation)+0.137*cos(a+1.13)-0.41*size;
    if (id > 0.5) {
        id = 0.0;
        seed = cluster(0);
        phi = -0.071-3.117*(u+rand)/56.0;
        y = 0.419+1.111*hashCell(vec2(idx,14.0));
        size *= 0.571;
        r = 0.421+0.083*sq(sat(1.0-y))+0.019*sin(6.0*phi+2.0*y)+size*0.41;
    }
    vec3 pos = vec3(r*cos(phi),y,r*sin(phi));
    vec3 rest = 2.0*pos-curved(pos,id,t);
    return vec4(seed.xyz+seed.w*rest,seed.w*size*(0.47+0.631*dew));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

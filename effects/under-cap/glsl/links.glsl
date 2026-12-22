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
uniform highp sampler2D bedTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sq(float a) { return a*a; }

float phase() { return 6.28318530718*fract(time); }

vec4 humus(vec2 p) {
    vec2 pixel = clamp(vec2(p.x/0.0167+447.5,(p.y+1.07)/0.0247-0.5),vec2(0.0),vec2(894.99,718.99));
    ivec2 i = ivec2(floor(pixel));
    vec2 w = fract(pixel);
    vec4 a = mix(texelFetch(bedTex,i,0),texelFetch(bedTex,i+ivec2(1,0),0),w.x);
    vec4 b = mix(texelFetch(bedTex,i+ivec2(0,1),0),texelFetch(bedTex,i+ivec2(1,1),0),w.x);
    return mix(a,b,w.y);
}
float runnel(float z) {
    return -0.67+0.331*sin(z*1.471-2.311)+0.159*cos(z*3.319+0.197)+0.151*sin(z*0.473);
}
float brook(vec2 p) {
    float side = abs(p.x-runnel(p.y));
    return side-0.093-0.077*sin(3.137*p.y)-0.091*cos(1.731*p.y);
}
vec4 cluster(int i) {
    if (i == 0) { return vec4(1.591,0.0,4.371,1.0); }
    if (i == 1) { return vec4(-4.871,0.417,8.511,0.751); }
    if (i == 2) { return vec4(-2.771,0.131,9.971,0.651); }
    if (i == 3) { return vec4(-1.61,0.0,13.761,0.391); }
    if (i == 4) { return vec4(1.91,0.0,16.671,0.681); }
    return vec4(5.131,0.0,11.11,0.561);
}
vec3 curved(vec3 p, float id, float t) {
    float u = smoothstep(0.0,2.53,p.y);
    float s = 1.0-2.0*step(0.5,id);
    float lean = u*(0.039*s+0.107*sin(t+id)+0.173*sin(2.117*p.y+id));
    lean += step(0.5,id)*0.417*sin(1.831*id)*u;
    return vec3(p.x+lean,p.y,p.z-0.111*u*sin(t+id));
}
// Resolve the roots against the displaced bed once. The first rows
// carry the two ends of the silk spans.
vec4 draw(vec2 pixel) {
    float t = phase();
    float id = floor(pixel.x);
    if (pixel.y<2.0) {
        float seed = hashCell(vec2(id,21.0));
        float rand = hashCell(vec2(id,5.0));
        float h = 1.117+0.991*rand;
        float phi = -3.11+1.211*seed;
        vec3 point = cluster(0).xyz+vec3(0.397*cos(phi),h,0.397*sin(phi));
        vec3 d = point-cluster(0).xyz;
        vec3 anchor = point+d-curved(d,0.0,t);
        vec2 foot = vec2(-0.731+1.331*hashCell(vec2(id,71.0)),2.471+1.371*seed+0.197*rand);
        vec3 stalk = vec3(foot.x,max(0.109,humus(foot).x)-0.041,foot.y);
        vec3 axis = anchor-stalk;
        if (pixel.y<1.0) { return vec4(stalk,seed); }
        return vec4(axis,0.067+0.341*seed+0.017*sin(2.0*t+17.71*seed));
    }
    float row = floor(pixel.y)-2.0;
    float cell = id-32.0;
    float z = 1.531+row*0.291;
    float spacing = 0.361+0.037*sin(row*13.0);
    float h = hashCell(vec2(cell,row));
    float b = hashCell(vec2(row,cell+17.0));
    float x = spacing*(cell+0.413+0.171*b);
    float base = humus(vec2(x,z)).x-0.051;
    float bank = smoothstep(-0.019,0.33,brook(vec2(x,z)));
    float growth = (0.121+0.337*sq(h))*bank;
    return vec4(x,base,growth,b);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

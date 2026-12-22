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
uniform float ochre;
uniform float torch;
uniform float karst;
uniform float skylight;
uniform float embers;
uniform float pools;
uniform highp sampler2D worldTex;
in vec2 v_texCoord;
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

float cycle() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = cycle();
    return vec3(-0.323+0.619*(approach-0.5)+0.181*sin(t*2.0),0.989+0.431*altitude+0.031*cos(t*5.0),12.0*fract(travel));
}
vec3 viewRay(vec2 uv) {
    float portrait = 1.0-smoothstep(0.63,1.317,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.23);
    p = turn(p,0.019*cos(cycle()));
    vec2 yz = turn(vec2(p.y,0.953-0.31*portrait),-0.089-0.037*sin(cycle()*2.0));
    vec2 xz = turn(vec2(p.x,yz.y),-0.637-0.031*cos(cycle())-0.157*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 expose(vec3 c) {
    vec3 light = max(c,vec3(0.0));
    float peak = max(light.r,max(light.g,light.b));
    float y = dot(light,vec3(0.24,0.68,0.08));
    float hot = smoothstep(1.2,6.0,y);
    vec3 x = mix(light,vec3(y),0.26*hot);
    vec3 film = x*(x+vec3(0.046))/(x*(x+vec3(0.25))+vec3(0.32));
    vec3 colorGain = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}

// Track sparks in the same periodic corridor as the mural.
vec3 cinders(vec3 ray, float zMax) {
    if (ray.z<0.071) { return vec3(0.0); }
    vec3 eye = camera();
    vec3 total = vec3(0.0);
    float t = cycle();
    for (int j = 0; j < 8; j++) {
        float z = 1.5*float(j)+0.73;
        float d = (12.0*fract((z-eye.z)/12.0))/ray.z;
        if (d<0.19 || d>min(zMax,9.731)) { continue; }
        vec2 p = eye.xy+ray.xy*d;
        if (p.x<0.217) { continue; }
        float band = float(j);
        vec2 m = (p-vec2(0.23*sin(3.0*t+band),0.19*cos(t+band)))/0.391;
        vec2 i = floor(m)+vec2(0.0,band*37.0);
        float seed = hashCell(i);
        vec2 q = fract(m)-vec2(0.5)-0.617*(vec2(seed,hashCell(i+vec2(1.0,37.0)))-vec2(0.5));
        q += 0.079*vec2(sin(2.0*t+seed*137.0),cos(3.0*t+seed*23.0));
        float radius = (0.0013+0.0041*seed+0.00071*d+0.0021*abs(d-3.7))/0.391;
        float r = dot(q,q)/sq(radius);
        float light = sq(sq(sat(0.47+0.53*sin(seed*87.0+t*4.0))));
        float fade = smoothstep(0.19,1.17,d)*(1.0-smoothstep(5.37,9.61,d))*smoothstep(0.0,0.17,zMax-d);
        vec3 c = mix(vec3(1.37,0.471,0.091),vec3(0.839,0.361,0.131),smoothstep(2.3,5.37,d));
        total += c*fade*smoothstep(0.217,1.237,p.x)*light*(exp(-r)+0.035*exp(-0.137*r));
    }
    return total*embers;
}

vec4 draw(vec2 uv) {
    ivec2 pos = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 scene = texelFetch(worldTex,pos,0);
    float grit = hashCell(floor(uv*resolution))-0.5;
    return vec4(clamp(expose(scene.rgb+cinders(viewRay(uv),abs(scene.a)))+vec3(0.013*grit),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

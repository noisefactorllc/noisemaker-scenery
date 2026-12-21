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
uniform float weathering;
uniform float rain;
uniform float focus;
uniform float lamps;
uniform highp sampler2D worldTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}



vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

vec3 expose(vec3 c) {
    vec3 light = max(c,vec3(0.0));
    float peak = max(light.r,max(light.g,light.b));
    float y = dot(light,vec3(0.24,0.68,0.08));
    float hot = smoothstep(1.2,6.0,y);
    vec3 x = mix(light,vec3(y),0.26*hot);
    vec3 film = x*(x+vec3(0.046))/(x*(x+vec3(0.25))+vec3(0.32));
    vec3 colorGain = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    vec3 displayColor = sqrt(mix(film,colorGain,0.22-0.17*hot));
    float top = max(max(displayColor.r,displayColor.g),displayColor.b);
    float bright = max(0.0,top-0.761);
    return displayColor*((0.761+bright/(1.0+3.51*bright))/max(0.761,top));
}

float cycle() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = cycle();
    return vec3(0.351+0.537*(travel-0.5),0.871+0.319*(altitude-0.5)+0.027*sin(4.0*t),2.117*(approach-0.5)+0.231*sin(2.0*t));
}
vec3 viewRay(vec2 uv) {
    float t = cycle();
    float portrait = 1.0-smoothstep(0.67,1.511,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.29);
    vec2 yz = turn(vec2(film.y,0.979-0.213*portrait),-0.173+0.013*cos(t));
    vec2 xz = turn(vec2(film.x,yz.y),0.051+0.027*sin(t+0.13));
    return normalize(vec3(xz.x,yz.x,max(0.001,xz.y)));
}
// The inboard ends of the shores and the shell use this same quadratic section.
float spacing(float i) { return 7.117+4.611*i; }
vec3 lamp(float i) { return vec3(-3.611,4.731,spacing(i*2.0)+0.411); }
vec3 sodium() { return vec3(1.0,0.363,0.101)*(0.137+1.61*lamps); }

vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 c = vec3(0.0);
    for (int j = 0; j<9; j++) {
        float k = float(j);
        float z = 2.117+0.731*k+0.271*k*k;
        float d = (z-eye.z)/max(0.01,ray.z);
        if (d>depth || d<0.1) { continue; }
        vec3 p = eye+ray*d;
        float slant = 0.111+0.03*sin(t*2.0+k*0.171);
        vec2 st = vec2((p.x-slant*p.y)*7.117,p.y*1.713+fract(time)*96.0)+vec2(3.711*k);
        vec2 coord = floor(st);
        float id = hashCell(vec2(coord.x,coord.y-96.0*floor(coord.y/96.0)));
        vec2 q = fract(st)-vec2(0.5);
        q.x -= 0.339*sin(id*47.113);
        float blur = 0.013*abs(d-1.71-9.311*focus);
        float radius = 0.027+blur;
        float a = bell(q.x/radius)*bell(q.y/(0.091+0.111*id));
        float local = bell(length(p-lamp(0.0))*0.297);
        float brightness = a*smoothstep(0.591,0.961,id)*smoothstep(0.0,0.31,depth-d);
        c += brightness*(vec3(0.071,0.103,0.179)+1.49*local*sodium())*(0.021/radius);
    }
    return c*rain;
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    vec3 radiance = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

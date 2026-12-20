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
uniform float neon;
uniform float windows;
uniform float vapor;
uniform float traffic;
uniform float rain;
uniform float focus;
uniform highp sampler2D worldTex;
in vec2 v_texCoord;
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

float tau() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    return vec3(1.77*(travel-0.5)+0.143*sin(2.0*t),1.921+1.064*altitude+0.079*sin(t),1.217*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.63,1.57,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.271);
    p = turn(p,0.021*sin(t)+0.011*sin(3.0*t));
    vec2 yz = turn(vec2(p.y,1.018-0.249*tall),0.121+0.118*altitude+0.013*sin(2.0*t));
    vec2 xz = turn(vec2(p.x,yz.y),-0.063*(travel-0.5)+0.039*sin(t)+0.113*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 scatter(vec3 eye, vec3 d, float depth, float t) {
    vec3 rainColor = vec3(0.0);
    for (int i = 0; i < 6; i++) {
        float k = float(i);
        float z = 1.411+k*(0.949+0.23*k);
        float dist = (z-eye.z)/d.z;
        if (dist >= depth) { continue; }
        vec2 p = eye.xy+d.xy*dist;
        float x = p.x-0.167*p.y;
        vec2 q = vec2(x*13.16,p.y*1.713)+vec2(43.01*k,fract(time)*31.0);
        vec2 cell = floor(q);
        cell.y = floor(31.0*fract(cell.y/31.0)+0.01);
        float id = hashCell(cell);
        float dx = fract(q.x)-0.157-0.685*id;
        float len = fract(q.y)-0.491;
        float width = 0.011+0.0061*dist+focus*0.023;
        float streak = bell(dx/width)*bell(len*6.817)*sq(id);
        float fade = smoothstep(0.0,0.271,depth-dist);
        vec3 tint = mix(vec3(0.213,0.47,0.736),vec3(1.371,0.083,0.419),smoothstep(0.231,0.73,-d.x));
        rainColor += tint*streak*fade*(0.261+0.12*cos(4.0*t+k));
    }
    return rainColor*rain;
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    vec3 radiance = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    ivec2 extent = ivec2(textureSize(worldTex,0))-ivec2(1);
    vec2 centered = uv-vec2(0.5);
    float dispersion = 1.846*dot(centered,centered)*resolution.y/720.0;
    ivec2 delta = ivec2(round(3.0*dispersion*centered));
    vec3 a = texelFetch(worldTex,clamp(pixel+delta,ivec2(0),extent),0).rgb;
    vec3 b = texelFetch(worldTex,clamp(pixel-delta,ivec2(0),extent),0).rgb;
    radiance += vec3(a.r-sampleColor.r,0.0,b.b-sampleColor.b)*0.287;
    vec3 flare = vec3(0.0);
    vec3 streak = vec3(0.0);
    for (int i = 0; i < 12; i++) {
        float j = float(i);
        float angle = j*2.39996;
        float size = (1.0+0.55*j)*resolution.y/720.0;
        vec2 offset = vec2(cos(angle),sin(angle));
        ivec2 tap = pixel+ivec2(round(offset*size));
        vec3 light = texelFetch(worldTex,clamp(tap,ivec2(0),extent),0).rgb;
        float lum = max(light.r,max(light.g,light.b));
        flare += light*smoothstep(0.71,1.79,lum)/(1.0+0.37*j);
        ivec2 axis = pixel+ivec2(int((j-5.5)*4.01),0);
        vec3 spark = texelFetch(worldTex,clamp(axis,ivec2(0),extent),0).rgb;
        streak += spark*smoothstep(2.0,6.0,max(spark.r,spark.b))/(1.0+abs(j-5.5));
    }
    radiance += flare*0.054+streak*vec3(0.026,0.042,0.071);
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

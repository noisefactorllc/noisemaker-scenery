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
uniform float wind;
uniform float ember;
uniform highp sampler2D worldTex;
in vec2 v_texCoord;
out vec4 fragColor;

vec4 worldLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(worldTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(worldTex,a,0),texelFetch(worldTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(worldTex,a+ivec2(0,1),0),texelFetch(worldTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}


float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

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
    vec3 rgb = sqrt(mix(film,colorGain,0.22-0.17*hot));
    vec3 bright = max(vec3(0.0),rgb-vec3(0.871));
    return min(rgb,vec3(0.871))+bright/(vec3(1.0)+bright*3.81);
}

vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(0.823*(travel-0.5)+0.127*sin(phase),0.933+0.274*altitude+0.21*sq(approach),1.071*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.029*wind*sin(2.0*phase+0.64));
    vec2 yz = turn(vec2(film.y,0.946),0.046+0.061*approach);
    vec2 xz = turn(vec2(film.x,yz.y),0.087*sin(phase+0.48));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 7; k++) {
        float z = float(k)*2.45+1.5;
        float dist = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        float span = 0.56+0.04*z;
        vec2 flow = (p-(vec2(1.3*sin(t+z),0.56*cos(t*2.0+z))))/span+vec2(z*17.0);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id,hashCell(cell+vec2(3.0,27.0)));
        vec2 delta = fract(flow)-vec2(0.5)-(shift-vec2(0.5))*0.65;
        delta += vec2(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        float blur = 0.0024*abs(dist-6.0*focus-1.2);
        float rad = (0.0027+0.004*id+blur+dist*0.00074)/span;
        float r = dot(delta,delta)/sq(rad);
        float shine = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3(3.4,0.21333,0.02667)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*motes*0.34;
}


// Gather a disk of confusion from reciprocal depth. Keep the distant
// ridge readable and allow closer grains to spread over its silhouette.
float aperture(float z) {
    float focal = 0.483+0.671*focus;
    float frontBlur = 7.31*max(0.0,1.0/max(0.19,z)-1.0/focal);
    float rearBlur = 0.91*max(0.0,1.0/focal-1.0/max(0.19,z));
    return clamp(frontBlur+rearBlur-0.26,0.0,5.39)*resolution.y/720.0;
}
vec3 defocus(ivec2 center, vec3 color, float z, ivec2 hi) {
    float coc = aperture(z);
    if (coc<0.48) { return color; }
    vec3 sum = color;
    float weights = 1.0;
    for (int i = 0; i<12; i++) {
        float f = float(i);
        float a = f*2.399963;
        float radius = sqrt((f+0.39)/12.0)*max(1.31,coc);
        ivec2 offset = ivec2(round(vec2(cos(a),sin(a))*radius));
        vec4 tap = texelFetch(worldTex,clamp(center+offset,ivec2(0),hi),0);
        float blur = aperture(tap.w);
        float span = mix(blur,coc,smoothstep(-0.019,0.016,tap.w-z));
        float w = smoothstep(-0.62,0.54,span-radius);
        w *= 1.0+0.091*min(5.0,tap.r);
        sum += tap.rgb*w;
        weights += w;
    }
    return mix(color,sum/weights,smoothstep(0.48,0.93,coc));
}
vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    ivec2 bounds = ivec2(textureSize(worldTex,0))-ivec2(1);
    vec3 recovered = defocus(pixel,worldLinear(uv).rgb,sampleColor.a,bounds);
    vec3 radiance = recovered+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    vec3 halo = vec3(0.0);
    ivec2 hi = ivec2(textureSize(worldTex,0))-ivec2(1);
    for (int i = 0; i < 8; i++) {
        float a = float(i)*2.39996;
        vec2 delta = vec2(cos(a),sin(a))*(0.96+0.14*float(i*i))*resolution.y/720.0;
        vec3 spill = texelFetch(worldTex,clamp(pixel+ivec2(round(delta)),ivec2(0),hi),0).rgb;
        halo += max(spill-vec3(0.329),vec3(0.0));
    }
    radiance += halo*0.079;
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

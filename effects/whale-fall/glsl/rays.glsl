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
uniform float erosion;
uniform float vents;
uniform float current;
uniform float plumes;
uniform float sunlight;
uniform float focus;
uniform float snow;
uniform highp sampler2D fluxTex;
in vec2 v_texCoord;
out vec4 fragColor;

vec4 fluxLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(fluxTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(fluxTex,a,0),texelFetch(fluxTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(fluxTex,a+ivec2(0,1),0),texelFetch(fluxTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}


float sat(float a) { return clamp(a,0.0,1.0); }

vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float bell(float x) { return exp(-x*x); }
float tau() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = tau();
    float z = 3.091*approach-0.49;
    float x = 0.964*(travel-0.29)+0.137*sin(2.0*t)-0.101*z;
    return vec3(x,0.931+0.672*altitude+0.057*sin(3.0*t),z);
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.57,1.45,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.19);
    p = turn(p,0.049*sin(t)-0.021*cos(2.0*t));
    vec2 yz = turn(vec2(p.y,0.938-0.194*tall),0.118+0.058*altitude-0.051*sin(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.011+0.103*approach-0.069*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// A single direction in air defines both Snell's window and the
// underwater beam axis. The horizontal wave train repeats in world space.
vec3 airSun() { return normalize(vec3(0.142,0.747,1.0)); }
vec3 subSun() { return -refract(-airSun(),vec3(0.0,1.0,0.0),0.75); }
vec2 slopeSun() { return subSun().xz/subSun().y; }

float causticAt(vec2 p, float depth) {
    vec2 uv = (fract(p/vec2(6.0,9.0))*vec2(240.0,360.0)+vec2(1.0))/vec2(242.0,362.0);
    vec2 flux = fluxLinear(uv).xy;
    return mix(flux.x,flux.y,smoothstep(1.29,3.227,depth));
}

// Integrate each shaft into overlapping distance intervals. Keep sharp
// silhouettes for nearby bones by weighting those intervals at the hit.
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    if (ray.y< -0.248) { return vec4(0.0); }
    vec2 origin = (eye.xz+(9.504-eye.y)*slopeSun())/2.75;
    vec2 slope = (ray.xz-ray.y*slopeSun())/2.75;
    vec4 sum = vec4(0.0);
    for (int j = 0; j<18; j++) {
        float z = 3.18+0.321*float(j);
        float d = (z-origin.y)/max(0.0001,slope.y);
        if (d>33.0) { break; }
        if (d<=0.0) { continue; }
        vec2 q = origin+d*slope;
        float h = (9.504-eye.y-d*ray.y)/2.75;
        float pool = bell(1.061*(q.x-0.533))*bell(0.403*(q.y-6.31));
        float flux = causticAt(q,2.56);
        float veil = smoothstep(0.494,3.52,flux);
        float fog = smoothstep(1.58,7.58,d)*smoothstep(-0.097,0.241,h)*exp(-0.057*d-1.14*abs(h));
        vec3 v = smoothstep(vec3(4.0,8.0,15.0),vec3(7.0,13.0,22.0),vec3(d));
        sum += vec4(1.0-v.x,v.x-v.y,v.y-v.z,v.z)*pool*(0.151+veil)*fog*(1.0-smoothstep(27.0,33.0,d));
    }
    float hg = pow(sat(dot(ray,subSun())),3.0);
    return sum*(0.269+sunlight)*(0.391+hg)*smoothstep(-0.248,0.017,ray.y);
}

void main() { fragColor = draw(v_texCoord); }

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float steam;
uniform float minerals;
uniform float turquoise;
uniform float sunlight;
uniform float warmth;
uniform highp sampler2D landTex;
uniform highp sampler2D mistTex;
in vec2 v_texCoord;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float TIER_SCALE = 3.08;
float wrapMod(float x, float m) { return x-m*floor(x/m); }
float hash21(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),
               mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0)),f.x),f.y);
}

float sat(float x) { return clamp(x,0.0,1.0); }
float sq(float x) { return x*x; }
float bell(float x) { return exp(-x*x); }

vec3 camera() {
    float t = TAU*fract(time);
    float x = 0.62+(drift-0.5)*2.37+0.163*sin(t*2.0);
    float y = 2.164+1.31*altitude+0.171*cos(3.0*t);
    return vec3(x,y,fract(travel)*PERIOD_Z);
}
vec3 viewRay(vec2 uv) {
    float t = TAU*fract(time);
    vec2 f = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.34);
    float pan = (drift-0.5)*0.26-0.021+0.019*sin(2.0*t);
    float lift = -0.205+0.071*(altitude-0.5)+0.011*cos(t);
    vec3 aim = normalize(vec3(pan,lift,1.0));
    vec3 u = normalize(cross(vec3(0.0,1.0,0.0),aim));
    return normalize(0.923*aim+u*f.x+cross(aim,u)*f.y);
}
vec3 dawn() { return normalize(vec3(-0.418,0.354,1.0)); }

vec2 vapor(vec3 p) {
    vec3 q = (p-vec3(-12.8,0.0,0.0))/vec3(0.2,0.135,0.375);
    if (q.x <= 0.0 || q.x >= 127.0 || q.y <= 0.0 || q.y >= 47.0) { return vec2(0.0); }
    int z = int(floor(wrapMod(q.z,64.0)));
    ivec2 base = ivec2(q.xy)+ivec2(128*(z%8),48*(z/8));
    vec3 f = fract(q);
    vec4 a = mix(texelFetch(mistTex,base,0),texelFetch(mistTex,base+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(mistTex,base+ivec2(0,1),0),texelFetch(mistTex,base+ivec2(1,1),0),f.x);
    vec4 c = mix(a,b,f.y);
    return mix(c.xy,c.zw,f.z);
}

vec4 applySteamPlumes(vec3 eye, vec3 ray, float depth, float t, vec3 sunDir, float jitter) {
    if (ray.y > 0.32 || depth < 2.11) { return vec4(0.0,0.0,0.0,1.0); }
    float stride = (min(depth,28.1)-2.1)/36.0;
    float trans = 1.0;
    vec3 glow = vec3(0.0);
    float scatter = 0.243+0.757*pow(sat(dot(ray,sunDir)),3.63);
    for (int i = 0; i < 36; i++) {
        float d = (float(i)+jitter)*stride+2.1;
        vec3 p = eye+ray*d;
        if (p.y < 0.0 || p.y > 6.345) { break; }
        vec2 fog = vapor(p);
        if (fog.x < 0.004) { continue; }
        float edge = noise2(p.xy*4.71+vec2(0.73*sin(t)+1.41*fog.x+1.17*sin(p.z*TAU/8.0),0.56*cos(t)+0.94*sin(p.z*TAU/3.0)));
        float dens = fog.x*(0.141+1.27*sq(edge))*smoothstep(3.4,7.41,d)*(1.0-smoothstep(22.0,28.1,d));
        float alpha = 1.0-exp(-1.64*steam*dens*stride);
        vec3 light = vec3(0.133,0.148,0.189)+vec3(1.79,0.917,0.39)*(fog.y/fog.x)*scatter*(0.47+sunlight);
        glow += light*alpha*trans;
        trans *= 1.0-alpha;
    }
    return vec4(glow,trans);
}
vec4 draw(vec2 uv) {
    ivec2 size = ivec2(textureSize(landTex,0));
    ivec2 id = min(ivec2(uv*vec2(size)+vec2(0.0008)),size-ivec2(1));
    float depth = texelFetch(landTex,id,0).a;
    // Interleaved gradient noise spreads the integration phases
    // across the neighbouring samples used by the depth resolve.
    float gradient = dot(floor(vec2(id)*0.5),vec2(0.06711056,0.00583715));
    float jitter = 0.21+0.58*fract(52.9829189*fract(gradient));
    return applySteamPlumes(camera(),viewRay(uv),depth,TAU*fract(time),dawn(),jitter);
}

void main() { fragColor = draw(v_texCoord); }

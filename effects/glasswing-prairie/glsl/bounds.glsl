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
uniform float gust;
uniform float furl;
uniform highp sampler2D poseTex;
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

const float TAU = 6.28318530718;
float bell(float x) { return exp(-x*x); }
vec3 sun() { return normalize(vec3(0.136,0.135,1.0)); }

// Rise from behind the nearest inflorescence into the passing gust.
vec3 camera() {
    float t = TAU*fract(time);
    float lean = 0.42*(travel-0.5);
    return vec3(lean,1.69+0.48*(altitude-0.5)+0.156*sin(t),0.49*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float phase = TAU*fract(time);
    float portrait = 1.0-smoothstep(0.65,1.4,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    film = turn(film,0.018*gust*cos(phase));
    float pitch = 0.142+0.047*sin(phase)+0.128*(altitude-0.5);
    vec2 yz = turn(vec2(film.y,0.983),pitch);
    vec2 xz = turn(vec2(film.x,yz.y),-0.086*(0.5-travel)-0.245*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec2 cameraBin(vec2 slope) {
    return clamp(vec2(0.5,0.61)+vec2(0.34,0.691)*slope,vec2(0.0),vec2(0.99999));
}
vec2 solarBin(vec2 xy) {
    return clamp(vec2(0.5,0.54296875)+xy*vec2(0.0625,0.125),vec2(0.0),vec2(0.99999));
}
// Project conservative world extents onto both ray families. The
// stem's control hull includes its caps and every bend in the stalk.
vec4 draw(vec2 pixel) {
    int i = int(pixel.y);
    vec4 root = texelFetch(poseTex,ivec2(0,i),0);
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 r = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w;
    vec3 lo = root.xyz-r;
    vec3 hi = root.xyz+r;
    if (root.w > 1.9) {
        vec3 pad = vec3(u.w);
        lo = min(root.xyz,min(u.xyz,v.xyz))-pad;
        hi = max(root.xyz,max(u.xyz,v.xyz))+pad;
    }
    lo -= vec3(0.0001);
    hi += vec3(0.0001);
    if (pixel.x < 1.0) {
        vec3 eye = camera();
        vec3 a = lo-eye;
        vec3 b = hi-eye;
        if (a.z <= 0.001) { return vec4(0.0,0.0,1.0,1.0); }
        return vec4(cameraBin(min(a.xy/a.z,a.xy/b.z)),cameraBin(max(b.xy/a.z,b.xy/b.z)));
    }
    vec2 slope = sun().xy/sun().z;
    return vec4(solarBin(lo.xy-slope*hi.z),solarBin(hi.xy-slope*lo.z));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

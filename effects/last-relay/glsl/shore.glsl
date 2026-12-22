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
uniform float scan;
uniform float ion;
uniform highp sampler2D landTex;
uniform highp sampler2D rangeTex;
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

float fbm4(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 4; i++) {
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
float ridge(float d, float w) { return exp(-sq(d/w)); }
float flank(float x) { return mix(-1.0,1.0,step(0.0,x)); }
vec3 safeUnit(vec3 p) { return p*inversesqrt(max(1.0e-12,dot(p,p))); }

float loopTime() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = loopTime();
    return vec3(-0.27+1.713*(travel-0.5),1.113+0.484*(altitude-0.5)+0.051*sin(t),-2.01+1.71*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float portrait = 1.0-smoothstep(0.711,1.493,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.211);
    film = turn(film,0.0063*sin(2.0*loopTime()+0.13));
    vec2 yz = turn(vec2(film.y,1.011-0.061*portrait),-0.191+0.027*(altitude-0.5)-0.039*portrait);
    vec2 xz = turn(vec2(film.x,yz.y),0.072*(travel-0.5)+0.317*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec4 landAt(vec2 p) {
    vec2 uv = vec2(p.x/(2.619*(p.y+4.0))+0.5,log(max(0.0001,1.0+p.y/4.0))/2.917);
    vec2 px = clamp(uv*vec2(1024.0,704.0)-vec2(0.5),vec2(0.0),vec2(1022.999,702.999));
    ivec2 i = ivec2(px);
    vec2 f = fract(px);
    return mix(mix(texelFetch(landTex,i,0),texelFetch(landTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0),texelFetch(landTex,i+ivec2(1,1),0),f.x),f.y);
}
// Traverse the projected strips in depth order. Only a strip above
// the actual ray needs fine samples and a waterline intersection.
float terrain(vec3 eye, vec3 ray, float limit) {
    float stop = min(60.0,limit);
    float inv = 1.0/max(0.0001,ray.z);
    float near = (0.008295-eye.z)*inv;
    float ground = (eye.y-0.071)/max(0.0001,-ray.y);
    if (ground<=near && ground<stop) { return ground; }
    if (near>=stop || ray.y>0.311) { return limit; }
    float x = floor(320.0*ray.x*inv+512.0);
    float sy = ray.y*inv;
    for (int i = 0; i<22; i++) {
        vec4 envelope = vec4(1000.0);
        if (x>=0.0 && x<1024.0) { envelope = texelFetch(rangeTex,ivec2(int(x),i),0); }
        if (sy>max(max(envelope.x,envelope.y),max(envelope.z,envelope.w))) {
            continue;
        }
        float start = 4.0*exp((float(i)*32.0+0.5)*(2.917/704.0));
        for (int lane = 0; lane<4; lane++) {
            float first = (start-4.0-eye.z)*inv;
            if (first>=stop) { return limit; }
            if (sy<=envelope[lane]) {
                float last = first;
                float width = start;
                for (int j = 0; j<=24; j++) {
                    float t = min(stop,(width-4.0-eye.z)*inv);
                    vec3 p = eye+ray*t;
                    if (p.y<landAt(p.xz).x) {
                        for (int b = 0; b<5; b++) {
                            float q = 0.5*(last+t);
                            vec3 m = eye+ray*q;
                            if (m.y>landAt(m.xz).x) { last = q; } else { t = q; }
                        }
                        return t;
                    }
                    if (t>=stop) { return limit; }
                    last = t;
                    width *= 1.001382110;
                }
            }
            start *= 1.033703234;
        }
    }
    return limit;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float water = min(140.0,eye.y/max(0.0001,-ray.y));
    float land = terrain(eye,ray,water);
    if (land==water && water<62.0 && landAt(eye.xz+ray.xz*water).x<0.002) {
        return vec4(water,1.0,0.0,1.0);
    }
    return vec4(land,0.0,0.0,1.0);
}

void main() { fragColor = draw(v_texCoord); }

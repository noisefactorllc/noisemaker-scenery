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
uniform float sag;
uniform float sunrise;
uniform float overgrowth;
uniform float haze;
uniform float enamel;
uniform float swing;
uniform highp sampler2D karstTex;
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

float cycle() { return 6.28318530718*fract(time); }
float wrap(float v, float per) { return per*fract(v/per+0.5)-0.5*per; }
float bell(float v) { return exp(-v*v); }
float lineHeight(float z) {
    float x = wrap(z-10.0,48.0)/24.0;
    return (x*x-1.0)*(1.171+0.511*sag);
}
vec3 camera() {
    float z = 48.0*fract(travel);
    float t = cycle();
    return vec3(-2.031+0.17*sin(3.0*t)+0.191*(approach-0.5),lineHeight(z)-3.041+(altitude-0.5)*1.1,z);
}
vec3 viewRay(vec2 uv) {
    float t = cycle();
    float tall = 1.0-smoothstep(0.69,1.59,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.157*resolution.x);
    p = turn(p,0.023*sin(3.0*t+0.431)+0.009*cos(t));
    vec2 yz = turn(vec2(p.y,1.11-0.32*tall),0.117+0.037*sin(2.0*t+0.171)+0.031*tall);
    vec2 xz = turn(vec2(p.x,yz.y),-0.067-0.17*(approach-0.5)-0.071*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.277,0.042+0.073*sunrise,1.0)); }

vec4 field(vec2 p) {
    vec2 q = vec2(clamp(p.x*10.66666667+511.5,0.0,1022.99),p.y*10.66666667-0.5);
    vec2 f = fract(q);
    int k = int(q.x);
    int m = (int(floor(q.y))+512)%512;
    int n = (m+1)%512;
    vec4 a = mix(texelFetch(karstTex,ivec2(k,m),0),texelFetch(karstTex,ivec2(k+1,m),0),f.x);
    vec4 b = mix(texelFetch(karstTex,ivec2(k,n),0),texelFetch(karstTex,ivec2(k+1,n),0),f.x);
    return mix(a,b,f.y);
}

// Root pines on the same sampled summits used by the rock tracer.
// Adjacent depth periods coexist while the far stand dissolves in cloud.
vec4 draw(vec2 pixel) {
    float tree = floor(pixel.x);
    float row = floor(pixel.y);
    float k = floor(tree/9.0);
    vec2 a = vec2(tree,317.0);
    float theta = tree*2.39996;
    float scale = hashCell(a+vec2(17.0));
    vec3 center = vec3(-12.71,9.71,4.831);
    if (k == 1.0) { center = vec3(-11.47,16.13,2.491); }
    if (k == 2.0) { center = vec3(-14.51,24.19,3.117); }
    if (k == 3.0) { center = vec3(-15.71,38.11,4.91); }
    if (k == 4.0) { center = vec3(12.117,17.11,3.71); }
    if (k == 5.0) { center = vec3(15.1,38.0,4.39); }
    if (k == 6.0) { center = vec3(10.39,43.0,2.91); }
    if (k == 7.0) { center = vec3(1.71,6.51,2.37); }
    if (k == 8.0) { center = vec3(-3.11,29.11,2.17); }
    if (k == 9.0) { center = vec3(0.0,34.0,4.173); }
    float u = 0.161+0.681*hashCell(a);
    if (k == 9.0) { u = 0.83; }
    vec2 root = center.xy+center.z*u*vec2(sin(theta),cos(theta));
    vec4 top = field(root);
    float z = 48.0*fract((root.y-camera().z+4.0)/48.0)-4.0+48.0*row;
    float size = 0.791+2.311*sq(scale);
    if (tree < 7.0) {
        float y = -2.93-tree*0.731;
        float pos = 10.831+1.79*sin(tree*2.37);
        float x = -11.61;
        for (int i = 0; i < 51; i++) {
            if (field(vec2(x,pos)).x > -0.471) { break; }
            x += 0.111;
        }
        z = 48.0*fract((pos-camera().z+4.0)/48.0)-4.0+48.0*row;
        return vec4(x-0.241,y,z,1.37+1.161*scale);
    }
    return vec4(root.x,top.y-0.331,z,size);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float twist;
uniform float lightning;
uniform float sunbreak;
uniform float wind;
uniform float focus;
uniform float motes;
uniform highp sampler2D hillsTex;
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

vec3 camera() {
    float t = 6.28318531*fract(time);
    return vec3(0.41*(travel-0.5)+0.073*sin(2.0*t),1.61+0.4*(altitude-0.5)+0.04*sin(3.0*t),0.86*(approach-0.5));
}
vec3 fieldData(vec2 p) {
    vec2 coord = p/vec2(0.25,0.19)+vec2(255.5,10.5);
    ivec2 k = clamp(ivec2(floor(coord)),ivec2(0),ivec2(510,382));
    vec2 w = fract(coord);
    vec3 a = texelFetch(hillsTex,k,0).xyz;
    vec3 b = texelFetch(hillsTex,k+ivec2(1,0),0).xyz;
    vec3 c = texelFetch(hillsTex,k+ivec2(0,1),0).xyz;
    vec3 d = texelFetch(hillsTex,k+ivec2(1),0).xyz;
    return mix(mix(a,b,w.x),mix(c,d,w.x),w.y);
}
float rut(vec2 p) {
    float x = p.x+0.293*p.y+0.057*sin(1.24*p.y)-0.051;
    return abs(abs(x)-0.356);
}

vec4 draw(vec2 pixel) {
    float t = fract(time)*6.28318531;
    float k = floor(pixel.y);
    int i = int(k);
    float side = 1.0-4.0*fract(0.5*k);
    float a = hashCell(vec2(k,31.0));
    float b = hashCell(vec2(k,67.0));
    float c = hashCell(vec2(k,4.0));
    float z = 1.65+3.36*a;
    float x = side*(0.29+b*2.71);
    float h = 0.44+0.329*c;
    if (i == 0) { x = -2.08; z = 1.57; h = 2.104; }
    if (i == 1) { x = -2.069; z = 1.78; h = 1.693; }
    if (i == 2) { x = -1.81; z = 1.91; h = 1.091; }
    if (i == 3) { x = 0.841; z = 2.21; h = 0.81; }
    if (i > 3 && rut(vec2(x,z)) < 0.116) { return vec4(0.0); }

    vec3 root = vec3(x,fieldData(vec2(x,z)).x-0.071,z);
    float gust = wind*(0.31+0.132*sin(2.0*t+z*1.91)+0.089*sin(4.0*t+x*2.21));
    vec3 tip = root+vec3((0.129+gust)*h+0.081*b,h*(1.0-0.21*gust),0.046*sin(t*3.0+k));
    vec3 base = root;
    vec3 joint = mix(base,tip,0.57)-vec3(0.057+0.131*gust,0.0,0.0);
    vec3 axis = normalize(vec3(0.41+gust+0.27*b,0.941-1.21*gust-0.27*b,0.57*c-0.31));
    vec3 head = tip+axis*(0.203+0.11*b);

    if (pixel.x < 1.0) { return vec4(root,1.0); }
    if (pixel.x < 2.0) { return vec4(joint,b); }
    if (pixel.x < 3.0) { return vec4(tip,c); }
    if (pixel.x < 4.0) { return vec4(head,a); }
    vec3 eye = camera();
    vec3 p = root-eye;
    vec3 q = head+axis*0.29-eye;
    vec3 m = tip-eye;
    vec2 lo = min(min(p.xy/p.z,q.xy/q.z),m.xy/m.z);
    vec2 hi = max(max(p.xy/p.z,q.xy/q.z),m.xy/m.z);
    float pad = 0.34/max(0.09,min(p.z,min(q.z,m.z)));
    return vec4(lo-vec2(pad),hi+vec2(pad));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

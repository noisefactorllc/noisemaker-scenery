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
uniform float fill;
uniform float pressure;
uniform float lamps;
uniform float weather;
uniform float focus;
uniform float motes;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float tide() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float level() { return -0.291+0.761*fill+0.037*sin(2.0*tide()); }

vec3 camera() {
    float t = tide();
    return vec3(-2.465+0.876*(travel-0.5)+0.171*cos(t),1.916+0.487*(altitude-0.5),0.43+1.549*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float narrow = 1.0-smoothstep(0.69,1.31,resolution.x/resolution.y);
    vec2 screen = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.271);
    vec2 yz = turn(vec2(screen.y,1.024-0.031*narrow),-0.004+0.031*sin(tide()));
    vec2 xz = turn(vec2(screen.x,yz.y),-0.216-0.059*narrow+0.091*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,max(0.01,xz.y)));
}

// Classify primary rays by horizontal and vertical projective angle.
// Testing against each wedge plane works across the near plane too.
vec4 draw(vec2 pixel) {
    int row = int(pixel.y);
    int axis = row/2;
    float left = floor(pixel.x)/384.0-1.0;
    float right = left+1.0/384.0;
    float a = 1.0-abs(left);
    float b = 1.0-abs(right);
    vec4 lanes = vec4(0.0);
    vec3 eye = camera();
    for (int j = 0; j < 3; j++) {
        uint word = 0u;
        for (int k = 0; k < 21; k++) {
            int i = (row%2)*63+j*21+k;
            vec3 p = texelFetch(poseTex,ivec2(0,i),0).xyz-eye;
            vec4 u = texelFetch(poseTex,ivec2(1,i),0);
            vec4 v = texelFetch(poseTex,ivec2(2,i),0);
            vec4 w = texelFetch(poseTex,ivec2(3,i),0);
            float high = p[axis]*a-p.z*left+abs(u[axis]*a-u.z*left)*u.w+abs(v[axis]*a-v.z*left)*v.w+abs(w[axis]*a-w.z*left)*w.w;
            float low = p[axis]*b-p.z*right-abs(u[axis]*b-u.z*right)*u.w-abs(v[axis]*b-v.z*right)*v.w-abs(w[axis]*b-w.z*right)*w.w;
            if (high >= -0.0001 && low <= 0.0001) { word = word | (1u<<uint(k)); }
        }
        lanes[j] = float(word);
    }
    return lanes;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform highp sampler2D vaporTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}
float tau() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    return vec3(1.397*(travel-0.5)+0.143*sin(2.0*t),1.921+1.064*altitude+0.079*sin(t),1.217*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.63,1.57,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.271);
    p = turn(p,0.069+0.021*sin(t)+0.011*sin(3.0*t));
    vec2 yz = turn(vec2(p.y,1.018-0.249*tall),0.121+0.118*altitude+0.013*sin(2.0*t));
    vec2 xz = turn(vec2(p.x,yz.y),-0.063*(travel-0.5)+0.039*sin(t)+0.113*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec2 volumeAt(vec3 p) {
    vec3 q = min(fract(p)*64.0,vec3(63.99991));
    float z = floor(q.z);
    vec2 tile = vec2(z-8.0*floor(z/8.0),floor(z/8.0));
    vec2 coord = q.xy+tile*65.0;
    ivec2 i = ivec2(coord);
    vec2 u = fract(coord);
    vec4 a = mix(texelFetch(vaporTex,i,0),texelFetch(vaporTex,i+ivec2(1,0),0),u.x);
    vec4 b = mix(texelFetch(vaporTex,i+ivec2(0,1),0),texelFetch(vaporTex,i+ivec2(1,1),0),u.x);
    vec4 f = mix(a,b,u.y);
    return mix(f.xz,f.yw,fract(q.z));
}
// Integrate extinction in depth intervals. Cloud sheets climb through
// gaps in the blocks while the rain wind shears them across the road.
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 d = viewRay(uv);
    vec4 layers = vec4(0.0);
    float u = fract(time);
    for (int k = 0; k < 4; k++) {
        float scale = exp2(float(k));
        for (int j = 0; j < 5; j++) {
            float z = 12.0+46.0*(scale-1.0)+(float(j)+0.5)*9.2*scale;
            vec3 p = eye+d*z;
            vec3 a = p*vec3(0.0067,0.0109,0.0064);
            vec2 f = volumeAt(a-vec3(u,u,0.0));
            float curl = 0.091*(f.x-0.5)+0.0037*f.y;
            float v = volumeAt(a*3.481+vec3(curl)-vec3(u,2.0*u,u)).x;
            float rho = smoothstep(0.393,0.681,0.64*f.x+0.36*v+0.013*f.y);
            float bar = bell((p.y+26.0-39.0*(v-0.5))*0.047);
            float sea = bell((p.y-21.0-37.0*f.x)*0.044);
            layers[k] += rho*(0.137+1.947*bar+0.741*sea)*0.20;
        }
    }
    return layers;
}

void main() { fragColor = draw(v_texCoord); }

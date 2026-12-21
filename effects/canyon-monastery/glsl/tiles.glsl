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
uniform float lamps;
uniform float sunlight;
uniform float haze;
uniform float motes;
uniform float focus;
uniform highp sampler2D ledgeTex;
uniform highp sampler2D sizeTex;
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

float tau() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    float z = 3.931*approach-2.661;
    return vec3(-1.691+0.601*(travel-0.5)-0.307*z+0.131*sin(2.0*t),1.871+0.741*altitude+0.056*sin(8.0*t),z);
}
vec3 tileRay(vec2 uv, vec2 viewport) {
    float t = tau();
    float tall = 1.0-smoothstep(0.67,1.49,viewport.x/viewport.y);
    vec2 p = (uv-vec2(0.5))*viewport/min(viewport.y,viewport.x*1.241);
    p = turn(p,0.019*sin(2.0*t)-0.016*cos(t));
    vec2 yz = turn(vec2(p.y,1.029-0.347*tall),0.011+0.061*(0.5-altitude)+0.026*cos(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.202-0.098*(travel-0.5)-0.154*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 keyLight() { return normalize(vec3(-1.131,0.417,1.0)); }
// Bound the screen-space footprints of the stones, tufts, and the
// projected contact shadows. Store one bit per clast in each ray tile.
vec4 swift(float k, float t) {
    float id = hashCell(vec2(k,34.0));
    float phase = t+1.93*id+0.097*k;
    float z = 26.13+6.11*sin(phase)+9.031*id;
    vec3 pos = vec3(-13.17+4.73*cos(phase)+2.631*cos(3.61*k),9.51+2.31*sin(2.0*phase+1.21*k)+1.71*cos(0.71*k),z);
    return vec4(pos,id);
}
vec4 draw(vec2 pixel) {
    vec2 viewport = vec2(textureSize(sizeTex,0));
    vec3 eye = camera();
    // Camera basis and rays use the output aspect, including portrait.
    vec2 uv = pixel/vec2(128.0,72.0);
    vec3 ray = tileRay(uv,viewport);
    float slope = length(vec2(viewport.x/128.0,viewport.y/72.0))/min(viewport.y,viewport.x*1.241);
    float cone = 0.741*slope/(1.029-0.347*(1.0-smoothstep(0.67,1.49,viewport.x/viewport.y)));
    uint birds = 0u;
    uint rock = 0u;
    uint grass = 0u;
    uint shadow = 0u;
    for (int i = 0; i<23; i++) {
        vec4 site = texelFetch(ledgeTex,ivec2(i,0),0);
        vec3 delta = site.xyz-eye;
        float r = site.w;
        float pad = length(delta)*cone;
        float d = dot(delta,ray);
        float miss = length(delta-d*ray);
        uint bit = 1u << uint(i);
        vec3 bird = swift(float(i),tau()).xyz-eye;
        float extent = 0.873+length(bird)*cone;
        if (length(bird-dot(bird,ray)*ray)<extent) { birds = birds | bit; }
        if (miss<2.13*r+pad) { rock = rock | bit; }
        if (i<15 && miss<1.73*r+1.241+pad) { grass = grass | bit; }
        vec3 perp = cross(ray,keyLight());
        if (abs(dot(delta,perp))<1.211*r*length(perp)+pad+4.61*r*cone+0.061) { shadow = shadow | bit; }
    }
    return vec4(float(rock|shadow),float(grass),float(rock),float(birds));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

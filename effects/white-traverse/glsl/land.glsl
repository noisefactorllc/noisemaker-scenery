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
uniform float arc;
uniform float drift;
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

float sq(float a) { return a*a; }

// Melt hollows overlap like imbricated scales. The long axis follows
// the curl of the ice. Cache depth, the lip and the exposed flank.
vec3 melt(vec2 q) {
    float bend = 0.217*sin(q.x*1.71+q.y*0.811)+0.211*noise2(q*1.131);
    vec2 uv = vec2(q.x*0.847+bend,(q.y+q.x*0.34)*1.581+0.317*bend);
    float best = 2.0;
    float other = 2.0;
    float side = 0.0;
    for (int j = 0; j < 3; j++) {
        float row = floor(uv.y)+float(j)-1.0;
        float w = uv.x+row*0.5;
        for (int i = 0; i < 3; i++) {
            float x = floor(w)-1.0+float(i);
            vec2 id = vec2(x,row);
            float h = hashCell(id);
            float k = hashCell(id+vec2(37.0,17.0));
            vec2 c = vec2(w-x,uv.y-row)-vec2(0.5)-0.417*(vec2(h,k)-vec2(0.5));
            c.y += 0.317*sq(c.x);
            float d = dot(c,c);
            if (d<best) { other=best; best=d; side=c.y; }
            else { other=min(other,d); }
        }
    }
    float ridge = sqrt(other)-sqrt(best);
    float gouge = smoothstep(0.0,0.419,ridge);
    float d = 0.139*(gouge-0.571)+0.077*(noise2(uv*3.171)-0.5);
    return vec3(d,exp(-19.0*ridge),side*gouge);
}

float heightAt(vec2 p, float t) {

    vec2 uv = p*vec2(0.56,1.11);
    float plate = abs(fbm(uv)-0.47);
    return 0.157+0.317*plate+0.039*noise2(uv*6.0)+0.281*smoothstep(1.4,6.0,abs(p.x));
}

vec4 draw(vec2 pixel) {
    // Share the elevation field between tracing, shading and contact tests.
    vec2 p = (pixel-vec2(320.0,86.0))*0.084;
    float t = fract(time)*6.28318530718;
    float h = heightAt(p,t);
    return vec4(h,melt(pixel/32.0-vec2(6.0,4.0)));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

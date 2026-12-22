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
uniform float sunlight;
uniform float clouds;
uniform float wind;
uniform float lichen;
uniform float haze;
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

float fbm4Clean(vec2 p) {
    float s = 0.0;
    float a = 0.50;
    vec2 q = p;
    for (int i = 0; i < 4; i++) {
        s += a * noise2(q);
        q = vec2(0.80 * q.x - 0.60 * q.y, 0.60 * q.x + 0.80 * q.y) * 2.03 + vec2(13.7, 9.3);
        a *= 0.50;
    }
    return s;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float wave() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float cp(float q) { return 6.28318530718*fract(q/24.0); }
float tile(vec2 p, vec2 count) {
    vec2 l = floor(p);
    vec2 f = fract(p);
    f *= f*(vec2(3.0)-2.0*f);
    vec2 a = l-count*floor(l/count);
    vec2 b = a+vec2(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}

float hill(vec2 p) {
    float a = cp(p.y);
    float ridge = 0.261*cos(0.217*p.x+0.361*sin(a)-1.03);
    float swell = 0.121*sin(a+0.431*p.x)+0.091*cos(2.0*a-0.131*p.x);
    return ridge+swell-0.061+0.153*min(0.0,p.x*0.337+1.23)+0.137*bell((p.x-2.491)*0.49);
}

vec3 sun() { return normalize(vec3(-0.09,0.099,1.0)); }
vec3 camera() {
    float z = fract(travel)*24.0;
    float a = cp(z);
    float x = (drift-0.5)*0.441-0.091*sin(a)-0.411*(1.0-cos(a));
    return vec3(x,1.377+0.59*(altitude-0.5)+0.053*cos(2.0*wave())+hill(vec2(x,z)),z);
}
vec3 viewRay(vec2 uv) {
    float a = wave();
    float tall = 1.0-smoothstep(0.601,1.497,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.17);
    film = turn(film,0.008*sin(2.0*a));
    float yaw = 0.261+0.191*tall+0.071*sin(a)+0.089*(drift-0.5);
    vec2 yz = turn(vec2(film.y,0.99-0.251*tall),0.007-0.009*cos(2.0*a)+0.033*tall);
    vec2 xz = turn(vec2(film.x,yz.y),-yaw);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// Pillars, lintel and the curving line of freestanding stones.
// Each anchor is a world-space foot, height is measured from the turf.
vec4 anchor(int index) {
    if (index==0) { return vec4(5.99,6.83,3.731,0.69); }
    if (index==1) { return vec4(4.937,10.073,3.453,0.619); }
    if (index==2) { return vec4(5.464,8.452,0.793,2.327); }
    if (index==3) { return vec4(3.891,13.161,2.961,0.459); }
    if (index==4) { return vec4(3.019,15.87,2.221,0.337); }
    if (index==5) { return vec4(2.357,18.39,2.731,0.331); }
    if (index==6) { return vec4(1.677,20.131,2.281,0.291); }
    if (index==7) { return vec4(1.041,22.373,2.133,0.287); }
    if (index==8) { return vec4(0.717,23.871,1.671,0.257); }
    if (index==9) { return vec4(6.831,17.913,2.16,0.411); }
    if (index==10) { return vec4(3.373,19.691,0.693,0.61); }
    if (index==11) { return vec4(2.771,10.411,0.237,0.421); }
    if (index==12) { return vec4(4.331,6.931,0.191,0.337); }
    return vec4(1.071,16.71,0.297,0.459);
}

vec4 draw(vec2 pixel) {
    int id = int(pixel.x)%14;
    vec4 a = anchor(id);
    float seed = hashCell(vec2(float(id),15.0));
    float foot = hill(a.xy)-0.231;
    float height = a.z+0.231;
    float turnA = 0.313+0.731*(seed-0.511);
    float depth = 0.849*a.w;
    if (id<=2) { turnA = -1.257+0.117*(seed-0.39); depth = 0.631; }
    if (id==2) {
        turnA = -1.257;
        foot = hill(a.xy)+3.341;
        height = 0.891;
        depth = 0.553;
    }
    // Keep a full interval behind the eye to include the back ends
    // of the lintels and the long shadows of the receding row.
    float z = a.y+24.0*floor((camera().z-a.y+20.0)/24.0)+24.0*floor(pixel.x/14.0);
    if (pixel.y<1.0) { return vec4(a.x,foot+0.5*height,z,turnA); }
    return vec4(a.w,0.5*height,depth,seed);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

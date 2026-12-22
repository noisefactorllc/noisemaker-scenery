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
uniform float lavender;
uniform float sunlight;
uniform float breeze;
uniform float haze;
uniform float warmth;
uniform highp sampler2D landTex;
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

float ribbon(float z) {
    float a = cp(z);
    return 1.301*sin(a-0.719)+0.173*sin(2.0*a+0.811);
}

vec3 camera() {
    float t = wave();
    float z = fract(travel)*24.0;
    float x = ribbon(z)+0.473+2.791*(drift-0.5)+0.161*sin(2.0*t);
    float y = 1.577+0.976*(altitude-0.48)+0.119*cos(cp(z)*2.0)+0.073*sin(t);
    return vec3(x,y,z);
}

vec3 viewRay(vec2 uv) {
    float t = wave();
    float tall = 1.0-smoothstep(0.62,1.51,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.21*resolution.x);
    p = turn(p,0.0057*sin(t*2.0));
    vec2 yz = turn(vec2(p.y,1.046-0.179*tall),0.071+0.071*(altitude-0.48)+0.011*sin(t));
    vec2 xz = turn(vec2(p.x,yz.y),-0.126-0.151*tall+0.036*sin(t+0.691)+0.113*(drift-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 mas() {
    float a = cp(camera().z);
    return vec3(6.37,1.285,15.81-1.413*sin(a));
}
float anchor() { return floor(camera().z*32.0); }
// Each entry holds the middle and slope of one real plant stalk.
// Keep the lattice locked to the roots, including across the repeat.
vec4 draw(vec2 samplePos) {
    vec2 pixel = vec2(samplePos.x,2.0*floor(samplePos.y)+0.5+2.0*fract(anchor()*0.5));
    vec2 p = (pixel-vec2(384.0,-anchor()))/32.0;
    ivec2 index = ivec2(pixel)+ivec2(192,0);
    vec4 f = texelFetch(landTex,index,0);
    // Fill the steep last step down to the furrow. A root on the low
    // side can reach up the bank, but never seed a bare path or yard.
    float low = 1.0-smoothstep(0.21,0.66,f.y);
    float rise = 0.0;
    float amount = f.y;
    if (f.y<0.43) {
        int toward = 1-2*int(step(0.0,f.z));
        vec4 inner = texelFetch(landTex,index+ivec2(toward,0),0);
        float support = smoothstep(0.061,0.231,max(f.y*2.4,inner.y));
        if (support<=0.0) { return vec4(-4.0); }
        amount = f.y+support-1.0;
        rise = clamp(inner.x-f.x,0.0,0.151)*(1.0-smoothstep(0.31,0.43,f.y));
    }
    vec2 cell = vec2(floor(pixel.x),floor(fract(p.y/24.0)*768.0));
    float seed = hashCell(cell);
    float axis = hashCell(cell+vec2(78.0,19.0));
    float t = wave();
    float ripple = sin(5.0*cp(p.y)+1.071*p.x+2.0*t)+0.411*cos(9.0*cp(p.y)-t+1.471*p.x);
    float bend = 0.231*breeze*ripple+0.59*(axis-0.5);
    float slope = clamp(f.z*2.61+bend,-0.891,0.891);
    float y = f.x+0.047*seed+0.019*f.w+0.019*f.y;
    y += low*(0.009+0.021*axis+rise*(0.17+0.47*seed));
    float crossed = smoothstep(0.69,0.91,fract(seed*13.29+axis));
    slope = mix(slope,(0.891-1.741*crossed)*f.z+1.31*bend,low);
    return vec4(y,slope,seed,amount);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

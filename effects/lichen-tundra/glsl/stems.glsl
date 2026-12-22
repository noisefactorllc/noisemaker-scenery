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
uniform float aurora;
uniform float lichen;
uniform float foliage;
uniform float ripples;
uniform float stars;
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

float braid(float z) {
    float a = cp(z);
    return 0.497*sin(a*2.0-0.97)+0.307*cos(a*3.0+0.913)-0.533*sin(a-0.56);
}

vec3 camera() {
    float t = wave();
    float z = fract(travel)*24.0;
    float x = 0.617*braid(z+1.33)+2.511*(drift-0.5)+0.147*sin(t);
    float h = 1.313+0.719*(altitude-0.5)+0.079*cos(cp(z)*2.0-1.681);
    return vec3(x,h,z);
}

vec3 viewRay(vec2 uv) {
    float t = wave();
    float tall = 1.0-smoothstep(0.67,1.537,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.211*resolution.x);
    p = turn(p,0.0091*sin(t*2.0+0.37));
    vec2 yz = turn(vec2(p.y,1.031-0.193*tall),0.073+0.097*(altitude-0.51)+0.014*sin(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.026+0.057*tall-0.039*sin(t+0.71)+0.101*(drift-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
float anchor() { return floor(camera().z*32.0); }
// Attach each little stand to the ground. The waterline hosts
// a taller sedge, with a lean that follows the breeze.
vec4 draw(vec2 pixel) {
    ivec2 index = ivec2(pixel)+ivec2(320,0);
    vec4 f = texelFetch(landTex,index,0);
    if (f.x<0.031 || f.w>0.571) { return vec4(-4.0); }
    vec2 id = floor(vec2(pixel.x,fract((pixel.y+anchor())/768.0)*768.0));
    float seed = hashCell(id);
    float v = hashCell(id+vec2(19.0,71.0));
    float phase = wave()+cp((id.y+0.5)/32.0)*3.0+id.x*0.081;
    float species = 0.0;
    if (v<f.y*lichen*1.031) {
        species = 1.0;
    } else if (v<1.061*f.z*foliage) {
        species = 2.0;
    } else if (v<0.21+0.39*foliage) {
        species = 3.0;
    }
    if (f.x<0.133 && seed<0.739) { species = 3.0; }
    float lean = 0.159*sin(phase)+0.073*cos(phase*3.0)+0.831*(v-0.5);
    return vec4(f.x,lean,seed,species);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

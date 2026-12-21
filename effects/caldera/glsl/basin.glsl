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
uniform float eruption;
uniform float wind;
uniform float charge;
uniform float river;
uniform float shimmer;
uniform float embers;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 p) {
    vec2 q = p;
    float a = 0.52;
    float h = 0.0;
    for (int i = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2(3.75);
        a *= 0.5;
    }
    return h;
}

float sat(float a) {
    return clamp(a,0.0,1.0);
}

float sq(float x) {
    return x*x;
}

vec2 unit(float a) {
    return vec2(cos(a),sin(a));
}

float ink(float d, float aa) {
    return 1.0-smoothstep(-aa,aa,d);
}

float glow(float r, float s) {
    return 1.0/(1.0+sq(r/s));
}

vec3 rimEye() {
    float phase = 6.28318530718*fract(time);
    return vec3(0.178*(travel-0.5)+0.026*sin(phase),0.244+0.057*(altitude-0.5),0.147*(approach-0.5));
}
// Survey the caldera in perspective columns. Nonuniform depth spacing
// gives the broken rim a much finer mesh than the distant hills.
float rangeAt(float row) {
    float u = row/447.0;
    return 0.131+0.45*u+1.284*u*u;
}
// Intersect neighbouring joint planes to break the inner rim into
// tilted slabs. Smaller basalt clasts follow the same seams.
vec3 joints(vec2 w) {
    vec2 cell = floor(w);
    vec2 loc = fract(w);
    float a = 8.0;
    float b = 9.0;
    float top = 0.0;
    for (int i = 0; i<9; i++) {
        vec2 at = vec2(float(i%3),float(i/3))-vec2(1.0);
        vec2 id = cell+at;
        vec2 seed = vec2(hashCell(id),hashCell(id+vec2(19.0,63.0)));
        vec2 q = loc-at-vec2(0.146)-0.708*seed;
        float d = dot(q,q);
        if (d<a) {
            b = a;
            a = d;
            top = seed.x*0.59+0.31+dot(seed-vec2(0.5),q)*0.46;
        } else { b = min(b,d); }
    }
    float gap = sqrt(b)-sqrt(a);
    float chip = smoothstep(0.009,0.171,gap);
    return vec3(top*(0.43+0.57*chip),gap,top);
}
vec4 draw(vec2 pixel) {
    vec3 eye = rimEye();
    float bearing = (pixel.x-704.0)/493.0;
    float z = rangeAt(pixel.y-0.5);
    float a = (z-eye.z)/(1.0-eye.z);
    float x = mix(eye.x,bearing,a);
    vec2 w = vec2(x,z);
    float strata = fbm(w*vec2(5.79,7.47));
    float base = noise2(w*13.71+vec2(strata*0.51));
    float angular = 1.0-abs(2.0*noise2(w*vec2(29.31,32.41)+vec2(base*0.671))-1.0);
    float wrinkle = noise2(w*vec2(61.7,48.1)+vec2(base*1.71));
    float stone = sq(angular)*0.64+wrinkle*0.363;
    float radius = length(vec2(x,(z-1.0)*1.113));
    float outer = length(vec2(x*0.71,(z-0.872)*1.21));
    float hummock = 0.046*strata+0.003*stone+0.017*base;
    float bowl = -0.141+(0.131+0.37*hummock)*exp(-sq((outer-0.691+0.091*strata)*4.11));
    float rear = smoothstep(0.886,1.143,z);
    float rim = -0.124+(0.171+0.691*hummock)*exp(-sq((radius-0.467+0.071*base)*3.66));
    float flanks = -0.167+0.176*exp(-sq(radius*3.1))+0.019*(strata-0.44)+0.003*(stone-0.61);
    float crater = 0.009+0.026*strata-0.047*exp(-sq(radius*34.0))-max(0.0,radius-0.046)*0.461;
    float under = max(flanks,crater);
    float height = max(under,mix(bowl-0.069,max(bowl,rim),rear));
    height = max(height,-0.113+0.049*strata+0.011*base+0.002*angular);
    float shore = abs(x+0.017*sin(z*17.0));
    float clast = 0.0;
    if (z<0.493) {
        vec3 coarse = joints(w*vec2(34.6,41.8)+vec2(base*0.27));
        vec3 fine = joints(w*vec2(97.1,111.9)+vec2(0.16*wrinkle));
        clast = 0.023*coarse.x+0.009*fine.x;
        stone = mix(stone,0.77*coarse.x+0.34*fine.x,1.0-smoothstep(0.36,0.491,z));
    }
    float shelf = 0.121+0.026*strata+0.008*stone+0.017*base+clast;
    float ramp = smoothstep(0.039,0.213,shore);
    float ledge = shelf+0.084*ramp-0.891*abs(z-0.31+0.046*strata)-0.097;
    height = max(height,ledge);
    float run = 1.0-z;
    float warp = 0.024*(base-0.47)+0.009*(wrinkle-0.51)+0.004*(stone-0.52);
    float braid = 0.293*sin(5.003*run)+0.098*sin(14.1*run)-0.013;
    float line = x-braid+warp;
    float tributary = x+0.338*sin(4.1*run+0.571)+0.051*cos(19.8*run)+warp;
    float bank = abs(line);
    float branch = abs(tributary);
    float split = abs(line+0.141*sin(run*8.249)+0.091*(strata-0.51)+0.034);
    float channel = min(bank,min(branch*1.53,split*1.971));
    float width = (0.0036+0.021*river+0.007*base)*(0.67+0.74*smoothstep(0.31,0.661,run));
    float reach = smoothstep(-0.046,0.067,run)*(1.0-smoothstep(0.151,0.223,ledge));
    float scar = 1.0-smoothstep(0.571*width,2.191*width,channel);
    float spill = smoothstep(-0.017,0.041,run)*(1.0-smoothstep(0.047,0.114,ledge));
    float levee = exp(-sq((channel/width-1.43)*2.11));
    float erosion = 1.0-smoothstep(width,0.109+width,channel);
    height = mix(height,min(height,-0.149*run+0.009*base-0.031),0.139*erosion*reach);
    height += (0.0023*levee-0.0014*scar)*reach;
    height += (0.0017*base+0.0011*stone-0.0014)*smoothstep(0.061,0.198,radius);
    float riverbed = smoothstep(0.343,0.458,z)*(1.0-smoothstep(0.046,0.113,ledge));
    float temp = spill*riverbed*ink(channel-width*0.779,width*0.561);
    float grade = (height-eye.y*(1.0-a))/a;
    return vec4(grade,temp,stone,channel);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

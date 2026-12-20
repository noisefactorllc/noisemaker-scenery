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
uniform float azure;
uniform float dunes;
uniform float breach;
uniform float lift;
uniform float gilt;
uniform float sunburst;
uniform float spindrift;
uniform float focus;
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

float lap() { return 6.28318530718*fract(time); }
float wrap(float z) { return z-64.0*floor(z/64.0); }
float runZ() { return 64.0*fract(travel); }
float cycle(float n) { return n-5.0*floor(n/5.0); }

vec3 camera() {
    float t = lap();
    float sway = 0.67*sin(2.0*t)+0.12*sin(5.0*t);
    return vec3(sway+1.358*(approach-0.5),1.306+1.06*(altitude-0.5)+0.085*sin(3.0*t),0.0);
}

vec3 viewRay(vec2 uv) {
    float t = lap();
    float up = 1.0-smoothstep(0.56,1.61,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    p = turn(p,0.041*sin(2.0*t)+0.019*sin(5.0*t));
    vec2 yz = turn(vec2(p.y,0.94-0.321*up+0.033*cos(t)),-0.097-0.046*sin(2.0*t+0.3));
    vec2 xz = turn(vec2(p.x,yz.y),0.079*sin(2.0*t)+0.061*(approach-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 daylight() {
    return normalize(vec3(0.817+0.134*sin(lap()),0.553+0.023*cos(lap()),1.0));
}
float gauss(float d) { return exp(-d*d); }

// Position the five wheel-thrown rims along a closed route. A moving
// coordinate frame keeps the same vessel visible until it passes behind.
vec4 kettle(float i) {
    float t = lap();
    float x = 1.11*sin(i*4.51)+0.47*cos(i*6.78);
    float y = -0.191-0.41*lift*(0.5-0.5*sin(t+i));
    float z = 6.43+12.8*i+1.456*sin(4.01*i);
    float r = 4.97+0.724*cos(4.53*i)+0.24*sin(t+i);
    if (i == 0.0) { x = -0.262; r = 5.69; y = 0.081; z = 5.46; }
    if (i == 1.0) { z = 15.18; r = 5.642; x = -0.49; }
    if (i == 2.0) { z = 27.73; y -= 0.486; }
    if (i == 3.0) { r += 0.526; }
    return vec4(x,y,z,r);
}
vec4 band(float i) {
    float t = lap();
    float w = 1.412+0.358*cos(8.5*i);
    float halfZ = 0.453+0.121*sin(9.27*i);
    float yaw = 0.308*cos(3.07*i+0.35)+0.076*sin(t+2.91*i);
    float lean = 0.154*cos(4.41*i)+0.085*lift*sin(2.0*t+3.33*i);
    if (i == 1.0) { yaw = 0.493; lean = -0.22; }
    if (i == 2.0) { yaw = -0.054; w *= 0.61; }
    if (i == 3.0) { yaw = -0.328; lean = 0.32; }
    return vec4(w,halfZ,yaw,lean);
}
float rupture(float i) {
    if (i == 1.0) { return 0.139+0.184*sin(lap()+0.2); }
    if (i == 2.0) { return -1.21+0.081*cos(lap()*2.0); }
    return 0.671*cos(3.89*i)-0.182*sin(7.2*i)+0.172*sin(lap()*2.0+2.55*i);
}
float aperture(float i) {
    if (i == 3.0) { return 0.431+0.204*breach; }
    return 0.097+0.246*breach+0.063*sin(3.0*lap()+1.123*i);
}
vec3 toArc(vec3 p, vec4 frame) {
    vec2 a = turn(p.xz,frame.z);
    return vec3(a.x,turn(vec2(p.y,a.y),frame.w));
}
vec3 fromArc(vec3 p, vec4 frame) {
    vec2 a = turn(p.yz,-frame.w);
    return vec3(turn(vec2(p.x,a.y),-frame.z),a.x).xzy;
}

float tileNoise(vec2 p, float count) {
    vec2 q = vec2(p.x,p.y*count/64.0);
    vec2 i = floor(q);
    vec2 u = fract(q);
    u = u*u*(vec2(3.0)-2.0*u);
    float j = i.y-count*floor(i.y/count);
    float k = j+1.0-count*floor((j+1.0)/count);
    return mix(mix(hashCell(vec2(i.x,j)),hashCell(vec2(i.x+1.0,j)),u.x),
               mix(hashCell(vec2(i.x,k)),hashCell(vec2(i.x+1.0,k)),u.x),u.y);
}

float ergs(vec2 p) {
    float crosswind = tileNoise(vec2(0.146*p.x,p.y),6.0);
    float u = p.y*0.09817477;
    float bank = smoothstep(2.21,10.91,abs(p.x)+1.93*crosswind);
    float dune = 0.5+0.5*sin(0.854*p.x+4.0*u+4.11*crosswind);
    float drift = tileNoise(vec2(0.436*p.x,p.y),22.0);
    float h = 0.213*(drift-0.34)+0.322*(crosswind-0.53);
    h += bank*(0.36+1.23*dunes)*(0.145+0.947*sq(dune)+0.692*crosswind);
    h += 0.023*sin(3.561*p.x+12.0*u+4.2*drift);
    return h;
}

vec4 draw(vec2 pixel) {
    float z = pixel.y/14.0;
    float x = (pixel.x-384.0)/17.0;
    float h = ergs(vec2(x,z));
    float drift = tileNoise(vec2(x*2.413,z),118.0);
    float crumb = tileNoise(vec2(x*7.31,z),375.0);
    h += 0.039*(drift-0.5)+0.012*(crumb-0.5);
    vec3 p = vec3(x,h,z);
    vec3 sun = daylight();
    float shade = 0.0;
    for (int j = 0; j < 5; j++) {
        float i = float(j);
        vec4 arc = kettle(i);
        float rz = wrap(arc.z-z+5.0)-5.0;
        if (rz > 19.0) { continue; }
        vec4 frame = band(i);
        vec3 o = toArc(vec3(x-arc.x,h-arc.y,-rz),frame);
        vec3 rd = toArc(sun,frame);
        float d = -o.z/rd.z;
        vec2 q = o.xy+rd.xy*d;
        float r = length(q);
        vec2 pole = vec2(sin(rupture(i)),cos(rupture(i)));
        float cut = dot(q,pole)-r*cos(aperture(i));
        float rim = max(r-arc.w,arc.w-frame.x-r);
        float occ = max(max(cut*3.1,rim),-d);
        float blur = 0.051+0.017*max(d,0.0);
        float penumbra = 1.0-smoothstep(-blur,blur,occ);
        shade = max(shade,penumbra);
        float nearRim = length(toArc(vec3(x-arc.x,h-arc.y,-rz),frame).xy);
        float base = max(nearRim-arc.w,arc.w-frame.x-nearRim);
        float border = length(max(vec2(base,abs(o.z)-frame.y),vec2(0.0)));
        shade = max(shade,0.89*gauss(border*3.6));
    }
    return vec4(h,shade,drift,crumb);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

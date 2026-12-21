#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float drift;
uniform float altitude;
uniform float sunbeam;
uniform float clarity;
uniform float caustics;
uniform float ripples;
uniform float foliage;
uniform float mist;
uniform highp sampler2D rootTex;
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
vec2 sunSlope() { return vec2(0.419,0.604); }
vec3 airSun() { return normalize(vec3(sunSlope().x,1.0,sunSlope().y)); }
vec3 underwaterSun() { return -refract(-airSun(),vec3(0.0,1.0,0.0),0.75019); }
vec3 camera() {
    float t = tau();
    return vec3((drift-0.5)*3.19+0.19*sin(t),1.41+1.07*(altitude-0.5)+0.069*cos(t),-8.217+0.491*sin(t-0.51));
}
vec3 sight(vec2 uv) {
    vec3 eye = camera();
    vec3 fwd = normalize(vec3(-0.071+0.269*eye.x,2.541+0.27*(eye.y-1.4),2.37)-eye);
    vec3 right = normalize(cross(vec3(0.0,1.0,0.0),fwd));
    vec3 up = cross(fwd,right);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.257);
    return normalize(fwd*0.859+p.x*right+p.y*up);
}
float smin(float a, float b, float k) {
    float h = sat(0.5+0.5*(b-a)/k);
    return mix(b,a,h)-k*h*(1.0-h);
}
// Bound the interpolated strands in azimuth and vertical slope.
// Both eyes share the horizontal position. Include the full fern reach
// and the depth range of every iterate used to find a strand.
vec4 draw(vec2 pixel) {
    int id = int(pixel.x);
    vec3 eye = camera();
    if (pixel.y>1.0) { eye.y = -eye.y; }
    vec2 lo = vec2(99.0);
    vec2 hi = vec2(-99.0);
    float base = 8.0;
    for (int j = 0; j<256; j++) {
        vec4 p = texelFetch(rootTex,ivec2(id,j),0);
        lo = min(lo,p.xy-eye.xz);
        hi = max(hi,p.xy-eye.xz);
        if (p.z>=0.00009) { base = min(base,(float(j)-0.5)/32.0); }
    }
    vec2 a = lo-vec2(0.579);
    vec2 b = hi+vec2(0.579);
    float x0 = a.x/max(0.001,length(a));
    float x1 = b.x/max(0.001,length(vec2(b.x,a.y)));
    if (a.x>0.0) { x0 = a.x/length(vec2(a.x,b.y)); }
    if (b.x<0.0) { x1 = b.x/length(b); }
    float z0 = sqrt(max(0.0,1.0-max(x0*x0,x1*x1)));
    float nearD = lo.y*z0+min(min(x0*lo.x,x0*hi.x),min(x1*lo.x,x1*hi.x));
    float farD = length(max(abs(lo),abs(hi)));
    float y0 = (base-eye.y)/farD;
    float y1 = (7.861-eye.y)/max(0.001,nearD);
    if (base<eye.y) { y0 = (base-eye.y)/max(0.001,nearD); }
    vec4 rect = vec4(x0,y0,x1,y1);
    if (a.y<=0.0 || nearD<0.001) { rect = vec4(-1.0,-8.0,1.0,8.0); }
    return floor(rect*vec4(96.0,32.0,96.0,32.0)+vec4(96.0,24.0,96.0,24.0)+vec4(-0.002,-0.002,0.002,0.002));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

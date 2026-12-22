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
uniform float umbra;
uniform float storm;
uniform float corona;
uniform float current;
uniform float flux;
uniform float lift;
uniform float mercury;
uniform float roughness;
uniform float dustfall;
uniform float focus;
uniform highp sampler2D mistTex;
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

float bell(float x) { return exp(-x*x); }
float clockPhase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = clockPhase();
    float x = 2.18*(travel-0.5)+0.366*sin(2.0*t);
    float y = 1.614+0.761*(altitude-0.5)+0.053*sin(t*3.0);
    float z = 2.99*(approach-0.5);
    return vec3(x,y,z);
}

vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float up = 1.0-smoothstep(0.62,1.55,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.188);
    p = turn(p,0.032*sin(2.0*t+0.451));
    vec2 yz = turn(vec2(p.y,0.967-0.437*up-0.061*(approach-0.5)),-0.003+0.064*(altitude-0.5)+0.024*cos(t+0.17));
    vec2 xz = turn(vec2(p.x,yz.y),0.127*(travel-0.5)+0.079*up+0.056*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
float ridge(float d, float w) { return exp(-sq(d/w)); }

vec3 eclipseAxis(float t) {
    return normalize(vec3(0.342+0.026*cos(t),0.332+0.019*sin(t),1.0));
}

vec4 clouds(vec2 p) {
    vec2 uv = fract(p)*512.0-vec2(0.5);
    ivec2 a = (ivec2(floor(uv))+ivec2(512))%ivec2(512);
    ivec2 b = (a+ivec2(1))%ivec2(512);
    vec4 x = texelFetch(mistTex,a,0);
    vec4 y = texelFetch(mistTex,ivec2(b.x,a.y),0);
    vec4 z = texelFetch(mistTex,ivec2(a.x,b.y),0);
    vec4 w = texelFetch(mistTex,b,0);
    vec2 f = fract(uv);
    return mix(mix(x,y,f.x),mix(z,w,f.x),f.y);
}

float distanceAt(float z) { return 0.191+z*(0.0131+0.000241*z); }
// A meander whose wavelength increases down-valley.
float bend(float z) {
    float arm = 1.417-0.411*exp(-sq((z-4.79)*1.161))+0.233*sin(2.49*z+0.78);
    float curve = 1.579*cos(0.951*z+0.511)+0.973*cos(0.417*z+0.417);
    return mix(arm,curve,smoothstep(4.879,7.271,z));
}

vec2 channel(vec2 p) {
    float width = 1.011+0.131*cos(1.427*p.y)+0.12*sin(p.y*0.43)+0.022*p.y;
    return vec2(p.x-bend(p.y),width);
}

// Magnetic poles bind the wet basalt pools to their spike clusters.
vec2 poleSite(int k) {
    if (k == 1) { return vec2(4.73,7.17); }
    if (k == 2) { return vec2(-6.935,10.754); }
    if (k == 3) { return vec2(5.5,15.693); }
    if (k == 4) { return vec2(-6.37,6.17); }
    if (k == 5) { return vec2(2.613,11.12); }
    return vec2(-1.477,5.793);
}

float basin(vec2 x) {
    float depth = 4.0;
    for (int i = 0; i<6; i++) {
        vec2 q = (x-poleSite(i))*vec2(1.21,1.771);
        depth = min(depth,dot(q,q));
    }
    return depth;
}
// Each polar column is a radial cross section of the moving river
// and its volcanic banks. The section is finer near the viewer.
vec4 draw(vec2 pixel) {
    float theta = (pixel.x/1536.0-0.5)*2.431;
    float r = distanceAt(pixel.y);
    vec3 eye = camera();
    vec2 p = eye.xz+r*vec2(sin(theta),cos(theta));
    vec2 c = channel(p);
    float t = clockPhase();
    vec4 shape = clouds(p*0.0531);
    vec4 chips = clouds(p*0.131+0.017*shape.xy);
    vec4 slag = clouds(p*0.473+0.031*chips.zw);
    float ridge = abs(c.x)-c.y+(shape.z-0.51)*0.321+(chips.w-0.48)*0.043;
    float cap = smoothstep(-0.061,0.143,ridge);
    float swell = 0.041*sin(1.793*p.y+1.141*c.x-t*2.0);
    float pressure = sin(1.711*c.x+1.331*p.y+0.721*shape.w-3.0*t);
    float meniscus = 0.047*exp(-abs(ridge)*10.7);
    float surface = 0.177+(0.251+flux)*(swell+0.027*pressure)+meniscus;
    float scree = abs(2.0*chips.x-1.0)*0.039+sq(slag.z)*0.053;
    float shards = 0.343*sq(1.0-abs(2.0*shape.z-1.0))*sq(chips.y);
    float crag = (0.037+0.079*shape.x+0.073*shape.w+shards)*smoothstep(0.0,1.371,ridge);
    float height = 0.181+cap*(scree+crag+0.053*chips.z);
    height += 0.037*bell((ridge-0.243)*4.1)*chips.w;
    float swellBank = smoothstep(2.1,14.0,r)*smoothstep(2.21,11.71,ridge);
    height += swellBank*(0.107+0.817*sq(shape.y));
    vec4 ravine = clouds(p*0.0179+0.019*shape.xy);
    float veins = 1.0-abs(ravine.z*2.0-0.931);
    float flank = smoothstep(3.1,19.0,ridge)*smoothstep(7.71,27.17,p.y);
    float massif = sq(veins)*(0.791+1.671*ravine.x)+0.311*shape.z;
    float rocks = smoothstep(0.481,0.791,chips.z+0.19*chips.w)*smoothstep(0.071,0.39,ridge);
    height += rocks*(0.037+0.171*sq(slag.x));
    height += flank*massif;
    float pool = basin(p);
    float ferro = 0.451+0.033*bell(pool*2.91)+0.019*chips.x;
    height = mix(height,ferro,1.0-smoothstep(0.451,1.17,pool));
    float level = mix(surface,height,cap);
    return vec4((level-eye.y)/r,ridge,pool,level);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

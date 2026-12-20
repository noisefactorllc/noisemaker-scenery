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



// A meander whose wavelength increases down-valley.
float bend(float z) {
    float arm = 1.5-0.68*exp(-sq((z-3.67)*1.35))+0.31*sin(3.05*z);
    float curve = 2.08*cos(0.824*z+1.842)+0.949*cos(0.375*z-0.412);
    return mix(arm,curve,smoothstep(4.39,8.86,z));
}

vec2 channel(vec2 p) {
    float width = 0.816+0.16*cos(1.427*p.y)+0.12*sin(p.y*0.43)+0.008*p.y;
    return vec2(p.x-bend(p.y),width);
}
vec4 crag(int id, float t) {
    float s = float(id);
    float split = 0.72+0.66*lift;
    float index = floor(s/3.0);
    float layer = s-3.0*index;
    vec3 anchor = vec3(-6.974,0.0,16.63);
    float size = 1.0;
    if (index == 1.0) { anchor = vec3(-7.117,0.0,39.88); size = 0.644; }
    if (index == 2.0) { anchor = vec3(-1.33,0.0,51.3); size = 0.281; }
    if (index == 3.0) { anchor = vec3(-16.71,0.0,60.13); size = 0.35; }
    if (index == 4.0) { anchor = vec3(29.04,0.0,65.39); size = 0.35; }
    float x = (0.066+0.131*layer)*sin(t+2.71*s);
    float h = 1.866+0.193*sin(t*2.0+index)+layer*(1.915+0.148*layer+0.58*(split-0.77));
    float r = 1.392+0.926*layer;
    return vec4(anchor+size*vec3(x,h,0.317*cos(t+2.27*s)),r*size);
}

// A single table holds the moving solids and their conservative extents.
// Streams of liquid beads advance by whole bead spacings each cycle.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718*fract(time);
    int i = int(floor(pixel.y));
    float s = float(i);
    float a = hashCell(vec2(s,9.0));
    float b = hashCell(vec2(s,12.0));
    float c = hashCell(vec2(s,67.0));
    if (i < 15) { return crag(i,t); }
    if (i == 15) { return vec4(-2.535,0.311,3.091,0.607); }
    if (i == 16) { return vec4(-3.481,0.235,4.165,0.642); }
    if (i == 17) { return vec4(-7.22,0.51,8.73,1.09); }
    if (i == 18) { return vec4(4.74,0.34,5.14,1.06); }
    if (i < 144) {
        float z = 2.27+sq(b)*17.61;
        float x = (2.0*a-1.0)*(1.046*z);
        vec2 line = channel(vec2(x,z));
        float r = (0.082+sq(c)*0.446)*smoothstep(0.0,0.657,abs(line.x)-line.y);
        return vec4(x,0.175+0.038*c,z,r);
    }
    if (i < 288) {
        float k = floor((s-144.0)/48.0);
        vec4 slab = crag(int(k),t);
        float az = a*6.2831853+0.226*sin(t*2.0+c*49.0);
        float rad = (0.68+0.715*b)*slab.w;
        float h = slab.y+slab.w*0.37*(0.35+1.73*cos(az*8.0+t+c*21.0));
        float scale = 0.037+0.172*sq(c)*sq(c);
        return vec4(slab.x+rad*cos(az),h,slab.z+rad*sin(az),scale);
    }
    if (i < 384) {
        float clump = floor((s-288.0)/16.0);
        vec2 site = vec2(-1.363,4.483);
        if (clump == 1.0) { site = vec2(4.42,6.803); }
        if (clump == 2.0) { site = vec2(-5.935,10.754); }
        if (clump == 3.0) { site = vec2(5.5,15.693); }
        if (clump == 4.0) { site = vec2(-5.0,6.17); }
        if (clump == 5.0) { site = vec2(2.632,8.12); }
        vec2 q = (vec2(a,b)-vec2(0.5))*vec2(1.1,0.84);
        float tall = 0.265+0.25*c+0.235*(0.5+0.5*cos(3.0*t+5.0*a));
        return vec4(site.x+q.x,0.265+tall*0.31,site.y+q.y,tall);
    }
    float g = floor((s-384.0)/48.0);
    float r = (s-384.0)-g*48.0;
    float u = fract(r/48.0+fract(time));
    float z = 2.99+25.8*sq(u);
    float theta = 0.431*z+g*1.723+0.296*sin(2.0*t+g);
    float x = 0.131*bend(z)+(1.245+0.106*z)*cos(theta)+1.146*(g-1.49);
    float h = 0.407+(0.78+1.11*current)*(0.482+0.468*sin(theta+0.074*z));
    float scale = (0.021+0.048*sq(a))*(0.766+0.236*sin(t+b*6.28));
    scale *= smoothstep(0.0,0.091,u)*(1.0-smoothstep(0.72,1.0,u));
    return vec4(x,h,z,scale);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

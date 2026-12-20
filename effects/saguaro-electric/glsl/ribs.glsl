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
uniform float sunset;
uniform float lightning;
uniform float rain;
uniform float spines;
uniform float wind;
uniform float blossoms;
uniform float petals;
uniform float focus;
uniform highp sampler2D bedTex;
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

vec4 silt(vec2 p) {
    vec2 g = vec2(319.5+p.x/(0.01572+0.0042*p.y),log(0.5*(p.y+3.5))/0.005936-0.5);
    g = clamp(g,vec2(0.0),vec2(638.99,638.99));
    ivec2 a = ivec2(floor(g));
    vec2 f = fract(g);
    vec4 lo = mix(texelFetch(bedTex,a,0),texelFetch(bedTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(bedTex,a+ivec2(0,1),0),texelFetch(bedTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

// Join the column and its upturned arms with overlapping capsules.
// Store the local arc length so the ribs wrap around the elbow.
vec3 elbow(float f, vec3 branch, vec3 side, vec3 up, float len, float rise) {
    float a = 1.5707963*min(1.0,f);
    return branch+side*len*sin(a)+up*(0.713*len*(1.0-cos(a))+rise*max(0.0,f-1.0));
}
vec4 draw(vec2 pixel) {
    int n = int(floor(pixel.y));
    int group = n/16;
    int j = n%16;
    float g = float(group);
    float r = hashCell(vec2(g,8.0));
    float s = hashCell(vec2(g,9.0));
    float c = hashCell(vec2(g,21.0));
    float signX = 1.0-4.0*fract(g*0.5);
    float z = 15.41+48.0*s;
    float x = signX*(0.081+0.94*r)*z;
    float height = 1.033+3.11*c;
    float thick = (0.031+0.022*r)*height;
    if (group == 0) { x = -4.041; z = 5.53; height = 5.785; thick = 0.311; }
    if (group == 1) { x = 5.51; z = 7.32; height = 4.099; thick = 0.219; }
    if (group == 2) { x = -5.676; z = 12.331; height = 4.106; thick = 0.193; }
    if (group > 2 && z < 14.0 && abs(x) < 2.68) { x += 4.0*signX; }
    float y = silt(vec2(x,z)).x-0.127;
    vec3 root = vec3(x,y,z);
    vec3 up = normalize(vec3((s-0.5)*0.139,1.0,(r-0.5)*0.095));
    vec3 a = root;
    vec3 b = a+height*up;
    float radius = thick;
    float lengthA = 0.0;
    if (j > 0) {
        float k = float((j-1)/5);
        float slot = float((j-1)%5);
        float id = hashCell(vec2(g,k+35.0));
        float f = hashCell(vec2(g,k+58.0));
        float theta = 0.313+2.553*k+2.17*s+0.33*id;
        if (group == 0) { theta = 2.922*k-0.163; }
        if (group == 1) { theta = 3.14159*k+0.328; }
        if (group == 2) { theta = 2.767*k-0.431; }
        if (k == 2.0 && group < 3) { theta = -1.192; }
        float level = 0.238+0.337*f;
        if (group == 0) { level = 0.412+0.109*k; }
        if (group == 1) { level = 0.267+0.096*k; }
        vec3 joint = root+height*level*up;
        vec3 side = vec3(cos(theta),0.0,sin(theta));
        float span = height*(0.128+0.122*id);
        float rise = height*(1.046-level)*(0.106+0.474*hashCell(vec2(g,k+19.0)));
        float start = slot*0.25;
        float end = (slot+1.0)*0.25;
        if (slot == 4.0) { end = 2.0; }
        a = elbow(start,joint,side,up,span,rise);
        b = elbow(end,joint,side,up,span,rise);
        radius *= 0.631+0.128*f;
        lengthA = 1.331*start*span;
    }
    if (pixel.x < 1.0) { return vec4(a,radius); }
    return vec4(b,lengthA);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

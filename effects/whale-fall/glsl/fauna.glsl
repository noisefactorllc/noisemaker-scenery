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
uniform float erosion;
uniform float vents;
uniform float current;
uniform float plumes;
uniform float sunlight;
uniform float focus;
uniform float snow;
uniform highp sampler2D bedTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sq(float a) { return a*a; }

float tau() { return 6.28318530718*fract(time); }

vec4 seabed(vec2 p) {
    vec2 g = vec2(383.5+p.x/(0.0123+0.0041*p.y),log(0.5*(p.y+3.1))/0.00489-0.5);
    g = clamp(g,vec2(0.0),vec2(766.99,702.99));
    ivec2 a = ivec2(floor(g));
    vec2 f = fract(g);
    vec4 lo = mix(texelFetch(bedTex,a,0),texelFetch(bedTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(bedTex,a+ivec2(0,1),0),texelFetch(bedTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 draw(vec2 pixel) {
    float i = floor(pixel.y);
    float a = hashCell(vec2(i,8.0));
    float b = hashCell(vec2(i,99.0));
    float c = hashCell(vec2(i,75.0));
    float t = tau();
    float side = 4.0*fract(i*0.5)-1.0;
    if (i < 192.0) {
        float z = 2.471+sq(a)*15.41;
        float x = side*(1.381+0.43*b+0.61*c+0.1*z);
        if (side < 0.0) { x = x-0.31*z+0.631; }
        if (i < 18.0) { z = 1.39+1.62*b; x = side*(1.129+0.689*c+0.059*z); }
        if (i == 0.0) { z = 1.291; x = -1.101; }
        if (i == 2.0) { z = 1.117; x = -1.31; }
        if (i == 4.0) { z = 1.493; x = -1.499; }
        if (i == 6.0) { z = 1.843; x = -1.613; }
        if (i > 34.0) { z += 1.31; }
        if (side > 0.0 && z < 5.041) { x += 0.947; }
        vec3 root = vec3(x,seabed(vec2(x,z)).x-0.046,z);
        float r = 0.083+0.063*c;
        float h = 0.097+0.247*b+0.171*a;
        if (i < 7.0) { h = 0.297+0.131*a; r = 0.173+0.047*b; }
        if (i == 8.0 || i == 10.0) { x = -1.261-0.61*b; z = 1.53+0.149*c; h = 0.543; r = 0.201; }
        if (i == 12.0 || i == 14.0) { x = -0.843-0.231*b; z = 1.191+0.23*c; h = 0.143; r = 0.193; }
        h *= 0.77+0.27*c;
        if (side>0.0 || z>3.7) { h *= 0.693; }
        vec3 tip = root+vec3(0.226*(c-0.5)-0.137*side+current*0.11*sin(2.0*t+x+z),h,0.11*sin(41.17*b));
        if (pixel.x < 1.0) { return vec4(root,0.238*r); }
        return vec4(tip,r);
    }
    if (i < 480.0) {
        float r = 0.414+2.454*sq(a);
        float phase = 86.017*b+2.91*a;
        float angle = phase+t+0.227*sin(phase+2.0*t);
        float y = 4.171+0.501*r*sin(angle)+0.229*(c-0.5);
        float x = 5.631+r*cos(angle);
        float z = 12.283+0.361*r*sin(angle)+0.573*(b-0.5);
        vec3 axis = normalize(vec3(-sin(angle),0.597*cos(angle),0.361*cos(angle)));
        float size = 0.071+0.153*c;
        vec3 center = vec3(x,y,z);
        if (pixel.x < 1.0) { return vec4(center-axis*size,size); }
        return vec4(center+axis*size,size);
    }
    float j = floor((i-480.0)/6.0);
    float z = 9.71+2.67*j;
    float group = 4.0*fract(0.5*j)-1.0;
    float x = group*(5.071+z*0.163+1.973*hashCell(vec2(j,16.0)));
    x += 2.13*(c-0.5);
    if (j == 0.0) { x = -6.517+1.14*(a-0.5); }
    if (j == 1.0) { x = 9.731+0.714*(a-0.5); }
    float h = (0.91+4.41*b)*vents;
    if (fract((i-480.0)/6.0) < 0.01) { h = (2.97+2.391*c)*vents; }
    vec3 start = vec3(x,-1.51,z+2.41*(a-0.5));
    vec3 end = start+vec3(0.417*(b-0.5),1.511+h,0.0);
    if (pixel.x < 1.0) { return vec4(start,0.173+0.537*a); }
    return vec4(end,0.087+0.097*c);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

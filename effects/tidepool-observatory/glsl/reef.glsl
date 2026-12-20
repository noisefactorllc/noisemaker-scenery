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
uniform float revolve;
uniform float tide;
uniform float basalt;
uniform float rain;
uniform float patina;
uniform float ember;
uniform float storm;
uniform highp sampler2D bedTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}




float tauTime() { return 6.28318530718*fract(time); }
float seaLevel() { return 0.079*(tide-0.5)+0.013*sin(tauTime()*2.0); }

vec4 atlas(vec2 p) {
    vec2 cell = ((p+vec2(7.0,1.0))/vec2(14.0,15.0))*768.0-vec2(0.5);
    vec2 q = clamp(cell,vec2(0.0),vec2(766.991));
    ivec2 a = ivec2(q);
    vec2 f = fract(q);
    vec4 x = mix(texelFetch(bedTex,a,0),texelFetch(bedTex,a+ivec2(1,0),0),f.x);
    vec4 y = mix(texelFetch(bedTex,a+ivec2(0,1),0),texelFetch(bedTex,a+ivec2(1,1),0),f.x);
    return mix(x,y,f.y);
}

// Each mussel bed hugs the sampled rock height. A cluster's envelope
// is formed from actual ellipsoid extents, including the tide line.
vec4 draw(vec2 pixel) {
    int i = int(pixel.x);
    float k = float(i);
    float j = float(i%80);
    float bedId = floor(k/80.0);
    float u = hashCell(vec2(k,11.0));
    float v = hashCell(vec2(k,97.0));
    float r = hashCell(vec2(k,39.0));
    float t = tauTime();
    float az = j*2.39996+0.19*r;
    float ring = 0.039*sqrt(j);
    vec2 base = vec2(-0.631-1.17*hashCell(vec2(bedId,13.0)),1.411+bedId*0.351);
    if (bedId>8.5) { base = vec2(1.311+0.73*hashCell(vec2(bedId,3.0)),1.611+(bedId-9.0)*0.57); }
    if (bedId>=13.0) { base = vec2(-0.131-0.091*(bedId-13.0),1.791+0.641*(bedId-13.0)); }
    vec2 q = base+ring*vec2(cos(az),sin(az))*vec2(0.731,1.0);
    float height = atlas(q).x;
    vec3 p = vec3(q.x,height-0.0051,q.y);
    float radius = 0.0091+0.021*u*u;
    float kind = step(0.47,v);
    vec3 axis = normalize(vec3(0.77*cos(az),1.0,0.97*sin(az)));
    float len = radius*(2.391-1.57*kind);
    if (bedId>=13.0) {
        float phi = j*2.39996;
        float drift = 0.217*sin(t+phi)+0.11*cos(2.0*t-bedId);
        vec2 head = base+vec2(0.061*cos(bedId),0.073*sin(bedId));
        float y = max(atlas(head).x-0.031,seaLevel()-0.069);
        axis=normalize(vec3(cos(phi)+drift,0.83+0.91*v,sin(phi)));
        p=vec3(head.x,y,head.y)+axis*0.039;
        len=0.039+0.059*u;
        radius=0.005+0.0037*v;
        kind=2.0;
    }
    if (pixel.y<1.0) { return vec4(p+axis*len*0.53,radius); }
    if (pixel.y<2.0) { return vec4(axis,len); }
    return vec4(abs(axis)*len+vec3(radius),kind);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

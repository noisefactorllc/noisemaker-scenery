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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float curl;
uniform float pulse;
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

float sq(float a) { return a*a; }

float bell(float x) { return exp(-x*x); }

// Unroll a scalloped limestone gallery around its longitudinal axis.
// Store a radius, translucency, iron stain and cavity mask. Distance
// between stations increases toward the deep blue opening.
vec4 draw(vec2 pixel) {
    float angle = (pixel.x-1.0)*0.0122718463-1.57079633;
    float z = sq((pixel.y-1.0)/166.0)-1.63;
    vec2 n = vec2(cos(angle),sin(angle));
    vec2 p = vec2(angle*4.31,z);
    vec2 u = p+0.623*vec2(noise2(p*0.83),noise2(vec2(7.3)+p*0.76));
    float fluted = fbm(u*vec2(0.921,0.516));
    float pocket = noise2(u*vec2(2.13,1.67)+vec2(fluted*2.13));
    float crevasse = abs(noise2(p*vec2(0.973,0.83)+vec2(2.26*fluted))-0.483);
    float grit = noise2(p*11.71+vec2(pocket*1.82));
    float throat = 0.5+0.5*cos(1.331*z+0.47*n.x+1.94*fluted);
    float ledge = bell((n.y+0.618+0.196*fluted)*6.1);
    float pore = smoothstep(0.607,0.837,pocket+0.131*grit);
    float vault = 3.782+1.13*throat+0.39*cos(3.0*angle+0.651*z);
    vault -= 1.07*ledge*(0.536+0.26*sin(z*1.43+2.61*n.x));
    vault += 1.128*(fluted-0.51)+0.326*pore+0.451*sqrt(crevasse)+0.061*grit;
    vault += 0.223*n.x*bell((z-3.32)*0.441);
    // The roof scallops in bays, with a raised lip at each wet joint.
    float lip = cos(1.056*z+0.691*n.x+0.553*n.y+0.791*fluted);
    float rim = smoothstep(0.553,0.97,lip)*smoothstep(3.1,11.3,z);
    vault -= (0.29+0.873*rim)*smoothstep(7.1,12.1,z);
    vault -= 0.371*rim*smoothstep(0.41,0.72,n.y);
    return vec4(max(2.1,vault),fluted,crevasse,pore);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

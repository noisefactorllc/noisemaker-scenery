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
uniform float ochre;
uniform float torch;
uniform float karst;
uniform float skylight;
uniform float embers;
uniform float pools;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}



float sat(float a) { return clamp(a,0.0,1.0); }

float bell(float x) { return exp(-x*x); }
float cellAt(float x, float d) { return (fract(x/d+0.5)-0.5)*d; }

float tile(vec2 p, float size) {
    vec2 l = floor(p);
    vec2 f = fract(p);
    f *= f*(vec2(3.0)-2.0*f);
    vec2 a = l-floor(l/size)*size;
    vec2 b = a+vec2(1.0);
    b -= floor(b/size)*size;
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}
float mineral(vec2 p, float size) {
    vec2 v = vec2(p*size/12.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

// A section along the gallery. X samples the wall by elevation or
// the pool bed and roof by lateral position. Z wraps down the passage.
vec4 draw(vec2 pixel) {
    float z = pixel.y/64.0;
    float y = pixel.x/84.0;
    float x = y-2.7;
    vec2 p = vec2(y,z);
    float ebb = mineral(p,3.0);
    float fold = mineral(p+vec2(0.0,ebb),11.0);
    vec2 q = p+vec2(0.237*fold,0.27*ebb);
    float fracture = abs(mineral(q,21.0)-0.471);
    float grit = mineral(q,91.0);
    float relief = 0.791+0.39*karst;
    float ripple = pow(0.461+0.461*sin(29.0*y+11.7*fold),3.0);
    float ribs = pow(tile(vec2(0.49*y+0.37*fold,14.0*z+ebb),168.0),3.7);
    float foot = bell((y-0.33)*1.71);
    float brow = smoothstep(2.69,4.37,y);
    float bulge = 0.59*foot+1.11*brow;
    float wall = 4.037-relief*(0.93*ebb+0.371*fold+0.231*fracture+0.079*grit);
    wall -= bulge*(0.39+1.37*fold+0.217*ribs+0.119*ripple);
    wall += 0.491*bell(cellAt(z-7.1,12.0)*0.73);
    vec2 st = vec2(x,z);
    float rippleFloor = mineral(st,23.0);
    float slab = tile(st*2.25,27.0);
    float rocks = smoothstep(0.49,0.81,slab+0.331*rippleFloor);
    float bank = smoothstep(0.371,1.751,abs(x-1.131));
    float bed = -0.471+0.39*rippleFloor+0.27*bank+0.31*smoothstep(0.531,0.871,slab)*rocks;
    bed += 0.101*grit+0.171*fracture;
    float roof = 4.97-1.417*mineral(st,7.0)-0.413*fold-0.231*grit;
    float mineralRim = bell((x-1.731)*1.671);
    float teeth =  pow(sat(tile(st*5.5,66.0)),7.0);
    roof -= (0.47+0.73*karst)*teeth;
    roof += 2.47*bell((x-0.31)*1.11);
    float drapery = tile(vec2(0.47*x+fold*0.39,13.0*z),156.0);
    roof -= mineralRim*(0.311+1.371*pow(drapery,3.0));
    // Water feeding a fracture line grows pendant, fluted columns along
    // the lip. Keep the tapered tip part of the traced roof profile.
    float u = z*4.0;
    float k = floor(u);
    float salt = hashCell(vec2(k,19.0));
    float reach = hashCell(vec2(k,71.0));
    float lip = 1.37+0.31*cos(1.57079633*z)+0.39*salt;
    vec2 dist = vec2(x-lip,0.25*(fract(u)-0.5));
    float spike = sat(length(dist)/0.131);
    float origin = 2.291+0.811*reach;
    float tip = origin+(0.91+0.211*salt)*sqrt(spike)+0.271*spike+0.037*grit;
    float tooth = mix(tip,roof,smoothstep(0.53,0.97,spike));
    roof = min(roof,tooth);
    return vec4(wall,bed,max(2.21,roof),grit);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform highp sampler2D faunaTex;
out vec4 fragColor;

float tau() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = tau();
    float z = 3.091*approach-0.49;
    float x = 0.964*(travel-0.29)+0.137*sin(2.0*t)-0.101*z;
    return vec3(x,0.931+0.672*altitude+0.057*sin(3.0*t),z);
}
float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}
float sq(float a) { return a*a; }
float spine(float z) {
    return 3.931*cos(0.143*z+0.271)-2.031;
}
float trench(float z) {
    return -0.024*z+0.127*sin(1.237*z);
}
// The quarter ellipse is contained in a chain of chords expanded
// by their sagitta, the blade width and the furthest hit tolerance.
// Project the shear along with the thickness onto each tile plane.
float archMask(vec2 lo, vec2 hi, vec3 eye) {
    uint mask = 0u;
    for (int i = 0; i < 24; i++) {
        float f = float(i);
        float k = float(i/2);
        float side = fract(f*0.5)*4.0-1.0;
        float a = hashCell(vec2(f,22.0));
        float b = hashCell(vec2(f,32.0));
        float z = 3.411+3.71*k+0.461*b;
        if (i == 0) { z -= 0.547; }
        if (i == 1) { z += 1.439; }
        float bend = 0.114*(a-0.5);
        float lean = 0.269+0.264*b;
        float shrink = 1.0-0.029*k;
        float r = 0.274+0.136*a;
        if (i == 0) { r = 0.493; }
        float x = spine(z)*0.627;
        float shatter = 0.131+0.626*sq(a);
        if (i == 0) { shatter = 0.113; }
        if (i == 1) { shatter = 0.711; }
        if (i == 2) { shatter = 0.159; }
        if (i == 3) { shatter = 0.318; }
        vec4 shape = vec4(shrink*(3.49+0.671*a),shrink*(3.861+0.416*b),shatter,r*shrink);
        vec2 shear = vec2(bend,lean);
        vec3 origin = vec3(x,trench(z)-0.231,z)-eye;
        vec2 arm = vec2(side*shape.x,shape.y);
        float width = shape.w*1.39+0.11;
        float span = 1.117*shape.w+width*(abs(bend)+lean);
        vec2 low = vec2(width)+abs(lo)*span;
        vec2 high = vec2(width)+abs(hi)*span;
        vec2 v = vec2(1.0,0.0);
        vec3 p = origin+vec3(arm.x,0.0,arm.x*bend);
        for (int j = 0; j < 5; j++) {
            v = 0.9510565163*v+0.3090169944*vec2(-v.y,v.x);
            vec2 tip = arm*v;
            vec3 q = origin+vec3(tip,dot(tip,shear));
            vec2 fromEdge = max(p.xy-lo*p.z,q.xy-lo*q.z)+low;
            vec2 toEdge = max(hi*p.z-p.xy,hi*q.z-q.xy)+high;
            if (min(min(fromEdge.x,fromEdge.y),min(toEdge.x,toEdge.y)) >= -0.0001) {
                mask = mask | (1u << uint(i));
                break;
            }
            if (v.x < shape.z) { break; }
            p = q;
        }
    }
    return float(mask);
}

// Conservative local bounds around the centrum, transverse processes
// and dorsal blade in each segment. Keep the original march steps in
// every partly visible tile, even where the plane crosses the eye.
vec2 spineExtent(vec2 lo, vec2 hi, vec3 eye) {
    float first = 101.0;
    float last = -1.0;
    for (int i = 0; i < 31; i++) {
        float id = float(i)-1.0;
        float z = (id+0.5)*1.138;
        if (z+0.57 < eye.z) { continue; }
        vec3 c = vec3(spine(z),trench(z)+0.037+0.057*cos(z*0.918),z)-eye;
        for (int j = 0; j < 2; j++) {
            vec2 mid = c.xy+vec2(0.0,0.017);
            vec2 r = vec2(1.451,0.611);
            if (j==1) { mid.y += 0.861; r = vec2(0.689,0.581); }
            vec2 lower = mid-lo*c.z+r+0.57*abs(lo);
            vec2 upper = hi*c.z-mid+r+0.57*abs(hi);
            if (min(min(lower.x,lower.y),min(upper.x,upper.y)) >= -0.0001) {
                first = min(first,c.z-0.571);
                last = max(last,c.z+0.571);
            }
        }
    }
    return vec2(first,last);
}
vec4 draw(vec2 pixel) {
    int page = int(floor(pixel.x/96.0));
    vec2 lo = (floor(pixel)-vec2(96.0*float(page)+48.0,40.0))*0.03125;
    vec2 hi = lo+vec2(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    vec2 a = sqrt(vec2(1.0)+lo*lo);
    vec2 b = sqrt(vec2(1.0)+hi*hi);
    vec4 bins = vec4(0.0);
    vec3 eye = camera();
    if (page == 6) { return vec4(archMask(lo,hi,eye),spineExtent(lo,hi,eye),0.0); }
    for (int k = 0; k < 4; k++) {
        uint bits = 0u;
        for (int j = 0; j < 24; j++) {
            int i = page*96+k*24+j;
            vec4 root = texelFetch(faunaTex,ivec2(0,i),0);
            vec3 r = root.xyz-eye;
            vec3 s = texelFetch(faunaTex,ivec2(1,i),0).xyz-eye;
            float width = 1.36*root.w;
            if (i < 192) { width = root.w*9.12; }
            vec2 below = max(r.xy-lo*r.z,s.xy-lo*s.z)+a*width;
            vec2 above = max(hi*r.z-r.xy,hi*s.z-s.xy)+b*width;
            if (min(min(below.x,below.y),min(above.x,above.y)) >= -0.0001) {
                bits = bits | (1u << uint(j));
            }
        }
        bins[k] = float(bits);
    }
    return bins;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

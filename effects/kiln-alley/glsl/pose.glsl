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
uniform float heat;
uniform float glaze;
uniform float focus;
uniform float motes;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}




// Store the local frame and the surface key once per solid.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718*fract(time);
    float g = floor(pixel.y/8.0);
    float j = floor(pixel.y)-g*8.0;
    float a = hashCell(vec2(g,j));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    vec3 center = vec3(0.0);
    vec3 direction = vec3(0.0,1.0,0.0);
    vec3 extent = vec3(0.0);
    float yaw = 0.0;
    key = 1.0;
    if (g<6.0) {
        float z = 1.791+g*2.671;
        float h = z*0.117;
        if (j<2.0) {
            center = vec3(1.361+1.011*j,1.419+h,z+1.261);
            if (g==0.0 && j==0.0) { center.x = 2.27; }
            extent = vec3(0.079,1.551,0.091);
        } else if (j<5.0) {
            center = vec3(1.931,h+0.369+0.689*(j-2.0),z);
            extent = vec3(0.471,0.047,1.337);
            if (g==0.0) { center.x = 2.131; extent.x = 0.241; }
        } else if (j==5.0) {
            center = vec3(1.71,h+2.839,z);
            direction = vec3(-0.43,1.0,0.0);
            extent = vec3(0.989,0.097,1.361);
            key = 2.0;
        } else if (j==6.0) {
            center = vec3(2.481,h+1.611,z);
            extent = vec3(0.093,1.891,1.337);
        } else {
            center = vec3(1.791,h+0.019,z);
            extent = vec3(0.871,0.319,1.337);
            key = 3.0;
        }
    } else if (g==6.0) {
        float stackId = floor(j/4.0);
        float stage = j-4.0*stackId;
        float z = 9.761+5.971*stackId;
        float top = 4.951+0.117*z+0.811*stackId;
        float w = 0.451-0.079*stage;
        center = vec3(-3.711-0.417*stackId,top-3.278+1.25*stage,z);
        extent = vec3(w,0.629,w);
        if (stage==3.0) {
            center.y = top-0.089;
            extent = vec3(0.399,0.089,0.399);
        }
        key = 3.0;
    } else {
        float id = g-7.0;
        float z = 16.819+3.971*id;
        vec3 site = vec3((4.071-0.431*id)*side,0.117*z-0.21+id*0.471,z);
        if (j<2.0) {
            center = site+vec3(0.0,0.911+1.411*j,0.0);
            extent = vec3(2.631-0.411*j,1.411-0.31*j+(1.0-j)*0.451*id,1.871);
            key = 4.0;
        } else if (j<4.0) {
            float dir = 2.0*j-5.0;
            center = site+vec3(dir*1.417,3.311,0.0);
            extent = vec3(1.821,0.149,2.491);
            direction = vec3(dir*0.437,1.0,0.0);
            key = 2.0;
        } else if (j<7.0) {
            center = site+vec3((j-5.0)*1.719,1.491,-1.891);
            extent = vec3(0.071,1.911,0.091);
        } else {
            center = site+vec3(0.0,1.719,0.0);
            extent = vec3(2.491,0.071,2.011);
            key = 2.0;
        }
    }

    vec3 axis = normalize(direction);
    vec3 right = normalize(cross(axis,vec3(sin(yaw),0.0,cos(yaw))));
    vec3 front = cross(right,axis);
    if (pixel.x < 1.0) { return vec4(center,key); }
    if (pixel.x < 2.0) { return vec4(right,extent.x); }
    if (pixel.x < 3.0) { return vec4(axis,extent.y); }
    return vec4(front,extent.z);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

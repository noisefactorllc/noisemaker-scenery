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
uniform float turquoise;
uniform float sunlight;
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
    float g = floor(pixel.y/16.0);
    float j = floor(pixel.y)-g*16.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    vec3 center = vec3(0.0);
    vec3 direction = vec3(0.0,1.0,0.0);
    float yaw = 0.0;
    vec3 extent = vec3(0.0);
    key = 1.0;
    if (g<9.0) {
        float tier = floor(g/3.0);
        float k = g-tier*3.0;
        float z = 16.731+2.141*k;
        float y = 3.211*tier;
        float lane = floor(j/3.0)-1.5;
        float stage = j-3.0*floor(j/3.0);
        center = vec3(lane*2.526,y+0.951,z+0.051);
        extent = vec3(0.121,0.971,0.19);
        if (stage==1.0) {
            center.y = y+0.171;
            extent = vec3(0.267,0.191,0.311);
        } else if (stage==2.0) {
            center.y = y+1.881;
            extent = vec3(0.249,0.281,0.291);
        }
        if (j==12.0) {
            center = vec3(0.0,y+3.111,z+0.911);
            extent = vec3(4.141,0.101,1.479);
        } else if (j==13.0) {
            center = vec3(0.0,y+2.967,z+0.891);
            extent = vec3(3.979,0.057,1.239);
        } else if (j==14.0) {
            center = vec3(0.0,y+3.279,z+0.871);
            extent = vec3(4.031,0.077,1.311);
        } else if (j==15.0) {
            center = vec3(0.0,y+3.701,z-0.391);
            extent = vec3(3.971,0.047,0.061);
        }
    } else if (g<12.0) {
        float tier = g-9.0;
        center = vec3((j-7.5)*0.521,3.531+3.211*tier,16.341);
        extent = vec3(0.053,0.219,0.063);
        if (int(j)%5==0) { extent.x=0.117; }
        key = 3.0;
    } else if (g==12.0) {
        float level = floor(j/8.0);
        float id = j-8.0*level;
        center = vec3(-3.817,1.171+id*0.271+2.117*level,3.791);
        extent = vec3(0.171,0.191,0.231);
        if (id==0.0 || id>5.0) { extent += vec3(0.071,0.0,0.077); }
        yaw = 0.319;
    } else if (g==13.0) {
        float level = floor(j/8.0);
        float id = min(5.0,j-8.0*level);
        center = vec3((2.0*level-1.0)*(5.471+floor(id/2.0)*1.191),2.931+floor(id/2.0)*2.691,10.0);
        extent = vec3(0.131,0.081,11.19);
        if (int(j)%2==1) { center.y -= 0.161; extent.x=0.103; }
    } else if (g==14.0) {
        center = vec3(0.211,3.961,3.891);
        extent = vec3(4.271,0.131,0.181);
        if (j==1.0) {
            center = vec3(4.179,1.921,3.891);
            extent = vec3(0.161,1.931,0.191);
        } else if (j>1.0) {
            float side = 2.0*floor((j-2.0)/7.0)-1.0;
            float k = float(int(j-2.0)%7);
            center = vec3(0.187+side*(3.891-0.099*k),3.141+0.109*k,3.891);
            extent = vec3(0.271+0.101*k,0.059,0.271);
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

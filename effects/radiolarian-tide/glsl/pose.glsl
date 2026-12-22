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
uniform float spines;
uniform float swell;
uniform highp sampler2D crownTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float spinOf(float group,float layer) {
    float side = 2.0*step(0.25,fract(0.5*group))-1.0;
    float phase = 6.28318531*fract(time);
    float spin = side*phase;
    if (layer<0.8) { spin = -spin+1.97; }
    if (layer<0.5) { spin = 2.0*side*phase-1.27; }
    return spin+0.713*group;
}

// Store the local frame and the surface key once per solid.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718*fract(time);
    float g = floor(pixel.y/32.0);
    float j = floor(pixel.y)-g*32.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float c = hashCell(vec2(g,j+45.0));
    float key = a;

    float z = 6.14+g*2.51;
    float r = 0.431+0.435*seed;
    float x = (hashCell(vec2(g,4.0))-0.5)*z*1.47;
    if (g == 0.0) { r = 1.473; x = 2.519; }
    if (g == 1.0) { x = -0.123; r = 0.987; }
    if (g >= 2.0) { z += 5.51; }
    if (g == 2.0) { x = -2.31; }
    if (g == 3.0) { x = 16.81; }
    if (g == 4.0) { x = 0.37; }
    if (g == 7.0) { x = 24.91; }
    float theta = j*2.39996+0.21*g;
    float h = (j-0.5)*0.06451613-1.0;
    float m = sqrt(max(0.0,1.0-h*h));
    vec3 direction = vec3(m*cos(theta),h,m*sin(theta));
    float yaw = theta;
    if (j>0.0) {
        // Select a nearby silica junction in the unrotated atlas, so
        // every quill stays bonded to a moving outer strut.
        float best = -2.0;
        vec2 angles = vec2(theta,asin(h));
        vec2 socket = angles;
        for (int k = 0; k<57; k++) {
            float u = float(k);
            float radius = 0.039*sqrt(u);
            vec2 pt = angles+vec2(cos(u*2.39996)/max(0.25,m),sin(u*2.39996))*radius;
            if (abs(pt.y)>1.55) { continue; }
            ivec2 ij = ivec2(floor(pt*122.2309963+vec2(384.0,192.0)));
            ij.x = (ij.x+768)%768;
            vec4 node = texelFetch(crownTex,ij,0);
            float score = node.y-2.17*radius*radius-19.7*max(0.0,node.x);
            if (score>best) {
                best = score;
                socket = (vec2(ij)+vec2(0.5)-vec2(384.0,192.0))/122.2309963;
            }
        }
        yaw = socket.x-spinOf(g,1.0);
        direction = vec3(cos(yaw)*cos(socket.y),sin(socket.y),sin(yaw)*cos(socket.y));
    }
    if (j == 0.0) { direction = vec3(0.0,1.0,0.0); }
    vec3 center = vec3(x+0.27*cos(t+g),r+0.97+0.51*swell*sin(2.0*t+g),z);
    if (g==1.0) { center.y += 3.71; }
    if (g >= 2.0) { center.y += 0.21+seed*6.31; }
    vec3 extent = vec3(r);
    if (j > 0.0) {
        float reach = 0.19+0.48*spines+0.28*a;
        float seat = 0.5*max(0.0,reach-0.23*spines-0.221);
        center += direction*r*(1.03+0.23*spines+seat);
        extent = r*vec3(0.0131+0.0091*c,reach-seat,0.0159);
        key = 2.0;
    }

    vec3 axis = normalize(direction);
    vec3 right = normalize(cross(axis,vec3(-sin(yaw),0.0,cos(yaw))));
    vec3 front = cross(right,axis);
    if (pixel.x < 1.0) { return vec4(center,key); }
    if (pixel.x < 2.0) { return vec4(right,extent.x); }
    if (pixel.x < 3.0) { return vec4(axis,extent.y); }
    return vec4(front,extent.z);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

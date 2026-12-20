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



float sat(float a) { return clamp(a,0.0,1.0); }

float turnTime() { return fract(time)*6.28318530718; }
float gradeY(float z) { return 0.117*z; }
vec3 camera() {
    float t = turnTime();
    float z = -0.107+1.317*(approach-0.5)+0.113*sin(2.0*t);
    return vec3(0.517+0.651*(travel-0.5),1.117+0.411*(altitude-0.5)+gradeY(z),z);
}

// Radiused split timber, pot handles and autumn branches in camera space.
vec4 draw(vec2 pixel) {
    int groupId = int(pixel.y)/2;
    int i = int(pixel.x);
    float k = float(i);
    float g = float(groupId);
    float v = floor(pixel.y)-2.0*g;
    float t = turnTime();
    float a = hashCell(vec2(k,g));
    float b = hashCell(vec2(k,g+43.0));
    float c = hashCell(vec2(k,g+91.0));
    float r = 0.0;
    vec3 p = vec3(0.0);
    if (groupId==0) {
        if (i<24) {
            float angle = ((k+v)/24.0-0.5)*4.89;
            p = vec3(1.439,1.191,2.041)+vec3(0.191*sin(angle),0.213*cos(angle),-0.037*sin(angle));
            r = 0.0341;
        } else {
            float u = float((i-24)%14);
            float pile = floor((k-24.0)/14.0);
            float z = 5.597+3.371*pile+(float(int(u)%3)-1.0)*0.181;
            float layer = floor(u/3.0);
            p = vec3(-1.84+0.691*v+0.179*c-0.053*layer,gradeY(z)+0.099+layer*0.151+v*0.061*(a-0.821),z+0.13*(b-0.5)*v);
            r = 0.069+0.031*a;
        }
    } else if (groupId<3) {
        float unit = float(i%10);
        float block = floor(k/10.0);
        float z = 2.891+block*2.671;
        if (groupId==1) {
            p = vec3(2.551-1.771*v,2.739+0.117*(z-1.10)+v*(-0.737)-0.047*sin(3.14159*v),z-unit*0.261);
            p.y += 0.371;
            r = 0.057;
            if (block>=6.0) {
                float slot = 1.0+floor(unit/2.0);
                float rackZ = 1.791+slot*2.671;
                float span = 1.214-2.428*(unit-2.0*floor(unit/2.0));
                float shelf = 0.369+0.689*(block-5.0);
                p = vec3(2.389-0.211*v,0.117*rackZ+shelf-0.361*(1.0-v),rackZ+span);
                r = 0.031;
            }
        } else {
            float house = floor(k/20.0);
            float rid = float(i%10)-4.5;
            float side = 1.0-4.0*fract((house+7.0)*0.5);
            float slope = -1.0+float((i%20)/10)*2.0;
            float z = 16.819+3.971*house;
            float ridge = (4.071-0.431*house)*side;
            float h = 0.117*z-0.21+house*0.471;
            float span = rid*0.311;
            p = vec3(ridge+slope*(1.417+span),h+3.171-0.437*span,z-2.23+4.51*v);
            r = 0.071;
        }
    } else if (groupId<11) {
        // A fork carries many short sprays. The gust displacement is shared at each joint.
        float u = (g-3.0)/8.0;
        vec3 base = vec3(2.611,1.191,6.261);
        vec3 elbow = vec3(1.413,3.891,6.391);
        vec3 aim = vec3(-0.947+2.161*u,3.611+0.631*u,5.371+1.21*cos(16.371*u));
        float unit = floor((k-2.0)/13.0);
        vec3 branch = mix(elbow,aim,0.511+unit*0.091);
        vec3 tip = branch+vec3(0.319*cos(unit*11.71+g)-0.197,0.331*sin(unit*3.91+g),0.431*cos(unit+g));
        if (i==0) {
            p = mix(base,elbow,v);
            r = 0.171-0.071*v;
        } else if (i==1) {
            p = mix(elbow,aim,v);
            r = 0.071-0.049*v;
        } else if ((i-2)%13==0) {
            p = mix(branch,tip,v);
            r = 0.026-0.021*v;
        } else {
            p = mix(branch,tip,0.191+0.811*a)+v*vec3(0.259*cos(b*6.28),0.367*(c-0.617),0.271*sin(b*6.28));
            r = mix(0.019,0.053,v)*(0.631+0.431*b);
        }
        float wave = 0.071*sin(t*2.0+p.z*1.711)+0.042*sin(t*3.0+p.x*2.361);
        p.x += wave*sat((2.61-p.x)*0.711);
    } else {
        float z = 1.471+8.311*a;
        float x = mix(0.731,1.291,c);
        if (i%2==0) { x = -1.681+0.891*c; }
        p = vec3(x+v*0.133*cos(k),gradeY(z)+0.051,z+v*0.133*sin(k));
        r = 0.016+0.019*b;
    }
    return vec4(p-camera(),r);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

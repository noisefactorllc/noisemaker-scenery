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

float tau() { return 6.28318530718*fract(time); }
float driftX(float z) {
    return 0.312*z-1.328*sin(z*0.267)-0.43+0.251*sin(0.743*z);
}

// Each crown anchors a spiral of roots behind the ceiling, flares
// outward and trails into an individual gravity-drawn pendant.
vec4 draw(vec2 pixel) {
    float row = floor(pixel.y);
    float groupId = floor(row/48.0);
    float k = row-groupId*48.0;
    float t = tau();
    float rnd = hashCell(vec2(row,89.0));
    float key = hashCell(vec2(row,59.0));
    float r = sqrt((k+0.35)/48.0);
    float u = floor(pixel.x)/16.0;
    float angle = 2.3999632*k+1.41*groupId+0.32*rnd;
    float z = 5.312+max(groupId-2.0,0.0)*3.42;
    float x = driftX(z)+1.73*cos(groupId*2.73);
    if (groupId<0.5) { x = -1.843; z = 4.39; }
    if (groupId==1.0) { x = -1.104; z = 5.96; }
    if (groupId==2.0) { x = -3.211; z = 6.88; }
    float spread = 0.427+1.007*sin(1.853*u);
    float sway = 0.43+0.841*curl;
    float roll = 3.236*u-t+0.86*groupId;
    float az = angle+0.42*cos(3.6*u+0.31*groupId)+0.19*sin(roll);
    float height = 0.43+1.331*rnd+1.079*r+0.092*sin(roll*2.0);
    float y = mix(6.11,height,u);
    x += (0.481*r*spread*cos(az)+sway*(0.65*sin(roll)+0.374*sin(9.3*u+2.0*t+groupId)))*smoothstep(0.0,0.48,u);
    x += 0.081*sin(11.14*u+1.47*angle+t)*u;
    z += 0.599*r*sin(angle)+0.267*key+0.181*u*cos(2.0*t+key*4.0);
    return vec4(x,y,z,key);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

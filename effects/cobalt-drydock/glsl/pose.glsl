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
uniform float weathering;
uniform float rain;
uniform float focus;
uniform float lamps;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}



float sq(float a) { return a*a; }


// The inboard ends of the shores and the shell use this same quadratic section.
float skin(float y, float z) { return 0.657+0.041*sq(y-7.919)+0.00141*sq(z-22.51); }
float spacing(float i) { return 7.117+4.611*i; }
vec3 lamp(float i) { return vec3(-3.611,4.731,spacing(i*2.0)+0.411); }
// Store the local frame and the surface key once per solid.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718*fract(time);
    float g = floor(pixel.y/8.0);
    float j = floor(pixel.y)-g*8.0;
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
    if (g<13.0) {
        float z = spacing(g);
        float h = 4.897+0.157*cos(2.117*g);
        vec3 anchor = vec3(-2.917,0.151,z);
        vec3 shoe = vec3(skin(h,z)+0.157,h,z);
        vec3 base = vec3(-1.817,0.189,z);
        vec3 brace = mix(anchor,shoe,0.369);
        if (j<2.0) {
            vec3 p = mix(anchor,base,j);
            vec3 q = mix(shoe,brace,j);
            direction = q-p;
            center = (q+p)*0.5;
            extent = vec3(0.181-0.071*j,length(direction)*0.5,0.173-0.041*j);
        } else if (j==2.0) {
            center = shoe-vec3(0.091,0.0,0.0);
            direction = vec3(0.082*(h-7.919),1.0,0.0);
            extent = vec3(0.107,0.379,0.291);
            key = 2.0;
        } else if (j==3.0) {
            center = vec3(-2.331,0.083,z);
            extent = vec3(1.037,0.091,0.527);
            key = 2.0;
        } else if (j==4.0) {
            center = anchor+vec3(0.119,0.221,0.0);
            extent = vec3(0.323,0.261,0.241);
            direction = vec3(0.29,1.0,0.0);
            key = 2.0;
        } else if (j==5.0) {
            center = vec3(3.031,0.361,z);
            extent = vec3(1.211,0.369,0.471);
            key = 3.0;
        } else if (j==6.0) {
            vec3 heel = vec3(2.391,0.689,z);
            vec3 endP = vec3(skin(1.739,z)+0.061,1.739,z);
            center = mix(heel,endP,0.5);
            direction = endP-heel;
            extent = vec3(0.237,length(direction)*0.593,0.231);
            key = 2.0;
        } else {
            center = base;
            extent = vec3(0.27,0.19,0.269);
            key = 2.0;
        }
    } else if (g==13.0) {
        center = vec3(-5.041-0.371*min(3.0,j)-0.051*j,0.361+0.791*j,27.0);
        extent = vec3(0.981,0.411,39.0);
        key = 3.0;
    } else if (g==14.0) {
        float rail = floor(j/4.0);
        float stepId = j-rail*4.0;
        center = vec3(0.211+1.297*rail,0.013+0.019*stepId,27.0);
        extent = vec3(0.023+0.007*sq(stepId-1.5),0.018,39.0);
        key = 2.0;
    } else if (g<22.0) {
        float z = spacing((g-15.0)*2.0)+0.411;
        vec3 light = lamp(g-15.0);
        if (j==0.0) {
            center = light+vec3(-1.071,0.191,0.0);
            extent = vec3(1.231,0.051,0.047);
        } else if (j==1.0) {
            center = light+vec3(0.0,0.11,0.0);
            extent = vec3(0.199,0.089,0.173);
        } else if (j==2.0) {
            center = light;
            extent = vec3(0.139,0.077,0.117);
            key = 4.0;
        } else if (j<5.0) {
            center = vec3(-3.891,3.141,z+0.761+(j-3.0)*0.491);
            extent = vec3(0.041,3.141,0.037);
        } else {
            center = vec3(-5.491,6.347+(j-5.0)*0.461,z);
            extent = vec3(0.039,0.041,4.613);
        }
        if (key<3.0) { key=2.0; }
    } else {
        float id = g-22.0;
        vec3 origin = vec3(-6.39,9.731+1.317*id,18.311+17.719*id);
        center = origin+vec3(0.0,0.211,0.0);
        extent = vec3(0.891,0.751,0.931);
        key = 2.0;
        if (j==1.0) {
            center = origin+vec3(0.0,-0.539,0.0);
            extent = vec3(1.191,0.081,1.231);
        }
        if (j==2.0) {
            center = origin+vec3(0.0,1.019,0.0);
            extent = vec3(1.031,0.109,1.131);
        }
        if (j>2.0) {
            key = 4.0;
            center = origin+vec3(-0.621+0.31*(j-3.0),0.519,-0.933);
            extent = vec3(0.119,0.211,0.039);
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

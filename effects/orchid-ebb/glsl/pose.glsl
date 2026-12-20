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
uniform float aperture;
uniform float sway;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

// Store the local frame and the surface key once per solid.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718*fract(time);
    float g = floor(pixel.y/18.0);
    float j = floor(pixel.y)-g*18.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    float z = 5.17+g*1.93;
    float scale = 0.54+seed*0.76;
    vec3 foot = vec3(-1.74-0.21*z+2.61*sin(0.58*z),-0.23,z);
    if (g == 0.0) { foot.x = -2.11; scale = 0.87; }
    if (fract(0.5*g) > 0.0) { foot.x = 0.68*z; }
    float yaw = 0.0;
    vec3 axisY = normalize(vec3(sway*0.46*cos(t+z),1.0,-0.23));
    vec3 tip = foot+axisY*1.68*scale;
    vec3 direction = axisY;
    vec3 center = foot+axisY*0.89*scale;
    vec3 extent = vec3(0.061,1.17*scale,0.052);
    key = 2.0;
    if (j > 0.0) {
        float angle = j*2.39996+seed;
        vec3 spoke = vec3(cos(angle),0.0,sin(angle));
        float flare = 0.43+aperture*1.34+0.21*sin(t*2.0+angle);
        direction = normalize(spoke*flare+axisY+vec3(0.0,0.0,-0.43));
        yaw = 1.570796-angle;
        extent = vec3(0.41+0.24*c,0.91+0.53*a,0.074)*scale;
        center = tip+direction*extent.y*0.84;
        key = b;
        if (j >= 10.0) {
            direction = normalize(axisY+spoke*0.36+vec3(0.0,0.0,-0.36));
            float d = scale*(0.96+0.16*sin(angle*7.0));
            extent = vec3(0.014,d*1.12,0.014);
            center = tip+direction*d;
            key = 3.0;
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

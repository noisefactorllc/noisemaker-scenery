#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float sunbeams;
uniform float caustics;
uniform float coral;
uniform float clarity;
uniform float surface;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float wrapMod(float x, float m) { return x-m*floor(x/m); }

float phase() { return 6.28318530718*fract(time); }
float bend(float z) {
    float p = z*0.3490658504;
    return 0.303*sin(p)+0.188*cos(2.0*p+1.34)+0.043*sin(5.0*p);
}
vec3 camera() {
    float z = 18.0*fract(travel);
    return vec3(bend(z)+(drift-0.5)*0.93,1.837+1.13*(altitude-0.5),z);
}

// Eddies carry each shoal around a closed orbit. Orient the tapered
// silhouettes by the velocity of the orbit with independent fin beats.
vec4 draw(vec2 pixel) {
    int row = int(pixel.y);
    float bank = float(row/11);
    float id = float(row%11);
    float side = 1.0-4.0*fract(bank*0.5);
    float t = phase();
    vec2 key = vec2(bank,31.0);
    float rnd = hashCell(key);
    float offset = t+6.28*rnd;
    float seed = hashCell(vec2(id,bank+4.0));
    float a = offset+0.17*sin(3.0*t+seed*6.28);
    vec3 p = vec3(side*(1.37+0.42*sin(a)),1.29+1.21*hashCell(key+vec2(12.0))+0.25*cos(2.0*a),1.5*bank+0.46*cos(a));
    float r = 0.043+0.048*seed;
    if (id==0.0) { r = 1.58; }
    if (id>0.0) {
        p += vec3((hashCell(vec2(bank,id+18.0))-0.5)*1.38,0.92*(hashCell(vec2(id+31.0,bank))-0.5),hashCell(vec2(bank,id+29.0))-0.5);
    }
    p.z = camera().z+wrapMod(p.z-camera().z+2.0,18.0)-2.0;
    if (pixel.x<1.0) { return vec4(p,r); }
    vec3 swim = normalize(vec3(side*cos(a),-0.29*sin(2.0*a),-sin(a)+0.23*sin(t*13.0+seed*21.0)));
    return vec4(swim,seed);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

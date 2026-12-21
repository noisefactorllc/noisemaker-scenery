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
uniform float rain;
uniform float lanterns;
uniform float mist;
uniform float wind;
uniform float focus;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    uint h = (uint(int(floor(p.x*71.0+4.0)))*1597334677u) ^ (uint(int(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return float(h^(h>>16u))*2.32830643654e-10;
}

float pathX(float z) {
    float a = z*(TAU/PERIOD_Z);
    return 0.807*sin(a+0.21)-0.339*cos(2.0*a+0.32)+0.16*sin(3.0*a-1.13);
}
vec3 camera(float t) {
    float z = fract(time)*PERIOD_Z+1.46*(approach-0.5);
    float bob = 0.026*sin(4.0*t);
    return vec3(pathX(z)+0.63*(travel-0.5),1.473+0.37*(altitude-0.5)+bob,z);
}
vec4 station(float k, float side) {
    float id = wrapMod(k,4.0);
    float seed = hash21(vec2(id+6.0,side));
    float a = 0.75+0.21*seed;
    float z = (k+0.921+0.13*seed+0.11*side)*6.0;
    float offset = 1.69+0.11*seed;
    float plinth = -0.031;
    if (fract(k)>0.1) {
        offset = 1.97+0.18*seed;
        a = 0.624+0.091*seed;
        plinth = 0.019;
    }
    return vec4(pathX(z)+side*offset,0.081*sin(z*TAU/12.0)+plinth,z,a);
}

// Share every lantern's base and scale between the eye and its mirror.
vec4 draw(vec2 pixel) {
    float key = floor(camera(TAU*fract(time)).z/6.0)-2.0;
    return station(key+0.5*floor(pixel.x),2.0*floor(pixel.y)-1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float fan;
uniform float sunrise;
uniform float luster;
uniform float chop;
uniform float salinity;
uniform float motes;
uniform float focus;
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
    float g = floor(pixel.y/12.0);
    float j = floor(pixel.y)-g*12.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    // Selenite twins rise from a common foot, then fan away from the vein.
    float row = floor(g*0.5);
    float scale = 1.0+row*0.132;
    float z = 7.2+row*(4.7+0.26*row)+2.65*seed;
    float x = side*(3.91+z*0.34*seed+0.65*sin(g*1.71));
    if (g == 3.0) { x = -4.9; }
    if (g == 1.0) { x = -3.9; z = 5.91; }
    if (g == 6.0) { x = 6.1; }
    if (row > 2.0) { x = side*max(abs(x),z*(0.15+0.09*seed)+3.7)+0.052*z; }
    float radius = 0.19+0.56*seed;
    float height = (2.63+6.7*hashCell(vec2(g,91.0)))*scale;
    float spread = j/11.0;
    float lean = (0.23+fan*0.89)*(a-0.53)*spread*2.8;
    float angle = seed*6.28+j*2.4;
    float width = radius*scale*(1.14-0.9*spread)*(0.71+a*0.39);
    float lengthY = height*(1.0-spread*0.8)*(0.68+b*0.38);
    vec3 foot = vec3(x+cos(angle)*spread*scale*2.1,-width-0.3,z+sin(angle)*spread*scale*2.8);
    vec3 direction = vec3(-side*0.094+lean+0.71*(seed-0.5),1.0,0.53*(c-0.5));
    float reach = max(0.0,(abs(foot.x-0.052*z)-0.073*z-width*1.4)/lengthY);
    direction.x = side*max(direction.x*side,-reach);
    vec3 extent = vec3(width,lengthY*0.5,width*(0.37+c*0.42));
    vec3 center = foot+normalize(direction)*extent.y;
    float yaw = angle+0.34*sin(t+seed*7.0)*fan;

    vec3 axis = normalize(direction);
    vec3 right = normalize(cross(axis,vec3(sin(yaw),0.0,cos(yaw))));
    vec3 front = cross(right,axis);
    if (pixel.x < 1.0) { return vec4(center,key); }
    if (pixel.x < 2.0) { return vec4(right,extent.x); }
    if (pixel.x < 3.0) { return vec4(axis,extent.y); }
    return vec4(front,extent.z);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float traffic;
uniform float wave;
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

    float u = (g-4.0)*4.8;
    float yaw = -0.971;
    vec3 direction = vec3(0.0,1.0,0.0);
    vec3 center = vec3(u,6.39,-0.3);
    vec3 extent = vec3(2.41,0.18,2.68);
    if (j >= 1.0) {
        float slope = clamp(0.039*u,-0.84,0.84);
        float rise = 0.94+0.0195*sq(min(21.6,abs(u)))+0.11;
        if (abs(u) > 21.6) { slope = 0.0; }
        center.z = -2.79;
        if (j < 3.0) {
            center.y += rise;
            direction = vec3(0.565,slope,0.825);
            extent = vec3(0.081,2.42*sqrt(1.0+sq(slope)),0.113);
            if (j == 2.0) { center.z = 2.31; }
            key = 2.0;
        } else if (j < 10.0) {
            float dx = (j-6.0)*0.68;
            center.x += dx;
            center.y += 0.5*(rise+slope*dx);
            extent = vec3(0.032,0.5*(rise+slope*dx),0.027);
        } else {
            center.z = -0.3;
            center.y = 6.01;
            center.x += (j-10.5)*2.4;
            extent = vec3(0.11,0.27,2.74);
            if (g == 8.0 || g == 0.0) {
                center.z = -0.3+(j-10.5)*5.31;
                center.y = 7.62;
                extent = vec3(0.87,8.46,0.62);
            }
        }
    }
    center = vec3(0.565*center.x-0.825*center.z,center.y,15.2+0.825*center.x+0.565*center.z);
    if (g > 15.0) {
        // Upper and lower passenger saloons, hull, wheelhouse and mast.
        float k = g-16.0;
        direction = vec3(0.0,1.0,0.0);
        yaw = -0.31+0.18*k;
        float drift = 0.084*sin(3.0*t+k)*wave;
        center = vec3(-6.4+traffic*11.9-7.3*k,0.31+drift,13.7+11.67*k);
        extent = vec3(3.11,0.48,1.09);
        key = 3.0;
        if (j >= 1.0 && j < 5.0) {
            center.y += 0.48+0.36*j;
            extent = vec3(2.94-0.33*j,0.33,1.01-0.041*j);
            key = 4.0;
            if (fract(j*0.5) < 0.1) {
                extent = vec3(3.22-0.33*j,0.069,1.11);
                key = 5.0;
            }
        } else if (j >= 5.0) {
            float x = (j-8.0)*0.56;
            center += vec3(x*cos(yaw),1.34,-x*sin(yaw)-1.01);
            extent = vec3(0.031,0.71,0.031);
            if (j == 8.0) { center.z += 1.14; extent.y = 1.61; }
            key = 5.0;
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

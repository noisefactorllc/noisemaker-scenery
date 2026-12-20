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
uniform float filaments;
uniform float fluting;
uniform float spread;
uniform float undulation;
uniform float transmission;
uniform float dew;
uniform float veil;
uniform float focus;
uniform float aperture;
uniform float drift;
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

float phase() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }

float curl(float a, float t) {
    return 0.127*sin(5.0*a+0.331*sin(t))+0.091*cos(8.0*a-0.471)+0.061*cos(13.0*a+0.31*sin(2.0*t))+0.043*sin(21.0*a);
}
float border(float a) {
    return 2.24+0.171*sin(3.0*a-0.971)+0.089*cos(7.0*a-1.31)+0.071*sin(13.0*a+1.0);
}
float azimuth(vec2 v) { return atan(v.y,v.x+0.0000001); }

// Each primary ridge forks gradually along the arc from stalk to cap.
// Work around a closed cylinder so the angular seam has matching relief.
vec4 draw(vec2 pixel) {
    float a = pixel.x*(6.28318530718/1536.0);
    float u = pixel.y/256.0;
    vec2 ring = vec2(cos(a),sin(a));
    float bend = noise2(7.171*ring+vec2(u*2.71,0.371*u));
    float warp = noise2(21.1*ring+vec2(6.71*u));
    float f = 37.0*a+2.81*bend+0.491*sin(13.0*a+u*3.11)+0.431*warp;
    float branch = smoothstep(0.29,0.809,u+0.471*(bend-0.511)+0.23*(warp-0.47));
    float fork = 0.631+0.237*sin(23.0*a+0.417);
    float major = 1.0-smoothstep(0.017,0.381,abs(fract(f/6.28318530718)-0.5));
    float minor = 1.0-smoothstep(0.021,0.231,abs(fract(f/6.28318530718+branch*fork)-0.5));
    float gill = max(major,minor*branch);
    float vein = pow(max(0.0,cos(3.0*f+warp*3.71)),4.0);
    float width = smoothstep(0.131,0.481,u)*(1.0-smoothstep(0.931,1.0,u));
    float ridge = (0.039*gill+0.0047*vein)*width*(0.391+0.917*fluting);
    return vec4(ridge,gill,curl(a,phase()),border(a));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float pulse;
uniform float tide;
uniform float radiance;
uniform float sunlight;
uniform float coral;
uniform float particles;
uniform float focus;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

vec2 spin(vec2 p, float a) {
    return vec2(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}


float square(float a) {
    return a*a;
}

vec2 centered(vec2 pixel) {
    return (pixel-0.5*resolution)/resolution.y*max(1.0,1.16*resolution.y/resolution.x);
}

vec2 eyeShift() {
    return vec2(1.65*(travel-0.5),0.58*(altitude-0.5));
}

// Refraction patterns on the underside of the waves and their projected light.
float waveField(vec2 p, float t) {
    vec2 drift = vec2(0.45*sin(t),0.74*cos(t));
    float w = noise2(p+drift);
    w += 0.44*noise2(2.2*p+vec2(0.0,w)-drift);
    w += 0.18*noise2(5.8*p+vec2(w)-0.7*drift);
    return w;
}

vec4 draw(vec2 pixel) {
    float t = 6.2831853*fract(time);
    vec2 p = centered(pixel);
    vec2 cam = eyeShift();
    vec2 source = vec2(0.32-0.08*cam.x,0.6);
    vec2 d = p-source;
    float bright = exp(-3.8*length(d));
    float fog = noise2(3.7*p+0.14*cam+0.43*vec2(cos(t),sin(t)));
    vec3 c = vec3(0.0008,0.004,0.023)+vec3(0.0015,0.03,0.105)*(0.43+fog)*smoothstep(-0.45,0.4,p.y);
    c += vec3(0.014,0.31,0.53)*bright;
    // Compress the upper field smoothly in portrait crops so both
    // perspective projections stay below the water plane.
    float elevation = min(p.y,0.5)+0.18*(1.0-exp(-max(0.0,p.y-0.5)/0.18));
    float ray = (p.x-source.x)/(0.96-elevation);
    float f = 0.0;
    for (int i = 0; i<4; i++) {
        float k = float(i);
        vec2 q = vec2((ray+0.2*k+0.05*cam.x)*(4.6+3.1*k),k*4.5+0.38*sin(t+k));
        float w = waveField(q,t);
        f += square(max(0.0,w-0.45))+0.25*exp(-31.0*abs(w-0.83));
    }
    c += vec3(0.058,0.64,0.87)*f*(0.094+1.84*bright)*smoothstep(-0.35,0.51,p.y);
    vec2 q = vec2(2.3*p.x,1.2)/(0.74-elevation)+0.23*cam;
    float ripples = waveField(q*1.8,t);
    float shine = 0.04+0.22*ripples+exp(-21.0*abs(ripples-0.69))+exp(-43.0*abs(ripples-1.08));
    c += smoothstep(0.21,0.51,p.y)*vec3(0.12,0.83,1.15)*shine*bright*7.0;
    // Nested caustic folds sweep through the upper water. The same
    // projection is sampled by the bell's grazing reflection.
    if (p.y>0.085) {
        float lens = ripples+0.21*sin(q.x*5.41+1.8*q.y+2.0*t)+0.094*cos(q.y*6.6-q.x*2.1+t);
        float cell = min(abs(lens-0.64),abs(lens-0.99));
        float line = exp(-24.0*cell)+0.35*exp(-8.0*cell);
        float flash = square(smoothstep(0.085,0.48,p.y))*(0.29+bright*1.95);
        c += vec3(0.071,0.81,0.92)*flash*line;
    }
    c *= 0.43+0.98*sunlight;
    for (int i = 0; i<3; i++) {
        float k = float(i);
        float x = p.x+cam.x*(0.06+0.043*k);
        float distanceY = p.y+0.24+0.097*k+cam.y*0.11;
        float ridge = (noise2(vec2(x*4.5,2.8*k))-0.35)*0.24;
        ridge += (noise2(vec2(x*13.9,0.6*k))-0.65)*0.077+noise2(vec2(x*133.0,k))*0.035;
        ridge += 0.079*abs(x);
        vec3 blue = vec3(0.002,0.041,0.094)*(1.1-0.43*k)*(0.45+bright+0.65*fog);
        float summit = distanceY-ridge;
        float rim = exp(-46.0*abs(summit));
        blue += vec3(0.005,0.083,0.113)*rim*(0.19+0.48*fog+0.67*bright)*sunlight;
        c = mix(c,blue,1.0-smoothstep(0.0,0.016,summit));
    }
    return vec4(c,100.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

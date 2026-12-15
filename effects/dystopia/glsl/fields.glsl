#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

// Cache the animated terrain height and dust density in separate texture channels.
precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float approach;
uniform float altitude;
uniform float rift;
uniform float sunHeight;
uniform float dust;
uniform float wind;
uniform float ash;
uniform float unfold;
uniform float upheaval;
uniform float particles;
uniform float focus;
uniform float aperture;
out vec4 fragColor;

// Integer avalanche keeps the same masonry and rock field on both backends.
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

float strata(vec2 origin) {
    vec2 p = origin;
    float v = 0.0;
    float a = 0.52;
    for (int i = 0; i < 5; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float basin(vec2 p) {
    float phase = 6.28318530718*fract(time);
    float wave = sin(0.61*p.x+0.36*p.y-2.0*phase+1.6*sin(p.y*0.28+phase));
    float channel = abs(7.2*sin((p.x-1.85*sin(p.y*0.34)-0.055*p.y)*0.14));
    float heave = upheaval*pow(0.5+0.5*wave,4.0);
    float bed = smoothstep(0.92,6.4,channel+1.9*noise2(p*0.65));
    vec2 q = p*vec2(0.34,0.56);
    float ridge = strata(q+vec2(noise2(q*1.7),0.0));
    return 0.035*ridge+bed*((1.42+2.0*heave)*ridge*ridge-0.085+0.47*heave);
}


void main() {
    vec2 uv = gl_FragCoord.xy/768.0;
    vec2 origin = floor(vec2((travel-0.5)*72.0,(approach-0.5)*10.0)*16.0)/16.0;
    // Red stores terrain height. Green stores the drifting dust density field.
    vec2 groundPoint = origin+(uv-vec2(0.5,0.0))*48.0;
    float phase = 6.28318530718*fract(time);
    vec2 orbit = vec2(cos(phase),sin(phase));
    vec2 p = uv*vec2(24.0,16.0)-vec2(10.0,3.0);
    float billow = strata(p+0.35*vec2(noise2(p*2.1+orbit*0.2),noise2(p*1.7)));
    // Cache finer shear in the same volume slice as the broad dust banks.
    vec2 streak = p*vec2(1.9,5.8)+vec2(0.73,1.37)*(billow-0.5)+orbit*0.56;
    float gust = noise2(streak)+0.44*noise2(2.47*streak+orbit);
    fragColor = vec4(basin(groundPoint),billow,gust,1.0);
}

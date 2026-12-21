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
uniform float wind;
uniform float ember;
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

float sq(float a) { return a*a; }
vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(0.823*(travel-0.5)+0.127*sin(phase),0.933+0.274*altitude+0.21*sq(approach),1.071*(approach-0.5));
}


// A terrain slice for each camera bearing. The fire front follows a
// saddle on the middle ridge, with folded gullies facing the viewer.
float bell(float x) { return exp(-x*x); }
vec4 draw(vec2 pixel) {
    vec3 eye = camera();
    float z = 8.5+(pixel.y-0.5)*0.33;
    float x = eye.x+(pixel.x-640.0)/424.0*(z-eye.z);
    vec2 p = vec2(x,z);
    float swell = noise2(p*0.17);
    float hill = fbm(p*vec2(0.133,0.173)+vec2(0.38*swell));
    float twist = 1.29*hill+0.36*noise2(p*0.937);
    float r = abs(noise2(vec2(0.78*x+z*0.47,0.29*z)+vec2(0.94*hill))*2.0-1.0);
    float b = 1.0-abs(2.0*noise2(p*vec2(2.11,0.83)+vec2(r*0.473))-1.0);
    float gully = sq(b)*0.17+0.46*sq(r)+hill*0.38;
    float prom = smoothstep(0.073,0.48,abs(x)/z);
    float fold = 1.09+0.43*sin(0.37*x-0.17)+0.21*cos(0.149*x)+0.36*hill;
    float saddle = 32.7+2.61*sin(0.19*x)-3.71*hill;
    float middle = 3.03+0.46*sin(0.237*x-0.23)+0.53*hill+0.26*swell;
    float hilltop = 4.56+4.91*prom+1.56*sin(0.163*x-1.76)+1.04*hill;
    float crest = fold*bell((z-19.1+2.7*twist)/5.34);
    crest = max(crest,middle*bell((z-saddle)/6.91));
    crest = max(crest,hilltop*bell((z-59.7+4.0*sin(0.126*x)+1.5*hill)/13.27));
    float height = 0.31+crest+0.69*hill+gully*0.89-1.18;
    float activeFire = noise2(vec2(0.409*x,0.394*z));
    float line = saddle-1.83+0.72*hill+0.36*twist;
    float hot = bell((z-line)*1.89)*smoothstep(0.537,0.877,activeFire);
    hot = max(hot,bell((z-line)*1.31)*0.86*bell((x-4.2)*0.483)*smoothstep(0.28,0.61,noise2(vec2(1.91*x,12.7))));
    float grit = noise2(p*vec2(2.71,1.27));
    height += 0.195*sq(grit)*smoothstep(43.0,56.0,z);
    return vec4(height,hot,hill,gully);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

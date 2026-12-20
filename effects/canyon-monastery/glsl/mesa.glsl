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
uniform float erosion;
uniform float lamps;
uniform float sunlight;
uniform float haze;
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
    for (int i = 0; i < 4; i++) {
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

float bell(float x) { return exp(-x*x); }
// Cross sections through the gorge, sampled in height and distance along
// the river. The channel can undercut both banks and overhang the path.
vec4 draw(vec2 pixel) {
    float z = 13.0*exp(pixel.x*0.004212)-19.0;
    float y = pixel.y*0.15957-21.3;
    vec2 p = vec2(z,y);
    float crag = fbm(p*vec2(0.11,0.043));
    float bands = fbm(p*vec2(0.119,0.713));
    float fine = noise2(p*4.613);
    float apron = 1.0-smoothstep(-17.0,-8.61,y);
    float crest = 2.31+10.11*fbm(vec2(z*0.079,17.0));
    float revetment = 6.17*smoothstep(crest-1.461,crest+1.241,y);
    float ripple = 2.761*sin(z*0.113)+1.271*cos(z*0.211);
    float river = -9.714-0.331*z+ripple;
    float base = -20.11-0.213*z+4.891*sin(z*0.089);
    float left = base+(crag-0.51)*13.61+2.371*(bands-0.571)+0.211*fine-revetment;
    left -= smoothstep(crest+1.131,crest+3.831,y)*18.0+max(0.0,y-crest-3.831)*4.0;
    left = mix(min(left,river-1.4),river-1.417-0.817*fine-0.961*bands,apron);
    left += 48.0*smoothstep(79.0,122.0,z)*(1.0-smoothstep(crest,crest+4.0,y));
    float cutaway = fbm(vec2(z*0.17+11.4,y*0.069));
    float x = 3.571-0.307*z;
    float right = x+0.131+2.971*(cutaway-0.711)+1.701*(bands-0.517)+0.133*fine;
    right += 6.93*smoothstep(crest,crest+3.441,y);
    right += 38.0*smoothstep(crest+5.71,crest+9.31,y);
    right = mix(right,river+1.161+0.831*bands+0.071*fine,apron);
    return vec4(left,right,bands,crag);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

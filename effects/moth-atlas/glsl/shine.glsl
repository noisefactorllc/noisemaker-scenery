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
uniform float flight;
uniform float wingbeat;
uniform float silkTint;
uniform float lanterns;
uniform float mist;
uniform float ripples;
uniform float motes;
uniform float focus;
uniform highp sampler2D bedTex;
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

float polarity(float x) { return 2.0*step(0.0,x)-1.0; }

float phase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float a = phase();
    return vec3(0.179*(travel-0.5)+0.041*sin(2.0*a),0.304+0.091*(altitude-0.5)+0.018*sin(a*3.0),0.413*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.33);
    p = turn(p,0.014*sin(t));
    vec2 yz = turn(vec2(p.y,1.011),-0.231+0.023*(altitude-0.5));
    vec2 xz = turn(vec2(p.x,yz.y),0.051*(travel-0.5)-0.017*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// Angular footprint of the gill lights seen in the stream. A wider
// vertical lobe accounts for the spread of slopes across the ripples.
vec4 draw(vec2 pixel) {
    vec3 eye = camera();
    eye.y = -eye.y;
    vec2 slopes = (pixel-vec2(256.0,0.0))/vec2(213.33333,133.33333);
    float shine = 0.0;
    float fall = 0.0;
    float t = phase();
    for (int i = 0; i<64; i++) {
        vec4 head = texelFetch(bedTex,ivec2(1,i),0);
        vec3 diff = head.xyz-eye;
        float inv = 1.0/max(0.017,diff.z);
        float x = diff.x*inv-slopes.x;
        if (abs(x)>0.61) { continue; }
        float radius = texelFetch(bedTex,ivec2(0,i),0).w*inv;
        float y = diff.y*inv-slopes.y;
        float w = radius+0.029;
        float power = (0.851+0.149*sin(2.0*t+head.w*93.4))*radius/w;
        shine += power*exp(-sq(x/w)-sq(y/(0.093+radius)));
        fall += power*exp(-sq(x/(w*1.49))-sq(y/(0.231+radius)));
    }
    return vec4(shine,fall,0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

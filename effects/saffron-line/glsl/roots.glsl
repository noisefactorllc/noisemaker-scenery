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
uniform float curve;
uniform float snowline;
uniform float sunburst;
uniform float gold;
uniform float windage;
uniform float needles;
uniform float focus;
uniform highp sampler2D cutTex;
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

float clockPhase() { return 6.28318530718*fract(time); }
float lineZ() { return 48.0*fract(travel); }
float curveX(float z) {
    return 0.0043*z*z*(0.58+0.89*curve);
}
vec3 camera() {
    float t = clockPhase();
    float sway = sin(6.0*t+0.61)*0.025+sin(t*4.0)*0.037;
    return vec3(-0.218+0.38*(approach-0.5)+sway,1.34+0.51*(altitude-0.5)+0.013*sin(t*8.0),0.0);
}
vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float up = 1.0-smoothstep(0.56,1.53,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.26);
    p = turn(p,0.011*sin(4.0*t)+0.004*cos(6.0*t));
    vec2 yz = turn(vec2(p.y,1.04-0.172*up),0.066+0.023*sin(2.0*t+0.36));
    vec2 xz = turn(vec2(p.x,yz.y),0.15-0.116*up+0.048*sin(t)-0.06*(approach-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float saw(float p, float size) { return p-floor(p/size)*size; }
float ridge(float p, float width) { return exp(-sq(p/width)); }

float periodic(vec2 p, float cells) {
    vec2 q = vec2(p.x,p.y*cells/48.0);
    vec2 f = fract(q);
    f = f*f*(vec2(3.0)-2.0*f);
    vec2 a = floor(q);
    float y = saw(a.y,cells);
    float z = saw(a.y+1.0,cells);
    return mix(mix(hashCell(vec2(a.x,y)),hashCell(vec2(a.x+1.0,y)),f.x),
               mix(hashCell(vec2(a.x,z)),hashCell(vec2(a.x+1.0,z)),f.x),f.y);
}

vec4 slopeData(float x, float z) {
    vec2 g = vec2(clamp(x/0.047+271.5,0.0,638.99),16.0*(z+lineZ())-0.5);
    vec2 f = fract(g);
    int y = int(saw(floor(g.y),768.0));
    ivec2 a = ivec2(int(g.x),y);
    ivec2 b = ivec2(int(g.x),(y+1)%768);
    vec4 c = mix(texelFetch(cutTex,a,0),texelFetch(cutTex,a+ivec2(1,0),0),f.x);
    vec4 d = mix(texelFetch(cutTex,b,0),texelFetch(cutTex,b+ivec2(1,0),0),f.x);
    return mix(c,d,f.y);
}
float elevation(vec3 p) {
    return slopeData(p.x-curveX(p.z),p.z).x;
}


// Store tree axes once. Trees wrap well beyond the far fog bank and
// fall behind the eye before being recycled.
vec4 draw(vec2 pixel) {
    int id = int(floor(pixel.y));
    int row = id/24;
    float k = float(id%24);
    float seed = hashCell(vec2(k,float(row)));
    float age = hashCell(vec2(k+11.0,float(row)));
    float a = 2.0*k+0.19+1.51*age;
    float x = 2.876+seed*1.482;
    float h = 2.51+4.16*age;
    if (row == 1) { x = 4.651+seed*2.308; h *= 1.57; }
    if (row == 2) {
        x = -2.638-2.076*seed;
        h = 1.32+2.73*age;
        if (id%8 == 1) {
            x = -3.14;
            h = 7.413;
            a = 2.0*k+1.63;
        }
    }
    if (row == 3) { x = -6.711-5.03*seed; h = 3.76+2.18*age; }
    float z = saw(a-lineZ()+2.26,48.0)-2.26;
    float y = slopeData(x,z).x-0.207;
    return vec4(curveX(z)+x,y,z,h);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float sunrise;
uniform float eruption;
uniform float wind;
uniform float steam;
uniform float frost;
uniform float clarity;
uniform float ripples;
uniform float flurries;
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

float bell(float x) { return exp(-x*x); }
// Sinter builds a rounded lip just upwind of the point of overflow.
vec4 shelf(vec4 prev, vec2 q, vec2 radius, float level, vec2 key, float rough) {
    float edge = (length(q/radius)-1.0)*radius.y;
    edge += rough*0.079+0.067*key.y;
    if (edge > 1.63) { return prev; }
    float brim = level+0.053*bell(edge*4.91)+0.043*rough;
    brim -= 0.279*smoothstep(0.067,0.571,edge)+0.63*smoothstep(0.47,1.63,edge);
    float depth = 0.151+0.299*smoothstep(0.0,0.611,-edge)+0.274*smoothstep(0.44,0.99,-edge);
    float h = brim-depth*smoothstep(0.0,0.161,-edge);
    float wt = -3.0;
    if (edge < 0.043) { wt = level; }
    if (max(h,wt) < max(prev.x,prev.y)) { return prev; }
    return vec4(h,wt,edge,key.x);
}
vec2 basalt(vec2 p) {
    vec2 v = vec2(p.x,p.y*0.8660254);
    vec2 g = v/vec2(1.0,1.5);
    vec2 a = fract(g)-vec2(0.5);
    vec2 b = fract(g+vec2(0.5))-vec2(0.5);
    a.y *= 1.5;
    b.y *= 1.5;
    vec2 q = a;
    if (dot(b,b) < dot(a,a)) { q = b; }
    float k = hashCell(floor((v-q)*4.0+vec2(0.1)));
    vec2 u = abs(q);
    return vec2(k,max(u.x,dot(u,normalize(vec2(0.5,0.866)))));
}
// Log distance packs the shallowest water and the near ice crystals tightly.
vec4 draw(vec2 pixel) {
    float z = exp(pixel.y*0.0042)*3.03-7.0;
    float x = (pixel.x-480.0)*(z+7.0)*0.002931;
    vec2 p = vec2(x,z);
    float f = fbm(p*0.813);
    float a = noise2(p*2.071);
    float g = noise2(p*9.16);
    float b = noise2(p*26.71);
    float k = noise2(p*73.71);
    vec2 shift = vec2(1.331*f+0.44*g-0.753,0.777*a+0.191*b-0.516);
    vec2 q = p+shift*vec2(0.497,0.501);
    float rough = 0.301*a+0.671*g+0.467*b+0.191*k-0.776;
    float scale = (length((q-vec2(2.317,6.611))/vec2(5.161,4.161))-1.0)*4.237;
    float snow = smoothstep(0.143,0.701,f-0.087*rough);
    float h = 0.049+0.079*(f-0.5)+0.023*rough+0.009*b+0.026*snow;
    vec2 cell = p*1.31+vec2(0.177*f,0.231*a);
    vec2 id = floor(cell);
    float pick = hashCell(id);
    float seed = hashCell(id+vec2(11.0,61.0));
    vec2 uv = turn(fract(cell)-vec2(0.5)+vec2(0.27*(seed-0.5),0.29*(pick-0.5)),pick*6.283);
    uv.y *= 1.24;
    vec2 pq = abs(uv);
    float l = max(dot(pq,vec2(0.51,0.87)),max(pq.x,pq.y));
    float lid = 0.171+0.201*pick;
    float rocks = smoothstep(-0.01,0.231,min(lid-0.61*uv.x-0.047*g,(lid-l)*1.19+0.043*g));
    rocks *= smoothstep(0.31,0.51,seed)*smoothstep(0.113,0.471,scale);
    h += (0.061+0.161*pick-0.157*uv.x+0.111*rough)*rocks+0.037*smoothstep(0.711,0.96,g);
    h += (0.057+0.049*(g-0.5))*bell(8.39*scale)+0.051*(b-0.5)*bell(5.7*scale);
    float wt = -3.0;
    if (scale < 0.061) {
        wt = 0.017;
        float trough = length((q-vec2(3.247,6.591))*vec2(0.53,0.631));
        float lip = 0.119+0.206*f+0.13*a+0.113*rough;
        h -= smoothstep(-0.03,0.34,-scale)*lip;
        h -= 0.147*smoothstep(0.41,0.531,-scale)+0.131*smoothstep(0.861,0.961,-scale);
        h -= (0.056*a+0.037*rough)*smoothstep(0.0,0.39,-scale);
        h -= 0.713*(1.0-smoothstep(0.87,1.96,trough))+1.47*(1.0-smoothstep(0.69,1.217,trough));
    }
    vec4 layer = vec4(h,wt,scale,rocks);
    if (z > 6.11 && z < 31.0) {
        vec2 key = vec2(-1.0,f-0.411);
        layer = shelf(layer,q-vec2(-3.63,12.131),vec2(4.761,2.811),0.354,key,rough);
        layer = shelf(layer,q-vec2(1.231,12.714),vec2(4.014,2.651),0.374,key,rough);
        layer = shelf(layer,q-vec2(10.89,15.27),vec2(6.311,4.19),0.496,key,rough);
        layer = shelf(layer,q-vec2(-2.897,15.71),vec2(6.63,3.721),0.633,key,rough);
        layer = shelf(layer,q-vec2(3.167,16.74),vec2(3.61,3.91),0.731,key,rough);
        layer = shelf(layer,q-vec2(-4.811,19.61),vec2(6.27,3.641),1.094,key,rough);
        layer = shelf(layer,q-vec2(-2.29,22.76),vec2(6.211,3.131),1.371,key,rough);
        layer = shelf(layer,q-vec2(-6.31,25.34),vec2(6.221,3.671),1.631,key,rough);
    }
    float wall = x+0.231*z-23.71+0.127*rough+2.97*noise2(p*0.175);
    if (wall > -6.0) {
        vec2 block = basalt(p*0.457+vec2(0.033*f,0.011*g));
        float slope = 0.051+2.413*smoothstep(-6.0,0.741,wall)*(0.641+0.417*a+0.267*g);
        float spire = (5.371+1.691*block.x+1.131*f-1.341*smoothstep(0.404,0.537,block.y))*smoothstep(-1.07,0.117,wall);
        float cliff = slope+spire+0.193*rough;
        if (cliff > max(layer.x,layer.y)) { layer = vec4(cliff,-3.0,2.0,2.0+block.x); }
    }
    return layer;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

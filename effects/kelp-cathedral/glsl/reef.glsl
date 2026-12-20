#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float surge;
uniform float altitude;
uniform float sunrays;
uniform float kelpGlow;
uniform float clarity;
uniform float school;
uniform float plankton;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float wrapMod(float x, float m) { return x-m*floor(x/m); }
float reefCenterX(float z) {
    float a = z*0.2617993878;
    return 0.62*sin(a)-0.24*cos(2.0*a+0.5);
}
float coarse(vec2 p, float count) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 x = f*f*(vec2(3.0)-2.0*f);
    float lo = wrapMod(i.y,count);
    float hi = wrapMod(i.y+1.0,count);
    return mix(mix(hashCell(vec2(i.x,lo)),hashCell(vec2(i.x+1.0,lo)),x.x),mix(hashCell(vec2(i.x,hi)),hashCell(vec2(i.x+1.0,hi)),x.x),x.y);
}

// The channel is lined with worn blocks. Choose the highest lip
// and keep the distance to the next one to shade narrow overlaps.
vec3 shingle(vec2 p, float rep) {
    vec2 u = p*(rep/24.0);
    vec2 center = floor(u);
    float first = 0.0;
    float second = 0.0;
    float face = 0.0;
    for (int j = 0; j<9; j++) {
        vec2 i = center+vec2(float(j%3),float(j/3))-vec2(1.0);
        vec2 id = vec2(i.x,wrapMod(i.y,rep));
        float seed = hashCell(id);
        vec2 q = u-i-vec2(hashCell(id+vec2(59.0)),hashCell(id+vec2(33.0)));
        q = turn(q,5.18*seed);
        q.y *= 1.211;
        float width = 0.391+0.321*hashCell(id+vec2(113.0));
        float h = sqrt(max(0.0,sq(width)-dot(q,q)));
        float cap = (0.526+0.62*seed)*min(h,0.821*width+0.16*q.x);
        if (cap>first) { second = first; first = cap; face = seed; }
        else { second = max(second,cap); }
    }
    return vec3(first*24.0/rep,face,first-second);
}
vec4 draw(vec2 pixel) {
    vec2 q = (pixel-vec2(168.0,1.0))/21.0;
    float x = abs(q.x-reefCenterX(q.y));
    float drift = coarse(q*vec2(0.78,0.75),18.0);
    float steppe = coarse(q*vec2(1.24,1.25),30.0);
    float bank = smoothstep(1.49,4.81,x+0.97*(drift-0.52));
    float grit = coarse(q*14.0,336.0);
    float ledge = 0.13*coarse(q*4.0,96.0)+0.41*steppe;
    vec3 a = shingle(q,26.0);
    vec3 b = shingle(q,73.0);
    float rough = smoothstep(0.56,2.14,x+0.325*steppe);
    float rift = smoothstep(0.35,0.531,steppe)*0.211+smoothstep(0.62,0.71,steppe)*0.132;
    float h = -0.617+2.23*bank+1.43*smoothstep(4.13,8.0,x);
    h += (0.079+0.921*rough)*(ledge+0.59*drift-0.61+rift+0.671*a.x+0.681*b.x);
    h += (0.014+0.047*rough)*(grit-0.39)+(0.013+0.019*rough)*sin(20.67*q.x+5.23598776*q.y+3.9*drift);
    return vec4(h,a.y+0.273*b.y,0.37+0.63*sat(2.9*a.z+1.74*b.z),grit);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

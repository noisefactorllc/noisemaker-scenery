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
uniform float fill;
uniform float pressure;
uniform float lamps;
uniform float weather;
uniform float focus;
uniform float motes;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float tide() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float level() { return -0.291+0.761*fill+0.037*sin(2.0*tide()); }

vec3 camera() {
    float t = tide();
    return vec3(-2.465+0.876*(travel-0.5)+0.171*cos(t),1.916+0.487*(altitude-0.5),0.43+1.549*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float narrow = 1.0-smoothstep(0.69,1.31,resolution.x/resolution.y);
    vec2 screen = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.271);
    vec2 yz = turn(vec2(screen.y,1.024-0.031*narrow),-0.004+0.031*sin(tide()));
    vec2 xz = turn(vec2(screen.x,yz.y),-0.216-0.059*narrow+0.091*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,max(0.01,xz.y)));
}

// Logarithmic radial spacing preserves detail in the nearer glens.
float ridgeDistance(float row) { return 13.0*exp2(row/47.0); }
vec2 compass(float col) {
    float a = (col-895.5)*(3.144/1792.0);
    return vec2(sin(a),cos(a));
}
// Sample the glen in the ground plane. Sharp ridgelines alternate
// with saddles that descend toward the glow at the head of the lock.
vec4 draw(vec2 pixel) {
    vec3 eye = camera();
    float r = ridgeDistance(floor(pixel.y));
    vec2 p = eye.xz+r*compass(floor(pixel.x));
    float depth = length(p);
    vec2 q = p*vec2(0.027,0.034)+vec2(57.31,19.79);
    float gran = 0.0;
    float detail = 0.0;
    float gain = 1.0;
    float amplitude = 0.56;
    for (int i = 0; i < 6; i++) {
        float a = noise2(q);
        float crest = 1.0-abs(2.0*a-1.0);
        gran += amplitude*gain*sq(crest);
        detail += amplitude*a;
        q = vec2(1.83*q.x+1.07*q.y,1.83*q.y-1.07*q.x)+vec2(12.41,3.731);
        gain = sat(1.38*crest);
        amplitude *= 0.493;
    }
    float passDir = p.x/depth;
    float gap = bell((passDir-0.427+0.053*cos(p.y*0.187))*6.45);
    float highlands = smoothstep(22.0,151.0,depth);
    float slope = 0.16+0.079*highlands+0.091*gran+0.053*detail-0.076*gap;
    float knoll = 0.026*sin(0.187*p.y+0.081*p.x)+0.018*cos(0.29*p.y-0.067*p.x);
    float mass = slope+knoll+0.042*bell((passDir-0.119)*5.87);
    float h = mass*depth;
    return vec4((h-eye.y)/r,h,highlands,detail);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

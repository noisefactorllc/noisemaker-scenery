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
uniform float twist;
uniform float lightning;
uniform float sunbreak;
uniform float wind;
uniform float focus;
uniform float motes;
uniform highp sampler2D hillsTex;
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

float sq(float a) { return a*a; }

vec3 fieldData(vec2 p) {
    vec2 coord = p/vec2(0.25,0.19)+vec2(255.5,10.5);
    ivec2 k = clamp(ivec2(floor(coord)),ivec2(0),ivec2(510,382));
    vec2 w = fract(coord);
    vec3 a = texelFetch(hillsTex,k,0).xyz;
    vec3 b = texelFetch(hillsTex,k+ivec2(1,0),0).xyz;
    vec3 c = texelFetch(hillsTex,k+ivec2(0,1),0).xyz;
    vec3 d = texelFetch(hillsTex,k+ivec2(1),0).xyz;
    return mix(mix(a,b,w.x),mix(c,d,w.x),w.y);
}

// The wheel pair, crop buffers and the eroded clay all follow this meander.
float lane(vec2 p) {
    float z = p.y;
    return p.x+0.397*z+0.011+0.187*z*smoothstep(3.91,9.37,z)-0.21*z*smoothstep(9.1,14.57,z)+0.057*sin(z*1.357);
}
float rut(vec2 p) {
    return abs(abs(lane(p))-0.441);
}

float keyLight(vec2 p, float t) {
    float ray = 0.33*p.x-0.78*p.y+0.88*sin(0.531*p.y+0.227*p.x)+0.51*sin(t*2.0);
    float v = 0.39+0.29*sin(ray+t)+0.41*noise2(p*0.33+vec2(sin(t),cos(t)));
    float level = smoothstep(0.49,0.87,v);
    float ridge = exp(-sq(0.091*(p.x-13.1))-sq(0.37*(p.y-19.2)));
    return (0.331+0.731*max(level,ridge))*(0.273+0.974*sunbreak);
}
float depthRow(float row) {
    return 1.06+row*0.144+0.083*hashCell(vec2(row,19.0))+0.00083*row*row;
}
float originX(vec2 id) {
    return (id.x-63.5+0.79*(hashCell(id)-0.5))*0.3125;
}
// Pin each tuft to the relief once. The wind front reaches its ears later than its roots.
vec4 draw(vec2 pixel) {
    vec2 id = floor(pixel);
    float z = depthRow(id.y);
    float x = originX(id);
    vec2 p = vec2(x,z);
    float d = rut(p);
    float rank = smoothstep(0.182,0.422,d+0.031*hashCell(id+vec2(0.0,173.0)));
    float t = fract(time)*6.28318531;
    float sun = keyLight(p,t);
    float wave = 0.531*sin(2.0*t-2.37*z+0.81*x)+0.319*sin(3.0*t+2.13*x-1.81*z);
    float seed = hashCell(id+vec2(7.0,0.0));
    float bend = (0.209+wind*(0.59+0.56*wave)+0.361*(seed-0.5))*(0.52+0.48*smoothstep(0.23,0.761,d));
    float height = (0.409+0.316*seed)*(0.79+0.21*rank-0.086*wave)*rank;
    float shoulder = smoothstep(0.61,1.73,abs(lane(p)));
    height *= 1.0-0.621*smoothstep(2.0,7.3,z)*(1.0-shoulder);
    height *= 1.0-0.646*smoothstep(4.7,12.0,z);
    return vec4(fieldData(p).x-0.035,height,bend,sun);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

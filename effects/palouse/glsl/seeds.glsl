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

vec3 camera() {
    float t = 6.28318531*fract(time);
    return vec3(0.41*(travel-0.5)+0.073*sin(2.0*t),1.61+0.4*(altitude-0.5)+0.04*sin(3.0*t),0.86*(approach-0.5));
}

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

vec4 draw(vec2 pixel) {
    float t = fract(time)*6.28318531;
    float k = floor(pixel.y);
    int i = int(k);
    float side = 1.0-4.0*fract(0.5*k);
    float a = hashCell(vec2(k,31.0));
    float b = hashCell(vec2(k,67.0));
    float c = hashCell(vec2(k,4.0));
    float z = 1.65+3.36*a;
    float x = side*(0.29+b*2.71);
    float h = 0.44+0.329*c;
    if (i == 0) { x = -2.571; z = 1.74; h = 2.761; }
    if (i == 1) { x = -2.412; z = 1.88; h = 2.231; }
    if (i == 2) { x = -2.367; z = 2.08; h = 1.401; }
    if (i == 3) { x = 1.182; z = 2.21; h = 0.861; }
    if (i > 3 && rut(vec2(x,z)) < 0.116) { return vec4(0.0); }

    vec3 root = vec3(x,fieldData(vec2(x,z)).x-0.071,z);
    float gust = wind*(0.29+0.113*sin(2.0*t+z*1.91)+0.089*sin(4.0*t+x*2.21));
    vec3 tip = root+vec3((0.129+gust)*h+0.081*b,h*(1.0-0.21*gust),0.046*sin(t*3.0+k));
    vec3 base = root;
    vec3 joint = mix(base,tip,0.51)-vec3((0.216+0.231*gust)*h,0.0,0.0);
    vec3 axis = normalize(vec3(0.651+gust+0.26*b,0.861-0.91*gust-0.23*b,0.57*c-0.31));
    vec3 head = tip+axis*(0.203+0.11*b);

    if (pixel.x < 1.0) { return vec4(root,1.0); }
    if (pixel.x < 2.0) { return vec4(joint,b); }
    if (pixel.x < 3.0) { return vec4(tip,c); }
    if (pixel.x < 4.0) { return vec4(head,a); }
    vec3 eye = camera();
    vec3 p = root-eye;
    vec3 q = head+axis*0.29-eye;
    vec3 m = tip-eye;
    vec2 lo = min(min(p.xy/p.z,q.xy/q.z),m.xy/m.z);
    vec2 hi = max(max(p.xy/p.z,q.xy/q.z),m.xy/m.z);
    vec3 elbow = joint-eye;
    lo = min(lo,elbow.xy/elbow.z);
    hi = max(hi,elbow.xy/elbow.z);
    float pad = 0.261/max(0.09,min(p.z,min(q.z,m.z)));
    return vec4(lo-vec2(pad),hi+vec2(pad));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform highp sampler2D worldTex;
in vec2 v_texCoord;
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

vec3 expose(vec3 c) {
    vec3 light = max(c,vec3(0.0));
    float peak = max(light.r,max(light.g,light.b));
    float y = dot(light,vec3(0.24,0.68,0.08));
    float hot = smoothstep(1.2,6.0,y);
    vec3 x = mix(light,vec3(y),0.26*hot);
    vec3 film = x*(x+vec3(0.046))/(x*(x+vec3(0.25))+vec3(0.32));
    vec3 colorGain = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}

vec3 camera() {
    float t = 6.28318531*fract(time);
    return vec3(0.41*(travel-0.5)+0.073*sin(2.0*t),1.61+0.4*(altitude-0.5)+0.04*sin(3.0*t),0.86*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = 6.28318531*fract(time);
    vec2 plane = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.42);
    plane = turn(plane,0.019*sin(t)+0.007*cos(3.0*t));
    vec2 yz = turn(vec2(plane.y,0.986),-0.107+0.039*(altitude-0.5)+0.014*sin(2.0*t));
    vec2 xz = turn(vec2(plane.x,yz.y),0.081*(travel-0.5)-0.028*cos(t)+0.254*(1.0-smoothstep(0.637,1.32,resolution.x/resolution.y)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
float pulse(float phase) {
    float p = abs(fract(phase+0.5)-0.5);
    return exp(-187.0*p)+0.57*exp(-371.0*abs(p-0.021));
}
float strike() {
    return lightning*(pulse(fract(time)-0.002)+0.81*pulse(fract(time)-0.639));
}

// Airborne husks follow periodic arcs, silhouetted against the bright dry slot.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 9; k++) {
        float z = 1.71+0.87*float(k);
        float dist = (z-eye.z)/max(0.12,ray.z);
        if (dist > depth) { continue; }
        vec2 p = eye.xy+dist*ray.xy;
        float h = t+z*1.61;
        vec2 q = p+vec2(1.91*sin(h)+0.36*cos(3.0*t-z),0.42*sin(3.0*t+z));
        float span = 0.41+0.12*z;
        q = q/span;
        vec2 tile = floor(q);
        float id = hashCell(tile+vec2(z*11.0));
        float b = hashCell(tile+vec2(z*63.0));
        vec2 uv = fract(q)-vec2(0.17)-0.66*vec2(id,b);
        uv += 0.081*vec2(cos(t*2.0+41.0*id),sin(t+31.0*b));
        vec2 local = turn(uv*span,h*2.0+b*13.71);
        float blur = 0.0042*abs(dist-7.0*focus);
        float r = length(local/vec2(0.013+blur+0.017*b,0.005+blur));
        float cover = 1.0-smoothstep(0.26,1.19,r);
        float arc = exp(-0.61*sq(p.x+0.69*z)-1.01*sq(p.y-1.61));
        float sun = 0.27+0.71*sq(sin(2.0*h+id*11.7));
        light += vec3(0.67,0.51,0.143)*cover*arc*sun*smoothstep(0.0,0.24,depth-dist);
    }
    return light*motes;
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    vec3 radiance = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

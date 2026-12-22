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
uniform float surf;
uniform float sheen;
uniform float twilight;
uniform float incandescence;
uniform float steam;
uniform float ejecta;
uniform highp sampler2D seaTex;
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

float wave() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float cycle(float s) { return 24.0*fract(s/24.0+0.5)-12.0; }
float cp(float q) { return 6.28318530718*fract(q/24.0); }
vec3 camera() {
    float t = wave();
    float coast = fract(travel);
    return vec3(3.173+2.471*(approach-0.5)+0.237*cos(2.0*t),3.321+1.421*altitude,24.0*fract(coast+0.6041666667));
}
vec3 viewRay(vec2 uv) {
    float t = wave();
    float tall = 1.0-smoothstep(0.61,1.51,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.217*resolution.x);
    p = turn(p,0.0071*sin(t*2.0+1.61));
    vec2 yz = turn(vec2(p.y,1.031-0.207*tall),0.217+0.071*tall+0.073*(altitude-0.5)+0.019*sin(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.137+0.071*tall+0.271*(approach-0.5)+0.071*sin(2.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec2 impact(float id) {
    if (id < 0.5) { return vec2(0.77,3.19); }
    if (id < 1.5) { return vec2(3.671,5.89); }
    if (id < 2.5) { return vec2(0.411,15.51); }
    return vec2(3.511,18.11);
}
float coastline(float z) {
    float a = cp(z);
    return 2.237+2.291*cos(2.0*a-4.189)+0.319*sin(7.0*a+1.73)+0.139*cos(a*19.0+0.71);
}

// The spatter launches from the same mouths as the steam.
vec4 draw(vec2 pixel) {
    float id = floor(pixel.x);
    float k = floor(id/160.0);
    vec2 mouth = impact(k);
    vec3 eye = camera();
    float z = 24.0*fract((mouth.y-eye.z+3.0)/24.0)-3.0;
    float a = hashCell(vec2(id,17.0));
    float b = hashCell(vec2(id,23.0));
    float c = hashCell(vec2(id,61.0));
    float angle = 6.2831853*c;
    float life = fract(a+(5.0+floor(5.0*b))*fract(time));
    // The wind strips the crests. Each droplet follows its own arc
    // above a fixed patch of the breaking wave.
    if (id>=640.0) {
        float key = floor((id-640.0)/32.0);
        float az = 24.0*hashCell(vec2(key,7.0));
        float ax = coastline(az)+0.521+3.773*sq(hashCell(vec2(key,213.0)));
        vec2 samplePos = vec2(ax,az)+vec2(0.491*(c-0.5),0.613*(b-0.5));
        vec4 sea = texelFetch(seaTex,ivec2(floor(fract(samplePos/24.0)*640.0)),0);
        float lift = (0.461+2.711*a*a)*(0.331+0.897*surf);
        float rz = 24.0*fract((samplePos.y-eye.z+3.0)/24.0)-3.0;
        float breeze = 0.639-1.33*b;
        float drift = (0.211+0.63*surf)*life;
        vec3 seed = vec3(samplePos.x-eye.x,sea.x-eye.y,rz);
        vec3 pos = seed+vec3(-drift,life*(1.0-life)*lift,drift*breeze);
        float cover = smoothstep(0.0,0.13,life)*(1.0-smoothstep(0.51,1.0,life));
        cover *= smoothstep(0.23,1.617,rz)*(1.0-smoothstep(11.0,18.0,rz));
        float crest = smoothstep(0.043,0.341,sea.r+0.193*sea.w);
        return vec4(pos,cover*crest);
    }
    float push = 0.61+0.317*cos(wave()*5.0+1.91*k);
    float reach = 0.411+1.311*b;
    float up = 2.11+6.317*sq(hashCell(vec2(id,71.0)))*push;
    vec3 v = vec3(0.611+cos(angle)*reach,up,sin(angle)*reach-0.391);
    vec3 p = vec3(mouth.x-eye.x+0.171+0.241*(a-0.5),0.11-eye.y,z-0.171);
    p += v*life-vec3(0.0,(up+0.11)*life*life,0.0);
    float bright = smoothstep(0.0,0.071,life)*(1.0-smoothstep(0.53,1.0,life))*smoothstep(0.0,1.17,z)*(1.0-smoothstep(13.0,20.0,z));
    return vec4(p,bright);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float arc;
uniform float drift;
uniform highp sampler2D worldTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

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
    float phase = 6.28318530718*fract(time);
    return vec3(1.91*(travel-0.5),1.41+0.46*altitude-0.33*approach,4.2*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.032*cos(2.0*phase));
    vec2 yz = turn(vec2(film.y,0.83),-(0.19-0.15*approach));
    vec2 xz = turn(vec2(film.x,yz.y),-(0.14*(0.5-travel)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 9; k++) {
        float layer = float(k);
        float z = 1.491+2.637*layer;
        float d = (z-eye.z)/max(0.051,ray.z);
        if (d <= 0.19 || d>=depth) { continue; }
        vec2 p = eye.xy+d*ray.xy;
        float span = 0.397+0.011*z;
        float angle = 0.423+0.113*sin(1.37*z+2.0*t);
        vec2 pos = turn(p,-0.423)/span;
        float period = 9.0+floor(3.411*fract(layer*0.641));
        vec2 flow = pos+vec2(-period*fract(time),37.17*layer-0.437*drift*cos(t+z));
        vec2 cell = floor(flow);
        cell.x -= period*floor(cell.x/period);
        float id = hashCell(cell);
        vec2 delta = fract(flow)-vec2(0.5)-(vec2(id,hashCell(cell+vec2(7.0,31.0)))-vec2(0.5))*0.479;
        delta.y += 0.091*sin(t*3.0+id*21.7);
        delta = turn(delta,0.423-angle);
        float blur = min(0.027,0.00073*abs(d-6.0*focus-1.2)/span);
        float width = blur+(0.00181+0.00231*id+0.000281*d)/span;
        float tail = (0.083+0.147*drift)*(0.37+0.63*id);
        float r = sq(delta.x/(tail+blur))+sq(delta.y/width);
        float spot = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = smoothstep(0.193,1.371,d)*smoothstep(0.0,0.431,depth-d);
        float lightCone = exp(-4.911*length(ray-normalize(vec3(0.771,0.281,1.0))));
        vec3 tint = vec3(1.311,1.671,1.911)+vec3(2.731,1.37,0.47)*lightCone;
        float falloff = (1.0-smoothstep(0.159,0.237,abs(delta.x)))*(1.0-smoothstep(0.109,0.137,abs(delta.y)));
        light += tint*exp(-r)*fade*falloff*(0.21+0.791*smoothstep(4.91,13.17,depth))*(0.051+0.631*spot)/(1.0+blur*41.0);
    }
    return light*motes;
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    vec3 radiance = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    vec3 halo = vec3(0.0);
    ivec2 hi = ivec2(textureSize(worldTex,0))-ivec2(1);
    for (int i = 0; i < 8; i++) {
        float a = float(i)*2.39996;
        vec2 delta = vec2(cos(a),sin(a))*(0.96+0.14*float(i*i))*resolution.y/720.0;
        vec3 spill = texelFetch(worldTex,clamp(pixel+ivec2(round(delta)),ivec2(0),hi),0).rgb;
        halo += max(spill-vec3(0.54),vec3(0.0));
    }
    radiance += halo*0.026;
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float suspension;
uniform float striation;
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

float passage(float z) {
    float a = 0.25*z+6.28318530718*fract(time);
    return 0.611*sin(2.0*a)+0.321*sin(3.0*a+0.713)+0.157*sin(5.0*a-0.617);
}

vec3 camera() {
    float phase = 6.28318530718*fract(time);
    float z = 0.571+0.397*(approach-0.5);
    float x = mix(passage(z),passage(5.37),0.433)+0.25*(travel-0.5)+0.109*sin(3.0*phase);
    return vec3(x,1.041+0.56*altitude+0.079*cos(3.0*phase),z);
}

vec3 viewRay(vec2 uv) {
    vec3 eye = camera();
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.31);
    float phase = 6.28318530718*fract(time);
    film = turn(film,-0.029*sin(2.0*phase+0.58));
    vec2 yz = turn(vec2(film.y,0.937),-0.013-0.041*sin(3.0*phase));
    float turnAngle = 0.201*(passage(5.37)-eye.x)-0.047+0.019*sin(phase);
    vec2 xz = turn(vec2(film.x,yz.y),turnAngle);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 7; k++) {
        float z = 25.13274123*fract(float(k)/7.0-fract(time));
        float dist = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        float span = 0.71+0.036*float(k);
        vec2 flow = (p-(vec2(0.63*sin(t+float(k)),0.31*cos(t*2.0+float(k)))))/span+vec2(float(k)*17.0);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id,hashCell(cell+vec2(3.0,27.0)));
        vec2 delta = fract(flow)-vec2(0.5)-(shift-vec2(0.5))*0.65;
        delta += vec2(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        float blur = 0.0024*abs(dist-6.0*focus-1.2);
        float rad = (0.0027+0.004*id+blur+dist*0.00074)/span;
        float r = dot(delta,delta)/sq(rad);
        float shine = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = (1.0-smoothstep(16.0,24.0,z))*smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3(2.0,1.24706,0.41569)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*motes;
}

float intensity(vec3 c) { return dot(c,vec3(0.299,0.587,0.114)); }

vec3 resolve(ivec2 p) {
    ivec2 hi = ivec2(textureSize(worldTex,0))-ivec2(1);
    vec4 c = texelFetch(worldTex,p,0);
    vec4 l = texelFetch(worldTex,max(p-ivec2(1,0),ivec2(0)),0);
    vec4 r = texelFetch(worldTex,min(p+ivec2(1,0),hi),0);
    vec4 b = texelFetch(worldTex,max(p-ivec2(0,1),ivec2(0)),0);
    vec4 t = texelFetch(worldTex,min(p+ivec2(0,1),hi),0);
    vec2 jump = abs(vec2(r.a-l.a,t.a-b.a))/max(0.1,c.a);
    vec2 silhouette = smoothstep(vec2(0.04),vec2(0.32),jump);
    float gx = abs(intensity(r.rgb-l.rgb))+0.34*silhouette.x;
    float gy = abs(intensity(t.rgb-b.rgb))+0.34*silhouette.y;
    float contrast = abs(intensity(4.0*c.rgb-l.rgb-r.rgb-b.rgb-t.rgb));
    float detail = contrast/(0.10+contrast+gx+gy);
    float edge = max(silhouette.x,silhouette.y);
    float direction = (gx+0.023)/(gx+gy+0.046);
    vec3 along = mix(l.rgb+r.rgb,t.rgb+b.rgb,mix(direction,0.5,edge*0.28));
    float blend = mix(0.041+0.079*detail,0.51,edge);
    return mix(c.rgb,0.5*along,blend);
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    vec3 radiance = resolve(pixel)+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

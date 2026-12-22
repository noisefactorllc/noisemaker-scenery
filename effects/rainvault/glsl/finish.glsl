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
uniform float wind;
uniform float runnel;
uniform highp sampler2D fernTex;
uniform highp sampler2D lightTex;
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

vec3 camera() {
    return vec3(0.791*(travel-0.5),0.839+0.37*(altitude-0.5),1.37*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    vec2 yz = turn(vec2(film.y,0.89),-(0.099+0.033*(altitude-0.5)));
    vec2 xz = turn(vec2(film.x,yz.y),0.12*(travel-0.5)-0.036);
    return normalize(vec3(xz.x,yz.x,xz.y));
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

// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 7; k++) {
        float z = float(k)*2.45+1.5;
        float dist = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        float span = 0.56+0.04*z;
        vec2 flow = (p-(vec2(0.43*sin(t+z)+0.057*sin(t*3.0+z),0.17*cos(t*2.0+z))))/span+vec2(z*17.0);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id,hashCell(cell+vec2(3.0,27.0)));
        vec2 delta = fract(flow)-vec2(0.5)-(shift-vec2(0.5))*0.65;
        delta += vec2(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        float blur = 0.0024*abs(dist-6.0*focus-1.2);
        float rad = (0.0017+0.0023*id+0.38*blur+dist*0.00061)/span;
        float r = dot(delta,delta)/sq(rad);
        float shine = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3(2.71,1.84,0.59)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*motes;
}

vec4 tap(ivec2 pixel, float d) {
    vec4 fog = texelFetch(lightTex,pixel,0);
    float w = 1.0/(1.0+sq((fog.a-d)*2.1));
    return vec4(w*fog.rgb,w);
}

vec3 radianceAt(vec2 uv, float depth) {
    vec2 size = vec2(textureSize(lightTex,0));
    vec2 xy = clamp(uv*size-vec2(0.5),vec2(0.0),size-vec2(1.001));
    ivec2 i = ivec2(floor(xy));
    vec2 f = fract(xy);
    float d = min(20.0,depth);
    vec4 sum = mix(mix(tap(i,d),tap(i+ivec2(1,0),d),f.x),
                   mix(tap(i+ivec2(0,1),d),tap(i+ivec2(1,1),d),f.x),f.y);
    vec3 air = sum.rgb/max(0.002,sum.w);
    float ambient = mix(1.0-exp(-0.055*d*veil),air.r,smoothstep(0.04,0.72,sum.a));
    float scatter = air.g*smoothstep(0.02,0.62,sum.a);
    return vec3(0.117,0.281,0.391)*ambient*smoothstep(2.37,12.1,d)+vec3(1.0,0.81,0.49)*scatter;
}

vec4 draw(vec2 uv) {
    ivec2 i = ivec2(uv*vec2(textureSize(fernTex,0)));
    vec4 s = texelFetch(fernTex,i,0);
    vec3 ray = viewRay(uv);
    vec3 eye = camera();
    float t = 6.28318530718*fract(time);
    float jitter = hashCell(vec2(i));
    vec3 light = s.rgb*exp(-0.047*min(s.a,23.0)*veil);
    light += radianceAt(uv,s.a)+scatter(eye,ray,s.a,t);
    light *= 0.91;
    return vec4(clamp(expose(light)+vec3((jitter-0.5)*0.006),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

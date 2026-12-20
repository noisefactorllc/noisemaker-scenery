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
uniform float orbit;
uniform float polish;
uniform float lamps;
uniform float veil;
uniform float motes;
uniform float focus;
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
    return vec3(0.31*(travel-0.5),0.44*(altitude-0.5),-5.54+0.21*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.31);
    film = turn(film,0.041*(travel-0.5));
    vec2 yz = turn(vec2(film.y,0.785),0.557-0.046*(altitude-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),0.177*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 7; k++) {
        float z = float(k)*1.85-4.72;
        float dist = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        vec2 shaft = vec2(p.x+0.43*p.y+3.59,z+1.46+0.097*p.y);
        float ambient = 0.049+1.17*exp(-0.42*dot(shaft,shaft));
        float span = 0.39+0.011*z;
        vec2 flow = (p-(vec2(0.24*sin(2.0*t+z),0.24*cos(t+z))))/span+vec2(z*17.0);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id,hashCell(cell+vec2(3.0,27.0)));
        vec2 delta = fract(flow)-vec2(0.5)-(shift-vec2(0.5))*0.65;
        delta += vec2(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        float blur = 0.0024*abs(dist-6.0*focus-1.2);
        float rad = (0.0027+0.004*id+blur+dist*0.00074)/span;
        float r = dot(delta,delta)/sq(rad);
        float shine = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3(3.1,1.45,0.41)*ambient*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*motes;
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    // Compress fireflies in the lens footprint before they reach the film curve.
    vec3 radiance = sampleColor.rgb;
    ivec2 hi = ivec2(textureSize(worldTex,0))-ivec2(1);
    vec3 sumLight = vec3(0.0);
    vec3 low = vec3(8.0);
    vec3 high = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        ivec2 delta = ivec2(1,0);
        if (i == 1) { delta = ivec2(0,1); }
        if (i == 2) { delta = ivec2(-1,0); }
        if (i == 3) { delta = ivec2(0,-1); }
        vec3 c = texelFetch(worldTex,clamp(pixel+delta,ivec2(0),hi),0).rgb;
        sumLight += c;
        low = min(low,c);
        high = max(high,c);
    }
    vec3 envelope = clamp(radiance,low,high);
    float fade = smoothstep(1.5,12.0,sampleColor.a);
    radiance = mix(radiance,envelope,0.21+0.29*fade);
    radiance = mix(radiance,0.25*sumLight,0.19+0.21*fade);
    radiance += scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

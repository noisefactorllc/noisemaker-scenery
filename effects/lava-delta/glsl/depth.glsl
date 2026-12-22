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
uniform highp sampler2D pillowTex;
uniform highp sampler2D swellTex;
uniform highp sampler2D crestTex;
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
vec4 ceilingAt(vec2 p) {
    int i = clamp(int(floor(p.x/0.15))+244,0,531);
    int j = int(floor(fract(p.y/24.0)*160.0))%160;
    return texelFetch(crestTex,ivec2(i,j),0);
}

// Walk each crossed cell exactly once. Intersecting a bilinear
// height patch with a ray gives a quadratic, including grazing hits
// whose two endpoints both lie above the surface.
float patchTrace(vec3 eye, vec3 ray, float span, bool oceanLayer) {
    float size = 40.0;
    vec2 offset = vec2(383.5,-0.5);
    if (oceanLayer) {
        size = 640.0/24.0;
        offset = vec2(-0.5);
    }
    vec2 q = eye.xz*size+offset;
    vec2 v = ray.xz*size;
    vec2 cell = floor(q);
    vec2 positive = step(vec2(0.0),v);
    vec2 side = positive*2.0-vec2(1.0);
    vec2 stride = vec2(1.0)/max(abs(v),vec2(0.000001));
    vec2 edges = abs(positive-fract(q))*stride;
    float entry = 0.0;
    for (int k = 0; k<20; k++) {
        // Offsets span the entire bounded ray interval in both maps.
        int ix = int(cell.x);
        int iz = int(cell.y);
        vec4 corners = vec4(0.0);
        if (oceanLayer) {
            corners = texelFetch(swellTex,ivec2((ix+1280)%640,(iz+1280)%640),0);
        } else {
            int col = ix;
            if (ix<0) { col = min(-ix-1,304); }
            corners = texelFetch(pillowTex,ivec2(min(col,766),(iz+1920)%960),0);
            if (ix<0) { corners = corners.yxwz; }
            if (ix< -304) { corners = corners.yyww; }
        }
        float endT = min(min(edges.x,edges.y),span);
        float lengthT = max(0.0,endT-entry);
        vec2 a = q-cell+entry*v;
        vec2 b = v*lengthT;
        float xy = corners.x+corners.w-corners.y-corners.z;
        vec2 grad = corners.yz-vec2(corners.x);
        float c = eye.y+ray.y*entry-(corners.x+dot(grad,a)+xy*a.x*a.y);
        if (c<=0.0) { return entry; }
        float slope = dot(grad+xy*a.yx,b)-ray.y*lengthT;
        float curve = -xy*b.x*b.y;
        float disc = slope*slope-4.0*c*curve;
        if (disc>=0.0) {
            float den = slope+sqrt(disc);
            if (den>=2.0*c) { return entry+lengthT*(2.0*c/den); }
        }
        if (endT>=span) { break; }
        if (edges.x<edges.y) {
            cell.x += side.x;
            edges.x += stride.x;
        } else {
            cell.y += side.y;
            edges.y += stride.y;
        }
        entry = endT;
    }
    return 211.0;
}

vec2 trace(vec3 eye, vec3 ray) {
    if (ray.y>=0.0) { return vec2(211.0,0.0); }
    float start = max(0.117,(eye.y-3.131)/max(0.0001,-ray.y));
    for (int cell = 0; cell<32; cell++) {
        float d = start+float(cell)*1.19;
        if (d>37.1) { break; }
        vec3 far = eye+ray*(d+1.19);
        vec4 coarse = ceilingAt(eye.xz+ray.xz*(d+0.595));
        if (far.y>max(coarse.x,coarse.y)+0.0001) { continue; }
        for (int row = 0; row<4; row++) {
            float a = d+float(row)*0.2975;
            if (a>37.1) { break; }
            vec3 b = eye+ray*(a+0.2975);
            vec4 peak = ceilingAt(eye.xz+ray.xz*(a+0.14875));
            float hit = 211.0;
            vec3 p = eye+ray*a;
            float span = min(0.2975,37.1-a);
            if (b.y<=peak.z+0.0001) { hit = patchTrace(p,ray,span,false); }
            if (b.y<=peak.w+0.0001) {
                float water = patchTrace(p,ray,min(hit,span),true);
                if (water<hit && water<=span) { return vec2(a+water,1.0); }
            }
            if (hit<=span) { return vec2(a+hit,0.0); }
        }
    }
    return vec2(211.0,0.0);
}
vec4 draw(vec2 uv) {
    vec2 hit = trace(camera(),viewRay(uv));
    return vec4(hit,0.0,1.0);
}

void main() { fragColor = draw(v_texCoord); }

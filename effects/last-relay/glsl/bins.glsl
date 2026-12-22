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
uniform float scan;
uniform float ion;
uniform highp sampler2D poseTex;
uniform highp sampler2D partTex;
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

float fbm4(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 4; i++) {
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
float ridge(float d, float w) { return exp(-sq(d/w)); }
float flank(float x) { return mix(-1.0,1.0,step(0.0,x)); }
vec3 safeUnit(vec3 p) { return p*inversesqrt(max(1.0e-12,dot(p,p))); }

float loopTime() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = loopTime();
    return vec3(-0.27+1.713*(travel-0.5),1.113+0.484*(altitude-0.5)+0.051*sin(t),-2.01+1.71*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float portrait = 1.0-smoothstep(0.711,1.493,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.211);
    film = turn(film,0.0063*sin(2.0*loopTime()+0.13));
    vec2 yz = turn(vec2(film.y,1.011-0.061*portrait),-0.191+0.027*(altitude-0.5)-0.039*portrait);
    vec2 xz = turn(vec2(film.x,yz.y),0.072*(travel-0.5)+0.317*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// Slope bins are local to a station. Reflection uses a virtual
// camera beneath the bog and an independently projected set of bins.
vec3 stationWindow(vec3 eye, int d) {
    vec4 base = texelFetch(poseTex,ivec2(3,d),0);
    vec3 q = base.xyz-eye;
    float scale = base.w/0.316;
    return vec3((q.xy+vec2(0.0,1.13*scale))/q.z,scale/q.z);
}
vec4 draw(vec2 pixel) {
    int row = int(pixel.y)/48;
    int d = (row/2)%6;
    vec3 eye = camera();
    if (row>=12) { eye.y = -eye.y; }
    vec3 window = stationWindow(eye,d);
    vec2 tile = floor(pixel)-vec2(0.0,48.0*float(row));
    vec2 lo = window.xy+(tile-vec2(24.0))*(0.09167*window.z);
    vec2 hi = lo+vec2(0.091672*window.z);
    if (tile.x==0.0) { lo.x = -8.0; }
    if (tile.y==0.0) { lo.y = -8.0; }
    if (tile.x==47.0) { hi.x = 8.0; }
    if (tile.y==47.0) { hi.y = 8.0; }
    vec2 fac = max(abs(lo),abs(hi));
    vec2 expand = sqrt(vec2(1.0)+fac*fac);
    vec4 words = vec4(0.0);
    for (int lane = 0; lane<4; lane++) {
        uint bits = 0u;
        for (int j = 0; j<20; j++) {
            int i = 160*d+(row%2)*80+lane*20+j;
            vec4 rod = texelFetch(partTex,ivec2(0,i),0);
            vec3 a = rod.xyz-eye;
            vec3 b = texelFetch(partTex,ivec2(1,i),0).xyz-eye;
            vec2 e = (rod.w+0.001)*expand;
            vec2 u = min(a.xy-hi*a.z,b.xy-hi*b.z);
            vec2 v = max(a.xy-lo*a.z,b.xy-lo*b.z);
            vec2 err = max(u,-v);
            if (err.x<e.x && err.y<e.y) { bits = bits | (1u<<uint(j)); }
        }
        words[lane] = float(bits);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

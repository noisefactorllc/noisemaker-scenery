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
uniform highp sampler2D landTex;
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

// In each azimuth bin bound the tallest terrain in consecutive strips.
// Expand by the transverse drift across a row and the full bin width.
// Heights are relative to the eye and projected along positive Z.
vec4 draw(vec2 pixel) {
    vec3 eye = camera();
    float az = (pixel.x-512.0)/320.0;
    float scale = 1024.0/2.619;
    float offset = eye.x-(4.0+eye.z)*az;
    vec4 high = vec4(-100.0);
    for (int lane = 0; lane<4; lane++) {
        int start = int(pixel.y)*32+lane*8;
        float breadth = 4.0*exp((float(start)+0.5)*(2.917/704.0));
        float y = -100.0;
        for (int j = 0; j<=8; j++) {
            float inv = 1.0/breadth;
            float center = 511.5+scale*(az+offset*inv);
            float reach = scale*(0.00157+0.00419*abs(offset)*inv)+0.016;
            int lo = int(clamp(floor(center-reach),0.0,1022.0));
            int hi = int(clamp(ceil(center+reach),1.0,1023.0));
            int row = min(703,start+j);
            float height = -100.0;
            for (int i = lo; i<=hi; i++) {
                height = max(height,texelFetch(landTex,ivec2(i,row),0).x);
            }
            float z = breadth-4.0-eye.z;
            float h = height-eye.y;
            y = max(y,h/(z-flank(h)*breadth*0.00417));
            breadth *= 1.004152;
        }
        high[lane] = y+0.00013;
    }
    return high;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

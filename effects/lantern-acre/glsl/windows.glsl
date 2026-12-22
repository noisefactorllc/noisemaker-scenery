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
uniform float draft;
uniform float flame;
uniform highp sampler2D poseTex;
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
float ridge(float d, float w) { return exp(-sq(d/w)); }
float flank(float x) { return mix(-1.0,1.0,step(0.0,x)); }
vec3 safeUnit(vec3 p) { return p*inversesqrt(max(1.0e-12,dot(p,p))); }

float clockPhase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = clockPhase();
    return vec3(0.774*(travel-0.5),1.282+0.321*(altitude-0.5)+0.066*sin(t),0.882*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float portrait = 1.0-smoothstep(0.631,1.466,resolution.x/resolution.y);
    vec2 p = turn((uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.131),0.013*sin(t*2.0));
    vec2 yz = turn(vec2(p.y,0.961+0.04*portrait),-0.009+0.018*cos(t+0.1)+0.051*portrait);
    vec2 xz = turn(vec2(p.x,yz.y),0.082*(travel-0.5)+0.119*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
// Each slope tile stores a conservative mask of the flocks visible
// from the camera. Side planes are expanded by each lantern's radius.
vec4 draw(vec2 pixel) {
    vec2 center = (pixel-vec2(64.0,32.0))/32.0;
    vec2 lo = center-vec2(0.015628);
    vec2 hi = center+vec2(0.015628);
    vec2 span = max(abs(lo),abs(hi));
    vec2 factor = 1.412*sqrt(vec2(1.0)+span*span);
    vec3 eye = camera();
    uint mask = 0u;
    for (int g = 0; g<25; g++) {
        for (int k = 0; k<8; k++) {
            int j = g*8+k;
            vec3 p = texelFetch(poseTex,ivec2(0,j),0).xyz-eye;
            vec2 radius = texelFetch(poseTex,ivec2(1,j),0).w*factor+vec2(0.001);
            vec2 gap = max(p.xy-hi*p.z,lo*p.z-p.xy);
            if (gap.x<radius.x && gap.y<radius.y) {
                mask = mask | (1u<<uint(g));
                break;
            }
        }
    }
    return vec4(float(mask & 8191u),float(mask>>13u),0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform highp sampler2D grassTex;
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

// Conservative angular bounds for both eyes. A tile contains all
// station and marsh rows visible anywhere inside its footprint.
vec4 draw(vec2 pixel) {
    vec3 eye = camera();
    vec2 local = floor(pixel);
    if (pixel.y>=96.0) {
        eye.y = -eye.y;
        local.y -= 96.0;
    }
    vec2 lo = local/80.0-vec2(1.2,0.4);
    vec2 hi = lo+vec2(0.012503);
    vec2 fac = max(abs(lo),abs(hi));
    vec2 expand = sqrt(vec2(1.0)+fac*fac);
    uint antennas = 0u;
    for (int d = 0; d<6; d++) {
        vec4 base = texelFetch(poseTex,ivec2(3,d),0);
        float size = base.w/0.316;
        vec3 center = base.xyz+vec3(0.0,size,0.0)-eye;
        vec2 gap = max(lo*center.z-center.xy,center.xy-hi*center.z);
        vec2 e = expand*(1.472*size);
        if (gap.x<e.x && gap.y<e.y) { antennas = antennas | (1u<<uint(d)); }
    }
    uint rows = 0u;
    for (int j = 0; j<32; j++) {
        float z = 0.577+0.439*float(j);
        float mid = (eye.x+(z+0.171-eye.z)*(lo.x+0.00625))/0.719+24.0;
        int ix = int(floor(mid));
        for (int s = -2; s<=2; s++) {
            int i = ix+s;
            if (i<0 || i>=48) { continue; }
            vec4 root = texelFetch(grassTex,ivec2(i,j),0);
            if (root.w<0.077) { continue; }
            vec3 q = root.xyz-eye;
            vec2 gap = max(lo*q.z-q.xy-vec2(0.0,root.w),q.xy-hi*q.z);
            if (gap.x<root.w*1.531+0.0001 && gap.y<root.w*1.442*fac.y+0.0001) {
                rows = rows | (1u<<uint(j));
                break;
            }
        }
    }
    return vec4(float(rows & 65535u),float(rows>>16u),float(antennas),0.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

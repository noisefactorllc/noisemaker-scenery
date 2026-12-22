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
uniform float umbra;
uniform float storm;
uniform float corona;
uniform float current;
uniform float flux;
uniform float lift;
uniform float mercury;
uniform float roughness;
uniform float dustfall;
uniform float focus;
uniform highp sampler2D depthTex;
uniform highp sampler2D debrisTex;
uniform highp sampler2D fieldTex;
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

float bell(float x) { return exp(-x*x); }
float clockPhase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = clockPhase();
    float x = 2.18*(travel-0.5)+0.366*sin(2.0*t);
    float y = 1.614+0.761*(altitude-0.5)+0.053*sin(t*3.0);
    float z = 2.99*(approach-0.5);
    return vec3(x,y,z);
}

vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float up = 1.0-smoothstep(0.62,1.55,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.188);
    p = turn(p,0.032*sin(2.0*t+0.451));
    vec2 yz = turn(vec2(p.y,0.967-0.437*up-0.061*(approach-0.5)),-0.003+0.064*(altitude-0.5)+0.024*cos(t+0.17));
    vec2 xz = turn(vec2(p.x,yz.y),0.127*(travel-0.5)+0.079*up+0.056*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
float ridge(float d, float w) { return exp(-sq(d/w)); }

vec3 eclipseAxis(float t) {
    return normalize(vec3(0.342+0.026*cos(t),0.332+0.019*sin(t),1.0));
}

float rockYaw(int i, float seed, float t) {
    if (i<15) {
        float angle = float(i)*1.911-0.52+0.271*sin(t+seed*4.6);
        if (i%3==1) { angle += 0.641; }
        return angle;
    }
    if (i>=144) { return seed*5.1+t; }
    return seed*5.1;
}

// Oblique joint planes intersect a narrowed base. Several sizes of
// fracture break their silhouette before the finer ore is shaded.
vec3 intoRock(vec3 p, float id) {
    vec3 q = p;
    float turnB = 0.41*id-0.177;
    q = vec3(turn(p.xy,turnB),p.z);
    q = vec3(q.x,turn(q.yz,0.44*id-0.295));
    return q;
}

float block(vec3 q, float id, int i) {
    if (i < 15) {
        float taper = 0.652;
        if (i%3 == 0) { taper = 0.868; }
        float side = max(abs(q.x)-0.957,abs(q.z+0.211*q.x)-0.684);
        float end = max(abs(0.798*q.x+0.621*q.z)-0.793,abs(0.65*q.x-0.76*q.z)-0.78);
        float y = q.y+0.037*q.x+0.141*q.z;
        y -= 0.039*(0.5-abs(q.x))*sin(7.0*q.z+3.7*q.y);
        float heel = max(0.0,abs(q.x)-0.476);
        y += 0.17*heel;
        side = max(side,0.531*q.x-0.947*q.z-0.723);
        side = max(side,-0.361*q.x-0.892*q.z-0.631);
        float cap = max(y-0.244,-y-0.273);
        if (i%3 == 1) { cap = max(y-0.279,-y-0.371); }
        if (i%3 == 0) { cap = max(y-0.361,-y-0.673); }
        float d = max(max(side,end)-taper*y,cap);
        if (d > 0.161) { return d-0.061; }
        vec2 u = vec2(q.x-0.317*q.y,q.z+q.y*0.511)+vec2(22.0*id);
        float fissure = abs(noise2(vec2(q.x+0.911*q.z,q.y-0.31*q.z)*3.34)-0.427);
        float splinter = 1.0-smoothstep(0.003,0.113,fissure);
        float joint = abs(noise2(u*3.7)-0.56);
        d += 0.174*joint+0.031*noise2(u*9.43)+0.027*splinter-0.043;
        d = max(d,0.837*q.x-0.461*q.y+0.341*q.z-0.747);
        d = max(d,-0.674*q.x+0.391*q.y-0.877*q.z-0.797);
        d = max(d,abs(0.524*q.x+0.664*q.y+0.536*q.z)-0.794);
        return d;
    }
    float d = max(abs(q.y+(0.62*id-0.269)*q.x-0.142*q.z)-0.543,max(abs(q.x)-0.856,abs(q.z)-0.685));
    d = max(d,abs(0.601*q.x-0.797*q.z+0.294*q.y)-0.783);
    d = max(d,abs(0.627*q.z+0.537*q.x+0.537*q.y)-0.692);
    d = max(d,abs(-0.426*q.y+0.824*q.z+0.367*q.x)-0.648);
    if (d > 0.209) { return d-0.093; }
    if (i < 144) {
        vec2 u = vec2(q.x-0.316*q.y,q.z+0.789*q.y);
        float crack = abs(noise2(u*3.49+vec2(id*57.5))-0.497);
        float groove = 1.0-smoothstep(0.003,0.121,crack);
        d += 0.113*groove+0.093*noise2((q.xy+q.yz*0.58)*6.45)-0.067;
        d = max(d,abs(0.67*q.y+0.614*q.z-0.777*q.x)-0.727);
    }
    return d;
}

vec4 obstacles(vec3 ro, vec3 rd, float t, float farD) {
    ivec2 tile = clamp(ivec2(floor(32.0*rd.xy/rd.z))+ivec2(48,40),ivec2(0),ivec2(95,79));
    float depth = farD;
    int which = -1;
    vec3 local = vec3(0.0);
    for (int g = 0; g < 6; g++) {
        vec4 bins = texelFetch(fieldTex,tile+ivec2(96*g,0),0);
        if (max(max(bins.x,bins.y),max(bins.z,bins.w))<0.5) { continue; }
        for (int c = 0; c < 4; c++) {
            uint bits = uint(bins[c]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                // Extract only occupied slots. Powers of two are exact in a float.
                uint first = bits & (~bits+1u);
                int slot = int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                int i = g*96+c*24+slot;
                vec4 entry = texelFetch(debrisTex,ivec2(0,i),0);
                vec3 offset = entry.xyz-ro;
                float mid = dot(rd,offset);
                float r = entry.w;
                if (mid-1.56*r >= depth || mid < 0.0 || r < 0.001) { continue; }
                vec3 rel = (rd*mid-offset)/r;
                float rr = dot(rel,rel);
                if (rr > 2.4336 || (i >= 288 && rr > 1.0)) { continue; }
                float seed = hashCell(vec2(float(i),1.0));
                float x = -sqrt(max(0.0,2.4336-rr));
                bool found = false;
                if (i >= 384) {
                    if (rr < 1.0) {
                        x = -sqrt(1.0-rr);
                        found = true;
                    }
                } else if (i >= 288) {
                    // The magnetic field narrows the tip of each ferrofluid peak.
                    float radial = rel.x*rd.z-rel.z*rd.x;
                    if (radial*radial > 0.231*dot(rd.xz,rd.xz)) { continue; }
                    x = -sqrt(max(0.0,1.0-rr));
                    for (int m = 0; m < 24; m++) {
                        vec3 q = rel+rd*x;
                        float h = sat((0.769-q.y)/1.427);
                        float f = max(length(q.xz)-0.369*h*h-0.098*h*h*sq(sq(h))-0.003,abs(q.y-0.0555)-0.7135);
                        if (f < 0.003) { found = true; break; }
                        x += f*0.693;
                        if (x > 1.0) { break; }
                    }
                } else {
                    float yaw = rockYaw(i,seed,t);
                    vec3 base = intoRock(vec3(turn(rel.xz,yaw),rel.y).xzy,seed);
                    vec3 ray = intoRock(vec3(turn(rd.xz,yaw),rd.y).xzy,seed);
                    // Bound the fractured blocks in their own axes.
                    if (i>=15) {
                        vec3 inv = vec3(1.0)/max(abs(ray),vec3(0.000001));
                        vec3 halfBox = inv*vec3(0.939,1.073,0.767);
                        vec3 center = -base*mix(-inv,inv,step(vec3(0.0),ray));
                        vec3 lo = center-halfBox;
                        vec3 hi = center+halfBox;
                        float a = max(lo.x,max(lo.y,lo.z));
                        float b = min(hi.x,min(hi.y,hi.z));
                        if (b<a || mid+r*a>depth) { continue; }
                        x = max(x,a);
                    }
                    float ratio = 0.541;
                    if (i<15) { ratio = 0.433; }
                    for (int m = 0; m < 64; m++) {
                        float d = block(base+x*ray,seed,i);
                        if (d < 0.0025) { found = true; break; }
                        x += ratio*d;
                        if (x > 1.56 || mid+r*x > depth) { break; }
                    }
                }
                if (found && mid+r*x < depth) {
                    depth = mid+r*x;
                    which = i;
                    local = rel+rd*x;
                }
            }
        }
    }
    return vec4(local,float(which+1));
}

vec4 draw(vec2 uv) {
    float limit = texelFetch(depthTex,ivec2(uv*vec2(textureSize(depthTex,0))),0).x;
    return obstacles(camera(),viewRay(uv),clockPhase(),limit);
}

void main() { fragColor = draw(v_texCoord); }

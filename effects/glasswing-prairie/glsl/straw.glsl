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
uniform float gust;
uniform float furl;
uniform highp sampler2D harvestTex;
uniform highp sampler2D gmaskTex;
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

const float TAU = 6.28318530718;
float bell(float x) { return exp(-x*x); }
vec3 sun() { return normalize(vec3(0.136,0.135,1.0)); }

// Rise from behind the nearest inflorescence into the passing gust.
vec3 camera() {
    float t = TAU*fract(time);
    float lean = 0.42*(travel-0.5);
    return vec3(lean,1.69+0.48*(altitude-0.5)+0.156*sin(t),0.49*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float phase = TAU*fract(time);
    float portrait = 1.0-smoothstep(0.65,1.4,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    film = turn(film,0.018*gust*cos(phase));
    float pitch = 0.142+0.047*sin(phase)+0.128*(altitude-0.5);
    vec2 yz = turn(vec2(film.y,0.983),pitch);
    vec2 xz = turn(vec2(film.x,yz.y),-0.086*(0.5-travel)-0.245*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
// Tile in ray slopes rather than the output aspect ratio. All off-axis
// slopes share the boundary buckets, including the portrait fringes.
float droop(float id, float seed) {
    if (id > 0.942) { return 0.836; }
    return 0.23+0.61*seed;
}

vec2 meadowTile(vec2 p) {
    return clamp(vec2(0.5,0.58)+vec2(0.341,0.702)*p,vec2(0.0),vec2(0.99999));
}
// The leaning plane and the curve within it have separate slopes.
// Intersecting in the plant frame gives parallax in both axes.
vec4 bladeHit(vec3 eye, vec3 ray, int i, int row, float limit) {
    vec4 base = texelFetch(harvestTex,ivec2(i,3*row),0);
    vec4 tilt = texelFetch(harvestTex,ivec2(i,3*row+1),0);
    vec3 n = vec3(-tilt.y,-tilt.z/base.w,tilt.x);
    float den = dot(ray,n);
    if (abs(den) < 0.00001) { return vec4(180.0); }
    float d = dot(base.xyz-eye,n)/den;
    if (d <= 0.001 || d >= limit) { return vec4(180.0); }
    vec3 rel = eye+d*ray-base.xyz;
    float level = rel.y/base.w;
    if (level < 0.0 || level > 1.0) { return vec4(180.0); }
    vec4 bend = texelFetch(harvestTex,ivec2(i,3*row+2),0);
    float fall = droop(bend.z,bend.w);
    float h = 2.0*level/(1.0+fall+sqrt(max(0.0,sq(1.0+fall)-4.0*fall*level)));
    float x = dot(rel.xz,tilt.xy)-h*(bend.x+h*bend.y);
    if (abs(x) > tilt.w+0.0079) { return vec4(180.0); }
    float foot = min(0.0079,0.59*d/(min(resolution.y,1.24*resolution.x)*max(abs(den),0.27)));
    foot = min(0.0079,foot+0.0031*(1.0-smoothstep(0.79,1.672,d)));
    float width = tilt.w*sqrt(max(0.0,1.0-h))*(0.785+0.176*sin(7.64*h+bend.w*8.0));
    if (bend.z > 0.942) {
        float plume = smoothstep(0.767,0.849,h)*(1.0-smoothstep(0.851,1.0,h));
        float comb = abs(fract(42.0*h-0.87*abs(x)/tilt.w+step(0.0,x)*0.443)-0.5);
        float barbs = (0.45+0.55*bell(3.87*comb))*(0.823+0.109*sin(h*119.0+bend.w));
        width = tilt.w*(0.047+0.112*(1.0-h)+0.837*plume*barbs);
    }
    float coverage = min(sat(width/foot),sat(0.5+(width-abs(x))/(2.0*foot)));
    if (coverage < 0.009) { return vec4(180.0); }
    return vec4(d,h,x/max(width,0.00001),coverage);
}
// Preserve the second hit for fractional silhouettes against the
// sky. Rows overlap in depth, so order by ray distance within each tile.
vec4 grass(vec3 eye, vec3 ray) {
    vec4 best = vec4(180.0,-1.0,180.0,-1.0);
    vec2 tile = meadowTile(ray.xy/ray.z);
    ivec2 bin = clamp(ivec2(tile*vec2(128.0,80.0)),ivec2(0),ivec2(127,79));
    for (int row = 0; row < 28; row++) {
        float r = float(row);
        if (r*(0.127+0.0146*r)-eye.z > best.z*ray.z) { break; }
        vec4 flags = texelFetch(gmaskTex,ivec2(bin.x,80*row+bin.y),0);
        if (flags.x+flags.y+flags.z+flags.w == 0.0) { continue; }
        for (int j = 0; j < 4; j++) {
            uint bits = uint(flags[j]);
            for (int k = 0; k < 24; k++) {
                if (bits == 0u) { break; }
                uint next = bits & (bits-1u);
                int index = int(floatBitsToUint(float(bits ^ next)) >> 23u)-127;
                bits = next;
                int i = 24*j+index;
                vec4 hit = bladeHit(eye,ray,i,row,best.z);
                if (hit.x >= best.z) { continue; }
                float id = float(96*row+i);
                if (hit.x < best.x) {
                    best = vec4(hit.x,id,best.x,best.y);
                    if (hit.w >= 1.0) { best = vec4(hit.x,id,hit.x,-1.0); }
                } else {
                    best.z = hit.x;
                    best.w = id;
                }
            }
        }
    }
    return best;
}
vec4 draw(vec2 uv) {
    return grass(camera(),viewRay(uv));
}

void main() { fragColor = draw(v_texCoord); }

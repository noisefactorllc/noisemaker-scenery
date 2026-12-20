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
uniform highp sampler2D worldTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D frondsTex;
uniform highp sampler2D bowerTex;
uniform highp sampler2D visibilityTex;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

vec3 camera() {
    return vec3(0.96*(travel-0.5),0.575+0.28*(altitude-0.5),1.7*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    vec2 yz = turn(vec2(film.y,1.02),-(0.156+0.03*(altitude-0.5)));
    vec2 xz = turn(vec2(film.x,yz.y),0.13*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 sun() { return normalize(vec3(0.613,0.554,1.0)); }

float shaft(vec3 p) {
    vec2 at = (p.xy-p.z*sun().xy/sun().z)/0.045333333+vec2(287.5,220.0);
    vec2 pos = clamp(at,vec2(0.0),vec2(382.999,286.999));
    ivec2 i = ivec2(floor(pos));
    vec2 f = fract(pos);
    vec2 a = texelFetch(solarTex,i,0).rg;
    vec2 b = texelFetch(solarTex,i+ivec2(1,0),0).rg;
    vec2 c = texelFetch(solarTex,i+ivec2(0,1),0).rg;
    vec2 d = texelFetch(solarTex,i+ivec2(1,1),0).rg;
    vec4 lit = vec4(a.y,b.y,c.y,d.y)*smoothstep(vec4(-0.04),vec4(0.11),vec4(p.z+0.083)-vec4(a.x,b.x,c.x,d.x));
    float sunlit = mix(mix(lit.x,lit.y,f.x),mix(lit.z,lit.w,f.x),f.y);
    return mix(sunlit,0.22,smoothstep(0.0,16.0,length(pos-at)));
}

// Solve the rib curvature in the local frond frame. Invert the oblique
// leaflet pitch so the mask and venation track the very same pinna.
vec4 pinnae(vec2 pos, float kind, float width, float t) {
    float s = pos.x;
    float id = fract(kind);
    float rise = (0.141+0.104*id)*sin(s*3.14159);
    if (kind > 1.0) { rise = 0.054*sin(4.71*s); }
    if (kind > 2.0) { rise = 0.017*sin(s*19.0+id*10.0+2.0*t); }
    float y = pos.y-rise;
    float side = sign(y);
    float across = abs(y);
    float aa = clamp(width,0.00035,0.009);
    float midrib = 1.0-smoothstep(0.0011,0.0026+aa,across*(0.56+0.81*s));
    float count = 32.0+floor(id*21.0);
    float span = 0.091*pow(max(0.001,sin(3.14159*s)),0.57)*(1.09-0.56*s);
    float k = 0.48;
    if (kind > 1.0) { count = 12.0+floor(id*14.0); span *= 0.89; k = 0.56; }
    if (kind > 2.0) { count = 47.0; span = 0.079*(1.1-s); k = 1.04; }
    if (across > span*1.25+aa && midrib <= 0.0) { return vec4(0.0); }
    float u = (s-k*across-0.93*sq(across))*count+0.21*side+0.053*sin(s*94.0+id*47.0);
    float seed = hashCell(vec2(floor(u),floor(kind*317.0)+side));
    float reach = across/max(0.001,span*(0.68+0.41*seed));
    float rib = fract(u)-0.5;
    float halfWidth = (0.329+0.081*seed)*sqrt(sat(4.0*reach*(1.0-reach)));
    if (kind > 1.0 && kind < 2.0) { halfWidth *= 0.78; }
    float fall = 1.0-smoothstep(0.71,1.02,reach);
    float cut = max((abs(rib)-halfWidth)/count,(reach-1.0)*span);
    float blade = (1.0-smoothstep(-aa,aa,cut))*step(0.046,s)*fall;
    float vein = exp(-32.0*abs(rib))+0.44*sq(sin(46.0*reach+8.1*abs(rib)));
    float coverage = max(midrib,blade)*smoothstep(0.0,0.066,1.0-s);
    return vec4(coverage,rib*side,seed,vein+midrib);
}

uint candidates(vec3 ray) {
    if (ray.z <= 0.001) { return 4294967295u; }
    vec2 coord = (ray.xy/ray.z)/vec2(0.04,0.05)+vec2(64.0,32.0);
    if (coord.x < 0.0 || coord.y < 0.0 || coord.x >= 128.0 || coord.y >= 64.0) {
        return 4294967295u;
    }
    vec2 pair = texelFetch(visibilityTex,ivec2(coord),0).zw;
    return uint(pair.x) | (uint(pair.y) << 16u);
}
vec4 draw(vec2 uv) {
    ivec2 px = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 hit = texelFetch(worldTex,px,0);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float t = 6.28318530718*fract(time);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    uint mask = candidates(ray);
    for (int g = 0; g < 32; g++) {
        if ((mask & (1u << uint(g))) == 0u) { continue; }
        vec4 lo = texelFetch(bowerTex,ivec2(0,g),0);
        vec4 hi = texelFetch(bowerTex,ivec2(1,g),0);
        vec3 a = (lo.xyz-eye)*inv;
        vec3 b = (hi.xyz-eye)*inv;
        vec3 nearD = min(a,b);
        vec3 farD = max(a,b);
        float start = max(0.0,max(nearD.x,max(nearD.y,nearD.z)));
        if (start >= hit.a || start > min(farD.x,min(farD.y,farD.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec4 root = texelFetch(frondsTex,ivec2(0,i),0);
            vec3 normal = texelFetch(frondsTex,ivec2(3,i),0).xyz;
            float depth = dot(root.xyz-eye,normal)/(dot(ray,normal)+1e-8);
            if (depth <= 0.16 || depth >= hit.a) { continue; }
            vec4 spine = texelFetch(frondsTex,ivec2(1,i),0);
            vec4 across = texelFetch(frondsTex,ivec2(2,i),0);
            vec3 point = eye+ray*depth;
            vec3 rel = point-root.xyz;
            float scale = 2.0*spine.w;
            vec2 pos = vec2(dot(rel,spine.xyz),dot(rel,across.xyz))/scale+vec2(0.5,0.0);
            if (pos.x < 0.0 || pos.x > 1.0 || abs(pos.y) > 0.36) { continue; }
            vec4 leaf = pinnae(pos,root.w,0.71*depth/(min(resolution.y,resolution.x*1.24)*scale),t);
            if (leaf.x < 0.028) { continue; }
            vec3 n = normalize(normal+across.xyz*leaf.y*1.8+spine.xyz*(pos.x-0.5));
            float lit = shaft(point);
            float glint = abs(dot(n,sun()));
            float spec = pow(max(0.0,dot(reflect(ray,n),sun())),28.0);
            float base = 0.15+0.61*leaf.z+0.18*leaf.w;
            vec3 blade = mix(vec3(0.014,0.042,0.006),vec3(0.15,0.25,0.016),sq(base));
            float opening = smoothstep(0.0,0.72,pos.x);
            float mottling = noise2(pos*vec2(187.0,91.0)+vec2(root.w*31.0));
            vec3 green = blade*(0.14+0.51*glint)*(0.43+0.57*opening);
            green += vec3(0.75,0.83,0.032)*lit*glint*base*opening;
            green += vec3(0.43,0.61,0.69)*spec*(0.36+1.12*lit);
            green *= 0.54+0.64*mottling+0.23*leaf.w;
            if (root.w > 2.0) { green *= vec3(0.63,0.51,0.12); }
            hit = vec4(mix(hit.rgb,green,leaf.x),mix(hit.a,depth,smoothstep(0.0,0.77,leaf.x)));
        }
    }
    return hit;
}

void main() { fragColor = draw(v_texCoord); }

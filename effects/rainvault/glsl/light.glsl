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
uniform highp sampler2D solarTex;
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

// Integrate direct light separately. Upsampling rejects beams behind
// near leaves and tree roots using the opaque distance of each ray.
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec2 size = vec2(textureSize(fernTex,0));
    float depth = texelFetch(fernTex,ivec2(uv*size),0).a;
    float path = min(depth,20.0);
    float t = 6.28318530718*fract(time);
    float seed = hashCell(floor(uv*size));
    float haze = 0.0;
    float sunlit = 0.0;
    for (int j = 0; j < 19; j++) {
        float d = (float(j)+seed)*path/19.0;
        vec3 p = eye+ray*d;
        float bank = (0.36+0.57*exp(-abs(1.07-p.y)*1.07))*smoothstep(1.41,5.71,d);
        float transmission = shaft(p);
        // Louvered gaps in the high crown cast ribbons along the solar axis.
        vec2 aperture = p.xy-p.z*sun().xy/sun().z;
        float lateral = aperture.y-0.793*aperture.x;
        float sway = wind*0.052*sin(t*2.0+aperture.x*0.71);
        float windowLight = 1.31*exp(-sq((lateral-0.73+sway)*5.2));
        windowLight += 0.96*exp(-sq((lateral-1.16+sway)*5.7));
        windowLight += 0.84*exp(-sq((lateral-1.96-sway)*6.1));
        windowLight += 0.39*exp(-sq((lateral-2.35+sway)*11.4));
        float wisps = noise2(vec2(0.51*p.z+0.32*sin(t),0.68*p.y+0.33*cos(t)));
        haze += bank;
        sunlit += bank*transmission*(wisps+0.39)*(0.089+1.47*windowLight);
    }
    float strength = (0.25+veil)*path/19.0;
    float air = 1.0-exp(-0.093*haze*strength);
    float halo = exp(-4.13*length(ray-sun()));
    float scatter = sunlit*strength*(0.039+0.379*halo);
    return vec4(air,scatter,halo,path);
}

void main() { fragColor = draw(v_texCoord); }

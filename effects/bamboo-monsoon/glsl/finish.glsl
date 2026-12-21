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
uniform float rain;
uniform float lanterns;
uniform float mist;
uniform float wind;
uniform float focus;
uniform highp sampler2D worldTex;
uniform highp sampler2D glowTex;
in vec2 v_texCoord;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float sq(float x) { return x * x; }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    uint h = (uint(int(floor(p.x*71.0+4.0)))*1597334677u) ^ (uint(int(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return float(h^(h>>16u))*2.32830643654e-10;
}

float pathX(float z) {
    float a = z*(TAU/PERIOD_Z);
    return 0.807*sin(a+0.21)-0.339*cos(2.0*a+0.32)+0.16*sin(3.0*a-1.13);
}
vec3 camera(float t) {
    float z = fract(time)*PERIOD_Z+1.46*(approach-0.5);
    float bob = 0.026*sin(4.0*t);
    return vec3(pathX(z)+0.63*(travel-0.5),1.473+0.37*(altitude-0.5)+bob,z);
}
vec3 viewRay(vec2 uv, float t) {
    vec3 eye = camera(t);
    vec2 film = (uv-vec2(0.5))*resolution/max(1.0,min(resolution.y,resolution.x*1.24));
    vec3 aim = vec3(pathX(eye.z+9.46),1.85+0.28*(altitude-0.5),eye.z+9.46);
    vec3 f = normalize(aim-eye);
    vec3 r = normalize(cross(vec3(0.0,1.0,0.0),f));
    return normalize(0.98*f+r*film.x+cross(f,r)*film.y);
}
vec3 expose(vec3 c) {
    vec3 light = max(c, vec3(0.0));
    float peak = max(light.r, max(light.g, light.b));
    float y = dot(light, vec3(0.24, 0.68, 0.08));
    float hot = smoothstep(1.35, 6.2, y);
    vec3 x = mix(light, vec3(y), 0.22 * hot);
    vec3 film = x * (x + vec3(0.038)) / (x * (x + vec3(0.25)) + vec3(0.32));
    vec3 colorGain = light * ((peak + 0.056) / (peak * (peak + 0.28) + 0.28));
    return sqrt(mix(film, colorGain, 0.24 - 0.17 * hot));
}

// Falling silver monsoon rain streaks & warm out-of-focus rain-mist droplets catching the stone lantern light.
vec3 monsoonRain(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    float rAmp = 0.30 + 0.95 * rain;
    float lBoost = 0.40 + 0.85 * lanterns;
    float slant = 0.053 + 0.093 * wind;
    for (int k = 0; k < 5; k++) {
        float fk = float(k);
        float z = fk * 2.8 + 1.8;
        float dist = (z - 1.46*(approach-0.5)) / max(0.08, ray.z);
        if (dist <= 0.45 || dist >= depth) { continue; }
        vec2 p = eye.xy + ray.xy * dist;
        if (abs(p.x) > 5.5 || p.y < 0.02 || p.y > 7.5) { continue; }
        // Diagonal falling raindrop streaks .
        float spanX = 0.24 + 0.024 * z;
        float spanY = 1.95 + 0.10 * z;
        float fall = fract(time) * 8.0;
        vec2 flow = vec2((p.x + p.y * slant) / spanX + fk * 7.0, (p.y / spanY) + fall + fk * 3.1);
        vec2 cell = floor(flow);
        float id = hash21(vec2(cell.x, wrapMod(cell.y, 8.0) + fk * 19.0));
        vec2 f = fract(flow) - vec2(0.5);
        float dx = f.x - (id - 0.5) * 0.65;
        float dy = f.y;
        float blur = min(0.010, 0.0022 * abs(dist - (2.2 + 12.5 * focus)));
        float wx = (0.00078 + 0.17 * blur) / spanX;
        float wy = 0.092 + 0.058 * id;
        float streak = exp(-sq(dx / max(0.0038, wx))) * (1.0 - smoothstep(0.0, wy, abs(dy)));
        float fade = smoothstep(0.65, 2.4, dist) * smoothstep(0.0, 0.55, depth - dist);
        float warmL = exp(-sq((abs(p.x) - 1.55) * 1.4)) * exp(-sq((p.y - 1.25) * 1.2));
        vec3 col = mix(vec3(0.45, 0.58, 0.52), vec3(1.85, 1.18, 0.45) * lBoost, warmL * 0.72);
        light += col * streak * fade * (0.22 + 0.78 * id) / (1.0 + blur * 55.0);
    }
    return light * rAmp * 0.24;
}

vec3 sampleGlow(vec2 uv) {
    vec2 dims = vec2(textureSize(glowTex, 0));
    vec2 xy = clamp(uv * dims - vec2(0.5), vec2(0.0), dims - vec2(1.001));
    ivec2 i = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec3 c00 = texelFetch(glowTex, i, 0).rgb;
    vec3 c10 = texelFetch(glowTex, i + ivec2(1, 0), 0).rgb;
    vec3 c01 = texelFetch(glowTex, i + ivec2(0, 1), 0).rgb;
    vec3 c11 = texelFetch(glowTex, i + ivec2(1, 1), 0).rgb;
    return mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
}

vec4 draw(vec2 uv) {
    ivec2 dims = ivec2(textureSize(worldTex, 0));
    ivec2 pixel = clamp(ivec2(uv * vec2(dims)), ivec2(0), dims - ivec2(1));
    vec2 q = clamp(uv*vec2(dims)-vec2(0.5),vec2(0.0),vec2(dims)-vec2(1.001));
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    vec4 lo = mix(texelFetch(worldTex,i,0),texelFetch(worldTex,i+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(worldTex,i+ivec2(0,1),0),texelFetch(worldTex,i+ivec2(1),0),f.x);
    vec4 scene = mix(lo,hi,f.y);
    float t = 6.28318530718 * fract(time);
    vec3 radiance = scene.rgb + sampleGlow(uv) * 0.24;
    radiance += monsoonRain(camera(t), viewRay(uv, t), scene.a, t);
    float grain = (hash21(vec2(pixel)) - 0.5) * 0.006;
    return vec4(clamp(expose(radiance) + vec3(grain), vec3(0.0), vec3(1.0)), 1.0);
}

void main() { fragColor = draw(v_texCoord); }

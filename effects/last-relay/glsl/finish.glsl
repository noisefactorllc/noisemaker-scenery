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
uniform highp sampler2D worldTex;
uniform highp sampler2D glowTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x)) * 1597334677u) ^ (uint(int(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
vec2 turn(vec2 p, float a) { return p * cos(a) + vec2(-p.y, p.x) * sin(a); }

vec3 camera() {
    return vec3(-0.35 + 2.4 * (travel - 0.5), 1.05 + 0.48 * (altitude - 0.5), -2.05 + 2.2 * (approach - 0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv - vec2(0.5)) * resolution / min(resolution.y, resolution.x * 1.24);
    vec2 yz = turn(vec2(film.y, 1.01), -(0.202 - 0.035 * (altitude - 0.5)));
    vec2 xz = turn(vec2(film.x, yz.y), 0.14 * (travel - 0.5));
    return normalize(vec3(xz.x, yz.x, xz.y));
}

vec3 expose(vec3 c) {
    vec3 light = max(c, vec3(0.0));
    float peak = max(light.r, max(light.g, light.b));
    float y = dot(light, vec3(0.24, 0.68, 0.08));
    float hot = smoothstep(1.35, 6.2, y);
    vec3 x = mix(light, vec3(y), 0.24 * hot);
    vec3 film = x * (x + vec3(0.038)) / (x * (x + vec3(0.24)) + vec3(0.32));
    vec3 colorGain = light * ((peak + 0.056) / (peak * (peak + 0.27) + 0.28));
    return sqrt(mix(film, colorGain, 0.24 - 0.18 * hot));
}

// Fine world-aligned storm rain streaks catching the lightning flash.
vec3 stormRain(vec3 eye, vec3 ray, float depth, float t) {
    float surge = pow(sat(0.46 + 0.54 * sin(t - 0.45) + 0.24 * sin(3.0 * t + 0.55)), 2.8);
    float flash = (0.35 + 0.65 * ion) * (0.45 + 0.95 * surge);
    vec3 light = vec3(0.0);
    for (int k = 0; k < 6; k++) {
        float fk = float(k);
        float z = fk * 2.85 + 1.95;
        float dist = (z - eye.z) / max(0.08, ray.z);
        if (dist <= 0.40 || dist >= depth) { continue; }
        vec2 p = eye.xy + ray.xy * dist;
        float span = 0.58 + 0.045 * z;
        vec2 flow = (p - vec2(-0.20 * p.y + 0.12 * sin(t + z), -span * fract(time) * 8.0)) / span + vec2(z * 13.0, 0.0);
        vec2 cell = floor(flow);
        cell.y = mod(cell.y, 8.0);
        float id = hashCell(cell);
        vec2 shift = vec2(id, hashCell(cell + vec2(5.0, 29.0)));
        vec2 delta = fract(flow) - vec2(0.5) - (shift - vec2(0.5)) * 0.64;
        float blur = 0.00085 * abs(dist - (1.8 + 8.5 * focus));
        float rad = (0.00046 + 0.00055 * id + blur + dist * 0.00044) / span;
        delta.x += 0.16 * delta.y;
        delta.y *= 0.064;
        float r = dot(delta, delta) / sq(rad);
        float glint = 0.30 + 0.70 * sq(0.5 + 0.5 * sin(2.0 * t + id * 51.0));
        float fade = smoothstep(0.40, 1.6, dist) * smoothstep(0.0, 0.55, depth - dist);
        light += vec3(0.24, 0.42, 0.26) * flash * (exp(-r) + 0.04 * exp(-0.18 * r)) * fade * glint / (1.0 + blur * 88.0);
    }
    return light * motes * 0.62;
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
    ivec2 dims = textureSize(worldTex, 0);
    ivec2 pixel = clamp(ivec2(uv * vec2(dims)), ivec2(0), dims - ivec2(1));
    vec4 scene = texelFetch(worldTex, pixel, 0);
    float t = 6.28318530718 * fract(time);
    vec3 radiance = scene.rgb + sampleGlow(uv) * 0.30;
    radiance += stormRain(camera(), viewRay(uv), scene.a, t);
    radiance *= 1.06;
    float grain = (hashCell(vec2(pixel)) - 0.5) * 0.0065;
    return vec4(clamp(expose(radiance) + vec3(grain), vec3(0.0), vec3(1.0)), 1.0);
}

void main() { fragColor = draw(v_texCoord); }

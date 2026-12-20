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
uniform float uplight;
uniform float brine;
uniform float mist;
uniform float motes;
uniform float focus;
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

vec3 camera(float t) {
    float bob = 0.025 * sin(2.0 * t);
    return vec3(0.55 * (travel - 0.5), 1.85 + 0.38 * (altitude - 0.5) + bob, 1.8 * (approach - 0.5));
}

vec3 viewRay(vec2 uv, float t) {
    vec2 film = (uv - vec2(0.5)) * resolution / min(resolution.y, resolution.x * 1.24);
    vec2 yz = turn(vec2(film.y, 0.96), -(0.06 - 0.03 * (altitude - 0.5)));
    vec2 xz = turn(vec2(film.x, yz.y), -0.06 * (travel - 0.5));
    return normalize(vec3(xz.x, yz.x, xz.y));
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

// Sparkling crystalline salt dust & damp mineral mist motes illuminated by amber and cyan floor sconces.
vec3 saltMotes(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    float uBoost = 0.45 + 0.85 * uplight;
    for (int k = 0; k < 6; k++) {
        float fk = float(k);
        float z = fk * 3.2 + 2.2;
        float dist = (z - eye.z) / max(0.08, ray.z);
        if (dist <= 0.45 || dist >= depth) { continue; }
        vec2 p = eye.xy + ray.xy * dist;
        if (abs(p.x) > 5.2 || p.y < 0.05 || p.y > 6.6) { continue; }
        float span = 0.62 + 0.035 * z;
        vec2 flow = (p - vec2(0.34 * sin(t + z * 0.7), 0.24 * cos(2.0 * t + z * 0.5))) / span + vec2(z * 11.0, fk * 4.3);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id, hashCell(cell + vec2(7.0, 29.0)));
        vec2 delta = fract(flow) - vec2(0.5) - (shift - vec2(0.5)) * 0.64;
        delta += vec2(sin(t * 2.0 + id * 39.0), cos(t + id * 61.0)) * 0.075;
        float blur = min(0.018, 0.0034 * abs(dist - (2.2 + 12.0 * focus)));
        float rad = (0.0016 + 0.0024 * id + 0.38 * blur + dist * 0.00060) / span;
        float r = dot(delta, delta) / sq(rad);
        float glint = sq(0.45 + 0.55 * sin(2.0 * t + id * 57.0));
        float fade = smoothstep(0.45, 1.8, dist) * smoothstep(0.0, 0.55, depth - dist);
        float cyanMix = smoothstep(0.4, 0.85, 0.5 + 0.5 * sin(z * 0.65 + id * 3.0));
        vec3 col = mix(vec3(2.25, 1.55, 0.85), vec3(0.65, 1.55, 1.95), cyanMix) * uBoost;
        light += col * (exp(-r) + 0.07 * exp(-0.18 * r)) * fade * glint / (1.0 + blur * 55.0);
    }
    return light * motes * 0.82;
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
    vec3 radiance = scene.rgb + sampleGlow(uv) * 0.22;
    radiance += saltMotes(camera(t), viewRay(uv, t), scene.a, t);
    float grain = (hashCell(vec2(pixel)) - 0.5) * 0.0065;
    return vec4(clamp(expose(radiance) + vec3(grain), vec3(0.0), vec3(1.0)), 1.0);
}

void main() { fragColor = draw(v_texCoord); }

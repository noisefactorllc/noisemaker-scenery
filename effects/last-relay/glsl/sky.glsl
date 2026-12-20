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
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x)) * 1597334677u) ^ (uint(int(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (vec2(3.0) - 2.0 * f);
    return mix(mix(hashCell(i), hashCell(i + vec2(1.0, 0.0)), f.x),
               mix(hashCell(i + vec2(0.0, 1.0)), hashCell(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.5;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a * noise2(p);
        p = vec2(1.63 * p.x - 1.25 * p.y, 1.25 * p.x + 1.63 * p.y) + vec2(8.31, 3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }

// High-contrast brooding olive-emerald cumulonimbus thunderheads backlit by storm vents.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718 * fract(time);
    vec2 uv = pixel / vec2(512.0, 256.0);
    float az = (uv.x - 0.5) * 3.14159265;
    float el = -0.06 + uv.y * 1.18;

    vec3 ray = normalize(vec3(sin(az) * cos(el), sin(el), cos(az) * cos(el)));
    vec2 slope = ray.xy / max(0.24, ray.z + 0.14);

    vec2 drift1 = vec2(0.28 * cos(t), 0.18 * sin(t));
    vec2 drift2 = vec2(-0.16 * sin(t), 0.14 * cos(t));

    // Billowing multi-scale thunderhead cells with dark overhanging cloud bellies.
    vec2 q = vec2(slope.x * 1.75, slope.y * 2.55) + drift1;
    float w1 = fbm(q * 1.3 + vec2(2.1, 4.7));
    float w2 = fbm(q * 2.3 + vec2(w1 * 1.85, -w1 * 1.25) + drift2);
    float billow = fbm(q * 1.6 + vec2(w2 * 1.55, w1 * 1.1));
    float detail = fbm(q * 4.8 + vec2(w2 * 2.2, -billow * 1.6));
    // Directional vertical cloud shadow derivative (darker undersides, luminous tops).
    float billowUp = fbm((q + vec2(0.05, 0.14)) * 1.6 + vec2(w2 * 1.55, w1 * 1.1));
    float ridgeLit = sat((billow - billowUp) * 3.8 + 0.32);

    float surge1 = pow(sat(0.46 + 0.54 * sin(t - 0.45) + 0.24 * sin(3.0 * t + 0.55)), 2.8);
    float surge2 = pow(sat(0.42 + 0.58 * cos(2.0 * t + 1.05)), 3.6);
    float flash = (0.30 + 0.70 * ion) * (0.42 + 1.35 * surge1 + 0.48 * surge2);

    // Storm charge anvils: bright main anvil upper-right + glowing center-horizon vent.
    float dMain = length((slope - vec2(0.42, 0.36)) * vec2(0.88, 1.15));
    float dMid = length((slope - vec2(0.06, 0.22)) * vec2(0.85, 1.25));
    float dSub = length(slope - vec2(-0.12, 0.14));
    float coreGlow = exp(-2.2 * dMain) * (0.68 + 1.35 * surge1)
                   + 0.48 * exp(-2.6 * dMid) * (0.45 + 0.75 * surge1)
                   + 0.42 * exp(-3.8 * dSub) * (0.32 + 0.95 * surge2);

    float hFactor = smoothstep(-0.04, 0.54, ray.y);
    float thick = smoothstep(0.24, 0.76, billow * 0.76 + detail * 0.32);
    float vent = pow(sat(1.0 - thick), 1.35);
    float silverEdge = sat(smoothstep(0.32, 0.70, detail) * (1.0 - smoothstep(0.50, 0.84, billow)));

    vec3 darkBelly = vec3(0.016, 0.026, 0.022);
    vec3 slateOlive = vec3(0.068, 0.098, 0.072);
    vec3 mossHaze = vec3(0.185, 0.235, 0.180);
    vec3 electricSage = vec3(0.74, 1.04, 0.72);

    // Deep dramatic storm backdrop, brighter along low rain horizon and storm vents.
    vec3 col = mix(mossHaze, darkBelly, pow(hFactor, 0.62));
    vec3 cloudBody = mix(darkBelly * 0.75, slateOlive, ridgeLit * (0.38 + 0.62 * detail));
    col = mix(col, cloudBody, thick * 0.94);

    // Intense internal cloud scattering around the lightning discharge anvil.
    col += electricSage * (vent * 0.95 + silverEdge * 0.72) * (0.24 + 1.18 * coreGlow * flash);
    col += vec3(0.95, 1.35, 0.85) * exp(-5.2 * dMain) * (0.18 + 0.82 * vent) * flash;

    // Distant diagonal rain shafts descending beneath the storm clouds.
    float rainSheet = fbm(vec2(slope.x * 12.0 + slope.y * 2.6 + 0.18 * sin(t), slope.y * 1.3));
    float rainBand = (1.0 - smoothstep(-0.02, 0.26, ray.y)) * smoothstep(0.38, 0.78, rainSheet);
    col = mix(col, mix(mossHaze * 0.72, electricSage * 0.52, 0.38 * coreGlow * flash), rainBand * (0.24 + 0.36 * veil));

    return vec4(max(col, vec3(0.0)), vent);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

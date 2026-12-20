// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution : vec2f,
    time : f32,
    travel : f32,
    drift : f32,
    altitude : f32,
    icebergs : f32,
    glacierBlue : f32,
    ripples : f32,
    twilight : f32,
    warmth : f32,
    _pad : f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;
@group(0) @binding(1) var worldSampler : sampler;
@group(0) @binding(2) var worldTex : texture_2d<f32>;
@group(0) @binding(3) var glowSampler : sampler;
@group(0) @binding(4) var glowTex : texture_2d<f32>;

fn acesTone(x : vec3f) -> vec3f {
    return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), vec3f(0.0), vec3f(1.0));
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let uv = vec2f(uvIn.x, 1.0 - uvIn.y);
    let px = 1.0 / max(uniforms.resolution, vec2f(1.0));
    var col = textureSample(worldTex, worldSampler, uv).rgb;
    let g0 = textureSample(glowTex, glowSampler, uv).rgb;
    let g1 = textureSample(glowTex, glowSampler, clamp(uv + vec2f(px.x * 5.0, px.y * 3.5), vec2f(0.001), vec2f(0.999))).rgb;
    let g2 = textureSample(glowTex, glowSampler, clamp(uv - vec2f(px.x * 5.0, px.y * 3.5), vec2f(0.001), vec2f(0.999))).rgb;
    let g3 = textureSample(glowTex, glowSampler, clamp(uv + vec2f(-px.x * 5.0, px.y * 3.5), vec2f(0.001), vec2f(0.999))).rgb;
    let g4 = textureSample(glowTex, glowSampler, clamp(uv + vec2f(px.x * 5.0, -px.y * 3.5), vec2f(0.001), vec2f(0.999))).rgb;
    let glow = g0 * 0.40 + (g1 + g2 + g3 + g4) * 0.15;

    col += glow * mix(0.14, 0.28, clamp(uniforms.twilight, 0.0, 1.0));
    let w = clamp(uniforms.warmth, 0.0, 1.0);
    col *= vec3f(mix(0.92, 1.08, w), mix(0.97, 1.01, w), mix(1.08, 0.90, w));
    let peak = max(col.r, max(col.g, col.b));
    let excess = max(0.0, peak - 0.619);
    col *= (0.619 + excess / (1.0 + 1.617 * excess)) / max(peak, 0.619);
    col = acesTone(col * 0.96);
    col = pow(max(col, vec3f(0.0)), vec3f(1.0 / 2.2));
    return vec4f(col, 1.0);
}

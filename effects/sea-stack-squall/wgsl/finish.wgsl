// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT
struct Uniforms {
  slot0 : vec4f,
  slot1 : vec4f,
  slot2 : vec4f,
};

@group(0) @binding(0) var<uniform> u : Uniforms;
@group(0) @binding(1) var worldSampler : sampler;
@group(0) @binding(2) var worldTex : texture_2d<f32>;
@group(0) @binding(3) var glowSampler : sampler;
@group(0) @binding(4) var glowTex : texture_2d<f32>;

fn toneMapACES(x : vec3f) -> vec3f {
  let a = 2.51;
  let b = 0.03;
  let c = 2.43;
  let d = 0.59;
  let e = 0.14;
  return clamp((x * (a * x + b)) / (x * (c * x + d) + e), vec3f(0.0), vec3f(1.0));
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
  let uv = vec2f(uvIn.x, 1.0 - uvIn.y);
  let res = u.slot0.xy;
  let horizonBreak = u.slot1.z;
  let exposure = u.slot2.z;
  let texel = 1.0 / res;

  var col = textureSample(worldTex, worldSampler, uv).rgb;
  var glw = textureSample(glowTex, glowSampler, uv).rgb * 0.44;
  glw += textureSample(glowTex, glowSampler, clamp(uv + vec2f( texel.x * 2.5, 0.0), vec2f(0.0), vec2f(1.0))).rgb * 0.14;
  glw += textureSample(glowTex, glowSampler, clamp(uv + vec2f(-texel.x * 2.5, 0.0), vec2f(0.0), vec2f(1.0))).rgb * 0.14;
  glw += textureSample(glowTex, glowSampler, clamp(uv + vec2f(0.0,  texel.y * 2.0), vec2f(0.0), vec2f(1.0))).rgb * 0.14;
  glw += textureSample(glowTex, glowSampler, clamp(uv + vec2f(0.0, -texel.y * 2.0), vec2f(0.0), vec2f(1.0))).rgb * 0.14;

  let haloGain = mix(0.22, 0.46, horizonBreak);
  col += glw * haloGain;

  let expGain = mix(0.76, 1.38, exposure);
  col *= expGain;

  col = toneMapACES(col);
  let shadowTint = vec3f(0.95, 0.99, 1.04);
  let hiTint = vec3f(1.03, 1.00, 0.96);
  let luma = dot(col, vec3f(0.2126, 0.7152, 0.0722));
  col *= mix(shadowTint, hiTint, smoothstep(0.18, 0.82, luma));

  let centered = uv - vec2f(0.5);
  let vig = 1.0 - dot(centered, centered) * 0.28;
  col *= clamp(vig, 0.78, 1.0);

  col = pow(clamp(col, vec3f(0.0), vec3f(1.0)), vec3f(1.0 / 2.2));
  return vec4f(col, 1.0);
}

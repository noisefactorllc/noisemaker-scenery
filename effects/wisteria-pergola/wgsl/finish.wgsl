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
  let sunbeams = u.slot1.y;
  let warmth = u.slot2.z;
  let texel = 1.0 / res;

  var col = textureSample(worldTex, worldSampler, uv).rgb;
  var glw = textureSample(glowTex, glowSampler, uv).rgb * 0.44;
  glw += textureSample(glowTex, glowSampler, clamp(uv + vec2f( texel.x * 2.4, 0.0), vec2f(0.0), vec2f(1.0))).rgb * 0.14;
  glw += textureSample(glowTex, glowSampler, clamp(uv + vec2f(-texel.x * 2.4, 0.0), vec2f(0.0), vec2f(1.0))).rgb * 0.14;
  glw += textureSample(glowTex, glowSampler, clamp(uv + vec2f(0.0,  texel.y * 2.0), vec2f(0.0), vec2f(1.0))).rgb * 0.14;
  glw += textureSample(glowTex, glowSampler, clamp(uv + vec2f(0.0, -texel.y * 2.0), vec2f(0.0), vec2f(1.0))).rgb * 0.14;

  let haloGain = mix(0.24, 0.46, sunbeams);
  col += glw * haloGain;

  let wGain = mix(0.88, 1.18, warmth);
  col *= vec3f(wGain, mix(0.95, 1.06, warmth), mix(1.06, 0.92, warmth));

  col = toneMapACES(col);
  let centered = uv - vec2f(0.5);
  let vig = 1.0 - dot(centered, centered) * 0.24;
  col *= clamp(vig, 0.80, 1.0);

  col = pow(clamp(col, vec3f(0.0), vec3f(1.0)), vec3f(1.0 / 2.2));
  return vec4f(col, 1.0);
}

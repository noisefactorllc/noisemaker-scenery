#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT
precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float swell;
uniform float squall;
uniform float horizonBreak;
uniform float spray;
uniform float basalt;
uniform float drift;
uniform float exposure;

uniform sampler2D worldTex;
uniform sampler2D glowTex;
in vec2 v_texCoord;
out vec4 fragColor;

// Filmic tone response preserving slate storm shadows and golden cloud highlights
vec3 toneMapACES(vec3 x) {
  const float a = 2.51;
  const float b = 0.03;
  const float c = 2.43;
  const float d = 0.59;
  const float e = 0.14;
  return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

void main() {
  vec2 uv = v_texCoord;
  vec2 texel = 1.0 / resolution;

  vec3 col = texture(worldTex, uv).rgb;
  vec3 glw = texture(glowTex, uv).rgb * 0.44;
  glw += texture(glowTex, clamp(uv + vec2( texel.x * 2.5, 0.0), 0.0, 1.0)).rgb * 0.14;
  glw += texture(glowTex, clamp(uv + vec2(-texel.x * 2.5, 0.0), 0.0, 1.0)).rgb * 0.14;
  glw += texture(glowTex, clamp(uv + vec2(0.0,  texel.y * 2.0), 0.0, 1.0)).rgb * 0.14;
  glw += texture(glowTex, clamp(uv + vec2(0.0, -texel.y * 2.0), 0.0, 1.0)).rgb * 0.14;

  float haloGain = mix(0.22, 0.46, horizonBreak);
  col += glw * haloGain;

  float expGain = mix(0.76, 1.38, exposure);
  col *= expGain;

  // Subtle North Atlantic storm grade with cool shadows and warm break highlights
  col = toneMapACES(col);
  vec3 shadowTint = vec3(0.95, 0.99, 1.04);
  vec3 hiTint = vec3(1.03, 1.00, 0.96);
  float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
  col *= mix(shadowTint, hiTint, smoothstep(0.18, 0.82, luma));

  vec2 centered = uv - 0.5;
  float vig = 1.0 - dot(centered, centered) * 0.28;
  col *= clamp(vig, 0.78, 1.0);

  col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2));
  fragColor = vec4(col, 1.0);
}

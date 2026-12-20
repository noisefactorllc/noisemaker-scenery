#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float blossom;
uniform float sunbeams;
uniform float breeze;
uniform float moss;
uniform float petals;
uniform float drift;
uniform float warmth;

uniform sampler2D worldTex;
uniform sampler2D glowTex;
in vec2 v_texCoord;
out vec4 fragColor;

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
  vec2 texel = 1.0 / max(resolution, vec2(1.0));

  vec3 col = texture(worldTex, uv).rgb;
  vec3 glw = texture(glowTex, uv).rgb * 0.44;
  glw += texture(glowTex, clamp(uv + vec2( texel.x * 2.4, 0.0), 0.0, 1.0)).rgb * 0.14;
  glw += texture(glowTex, clamp(uv + vec2(-texel.x * 2.4, 0.0), 0.0, 1.0)).rgb * 0.14;
  glw += texture(glowTex, clamp(uv + vec2(0.0,  texel.y * 2.0), 0.0, 1.0)).rgb * 0.14;
  glw += texture(glowTex, clamp(uv + vec2(0.0, -texel.y * 2.0), 0.0, 1.0)).rgb * 0.14;

  float haloGain = mix(0.24, 0.46, sunbeams);
  col += glw * haloGain;

  float wGain = mix(0.88, 1.18, warmth);
  col *= vec3(wGain, mix(0.95, 1.06, warmth), mix(1.06, 0.92, warmth));

  col = toneMapACES(col);
  vec2 centered = uv - 0.5;
  float vig = 1.0 - dot(centered, centered) * 0.24;
  col *= clamp(vig, 0.80, 1.0);

  col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2));
  fragColor = vec4(col, 1.0);
}

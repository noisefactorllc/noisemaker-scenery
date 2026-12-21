#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float sway;
uniform float altitude;
uniform float sunbeam;
uniform float bounce;
uniform float strata;
uniform float dust;
uniform float shadows;
uniform highp sampler2D worldTex;
uniform highp sampler2D glowTex;
in vec2 v_texCoord;
out vec4 fragColor;

vec4 worldAt(vec2 uv) {
    vec2 size = vec2(textureSize(worldTex,0));
    vec2 p = clamp(uv*size-vec2(0.5),vec2(0.0),size-vec2(1.001));
    ivec2 i = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 a = mix(texelFetch(worldTex,i,0),texelFetch(worldTex,i+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(worldTex,i+ivec2(0,1),0),texelFetch(worldTex,i+ivec2(1,1),0),f.x);
    return mix(a,b,f.y);
}
vec4 glowAt(vec2 uv) {
    vec2 size = vec2(textureSize(glowTex,0));
    vec2 p = clamp(uv*size-vec2(0.5),vec2(0.0),size-vec2(1.001));
    ivec2 i = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 a = mix(texelFetch(glowTex,i,0),texelFetch(glowTex,i+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(glowTex,i+ivec2(0,1),0),texelFetch(glowTex,i+ivec2(1,1),0),f.x);
    return mix(a,b,f.y);
}
vec3 acesFilm(vec3 x) {
    return clamp((x * (2.51 * x + vec3(0.03))) / (x * (2.43 * x + vec3(0.59)) + vec3(0.14)), vec3(0.0), vec3(1.0));
}

vec4 draw(vec2 uv) {
    vec2 px = vec2(1.0) / max(resolution * 0.5, vec2(1.0));
    vec3 col = worldAt(uv).rgb;
    vec3 g0 = glowAt(uv).rgb;
    vec3 g1 = 0.25 * (
        glowAt(clamp(uv + vec2(px.x * 2.4, 0.0), vec2(0.001), vec2(0.999))).rgb +
        glowAt(clamp(uv - vec2(px.x * 2.4, 0.0), vec2(0.001), vec2(0.999))).rgb +
        glowAt(clamp(uv + vec2(0.0, px.y * 2.4), vec2(0.001), vec2(0.999))).rgb +
        glowAt(clamp(uv - vec2(0.0, px.y * 2.4), vec2(0.001), vec2(0.999))).rgb
    );
    col += (0.55 * g0 + 0.45 * g1) * mix(0.22, 0.42, clamp(sunbeam, 0.0, 1.0));
    col = acesFilm(col * 1.06);
    col = pow(max(col, vec3(0.0)), vec3(1.0 / 2.2));
    float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
    vec3 tint = mix(vec3(0.96, 0.94, 1.06), vec3(1.06, 0.99, 0.91), smoothstep(0.16, 0.78, luma));
    col = clamp(col * mix(vec3(1.0), tint, 0.35 + 0.35 * clamp(shadows, 0.0, 1.0)), vec3(0.0), vec3(1.0));
    return vec4(col, 1.0);
}

void main() { fragColor = draw(v_texCoord); }

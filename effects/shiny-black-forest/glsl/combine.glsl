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
uniform float bloom;
uniform float fracture;
uniform float fissure;
uniform float power;
uniform float current;
uniform float spores;
uniform float focus;
uniform float hue;
uniform float gloss;
uniform float halo;
uniform float trailIntensity;
uniform highp sampler2D reefTex;
uniform highp sampler2D trailTex;
out vec4 fragColor;

vec4 draw(vec2 pixel) {
    vec4 sceneColor = texelFetch(reefTex,ivec2(pixel),0);
    ivec2 dims = ivec2(textureSize(trailTex,0));
    vec2 pos = pixel*vec2(dims)/resolution-vec2(0.5);
    ivec2 base = ivec2(floor(pos));
    vec3 light = vec3(0.0);
    float weight = 0.0;
    for (int j = 0; j < 2; j++) {
        for (int i = 0; i < 2; i++) {
            ivec2 tap = base+ivec2(i,j);
            vec4 path = texelFetch(trailTex,clamp(tap,ivec2(0),dims-ivec2(1)),0);
            vec2 f = vec2(1.0)-abs(pos-vec2(tap));
            float w = f.x*f.y/(1.0+4.0*abs(path.a-sceneColor.a));
            light += w*path.rgb;
            weight += w;
        }
    }
    return vec4(sceneColor.rgb+light/max(0.08,weight),sceneColor.a);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

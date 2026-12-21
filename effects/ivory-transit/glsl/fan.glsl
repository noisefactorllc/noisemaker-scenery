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
uniform float sundial;
uniform float moon;
uniform float brine;
uniform float polish;
uniform float encounter;
uniform float exposureLevel;
uniform highp sampler2D profileTex;
out vec4 fragColor;

float phase() { return 6.28318530718*fract(time); }
float mile() { return 144.0*fract(time); }
vec3 camera() {
    float t = phase();
    return vec3(0.51*(travel-0.5)+0.087*sin(4.0*t),1.473+0.57*(altitude-0.5)+0.029*sin(8.0*t),mile());
}
// Project constant extrusion bounds into the cross-section of
// the guideway. Inflate each by the maximum angular error of the bin.
vec4 draw(vec2 pixel) {
    vec2 eye = camera().xy;
    float angle = (pixel.x/2048.0-0.5)*6.28318530718;
    vec2 ray = vec2(sin(angle),-cos(angle));
    vec2 side = vec2(-ray.y,ray.x);
    uint mask = 0u;
    for (int k = 0; k<32; k++) {
        vec4 shape = texelFetch(profileTex,ivec2(k,0),0);
        vec2 offset = shape.xy-eye;
        float error = (length(offset)+length(shape.zw))*0.00165+0.00012;
        float nearSide = abs(dot(side,offset))-dot(abs(side),shape.zw);
        float ahead = dot(ray,offset)+dot(abs(ray),shape.zw);
        if (nearSide<=error && ahead>=-error) { mask |= 1u<<uint(k); }
    }
    return vec4(float(mask&65535u),float(mask>>16u),0.0,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

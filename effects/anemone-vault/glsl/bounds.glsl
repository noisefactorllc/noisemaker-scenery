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
uniform float curl;
uniform float pulse;
uniform highp sampler2D poseTex;
out vec4 fragColor;

float sat(float a) { return clamp(a,0.0,1.0); }

vec3 camera() {
    float t = 6.28318530718*fract(time);
    return vec3(0.721*(travel-0.5)+0.13*cos(t),0.626+0.610*altitude+0.097*sin(2.0*t),1.71*(approach-0.5));
}

// Intersect a scan plane with the articulated fibers. The bottom half
// is viewed from the reflected eye. Store the tangent for subrow coverage.
vec4 draw(vec2 pixel) {
    int strand = int(pixel.x);
    vec3 eye = camera();
    float row = pixel.y;
    if (row>=256.0) { row -= 256.0; eye.y = -eye.y; }
    float y = row/128.0-0.5;
    vec3 a = texelFetch(poseTex,ivec2(0,strand),0).xyz-eye;
    vec3 tip = texelFetch(poseTex,ivec2(64,strand),0).xyz-eye;
    vec3 b = tip;
    float dy = y-tip.y/tip.z;
    if (dy< -0.061 || y>a.y/a.z+0.018) { return vec4(99.0,0.0,0.0,0.0); }
    int i = 0;
    for (int j = 32; j>=1; j = j/2) {
        vec3 p = texelFetch(poseTex,ivec2(i+j,strand),0).xyz-eye;
        if (p.y>p.z*y) { a = p; i += j; }
        else { b = p; }
    }
    vec2 high = a.xy/a.z;
    vec2 low = b.xy/b.z;
    float inv = 1.0/max(0.00001,high.y-low.y);
    float tangent = (high.x-low.x)*inv;
    float f = sat((y-low.y)*inv);
    float z = 1.0/mix(1.0/b.z,1.0/a.z,f);
    float x = low.x+(y-low.y)*tangent;
    if (dy<0.0) { x = low.x; tangent = 0.0; }
    return vec4(x,tangent,z,dy);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

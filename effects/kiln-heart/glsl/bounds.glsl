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
uniform float incline;
uniform float lift;
uniform highp sampler2D poseTex;
out vec4 fragColor;

vec3 camera() {
    return vec3(2.717*(travel-0.5),2.719+0.93*(altitude-0.5),2.19*(approach-0.5));
}
vec3 sun() { return vec3(-0.213,1.0,0.171); }
vec2 projectSun(vec3 p) {
    return (p.xz-p.y*sun().xz-vec2(0.0,14.31))/12.0;
}
// Tight projected hull rectangles for both direct and shadow rays.
vec4 draw(vec2 pixel) {
    int i = int(pixel.y);
    vec3 p = texelFetch(poseTex,ivec2(0,i),0).xyz;
    vec4 a = texelFetch(poseTex,ivec2(1,i),0);
    vec4 b = texelFetch(poseTex,ivec2(2,i),0);
    vec4 c = texelFetch(poseTex,ivec2(3,i),0);
    vec2 lo = vec2(71.0);
    vec2 hi = vec2(-71.0);
    for (int j = 0; j<8; j++) {
        vec3 signCorner = vec3(float(j%2),float((j/2)%2),float(j/4))*2.0-vec3(1.0);
        vec3 world = p+signCorner.x*a.xyz*a.w+signCorner.y*b.xyz*b.w+signCorner.z*c.xyz*c.w;
        vec3 q = world-camera();
        vec2 s = q.xy/(abs(q.xy)+vec2(max(0.001,q.z)));
        if (pixel.x>1.0) { s = projectSun(world); }
        lo = min(s,lo);
        hi = max(s,hi);
    }
    return vec4(lo-vec2(0.00031),hi+vec2(0.00031));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float rain;
uniform float lanterns;
uniform float mist;
uniform float wind;
uniform float focus;
uniform highp sampler2D stemTex;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float pathX(float z) {
    float a = z*(TAU/PERIOD_Z);
    return 0.807*sin(a+0.21)-0.339*cos(2.0*a+0.32)+0.16*sin(3.0*a-1.13);
}
vec3 camera(float t) {
    float z = fract(time)*PERIOD_Z+1.46*(approach-0.5);
    float bob = 0.026*sin(4.0*t);
    return vec3(pathX(z)+0.63*(travel-0.5),1.473+0.37*(altitude-0.5)+bob,z);
}

// Project a conservative screen-space rectangle for both the eye and
// its reflection. The same bounds work at every film aspect and pitch.
vec2 projectBox(vec3 p, float r) {
    vec2 q = p.xy+vec2(r);
    vec2 ratio = q/max(vec2(0.025),vec2(p.z)-sign(q)*r);
    return clamp(ratio*vec2(0.3125,0.45)+vec2(0.5),vec2(0.0),vec2(0.99999));
}
vec4 draw(vec2 pixel) {
    int id = int(pixel.x);
    vec3 eye = camera(TAU*fract(time));
    if (int(pixel.y)%2==1) { eye.y = -eye.y; }
    vec4 a = texelFetch(stemTex,ivec2(id,0),0)-vec4(eye,0.0);
    vec4 b = texelFetch(stemTex,ivec2(id,1),0)-vec4(eye,0.0);
    if (pixel.y>2.0) {
        a = texelFetch(stemTex,ivec2(id,2),0)-vec4(eye,0.0);
        b = a;
        b.y += 0.52;
    }
    if (a.w<0.01 || max(a.z+a.w,b.z+b.w)<0.0) { return vec4(72.0,48.0,-1.0,-1.0); }
    float pad = 0.012;
    vec2 lo = min(projectBox(a.xyz,-a.w-pad),projectBox(b.xyz,-b.w-pad));
    vec2 hi = max(projectBox(a.xyz,a.w+pad),projectBox(b.xyz,b.w+pad));
    // At a crossing of the near plane, project the entire box. The
    // closest endpoint alone need not be the extremum in either axis.
    if (min(a.z-a.w,b.z-b.w)<0.04) {
        vec2 mn = min(a.xy-vec2(a.w+pad),b.xy-vec2(b.w+pad));
        vec2 mx = max(a.xy+vec2(a.w+pad),b.xy+vec2(b.w+pad));
        float farZ = max(a.z+a.w,b.z+b.w)+pad;
        lo = projectBox(vec3(mn,farZ),0.0)*step(vec2(0.0),mn);
        hi = mix(projectBox(vec3(mx,farZ),0.0),vec2(0.99999),step(vec2(0.0),mx));
    }
    return floor(vec4(lo,hi)*vec4(72.0,48.0,72.0,48.0));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

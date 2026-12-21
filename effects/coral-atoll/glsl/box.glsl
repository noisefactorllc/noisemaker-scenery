#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float sunbeams;
uniform float caustics;
uniform float coral;
uniform float clarity;
uniform float surface;
uniform highp sampler2D rootTex;
uniform highp sampler2D stemTex;
out vec4 fragColor;

float bend(float z) {
    float p = z*0.3490658504;
    return 0.303*sin(p)+0.188*cos(2.0*p+1.34)+0.043*sin(5.0*p);
}
vec3 camera() {
    float z = 18.0*fract(travel);
    return vec3(bend(z)+(drift-0.5)*0.93,1.837+1.13*(altitude-0.5),z);
}

// Conservative angular rectangles for each spray and its parent colony.
vec4 draw(vec2 pixel) {
    int i = int(pixel.y);
    int arm = int(pixel.x);
    vec3 eye = camera();
    vec4 lohi = vec4(90.0,90.0,-90.0,-90.0);
    vec4 gene = texelFetch(rootTex,ivec2(1,i),0);
    for (int j = 0; j<8; j++) {
        int ix = 16*arm+2*j;
        vec4 a = texelFetch(stemTex,ivec2(ix,i),0);
        vec3 b = texelFetch(stemTex,ivec2(ix+1,i),0).xyz;
        vec3 r = vec3(a.w);
        if (gene.z<0.235 && arm>0) {
            r.y *= 0.22;
            a = vec4(b,a.w);
        }
        vec3 lo = min(a.xyz,b)-r-eye;
        vec3 hi = max(a.xyz,b)+r-eye;
        float z0 = max(0.001,lo.z);
        float z1 = max(0.001,hi.z);
        lohi = vec4(min(lohi.xy,min(lo.xy/z0,lo.xy/z1)),max(lohi.zw,max(hi.xy/z0,hi.xy/z1)));
        if (gene.z<0.394 && arm>0) { break; }
    }
    return lohi;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

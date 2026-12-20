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
out vec4 fragColor;

float sat(float a) { return clamp(a,0.0,1.0); }

float wrapMod(float x, float m) { return x-m*floor(x/m); }

// A soft colony shadow uses the same upward growth envelope as the tips.
// Store cover and blocker height in coordinates perpendicular to the sun.
vec4 draw(vec2 pixel) {
    vec2 p = vec2(pixel.x-161.0,pixel.y-1.0)/32.0;
    float high = -1.0;
    float sum = 0.0;
    float cloud = 0.0;
    float mean = 0.0;
    for (int i = 0; i<96; i++) {
        vec4 base = texelFetch(rootTex,ivec2(0,i),0);
        float size = base.w;
        vec2 delta = p-base.xz;
        delta.y = wrapMod(delta.y+9.0,18.0)-9.0;
        if (abs(delta.x)>3.3 || abs(delta.y)>4.81) { continue; }
        vec4 gene = texelFetch(rootTex,ivec2(1,i),0);
        float h = base.y+size*0.623;
        vec2 q = (delta+vec2(0.51724,1.07427)*h+vec2(0.32*size*gene.w,0.0))/size;
        q.y -= 0.24*q.x;
        float r = length(q*vec2(1.0,0.88));
        float w = (1.0-smoothstep(0.39,1.09,r));
        if (w>0.0) {
            float tip = h+size*(0.31+0.05*sin(8.0*q.x+4.0*q.y))*(1.0-sat(r));
            if (gene.z<0.235) { tip = h+0.041*size; }
            high = max(high,tip);
            cloud = max(cloud,w);
            mean += tip*w;
            sum += w;
        }
    }
    return vec4(cloud,mean/max(0.0001,sum),high,min(1.0,sum));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

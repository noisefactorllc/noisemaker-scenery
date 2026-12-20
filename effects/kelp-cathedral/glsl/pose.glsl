#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float surge;
uniform float altitude;
uniform float sunrays;
uniform float kelpGlow;
uniform float clarity;
uniform float school;
uniform float plankton;
out vec4 fragColor;

float hash21(vec2 p) {
    vec3 b = fract(vec3(p.xyx)*0.1031);
    b += vec3(dot(b,b.yzx+vec3(33.33)));
    return fract((b.x+b.y)*b.z);
}
// The draw below tabulates the two banks of stipes and the school.
// Reuse the same coordinates, yaw and size for every ray this frame.
vec4 draw(vec2 pixel) {
    float i = floor(pixel.x);
    float line = floor(pixel.y);
    if (line<1.0) {
        float h1 = hash21(vec2(i*5.7+1.3,19.1));
        float h2 = hash21(vec2(i*9.3+4.7,31.7));
        float h3 = hash21(vec2(i*13.1+8.2,47.3));
        float t = 6.28318530718*fract(time);
        float x = (h2-0.5)*7.8+1.55*sin(t+i*0.34);
        float y = 2.51+0.64*sin(x*0.45+0.4)+(h3-0.5)*1.65+0.32*cos(t+h2*6.28318530718);
        return vec4(x,y,5.4+7.7*h1,0.116+0.099*h3);
    }
    float row = floor(i*0.25);
    float fc = 2.0*fract(0.5*i);
    float side = step(0.5,fract(0.25*i))*2.0-1.0;
    float a = hash21(vec2(row*7.3+fc*3.1,side*19.0+5.0));
    float b = hash21(vec2(row*11.7+fc*5.9,side*29.0+13.0));
    float c = hash21(vec2(row*17.1+fc*9.3,side*37.0+7.0));
    float d = hash21(vec2(row*23.3+fc*11.7,side*41.0+17.0));
    if (line<2.0) { return vec4(a,b,c,d); }
    float gap = 0.28+0.67*step(0.620001,d)-0.5*(1.0-step(0.25,d));
    float yaw = (c-0.5)*1.25+side*0.24;
    return vec4(side*(3.15+fc*1.95+gap+0.86*(a-0.5)),(b-0.5)*1.65,sin(yaw),cos(yaw));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

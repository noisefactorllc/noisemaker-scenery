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
uniform float curtain;
uniform float braid;
uniform float power;
uniform float beacon;
uniform float ripples;
uniform float wind;
uniform float snow;
uniform float focus;
uniform highp sampler2D weatherTex;
out vec4 fragColor;

vec4 field(vec2 p) {
    vec2 g = fract(p)*512.0;
    ivec2 i = ivec2(floor(g));
    ivec2 j = (i+ivec2(1)) & ivec2(511);
    vec2 f = fract(g);
    return mix(mix(texelFetch(weatherTex,i,0),texelFetch(weatherTex,ivec2(j.x,i.y),0),f.x),
               mix(texelFetch(weatherTex,ivec2(i.x,j.y),0),texelFetch(weatherTex,j,0),f.x),f.y);
}

// Cross sections through a single folded relief. The horizontal coordinate
// follows the eye ray, so a section can be shared by every pixel in the column.
float arete(vec2 arm, float skew) {
    vec2 sloped = vec2(arm.x+arm.y*skew,arm.y-0.21*arm.x);
    vec2 ridge = abs(sloped);
    float cliff = max(ridge.x+0.23*ridge.y,0.59*ridge.x+0.71*ridge.y);
    return max(cliff,0.32*ridge.x+1.36*ridge.y);
}

vec4 draw(vec2 pixel) {
    vec2 dims = resolution;
    float u = (pixel.x/resolution.x-0.5)*max(1.03,dims.x/dims.y);
    float z = (pixel.y-0.5)/191.0;
    float depth = 0.97+0.68*z-0.065*approach;
    float x = u*depth+0.323*(travel-0.5);
    vec2 xy = vec2(x,z);
    vec2 bend = field(xy*vec2(0.51,0.71)+vec2(0.3,0.17)).rg-vec2(0.5);
    vec2 eroded = xy+vec2(0.097,0.065)*bend;
    vec2 coarse = field(eroded*vec2(1.27,1.37)+vec2(0.03,0.57)).rg;
    vec2 fracture = field(eroded*vec2(3.43,2.8)+vec2(0.53,0.11)).rg;
    vec2 grain = field(xy*vec2(10.1,5.1)+vec2(0.06,0.71)).rg;
    vec2 ridge = eroded+0.011*(fracture-vec2(0.5));
    float rear = 0.39+0.39*bend.x+0.16*(coarse.r-0.5)-1.67*abs(ridge.y-0.88);
    float west = 0.612-1.34*arete(ridge-vec2(-0.715,0.638),-0.43);
    float east = 0.511-0.99*arete(ridge-vec2(0.91,0.72),0.71);
    float saddle = 0.369-0.91*arete(ridge-vec2(0.59,0.588),-0.56);
    float nearWest = 0.39-0.82*arete(ridge-vec2(-0.99,0.34),0.48);
    float nearEast = 0.28-0.69*arete(ridge-vec2(0.77,0.25),-0.44);
    float mountain = max(max(max(west,east),saddle),max(nearWest,nearEast));
    float facet = 1.0-abs(2.0*coarse.x-1.0);
    float couloir = 1.0-abs(2.0*fracture.x-1.0);
    float base = 0.058+0.124*smoothstep(0.27,0.91,abs(x))+0.23*bend.x-0.78*abs(z-0.27);
    float h = max(base,max(rear,mountain));
    h += 0.066*(facet-0.75)+0.014*(couloir-0.74)+0.008*(grain.r-0.48);
    h -= (0.047+0.019*altitude)*(1.0-z);
    h = min(h,-0.036+1.24*z);
    return vec4(h/depth,x,coarse.y,grain.y);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

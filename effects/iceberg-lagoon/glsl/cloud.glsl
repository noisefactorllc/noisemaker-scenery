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
uniform float icebergs;
uniform float glacierBlue;
uniform float ripples;
uniform float twilight;
uniform float warmth;
uniform highp sampler2D grainTex;
out vec4 fragColor;

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }

float bell(float x) { return exp(-x*x); }
float phase() { return 6.28318530718*fract(time); }

vec4 mineral(vec2 p) {
    vec2 q = abs(fract(p*0.5)*2.0-vec2(1.0))*574.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(grainTex,i,0),texelFetch(grainTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(grainTex,i+ivec2(0,1),0),texelFetch(grainTex,i+ivec2(1,1),0),f.x),f.y);
}

// A high layer of wind-streaked cirrus. Integrate optical thickness
// and sample the same layer toward the low sun for shadowing.
float vapour(vec3 p) {
    vec2 q = vec2(0.59,0.27)+p.xz*vec2(0.036,0.053)+vec2(0.03,0.17)*p.y;
    float broad = mineral(q).x;
    float striae = mineral(q*3.111+vec2(0.19*broad)).x;
    return sat(3.12*(0.57*broad+0.43*striae-0.391)-1.11*sq(p.y-1.17));
}

vec4 draw(vec2 pixel) {
    float az = (pixel.x/704.0-0.5)*2.24-0.479;
    float y = sq(pixel.y/176.0);
    vec3 rd = vec3(sin(az)*sqrt(1.0-y*y),y,cos(az)*sqrt(1.0-y*y));
    vec3 sun = normalize(vec3(-0.883,0.039,0.469));
    float mu = sat(dot(rd,sun));
    float slit = bell((az+1.111)*1.479);
    float strength = (0.149+1.31*twilight);
    vec3 gold = vec3(1.0,0.521,0.231)*strength;
    vec3 sky = mix(vec3(0.029,0.079,0.168),vec3(0.156,0.213,0.323),exp(-5.71*y));
    sky += gold*slit*(0.039+0.897*exp(-5.93*y))*bell(4.53*(y-0.113));
    float trans = 1.0;
    vec3 scatter = vec3(0.0);
    float t = phase();
    float stepSize = 0.142/(0.042+y);
    float forward = 0.087/pow(1.49-1.4*mu,1.5);
    for (int k = 0; k<9; k++) {
        float h = 0.541+0.142*float(k);
        vec3 p = vec3(rd.x*h/(y+0.042)+1.071*cos(t),h,rd.z*h/(y+0.042)+0.47*sin(t));
        float d = vapour(p);
        if (d<=0.0) { continue; }
        float vis = exp(-2.31*vapour(p+sun*1.61)-0.87*d);
        float opacity = 1.0-exp(-d*stepSize*0.479);
        vec3 fill = vec3(0.053,0.087,0.143)*(0.71+vis);
        vec3 warm = gold*(0.161*slit+forward*(0.131+0.681*vis));
        scatter += (fill+warm)*trans*opacity;
        trans *= 1.0-opacity;
    }
    vec3 column = scatter+sky*trans;
    // Thin, stretched filaments above a narrow opening at sundown.
    vec2 uv = vec2(az*0.139-0.02*sin(t),y*2.19+0.159*az+0.007*cos(t));
    float veil = mineral(uv).x;
    float curl = mineral(uv*vec2(2.78,4.39)+vec2(0.16,0.067*veil)).x;
    float fibre = mineral(uv*vec2(6.13,9.17)+vec2(0.047*curl,0.23*veil)).x;
    float bank = sat(0.49+0.82*(veil-0.5)+0.47*(curl-0.5)+0.31*(fibre-0.5));
    float gate = bell((y+0.053*az-0.061+0.006*curl)*27.0);
    float twilightBand = bell((y+0.031*az-0.109+0.011*veil)*8.9);
    vec3 ember = vec3(1.0,0.431,0.159)*slit;
    column *= 0.761+0.441*bank;
    column += ember*(gate*0.235+twilightBand*(0.166+0.37*bank))*strength;
    column += vec3(0.328,0.163,0.082)*bank*slit*gate*twilight;
    return vec4(column,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

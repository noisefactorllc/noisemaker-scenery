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
    vec2 q = abs(fract(p*0.5)*2.0-vec2(1.0));
    return texelFetch(grainTex,ivec2(q*575.99),0);
}

// A high layer of wind-streaked cirrus. Integrate optical thickness
// and sample the same layer toward the low sun for shadowing.
float vapour(vec3 p) {
    vec2 q = vec2(0.59,0.27)+p.xz*vec2(0.046,0.034)+vec2(0.03,0.17)*p.y;
    float broad = mineral(q).x;
    float striae = mineral(q*3.111+vec2(0.19*broad)).x;
    return sat(3.12*(0.57*broad+0.43*striae-0.391)-1.11*sq(p.y-1.17));
}

vec4 draw(vec2 pixel) {
    float az = (pixel.x/1024.0-0.5)*2.24-0.479;
    float y = sq(pixel.y/256.0);
    vec3 rd = vec3(sin(az)*sqrt(1.0-y*y),y,cos(az)*sqrt(1.0-y*y));
    vec3 sun = normalize(vec3(-0.883,0.055,0.469));
    float mu = sat(dot(rd,sun));
    float slit = bell((az+1.111)*1.479);
    float strength = (0.159+1.51*twilight);
    vec3 gold = vec3(1.0,0.537,0.319)*strength;
    vec3 sky = mix(vec3(0.023,0.066,0.131),vec3(0.156,0.213,0.323),exp(-5.71*y));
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
    return vec4(scatter+sky*trans,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

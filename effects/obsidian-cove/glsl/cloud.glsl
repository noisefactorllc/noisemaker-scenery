#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float surf;
uniform float foam;
uniform float basalt;
uniform float horizonGlow;
uniform float mist;
uniform float exposure;
uniform highp sampler2D grainTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

vec4 mineral(vec2 p) {
    vec2 q = abs(fract(p*0.5)*2.0-vec2(1.0));
    return texelFetch(grainTex,ivec2(q*575.99),0);
}

float deck(vec3 p) {
    vec2 q = vec2(0.58,0.29)+p.xz*0.092+vec2(-0.13,0.31)*p.y;
    float warp = mineral(q).x;
    float d = mineral(q*2.93+vec2(0.0,0.71*warp)).x;
    return sat(3.21*(0.68*warp+0.32*d-0.401)+0.23-1.17*sq(p.y-1.49));
}

// A storm deck lit from the sea. Advect the density, probe into the sun
// for self-shadow, and accumulate single scattering front to back.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718*fract(time);
    float az = (pixel.x/576.0-0.5)*3.6;
    float el = pixel.y/208.0;
    vec3 rd = vec3(sin(az)*sqrt(1.0-el*el),el,cos(az)*sqrt(1.0-el*el));
    vec3 sun = normalize(vec3(0.639,0.022,1.0));
    float mu = sat(dot(sun,rd));
    float glow = 0.36+0.94*horizonGlow;
    float slit = exp(-sq((az-0.569)*5.21));
    float rayleigh = 1.0-exp(-5.1*el);
    vec3 sky = mix(vec3(0.271,0.349,0.486),vec3(0.087,0.148,0.259),rayleigh);
    sky += glow*vec3(0.988,0.384,0.047)*slit*exp(-el*9.17);
    sky += glow*vec3(3.371,1.651,0.197)*slit*exp(-sq((el-0.021)*113.0));
    float tau = 1.0;
    vec3 clouds = vec3(0.0);
    float range = 1.68/(0.101+el);
    vec3 origin = vec3(0.61*sin(t),0.0,0.32*cos(t));
    float phase = 0.067/pow(1.4489-1.34*mu,1.5);
    for (int i = 0; i<12; i++) {
        float s = (float(i)+0.5)/12.0;
        float distance = (0.571+1.68*s)/(el+0.061);
        vec3 q = rd*distance+origin;
        q.y += 0.019*distance;
        float rho = deck(q);
        if (rho<=0.0) { continue; }
        float d = 0.68*deck(q+sun*0.27)+0.32*deck(q+sun*0.74);
        float light = exp(-4.21*d-0.73*rho);
        float stepA = 1.0-exp(-rho*range*0.43);
        vec3 ambient = mix(vec3(0.136,0.173,0.24),vec3(0.44,0.559,0.723),sat(0.38+0.77*(q.y-1.21)-0.42*rho));
        vec3 gold = glow*vec3(1.0,0.549,0.216)*(0.019+0.32*phase)*light*(0.183+slit);
        vec3 local = ambient+gold+vec3(0.081,0.122,0.197)*light;
        clouds += tau*stepA*local;
        tau *= 1.0-stepA;
        if (tau<0.01) { break; }
    }
    float cloudMask = smoothstep(0.008,0.016+0.034*slit,el);
    return vec4(mix(sky,clouds+tau*sky,cloudMask),1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

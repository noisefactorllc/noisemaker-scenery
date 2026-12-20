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
uniform float wind;
uniform float runnel;
uniform highp sampler2D landTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

// The creek crosses the fallen shelf before bending toward the clearing.
float course(float z) {
    return 0.125*z+0.043*z*z/(1.0+0.034*z)+0.39*sin(z*0.89-0.6)-0.54;
}

float floorAt(vec2 p) {
    vec2 pixel = clamp(p/0.033+vec2(206.5,31.5),vec2(0.0),vec2(510.999,446.999));
    ivec2 i = ivec2(floor(pixel));
    vec2 f = fract(pixel);
    return mix(mix(texelFetch(landTex,i,0).r,texelFetch(landTex,i+ivec2(1,0),0).r,f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0).r,texelFetch(landTex,i+ivec2(1,1),0).r,f.x),f.y);
}

// The chord, cross direction and face normal describe a frond in world space.
// Group sprays by their root for coarse culling.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718*fract(time);
    float g = floor(pixel.y/9.0);
    float j = floor(pixel.y)-g*9.0;
    float side = 1.0-4.0*fract(g*0.5);
    float seed = hashCell(vec2(g,29.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+31.0));
    float z = 2.1+floor(g*0.5)*1.09;
    vec3 foot = vec3(course(z)-side*(1.36+0.72*seed),0.42+0.27*seed,z);
    float scale = 0.38+0.64*seed;
    if (g == 0.0) { foot = vec3(-1.04,0.49,2.12); scale = 1.17; }
    if (g == 1.0) { foot = vec3(1.32,0.44,2.14); scale = 1.23; }
    if (g == 2.0) { foot = vec3(-1.13,0.83,4.88); scale = 1.42; }
    if (g == 3.0) { foot = vec3(2.07,0.82,3.31); scale = 1.84; }
    float yaw = -1.03+1.93*b+0.28*sin(j*2.42);
    float sweep = wind*0.093*sin(t*2.0+g*0.86+1.43*a);
    vec3 chord = vec3(side*cos(yaw)*(0.61+0.44*a),1.07-1.44*j/9.0+sweep,sin(yaw));
    float species = a*0.73;
    if (g >= 16.0) {
        // Sprays on the high boughs and little pendants of lichen.
        float tier = floor((g-16.0)*0.5);
        float u = 0.23+0.22*seed+0.38*fract(g*0.5)*2.0;
        if (j < 5.0) { u = a; }
        foot = vec3(-2.46+3.93*u,2.82+0.51*tier+0.37*sin(u*4.3+tier),4.08+tier*1.75+0.47*sin(u*4.0)+0.046*sin(14.0*u));
        chord = vec3((b-0.47)*1.92,0.68+0.77*(a-0.45)+sweep,0.72*sin(j*2.41));
        scale = 0.91+seed;
        species = 1.19+0.52*b;
        if (j < 5.0) {
            chord = vec3(sweep+0.04,-1.0,0.06*cos(j*1.96));
            scale = 0.17+0.52*b;
            species = 2.25+0.61*a;
        }
    }
    if (g >= 22.0) {
        float x = -0.84-0.81*seed;
        foot = vec3(x,0.74+0.18*seed,4.9+1.37*(g-22.0));
        chord = vec3(0.54+0.97*(a-0.51),b+0.17+sweep,0.56*sin(j*2.41));
        scale = 1.07+1.47*b;
        species = 1.14+0.81*a;
    }
    // Twigs reach past the end of the main bough. Their leaves face
    // the light at different angles and obscure the last exposed joints.
    if (g >= 26.0) {
        float tier = floor((g-26.0)*0.5);
        float u = 0.68+0.31*a;
        foot = vec3(-2.46+3.93*u,2.82+0.51*tier+0.37*sin(u*4.3+tier),4.08+tier*1.75+0.47*sin(u*4.0)+0.046*sin(14.0*u));
        chord = vec3(0.63+0.45*cos(j),0.16+1.18*(b-0.46)+sweep,0.68*sin(j*2.4));
        scale = 0.46+1.05*b;
        species = 1.07+0.82*a;
    }
    if (g < 16.0 || (g >= 22.0 && g < 26.0)) {
        foot.y = floorAt(foot.xz)-0.028;
    }
    vec3 along = normalize(chord);
    vec3 crosswise = normalize(cross(vec3(0.11,0.03,1.0),along));
    if (species < 2.0 && crosswise.y < 0.0) { crosswise = -crosswise; }
    crosswise = normalize(crosswise+(0.57*sin(3.1*j+seed)+sweep)*cross(along,crosswise));
    vec3 face = normalize(cross(along,crosswise));
    if (pixel.x < 1.0) { return vec4(foot+0.5*along*scale,species); }
    if (pixel.x < 2.0) { return vec4(along,0.5*scale); }
    if (pixel.x < 3.0) { return vec4(crosswise,0.36*scale); }
    return vec4(face,0.003);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

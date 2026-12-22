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
uniform float fan;
uniform float sunrise;
uniform float luster;
uniform float chop;
uniform float salinity;
uniform float motes;
uniform float focus;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

// Store the local frame and the surface key once per solid.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718*fract(time);
    float g = floor(pixel.y/12.0);
    float j = floor(pixel.y)-g*12.0;
    float seed = hashCell(vec2(g,17.0));
    float a = hashCell(vec2(g,j));
    float b = hashCell(vec2(g,j+23.0));
    float c = hashCell(vec2(g,j+45.0));
    float side = 1.0-4.0*fract(g*0.5);
    float key = a;

    // Selenite twins rise from a common foot, then fan away from the vein.
    float row = floor(g*0.5);
    float scale = 1.0+row*0.132;
    float z = 7.2+row*(4.7+0.26*row)+2.65*seed;
    float x = side*(3.91+z*0.34*seed+0.65*sin(g*1.71));
    if (g == 3.0) { x = -4.9; }
    if (g == 1.0) { x = -3.9; z = 5.91; }
    if (g == 6.0) { x = 6.1; }
    if (row > 2.0) { x = side*max(abs(x),z*(0.15+0.09*seed)+3.7)+0.052*z; }
    float radius = 0.19+0.56*seed;
    float height = (2.63+6.7*hashCell(vec2(g,91.0)))*scale;
    float spread = j/11.0;
    float lean = (0.23+fan*0.89)*(a-0.53)*spread*2.8;
    float angle = seed*6.28+j*2.4;
    float width = radius*scale*(1.14-0.9*spread)*(0.71+a*0.39);
    float lengthY = height*(1.0-spread*0.8)*(0.68+b*0.38);
    vec3 foot = vec3(x+cos(angle)*spread*scale*2.1,-width-0.3,z+sin(angle)*spread*scale*2.8);
    vec3 direction = vec3(-side*0.094+lean+0.71*(seed-0.5),1.0,0.53*(c-0.5));
    if (g == 1.0 || g == 0.0 || g == 3.0) {
        float nearZ = 3.86;
        float base = -3.28;
        if (g == 0.0) { base = 5.81; nearZ = 6.16; }
        if (g == 3.0) { base = -4.3; nearZ = 8.51; }
        width = (0.53+0.32*c)*(1.0-0.86*spread);
        lengthY = (5.43+2.91*a)*(1.0-0.74*spread);
        foot = vec3(base+cos(angle)*spread*1.61,-width-0.17,nearZ+sin(angle)*spread*1.19);
        direction = vec3(-side*(0.25+0.12*fan)+lean,1.0,0.43*(c-0.5));
    }
    if (row >= 2.0) {
        foot.x = side*(2.01+z*(0.087+0.511*seed))+0.234*z+cos(angle)*spread*scale*1.37;
        lengthY *= 0.65;
        if (row>9.0) {
            foot.z = 21.0+seed*42.0+1.4*cos(angle);
            foot.x = 0.234*foot.z+side*(3.15+(row-10.0)*4.15)+1.8*sin(angle)*spread;
            lengthY = (2.1+4.38*seed)*(1.0-spread*0.81);
            width = (0.25+0.35*c)*(1.1-0.91*spread);
        }
    }
    if (g<4.0 && j>=8.0) {
        lengthY *= 0.23+0.53*a;
        width *= 0.81;
        direction.x -= side*(0.51*c);
        foot.y = -0.07;
    }
    float reach = max(0.0,(abs(foot.x-0.234*foot.z)-0.042*foot.z-width*1.1)/lengthY);
    direction.x = side*max(direction.x*side,-reach);
    vec3 extent = vec3(width,lengthY*0.5,width*(0.37+c*0.42));
    // Reserve the entire camera corridor, even at full manual dolly.
    // The projected cross section cannot exceed its diagonal. Bound
    // forward lean before normalization so the foot stays still in wind.
    float reserve = length(extent.xz)+max(0.0,-direction.z)*lengthY;
    foot.z = max(foot.z,3.62+reserve);
    vec3 center = foot+normalize(direction)*extent.y;
    float yaw = angle+0.21*sin(t+seed*7.0)*fan;

    vec3 axis = normalize(direction);
    vec3 right = normalize(cross(axis,vec3(sin(yaw),0.0,cos(yaw))));
    vec3 front = cross(right,axis);
    if (pixel.x < 1.0) { return vec4(center,key); }
    if (pixel.x < 2.0) { return vec4(right,extent.x); }
    if (pixel.x < 3.0) { return vec4(axis,extent.y); }
    return vec4(front,extent.z);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

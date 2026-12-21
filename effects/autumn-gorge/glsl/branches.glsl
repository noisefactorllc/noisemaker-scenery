#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float rapids;
uniform float maple;
uniform float mist;
uniform float sunbeams;
uniform float leaves;
uniform float warmth;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 36.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    uint h = (uint(int(floor(p.x*71.0+4.0)))*1597334677u) ^ (uint(int(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return float(h^(h>>16u))*2.32830643654e-10;
}
float gorgeX(float z) {
    float a = z*TAU/PERIOD_Z;
    return 0.71*sin(a)-0.36*cos(2.0*a+0.35)+0.13*cos(4.0*a);
}

vec3 boat() {
    float z = fract(travel)*PERIOD_Z;
    float t = TAU*fract(time);
    return vec3(gorgeX(z)+1.15*(sat(drift)-0.5)+0.091*sin(t),1.08+0.045*cos(2.0*t),z);
}

// Every fork inherits its parent's end point, bend and taper. Keep the
// coordinates unwrapped across the loop so no limb stretches over the seam.
vec4 draw(vec2 pixel) {
    int id = int(pixel.x);
    int slot = id%64;
    int station = id/128-2;
    float side = 2.0*float((id/64)%2)-1.0;
    float cell = floor(boat().z/3.0)+float(station);
    vec2 key = vec2(wrapMod(cell,12.0),side);
    float a = hash21(key);
    float b = hash21(key+vec2(0.0,8.0));
    float c = hash21(key+vec2(3.0,2.0));
    float z = 3.0*cell+0.28+2.43*a;
    float rootX = gorgeX(z)+side*(3.55+0.62*b);
    float rise = 0.51+0.43*b+0.91*c;
    vec3 root = vec3(rootX,0.065,z);
    vec3 bend = root+vec3(-side*0.33,1.52+rise,0.52*a-0.21);
    vec3 hub = bend+vec3(side*(0.27-0.88*c),0.86+0.32*b,0.52*c-0.19);
    vec3 start = root;
    vec3 end = bend;
    float r0 = 0.23+0.077*a;
    float r1 = 0.145;
    if (slot==1) {
        start = bend;
        end = hub;
        r0 = 0.155;
        r1 = 0.105;
    } else if (slot==2) {
        start = mix(root,bend,0.61);
        end = root+vec3(-side*(0.18+0.38*c),-0.079,-0.73);
        r0 = 0.081;
        r1 = 0.023;
    } else if (slot>=4) {
        int groupId = slot-4;
        if (slot>=8) { groupId = (slot-8)/2; }
        if (slot>=16) { groupId = (slot-16)/4; }
        if (slot>=32) { groupId = (slot-32)/8; }
        float f = float(groupId);
        float phi = (f-1.39)*1.27+0.83*(a-0.5);
        vec2 seed = key+vec2(3.09*f);
        float j = hash21(seed+vec2(4.7));
        vec3 axis = vec3(-side*cos(phi),0.08+0.93*j,sin(phi));
        start = hub;
        if (groupId==0 || groupId==2) { start = bend; }
        end = start+axis*(0.67+0.56*b);
        r0 = 0.078+0.021*j;
        r1 = 0.047;
        for (int k = 0; k<3; k++) {
            if (slot<(8<<uint(k))) { break; }
            int bit = (slot>>uint(2-k))%2;
            if (slot<32) { bit = (slot>>uint(1-min(k,1)))%2; }
            if (slot<16) { bit = slot%2; }
            float m = 2.0*float(bit)-1.0;
            seed += vec2(17.3+7.2*m,3.4*m);
            j = hash21(seed);
            phi += m*(0.38+0.72*j);
            float pitch = 0.69*axis.y+0.73*(j-0.62);
            axis = vec3(-side*cos(phi),pitch,sin(phi));
            start = end;
            end = start+axis*(0.634-0.127*float(k))*(0.72+0.51*j);
            r0 = r1;
            r1 *= 0.54;
        }
    }
    // A low, pendulous fork grows down the bank beside the exposed roots.
    if (slot==3) {
        start = mix(root,bend,0.67);
        end = start+vec3(-side*(0.57+0.52*c),0.085+0.38*b,0.61*a-0.35);
        r0 = 0.057;
        r1 = 0.014;
    }
    if (pixel.y<1.0) { return vec4(start,r0); }
    return vec4(end,r1);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

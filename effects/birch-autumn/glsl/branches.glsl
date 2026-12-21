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
uniform float canopy;
uniform float sunbeams;
uniform float leaves;
uniform float mist;
uniform float warmth;
uniform highp sampler2D rootTex;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 32.0;

float hash21(vec2 p) {
    uint h = (uint(int(floor(p.x*71.0+4.0)))*1597334677u) ^ (uint(int(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return float(h^(h>>16u))*2.32830643654e-10;
}

float trail(float z) {
    float a = z*TAU/PERIOD_Z;
    return 1.66*sin(a-0.16)-0.691*cos(2.0*a+0.62)+0.236*cos(3.0*a+0.74);
}
vec3 walker() {
    float z = PERIOD_Z*fract(travel);
    float t = TAU*fract(time);
    float x = trail(z)+1.18*(drift-0.5)+0.045*sin(2.0*t);
    return vec3(x,1.371+0.051*cos(3.0*t)+0.67*(altitude-0.5),z);
}

// The same lean defines the visible silver stem and its light-space projection.
vec3 axis(vec4 plant) {
    vec2 k = plant.xz*vec2(1.0,0.0)+vec2(0.0,plant.w*53.0);
    return vec3(0.147*(hash21(k)-0.5),1.0,0.123*(hash21(k+vec2(7.3))-0.5));
}

// Tapered pieces describe each path-side birch. Outlying
// trees keep the same stem and subdivide less in the distant crowns.
vec4 draw(vec2 pixel) {
    int id = int(pixel.x)+1536*(int(pixel.y)/2);
    int s = id%64;
    int station = id/128-3;
    int row = int(floor(walker().z*0.5))+station;
    int rank = 0;
    if (s>=32) { rank = 1+(s-32)/8; s = s%8; }
    int side = (id/64)%2;
    int slot = 2*rank+side;
    int ring = (row+16)%16;
    vec4 plant = texelFetch(rootTex,ivec2(slot,ring),0);
    vec3 root = plant.xyz+vec3(0.0,0.0,2.0*float(row-ring));
    vec2 seed = vec2(float(slot),float(ring));
    float a = hash21(seed+vec2(9.53));
    float b = hash21(seed+vec2(11.29));
    float c = hash21(seed+vec2(16.97));
    vec3 lean = axis(plant);
    float h = 3.17+2.34*b;
    vec3 base = root+0.94*lean;
    vec3 elbow = root+h*lean;
    vec3 fork = elbow+lean*(1.39+1.56*a)+vec3(0.53*(b-0.5),0.0,0.38*(a-0.5));
    vec3 head = fork+lean*(2.19+1.93*c)+vec3(0.86*(c-0.5),0.0,0.72*(b-0.5));
    vec3 start = root;
    vec3 end = base;
    float r = plant.w;
    float r0 = r*1.76;
    float r1 = r;
    if (s==1) {
        start = base;
        end = elbow;
        r0 = r;
        r1 = r*0.813;
    } else if (s==2) {
        start = elbow;
        end = fork;
        r0 = r*0.82;
        r1 = r*0.54;
    } else if (s==3) {
        start = fork;
        end = head;
        r0 = r*0.55;
        r1 = r*0.16;
    } else if (s>=4 && s<8 && rank==0) {
        float rot = 1.571*float(s)+6.28*c;
        start = mix(root,base,0.553+0.093*cos(rot));
        end = root+vec3(0.492*cos(rot),0.13+0.083*sin(rot),0.463*sin(rot));
        r0 = r*0.44;
        r1 = r*0.161;
    } else if (s>=4) {
        int branch = (s-8)/3;
        int depth = s%3;
        if (rank==0) { depth = (s-8)%3; }
        else { branch = s-4; depth = 0; }
        float f = float(branch);
        seed += vec2(7.37*f,5.73*f);
        float j = hash21(seed+vec2(1.36));
        float k = hash21(seed+vec2(7.38));
        float angle = 2.39996*f+5.67*a;
        vec3 v = vec3(cos(angle),0.558+0.598*j,sin(angle));
        start = mix(elbow,fork,(f+k)*0.15);
        if (rank==0 && branch>=6) { start = mix(fork,head,0.28+0.52*k); }
        vec3 knee = start+v*(0.73+0.83*k);
        if (rank!=0) { knee += vec3(0.0,0.16,0.0); }
        end = knee;
        r0 = r*(0.198+0.174*j);
        r1 = r0*0.49;
        if (depth>0) {
            float yaw = angle+(float(depth)-1.52)*(0.37+1.17*j);
            start = knee;
            float slope = v.y*0.61+0.47*(k-0.52)-0.46*float(depth-1);
            end = start+vec3(cos(yaw),slope,sin(yaw))*(0.69+0.33*j);
            r0 = r1;
            r1 = r0*0.21;
        }
    }
    if (int(pixel.y)%2==0) { return vec4(start,r0); }
    return vec4(end,r1);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

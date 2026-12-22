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
uniform float sunlight;
uniform float flowers;
uniform float wind;
uniform float clouds;
uniform float chop;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float wave() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = wave();
    return vec3(0.791*(travel-0.5)+0.121*sin(2.0*t),1.761+0.41*(altitude-0.5)-0.17*(approach-0.5),1.57*(approach-0.5)-0.621);
}
vec3 windmill(int k) {
    if (k==0) { return vec3(0.079,0.23,14.31); }
    if (k==1) { return vec3(-7.71,-0.51,26.71); }
    return vec3(-21.17,-1.17,41.17);
}
float side(float z) { return -2.91-0.591*z+0.971*sin(0.391*z); }

// Offset landings and stepped foundations follow the falling headland.
vec4 draw(vec2 pixel) {
    int i = int(pixel.x);
    float n = float(i);
    float a = hashCell(vec2(n,11.0));
    float b = hashCell(vec2(n,21.0));
    float c = hashCell(vec2(n,37.0));
    vec3 p = vec3(0.0);
    vec3 e = vec3(1.0);
    float kind = 0.0;
    if (i<20) {
        p = vec3(0.21,-1.317-0.089*n,-2.1+0.551*n);
        e = vec3(1.71,1.581,0.281);
    } else if (i<30) {
        float k = n-20.0;
        p = vec3(-1.117+0.071*cos(k),-0.131-0.177*k,-1.81+1.102*k);
        e = vec3(0.201+0.024*c,1.061+0.041*a,0.559);
        kind = 1.0;
    } else if (i<35) {
        float k = n-30.0;
        p = vec3(3.751+0.37*b,-1.49-0.611*k,2.751+k*4.111);
        e = vec3(2.371+0.39*b,4.531+0.79*a,2.091);
        if (i==30) { e.z = 3.61; }
        kind = 2.0;
    } else if (i<41) {
        int j = (i-35)/2;
        p = windmill(j);
        if (i%2==1) {
            p.y += 1.811;
            e = vec3(2.051,2.891,2.051);
            kind = 3.0;
        } else {
            p.y += 5.431;
            e = vec3(2.183,0.75,2.183);
            kind = 4.0;
        }
    } else if (i<44) {
        p = windmill(i-41)+vec3(0.0,-4.0,2.41);
        e = vec3(3.117,4.0,5.171);
        kind = 5.0;
    } else if (i<80) {
        float k = float((i-44)/3);
        float row = float((i-44)%3);
        float z = 6.91+3.47*k+1.617*row+0.91*b;
        float x = side(z)+2.337+2.651*row+0.39*a;
        float roof = -3.11+row*1.171+1.419*b-0.037*z;
        if (i==44) { x = -3.811; roof = -2.29; }
        if (i==45) { x = -2.791; roof = -1.89; }
        if (i==46) { x = 0.441; z = 10.41; roof = -1.38; }
        p = vec3(x,roof-3.71,z);
        e = vec3(1.319+0.71*c,3.71,1.51+0.79*a);
        kind = 2.0;
        if (i==46) { kind=0.0; }
    } else if (i<96) {
        float k = n-80.0;
        float z = 1.841+3.13*k;
        float x = side(z)+1.481;
        float y = -2.211+0.931*a-0.031*z;
        p = vec3(x,y-4.31,z);
        e = vec3(3.211+0.79*b,4.391,2.677+0.31*c);
        kind = 6.0;
    } else if (i<100) {
        float k = n-96.0;
        p = vec3(1.117,-0.271-0.391*k,3.441+2.731*k);
        e = vec3(0.41,0.51,0.419);
        kind = 1.0;
    } else if (i<104) {
        float k = n-100.0;
        p = vec3(1.079,0.613-0.391*k,3.441+2.731*k);
        e = vec3(0.279,0.379,0.279);
        kind = 7.0;
    } else if (i<110) {
        float k = n-104.0;
        p = vec3(-1.71+k*0.589,0.319,10.011);
        e = vec3(0.071,0.077,1.611);
        kind = 8.0;
    } else if (i<114) {
        p = vec3(-2.231+4.011*float(i%2),-0.571,8.511+2.971*float((i-110)/2));
        e = vec3(0.063,0.87,0.061);
        kind = 8.0;
    } else if (i<116) {
        p = vec3(-0.211,0.191,8.511+2.971*float(i%2));
        e = vec3(2.241,0.071,0.081);
        kind = 8.0;
    } else if (i<136) {
        float k = float((i-116)/5);
        float f = float((i-116)%5);
        float z = 4.171+4.311*k;
        p = vec3(1.079+0.23*(b-0.5)+0.119*sin(wave()+n),2.531+0.19*f-0.417*k,z-2.271+0.711*f);
        e = vec3(0.144+0.071*a,0.149+0.073*b,0.171+0.079*c);
        kind = 9.0;
    } else {
        int j = (i-136)%24+44;
        float k = float((j-44)/3);
        float row = float((j-44)%3);
        float z = 7.13+3.47*k+1.617*row;
        p = vec3(side(z)+0.141+2.771*row,-3.391+row*1.071+1.419*hashCell(vec2(float(j),21.0))-0.051*z,z);
        if (j<47) { p = vec3(-2.671+0.117*n-16.117,-1.37,8.71+0.131*n-17.79); }
        e = vec3(0.491+0.317*a,0.37+0.171*b,0.53+0.371*c);
        kind = 9.0;
    }
    if (i>=160 && i<240) {
        float id = floor((n-160.0)*0.25);
        float j = float(i%4);
        float z = 1.59+2.31*id+2.4*(c-0.5);
        float x = side(z)-0.47-1.097*j+1.21*b;
        float y = -2.97-0.74*j-0.029*z+0.81*(a-0.5);
        float h = max(1.81+1.43*c,(7.83+y)/1.31);
        p = vec3(x,y-h,z);
        e = vec3(0.93+0.73*b,h,0.817+1.23*a);
        kind = 6.0;
    }
    if (i>=240 && i<304) {
        int id = (i-240)/4;
        float k = float(id);
        float seed = 44.0+float(id);
        float row = float(id%3);
        float level = float(id/3);
        float ca = hashCell(vec2(seed,11.0));
        float cb = hashCell(vec2(seed,21.0));
        float cc = hashCell(vec2(seed,37.0));
        float z = 6.91+3.47*level+1.617*row+0.91*cb;
        float x = side(z)+2.337+2.651*row+0.39*ca;
        float roof = -3.11+row*1.171+1.419*cb-0.037*z;
        if (id==0) { x = -3.811; roof = -2.29; }
        if (id==1) { x = -2.791; roof = -1.89; }
        if (id==2) { x = 0.441; z = 10.41; roof = -1.38; }
        float dx = 1.319+0.71*cc;
        float dz = 1.51+0.79*ca;
        int detail = i%4;
        kind = 1.0;
        if (detail==0) {
            p = vec3(x-0.41,roof+0.31,z+0.53);
            e = vec3(0.14,0.39+0.14*cb,0.17);
        } else if (detail==1) {
            p = vec3(x-dx+0.071,roof+0.11,z);
            e = vec3(0.12,0.17,dz+0.04);
        } else if (detail==2) {
            p = vec3(x,roof+0.11,z-dz+0.06);
            e = vec3(dx+0.05,0.179,0.11);
        } else {
            p = vec3(x+0.24,roof+0.035,z+0.41);
            e = vec3(0.93,0.61+0.23*cb,0.87);
            kind = 10.0;
            if (i%3==0) { p.y -= 0.51; }
        }
        if (id==2) {
            p = vec3(-4.571+0.43*float(detail),-1.914,7.571);
            e = vec3(0.279,0.379,0.279);
            kind = 7.0;
        }
    }
    if (i>=304) {
        float j = n-304.0;
        p = vec3(0.119-0.79*a,0.37+b*0.31,12.117+0.17*j);
        e = vec3(0.49+0.21*b,0.51+0.27*c,0.391+0.12*a);
        kind = 9.0;
    }
    if (i>=104 && i<116) { p.x -= 0.731; }
    if (i>=160 && i<240) {
        p.x -= 1.071;
        e.x *= 0.71;
    }
    if (i>=304) {
        float k = n-304.0;
        float pot = floor(k*0.25);
        p = vec3(1.071+0.11*sin(3.1*k),1.041-0.391*pot+0.093*c,3.441+2.731*pot+0.137*cos(k));
        e = vec3(0.137+0.057*a,0.151+0.147*c,0.163+0.093*b);
    }
    if (pixel.y<1.0) { return vec4(p-camera(),kind); }
    return vec4(e,a);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float turquoise;
uniform float sunlight;
uniform float focus;
uniform float motes;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}




float phase() { return fract(time)*6.28318530718; }

vec4 draw(vec2 pixel) {
    int groupId = int(pixel.y)/2;
    int i = int(pixel.x);
    float k = float(i);
    float g = float(groupId);
    float v = floor(pixel.y)-2.0*g;
    float t = phase();
    float a = hashCell(vec2(k,g));
    float b = hashCell(vec2(k,g+43.0));
    float c = hashCell(vec2(k,g+91.0));
    float r = 0.0;
    vec3 p = vec3(0.0);
    if (groupId==0) {
        float u = (k+v)/80.0;
        float sag = sin(3.1415926*fract(4.0*u));
        p = vec3(-3.817+8.111*u,3.851-0.627*sag,3.791+0.094*sag*sin(2.0*t+4.171*u));
        p.y += 0.057*(a-0.5);
        r = 0.069+0.029*c;
    } else if (groupId==1) {
        float strand = floor(k/20.0);
        float u = (float(i%20)+v)/20.0;
        float x = -3.817+(strand+0.5)*2.02775;
        float h = 0.357+0.111*cos(strand*2.69);
        float sag = sin(3.1415926*fract((x+3.817)/2.02775));
        p = vec3(x+0.091*u*cos(t+strand),3.851-0.627*sag-h*u,3.791+0.094*sag*sin(2.0*t+4.171*(x+3.817)/8.111)+0.081*u*sin(t+strand));
        r = 0.039+0.013*b;
    } else if (groupId<6) {
        float tier = floor((g-2.0)*0.5);
        float side = float(groupId%2)*2.0-1.0;
        float u = (k+v)/80.0;
        float sag = sin(3.1415926*fract(8.0*u));
        p = vec3(side*(5.379+1.191*tier)-side*sag*(0.139+0.061*cos(t+g)),2.911+2.691*tier-0.451*sag,2.531+16.11*u);
        r = 0.071+a*0.029;
    } else if (groupId<8) {
        float u = (k+v)/80.0;
        float sag = sin(3.1415926*fract(6.0*u));
        p = vec3((u-0.5)*7.811,3.697+3.211*(g-6.0)-0.359*sag,16.221-0.067*sag*(1.0+sin(t+g)));
        r = 0.057+0.017*b;
    } else if (groupId==8) {
        float u = floor(k/8.0);
        float angle = 6.283185*(hashCell(vec2(u,3.0))+0.071*cos(t+u));
        p = vec3(-0.211+2.811*cos(u*2.41),0.027,4.911+u*1.071);
        p += vec3(0.157*cos(t+u)+cos(angle+a*6.28)*b*0.431,0.013*sin(t*3.0+k)+0.029*v,0.211*sin(t+u)+sin(angle+a*6.28)*b*0.431);
        r = 0.041+0.039*c;
    } else if (groupId==9) {
        float j = floor(k/20.0);
        r = 0.009+0.051*pow(c,5.0);
        p = vec3(-3.161+0.791*j+0.611*a,1.047-0.199*(j+1.0)+r*0.69,2.591+1.251*b);
        if (j==0.0 && length(p.xz-vec2(-2.811,3.271))<0.357) { p.z -= 0.431; }
        p.y += 0.011*v;
    } else {
        float u = (g-10.0)/8.0;
        vec3 base = vec3(-5.991,4.711,14.711);
        vec3 elbow = vec3(-5.611+0.271*cos(g),8.191+0.43*sin(g),13.911+0.53*cos(g*31.0));
        vec3 aim = vec3(-7.81+5.217*u,7.971+3.917*cos(u*9.17+3.117),13.417+1.3*sin(18.31*u));
        aim.y = max(7.681+0.3*cos(u*31.0),aim.y+1.317);
        float unit = floor((k-2.0)/13.0);
        vec3 branch = mix(elbow,aim,0.471+unit*0.101);
        vec3 tip = branch+vec3(0.879*cos(unit*11.71+g)-0.197,0.831*sin(unit*3.91+g),0.831*cos(unit+g));
        if (i==0) {
            p = mix(base,elbow,v);
            r = 0.197-0.071*v;
        } else if (i==1) {
            p = mix(elbow,aim,v);
            r = 0.121-0.099*v;
        } else if ((i-2)%13==0) {
            p = mix(branch,tip,v);
            r = 0.057-0.033*v;
        } else if ((i-2)%13==2) {
            p = tip+vec3(0.031*cos(g+t),-2.311-0.97*a,0.091*sin(t+k))*v;
            r = 0.029-0.021*v;
        } else {
            p = mix(branch,tip,0.391+0.611*a)+v*vec3(0.741*cos(b*6.28)+0.071*cos(2.0*t+k),0.471*(c-0.411),0.879*sin(b*6.28));
            r = mix(0.391,0.217,v);
        }
    }
    return vec4(p,r);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

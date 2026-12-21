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
uniform float fill;
uniform float pressure;
uniform float lamps;
uniform float weather;
uniform float focus;
uniform float motes;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float tide() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float level() { return -0.291+0.761*fill+0.037*sin(2.0*tide()); }

vec3 camera() {
    float t = tide();
    return vec3(-2.465+0.876*(travel-0.5)+0.171*cos(t),1.916+0.487*(altitude-0.5),0.43+1.549*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float narrow = 1.0-smoothstep(0.69,1.31,resolution.x/resolution.y);
    vec2 screen = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.271);
    vec2 yz = turn(vec2(screen.y,1.024-0.031*narrow),-0.004+0.031*sin(tide()));
    vec2 xz = turn(vec2(screen.x,yz.y),-0.216-0.059*narrow+0.091*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,max(0.01,xz.y)));
}

vec3 lantern(float k) {
    return vec3(-3.913,4.105-0.387*k,5.918+2.177*k);
}
float swing(float k) { return 0.071*sin(tide()*3.0+k*2.73)+0.039*sin(5.0*tide()+k); }
float flame(float k) { return (0.961+0.041*sin(tide()*7.0+2.19*k)+0.037*sin(tide()*11.0+1.31*k))*(0.17+1.611*lamps); }

vec3 mooring() { return vec3(-3.428,0.819,3.965); }

// Each lintel has its own lip. The lowest outlets feed the wave
// surface and the ballistic particles with the same launch conditions.
vec4 spill(int k, int tier) {
    float wing = 1.0;
    if (k%2==0) { wing = -1.0; }
    float along = 0.834-0.097*wing+0.057*float(tier);
    if (k>=2) { along = 2.42+0.118*wing; }
    if (k>=4) { along = 1.418+0.137*wing; }
    if (k>=6) { along = 2.891+0.051*wing; }
    float lip = 0.703-0.134*float(tier);
    float angle = 0.213+0.011*pressure+0.0017*sin(2.0*tide());
    float y = 1.645+1.311*float(tier);
    float x = 1.041+wing*(0.009+0.021*pressure+cos(angle)*along-sin(angle)*lip);
    float z = 11.97-sin(angle)*along-cos(angle)*lip;
    float v = 0.094+pressure*(0.097+0.063*sin(17.91*float(k)));
    if (tier==0) { v = 0.428+pressure*(0.514+0.257*sin(17.91*float(k))); }
    if (k==8) { x = 1.041; z = 11.281; y = 2.471; }
    return vec4(x,y,z,v);
}
vec4 outlet(int k) { return spill(k,0); }

vec4 draw(vec2 pixel) {
    int groupId = int(pixel.y)/2;
    int i = int(pixel.x);
    float k = float(i);
    float g = float(groupId);
    float v = floor(pixel.y)-2.0*g;
    float t = tide();
    bool detail = groupId >= 27;
    if (detail) { groupId -= 22; }
    float a = hashCell(vec2(k,g));
    float b = hashCell(vec2(k,g+43.0));
    float c = hashCell(vec2(k,g+91.0));
    if (detail) { g -= 22.0; }
    float r = 0.0;
    vec3 p = vec3(0.0);
    if (groupId>=18) {
        vec4 head = outlet(groupId-18);
        float duration = sqrt(max(0.0,2.0*(head.y-level())/9.81));
        float z = head.z-head.w*duration;
        float f = fract((7.0+floor(b*5.0))*fract(time)+a);
        float angle = b*6.283185;
        float reach = 0.118+0.677*c;
        float height = (0.071+0.741*sq(c))*(0.71+0.517*pressure);
        float y = level()+4.0*height*f*(1.0-f)-0.027;
        p = vec3(head.x+cos(angle)*(0.13+reach*f),y,z+sin(angle)*reach*f-0.217*f);
        r = (0.006+0.014*b)*smoothstep(0.0,0.19,f)*(1.0-smoothstep(0.67,1.0,f));
        return vec4(p-camera(),r);
    }
    if (groupId<3) {
        float u = (k+v)/80.0;
        float coil = u*14.191+1.719;
        float twist = u*163.11+g*2.094395;
        float rad = 0.238+0.015*cos(twist);
        p = mooring()+vec3(rad*sin(coil),0.197+0.197*u+0.017*sin(twist),rad*cos(coil));
        r = 0.021;
    } else if (groupId==3) {
        float j = floor(k*0.1);
        float phi = (float(i%10)+v)*0.6283185;
        float l = 0.111*j+0.073*cos(phi);
        float w = 0.037*sin(phi);
        float ang = j*1.571;
        float y = 0.051+0.261*sq(max(0.0,1.0-l*2.11));
        p = mooring()+vec3(0.221+0.711*l+0.7*w*cos(ang),y+w*sin(ang),-0.113-0.701*l+0.71*w*cos(ang));
        r = 0.014;
    } else if (groupId==4) {
        float ring = floor(k/20.0);
        float u = (float(i%20)+v)/20.0;
        float h = 0.113*(1.0-0.741*u);
        float phi = -1.571+8.1*u;
        float z = 0.0;
        vec2 q = vec2(-0.419+h*cos(phi),0.117+h*sin(phi));
        float lamp = floor(ring/2.0);
        if ((i/20)%2==1) {
            q = vec2(-0.541,0.0)+0.491*vec2(1.0-cos(1.571*u),-1.0+sin(1.571*u));
        }
        p = lantern(lamp)+vec3(q,z);
        r = 0.017;
    } else if (groupId<13) {
        float tuft = floor(k*0.125)+(g-5.0)*10.0;
        float z = 1.409+0.107*tuft+0.11*sin(1.171*tuft);
        float x = -4.147+0.231*sin(17.11*tuft)+0.146*cos(tuft);
        if (tuft<21.0) { z = 2.84+0.081*tuft; x = -3.829+0.166*sin(2.64*tuft); }
        if (detail) {
            float blade = floor(k*0.5);
            a = hashCell(vec2(blade,g+115.0));
            b = hashCell(vec2(blade,g+125.0));
            c = hashCell(vec2(blade,g+133.0));
            x += 0.416*(a-0.348);
            z += 0.351*(c-0.427);
        }
        float y = 0.819+0.111*min(4.0,floor(max(0.0,z-4.371)/0.519+step(4.371,z)));
        if (z>=8.235) { y = 1.263+0.111*floor((z-8.235)/0.519+1.0); }
        float wind = 0.057*sin(3.0*t+z*1.91);
        vec3 origin = vec3(x,y-0.073,z);
        if (detail) {
            float f = 0.5*(float(i%2)+v);
            float tall = 0.347+0.447*b;
            vec3 arc = vec3(0.63*(a-0.467)+wind,tall*(1.36-0.719*f),0.414*(c-0.5));
            p = origin+arc*f;
            r = mix(0.0063,0.0014,f);
        } else {
            vec3 offset = vec3(0.444*(a-0.5)+wind,0.134+0.346*b,0.461*(c-0.5));
            p = origin+v*offset;
            r = mix(0.006,0.002,v);
            if (i%3==0) { r += v*(0.006+0.021*b); }
        }
    } else {
        float z = 11.71+2.411*sin(g*7.31);
        float x = 7.311+1.41*(g-13.0);
        float ht = 4.104+0.857*sin(g*2.39);
        if (groupId==17) { x = -5.84; ht = 5.714; z = 13.913; }
        vec3 root = vec3(x,2.591,z);
        if (i<8 && !detail) {
            float u = (k+v)/8.0;
            p = root+vec3(0.19*u*sin(g*18.71),u*ht,0.0);
            r = 0.083-0.072*u;
        } else {
            float id = float(max(i-8,0)/4);
            if (detail) { id = float(i/4)*0.916; }
            float az = 2.399*id+g;
            float u = 0.29+0.039*id;
            float len = (1.781+0.367*sin(id*7.11))*sqrt(1.071-u);
            vec3 foot = root+vec3(0.19*u*sin(g*18.71),u*ht,0.0);
            vec3 axis = vec3(cos(az),0.103+0.237*b,sin(az));
            float h = 0.017+0.071*hashCell(vec2(id,g+13.0));
            vec3 limb = vec3(cos(az),h,sin(az))*len;
            if (i%4==0) {
                p = foot+v*limb;
                r = 0.023-0.016*v;
            } else {
                vec3 twig = vec3(0.437*(a-0.5),0.054*b,0.519*(c-0.5))+axis*(0.176+0.267*c);
                p = foot+limb*(0.57+0.411*a)+v*twig;
                r = (0.049+0.053*sqrt(1.0-u))*mix(0.611,1.0,v);
            }
        }
    }
    return vec4(p-camera(),r);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

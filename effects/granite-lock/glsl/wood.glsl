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



float sq(float a) { return a*a; }

float tide() { return 6.28318530718*fract(time); }
float level() { return -0.291+0.761*fill+0.037*sin(2.0*tide()); }
vec3 camera() {
    float t = tide();
    return vec3(-2.041+0.981*(travel-0.5)+0.171*cos(t),2.061+0.571*(altitude-0.5),0.19+1.919*(approach-0.5));
}
vec3 lantern(float k) {
    return vec3(-3.913,3.921-0.337*k,4.421+2.69*k);
}

vec3 mooring() { return vec3(-3.079,0.819,3.243); }

// Catenary links, braided turns, wall brackets and plants, all in the camera frame.

// Solve the projected free fall from each leaking lintel.
// The velocity and release altitude also locate the foam source below.
vec4 outlet(int k) {
    float wing = 1.0;
    if (k%2==0) { wing = -1.0; }
    float along = 1.211-0.151*wing;
    float y = 4.277;
    if (k>=2) { along = 2.371+0.237*wing; y = 2.971; }
    if (k>=4) { along = 0.691+0.237*wing; y = 1.66; }
    if (k>=6) { along = 3.091; y = 4.23; }
    if (k==8) { along = 0.0; y = 2.411; }
    float angle = 0.213+0.011*pressure+0.0017*sin(2.0*tide());
    float z = 11.97-sin(angle)*along-0.39;
    float v = 0.311+pressure*(0.531+0.271*sin(17.91*float(k)));
    return vec4(1.041+wing*along*cos(angle),y,z,v);
}
vec4 draw(vec2 pixel) {
    int groupId = int(pixel.y)/2;
    int i = int(pixel.x);
    float k = float(i);
    float g = float(groupId);
    float v = floor(pixel.y)-2.0*g;
    float t = tide();
    float a = hashCell(vec2(k,g));
    float b = hashCell(vec2(k,g+43.0));
    float c = hashCell(vec2(k,g+91.0));
    float r = 0.0;
    vec3 p = vec3(0.0);
    if (groupId>=18) {
        vec4 head = outlet(groupId-18);
        float duration = sqrt(max(0.0,2.0*(head.y-level())/9.81));
        float deflect = step(3.319,head.y)+step(2.117,head.y);
        float z = head.z-head.w*duration-0.219*deflect;
        head.x += 0.11*deflect*sin(float(groupId-18)*7.11);
        float f = fract((7.0+floor(b*5.0))*fract(time)+a);
        float angle = b*6.283185;
        float reach = 0.091+0.69*c;
        float height = (0.071+0.741*sq(c))*(0.71+0.517*pressure);
        float y = level()+4.0*height*f*(1.0-f)-0.027;
        p = vec3(head.x+cos(angle)*(0.13+reach*f),y,z+sin(angle)*reach*f-0.217*f);
        r = (0.009+0.017*b)*smoothstep(0.0,0.19,f)*(1.0-smoothstep(0.67,1.0,f));
        return vec4(p-camera(),r);
    }
    if (groupId<3) {
        float u = (k+v)/80.0;
        float coil = u*14.191+1.719;
        float twist = u*163.11+g*2.094395;
        float rad = 0.249+0.017*cos(twist);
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
        float x = -4.181+0.149*sin(17.11*tuft)+0.131*c;
        if (int(tuft)%5==1) { x = -2.317-0.091*b; }
        if (tuft<6.0) { x = -3.631+0.137*sin(3.17*tuft); }
        float stairZ = z-1.791*step(8.235,z);
        float y = 0.819+0.111*min(4.0,floor(max(0.0,stairZ-4.371)/0.519+step(4.371,stairZ)));
        if (z>8.235) { y += 0.111*floor((z-8.235)/0.519+1.0); }
        float wind = 0.061*sin(3.0*t+z*1.91);
        vec3 offset = vec3(0.43*(a-0.5)+wind,0.113+0.291*b,0.39*(c-0.5));
        p = vec3(x,y-0.011,z)+v*offset;
        r = mix(0.009,0.002,v);
        if (i%3==0) { r += 0.019*sin(b*1.1); }
    } else {
        float z = 11.71+2.411*sin(g*7.31);
        float x = 6.311+1.211*(g-13.0);
        float ht = 3.171+0.891*sin(g*2.39);
        if (groupId==17) { x = -5.417; ht = 4.19; z = 14.91; }
        vec3 root = vec3(x,2.591,z);
        if (i<8) {
            float u = (k+v)/8.0;
            p = root+vec3(0.19*u*sin(g*18.71),u*ht,0.0);
            r = 0.131-0.111*u;
        } else {
            float id = float((i-8)/4);
            float az = 2.399*id+g;
            float u = 0.29+0.039*id;
            float len = (1.31+0.291*sin(id*7.11))*sqrt(1.1-u);
            vec3 foot = root+vec3(0.19*u*sin(g*18.71),u*ht,0.0);
            vec3 axis = vec3(cos(az),0.171+0.291*b,sin(az));
            float h = 0.173+0.117*hashCell(vec2(id,g+13.0));
            vec3 limb = vec3(cos(az),h,sin(az))*len;
            if (i%4==0) {
                p = foot+v*limb;
                r = 0.049-0.031*v;
            } else {
                vec3 twig = vec3(0.47*(a-0.5),0.21*b,0.41*(c-0.5))+axis*(0.29+0.171*c);
                p = foot+limb*(0.57+0.411*a)+v*twig;
                r = (0.071+0.029*sqrt(1.0-u))*mix(0.611,1.0,v);
            }
        }
    }
    return vec4(p-camera(),r);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform highp sampler2D townTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}



float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }

float wave() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = wave();
    return vec3(0.63*(travel-0.5)+0.077*sin(2.0*t),1.671+0.471*(altitude-0.5)-0.17*(approach-0.5),1.811*(approach-0.5));
}

vec3 trunk(float id, float u) {
    float root = 3.531+4.111*id;
    float z = root+0.113*sin(17.0*u+id)+0.391*u*u;
    float x = 1.077-0.171*u-0.11*cos(11.47*u+id);
    return vec3(x,3.191*u-0.391-0.47*id,z);
}

vec3 branch(float layer, float u) {
    float t = wave();
    float id = max(0.0,floor(layer/8.0)-2.0);
    float az = layer*2.399+0.371*cos(t+layer*7.3);
    float h = 0.69+0.271*hashCell(vec2(layer,73.0));
    vec3 a = trunk(id,h);
    vec3 b = vec3(0.971+0.31*sin(az),2.491+0.39*sin(1.71*layer)-0.471*id,3.977+1.217*cos(az)+4.111*id);
    vec3 curve = vec3(0.071*sin(az*3.1+u*5.1),0.13*cos(az+u*2.1),0.061*sin(az));
    return mix(a,b,u)+u*(1.0-u)*3.71*curve;
}
// Tangled flowering thyrses growing from twisting branches and terrace pots.
vec4 draw(vec2 pixel) {
    int i = int(pixel.x);
    float k = float(i);
    int bundle = i/80;
    float groupId = float(bundle);
    float j = float(i%80);
    float a = hashCell(vec2(k,71.0));
    float b = hashCell(vec2(k,113.0));
    float c = hashCell(vec2(k,49.0));
    float r = hashCell(vec2(floor(k/10.0),91.0));
    float u = fract(j*0.1);
    float t = wave();
    float key = 0.0;
    vec3 p = vec3(0.0);
    vec3 e = vec3(0.0);
    if (bundle<7) {
        float layer = floor(k/10.0);
        float az = layer*2.399+0.371*cos(t+layer*7.3);
        float x = 0.971+0.31*sin(az);
        float y = 2.571+0.39*sin(1.71*layer)-0.611*sq(u);
        float z = 3.911+1.217*cos(az)+0.211*u;
        float size = 0.043+0.053*a;
        if (bundle>=3 && bundle<5) {
            float h = groupId-2.0;
            y -= 0.471*h;
            z += h*4.111;
        } else if (bundle>=5) {
            float id = floor((k-400.0)/20.0);
            x = -3.719-0.83*id+0.591*sin(az);
            y = -1.071+0.37*r-0.111*id;
            z = 7.771+id*2.711;
            vec3 bed = texelFetch(townTex,ivec2(136+int(id),0),0).xyz+camera();
            x = bed.x+0.43*sin(az);
            y = bed.y+0.11+0.113*sin(az);
            z = bed.z-0.371;
            size *= 1.917;
        }
        float stem = 0.39+0.217*r;
        vec3 offset = vec3(0.171*(b-0.5),0.171*(c-0.5),0.217*(a-0.5));
        offset += vec3(0.11*u*cos(az),stem*(u-0.33),0.171*u*sin(az));
        offset += 0.071*u*vec3(sin(t+layer),cos(2.0*t+az),sin(t*3.0+layer));
        p = vec3(x,y,z)+offset;
        e = vec3(1.0,0.79+0.31*c,0.911+0.31*b)*size;
        key = 0.01+0.971*sat(0.59*r+0.41*b);
    } else if (bundle==7) {
        float id = floor(j/20.0);
        float v = fract(j/20.0);
        vec3 q = trunk(id,v);
        vec3 next = trunk(id,v+0.05);
        p = 0.5*(q+next);
        e = abs(q-next)*0.5+vec3(0.061-0.031*v);
        key = 1.0+id*0.21;
    } else if (bundle==8) {
        if (j<36.0) {
            float id = floor(j/12.0);
            int part = int(j)%12;
            vec3 middle = vec3(-1.21+id*0.731,-1.373,9.631+0.231*id);
            if (part<4) {
                p = middle+vec3(0.191*(2.0*float(part%2)-1.0),0.221,0.171*(float(part/2)*2.0-1.0));
                e = vec3(0.023,0.221,0.023);
            } else if (part<6) {
                p = middle+vec3(0.191*(2.0*float(part%2)-1.0),0.671,0.171);
                e = vec3(0.023,0.27,0.023);
            } else if (part<9) {
                p = middle+vec3(0.0,0.431,-0.131+0.131*float(part-6));
                e = vec3(0.231,0.031,0.061);
            } else {
                p = middle+vec3(0.0,0.691+0.103*float(part-9),0.171);
                e = vec3(0.217,0.033,0.017);
            }
            key = 2.0;
        } else if (j<41.0) {
            p = vec3(-0.481,-0.713,9.131);
            e = vec3(0.731,0.037,0.331);
            if (j>36.0) {
                p = vec3(-0.481+0.619*(float(i%2)*2.0-1.0),-1.033,8.891+0.49*floor((j-37.0)*0.5));
                e = vec3(0.037,0.369,0.037);
            }
            key = 3.0;
        } else if (j<64.0) {
            p = vec3(-0.211,0.349,8.471+(j-41.0)*0.137);
            e = vec3(2.199,0.027,0.057);
            key = 3.0;
        } else {
            float id = floor((j-64.0)/4.0);
            float offset = 4.101+id*4.111;
            float side = 2.0*float(i%2)-1.0;
            p = vec3(1.19,1.011-0.37*id,offset+0.51*side);
            e = vec3(0.051,0.67,0.19);
            key = 2.0;
            if ((i/2)%2==1) {
                p = vec3(1.221,1.011-0.37*id+0.623*side,offset);
                e = vec3(0.079,0.051,0.381);
                key=4.0;
            }
        }
    }
    if (i>=720) {
        float layer = floor(float(i-720)/4.0);
        float w = 0.25*float(i%4);
        vec3 start = branch(layer,w);
        vec3 tip = branch(layer,w+0.25);
        p = (start+tip)*0.5;
        e = abs(start-tip)*0.5+vec3(0.021-0.011*w);
        key = 1.0;
    }
    if (pixel.y<1.0) { return vec4(p-camera(),key); }
    return vec4(e,a);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

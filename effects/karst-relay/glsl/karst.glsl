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
uniform float sag;
uniform float sunrise;
uniform float overgrowth;
uniform float haze;
uniform float enamel;
uniform float swing;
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

// Lay out a repeating valley. Store the signed radius of each column,
// its crown height, and two scales of erosion at the same horizontal point.
vec2 crag(vec2 p, vec2 axis, float w, float h, vec2 prev) {
    vec2 v = p-axis;
    v.y -= 48.0*floor(v.y/48.0+0.5);
    float d = length(v)-w;
    if (d < prev.x) { return vec2(d,h); }
    return prev;
}
vec4 draw(vec2 pixel) {
    vec2 p = (pixel-vec2(512.0,0.0))*0.09375;
    vec2 s = vec2(71.0,-43.0);
    float side = sign(p.x);
    float row = floor(p.y/12.0);
    float lane = max(0.0,floor((abs(p.x)-14.0)/10.0));
    for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
            float u = lane+float(i);
            if (u < 0.0) { continue; }
            float v = row+float(j);
            float id = 4.0*fract(v*0.25);
            vec2 k = vec2((1.0+u)*side,id);
            float x = 18.1+10.0*u+5.711*hashCell(k);
            float z = (0.219+hashCell(k+vec2(5.0))*0.511+v)*12.0;
            float h = -29.61+28.17*hashCell(k+vec2(13.0))+u*2.01;
            float w = 2.1+3.11*hashCell(k+vec2(131.0));
            s = crag(p,vec2(x*side,z),w,h,s);
        }
    }
    s = crag(p,vec2(-12.71,9.71),4.831,2.79,s);
    s = crag(p,vec2(-11.47,16.13),2.491,-11.3,s);
    s = crag(p,vec2(-14.51,24.19),3.117,-7.9,s);
    s = crag(p,vec2(-15.71,38.11),4.91,-14.3,s);
    s = crag(p,vec2(12.117,17.11),3.71,-16.31,s);
    s = crag(p,vec2(15.1,38.0),4.39,-6.91,s);
    s = crag(p,vec2(10.39,43.0),2.91,-11.1,s);
    s = crag(p,vec2(1.71,6.51),2.37,-24.1,s);
    s = crag(p,vec2(-3.11,29.11),2.17,-16.91,s);
    s = crag(p,vec2(0.0,34.0),4.173,-13.631,s);
    p.y = abs(p.y-24.0);
    p.x += 0.41*p.y;
    float grit = fbm(p*2.33);
    float lobe = fbm(p*0.517+vec2(17.0));
    float d = s.x+(1.271+0.421*overgrowth)*(lobe-0.51)+0.913*(grit-0.511);
    float h = s.y+6.311*(lobe-0.491)+1.913*(grit-0.517)-1.1*max(0.0,s.x+0.57);
    vec2 base = pixel*0.09375-vec2(48.0,34.0);
    float apron = 1.0-smoothstep(1.71,3.91,length(base));
    float pad = 1.0-smoothstep(0.491,1.871,length(base-vec2(15.1,4.0)));
    h = mix(h,-13.141+0.11*grit,apron);
    h = mix(h,-6.711+0.09*grit,pad);
    return vec4(d,h,grit,lobe);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

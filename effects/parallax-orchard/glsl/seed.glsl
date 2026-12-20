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
uniform float sunset;
uniform float storm;
uniform float curl;
uniform float ferrous;
uniform float sway;
uniform float charge;
uniform float buoyancy;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}



float sq(float a) { return a*a; }

float sweep() { return 6.28318530718*fract(time); }
float origin() { return 42.0*fract(travel); }
vec3 camera() {
    float t = sweep();
    return vec3(1.471*(approach-0.5)+0.419*cos(t),0.917+1.171*altitude+0.117*sin(2.0*t),origin());
}

// Groups at different distances share one period. The far group drifts
// across the mountains, while the camera can pass underneath the others.
vec4 draw(vec2 pixel) {
    float key = floor(pixel.x);
    float t = sweep();
    float id = key;
    float side = 1.0-4.0*fract((key+1.0)*0.5);
    float h = hashCell(vec2(key,19.0));
    float a = hashCell(vec2(key,11.0));
    float b = hashCell(vec2(key,73.0));
    float cloud = floor(key/16.0);
    float z = 5.611+id*2.631+0.891*(h-0.51);
    float size = 0.331+0.471*a;
    float x = side*(4.171+5.631*b+0.31*cloud);
    float y = 1.611+0.71*a+2.471*h;
    if (key<8.0) {
        size = 0.79+0.671*h;
        z = 6.09+5.25*key;
        x = side*(3.37+2.371*b);
        y = 2.471+a*2.531;
    } else if (key>15.5) {
        x = side*(4.311+b*17.931);
        size *= 0.611+0.371*h;
        y += 6.71*sq(a);
    }
    float f = t+(11.7*key+0.29);
    x += sway*(0.49*cos(f)+0.31*sin(t*2.0+17.3*key));
    z += sway*0.71*sin(f);
    y += buoyancy*(0.731*cos(t*2.0+31.0*a)+0.211*sin(t*3.0+key));
    vec3 eye = camera();
    float dz = 42.0*fract((z-eye.z+3.97)/42.0)-3.97;
    if (key>=40.0) { dz += 29.71; }
    if (key==0.0) {
        x = -2.791+0.271*sway*cos(t);
        y = 2.571+0.371*buoyancy*cos(2.0*t);
        size = 1.679;
    }
    float spin = 2.0*t*(1.0+floor(1.71*a))+a*11.73;
    float fade = 1.0-smoothstep(28.0,37.0,dz);
    if (key>=40.0) { fade = smoothstep(26.0,39.7,dz)*(1.0-smoothstep(56.11,66.0,dz)); }
    if (key>=17.0 && key<40.0 && b<0.641) { fade = 0.0; }
    if (key>=40.0) { size *= 0.711; }
    // Collapse distant silhouettes below a pixel before recycling.
    // Keeping shells opaque preserves depth ordering at overlaps.
    size *= max(fade,0.0001);
    if (pixel.y<1.0) { return vec4(x-eye.x,max(size+0.711,y)-eye.y,dz,size); }
    return vec4(fade,spin,0.113*sin(f)-0.097*side,b);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

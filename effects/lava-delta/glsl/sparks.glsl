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
uniform float surf;
uniform float sheen;
uniform float twilight;
uniform float incandescence;
uniform float steam;
uniform float ejecta;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}



float sq(float a) { return a*a; }

float wave() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = wave();
    return vec3(2.371+2.471*(approach-0.5)+0.237*cos(2.0*t),3.117+1.611*altitude,24.0*fract(travel));
}
vec2 impact(float id) {
    if (id < 0.5) { return vec2(0.77,3.19); }
    if (id < 1.5) { return vec2(3.671,5.89); }
    if (id < 2.5) { return vec2(0.411,15.51); }
    return vec2(3.511,18.11);
}

// Independent grains of spatter and water start at each entry point.
vec4 draw(vec2 pixel) {
    float id = floor(pixel.x);
    float k = floor(id/160.0);
    vec2 mouth = impact(k);
    vec3 eye = camera();
    float z = 24.0*fract((mouth.y-eye.z+3.0)/24.0)-3.0;
    float a = hashCell(vec2(id,17.0));
    float b = hashCell(vec2(id,23.0));
    float c = hashCell(vec2(id,61.0));
    float angle = 6.2831853*c;
    float life = fract(a+(5.0+floor(5.0*b))*fract(time));
    float push = 0.61+0.317*cos(wave()*5.0+1.91*k);
    float reach = 0.411+1.311*b;
    float up = 2.11+6.317*sq(hashCell(vec2(id,71.0)))*push;
    vec3 v = vec3(0.611+cos(angle)*reach,up,sin(angle)*reach-0.391);
    vec3 p = vec3(mouth.x-eye.x+0.171+0.241*(a-0.5),0.11-eye.y,z-0.171);
    p += v*life-vec3(0.0,(up+0.11)*life*life,0.0);
    float bright = smoothstep(0.0,0.071,life)*(1.0-smoothstep(0.53,1.0,life))*smoothstep(0.0,1.17,z)*(1.0-smoothstep(13.0,20.0,z));
    return vec4(p,bright);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

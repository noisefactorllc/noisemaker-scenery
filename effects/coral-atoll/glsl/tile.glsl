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
uniform float sunbeams;
uniform float caustics;
uniform float coral;
uniform float clarity;
uniform float surface;
uniform highp sampler2D spanTex;
out vec4 fragColor;

vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float phase() { return 6.28318530718*fract(time); }
float bend(float z) {
    float p = z*0.3490658504;
    return 0.303*sin(p)+0.188*cos(2.0*p+1.34)+0.043*sin(5.0*p);
}
vec3 camera() {
    float z = 18.0*fract(travel);
    return vec3(bend(z)+(drift-0.5)*0.93,1.837+1.13*(altitude-0.5),z);
}
vec3 sight(vec2 uv) {
    float aspect = resolution.x/resolution.y;
    vec2 slope = (uv-vec2(0.5))*vec2(aspect,1.0)*1.029*max(1.0,min(1.71,1.22/aspect));
    vec3 eye = camera();
    return normalize(vec3(turn(slope,0.019*sin(phase()+0.84))+vec2((bend(eye.z+5.8)-eye.x)*0.147,-0.086+0.187*(1.84-eye.y)),1.0));
}

// Each channel holds an exact integer bit mask for nearby colonies.
vec4 draw(vec2 pixel) {
    vec2 size = vec2(192.0,112.0);
    vec3 d = sight(pixel/size);
    vec2 q = d.xy/d.z;
    vec2 tol = (vec2(resolution.x/resolution.y,1.0)+vec2(0.11))/size;
    vec4 bits = vec4(0.0);
    for (int i = 0; i<96; i++) {
        vec4 b = texelFetch(spanTex,ivec2(0,i),0);
        if (q.x+tol.x>=b.x && q.y+tol.y>=b.y && q.x-tol.x<=b.z && q.y-tol.y<=b.w) {
            bits[i/24] += float(1u<<uint(i%24));
        }
    }
    return bits;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

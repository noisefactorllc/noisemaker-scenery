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
uniform float filaments;
uniform float fluting;
uniform float spread;
uniform float undulation;
uniform float transmission;
uniform float dew;
uniform float veil;
uniform float focus;
uniform float aperture;
uniform float drift;
uniform highp sampler2D barkTex;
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

vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float phase() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = phase();
    float z = (approach-0.5)*1.131;
    return vec3(-0.133+0.761*(travel-0.5)+0.117*sin(2.0*t),0.611+0.381*altitude-0.091*cos(t),z);
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    float tall = 1.0-smoothstep(0.67,1.439,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.271*resolution.x);
    p = turn(p,0.033*sin(t+0.171)+0.013*cos(2.0*t));
    vec2 yz = turn(vec2(p.y,0.891-0.151*tall),-0.177+0.077*(altitude-0.5)-0.041*cos(t));
    vec2 xz = turn(vec2(p.x,yz.y),-0.043-0.171*tall-0.091*(0.5-travel));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 mainSun() { return normalize(vec3(-0.617,0.641,0.997)); }
vec4 stand(vec2 p) {
    vec2 q = clamp(p*24.0+vec2(479.5,210.5),vec2(0.0),vec2(958.999,638.999));
    vec2 f = fract(q);
    ivec2 i = ivec2(q);
    vec4 a = mix(texelFetch(barkTex,i,0),texelFetch(barkTex,i+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(barkTex,i+ivec2(0,1),0),texelFetch(barkTex,i+ivec2(1,1),0),f.x);
    return mix(a,b,f.y);
}
// Prefix integrals at increasing depths. For each sample project toward
// the sun through the same stand used by the camera.
vec4 draw(vec2 pixel) {
    vec3 eye = camera();
    vec3 ray = viewRay(pixel/vec2(448.0,288.0));
    vec3 sun = mainSun();
    vec2 slope = sun.xy/sun.z;
    vec2 start = eye.xy+(17.91-eye.z)*slope;
    vec2 delta = ray.xy-ray.z*slope;
    float density = 0.0;
    vec4 weights = vec4(0.0);
    for (int j = 0; j<4; j++) {
        for (int i = 0; i<5; i++) {
            float d = (float(5*j+i)+0.5)*1.071;
            vec2 p = start+d*delta;
            vec4 branch = stand(p);
            float mist = noise2(0.517*p+vec2(0.271*sin(phase()),d*0.171));
            float openAir = 1.0-branch.w;
            density += openAir*(0.013+0.067*mist)*exp(-0.037*d);
        }
        weights[j] = density;
    }
    return weights;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

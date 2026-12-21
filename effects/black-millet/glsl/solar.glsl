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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float wind;
uniform float ember;
uniform highp sampler2D scatterTex;
in vec2 v_texCoord;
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

vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(0.823*(travel-0.5)+0.127*sin(phase),0.933+0.274*altitude+0.21*sq(approach),1.071*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.029*wind*sin(2.0*phase+0.64));
    vec2 yz = turn(vec2(film.y,0.946),0.046+0.061*approach);
    vec2 xz = turn(vec2(film.x,yz.y),0.087*sin(phase+0.48));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float bell(float x) { return exp(-x*x); }
float tau() { return 6.28318530718*fract(time); }

vec3 sundir() { return normalize(vec3(-0.078,0.324,1.0)); }


// Composite the illuminated slices front to back. The integration step
// follows the wind shear, keeping the column continuous under the dolly.
vec4 draw(vec2 uv) {
    vec3 ray = viewRay(uv);
    vec3 eye = camera()/49.0;
    vec3 sun = sundir();
    float t = tau();
    float disk = length(ray-sun);
    float through = 1.0;
    vec3 smoke = vec3(0.0);
    vec3 slope = ray/max(ray.z,0.001);
    float dy = eye.y-slope.y*eye.z-0.068;
    float dx = eye.x-0.094-slope.x*eye.z-0.54*dy;
    float stepX = slope.x-0.54*slope.y;
    float left = dx+0.622*stepX;
    float right = dx+1.378*stepX;
    if (dy+1.378*slope.y>0.0 && min(left,right)<0.425 && max(left,right)>-0.425) {
        for (int j = 0; j<64; j++) {
            float z = 0.616+(float(j)+0.5)*0.012;
            vec3 p = eye+slope*(z-eye.z);
            float height = p.y-0.068;
            vec2 q = vec2((p.x-0.094-0.54*height)/0.85+0.5,height/0.75);
            if (q.x<=0.004 || q.y<=0.004 || q.x>=0.996 || q.y>=0.996) { continue; }
            vec2 index = q*128.0-vec2(0.5);
            ivec2 i = ivec2(j%8,j/8)*128+ivec2(index);
            vec2 f = fract(index);
            vec4 lo = mix(texelFetch(scatterTex,i,0),texelFetch(scatterTex,i+ivec2(1,0),0),f.x);
            vec4 hi = mix(texelFetch(scatterTex,i+ivec2(0,1),0),texelFetch(scatterTex,i+ivec2(1),0),f.x);
            vec4 cloud = mix(lo,hi,f.y);
            smoke += through*cloud.rgb;
            through *= 1.0-cloud.a;
            if (through<0.006) { break; }
        }
    }
    float wisp = fbm(ray.xy*5.17+vec2(cos(t)*0.126,sin(t)*0.219));
    float haze = fbm(ray.xy*14.1+vec2(wisp)+vec2(cos(t),sin(t))*0.443);
    float storm = smoothstep(0.23,0.94,0.749*wisp+0.46*haze);
    vec3 sky = mix(vec3(0.148,0.154,0.169),vec3(0.413,0.415,0.424),storm);
    sky += vec3(1.0,0.876,0.749)*(0.197*exp(-5.91*disk)+0.211*exp(-24.0*disk)+4.64*(1.0-smoothstep(0.026,0.030,disk)));
    sky *= 0.736+0.513*haze;
    return vec4(smoke+sky*through,through);
}

void main() { fragColor = draw(v_texCoord); }

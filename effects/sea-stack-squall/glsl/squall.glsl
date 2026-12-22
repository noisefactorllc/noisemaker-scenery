#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float swell;
uniform float squall;
uniform float horizonBreak;
uniform float spray;
uniform float basalt;
uniform float drift;
uniform float exposure;
uniform highp sampler2D vaporTex;
in vec2 v_texCoord;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 36.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }

float bell(float x) { return exp(-x*x); }
float centerX(float z) {
    float a = z*(TAU/36.0);
    return 0.57*sin(a)-0.23*cos(2.0*a+0.5);
}
vec3 camera(float z, float t) {
    float sway = (drift-0.5)*1.67+0.217*sin(t);
    return vec3(centerX(z)+sway,3.57+0.181*sin(2.0*t),z);
}
vec3 viewRay(vec2 uv, float t, vec3 eye) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.31);
    vec3 ahead = vec3(centerX(eye.z+16.0)+0.16*eye.x,-0.611+0.37*sin(t),eye.z+16.0);
    vec3 fwd = normalize(ahead-eye);
    vec3 right = normalize(cross(vec3(0.0,1.0,0.0),fwd));
    vec3 up = cross(fwd,right);
    return normalize(0.731*fwd+film.x*right+film.y*up);
}
vec3 skyTone(vec3 d) {
    float up = max(d.y,0.0);
    float gap = bell(2.11*(d.x-0.14))*exp(-6.3*up);
    vec3 cloud = mix(vec3(0.081,0.117,0.19),vec3(0.42,0.411,0.39),exp(-5.31*up));
    return cloud+vec3(0.91,0.59,0.31)*gap*horizonBreak;
}
vec2 volumeAt(vec3 p) {
    vec3 q = min(fract(p)*64.0,vec3(63.99991));
    float z = floor(q.z);
    vec2 tile = vec2(z-8.0*floor(z/8.0),floor(z/8.0));
    vec2 coord = q.xy+tile*65.0;
    ivec2 i = ivec2(coord);
    vec2 u = fract(coord);
    vec4 a = mix(texelFetch(vaporTex,i,0),texelFetch(vaporTex,i+ivec2(1,0),0),u.x);
    vec4 b = mix(texelFetch(vaporTex,i+ivec2(0,1),0),texelFetch(vaporTex,i+ivec2(1,1),0),u.x);
    vec4 f = mix(a,b,u.y);
    return mix(f.xz,f.yw,fract(q.z));
}
vec4 draw(vec2 uv) {
    float t = TAU*fract(time);
    vec3 eye = camera(fract(travel)*PERIOD_Z,t);
    vec3 d = viewRay(uv,t,eye);
    vec3 sky = skyTone(d);
    float haze = smoothstep(0.017,0.119,d.y);
    if (d.y < 0.011) { return vec4(sky,0.0); }
    vec3 motion = vec3(0.13*sin(t),0.026*cos(t*2.0),0.13*cos(t));
    float low = 0.109/max(0.041,d.y);
    float high = min(4.19,1.46/max(0.041,d.y));
    float stride = (high-low)/22.0;
    float beam = 1.0;
    vec3 color = vec3(0.0);
    vec3 sun = normalize(vec3(0.21,0.14,1.0));
    for (int k = 0; k<22; k++) {
        float r = low+stride*(float(k)+0.5);
        vec3 p = r*d;
        vec3 q = (p+motion)*vec3(0.57,1.21,0.53);
        vec2 coarse = volumeAt(q);
        vec2 fine = volumeAt(3.81*q+vec3(0.037*coarse.x,0.17,0.03));
        float swellAmt = coarse.x+0.53*fine.x;
        float base = 0.211+0.26*bell(2.81*(p.x-0.53))+0.057*sin(q.x*7.31+q.z*3.3);
        float altitude = p.y-base+0.43*(swellAmt-0.71);
        float fog = smoothstep(-0.057,0.127,altitude)*smoothstep(0.29,0.69,swellAmt+0.61*(squall-0.57));
        if (fog<0.003) { continue; }
        float mask = volumeAt(q+sun*0.13).x;
        float light = sat(0.37+1.23*(swellAmt-mask)-0.11*altitude);
        float cover = 1.0-exp(-fog*stride*(4.19+6.31*squall));
        float silver = sat(0.19+0.054*coarse.y+0.027*fine.y);
        vec3 scatter = vec3(0.013,0.017,0.029)+vec3(0.069,0.091,0.131)*silver;
        scatter += vec3(0.131,0.141,0.146)*light*light;
        scatter += vec3(0.431,0.32,0.18)*exp(-5.7*length(sun-d))*light*horizonBreak;
        color += beam*cover*scatter;
        beam *= 1.0-cover;
        if (beam<0.009) { break; }
    }
    return vec4(mix(sky,color+sky*beam,haze),1.0-beam);
}

void main() { fragColor = draw(v_texCoord); }

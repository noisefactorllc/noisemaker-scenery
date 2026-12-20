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
uniform highp sampler2D fieldTex;
uniform highp sampler2D lobesTex;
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

vec3 sundir() { return normalize(vec3(-0.032,0.366,1.0)); }

float cloudNoise(vec3 p) {
    vec3 f = fract(p);
    f = f*f*(vec3(3.0)-2.0*f);
    vec2 cell = floor(p.xy)+floor(p.z)*vec2(17.0,7.0);
    cell -= vec2(128.0,16.0)*floor(cell/vec2(128.0,16.0));
    ivec2 i = ivec2(cell);
    vec2 a = mix(texelFetch(fieldTex,i,0).xy,texelFetch(fieldTex,i+ivec2(1,0),0).xy,f.x);
    vec2 b = mix(texelFetch(fieldTex,i+ivec2(0,1),0).xy,texelFetch(fieldTex,i+ivec2(1),0).xy,f.x);
    vec2 pair = mix(a,b,f.y);
    return mix(pair.x,pair.y,f.z);
}
float density(vec3 p, int level) {
    float h = p.y-0.043;
    float x = p.x-0.066-h*0.571-0.011*sin(16.0*h+tau());
    float z = p.z-1.0+0.055*h;
    float width = 0.082+0.49*h;
    float r = length(vec2(0.83*x,1.127*z))/max(0.043,width);
    if (r>1.54 || h< -0.032 || h>4.0) { return 0.0; }
    // Rising lobes expand along a logarithmic path. The lower billows
    // feed the shadowed core while the upper eddies roll into the wind.
    float height = max(h,0.0)+0.143;
    float cycle = 4.53*log(height/0.143)-3.0*fract(time);
    float volume = 0.0;
    int offset = int(floor(cycle))+6;
    for (int l = -1; l<=2; l++) {
        vec4 core = texelFetch(lobesTex,ivec2(offset+l,0),0);
        vec3 d = (vec3(x,height,z)-core.xyz)*core.w;
        float w = length(d*vec3(1.04,1.13,1.18));
        float piece = 1.0-smoothstep(0.11,0.359,w);
        vec3 fin = d-texelFetch(lobesTex,ivec2(offset+l,1),0).xyz;
        float edge = 1.0-smoothstep(0.068,0.221,length(fin));
        volume = max(volume,max(piece,edge));
    }
    vec3 q = vec3(14.0*(x+0.421*h),18.4*h-16.0*fract(time),13.2*z);
    float billow = cloudNoise(q);
    float coverage = 0.027+0.217*veil+0.691*volume-0.182*r+0.789*(billow-0.42);
    if (level>0) {
        vec3 roll = 2.0*q+vec3(6.7,8.51,5.31)+vec3(billow*1.83);
        float tuft = cloudNoise(roll);
        coverage += 0.389*(tuft-0.51);
        if (level>1) {
            vec3 fringe = 2.0*roll-vec3(2.0*tuft);
            coverage += 0.204*(cloudNoise(fringe)-0.53)+0.093*(cloudNoise(fringe*2.0)-0.5);
        }
    }
    return smoothstep(0.192,0.633,coverage)*smoothstep(-0.032,0.024,h)*(1.0-smoothstep(1.31,1.54,r));
}
vec4 draw(vec2 uv) {
    vec3 ray = viewRay(uv);
    vec3 eye = camera()/49.0;
    vec3 sun = sundir();
    float t = tau();
    float cosine = sat(dot(ray,sun));
    float disk = length(ray-sun);
    float through = 1.0;
    vec3 smoke = vec3(0.0);
    float z0 = 0.661;
    float stepZ = 0.0176;
    float jitter = 0.127+0.746*hashCell(floor(uv*resolution));
    if (ray.y>0.0) {
        for (int j = 0; j<38; j++) {
            float z = z0+(float(j)+jitter)*stepZ;
            vec3 p = eye+ray*((z-eye.z)/ray.z);
            float d = density(p,2);
            if (d<=0.0002) { continue; }
            vec3 side = normalize(sun+vec3(-1.021,0.553,-0.891));
            float shade = 1.09*density(p+side*0.025,1)+1.77*density(p+side*0.068,1)+1.31*density(p+side*0.163,0);
            float sunward = exp(-0.874*shade)*(0.63+0.331*pow(cosine,11.0));
            float scatter = 1.0-exp(-stepZ*93.0*d/ray.z);
            vec3 cloud = vec3(0.089,0.09,0.112)*(0.41+0.74*d)+sunward*vec3(0.83,0.767,0.738)*(1.0-0.701*d);
            cloud += vec3(0.626,0.101,0.013)*ember*bell(19.0*(p.y-0.054))*(1.0-d);
            smoke += through*scatter*cloud;
            through *= 1.0-scatter;
            if (through<0.008) { break; }
        }
    }
    float wisp = fbm(ray.xy*6.71+vec2(cos(t)*0.213,sin(t)*0.167));
    float haze = fbm(ray.xy*16.1+vec2(wisp)+vec2(cos(t),sin(t))*0.539);
    vec3 sky = mix(vec3(0.087,0.104,0.127),vec3(0.639,0.654,0.68),sat(0.781*wisp+0.421*haze));
    sky += vec3(1.0,0.818,0.704)*(0.26*exp(-4.81*disk)+0.63*exp(-22.0*disk)+2.71*(1.0-smoothstep(0.026,0.032,disk)));
    sky *= 0.742+0.471*haze;
    return vec4(smoke+sky*through,through);
}

void main() { fragColor = draw(v_texCoord); }

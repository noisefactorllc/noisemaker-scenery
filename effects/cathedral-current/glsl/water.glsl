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
uniform float pulse;
uniform float tide;
uniform float radiance;
uniform float sunlight;
uniform float coral;
uniform float particles;
uniform float focus;
uniform highp sampler2D waveTex;
uniform highp sampler2D fluxTex;
in vec2 v_texCoord;
out vec4 fragColor;

vec4 waveLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(waveTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(waveTex,a,0),texelFetch(waveTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(waveTex,a+ivec2(0,1),0),texelFetch(waveTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 fluxLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(fluxTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(fluxTex,a,0),texelFetch(fluxTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(fluxTex,a+ivec2(0,1),0),texelFetch(fluxTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}


float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float square(float a) {
    return a*a;
}

vec2 centered(vec2 pixel) {
    return (pixel-0.5*resolution)/resolution.y*max(1.0,1.16*resolution.y/resolution.x);
}

vec2 eyeShift() {
    return vec2(1.65*(travel-0.5),0.58*(altitude-0.5));
}

float sat(float a) { return clamp(a,0.0,1.0); }
float bell(float x) { return exp(-x*x); }

// A single direction in air defines both Snell's window and the
// underwater beam axis. The horizontal wave train repeats in world space.
vec3 airSun() { return normalize(vec3(0.53,0.623,1.0)); }
vec3 subSun() { return -refract(-airSun(),vec3(0.0,1.0,0.0),0.75); }
vec2 slopeSun() { return subSun().xz/subSun().y; }
vec2 seaUV(vec2 p) {
    return (fract(p/vec2(6.0,9.0))*vec2(384.0,576.0)+vec2(1.0))/vec2(386.0,578.0);
}

vec4 waveAt(vec2 p) { return waveLinear(seaUV(p)); }

float causticAt(vec2 p, float depth) {
    vec2 uv = (fract(p/vec2(6.0,9.0))*vec2(240.0,360.0)+vec2(1.0))/vec2(242.0,362.0);
    vec2 flux = fluxLinear(uv).xy;
    return mix(flux.x,flux.y,smoothstep(1.29,3.227,depth));
}

// Search across the visible displacement interval before refining the
// first crossing. A nearer crest can hide the underside of the next one.
float seaHit(vec3 eye, vec3 ray) {
    if (ray.y<0.035) { return 25.0; }
    float nearD = (3.456-0.322-eye.y)/ray.y;
    float farD = min(14.1,(3.456+0.322-eye.y)/ray.y);
    if (nearD>farD) { return 25.0; }
    float a = nearD;
    float b = nearD;
    bool found = false;
    for (int j = 1; j<=18; j++) {
        b = mix(nearD,farD,float(j)/18.0);
        vec3 p = eye+ray*b;
        if (p.y>3.456+waveAt(p.xz).x) { found = true; break; }
        a = b;
    }
    if (!found) { return 25.0; }
    for (int j = 0; j<6; j++) {
        float mid = (a+b)*0.5;
        vec3 p = eye+ray*mid;
        if (p.y>3.456+waveAt(p.xz).x) { b = mid; } else { a = mid; }
    }
    return 0.5*(a+b);
}

vec3 canopy(vec3 ray, vec3 hit) {
    vec4 swell = waveAt(hit.xz);
    vec4 cap = waveAt(3.0*hit.xz+vec2(0.17,1.03));
    vec4 fine = waveAt(8.0*hit.xz+vec2(2.07,1.29));
    vec2 slope = swell.yz+0.361*cap.yz+0.213*fine.yz;
    vec3 down = normalize(vec3(slope.x,-1.0,slope.y));
    vec3 reflection = reflect(ray,down);
    vec3 sky = refract(ray,down,1.3333333);
    float incidence = sat(-dot(down,ray));
    float c2 = 1.0-1.77777778*(1.0-incidence*incidence);
    float trans = smoothstep(0.0,0.045,c2)*(1.0-pow(1.0-sqrt(max(0.0,c2)),5.0));
    float gleam = pow(sat(dot(airSun(),sky)),96.0);
    vec2 q = hit.xz+2.29*reflection.xz+2.4*slopeSun();
    float lace = causticAt(q,2.4);
    float waveLight = 0.011+0.243*square(sat(0.87+reflection.y))*(0.3+0.61*lace);
    float silver = bell((incidence-0.634)*24.8)*(0.31+2.46*cap.w);
    float pool = bell((hit.x-1.43)*0.453)*bell((hit.z-2.79)*0.5);
    vec3 light = vec3(0.019,0.351,1.37)*waveLight+vec3(0.151,0.793,1.18)*silver;
    light = mix(light,vec3(0.23,0.93,2.59)*(0.13+1.37*gleam+0.101*min(lace*lace,6.0)),trans);
    float spark = pow(sat(dot(airSun(),sky)),271.0);
    light += vec3(8.31,13.79,19.73)*spark*trans*(0.21+0.79*cap.w);
    float fan = bell((incidence-0.731)*17.1);
    light += vec3(0.031,0.219,0.641)*fan*(0.13+square(min(2.17,lace)));
    float crest = bell(37.3*(incidence-0.691));
    light += vec3(0.79,1.31,2.1)*crest*(0.13+0.24*min(lace,2.9));
    return (0.207+3.81*pool)*light;
}

// The bell and its grazing reflection both read this water buffer.
// Project the lit filaments along the sun direction below the waves.
vec3 curtains(vec3 eye, vec3 ray, float top) {
    vec2 origin = eye.xz+(3.456-eye.y)*slopeSun();
    vec2 slope = ray.xz-ray.y*slopeSun();
    float tint = 0.0;
    float sum = 0.0;
    for (int j = 0; j<18; j++) {
        float z = 1.231+float(j)*0.267;
        float d = (z-origin.y)/max(slope.y,0.001);
        if (d>top || d>=9.5) { break; }
        if (d<0.0) { continue; }
        vec2 q = origin+d*slope;
        float h = 3.456-eye.y-ray.y*d;
        float lobe = bell((q.x-1.53)*0.62)*bell((q.y-2.83)*0.667);
        float net = causticAt(q,2.13);
        float scatter = exp(-0.17*d-0.94*abs(h))*smoothstep(0.0,0.61,top-d);
        scatter *= smoothstep(0.14,1.33,d)*(1.0-smoothstep(7.0,9.5,d));
        tint += lobe*scatter;
        sum += lobe*scatter*smoothstep(0.61,4.22,net);
    }
    float phaseGain = 0.067+pow(sat(dot(ray,subSun())),5.0);
    return 1.48*phaseGain*(vec3(0.002,0.029,0.051)*tint+vec3(0.161,0.497,1.07)*sum);
}
vec4 draw(vec2 uv) {
    vec2 pixel = uv*resolution;
    float t = 6.2831853*fract(time);
    vec2 p = centered(pixel);
    vec2 cam = eyeShift();
    vec2 source = vec2(0.277-0.094*cam.x,0.554);
    vec2 d = p-source;
    float bright = exp(-3.8*length(d));
    float fog = noise2(3.7*p+0.14*cam+0.43*vec2(cos(t),sin(t)));
    vec3 c = vec3(0.0008,0.004,0.023)+vec3(0.0015,0.021,0.149)*(0.43+fog)*smoothstep(-0.45,0.4,p.y);
    c += vec3(0.011,0.211,0.761)*bright;

    vec3 eye = vec3(cam.x,1.698+cam.y,0.643*approach);
    vec3 ray = normalize(vec3(p.x,p.y+0.081,0.519));
    float top = seaHit(eye,ray);
    if (p.y> -0.34) {
        c += curtains(eye,ray,top)*smoothstep(-0.34,0.227,p.y);
    }
    if (top<14.1) {
        vec3 hit = eye+ray*top;
        float veil = smoothstep(0.173,0.431,p.y)*(1.0-smoothstep(6.6,14.1,top));
        c += veil*canopy(ray,hit);
    }
    c *= 0.43+0.98*sunlight;
    for (int i = 0; i<3; i++) {
        float k = float(i);
        float x = p.x+cam.x*(0.06+0.043*k);
        float distanceY = p.y+0.24+0.097*k+cam.y*0.11;
        float ridge = (noise2(vec2(x*4.5,2.8*k))-0.35)*0.24;
        ridge += (noise2(vec2(x*13.9,0.6*k))-0.65)*0.077+noise2(vec2(x*133.0,k))*0.035;
        ridge += 0.079*abs(x);
        vec3 blue = vec3(0.002,0.041,0.094)*(1.1-0.43*k)*(0.45+bright+0.65*fog);
        float summit = distanceY-ridge;
        float rim = exp(-46.0*abs(summit));
        blue += vec3(0.005,0.083,0.113)*rim*(0.19+0.48*fog+0.67*bright)*sunlight;
        c = mix(c,blue,1.0-smoothstep(0.0,0.016,summit));
    }
    return vec4(c,100.0);
}

void main() { fragColor = draw(v_texCoord); }

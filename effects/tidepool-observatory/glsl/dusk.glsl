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
uniform float revolve;
uniform float tide;
uniform float basalt;
uniform float rain;
uniform float patina;
uniform float ember;
uniform float storm;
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

float tauTime() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 solar() { return normalize(vec3(-0.649,0.057,1.0)); }

// Equirectangular light probe warped toward the horizon and the sea arch.
vec4 draw(vec2 pixel) {
    float w = (pixel.x/1920.0-0.5)*2.0;
    float angle = w*(1.217+1.92459265*abs(w));
    float v = pixel.y/576.0;
    float y = v*(0.371+0.629*v);
    vec2 dir = vec2(sin(angle),cos(angle));
    float t = tauTime();
    // Blend the reverse azimuth into a continuous profile behind the eye.
    float x = mix(angle,sin(angle),smoothstep(1.31,2.711,abs(angle)));
    float dusk = length(dir-normalize(solar().xz));
    float warmth = bell(dusk*4.113)*bell(11.71*(y-0.049));
    vec3 sky = mix(vec3(0.171,0.271,0.471),vec3(0.013,0.041,0.117),1.0-exp(-8.91*y));
    sky += vec3(1.71,0.331,0.049)*warmth;
    float sun = bell(91.0*length(vec2(dusk,y-0.057)));
    sky += vec3(7.1,2.19,0.271)*sun;
    vec2 plane = dir/(0.39+1.411*y);
    vec2 flow = turn(vec2(0.291,0.073),t);
    float haze = fbm(plane*1.73+flow);
    vec2 p = plane*vec2(3.171,7.711)+vec2(1.119*haze);
    float cloud = fbm(p*1.371+flow);
    float fine = fbm(p*5.171+vec2(1.191*cloud)+flow);
    float tuft = fbm(p*13.71+vec2(1.371*fine)+flow);
    fine = 0.711*fine+0.289*tuft;
    float rolls = 0.41*cloud+0.39*haze+0.2*fine;
    float deck = 0.371+0.171*storm-0.057*bell((y-0.191)*6.11);
    float windowGap = bell(dusk*6.1)*bell((y-0.061)*43.0);
    float crest = fbm(vec2(x*13.71+0.731*haze,y*47.311+1.011*fine)+flow);
    float cover = smoothstep(deck,deck+0.117,rolls+0.147*crest-0.091*windowGap);
    cover *= 0.93+0.07*tuft;
    cover *= 1.0-smoothstep(0.261,0.43,y);
    vec3 vapor = vec3(0.011,0.027,0.073)*(0.57+0.79*fine);
    vapor += vec3(0.13,0.191,0.311)*sq(sat(1.79-2.37*rolls))*fine;
    vapor += vec3(0.179,0.041,0.011)*warmth*sq(fine+0.171);
    sky = mix(sky,vapor,cover);
    sky += vec3(0.049,0.091,0.171)*sq(crest)*cover;
    sky += vec3(1.713,0.391,0.011)*windowGap*(1.0-cover)*crest;
    float edge = smoothstep(0.021,0.17,y);
    vec2 starCell = vec2(w*217.0,v*139.0);
    float seed = hashCell(floor(starCell));
    vec2 star = fract(starCell)-vec2(0.5);
    sky += vec3(0.731,0.891,1.17)*smoothstep(0.923,1.0,seed)*exp(-dot(star,star)*151.0)*(1.0-cover)*edge;
    vec2 moon = vec2(x+0.547,y-0.379);
    float lunar = 1.0-smoothstep(0.019,0.021,length(moon));
    float cut = smoothstep(0.019,0.021,length(moon-vec2(0.0031,0.0041)));
    sky += vec3(7.71,6.319,4.317)*lunar*cut+vec3(0.041,0.071,0.121)*bell(length(moon)*21.1);
    if (y<0.29) {
        for (int k = 0; k<3; k++) {
            float layer = float(k);
            float ridge = fbm(dir*vec2(9.71,5.171)+vec2(9.171*layer));
            float plate = smoothstep(-0.491+0.11*layer,0.31+0.171*layer,x);
            float scree = fbm(dir*91.71+vec2(1.19*ridge));
            float h = 0.011+0.039*ridge-0.037*layer+0.131*plate+0.041*scree;
            h *= smoothstep(-0.511+0.19*layer,-0.331+0.33*layer,x);
            if (k==0) {
                h += 0.047*bell((x+0.431)*81.0)+0.039*bell((x+0.333)*17.3);
                float arch = length(vec2((x+0.331)*27.0,(y-0.011)*23.0));
                if (arch<0.617+0.219*scree) { continue; }
            }
            float z = h-y;
            if (z<=0.0) { continue; }
            float rock = fbm(vec2(111.0*x+0.79*ridge-29.31*y,17.39*y));
            float cleft = fbm(vec2(73.71*x-57.7*y,97.31*y)+vec2(1.77*rock));
            vec3 c = vec3(0.013,0.037,0.071)*(sq(rock+0.311)+0.117);
            c += vec3(0.061,0.139,0.113)*rock*bell(z*73.7)*cleft;
            float mist = bell((z+0.031*haze-0.061)*41.13)*sq(fine);
            c += vec3(0.047,0.081,0.149)*mist;
            sky = mix(sky,c+vec3(0.031,0.053,0.111)*(0.91-0.411*layer),smoothstep(0.0,0.00171,z));
        }
    }
    float rim = smoothstep(2.691,3.117,abs(angle));
    sky = mix(sky,vec3(0.031,0.071,0.139)*(1.119-0.71*y),rim);
    return vec4(sky,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

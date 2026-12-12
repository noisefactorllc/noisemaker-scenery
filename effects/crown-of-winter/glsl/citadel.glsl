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
uniform float curtain;
uniform float braid;
uniform float power;
uniform float beacon;
uniform float ripples;
uniform float wind;
uniform float snow;
uniform float focus;
uniform highp sampler2D mountainTex;
uniform highp sampler2D weatherTex;
out vec4 fragColor;

float phaseAngle() {
    return 6.28318530718*fract(time);
}

float zoom() {
    return mix(0.92,1.16,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.277+0.055*altitude)*resolution)*span/resolution.y;
}
float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}


vec4 field(vec2 p) {
    vec2 g = fract(p)*512.0;
    ivec2 i = ivec2(floor(g));
    ivec2 j = (i+ivec2(1)) & ivec2(511);
    vec2 f = fract(g);
    return mix(mix(texelFetch(weatherTex,i,0),texelFetch(weatherTex,ivec2(j.x,i.y),0),f.x),
               mix(texelFetch(weatherTex,ivec2(i.x,j.y),0),texelFetch(weatherTex,j,0),f.x),f.y);
}

// Snow crests, narrow lantern windows and a needle of pale metal above the nave.
vec3 spire(vec2 q, float seed, float width, float height, float aa, vec3 back) {
    float x = q.x/width;
    float y = q.y/height;
    float dx = abs(x);
    if (y<0.0 || y>1.06 || dx>1.16) { return back; }
    float eave = 0.52+0.14*seed;
    float roof = smoothstep(eave,1.0,y);
    float halfWidth = 0.82+0.23*smoothstep(eave-0.048,eave,y);
    if (y>eave) { halfWidth = 0.035+1.03*pow(max(0.0,(1.0-y)/(1.0-eave)),1.72); }
    float edge = (halfWidth-dx)*width;
    vec3 col = vec3(0.009,0.026,0.066);
    float ph = phaseAngle();
    float facing = smoothstep(0.02,0.16,x+0.18);
    vec2 stone = field(q*vec2(53.0,128.0)).rb;
    col *= (0.39+1.22*facing)*(0.61+stone.x*0.6);
    vec3 amber = vec3(4.7,1.23,0.21)*beacon;
    if (y>eave) {
        col *= 0.18;
        float snowlight = smoothstep(0.01,0.35,x)*(0.57+0.56*stone.y);
        col += vec3(0.29,0.62,0.78)*snowlight;
        col += vec3(0.05,0.24,0.25)*(1.0-roof);
        // Ribs, rows of overlapping shingles and snow along the ridge.
        float u = x/max(halfWidth,0.031);
        float metal = exp(-39.0*min(abs(u-0.04),abs(abs(u)-0.72)));
        float slates = fract((y-0.044*dx)*height*192.0);
        col *= 0.69+0.29*slates;
        col += vec3(0.23,0.44,0.51)*metal+amber*metal*0.08;
        col += vec3(0.036,0.096,0.11)*pow(max(0.0,1.0-abs(u-0.37)),6.0);
        col += amber*0.19*exp(-43.0*(y-eave));
        if (y>0.94) { col += amber*0.27; }
    } else {
        float split = floor((x+1.0)*4.0);
        vec2 arched = fract(vec2(x*4.0,y*8.4));
        float h = hashCell(vec2(split+seed*272.0,floor(y*8.4)));
        float pane = (1.0-smoothstep(0.09,0.29,abs(arched.x-0.5)))*smoothstep(0.1,0.21,arched.y);
        pane *= 1.0-smoothstep(0.64,0.77,arched.y+abs(arched.x-0.5));
        col += amber*pane*smoothstep(0.22,0.68,h)*(0.71+0.28*sin(h*49.0+ph*2.0));
        float pier = smoothstep(0.26,0.33,dx)*(1.0-smoothstep(0.36,0.43,dx));
        col = mix(col,vec3(0.025,0.064,0.11)*(0.5+stone.x),pier*0.73);
        col += vec3(0.13,0.20,0.24)*exp(-85.0*abs(dx-0.38));
        col += vec3(0.16,0.29,0.4)*smoothstep(0.77,0.82,dx);
        col += vec3(0.32,0.56,0.69)*(1.0-smoothstep(0.006,0.022,abs(y-eave+0.033)));
        col += amber*0.32*smoothstep(eave-0.104,eave-0.08,y)*(1.0-smoothstep(eave-0.075,eave-0.05,y));
    }
    float tip = length(q-vec2(0.0,height));
    return mix(back,col,smoothstep(-aa,aa,edge))+amber*1.58*exp(-tip*850.0);
}

vec4 draw(vec2 pixel) {
    vec2 p = projectView(pixel);
    float lateral = min(1.0,resolution.x/(1.14*resolution.y));
    vec2 q = p/zoom()+vec2((0.142+0.426*(travel-0.5))*lateral,0.0);
    vec4 horizon = texelFetch(mountainTex,ivec2(pixel),0);
    if (abs(q.x)>0.49 || q.y<0.0 || q.y>0.46) { return horizon; }
    float aa = 0.92/resolution.y;
    vec3 col = horizon.rgb;
    float dist = horizon.a;
    float ax = abs(q.x);
    float arch = max(0.0,1.0-ax*2.52);
    vec3 cliff = field(vec2(0.84*q.x,0.0)).rgb;
    float h = arch*(0.089+0.143*(cliff.r-0.5)+0.019*(field(vec2(q.x*4.5,0.86)).r-0.5));
    if (q.y<h) {
        vec3 rock = field(q*vec2(4.4,1.7)).rgb;
        float sill = smoothstep(0.48,0.84,rock.r+0.4*rock.b-4.2*(h-q.y));
        col = vec3(0.0019,0.005,0.021)+vec3(0.043,0.14,0.19)*sill;
        dist = 17.5;
    }
    // The curtain walls, then the cloisters, then a much taller central tower.
    for (int i = 0; i<4; i++) {
        float k = float(i);
        float stepX = 0.068-0.016*k;
        float u = q.x/stepX+0.5+0.43*k;
        float idx = floor(u);
        float seed = hashCell(vec2(idx+73.0,12.0+k));
        float cx = (idx-0.43*k)*stepX;
        float mound = max(0.0,1.0-abs(cx)*(3.4-0.14*k));
        float height = (0.08+0.193*seed)*mound*(1.0-0.16*k);
        float baseY = mound*(0.057-0.016*k);
        if (height<0.022) { continue; }
        if (idx==0.0 && i==0) { height = 0.353; }
        vec3 prev = col;
        col = spire(vec2(q.x-cx,q.y-baseY),seed,stepX*(0.32+0.17*seed),height,aa,col);
        if (dot(col-prev,col-prev)>0.000001) { dist = 17.0-k*0.3; }
    }
    // Wind carries lanterns from the courtyards in a drifting spiral.
    // Sample only the altitude interval of the current fragment.
    if (beacon>0.0 && q.y>0.018 && q.y<0.455) {
        float ph = phaseAngle();
        for (int j = 0; j<3; j++) {
            float lane = float(j);
            float row = (q.y-0.04)*38.0-16.0*fract(time)-0.36*lane;
            for (int n = -1; n<=1; n++) {
                float id = floor(row)+float(n);
                float wrapped = id-16.0*floor(id/16.0);
                vec2 key = vec2(wrapped,lane+108.0);
                float h0 = hashCell(key);
                float h1 = hashCell(key+vec2(51.0));
                float y = 0.04+(id+16.0*fract(time)+0.36*lane+0.67*h0)/38.0;
                float theta = y*17.0+lane*2.16+0.95*h0+0.23*sin(2.0*ph+y*6.0);
                float x = (0.238-0.19*y)*cos(theta)+0.10*(h1-0.5)+0.37*wind*y;
                vec2 offset = q-vec2(x,y);
                if (abs(offset.x)>0.028) { continue; }
                float front = sin(theta);
                float fade = smoothstep(0.042,0.127,y)*(1.0-smoothstep(0.296,0.431,y));
                if (dist<18.0) { fade *= smoothstep(-0.1,0.38,front); }
                float rad = (0.0011+0.0014*h1)*(1.0+0.29*front);
                float flame = (0.76+0.24*sin(8.0*ph+71.0*h0))*beacon*fade;
                float radius = length(offset*vec2(1.0,0.73));
                float core = 1.0-smoothstep(rad-aa,rad+aa,radius);
                float heat = exp(-length(offset)/(rad*2.51));
                col += flame*(vec3(4.45,1.58,0.24)*core+vec3(0.82,0.18,0.028)*heat);
            }
        }
    }
    vec2 apex = abs(q-vec2(0.0,0.410));
    float star = exp(-84.0*length(apex))+exp(-810.0*min(apex.x,apex.y)-48.0*max(apex.x,apex.y));
    col += vec3(4.0,1.68,0.27)*beacon*star*smoothstep(0.0,0.024,0.46-q.y);
    if (dist<18.0) {
        float fog = exp(-q.y*26.0);
        col += vec3(0.019,0.055,0.109)*fog;
    }
    return vec4(col,dist);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float eruption;
uniform float wind;
uniform float charge;
uniform float river;
uniform float shimmer;
uniform float embers;
in vec2 v_texCoord;
out vec4 fragColor;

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

float fbm(vec2 p) {
    vec2 q = p;
    float a = 0.52;
    float h = 0.0;
    for (int i = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2(3.75);
        a *= 0.5;
    }
    return h;
}

float sat(float a) {
    return clamp(a,0.0,1.0);
}

float sq(float x) {
    return x*x;
}

vec2 unit(float a) {
    return vec2(cos(a),sin(a));
}

float ink(float d, float aa) {
    return 1.0-smoothstep(-aa,aa,d);
}

float glow(float r, float s) {
    return 1.0/(1.0+sq(r/s));
}

float scaleView() {
    return max(1.0/resolution.y,1.12/resolution.x);
}

vec2 view(vec2 pixel) {
    return (pixel-0.5*resolution)*scaleView();
}

vec2 summit(vec2 pixel) {
    return view(pixel)/(0.85+0.34*approach)+vec2(0.51*(travel-0.5),0.17*(altitude-0.5)+0.065);
}
float blast(float t) {
    return 0.31+0.39*eruption+0.45*sq(sq(0.5+0.5*cos(3.0*t-0.24)));
}

// Curl the rising column back into itself. Evaluate the same turbulent field
// along the illumination direction to carve out the sunless side of the ash.
float billow(vec2 q, float t) {
    // Fold the edges of the column around travelling vortices. The core
    // rises fastest while the cooler outer curls turn back down into it.
    vec2 p = q*vec2(1.0,0.83);
    float plumeRadius = 0.085+0.54*max(p.y,0.0);
    float shear = p.x/plumeRadius;
    float roll = 19.0*p.y+1.9*abs(shear)-3.0*t;
    p.x += 0.17*plumeRadius*sin(roll)+0.031*sin(13.0*q.y-2.0*t);
    p.y += 0.053*cos(roll-1.7*shear);
    vec2 eddy = vec2(fbm(4.9*p+0.33*unit(t)),fbm(5.4*p+0.52*unit(t+1.76)));
    float lift = 0.5+0.5*cos(3.0*t-14.0*q.y);
    vec2 cell = 11.7*p+1.64*eddy+0.53*unit(2.0*t);
    cell.y += 0.33*lift+0.26*sin(4.2*shear-5.0*t);
    return fbm(cell+vec2(0.34*noise2(2.6*cell)));
}
vec4 draw(vec2 uv) {
    vec2 p = summit(uv*resolution);
    float t = 6.2831853*fract(time);
    float power = blast(t);
    vec2 env = p-vec2(0.38*(travel-0.5),0.0);
    float n = fbm(env*vec2(3.0,11.0)+unit(t)*0.53);
    vec3 dusk = vec3(0.454,0.087,0.023)*exp(-abs(0.07+env.y)*7.0);
    vec3 c = vec3(0.014,0.022,0.043)+dusk*(0.19+0.74*n);
    c *= 0.54+0.53*n;
    if (env.y<0.095) {
        for (int i = 0; i<3; i++) {
            float k = float(i);
            float ridge = 0.28*fbm(vec2((env.x+k*0.067*travel)*5.2,11.0*k))-0.195-0.053*k;
            vec3 rock = vec3(0.093,0.028,0.023)*(1.0-0.32*k)+0.27*dusk*glow(env.y-ridge,0.029);
            c = mix(c,rock,ink(env.y-ridge,0.002));
        }
    }
    // Incandescence reaches the top of the column after the vent fires.
    float y = max(0.0,p.y);
    float arrival = 0.5+0.5*cos(3.0*t-12.2*y);
    float roll = 0.5+0.5*sin(t*5.0+4.0*wind);
    float discharge = 0.5+0.5*cos(5.0*t+1.27*sin(3.0*t)+0.26);
    float flash = sq(sq(sq(sq(discharge))))*charge;
    float flicker = 0.37+0.63*sq(sq(0.5+0.5*sin(41.0*t)));
    float surge = flash*flicker;
    vec2 q = vec2(p.x-y*(0.19+0.54*wind),p.y);
    float width = 0.061+0.51*y+0.124*arrival*smoothstep(0.0,0.27,y)+0.26*smoothstep(0.201,0.473,y);
    float influence = 1.0-smoothstep(width+0.049,width+0.49,abs(q.x));
    float smoke = 0.48;
    if (influence>0.0 && p.y> -0.147) {
        float a = billow(q,t);
        float b = billow(q-vec2(-0.005,0.012),t);
        smoke = mix(smoke,a,influence*smoothstep(-0.14,-0.041,p.y));
        float edge = abs(q.x)-width-0.87*(smoke-0.462)*(0.22+1.3*y);
        float column = ink(edge,0.034+0.048*y)*smoothstep(-0.07,0.126,p.y)*influence;
        float rim = sat(0.16+3.5*(a-b));
        float scatter = glow(q.x,0.068+0.23*y)*exp(-5.1*y);
        vec3 gas = vec3(0.0028,0.0046,0.009)*sq(1.33-smoke);
        gas += vec3(0.036,0.044,0.068)*rim*glow(edge,0.096);
        gas += vec3(2.79,0.225,0.015)*power*scatter*(0.045+1.26*rim)*smoothstep(0.286,0.625,smoke);
        float depth = sat(0.35+0.67*smoke+0.24*rim);
        float front = glow(y-0.29,0.16)*glow(q.x,0.36);
        gas += vec3(0.43,0.49,0.84)*surge*front*depth*(0.22+0.8*rim);
        gas += vec3(0.093,0.022,0.017)*arrival*rim*glow(edge,0.16);
        gas += vec3(0.069,0.047,0.038)*glow(edge,0.095)*sat(1.26*smoke-0.33);
        c = mix(c,gas,column);
        c += vec3(0.229,0.023,0.001)*power*glow(edge,0.024)*scatter*influence;
    }
    c += vec3(2.07,0.182,0.004)*power*glow(length(q*vec2(1.03,0.792)),0.069)*(0.12+1.1*sq(smoke));
    // A fork propagates through the charged plume.
    if (p.y>0.024 && p.y<0.612 && flash>0.001) {
        float bend = 0.39*sin(2.0*t+0.71);
        float path = 0.051+0.55*wind*y+bend*(0.39-y);
        float strike = floor((5.0*t+1.27*sin(3.0*t)+3.40159)*0.15915494);
        float r = 7.03+5.0*fract(strike*0.2);
        float jitter = fbm(vec2(11.6*y,r))-0.478;
        float split = fbm(vec2(51.0*y,2.1*r))-0.49;
        float x = path+0.221*jitter+0.046*split;
        float d = abs(p.x-x);
        float leader = glow(d,0.0016)+0.28*glow(d,0.009);
        for (int j = 0; j<5; j++) {
            float id = float(j);
            float dir = cos(3.14159265*id);
            float drop = 0.487-0.061*id-y;
            float tip = 0.147+0.094*sin(id*12.0+1.82);
            float crawl = noise2(vec2(48.0*drop,19.0*id+r))-0.51;
            float crooked = 0.031*crawl+0.021*sin(drop*76.0+id*2.49)+0.063*split;
            float spread = drop*(0.37+0.51*roll+0.18*id+1.03*sin(id*9.0+roll));
            spread += crooked*smoothstep(0.0,0.041,drop)+2.1*drop*drop;
            float branch = abs(p.x-x+dir*spread);
            float envelope = smoothstep(-0.003,0.006,drop)*(1.0-smoothstep(0.066,0.125+tip,drop));
            leader += envelope*((0.73-0.089*id)*glow(branch,0.00221)+0.07*glow(branch,0.011));
        }
        float energy = surge*smoothstep(0.033,0.167,y)*ink(y-0.495,0.103);
        c += vec3(1.57,1.43,2.23)*energy*(2.89*leader+0.19*glow(d,0.058));
    }
    return vec4(c,1.0);
}

void main() { fragColor = draw(v_texCoord); }

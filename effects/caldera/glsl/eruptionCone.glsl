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
uniform highp sampler2D sceneTex;
uniform highp sampler2D fountainTex;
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

vec2 spin(vec2 p, float a) {
    vec2 cs = unit(a);
    return vec2(dot(vec2(cs.x,-cs.y),p),dot(cs.yx,p));
}

float lineDist(vec2 p, vec2 a, vec2 b) {
    vec2 v = b-a;
    return length(p-a-v*sat(dot(p-a,v)/max(1e-9,dot(v,v))));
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

vec3 sampleScene(vec2 pixel) {
    ivec2 size = textureSize(sceneTex,0);
    vec2 q = pixel*vec2(size)/resolution-vec2(0.5);
    vec2 f = fract(q);
    ivec2 i = clamp(ivec2(floor(q)),ivec2(0),size-ivec2(1));
    ivec2 j = clamp(ivec2(floor(q))+ivec2(1),ivec2(0),size-ivec2(1));
    return mix(mix(texelFetch(sceneTex,i,0).rgb,texelFetch(sceneTex,ivec2(j.x,i.y),0).rgb,f.x),
               mix(texelFetch(sceneTex,ivec2(i.x,j.y),0).rgb,texelFetch(sceneTex,j,0).rgb,f.x),f.y);
}

vec2 summit(vec2 pixel) {
    return view(pixel)/(0.85+0.34*approach)+vec2(0.51*(travel-0.5),0.17*(altitude-0.5)+0.065);
}
float blast(float t) {
    return 0.31+0.39*eruption+0.45*sq(sq(0.5+0.5*cos(3.0*t-0.24)));
}

// Each pressure front travels from the throat into the ash. Trailing
// fronts refract the cloud through a thinning shell of condensate.
float eruptionFront(vec2 p, float t) {
    float age = fract(3.0*fract(time)+0.059);
    float radius = 0.049+0.78*age;
    vec2 local = vec2(p.x-p.y*wind*0.21,p.y*0.94);
    float radiusWarp = 0.021*noise2(p*13.0+unit(t*3.0));
    float arc = length(local)-radius+radiusWarp;
    float gate = smoothstep(0.0,0.067,age)*(1.0-smoothstep(0.27,0.74,age));
    return gate*smoothstep(-0.05,0.12,p.y)*glow(arc,0.008+age*0.044);
}

vec3 fountain(vec3 base, vec2 p, float t, float power, float rim) {
    if (abs(p.x)>0.216 || p.y< -0.047 || p.y>0.353) { return base; }
    float height = max(0.0,p.y);
    float stretch = 0.046+0.174*power;
    float spread = 0.042+0.39*height;
    vec2 rolling = p*vec2(39.0,32.0)+0.61*unit(5.0*t);
    float clod = noise2(rolling);
    float mafic = noise2(rolling*2.41+vec2(1.71*clod));
    float undulate = (clod-0.5)*0.23+(mafic-0.5)*0.086;
    float slope = (p.x-0.081*height*sin(3.0*t)-wind*height*height)/spread+undulate;
    float v = height/stretch;
    float twist = slope+0.063*sin(12.0*slope-5.0*t+4.7*v);
    float lift = noise2(vec2(6.0*twist,2.71*v)+unit(t*4.0));
    float jet = (0.52+0.49*power)*0.88*lift+0.177*sin(t*6.0+3.7*twist)+0.21;
    float edge = v+0.41*abs(slope)-jet;
    float knot = 0.51+0.49*sin(v*24.0+lift*9.0-14.0*t);
    float curls = noise2(vec2(twist*22.0+1.7*lift,12.0*v+2.7*knot));
    float fire = ink(edge-0.216*curls,0.11)*ink(abs(slope)-1.18,0.26);
    float mask = smoothstep(-0.041,-0.016,p.y-rim)*ink(height-0.265,0.075)*ink(abs(p.x)-0.162,0.046);
    float spray = smoothstep(0.021,0.295,height);
    float gaps = smoothstep(0.16,0.69,curls+0.37*knot+0.21*lift-0.29*spray);
    float falls = fire*gaps*(0.28+0.92*mafic)*(0.104+0.31*sq(knot)+0.96*sq(curls)+0.41*glow(edge,0.06));
    vec3 lava = vec3(2.4,0.179,0.006)*falls+vec3(2.5,1.23,0.19)*sq(falls)*power;
    lava += vec3(0.84,0.118,0.006)*glow(slope,0.51)*exp(-4.1*v);
    return base*(1.0-0.52*fire*mask*clod)+lava*mask;
}

// Ground-hugging ash spills over the lip after the incandescent jet.
vec3 avalanche(vec3 base, vec2 p, float rim, float t, float power) {
    float flank = abs(p.x);
    float height = p.y-rim;
    if (flank>0.81 || abs(height)>0.187) { return base; }
    float bank = step(0.0,p.x);
    float age = fract(3.0*fract(time)+0.07*bank-0.043);
    float run = 0.054+0.64*age*age+0.147*age;
    float wake = flank-run;
    float falloff = 1.0-smoothstep(0.61,0.79,flank);
    float gate = smoothstep(0.01,0.23,age)*(1.0-smoothstep(0.62,0.993,age))*falloff;
    if (gate<0.003) { return base; }
    vec2 q = vec2(wake*9.0+1.81*bank,(height+0.032)*10.1);
    float turbulence = noise2(q*3.2+unit(t*6.0));
    vec2 eddy = q*2.84+0.63*unit(t*6.0+q.x*4.0)+vec2(turbulence*1.53);
    float h = fbm(eddy);
    float n = noise2(eddy+vec2(-0.21,0.19))-noise2(eddy);
    float d = length(q*vec2(0.63,1.26))-0.14-0.79*h;
    float density = ink(d,0.34)*smoothstep(0.064,0.183,flank)*ink(abs(height)-0.113,0.058);
    vec3 gas = vec3(0.024,0.021,0.038)*(0.63+1.29*h+1.56*n);
    gas += vec3(0.68,0.084,0.006)*glow(height+0.047,0.051)*sat(0.36+1.72*n)*power;
    gas += vec3(0.192,0.119,0.104)*glow(d,0.13)*sat(h+0.3*n);
    return mix(base,gas,density*gate*0.91);
}

vec3 basalt(vec2 p, float t, float power) {
    float y = 0.014-p.y;
    float h = 0.103+max(y,0.0)*2.22;
    float u = p.x/h;
    vec2 q = vec2(u*5.12,7.7*y);
    vec2 orbit = unit(t);
    vec2 grain = spin(p,0.74*u);
    float rock = 0.64*noise2(grain*vec2(134.0,37.0))+0.36*noise2(grain*vec2(323.0,133.0));
    // A fixed drainage network keeps the lava on the ridges as it advances.
    float bank = fbm(q*vec2(1.14,0.63));
    float curl = 0.32*sin(y*22.0-3.0*t+2.0*u)+0.24*sin(y*57.0-4.0*t);
    float stream = q.x*1.21+bank*1.86+0.218*(rock-0.48)+0.119*curl;
    float r = abs(fract(stream)-0.5);
    float rift = 0.21+0.74*noise2(vec2(floor(stream),2.4));
    float flow = 0.088*river+0.102*rift*rift+0.19*glow(y,0.053);
    float heat = ink(r-flow,0.051)*smoothstep(0.38,0.69,rift+0.51*power-0.53*abs(u));
    float clinkers = fbm(vec2(q.x*6.0,y*53.0-1.02*curl)+0.55*orbit);
    float surge = 0.5+0.5*cos(41.0*y-3.0*t+1.1*u+1.7*bank);
    float pulse = 0.48+0.68*sq(surge)+0.13*sin(69.0*y-6.0*t+2.5*bank);
    float crustFlow = 0.5+0.5*sin(97.0*y-9.0*t+2.9*rock+7.8*bank);
    clinkers += 0.26*(crustFlow-0.5);
    float rim = sat(2.02*(rock-0.44)+0.33);
    vec3 light = vec3(0.008,0.011,0.016)*(0.27+rim)*sq(bank+0.35);
    light += vec3(0.094,0.014,0.002)*glow(r,0.109)*rift*power;
    float liquid = heat*pulse*(0.16+1.08*smoothstep(0.19,0.81,clinkers+0.16*rim));
    float crust = abs(clinkers-0.472-0.08*curl);
    float lace = 0.49*glow(crust,0.027)*sat(1.24-abs(u))*power*rift;
    light += vec3(2.49,0.176,0.001)*(liquid+lace)+vec3(0.81,0.68,0.097)*sq(sq(liquid));
    light += vec3(2.69,0.206,0.004)*glow(length(p),0.057)*power*sq(rock);
    return light;
}
vec4 draw(vec2 pixel) {
    vec2 p = summit(pixel);
    float t = 6.2831853*fract(time);
    float power = blast(t);
    float a = scaleView();
    float n = 0.71*fbm(vec2(p.x*16.0,0.0))+0.29*fbm(vec2(p.x*83.0,22.0));
    float rim = -0.49*max(0.0,abs(p.x)-0.069)+0.066*(n-0.47)-0.029*glow(p.x,0.034);
    vec2 warp = vec2(2.0*noise2(p*vec2(38.0,92.0)+unit(4.0*t))-1.0,0.0);
    float shock = eruptionFront(p,t);
    vec2 displacement = warp*shimmer*glow(length(p),0.22)*4.2;
    displacement += 0.021*p*shock*power/a;
    vec3 c = sampleScene(pixel+displacement);
    c += vec3(0.13,0.092,0.078)*shock*power*(0.49+0.51*n);
    c = fountain(c,p,t,power,rim);
    if (p.y < rim+a) {
        c = mix(c,basalt(p,t,power),ink(p.y-rim,a));
    }
    c += vec3(1.39,0.165,0.001)*power*glow(p.y-rim,0.008)*glow(p.x,0.11);
    c = avalanche(c,p,rim,t,power);
    // Each incandescent fragment follows a ballistic arc. Its tangent sets
    // the direction of the short exposure and the head stays white-hot.
    if (abs(p.x)<0.53 && p.y> -0.228 && p.y<0.558) {
        // The two banks of the atlas launch to opposite sides of the vent.
        int start = 0;
        int stop = 72;
        if (p.x>0.064) { start = 36; }
        if (p.x< -0.064) { stop = 36; }
        for (int i = start; i<stop; i++) {
            vec4 arc = texelFetch(fountainTex,ivec2(i,0),0);
            vec2 u = p-arc.xy;
            if (dot(u,u)>0.0049) { continue; }
            vec4 light = texelFetch(fountainTex,ivec2(i,1),0);
            float s = sat(dot(u,arc.zw)/max(0.000001,dot(arc.zw,arc.zw)));
            vec2 behind = u-arc.zw*s;
            float d = length(behind);
            float radius = light.w*(1.29-0.91*s);
            float tail = (1.0-0.81*s)*glow(d,radius);
            float energy = (tail+0.042*glow(d,0.009))*ink(length(u)-0.057,0.012);
            energy *= 0.41+0.82*eruption;
            c += vec3(1.76,0.726,0.22)*glow(length(u),1.12*light.w)*light.g;
            c += light.rgb*energy;
        }
    }
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform highp sampler2D sparkTex;
uniform highp sampler2D rimTex;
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

vec4 sampleScene(vec2 pixel) {
    ivec2 size = ivec2(textureSize(sceneTex,0));
    vec2 q = pixel*vec2(size)/resolution-vec2(0.5);
    vec2 f = fract(q);
    ivec2 i = clamp(ivec2(floor(q)),ivec2(0),size-ivec2(1));
    ivec2 j = clamp(ivec2(floor(q))+ivec2(1),ivec2(0),size-ivec2(1));
    return mix(mix(texelFetch(sceneTex,i,0),texelFetch(sceneTex,ivec2(j.x,i.y),0),f.x),
               mix(texelFetch(sceneTex,ivec2(i.x,j.y),0),texelFetch(sceneTex,j,0),f.x),f.y);
}

vec2 summit(vec2 pixel) {
    return view(pixel)/(0.85+0.34*approach)+vec2(0.279*(travel-0.5),0.091*(altitude-0.5)+0.076);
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
    float stretch = 0.053+0.111*power;
    float spread = 0.026+0.269*height;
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
    float run = 0.031+0.244*age*age+0.129*age;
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
    float density = ink(d,0.34)*smoothstep(0.017,0.094,flank)*ink(abs(height)-0.113,0.058);
    vec3 gas = vec3(0.087,0.081,0.119)*(0.63+1.29*h+1.56*n);
    gas += vec3(0.219,0.061,0.021)*glow(height+0.047,0.051)*sat(0.36+1.72*n)*power;
    gas += vec3(0.192,0.119,0.104)*glow(d,0.13)*sat(h+0.3*n);
    return mix(base,gas,density*gate*0.91);
}


vec4 draw(vec2 pixel) {
    vec2 p = summit(pixel);
    float t = 6.2831853*fract(time);
    float power = blast(t);
    float a = scaleView();
    float n = 0.71*fbm(vec2(p.x*16.0,0.0))+0.29*fbm(vec2(p.x*83.0,22.0));
    float rim = -0.24*max(0.0,abs(p.x)-0.089)+0.031*(n-0.47)-0.017*glow(p.x,0.034);
    vec2 warp = vec2(2.0*noise2(p*vec2(38.0,92.0)+unit(4.0*t))-1.0,0.0);
    float shock = eruptionFront(p,t);
    vec2 displacement = warp*shimmer*glow(length(p),0.22)*4.2;
    displacement += 0.021*p*shock*power/a;
    vec4 terrainHit = texelFetch(rimTex,ivec2(pixel),0);
    vec4 gas = sampleScene(pixel+displacement);
    float plumeMask = smoothstep(0.679,0.708,terrainHit.a);
    vec3 c = mix(terrainHit.rgb,terrainHit.rgb*gas.a+gas.rgb,plumeMask);
    c += vec3(0.131,0.091,0.079)*shock*power*(0.49+0.51*n);
    float rimHeight = 0.006-0.017*glow(p.x,0.033);
    float front = smoothstep(0.831,0.979,terrainHit.a);
    float w = 0.017+0.031*smoothstep(-0.014,0.091,p.y);
    float throat = (1.0-smoothstep(0.014,0.036,abs(p.y-0.008)))*glow(p.x,w);
    c = mix(c,fountain(c,p,t,power,rimHeight),front*smoothstep(-0.011,0.024,p.y));
    c += vec3(2.49,0.601,0.037)*throat*(0.369+0.71*power)*front;
    c += vec3(1.39,0.165,0.001)*power*glow(p.y-rimHeight,0.008)*glow(p.x,0.11)*front*exp(-17.41*abs(p.x));
    c = avalanche(c,p,rim,t,power);
    // Each incandescent fragment follows a ballistic arc. Its tangent sets
    // the direction of the short exposure and the head stays white-hot.
    if (abs(p.x)<0.53 && p.y> -0.228 && p.y<0.558) {
        ivec2 tile = clamp(ivec2(floor(p*54.0))+ivec2(32,28),ivec2(0),ivec2(63));
        vec4 mask = texelFetch(sparkTex,tile,0);
        for (int j = 0; j<3; j++) {
          uint bits = uint(mask[j]);
          for (int k = 0; k<24; k++) {
            if (bits==0u) { break; }
            uint low = bits&(0u-bits);
            int i = 24*j+int(floatBitsToUint(float(low))>>23u)-127;
            bits = bits&(bits-1u);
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
            energy *= 0.27+0.54*eruption;
            c += vec3(1.76,0.726,0.22)*glow(length(u),1.12*light.w)*light.g;
            c += light.rgb*energy;
          }
        }
    }
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

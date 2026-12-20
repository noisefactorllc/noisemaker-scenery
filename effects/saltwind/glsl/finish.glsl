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
uniform float sunlight;
uniform float flowers;
uniform float wind;
uniform float clouds;
uniform float chop;
uniform highp sampler2D worldTex;
uniform highp sampler2D sprigsTex;
uniform highp sampler2D sprigBinsTex;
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


float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float wave() { return 6.28318530718*fract(time); }
float gauss(float x) { return exp(-x*x); }
vec3 camera() {
    float t = wave();
    return vec3(0.63*(travel-0.5)+0.077*sin(2.0*t),1.671+0.471*(altitude-0.5)-0.17*(approach-0.5),1.811*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,1.31*resolution.x);
    float narrow = 1.0-smoothstep(0.7,1.47,resolution.x/resolution.y);
    float t = wave();
    vec2 p = turn(film,0.009*cos(2.0*t));
    vec2 yz = turn(vec2(p.y,1.021-0.111*narrow),0.021+0.037*sin(t-0.9)-0.063*narrow);
    vec2 xz = turn(vec2(p.x,yz.y),0.217+0.019*cos(t)+0.051*sin(2.0*t)-0.101*narrow);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 windmill(int k) {
    if (k==0) { return vec3(-0.971,0.119,16.1); }
    if (k==1) { return vec3(-9.131,-0.93,27.1); }
    return vec3(-19.1,-2.47,40.1);
}
vec3 sunshine() { return normalize(vec3(-0.831,0.479,-0.331)); }

vec3 trunk(float id, float u) {
    float root = 3.531+4.111*id;
    float z = root+0.113*sin(17.0*u+id)+0.391*u*u;
    float x = 1.077-0.171*u-0.11*cos(11.47*u+id);
    return vec3(x,3.191*u-0.391-0.47*id,z);
}


vec3 branch(float layer, float u) {
    float t = wave();
    float id = max(0.0,floor(layer/8.0)-2.0);
    float az = layer*2.399+0.371*cos(t+layer*7.3);
    float h = 0.69+0.271*hashCell(vec2(layer,73.0));
    vec3 a = trunk(id,h);
    vec3 b = vec3(0.971+0.31*sin(az),2.491+0.39*sin(1.71*layer)-0.471*id,3.977+1.217*cos(az)+4.111*id);
    vec3 curve = vec3(0.071*sin(az*3.1+u*5.1),0.13*cos(az+u*2.1),0.061*sin(az));
    return mix(a,b,u)+u*(1.0-u)*3.71*curve;
}
vec4 terraces(vec3 ray, vec4 scene) {
    vec2 slope = ray.xy/(abs(ray.xy)+vec2(max(0.00001,ray.z)));
    ivec2 tile = clamp(ivec2(floor((slope+vec2(1.0))*vec2(32.0,24.0))),ivec2(0),ivec2(63,47));
    float z = scene.a;
    int best = -1;
    vec3 n = vec3(0.0);
    vec3 hit = vec3(0.0);
    float tag = 0.0;
    float varA = 0.0;
    vec3 inv = vec3(1.0)/(ray+vec3(0.00000001));
    for (int g = 0; g<11; g++) {
        vec4 words = texelFetch(sprigBinsTex,tile+ivec2(g*64,0),0);
        if (dot(words,vec4(1.0))<0.5) { continue; }
        for (int i = 0; i<4; i++) {
            uint bits = uint(words[i]);
            for (int j = 0; j<20; j++) {
                if (bits==0u) { break; }
                int k = g*80+20*i+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 o = texelFetch(sprigsTex,ivec2(k,0),0);
                vec4 e = texelFetch(sprigsTex,ivec2(k,1),0);
                if (o.z-e.z>z) { continue; }
                float dist = 0.0;
                vec3 normal = vec3(0.0);
                vec3 coord = vec3(0.0);
                if (g<7) {
                    vec3 a = o.xyz/e.xyz;
                    vec3 b = ray/e.xyz;
                    float v = 1.0/dot(b,b);
                    float mid = dot(a,b)*v;
                    vec3 foot = mid*b-a;
                    float phase = 0.0;
                    if (dot(foot.xy,foot.xy)>0.00001) { phase=atan(foot.y,foot.x); }
                    float lobe = 0.53+0.47*cos(3.0*phase+13.71*e.w);
                    float disc = 0.271+0.711*lobe-dot(foot,foot);
                    if (disc<=0.0) { continue; }
                    dist = mid-sqrt(disc*v)*0.53;
                    if (dist>=z) { continue; }
                    coord = foot;
                    normal = normalize(foot-ray*(0.39+0.41*lobe)+vec3(0.141*cos(phase*3.0)));
                } else if (g==7 || g>=9) {
                    float id = floor(float(k-560)/20.0);
                    float u = float(k%20)*0.05;
                    vec3 a = trunk(id,u)-camera();
                    vec3 b = trunk(id,u+0.05)-camera();
                    float radius = 0.061-0.031*u;
                    if (g>=9) {
                        float layer = floor(float(k-720)/4.0);
                        float w = 0.25*float(k%4);
                        a = branch(layer,w)-camera();
                        b = branch(layer,w+0.25)-camera();
                        radius=0.021-0.011*w;
                    }
                    vec3 dir = b-a;
                    vec3 axis = dir-ray*dot(dir,ray);
                    float along = sat(-dot(a,axis)/max(0.00001,dot(axis,axis)));
                    vec3 p = mix(a,b,along);
                    vec3 q = ray*dot(ray,p)-p;
                    float disc = radius*radius-dot(q,q);
                    if (disc<0.0) { continue; }
                    dist = dot(ray,p)-sqrt(disc);
                    normal = normalize(ray*dist-p);
                    coord = q;
                } else {
                    vec3 lo = (o.xyz-e.xyz)*inv;
                    vec3 hi = (o.xyz+e.xyz)*inv;
                    vec3 entry = min(lo,hi);
                    vec3 leave = max(lo,hi);
                    dist = max(entry.x,max(entry.y,entry.z));
                    if (dist>min(leave.x,min(leave.y,leave.z))) { continue; }
                    coord = ray*dist-o.xyz;
                    normal = normalize(sign(coord)*step(vec3(dist-0.00001),entry)+vec3(0.000001));
                }
                if (dist>=z || dist<=0.011) { continue; }
                best=k;
                hit=coord;
                n=normal;
                z=dist;
                tag=o.w;
                varA=e.w;
            }
        }
    }
    if (best<0) { return scene; }
    vec3 p = camera()+ray*z;
    float light = sat(dot(n,sunshine()));
    float bark = noise2(vec2(p.x+p.z,p.y)*vec2(97.31,21.17));
    vec3 c = vec3(0.171,0.077,0.031)*(0.371+0.811*bark);
    if (best<560) {
        float flower = smoothstep(0.47,0.61,tag+0.23*(flowers-0.57));
        c = mix(vec3(0.081,0.117,0.009),vec3(0.991,0.003,0.177),flower);
        float y = dot(hit,hit);
        c *= (0.219+0.911*sq(varA)+0.49*y)*(0.711+0.71*bark);
        c += vec3(0.91,0.301,0.051)*gauss(y*73.0)*flower;
        c += vec3(0.21,0.011,0.039)*flower*sq(sat(y));
    } else if (tag==2.0) {
        c=vec3(0.017,0.147,0.391)*(0.491+0.71*bark);
        if (best>=704) {
            float slat = fract(p.y*11.91);
            c *= 0.41+0.711*smoothstep(0.11,0.23,slat);
            c += vec3(0.11,0.21,0.31)*(1.0-smoothstep(0.0,0.19,slat));
        }
    } else if (tag==3.0) {
        c=vec3(0.431,0.231,0.077)*(0.417+bark);
    } else if (tag==4.0) {
        c=vec3(0.91,0.81,0.61);
    }
    vec3 sun = vec3(2.491,1.79,1.19)*light*sunlight;
    return vec4(c*(sun+vec3(0.237,0.271,0.431)),z);
}

vec3 expose(vec3 c) {
    vec3 light = max(c,vec3(0.0));
    float peak = max(light.r,max(light.g,light.b));
    float y = dot(light,vec3(0.24,0.68,0.08));
    float hot = smoothstep(1.2,6.0,y);
    vec3 x = mix(light,vec3(y),0.26*hot);
    vec3 film = x*(x+vec3(0.046))/(x*(x+vec3(0.25))+vec3(0.32));
    vec3 colorGain = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}
vec4 sails(vec3 ray, vec4 scene, int k) {
    float id = float(k);
    float t = wave();
    float yaw = 0.673+0.119*sin(id*3.71);
    vec3 axis = vec3(-sin(yaw),0.0,-cos(yaw));
    vec3 across = vec3(cos(yaw),0.0,-sin(yaw));
    vec3 hub = windmill(k)+vec3(0.0,3.691,0.0)+2.41*axis;
    float facing = dot(ray,axis);
    if (facing>=-0.0031) { return scene; }
    float z = dot(hub-camera(),axis)/facing;
    if (z<0.0 || z>=scene.a) { return scene; }
    vec3 p = camera()+z*ray-hub;
    float radius = 3.337;
    vec2 q = vec2(dot(p,across),p.y)/radius;
    float r = length(q);
    if (r>1.031) { return scene; }
    float angle = (1.0+step(0.5,id))*t+0.47*id+0.891*wind+0.113*sin(t*3.0+id);
    vec2 u = turn(q,-angle);
    float bearing = 0.0;
    if (r>0.0001) { bearing=atan(u.y,u.x); }
    float sector = floor(bearing/0.523598776);
    vec2 v = turn(u,-sector*0.523598776);
    float spar = min(v.y,0.5*v.x-0.8660254*v.y);
    float size = z/(radius*min(resolution.x,resolution.y));
    float rim = 0.949-v.x-0.26794919*v.y;
    float beam = 0.0061+0.0051*(1.0-r);
    float timber = 1.0-smoothstep(beam,beam+size,spar);
    float roping = 1.0-smoothstep(0.0017,0.0017+size,abs(rim));
    float rope = roping*(0.39+0.61*sat(0.0031/size));
    float fibre = noise2(v*vec2(21.71,117.0));
    float span = 0.419*(v.x-0.117);
    float sag = sin(3.14159265*sat((v.x-0.191)*1.31));
    float bow = sag*(0.041+0.011*sin(t*3.0+2.617993878*sector));
    float edge = min(v.y-0.011,span-v.y-bow);
    float hem = min(edge,rim-0.037-bow);
    float stay = min(abs(v.y-0.469*(v.x-0.051)),abs(v.y-0.073*(v.x-0.117)));
    rope = max(rope,(1.0-smoothstep(0.0011,0.0011+size,stay))*0.69);
    float cloth = smoothstep(-size,size,hem);
    float panel = sat(v.y/max(0.011,span));
    float crease = 0.31*sq(cos(13.71*panel+bow*13.0));
    vec3 sail = vec3(2.711,1.431,0.781)*(0.49+crease+fibre*0.391);
    sail *= 0.63+0.37*smoothstep(0.0,0.023,hem);
    vec3 wood = vec3(0.37,0.147,0.043)*(0.571+fibre);
    float center = 1.0-smoothstep(0.057,0.067+size,r);
    if (r<0.073) { wood *= 0.331+0.57*step(0.23,fract(r*41.0)); }
    vec3 color = mix(scene.rgb,sail,cloth);
    color = mix(color,wood,max(max(rope,timber),center));
    return vec4(color,mix(scene.a,z,step(0.51,max(max(rope,timber),max(center,cloth)))));
}
vec4 draw(vec2 uv) {
    vec4 color = texelFetch(worldTex,ivec2(uv*vec2(textureSize(worldTex,0))),0);
    vec3 ray = viewRay(uv);
    color=terraces(ray,color);
    for (int k = 2; k>=0; k--) { color = sails(ray,color,k); }
    float grain = (hashCell(floor(resolution*uv))-0.5)*0.013;
    return vec4(clamp(expose(color.rgb)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

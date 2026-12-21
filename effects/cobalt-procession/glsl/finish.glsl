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
uniform float ascend;
uniform float bankAngle;
uniform highp sampler2D worldTex;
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



// The procession ascends on a rising curve. Keep the distant bends
// in the same frame as the nearest steps and the wind-carved valley.
float procession(float z, float t) {
    float a = 0.197*z+0.471*sin(t)+0.131*cos(2.0*t);
    return 0.061*z-(2.17+0.041*z)*sin(a)+0.37*sin(t*2.0+0.051*z);
}

vec3 camera() {
    float t = 6.28318530718*fract(time);
    float z = 0.78*(approach-0.5);
    return vec3(0.53*procession(z,t)+0.197+0.82*(travel-0.5),0.961+0.539*altitude+0.023*sin(t*16.0),z);
}
vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.29);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.064*bankAngle*sin(phase+0.37));
    vec2 yz = turn(vec2(film.y,0.947),-(0.214+0.033*sin(phase*2.0)));
    vec2 xz = turn(vec2(film.x,yz.y),0.021+0.019*cos(phase+0.71));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 7; k++) {
        float z = float(k)*2.45+1.5;
        float dist = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        float span = 0.56+0.04*z;
        vec2 flow = (p-(vec2(1.3*sin(t+z),0.56*cos(t*2.0+z))))/span+vec2(z*17.0);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id,hashCell(cell+vec2(3.0,27.0)));
        vec2 delta = fract(flow)-vec2(0.5)-(shift-vec2(0.5))*0.51;
        delta += vec2(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        float blur = 0.0024*abs(dist-6.0*focus-1.2);
        float rad = (0.0027+0.004*id+blur+dist*0.00074)/span;
        float r = dot(delta,delta)/sq(rad);
        float shine = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = (1.0-smoothstep(0.101,0.159,length(delta)))*smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3(0.347,0.491,1.931)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*motes*0.51;
}


// A sheaf of inclined dust sheets flows along the falling arc. The
// horizontal transport happens before the bend, never across the plume.
vec3 stardust(vec3 eye, vec3 ray, float depth, float t) {
    vec3 sum = vec3(0.0);
    for (int j = 0;j<7;j++) {
        float k = float(j)-3.0;
        float d = (7.51+k*0.331-eye.z-0.429*eye.x)/max(0.01,ray.z+0.429*ray.x);
        if (d<0.51 || d>depth+0.11) { continue; }
        vec3 p = eye+ray*d;
        float y = 1.811-0.541*p.x+0.043*k+0.271*sin(p.x*1.117+t+0.441*k);
        float gap = p.y-y;
        if (abs(gap)>1.27) { continue; }
        float u = p.x*1.31+k*13.13;
        float ribbon = exp(-sq(gap*4.71));
        float wind = 0.57+0.43*sin(2.0*u-3.0*t);
        float fog = ribbon*(0.113+wind)*0.056;
        float scale = 9.1+0.89*k;
        vec2 st = vec2(p.x*scale-t*6.366197724,gap*scale)+vec2(59.0*k);
        vec2 cell = floor(st);
        vec2 seed = vec2(cell.x-40.0*floor(cell.x/40.0),cell.y);
        float id = hashCell(seed);
        vec2 local = fract(st)-vec2(0.5)-0.409*(vec2(id,hashCell(seed+vec2(17.0,31.0)))-vec2(0.5));
        float blur = 0.008*abs(d-5.0-6.0*focus);
        float rad = min(0.103,0.051+0.043*id+blur);
        float radius = dot(local,local)/sq(rad);
        float glint = (exp(-radius)+0.073*exp(-0.1*radius))/(1.0+7.1*blur);
        float pulse = sq(sq(0.51+0.49*sin(t*4.0+id*63.117)))*smoothstep(0.47,0.91,id);
        float flow = (0.421+1.69*wind)*pulse*exp(-sq(gap*2.19));
        float nova = smoothstep(0.917,0.99,id);
        glint += nova*(3.611*exp(-0.551*radius)+0.37*exp(-0.209*radius));
        // Compact support keeps the whole halo inside its jittered cell.
        glint *= 1.0-smoothstep(0.171,0.287,length(local));
        float visible = smoothstep(-0.107,0.29,depth-d)*smoothstep(0.251,1.37,p.y+0.71);
        sum += visible*(vec3(0.007,0.137,0.911)*fog+vec3(0.491,1.47,5.331)*flow*glint);
    }
    return sum*motes;
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    vec3 radiance = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    radiance += stardust(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    vec3 halo = vec3(0.0);
    ivec2 hi = ivec2(textureSize(worldTex,0))-ivec2(1);
    for (int i = 0; i < 8; i++) {
        float a = float(i)*2.39996;
        vec2 delta = vec2(cos(a),sin(a))*(0.96+0.14*float(i*i))*resolution.y/720.0;
        vec3 spill = texelFetch(worldTex,clamp(pixel+ivec2(round(delta)),ivec2(0),hi),0).rgb;
        halo += max(spill-vec3(0.54),vec3(0.0));
    }
    radiance += halo*0.041;
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

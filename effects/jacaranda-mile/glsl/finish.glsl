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
uniform float flowers;
uniform float breeze;
uniform float sunlight;
uniform float petals;
uniform float wetness;
uniform float lamps;
uniform highp sampler2D worldTex;
uniform highp sampler2D driftTex;
uniform highp sampler2D pollenTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sat(float a) { return clamp(a,0.0,1.0); }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float season() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float street(float z) {
    float a = 6.28318530718 * fract(z / 40.0);
    return 0.78 * sin(a - 0.17) + 0.14 * cos(a * 2.0 + 1.271);
}

vec3 camera() {
    float z = 40.0*fract(travel);
    return vec3(street(z)-0.711+1.291*(approach-0.5),0.974+0.966*altitude+0.039*sin(4.0*season()),z);
}
vec3 viewRay(vec2 uv) {
    float t = season();
    float tall = 1.0-smoothstep(0.67,1.51,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.137*resolution.x);
    p = turn(p,0.017*sin(2.0*t+0.411));
    float angle = 0.005*cos(2.0*t)+(street(40.0*fract(travel)+18.0)-camera().x)/18.0;
    vec2 yz = turn(vec2(p.y,1.061-0.291*tall),-0.062-0.012*cos(t)-0.071*tall);
    vec2 xz = turn(vec2(p.x,yz.y),-angle);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.319,0.424,1.0)); }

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

vec3 sprinkle(vec3 ray, float depth, vec3 bg) {
    if (petals < 0.001 || depth<0.51 || ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 uv = clamp(ivec2(floor((q+vec2(1.0))*16.0)),ivec2(0),ivec2(31));
    vec3 light = bg;
    for (int j = 0; j < 8; j++) {
        vec4 words = texelFetch(pollenTex,uv+ivec2(j*32,0),0);
        if (dot(words,vec4(1.0)) < 0.5) { continue; }
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int k = 0; k < 20; k++) {
                if (bits == 0u) { break; }
                int id = j*80+lane*20+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 p = texelFetch(driftTex,ivec2(id,0),0);
                float d = dot(ray,p.xyz);
                if (d >= depth || d < 0.17) { continue; }
                vec3 diff = p.xyz-ray*d;
                float a = hashCell(vec2(float(id),17.0));
                float size = 0.013+0.019*a+0.00031*d;
                vec3 right = normalize(vec3(ray.z,0.0,-ray.x));
                vec3 up = cross(ray,right);
                vec2 q2 = turn(vec2(dot(diff,right),dot(diff,up)),3.0*season()+float(id)*17.31)/size;
                float tilt = abs(sin(5.0*season()+float(id)));
                q2.y *= 1.11+2.571*tilt;
                q2.y += 0.391*q2.x*q2.x;
                float r = dot(q2,q2);
                float softness = min(0.911,d/(size*resolution.y));
                float alpha = 1.0-smoothstep(0.93-softness,1.01+softness,r);
                float hot = sat(0.17+tilt*0.611+0.291*sin(p.y*7.3)+0.217*q2.y);
                vec3 petal = mix(vec3(0.071,0.017,0.151),vec3(1.741,0.911,2.031),hot);
                light = mix(light,petal,p.a*alpha*petals*smoothstep(0.0,0.27,depth-d));
            }
        }
    }
    return light;
}

// Invert the current eye basis and gather the actual gaps between branches.
vec2 sunPosition() {
    float t = season();
    float tall = 1.0-smoothstep(0.67,1.51,resolution.x/resolution.y);
    float angle = 0.005*cos(2.0*t)+(street(40.0*fract(travel)+18.0)-camera().x)/18.0;
    vec2 xz = turn(sun().xz,angle);
    vec2 yz = turn(vec2(sun().y,xz.y),0.062+0.012*cos(t)+0.071*tall);
    vec2 p = vec2(xz.x,yz.x)*(1.061-0.291*tall)/yz.y;
    return vec2(0.5)+turn(p,-0.017*sin(2.0*t+0.411))*min(resolution.y,1.137*resolution.x)/resolution;
}
vec3 rays(vec2 uv, float depth, float grit) {
    vec2 delta = sunPosition()-uv;
    float d = length(delta*resolution)/min(resolution.y,1.137*resolution.x);
    if (d>0.71) { return vec3(0.0); }
    ivec2 size = ivec2(textureSize(worldTex,0));
    float integral = 0.0;
    for (int j = 0; j < 18; j++) {
        float f = (float(j)+grit+0.5)/18.0;
        vec2 p = uv+delta*(0.27+0.71*f);
        if (min(p.x,p.y)<0.0 || max(p.x,p.y)>=1.0) { continue; }
        vec4 sampleRay = texelFetch(worldTex,ivec2(p*vec2(size)),0);
        float scatter = smoothstep(0.41,1.13,sampleRay.g)+1.19*smoothstep(1.19,4.31,sampleRay.r);
        integral += scatter*(0.53+0.67*f);
    }
    float fade = 1.0-smoothstep(0.29,0.711,d);
    float visibility = 0.31+0.69*smoothstep(2.0,11.0,depth);
    vec2 sensor = delta*resolution/min(resolution.y,1.137*resolution.x);
    vec2 spokes = turn(sensor,0.357);
    vec2 spokes2 = turn(sensor,1.1424);
    float star = bell(min(abs(spokes.x),abs(spokes.y))*497.1);
    star += bell(min(abs(spokes2.x),abs(spokes2.y))*391.17);
    float diffraction = (star*0.741*bell(d*14.37)+2.71*bell(d*69.0));
    float light = integral*0.018*visibility+diffraction*(0.31+0.69*sat(integral*0.31));
    return vec3(1.813,0.891,0.237)*sunlight*light*fade;
}
vec4 draw(vec2 uv) {
    vec4 scene = texelFetch(worldTex,ivec2(uv*vec2(textureSize(worldTex,0))),0);
    float grit = hashCell(floor(uv*resolution))-0.5;
    return vec4(clamp(expose(sprinkle(viewRay(uv),scene.a,scene.rgb)+rays(uv,scene.a,grit))+vec3(0.013*grit),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

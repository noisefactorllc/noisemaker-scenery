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
uniform float corrosion;
uniform float mistDepth;
uniform float wetness;
uniform float cutting;
uniform float sprayMist;
uniform float focus;
uniform highp sampler2D worldTex;
uniform highp sampler2D embersTex;
uniform highp sampler2D binsTex;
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

float clockPhase() { return 6.28318530718*fract(time); }
float yard() { return 48.0*fract(travel); }
float saw(float z, float scale) { return z-scale*floor(z/scale); }
float center(float z, float scale) { return z-scale*floor(z/scale+0.5); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = clockPhase();
    return vec3((approach-0.5)*0.831+0.037*sin(5.0*t),1.011+0.571*altitude+0.013*sin(16.0*t),yard());
}
vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float narrow = 1.0-smoothstep(0.51,1.76,resolution.x/resolution.y);
    vec2 f = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.31);
    f = turn(f,0.0071*sin(7.0*t)+0.0061*sin(13.0*t));
    vec2 yz = turn(vec2(f.y,0.939-0.271*narrow),-0.117-0.021*cos(2.0*t)-0.071*narrow);
    vec2 xz = turn(vec2(f.x,yz.y),0.097*(approach-0.5)+0.011*cos(3.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float rustNoise(vec2 p, float cells) {
    vec2 q = vec2(p.x,p.y*cells/48.0);
    vec2 f = fract(q);
    f = f*f*(vec2(3.0)-2.0*f);
    vec2 a = floor(q);
    float y = saw(a.y,cells);
    float z = saw(a.y+1.0,cells);
    return mix(mix(hashCell(vec2(a.x,y)),hashCell(vec2(a.x+1.0,y)),f.x),
               mix(hashCell(vec2(a.x,z)),hashCell(vec2(a.x+1.0,z)),f.x),f.y);
}

float arcZ(float t) { return 12.61+0.93*sin(2.0*t); }
float arcY(float t) { return 5.617+0.717*cos(2.0*t)+0.147*sin(6.0*t); }
float arcPower(float t) {
    return cutting*(0.871+0.117*sin(22.0*t)+0.17*sin(51.0*t)+0.061*cos(7.0*t));
}
vec3 arcSource(float z, float t) {
    return vec3(5.571,arcY(t),z);
}
// Integrate each grain of metal between exposure endpoints. Perspective
// and defocus come from its distance to the ray, in metres.
vec3 spray(vec3 eye, vec3 ray, float limit, float t, bool reflected) {
    float z0 = arcZ(t);
    float d0 = saw(z0-eye.z+1.0,24.0)-1.0;
    vec3 light = vec3(0.0);
    for (int j = 0; j < 3; j++) {
        float z = d0+24.0*float(j);
        if (z < -1.0 || z > 46.0) { continue; }
        float d = z/max(0.05,ray.z);
        vec3 src = arcSource(z+eye.z,t);
        vec3 q = eye+ray*d-src;
        if (abs(q.x+1.771)>4.261 || q.y > 2.1 || q.y < -8.1 || d > limit+2.71) { continue; }
        float nearFade = smoothstep(1.311,4.611,z);
        float fog = nearFade*(1.0-smoothstep(21.0,45.0,z));
        float rad = length(q.xy);
        float arc = 2.71*bell(rad*7.31)+0.38*bell(rad*2.117)+31.13*bell(rad*28.31);
        float flare = bell(q.y*71.71)*bell(q.x*1.461);
        light += fog*arcPower(t)*vec3(0.731,1.117,3.41)*(arc+flare)*smoothstep(-0.11,0.0,limit-d);

        ivec2 tile = ivec2(floor((q.xy+vec2(6.5,8.5))/0.4375));
        if (tile.x < 0 || tile.x >= 24 || tile.y < 0 || tile.y >= 24) { continue; }
        tile.y += j*48;
        if (reflected) { tile.y += 24; }
        for (int k = 0; k < 4; k++) {
            vec4 words = texelFetch(binsTex,tile+ivec2(24*k,0),0);
            if (dot(words,vec4(1.0)) < 0.5) { continue; }
            for (int c = 0; c < 4; c++) {
                uint bits = uint(words[c]);
                for (int i = 0; i < 20; i++) {
                    if (bits == 0u) { break; }
                    int index = k*80+c*20+int(log2(float(bits & (0u-bits)))+0.1);
                    bits = bits & (bits-1u);
                    vec4 local = texelFetch(embersTex,ivec2(index,0),0);
                    vec4 motion = texelFetch(embersTex,ivec2(index,1),0);
                    vec3 pos = src+local.xyz;
                    vec3 v = motion.xyz;
                    float age = local.a;
                    float u = min(1.0,1.29*age);
                    float dist = dot(pos-eye,ray);
                    if (dist >= limit) { continue; }
                    vec3 cp = pos-eye-ray*dist;
                    vec3 dv = v-ray*dot(v,ray);
                    float s = clamp(dot(cp,dv)/max(0.001,dot(dv,dv)),0.0,motion.a);
                    float radius = 0.0039+0.00031*dist+0.00057*abs(dist-13.0*focus);
                    if (reflected) { radius *= 2.31; }
                    vec3 offset = (cp-s*dv)/radius;
                    float sqD = dot(offset,offset);
                    float spark = exp(-sqD)+0.021*exp(-sqD*0.019);
                    light += mix(vec3(31.11,10.17,0.911),vec3(9.171,1.337,0.071),u)*cutting*fog*spark*(1.0-smoothstep(0.89,1.0,age));
                }
            }
        }
    }
    return light;
}
// Integrate the depth-clipped chords of wind-sheared steam plumes.
vec3 vapor(vec3 eye, vec3 ray, float depth, float t) {
    if (ray.y > 0.41 || sprayMist < 0.001) { return vec3(0.0); }
    vec3 haze = vec3(0.0);
    float z0 = saw(7.11-eye.z,8.0);
    for (int i = 0; i < 8; i++) {
        float z = z0+8.0*float(i);
        if (z > ray.z*depth+2.7 || z > 55.0) { break; }
        float id = floor(saw(eye.z+z,48.0)/8.0);
        float side = 2.0*step(0.0,cos(id*3.0))-1.0;
        vec3 dv = vec3(ray.x-0.37*ray.y,ray.y*1.17,ray.z*0.83);
        vec3 q = vec3(eye.x-side*3.34-0.37*eye.y+0.51*sin(t+id),eye.y*1.17-0.71,-0.83*z);
        float inv = 1.0/max(0.13,dot(dv,dv));
        float mid = -dot(q,dv)*inv;
        vec3 offset = q+dv*mid;
        float m = 4.84-dot(offset,offset);
        if (m <= 0.0) { continue; }
        float halfD = sqrt(m*inv);
        float start = max(1.0,mid-halfD);
        float stop = min(depth,mid+halfD);
        if (stop <= start) { continue; }
        vec2 wind = vec2(0.47*sin(t+id),0.31*cos(t+id));
        float density = 0.0;
        for (int j = 0; j < 3; j++) {
            float d = mix(start,stop,(float(j)+0.5)/3.0);
            vec3 p = q+dv*d;
            vec2 cell = p.xy+vec2(p.z*0.57,p.z*0.31)+vec2(id*17.31);
            float flow = noise2(cell+wind);
            float v = fbm(cell*1.43+vec2(1.67*flow)-wind);
            density += sq(sat(1.0-0.207*dot(p,p)))*smoothstep(0.34,0.74,v);
        }
        float fade = smoothstep(3.0,8.0,z)*(1.0-smoothstep(32.0,53.0,z));
        vec3 glow = vec3(0.451,0.631,0.609)+vec3(1.23,0.57,0.11)*arcPower(t)*bell(0.17*center(eye.z+z-arcZ(t),24.0))*step(0.0,side);
        haze += glow*sprayMist*fade*(1.0-exp(-0.23*(stop-start)*density));
    }
    return haze;
}
vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*resolution);
    vec4 scene = texelFetch(worldTex,pixel,0);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float t = clockPhase();
    vec3 c = scene.rgb+spray(eye,ray,scene.a,t,false);
    float wetVisibility = 1.0-smoothstep(0.004,0.051,abs(scene.a*ray.y+eye.y));
    if (ray.y < -0.011 && wetVisibility > 0.0) {
        vec3 p = eye+ray*scene.a;
        float noise = rustNoise(vec2(p.x*21.0,p.z),647.0);
        vec3 bounce = normalize(vec3(ray.x+(noise-0.5)*0.031,-ray.y,ray.z));
        c += wetVisibility*wetness*(0.311+0.49*noise)*spray(vec3(eye.x,-eye.y,eye.z),bounce,62.0,t,true);
    }
    c += vapor(eye,ray,scene.a,t);
    float grain = (hashCell(vec2(pixel))-0.5)*0.011;
    return vec4(clamp(expose(c)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

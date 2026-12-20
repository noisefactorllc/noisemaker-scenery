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
uniform float sunset;
uniform float storm;
uniform float curl;
uniform float ferrous;
uniform float sway;
uniform float charge;
uniform float buoyancy;
uniform highp sampler2D worldTex;
uniform highp sampler2D rootTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D seedTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}



float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float sweep() { return 6.28318530718*fract(time); }
float bell(float d) { return exp(-d*d); }
vec3 viewRay(vec2 uv) {
    float t = sweep();
    float tall = 1.0-smoothstep(0.731,1.491,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.23*resolution.x);
    p = turn(p,0.017*sin(t));
    vec2 yz = turn(vec2(p.y,1.03-0.291*tall),-0.011-0.057*sin(t*2.0)-0.109*tall);
    vec2 xz = turn(vec2(p.x,yz.y),0.071*cos(t+1.1)+0.041*sin(2.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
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

// Distance to a tapered strand in the plane normal to the view ray.
// Soft coverage preserves narrow wires and the current moving along them.
vec3 arcLight(vec3 ray, vec4 scene) {
    vec2 q = ray.xy/(abs(ray.xy)+vec2(max(0.00001,ray.z)));
    ivec2 tile = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    float t = sweep();
    float px = 1.0/min(resolution.y,resolution.x);
    float depth = scene.a;
    vec3 c = scene.rgb;
    vec3 halo = vec3(0.0);
    for (int i = 0; i<8; i++) {
        vec4 words = texelFetch(binsTex,tile+ivec2(56*i,0),0);
        if (dot(words,vec4(1.0))<0.5) { continue; }
        vec4 prop = texelFetch(seedTex,ivec2(i,1),0);
        if (prop.x<0.001) { continue; }
        for (int lane = 0; lane<4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j<20; j++) {
                if (bits==0u) { break; }
                int k = lane*20+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 a = texelFetch(rootTex,ivec2(k,2*i),0);
                vec4 b = texelFetch(rootTex,ivec2(k,2*i+1),0);
                vec3 v = b.xyz-a.xyz;
                vec3 tangent = v-dot(v,ray)*ray;
                float raw = -dot(a.xyz,tangent)/max(0.0000001,dot(tangent,tangent));
                float h = sat(raw);
                vec4 p = mix(a,b,h);
                float z = dot(ray,p.xyz);
                if (z<0.05 || z>scene.a+p.w) { continue; }
                float delta = length(p.xyz-ray*z);
                float width = max(0.0001,px*z);
                float dist = max(0.0,delta-p.w);
                if (dist>0.019+0.009*z) { continue; }
                float cover = sat(0.5+(p.w-delta)/width)*sat(2.0*p.w/width);
                float u = (float(k%12)+h)/12.0;
                float fog = exp(-0.049*max(0.0,z-4.0));
                float id = float(k/12)*7.31+float(i)*3.79+prop.w;
                float pulse = fract(id+3.0*fract(time));
                float gate = smoothstep(0.0,0.061,pulse)*(1.0-smoothstep(0.937,1.0,pulse));
                float fire = 12.0*pulse-float(k%12);
                float spark = 0.0;
                if (fire>=0.0 && fire<1.0) {
                    vec3 pos = mix(a.xyz,b.xyz,fire);
                    float sep = length(pos-ray*dot(pos,ray));
                    float w = 0.0031+0.0013*z;
                    spark = gate*(bell(sep/w)+0.071*bell(sep/(2.917*w)));
                }
                float hot = 0.61+0.39*cos(id+u*3.71-t*3.0);
                vec3 red = vec3(2.711,0.053,0.009)*fog*prop.x*charge;
                float heat = (0.051+0.117*sq(hot)+spark*4.731)*hot;
                vec3 wire = vec3(0.043,0.027,0.057)*fog+red*heat;
                if (k>=72) {
                    heat = 0.0;
                    spark = 0.0;
                    float crossProfile = dot(a.xyz-ray*dot(a.xyz,ray),cross(ray,v/max(0.00001,length(v))))/max(p.w,0.0001);
                    wire = vec3(0.067,0.051,0.097)+vec3(0.87,0.57,1.11)*bell((crossProfile-0.53)*4.31);
                    if (raw<0.0 && k>72) { cover *= 1.0-smoothstep(0.0,p.w,abs(raw)*length(tangent)); }
                    if (raw>1.0 && k<79) { cover *= 1.0-smoothstep(0.0,p.w,abs(raw-1.0)*length(tangent)); }
                }
                if (z<depth && cover>0.0) {
                    c = mix(c,wire,cover*prop.x);
                    if (cover>0.61) { depth=z; }
                }
                float radius = 0.0031+0.0013*z;
                halo += red*(heat*0.491*bell(dist/radius)+2.97*spark);
            }
        }
    }
    return c+halo;
}

vec4 draw(vec2 uv) {
    vec4 scene = texelFetch(worldTex,ivec2(uv*vec2(textureSize(worldTex,0))),0);
    float grit = hashCell(floor(uv*resolution))-0.5;
    return vec4(clamp(expose(arcLight(viewRay(uv),scene))+vec3(0.013*grit),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

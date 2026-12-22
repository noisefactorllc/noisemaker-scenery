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
uniform float energy;
uniform float transit;
uniform highp sampler2D vaporTex;
uniform highp sampler2D solarTex;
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
vec3 camera() {
    return vec3(-0.437+0.73*(travel-0.5),1.219+0.581*(altitude-0.5),-1.39+2.31*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float t = 6.28318530718*fract(time);
    float tall = 1.0-smoothstep(0.641,1.47,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.327);
    film = turn(film,0.013*sin(t));
    vec2 yz = turn(vec2(film.y,0.973-0.127*tall),-0.149+0.061*(altitude-0.5)+0.013*sin(t));
    vec2 xz = turn(vec2(film.x,yz.y),0.079*(travel-0.5)-0.071+0.27*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec2 volumeAt(vec3 p) {
    vec3 q = min(fract(p)*64.0,vec3(63.99991));
    float z = floor(q.z);
    vec2 tile = vec2(z-8.0*floor(z/8.0),floor(z/8.0));
    vec2 coord = q.xy+tile*65.0;
    ivec2 i = ivec2(coord);
    vec2 u = fract(coord);
    vec4 a = mix(texelFetch(vaporTex,i,0),texelFetch(vaporTex,i+ivec2(1,0),0),u.x);
    vec4 b = mix(texelFetch(vaporTex,i+ivec2(0,1),0),texelFetch(vaporTex,i+ivec2(1,1),0),u.x);
    vec4 f = mix(a,b,u.y);
    return mix(f.xz,f.yw,fract(q.z));
}
vec3 sun() { return normalize(vec3(-0.42,0.28,1.0)); }
float transmission(vec3 p) {
    vec2 xy = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    ivec2 base = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec4 z = vec4(texelFetch(solarTex,base,0).x,texelFetch(solarTex,base+ivec2(1,0),0).x,
                  texelFetch(solarTex,base+ivec2(0,1),0).x,texelFetch(solarTex,base+ivec2(1,1),0).x);
    vec4 amount = smoothstep(vec4(-0.15),vec4(0.36),vec4(p.z)-z+vec4(0.29));
    float light = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    float border = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}
// Integrate steam between the railings, the bridge and the skyline.
// Each channel terminates at a different world-space distance.
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float u = fract(time);
    vec4 bins = vec4(0.0);
    for (int k = 0; k<3;k++) {
        float width = exp2(float(k));
        for (int j = 0; j<5;j++) {
            float dist = 2.0+7.0*(width-1.0)+(float(j)+0.5)*1.4*width;
            vec3 p = eye+ray*dist;
            vec3 q = p*vec3(0.041,0.071,0.04);
            vec2 field = volumeAt(q-vec3(u,u,0.0));
            float drag = 0.139*field.x+0.0058*field.y;
            vec2 plume = volumeAt(q*3.61+vec3(drag)-vec3(u,3.0*u,0.0));
            float rho = smoothstep(0.349,0.689,0.59*field.x+0.41*plume.x+0.0083*plume.y);
            float y = p.y;
            float low = exp(-0.61*abs(y-1.031+1.91*(field.x-0.5)));
            float burst = exp(-0.237*dot(p.xz-vec2(-1.83,10.3),p.xz-vec2(-1.83,10.3)));
            float hot = burst*exp(-0.41*abs(y-1.73));
            float shade = 0.391+0.739*transmission(p);
            float high = exp(-0.051*abs(y-4.17));
            bins[k] += rho*shade*(0.241*high+0.761*low+5.91*hot)*0.20;
        }
    }
    // Hot trackside vent with a cooler entrained outer rim.
    float mid = (11.71-eye.z)/max(0.01,ray.z);
    vec3 anchor = eye+mid*ray;
    float amount = 0.0;
    if (abs(anchor.x+1.241)<4.7 && anchor.y<6.39) {
        for (int j = 0; j<13; j++) {
            vec3 p = eye+(mid+(float(j)-6.0)*0.31)*ray;
            vec3 q = p*vec3(0.184,0.176,0.173);
            vec2 curl = volumeAt(q-vec3(0.0,u,0.0));
            float y = p.y;
            float drag = 0.143*curl.x+0.0043*curl.y;
            vec2 noise = volumeAt(q*3.14+vec3(drag)-vec3(u,3.0*u,0.0));
            float v = 0.63*curl.x+0.37*noise.x+0.0071*noise.y;
            vec2 bend = vec2(0.143*y+1.63*(curl.x-0.5),2.11*(noise.x-0.5));
            float d = length(p.xz-vec2(-1.241,11.71)+bend);
            float radius = max(0.21,0.381+0.227*y);
            float core = exp(-sq(d/radius))*smoothstep(0.04,1.26,y)*(1.0-smoothstep(2.31,4.26,y));
            amount += core*smoothstep(0.367,0.663,v)*0.56;
        }
    }
    // Steam from the distant pressure stacks curls above the trestle.
    if (ray.x>0.101 && ray.y>0.106) {
        float dist = 86.0/max(ray.z,0.01);
        vec3 pt = eye+ray*dist;
        for (int j = 0; j<3; j++) {
            float f = float(j);
            float h = pt.y-22.1-10.9*fract(0.781*f);
            float x = pt.x-31.1-16.01*f-0.269*h;
            if (h<0.0 || h>31.0 || abs(x)>17.0) { continue; }
            vec3 wind = pt*0.017-vec3(u,u,0.0);
            vec2 field = volumeAt(wind);
            float drag = 0.181*field.x+0.0061*field.y;
            vec2 fine = volumeAt(pt*0.05423+vec3(drag)+vec3(-3.0*u,-3.0*u,u));
            float radius = 0.91+0.219*h;
            float chord = (x+13.31*(field.x-0.49))/radius;
            float fade = smoothstep(0.0,4.71,h)*(1.0-smoothstep(12.91,31.0,h));
            amount += exp(-sq(chord))*fade*smoothstep(0.317,0.71,0.69*field.x+0.31*fine.x);
        }
    }
    bins.w = amount;
    return bins;
}

void main() { fragColor = draw(v_texCoord); }

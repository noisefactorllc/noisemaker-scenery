#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float blossom;
uniform float sunbeams;
uniform float breeze;
uniform float moss;
uniform float petals;
uniform float drift;
uniform float warmth;
uniform highp sampler2D gardenTex;
uniform highp sampler2D bedTex;
uniform highp sampler2D sprigsTex;
uniform highp sampler2D latticeTex;
uniform highp sampler2D occlusionTex;
uniform highp sampler2D lightTex;
uniform highp sampler2D softTex;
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

float clockPhase() { return 6.28318530718*fract(time); }
float residue(float x, float p) { return x-p*floor(x/p); }
// Only integral row names come through here. Division followed by
// fract can round a row down by one after the walk wraps.

float walk() { return 24.0*fract(travel); }

float bendX(float z) {
    float a = z*0.2617993878;
    return 1.117*sin(a)-0.351*cos(2.0*a+0.45);
}

vec3 camera() {
    float t = clockPhase();
    return vec3(bendX(walk())+0.72*(drift-0.5)+0.055*sin(t),1.48+0.032*cos(2.0*t),0.0);
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    vec3 eye = camera();
    vec3 aim = vec3(bendX(walk()+10.0)+0.2*(eye.x-bendX(walk())),1.54,11.5);
    vec3 fwd = normalize(aim-eye);
    vec3 right = normalize(cross(vec3(0.0,1.0,0.0),fwd));
    return normalize(0.82*fwd+film.x*right+film.y*cross(fwd,right));
}

vec3 sun() { return normalize(vec3(0.883,1.0,0.937)); }

float field(vec2 p, float period) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    float y = i.y-period*floor(i.y/period);
    float z = y+1.0;
    if (z>=period) { z=0.0; }
    return mix(mix(hashCell(vec2(i.x,y)),hashCell(vec2(i.x+1.0,y)),f.x),
               mix(hashCell(vec2(i.x,z)),hashCell(vec2(i.x+1.0,z)),f.x),f.y);
}
float periodic(vec2 p, float freq) { return field(p*freq,24.0*freq); }

vec4 filterbed(vec2 uv) {
    vec2 q = uv*vec2(512.0,768.0)-vec2(0.5);
    ivec2 a = ivec2(floor(q));
    vec2 f = fract(q);
    int y = a.y;
    int z = a.y+1;
    if (y<0) { y=767; }
    if (z>=768) { z=0; }
    vec4 l = texelFetch(bedTex,ivec2(a.x,y),0);
    vec4 r = texelFetch(bedTex,ivec2(a.x+1,y),0);
    vec4 s = texelFetch(bedTex,ivec2(a.x,z),0);
    vec4 t = texelFetch(bedTex,ivec2(a.x+1,z),0);
    return mix(mix(l,r,f.x),mix(s,t,f.x),f.y);
}
vec4 underfoot(vec2 xz) {
    vec2 st = vec2(clamp(xz.x/16.0+0.5,0.0011,0.9989),fract(xz.y/24.0));
    return filterbed(st);
}
vec4 filtersoft(vec2 uv) {
    vec2 q = uv*vec2(512.0,160.0)-vec2(0.5);
    ivec2 a = ivec2(floor(q));
    vec2 f = fract(q);
    int y = a.y;
    int z = a.y+1;

    vec4 l = texelFetch(softTex,ivec2(a.x,y),0);
    vec4 r = texelFetch(softTex,ivec2(a.x+1,y),0);
    vec4 s = texelFetch(softTex,ivec2(a.x,z),0);
    vec4 t = texelFetch(softTex,ivec2(a.x+1,z),0);
    return mix(mix(l,r,f.x),mix(s,t,f.x),f.y);
}
vec4 filtergarden(vec2 uv) {
    vec2 q = uv*vec2(1024.0,320.0)-vec2(0.5);
    ivec2 a = ivec2(floor(q));
    vec2 f = fract(q);
    int y = a.y;
    int z = a.y+1;

    vec4 l = texelFetch(gardenTex,ivec2(a.x,y),0);
    vec4 r = texelFetch(gardenTex,ivec2(a.x+1,y),0);
    vec4 s = texelFetch(gardenTex,ivec2(a.x,z),0);
    vec4 t = texelFetch(gardenTex,ivec2(a.x+1,z),0);
    return mix(mix(l,r,f.x),mix(s,t,f.x),f.y);
}
vec4 atlas(float kind, vec2 uv, float footprint) {
    vec2 coord = vec2(96.0*kind,0.0)+uv*vec2(96.0,320.0);
    if (kind>=6.0) {
        float i = kind-6.0;
        vec2 cell = vec2(residue(i,2.0),floor(i*0.5));
        coord = vec2(576.0,0.0)+(cell+vec2(uv.x,1.0-uv.y))*vec2(224.0,160.0);
    }
    vec2 st = clamp(coord,vec2(1.01),vec2(1022.99,318.99))/vec2(1024.0,320.0);
    if (footprint<0.91) { return filtergarden(st); }
    if (footprint>1.97) { return filtersoft(st); }
    return mix(filtergarden(st),filtersoft(st),smoothstep(0.91,1.97,footprint));
}
vec4 filterlight(vec2 uv) {
    vec2 q = uv*vec2(432.0,864.0)-vec2(0.5);
    ivec2 a = ivec2(floor(q));
    vec2 f = fract(q);
    int y = a.y;
    int z = a.y+1;
    if (y<0) { y=863; }
    if (z>=864) { z=0; }
    vec4 l = texelFetch(lightTex,ivec2(a.x,y),0);
    vec4 r = texelFetch(lightTex,ivec2(a.x+1,y),0);
    vec4 s = texelFetch(lightTex,ivec2(a.x,z),0);
    vec4 t = texelFetch(lightTex,ivec2(a.x+1,z),0);
    return mix(mix(l,r,f.x),mix(s,t,f.x),f.y);
}
vec4 shaft(vec3 p) {
    vec2 floorPoint = p.xz-sun().xz*(p.y/sun().y);
    return filterlight(vec2(clamp(floorPoint.x/12.0+0.5,0.0012,0.9988),fract(floorPoint.y/24.0)));
}

ivec2 tileFor(vec3 ray) {
    vec2 slope = ray.xy/max(0.0001,ray.z);
    return clamp(ivec2(floor(slope*vec2(16.0,16.0)))+ivec2(40,24),ivec2(0),ivec2(79,47));
}

vec3 sky(vec3 ray) {
    float lift = smoothstep(-0.07,0.39,ray.y);
    float v = noise2(ray.xy*3.17)+0.61*noise2(ray.xy*11.7)+0.42*noise2(ray.xy*43.1)+0.27*noise2(ray.xy*117.0);
    float hole = smoothstep(1.37,1.76,v);
    float flare = pow(sat(dot(ray,sun())),8.0);
    return vec3(0.023,0.029,0.009)*(0.57+0.61*v)+vec3(0.731,0.69,0.39)*(0.51+2.7*flare)*lift*hole;
}

vec3 air(vec3 color, float z, vec3 ray) {
    float f = smoothstep(3.91,21.0,z);
    float warm = pow(sat(dot(ray,sun())),6.0);
    float halo = exp(-19.1*sq(ray.y-0.091));
    vec2 slope = ray.xy/max(0.19,ray.z);
    vec2 leaves = vec2(slope.x*11.73+camera().x*0.37,slope.y*17.0);
    float foliage = 0.191+0.331*noise2(leaves)+0.17*noise2(leaves*5.31)+0.091*noise2(leaves*11.7);
    float disk = exp(-43.0*dot(ray.xy-vec2(0.283,0.143),ray.xy-vec2(0.283,0.143)));
    vec3 grove = mix(vec3(0.021,0.037,0.014),vec3(0.227,0.231,0.129),halo*foliage);
    vec3 fog = grove+vec3(0.49,0.371,0.231)*(warm+0.57*disk);
    return mix(color,fog,f);
}
vec3 carpentry(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    ivec2 tile = tileFor(ray);
    for (int g = 0; g < 4; g++) {
        vec4 data = texelFetch(occlusionTex,tile+ivec2(0,1152+48*g),0);
        for (int k = 0; k < 4; k++) {
            uint bits = uint(data[k]);
            for (int l = 0; l < 24; l++) {
                if (bits==0u) { break; }
                uint first = bits & (~bits+1u);
                int slot = int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                int i = 96*g+24*k+slot;
                vec4 center = texelFetch(latticeTex,ivec2(0,i),0);
                vec4 u = texelFetch(latticeTex,ivec2(1,i),0);
                vec4 v = texelFetch(latticeTex,ivec2(2,i),0);
                vec4 w = texelFetch(latticeTex,ivec2(3,i),0);
                vec3 rel = eye-center.xyz;
                vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
                vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
                vec3 extent = vec3(u.w,v.w,w.w);
                vec3 inv = (2.0*step(vec3(0.0),d)-vec3(1.0))/max(abs(d),vec3(0.000001));
                vec3 l1 = (-extent-o)*inv;
                vec3 l2 = (extent-o)*inv;
                vec3 lo = min(l1,l2);
                vec3 hi = max(l1,l2);
                float fromT = max(lo.x,lo.y);
                float toT = min(hi.x,hi.y);
                if (center.w!=1.0) {
                    float f = max(0.0000001,dot(d.xy,d.xy));
                    float t = -dot(o.xy,d.xy)/f;
                    vec2 q = o.xy+t*d.xy;
                    float disc = (u.w*u.w-dot(q,q))/f;
                    if (disc<0.0) { continue; }
                    fromT = t-sqrt(disc);
                    toT = t+sqrt(disc);
                }
                float hit = max(fromT,lo.z);
                if (center.w==2.0 && abs(o.z+hit*d.z)>extent.z-extent.x) {
                    float endZ = clamp(o.z+hit*d.z,-extent.z+extent.x,extent.z-extent.x);
                    vec3 off = o-vec3(0.0,0.0,endZ);
                    float at = -dot(off,d);
                    vec3 q = off+d*at;
                    float chord = extent.x*extent.x-dot(q,q);
                    if (chord<0.0) { continue; }
                    hit = at-sqrt(chord);
                }
                if (hit>0.001 && hit<min(best.x,min(toT,hi.z))) {
                    best = vec3(hit,float(i),center.w);
                }
            }
        }
    }
    return best;
}

vec3 cedar(vec3 hit, vec3 p) {
    int i = int(hit.y);
    vec3 rel = p-texelFetch(latticeTex,ivec2(0,i),0).xyz;
    vec4 u = texelFetch(latticeTex,ivec2(1,i),0);
    vec4 v = texelFetch(latticeTex,ivec2(2,i),0);
    vec4 w = texelFetch(latticeTex,ivec2(3,i),0);
    vec3 q = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    vec3 n = u.xyz*q.x+v.xyz*q.y;
    if (hit.z==2.0) { n += w.xyz*(q.z-clamp(q.z,-w.w+u.w,w.w-u.w)); }
    if (hit.z==1.0) {
        vec3 d = abs(q)/vec3(u.w,v.w,w.w);
        n = u.xyz*q.x;
        if (d.y>d.x) { n=v.xyz*q.y; }
        if (d.z>max(d.x,d.y)) { n=w.xyz*q.z; }
    }
    n = normalize(n+vec3(0.00001));
    vec2 st = vec2((q.x+q.y)*19.0,q.z*1.41);
    float t = fbm(st);
    float grain = noise2(vec2(st.x*9.73+2.11*t,st.y*3.71));
    float scar = smoothstep(0.17,0.23,grain+0.23*t);
    float bark = 0.24+0.893*sq(t)+0.83*grain+0.17*scar;
    float rind = smoothstep(0.53,0.77,0.41*t+0.59*noise2(st*vec2(0.23,1.31))-0.17*p.y);
    vec3 wood = mix(vec3(0.047,0.037,0.023),vec3(0.053,0.071,0.017),moss*rind);
    float side = sat(dot(n,sun()));
    float light = shaft(p+vec3(0.0,0.0,walk())).x;
    float ao = 0.21+0.79*smoothstep(0.071,0.47,p.y);
    if (hit.z>=2.0) { wood *= vec3(0.417,0.469,0.293); }
    return wood*ao*bark*(0.41+0.24*n.y+side*0.77+vec3(8.71,6.31,3.13)*light*(0.17+0.83*side));
}
float traceBed(vec3 eye, vec3 ray, float limit) {
    float t = 0.73;
    if (ray.y>0.52) { return limit; }
    float last = 0.0;
    for (int i = 0; i<71; i++) {
        if (t>=limit) { break; }
        vec3 p = eye+t*ray;
        if (p.y>3.39 || abs(p.x)>7.97) { break; }
        float h = p.y-underfoot(p.xz).x;
        if (h<0.0) {
            for (int k = 0; k < 6; k++) {
                float m = 0.5*(t+last);
                vec3 q = eye+m*ray;
                if (q.y>underfoot(q.xz).x) { last=m; } else { t=m; }
            }
            return t;
        }
        last=t;
        t+=max(0.057+0.014*t,h*0.47);
    }
    return limit;
}

vec3 flagstone(vec3 p) {
    vec2 q = p.xz;
    vec4 bed = underfoot(q);
    vec2 e = vec2(0.023,0.0);
    vec3 n = normalize(vec3(underfoot(q-e).x-underfoot(q+e).x,2.0*e.x,underfoot(q-e.yx).x-underfoot(q+e.yx).x));
    float fine = periodic(q+vec2(p.y*0.713,0.0),111.0);
    float grain = periodic(q+vec2(0.0,p.y*0.871),29.0);
    float edges = abs(q.x-bendX(q.y));
    float patches = periodic(q,5.0)+0.63*periodic(q,11.0);
    float green = sat((1.0-bed.y)*moss+bed.z+0.67*smoothstep(1.19,1.51,patches));
    vec3 rock = mix(vec3(0.041,0.027,0.019),vec3(0.131,0.113,0.087),bed.y*bed.w+0.211*grain);
    vec3 turf = vec3(0.037,0.039,0.017)*(0.47+1.69*moss*sq(patches));
    vec3 base = mix(rock,turf,green);
    vec2 r = q*27.0;
    vec2 j = floor(r);
    j.y = residue(j.y,648.0);
    float b = hashCell(j);
    vec2 petal = turn(fract(r)-vec2(0.5),b*41.0);
    float drop = length(petal*vec2(1.39,2.27));
    float drifted = 0.069+0.477*exp(-7.91*abs(edges-1.17))+0.097*smoothstep(1.47,2.11,edges);
    float fallen = smoothstep(0.49,0.89,n.y)*(1.0-smoothstep(0.31,0.63,drop))*step(b,petals*drifted);
    base = mix(base,vec3(0.387,0.207,0.317),fallen);
    float spot = shaft(p).x;
    float light = sat(dot(n,sun()));
    float contact = smoothstep(0.101,0.437,length(vec2(edges-2.18,3.0*fract(p.z/3.0+0.5)-1.5)));
    float ao = 0.19+0.81*contact;
    return base*(0.39+0.69*grain+0.51*fine)*ao*(0.57+0.471*n.y+vec3(8.17,6.39,3.71)*light*spot);
}
vec4 arbor(vec3 eye, vec3 ray, vec3 back, float limit) {
    ivec2 tile = tileFor(ray);
    vec3 color = vec3(0.0);
    float remaining = 1.0;
    float depth = 0.0;
    for (int g = 0; g < 24; g++) {
        if (remaining<0.013 || float(g)-1.717>=limit*ray.z) { break; }
        vec4 data = texelFetch(occlusionTex,tile+ivec2(0,g*48),0);
        for (int k = 0; k < 4; k++) {
            uint bits = uint(data[k]);
            for (int j = 0; j<24; j++) {
                if (bits==0u || remaining<0.013) { break; }
                uint first = bits & (~bits+1u);
                int slot = int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                int i = g*96+24*k+slot;
                vec4 root = texelFetch(sprigsTex,ivec2(0,i),0);
                vec4 axis = texelFetch(sprigsTex,ivec2(1,i),0);
                vec3 rel = root.xyz-eye;
                float denom = ray.z-axis.z*ray.x;
                if (denom<=0.012) { continue; }
                float d = (rel.z-axis.z*rel.x)/denom;
                if (d<=0.017 || d>=limit) { continue; }
                vec2 delta = d*ray.xy-rel.xy;
                float v = delta.y/axis.y;
                if (v<=0.0 || v>=1.0) { continue; }
                vec4 tint = texelFetch(sprigsTex,ivec2(2,i),0);
                float flex = axis.w*v*v+0.019*sin(tint.w+4.71*v)*v;
                float lead = min(0.211,0.41*abs(tint.z));
                float join = smoothstep(0.0,0.039+lead,v);
                flex += tint.z*(1.0-join);
                float u = 0.5+(delta.x-flex)/axis.x;
                if (u<=0.0 || u>=1.0) { continue; }
                float density = 160.0;
                if (root.w<6.0) { density=320.0; }
                float footprint = d*density/(max(0.071,abs(axis.y))*0.82*min(resolution.y,resolution.x*1.24));
                float flowerV = max(0.0,v-lead)/(1.0-lead);
                vec4 leaf = atlas(root.w,vec2(u,flowerV),footprint);
                if (v<lead) {
                    float width = 0.0051+0.003*join;
                    float cover = min(0.017,0.0011*d);
                    float stem = 1.0-smoothstep(width-cover,width+cover,abs(u-0.5)*axis.x);
                    leaf = vec4(0.041,0.032,0.011,1.0)*stem;
                }
                if (leaf.w<=0.001) { continue; }
                vec3 p = eye+ray*d;
                p.z += walk();
                vec4 light = shaft(p);
                float skyLight = 0.39+0.57*light.w+0.47*light.y;
                float wax = 0.61+0.47*u+0.29*tint.y;
                float gain = 0.421;
                if (root.w<6.0) { gain=0.673*(0.671+0.329*smoothstep(1.87,2.73,root.y)); }
                vec3 lit = leaf.rgb*gain*tint.x*(skyLight+vec3(3.71,2.79,1.71)*light.x*wax);
                lit += leaf.rgb*sq(v)*vec3(0.291,0.289,0.227)*sunbeams;
                float fade = 1.0-smoothstep(17.0,22.91,root.z);
                color += remaining*fade*air(lit/leaf.w,d,ray)*leaf.w;
                depth += d*remaining*leaf.w*fade;
                remaining *= 1.0-leaf.w*fade;
            }
        }
    }
    return vec4(color+remaining*back,depth+limit*remaining);
}
// Integrate the illuminated gaps over the depth actually visible
// between leaves. The shaft cross section is fixed in light space.
vec3 sunDust(vec3 eye, vec3 ray, float limit, float jitter) {
    float sum = 0.0;
    vec2 slope = sun().xz/sun().y;
    vec2 origin = eye.xz-eye.y*slope;
    vec2 dir = ray.xz-ray.y*slope;
    for (int j = 0; j < 34; j++) {
        float u = float(j)+0.047*jitter;
        float d = 0.731+u*(0.141+0.00771*u);
        if (d>=limit) { break; }
        vec2 uv = origin+d*dir;
        float h = eye.y+d*ray.y;
        if (h>3.71 || h<0.0) { break; }
        float density = smoothstep(1.89,4.39,d)*(1.0-smoothstep(8.91,13.0,d));
        vec4 lit = shaft(eye+ray*d);
        float dx = uv.x-bendX(uv.y)-0.031;
        float beam = exp(-1.231*dx*dx);
        float w = (0.141+0.01542*u)*density*smoothstep(0.0,0.83,limit-d);
        sum += w*beam*(lit.x+0.037*lit.z)*(0.417+0.83*lit.y);
    }
    float lobe = 0.27+1.741*pow(sat(dot(ray,sun())),3.0);
    return vec3(1.0,0.693,0.411)*sum*sq(sunbeams)*lobe*0.487;
}

vec3 falling(vec3 origin, vec3 ray, float limit, vec3 back) {
    vec3 color = back;
    float t = clockPhase();
    for (int k = 0; k<11; k++) {
        float row = floor(origin.z*0.5)+float(k);
        float id = residue(row,12.0);
        float z = 2.0*(row+0.5)+0.31*sin(t+id);
        float d = (z-origin.z)/ray.z;
        if (d<0.54 || d>limit) { continue; }
        vec3 p = origin+ray*d;
        float x = p.x-bendX(z);
        vec2 st = vec2(2.09*x+0.73*sin(2.0*t+id),1.71*p.y+6.0*fract(time)+0.27*sin(t+id));
        vec2 cell = floor(st);
        cell.y = residue(cell.y,6.0);
        float a = hashCell(cell+vec2(47.0*id,0.0));
        if (a>0.173*petals) { continue; }
        vec2 q = fract(st)-vec2(0.5)-0.29*sin(vec2(613.0,473.0)*a+vec2(t,2.0*t));
        vec2 pt = turn(q,a*317.0+t*2.0);
        float span = length(vec2(pt.x,pt.y*(1.21+1.47*sq(cos(3.0*t+id)))));
        float edge = 0.011+0.0017*d;
        float petal = 1.0-smoothstep(0.029-edge,0.029+edge,span);
        float alpha = petal*smoothstep(0.81,1.91,d)*(1.0-smoothstep(13.7,18.7,d));
        alpha *= smoothstep(0.1,0.57,p.y)*(1.0-smoothstep(2.83,3.17,p.y));
        if (alpha>0.0) {
            color=mix(color,vec3(0.54,0.29,0.413)*(0.67+1.79*shaft(p).x),alpha);
        }
    }
    return color;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec3 hit = carpentry(eye,ray,27.0);
    float ground = traceBed(eye+vec3(0.0,0.0,walk()),ray,hit.x);
    vec3 p = eye+ground*ray;
    vec3 base = vec3(0.0);
    if (ground<hit.x) { base=flagstone(p+vec3(0.0,0.0,walk())); }
    else if (hit.y>=0.0) { base=cedar(hit,p); }
    else { base=sky(ray); }
    base = air(base,ground,ray);
    vec4 leaves = arbor(eye,ray,base,ground);
    vec3 worldEye = eye+vec3(0.0,0.0,walk());
    vec3 col = falling(worldEye,ray,leaves.w,leaves.rgb);
    col += sunDust(worldEye,ray,leaves.w,fract(52.982*fract(dot(floor(uv*resolution),vec2(0.06711056,0.00583715)))));
    return vec4(col,1.0);
}

void main() { fragColor = draw(v_texCoord); }

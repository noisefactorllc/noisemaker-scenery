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
uniform highp sampler2D skyTex;
uniform highp sampler2D sandTex;
uniform highp sampler2D seedTex;
uniform highp sampler2D maskTex;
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

float sweep() { return 6.28318530718*fract(time); }
float bell(float d) { return exp(-d*d); }
float origin() { return 42.0*fract(travel); }
vec3 camera() {
    float t = sweep();
    return vec3(1.471*(approach-0.5)+0.419*cos(t),0.917+1.171*altitude+0.117*sin(2.0*t),origin());
}
vec3 viewRay(vec2 uv) {
    float t = sweep();
    float tall = 1.0-smoothstep(0.731,1.491,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.23*resolution.x);
    p = turn(p,0.017*sin(t));
    vec2 yz = turn(vec2(p.y,1.03-0.291*tall),-0.011-0.057*sin(t*2.0)-0.109*tall);
    vec2 xz = turn(vec2(p.x,yz.y),0.071*cos(t+1.1)+0.041*sin(2.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 west() { return normalize(vec3(0.279,0.039,1.0)); }

float tile(vec2 p, float size) {
    vec2 l = floor(p);
    vec2 f = fract(p);
    f *= f*(vec2(3.0)-2.0*f);
    vec2 a = l-floor(l/size)*size;
    vec2 b = a+vec2(1.0);
    b -= floor(b/size)*size;
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}
float mineral(vec2 p, float size) {
    vec2 v = vec2(p*size/42.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

vec3 sky(vec3 d) {
    float theta = 0.0;
    if (dot(d.xz,d.xz)>0.00000001) { theta = atan(d.x,d.z); }
    float h = sign(d.y)*(sqrt(0.271*0.271+2.916*abs(d.y))-0.271)/1.458;
    vec2 p = vec2(864.0*(sign(theta)*(sqrt(1.183*1.183+7.8343706*abs(theta))-1.183)/3.9171853+1.0)-0.5,clamp(256.0*(h+1.0)-0.5,0.0,510.99));
    vec2 f = fract(p);
    int u = (int(floor(p.x))+1728)%1728;
    int v = (u+1)%1728;
    int j = int(floor(p.y));
    vec3 top = mix(texelFetch(skyTex,ivec2(u,j),0).rgb,texelFetch(skyTex,ivec2(v,j),0).rgb,f.x);
    vec3 low = mix(texelFetch(skyTex,ivec2(u,j+1),0).rgb,texelFetch(skyTex,ivec2(v,j+1),0).rgb,f.x);
    return mix(top,low,f.y);
}

vec4 relief(vec2 p) {
    vec2 q = fract(p/42.0+vec2(0.5,0.0))*768.0-vec2(0.5);
    vec2 f = fract(q);
    ivec2 a = (ivec2(floor(q))+ivec2(768))%ivec2(768);
    ivec2 b = (a+ivec2(1))%ivec2(768);
    return mix(mix(texelFetch(sandTex,a,0),texelFetch(sandTex,ivec2(b.x,a.y),0),f.x),
               mix(texelFetch(sandTex,ivec2(a.x,b.y),0),texelFetch(sandTex,b,0),f.x),f.y);
}
vec3 distantLight(vec3 ray) {
    vec3 ridge = sky(ray);
    float basin = 1.0-smoothstep(-0.131,-0.069,ray.y);
    float haze = 0.21*bell((ray.y+0.039)*19.31);
    return mix(ridge,vec3(0.321,0.171,0.239),sat(basin+haze));
}
vec4 horizon(vec3 eye, vec3 ray) {
    float d = 0.19;
    float lo = d;
    if (ray.y < 0.057) {
        for (int i = 0; i<148; i++) {
            vec3 p = eye+d*ray;
            if ((p.y>1.731 && ray.y>0.0) || d>29.1) { break; }
            float gap = p.y-relief(p.xz).x;
            if (gap<0.0) {
                for (int j = 0; j<8; j++) {
                    float m = 0.5*(lo+d);
                    vec3 r = eye+ray*m;
                    if (r.y<relief(r.xz).x) { d=m; } else { lo=m; }
                }
                p = eye+ray*d;
                // Integrate unresolved iron dust into the broad reflection lobe.
                float pixelWidth = d/(min(resolution.x,resolution.y)*max(0.21,-ray.y));
                float eps = 0.027+0.001*d+min(0.031,pixelWidth*0.31);
                vec2 e = vec2(eps,0.0);
                vec4 data = relief(p.xz);
                float nx = relief(p.xz-e).x-relief(p.xz+e).x;
                float nz = relief(p.xz-e.yx).x-relief(p.xz+e.yx).x;
                float dust = tile(p.xz*41.0,1722.0);
                float grain = tile(p.xz*83.0,3486.0);
                float scatter = smoothstep(0.003,0.039,pixelWidth);
                dust = mix(dust,0.5,0.711*scatter);
                grain = mix(grain,0.5,0.911*scatter);
                vec3 n = normalize(vec3(nx,2.0*eps,nz)+vec3(grain-0.5,0.0,dust-0.5)*0.011);
                vec3 reflected = reflect(ray,n);
                vec3 light = sky(reflected);
                vec3 broad = vec3(0.31,0.201,0.371)*(0.11+0.49*smoothstep(-0.31,0.47,reflected.y));
                broad += vec3(1.19,0.43,0.137)*bell(length(reflected-west())*3.31);
                float metal = 0.431+0.39*scatter;
                light = mix(light/(vec3(1.0)+0.37*light),broad,metal);
                float glint = pow(sat(1.0+dot(ray,n)),3.17);
                vec3 c = vec3(0.039,0.027,0.047)*(0.391+dust);
                c += light*(0.21+0.417*glint)*(0.27+0.73*grain);
                c += vec3(0.871,0.019,0.007)*data.a*charge*sq(dust)*sq(grain);
                float lightRim = 0.57+0.37*dust;
                float nearRidge = smoothstep(0.0,0.711,data.y);
                float scud = mineral(p.xz+vec2(1.371*sin(sweep()),0.0),13.0);
                float veil = sat(0.337+1.17*sq(scud)+0.11*nearRidge);
                c = mix(c,vec3(0.411,0.231,0.319),smoothstep(4.71,27.0,d)*veil);
                c += vec3(0.391,0.271,0.37)*glint*lightRim*nearRidge*sq(scud);
                vec3 spot = vec3(0.0);
                for (int k = 0; k<8; k++) {
                    vec4 seed = texelFetch(seedTex,ivec2(k,0),0);
                    vec4 prop = texelFetch(seedTex,ivec2(k,1),0);
                    vec2 sep = (p.xz-eye.xz-seed.xz)/seed.w;
                    float power = dot(sep-vec2(0.9,0.0),sep-vec2(0.9,0.0));
                    float spark = sq(data.a)*sq(grain)*1.79;
                    float flash = 0.391+0.61*sq(cos(2.0*sweep()+prop.w*27.31));
                    spot += vec3(2.13,0.109,0.027)*exp(-1.91*power)*flash*(0.037+spark)*prop.x;
                }
                c += spot*charge;
                return vec4(mix(c,distantLight(ray),smoothstep(16.0,29.0,d)),d);
            }
            lo = d;
            d += min(1.71,max(0.571*gap,0.031+0.0031*d*d));
        }
    }
    vec3 distant = distantLight(ray);
    return vec4(distant,111.0);
}

vec3 localFrame(vec3 p, float tilt) {
    return vec3(turn(p.xy,tilt),p.z);
}
// Axial ribs and the narrow swept calyx use a single continuous profile.
vec2 profile(vec3 p, float spin) {
    float y = p.y;
    float crest = smoothstep(0.33,1.13,y);
    float neck = sq(crest);
    vec2 q = p.xz-vec2((0.331+0.331*curl)*neck-0.131*crest,0.19*neck);
    float u = sat((y+1.061)/2.191);
    float bearing = 0.0;
    if (dot(q,q)>0.00000001) { bearing = atan(q.x,q.y); }
    float phase = 9.0*bearing+spin+(2.371+3.971*curl)*y+0.371*sin(y*4.91+spin);
    float groove = 0.5+0.5*cos(phase);
    float r = pow(max(0.0,sin(3.14159265*u)),0.79)*(0.987+0.031*y);
    float lobe = r*(0.997-0.131*groove*groove*groove);
    float shell = length(q)-lobe;
    return vec2(max(shell,max(y-1.13,-1.061-y)),groove);
}
vec3 chrome(vec3 p, vec3 ray, vec4 prop, float size, float d) {
    float e = min(0.039,0.00171*d/size);
    vec3 h = vec3(e,0.0,0.0);
    vec3 n = normalize(vec3(
        profile(p+h,prop.y).x-profile(p-h,prop.y).x,
        profile(p+h.yxz,prop.y).x-profile(p-h.yxz,prop.y).x,
        profile(p+h.yzx,prop.y).x-profile(p-h.yzx,prop.y).x)+vec3(0.000001));
    n = localFrame(n,-prop.z);
    float rim = 1.0-sat(dot(n,-ray));
    vec3 r = reflect(ray,n);
    float seam = profile(p,prop.y).y;
    float vein = smoothstep(0.571,0.99,seam);
    float ao = 1.0-0.84*vein;
    vec3 c = sky(r);
    float cloud = fbm(r.xy*6.71+vec2(r.z*4.0));
    float bands = fbm(vec2(r.x*4.11+r.z,23.71*r.y)+vec2(1.39*cloud));
    float lower = 1.0-smoothstep(-0.191,0.011,r.y);
    float skyRim = bell((r.y-0.011+0.191*(bands-0.5))*13.711);
    skyRim *= (0.27+2.471*sq(bands));
    c *= 0.491+1.71*sq(bands+0.11);
    c += vec3(2.271,0.391,0.071)*skyRim*(0.391+0.911*sq(cloud));
    c += lower*vec3(0.061,0.051,0.093)*cloud;
    c += vec3(0.417,0.39,0.571)*sq(cloud)*smoothstep(-0.11,0.391,r.y);
    vec3 silver = vec3(0.871,0.911,1.013);
    vec3 metal = mix(vec3(0.417,0.431,0.571),silver,sat(0.61+rim));
    float line = bell((seam-0.717)*31.31);
    float crack = fbm(p.xy*vec2(127.31,47.31)+vec2(7.91*p.z));
    float pin = pow(sat(crack+0.121),11.17);
    c += vec3(1.21,0.71,1.71)*pin*sq(sat(0.711+r.y));
    c += vec3(0.37,0.031,0.009)*pin*sq(sat(-r.y+0.47));
    float lamp = bell((r.y-0.019)*27.0)*bell((r.x-0.241)*3.0);
    float hot = smoothstep(0.217,0.931,-p.y);
    vec3 red = vec3(3.711,0.046,0.011);
    float voltage = charge*(0.731+0.371*sin(sweep()*3.0+prop.w*31.0));
    vec3 edge = vec3(0.41,0.371,0.571)*sq(sq(rim));
    return c*metal*ao+edge+vec3(1.31,0.417,0.17)*lamp+red*voltage*hot*(line+0.27*vein+1.17*pin);
}
vec4 orchard(vec3 ray, vec4 bg) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 uv = clamp(ivec2(floor((q+vec2(1.0))*vec2(48.0,32.0))),ivec2(0),ivec2(95,63));
    vec4 words = texelFetch(maskTex,uv,0);
    float depth = bg.a;
    vec4 pick = vec4(0.0);
    vec3 point = vec3(0.0);
    float radius = 1.0;
    for (int i = 0; i<4; i++) {
        uint bits = uint(words[i]);
        for (int j = 0; j<20; j++) {
            if (bits==0u) { break; }
            int k = i*20+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
            bits = bits & (bits-1u);
            vec4 pod = texelFetch(seedTex,ivec2(k,0),0);
            float dist = dot(ray,pod.xyz);
            if (dist<0.0 || dist-1.57*pod.w>depth) { continue; }
            vec3 v = (ray*dist-pod.xyz)/pod.w;
            float sqr = 2.31-dot(v,v);
            if (sqr<=0.0) { continue; }
            vec4 prop = texelFetch(seedTex,ivec2(k,1),0);
            if (prop.x<0.001) { continue; }
            vec3 start = localFrame(v,prop.z);
            vec3 dir = localFrame(ray,prop.z);
            float low = -sqrt(sqr);
            float high = min(-low,(depth-dist)/pod.w);
            float t = low;
            float bias = min(0.021,0.0011+0.00019*dist/pod.w);
            for (int s = 0; s<45; s++) {
                if (t>high) { break; }
                float f = profile(start+t*dir,prop.y).x;
                if (f < bias) {
                    for (int b = 0; b<4; b++) {
                        float m = 0.5*(low+t);
                        if (profile(start+m*dir,prop.y).x<bias) { t=m; } else { low=m; }
                    }
                    depth = dist+t*pod.w;
                    point = start+dir*t;
                    radius = pod.w;
                    pick = prop;
                    break;
                }
                low = t;
                t += max(0.0027,f*0.413);
            }
        }
    }
    if (pick.x<=0.0) { return bg; }
    vec3 c = chrome(point,ray,pick,radius,depth);
    float fog = 1.0-exp(-0.0271*max(0.0,depth-6.1));
    c = mix(c,vec3(0.331,0.171,0.291),fog);
    return vec4(c,depth);
}
vec4 draw(vec2 uv) {
    vec3 ray = viewRay(uv);
    vec4 bg = horizon(camera(),ray);
    return orchard(ray,bg);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float shutter;
uniform float lamps;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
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


vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(1.17*(travel-0.5),1.44+0.29*altitude+0.38*approach+0.034*cos(8.0*phase),5.1*approach-0.88);

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.007*sin(4.0*phase));
    vec2 yz = turn(vec2(film.y,0.84),-(0.22+0.065*cos(phase+0.9)));
    vec2 xz = turn(vec2(film.x,yz.y),-(0.11+0.156*(travel-0.5)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 22; g++) {
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 t0g = (lo.xyz-eye)*inv;
        vec3 t1g = (hi.xyz-eye)*inv;
        vec3 entry = min(t0g,t1g);
        vec3 exitT = max(t0g,t1g);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 rel = eye-texelFetch(poseTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(poseTex,ivec2(1,i),0);
            vec4 v = texelFetch(poseTex,ivec2(2,i),0);
            vec4 w = texelFetch(poseTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 extent = vec3(u.w,v.w,w.w);
            vec3 invLocal = vec3(1.0)/(d+vec3(1e-8));
            vec3 m = -o*invLocal;
            vec3 r = abs(invLocal)*extent;
            vec3 a = m-r;
            vec3 b = m+r;
            float nearT = max(a.x,max(a.y,a.z));
            float farT = min(b.x,min(b.y,b.z));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}
vec3 sun() { return normalize(vec3(-0.37,0.41,1.0)); }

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


float floorAt(vec2 p) {
    vec2 pixel = clamp(p/0.084+vec2(319.5,85.5),vec2(0.0),vec2(638.999,510.999));
    ivec2 i = ivec2(floor(pixel));
    vec2 f = fract(pixel);
    return mix(mix(texelFetch(landTex,i,0).r,texelFetch(landTex,i+ivec2(1,0),0).r,f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0).r,texelFetch(landTex,i+ivec2(1,1),0).r,f.x),f.y);
}

float terrain(vec3 eye, vec3 ray, float limit) {
    float d = 0.35;
    float last = 0.0;
    for (int k = 0; k < 60; k++) {
        d = min(d,min(38.0,limit));
        vec3 p = eye+ray*d;
        float h = p.y-floorAt(p.xz);
        if (h < 0.0) {
            for (int i = 0; i < 7; i++) {
                float mid = (last+d)*0.5;
                vec3 pos = eye+ray*mid;
                if (pos.y > floorAt(pos.xz)) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit || d >= 38.0) { break; }
        last = d;
        d += max(0.06+d*0.039,h*0.52);
    }
    return 180.0;
}


vec3 horizon(vec3 eye, vec3 ray, float t) {

    vec2 dir = ray.xy/max(0.12,ray.z);
    vec2 cloudUV = dir*vec2(3.2,9.0)+0.29*vec2(sin(t),cos(t));
    float vapor = fbm(cloudUV);
    vec3 high = vec3(0.021,0.084,0.11);
    vec3 low = vec3(2.14,0.81,0.22);
    vec3 sky = mix(high,low,exp(-18.1*max(0.0,dir.y-0.13*vapor)))*(0.23+1.2*vapor*vapor);
    float glare = length(ray-sun());
    sky += low*(0.66*exp(-4.0*glare)+3.51*exp(-38.0*glare));
    for (int k = 0; k < 4; k++) {
        float f = float(k);
        float farZ = 141.0-27.0*f;
        vec2 a = (eye.xy+dir*(farZ-eye.z))/farZ;
        float x = a.x*(4.1-f*0.44)+61.71*f;
        float peak = fbm(vec2(x,8.23+f));
        float h = (0.054+0.99*sq(peak))*(1.0-0.205*f)*(0.83);
        float below = h-a.y;
        if (below > 0.0) {
            float crag = fbm(vec2(18.0*x,9.0*below+32.0*peak));
            float stone = (0.23+1.01*crag)*exp(-below*4.13);
            sky = mix(vec3(0.17,0.091,0.11)*stone,low,0.016+(3.0-f)*0.098);

        }
    }
    return sky;
}

vec3 ground(vec3 p, vec3 ray, float t, float sunlit) {

    float rough = fbm(p.xz*8.0);
    float joint = abs(fract(p.z*2.21-3.094)-0.5);
    float rim = smoothstep(0.31,0.495,joint);
    float grout = abs(fract(p.x*1.26+0.47*floor(p.z*2.21))-0.5);
    float moisture = sq(noise2(p.xz*vec2(6.1,41.0)));
    vec3 stone = vec3(0.23,0.11,0.061)*rough*(0.55+sunlit);
    vec3 light = mix(vec3(0.11,0.24,0.31),vec3(2.81,1.02,0.12),sq(noise2(vec2(p.x*1.93,1.6))));
    return (stone+light*(0.19+rim)*moisture)*(1.0-smoothstep(0.466,0.5,grout));
}

vec3 objectLight(vec3 p, vec3 ray, vec3 hit, float t, float sunlit) {

    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex,ivec2(0,i),0);
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 rel = p-origin.xyz;
    vec3 q = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    vec3 size = vec3(u.w,v.w,w.w);
    vec3 st = q/size;
    float key = origin.w;

    vec3 edge = size-abs(q);
    vec3 normal = u.xyz*sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sign(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sign(q.z); }


    vec2 wall = vec2(q.x+q.z,p.y);
    float clay = fbm(wall*2.43);
    float grit = noise2(wall*63.8);
    vec2 grid = wall/vec2(1.72,2.21)+vec2(key,0.36);
    vec2 cell = fract(grid)-vec2(0.5);
    float salt = hashCell(floor(grid)+vec2(floor(31.0*key)));
    float crown = length(vec2(cell.x,max(0.0,cell.y-0.092)*1.3));
    float arch = max(crown,-cell.y*0.88);
    float reveal = min(size.x+size.z-abs(q.x)-abs(q.z),size.y-abs(q.y));
    float frame = smoothstep(0.04,0.16,reveal)*step(0.13,salt)*step(abs(normal.y),0.4);
    float crust = noise2(wall*vec2(24.0,1.04));
    vec3 mud = mix(vec3(0.081,0.029,0.019),vec3(0.67,0.26,0.081),clay*crust+0.23*key);
    vec3 color = mud*(0.51+0.81*grit)*(0.21+sunlit*0.64+max(0.0,normal.y));
    color += vec3(0.081,0.11,0.16)*pow(grit,5.0)*(0.29+sq(normal.y));
    if (key > 1.5) {
        float warp = abs(fract(4.7*q.z)-0.5);
        return mix(vec3(0.27,0.018,0.009),vec3(0.78,0.39,0.102),exp(-14.1*warp))*(0.18+grit);
    }
    float edgeGlow = exp(-12.1*abs(arch-0.21));
    color += vec3(0.74,0.27,0.05)*edgeGlow*frame*lamps;
    if (frame > 0.05 && arch < 0.228) {
        vec2 fret = abs(fract(vec2(cell.x+cell.y,cell.x-cell.y)*10.0)-vec2(0.5));
        float screen = smoothstep(0.07,0.18,min(fret.x,fret.y));
        float gate = smoothstep(0.11,0.15,0.48+cell.x-shutter*0.26-salt*0.31);
        color *= 0.16;
        color += vec3(5.71,1.98,0.137)*lamps*gate*screen*frame*salt*smoothstep(0.0,0.06,0.21-arch);
    }
    return color;

}

vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.022*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(0.127,0.124,0.156)*(0.5+vapor),path);

    return color;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec3 hit = trace(eye,ray,180.0);
    float landT = terrain(eye,ray,hit.x);
    float depth = min(hit.x,landT);
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (landT < hit.x) {
        color = ground(p,ray,t,transmission(p));
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));

    } else {
        color = horizon(eye,ray,t);
    }
    return vec4(mist(eye,ray,color,depth,t,hashCell(floor(uv*resolution))),depth);
}

void main() { fragColor = draw(v_texCoord); }

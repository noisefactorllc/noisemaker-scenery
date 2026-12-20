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
uniform float fan;
uniform float sunrise;
uniform float luster;
uniform float chop;
uniform float salinity;
uniform float motes;
uniform float focus;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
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
    return vec3(2.86*(travel-0.5)+1.04*sin(phase*2.0),0.36+0.83*altitude+0.32*sq(sin(phase)),5.47*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.036*sin(2.0*phase+0.41));
    vec2 yz = turn(vec2(film.y,0.88),-(0.086+0.067*fan));
    vec2 xz = turn(vec2(film.x,yz.y),-(-0.23*(travel-0.5)+0.079*sin(phase)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 26; g++) {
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
            // Clip the two bevel families and the sloping termination.
            vec3 face = vec3(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.64+o.z*0.46);
            vec3 rate = vec3(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.64+d.z*0.46);
            vec3 halfSize = vec3(vec2(0.55*extent.x+0.74*extent.z),extent.y-0.31*extent.x);
            vec3 t0 = (-halfSize-face)/(rate+vec3(1e-8));
            vec3 t1 = (halfSize-face)/(rate+vec3(1e-8));
            vec3 ins = min(t0,t1);
            vec3 outs = max(t0,t1);
            nearT = max(nearT,max(ins.x,max(ins.y,ins.z)));
            farT = min(farT,min(outs.x,min(outs.y,outs.z)));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}

vec3 sun() { return normalize(vec3(0.052,0.078+0.103*sunrise,1.0)); }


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

vec3 haze(vec3 ray) {
    float r = length(ray-sun());
    return vec3(0.63,0.39,0.49)+vec3(2.6,0.81,0.27)*exp(-5.1*r);
}

vec3 horizon(vec3 eye, vec3 ray, float t) {
    float h = max(0.0,ray.y);
    float r = length(ray-sun());
    vec3 warm = vec3(1.0,0.388,0.115);
    vec3 col = mix(vec3(0.139,0.121,0.31),haze(ray),exp(-5.3*h));
    vec2 loc = (ray.xy+vec2(0.0,0.033))/max(0.14,ray.z);
    vec2 q = vec2(loc.x,loc.y*4.0)+vec2(0.04*sin(t),0.028*cos(t));
    float mist = fbm(q*3.6+vec2(noise2(q*5.0))*0.38);
    float cirrus = smoothstep(0.39,0.82,mist)*smoothstep(0.023,0.22,h);
    col += vec3(0.49,0.306,0.29)*cirrus*exp(-1.4*h);
    float bands = fbm(q*vec2(4.0,13.0)+vec2(mist*2.7));
    col += warm*(exp(-r*9.0)*1.3+exp(-r*40.0)*5.0);
    col += vec3(8.1,4.7,1.6)*(1.0-smoothstep(0.044,0.046,r));
    col *= 1.0-0.7*smoothstep(0.53,0.86,bands*0.5+mist*0.6);
    for (int k = 0; k < 3; k++) {
        float j = float(k);
        float x = eye.x+ray.x*(215.0-j*58.0-eye.z)/max(ray.z,0.1);
        float terrain = fbm(vec2(x*0.054,19.2*j+0.4));
        float level = (0.044+0.21*terrain-0.019*j)*(0.35+0.8*smoothstep(0.02,0.57,abs(loc.x)));
        vec3 rock = mix(vec3(0.042,0.046,0.13),haze(ray),0.68-0.24*j);
        rock += warm*0.26*exp(-abs(level-h)*87.0)*terrain;
        col = mix(col,rock,smoothstep(-0.001,0.001,level-h));
    }
    return col;
}

// The transmitted path length is the thickness of the clipped prism.
vec3 crystal(vec3 p, vec3 ray, vec3 hit, float t) {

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

    float cut = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    float tip = q.y+q.x*0.64+q.z*0.46;
    if (size.y-0.31*size.x-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = sign(tip)*normalize(v.xyz+0.64*u.xyz+0.46*w.xyz);
    }

    float facing = abs(dot(ray,normal));
    vec3 refl = reflect(ray,normal);
    float fresnel = sq(sq(1.0-facing));
    float grain = fbm(vec2((q.x+q.z*0.33)*22.0,q.y*0.8)+vec2(key*73.0));
    float fault = fbm(vec2(q.x+q.z*0.4,q.y*3.6+q.x*1.2)+vec2(key*33.0));
    float seam = abs(fract(6.0*fault+q.y*1.7)-0.5);
    float lamina = mix(0.21,1.96,smoothstep(0.24,0.8,grain));
    vec3 tint = exp(-vec3(2.75,1.06,0.41)*hit.z*lamina);
    float gleam = max(0.0,dot(normal,sun()));
    vec3 light = vec3(0.034,0.061,0.134)*lamina*lamina;
    light += vec3(0.72,0.45,0.28)*gleam;
    light += vec3(0.19,0.74,1.07)*tint*(0.17+0.67*grain);
    light *= 0.28+0.82*fault+0.3*smoothstep(0.25,0.48,seam);
    // Transmitted horizon and solar dispersion through variable thickness.
    vec3 inside = refract(ray,normal,0.672);
    float distanceInSalt = min(3.6,hit.z);
    vec3 bent = normalize(ray+distanceInSalt*0.36*(inside-ray));
    float alignment = length(bent-sun());
    vec3 caustic = exp(-71.0*abs(vec3(alignment)-vec3(0.036,0.054,0.071)));
    float layers = smoothstep(0.33,0.91,fault+0.17*grain);
    light += haze(bent)*mix(vec3(0.61,0.36,0.31),tint,0.74)*(0.19+0.71*layers);
    light += vec3(1.67,1.13,1.24)*caustic*(0.43+grain)*luster;
    light += vec3(1.61,0.83,0.51)*(0.39+grain)*exp(-37.0*seam)*smoothstep(0.26,0.57,fault);
    vec3 reflected = mix(vec3(0.024,0.083,0.17),haze(refl),exp(-abs(refl.y)*8.7));
    reflected += vec3(6.8,3.5,1.4)*exp(-23.0*length(refl-sun()));
    float rim = exp(-max(0.0,edge.x+abs(cut))*70.0)+exp(-max(0.0,edge.z+abs(cut))*70.0);
    light += reflected*(0.028+0.69*fresnel+rim*0.72);
    float pulse = 0.5+0.5*cos(t*2.0-1.8*p.y+key*8.0+0.3*fault);
    light += vec3(0.18,0.78,0.94)*luster*(0.17+sq(pulse))*(rim+exp(-seam*43.0)*0.27+0.08*tint.g);
    light += vec3(1.6,0.43,0.12)*exp(-p.y*1.48)*tint.r;
    light *= vec3(0.27,0.38,0.56)+vec3(0.96,0.76,0.58)*transmission(p);
    return light*mix(0.38,1.0,smoothstep(0.0,0.96,p.y));
}

vec3 distant(vec3 eye, vec3 ray, vec3 hit, float t) {
    if (hit.y < 0.0) { return horizon(eye,ray,t); }
    vec3 p = eye+ray*hit.x;
    float fog = exp(-hit.x*(0.008+0.026*exp(-0.72*max(0.0,p.y))));
    return mix(haze(ray),crystal(p,ray,hit,t),fog);
}

float brine(vec2 q) {
    vec2 id = floor(q);
    vec2 f = fract(q);
    float nearD = 8.0;
    float nextD = 8.0;
    for (int i = -1; i <= 1; i++) {
        for (int j = -1; j <= 1; j++) {
            vec2 v = vec2(float(i),float(j));
            vec2 d = v+vec2(0.2)+0.6*vec2(hashCell(v+id),hashCell(v+id+vec2(7.0,51.0)))-f;
            float r = dot(d,d);
            nextD = min(nextD,max(r,nearD));
            nearD = min(r,nearD);
        }
    }
    return sqrt(nextD)-sqrt(nearD);
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float floorT = min(210.0,eye.y/max(0.00001,-ray.y));
    vec3 hit = trace(eye,ray,floorT);
    if (hit.y >= 0.0 || floorT >= 210.0) {
        return vec4(distant(eye,ray,hit,t),hit.x);
    }
    vec3 p = eye+ray*floorT;
    vec2 q = p.xz*vec2(1.6,8.4);
    vec2 off = vec2(sin(t),cos(t));
    float swell = fbm(q*0.63+off);
    float ripple = noise2(q*3.1+off*2.0+vec2(swell));
    float wind = chop*(0.21+0.61*exp(-floorT*0.08));
    vec3 normal = normalize(vec3((swell-0.5)*0.108*wind,1.0,(ripple+swell-1.0)*0.146*wind));
    vec3 reflected = reflect(ray,normal);
    reflected.y = max(0.002,reflected.y);
    vec3 mirror = distant(p,reflected,trace(p,reflected,210.0),t);
    float spec = exp(-length(reflected-sun())*71.0);
    float mineral = fbm(p.xz*2.74);
    float crust = brine(p.xz*0.72+vec2(0.1*mineral));
    float line = 1.0-smoothstep(0.025,0.083,crust+0.175*(0.55-mineral));
    float salt = sat(line+smoothstep(0.57,0.78,mineral))*exp(-floorT*0.063)*salinity;
    vec3 ground = mix(vec3(0.005,0.021,0.046),vec3(0.16,0.41,0.53),sq(mineral));
    vec3 color = mix(ground,mirror,0.28+0.71*sq(1.0+ray.y));
    vec3 foam = mix(vec3(0.11,0.19,0.33),vec3(1.1,0.68,0.47),ripple);
    color = mix(color,foam,salt)+vec3(4.7,1.92,0.53)*spec;
    float distanceFade = exp(-0.091*floorT);
    float tide = noise2(p.xz*2.41+off*0.34);
    float sparkle = smoothstep(0.63,0.91,noise2(p.xz*64.0));
    float lightNet = brine(p.xz*1.24+vec2(0.19*tide));
    color += vec3(1.71,0.89,0.44)*distanceFade*exp(-76.0*lightNet)*luster;
    color += vec3(1.14,1.11,1.26)*sparkle*sat(1.6*salt);
    float direct = transmission(p);
    color *= 0.66+0.34*direct;
    color += vec3(0.94,0.49,0.18)*salt*(0.18+0.64*ripple)*direct;
    return vec4(color,floorT);
}

void main() { fragColor = draw(v_texCoord); }

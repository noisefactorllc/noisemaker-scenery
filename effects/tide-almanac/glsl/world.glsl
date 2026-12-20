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
uniform float heave;
uniform float wash;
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
    return vec3(4.1*(travel-0.5),1.74+0.7*(altitude-0.5),4.3*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    vec2 yz = turn(vec2(film.y,1.09),-(0.085+0.027*(altitude-0.5)));
    vec2 xz = turn(vec2(film.x,yz.y),0.22*(travel-0.5));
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
vec3 sun() { return normalize(vec3(-0.49,0.143,1.0)); }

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
    vec2 slope = ray.xy/max(0.15,ray.z);
    float h = max(0.0,ray.y);
    float radius = length(ray-sun());
    vec2 q = vec2(slope.x,1.8*slope.y)*2.4+vec2(0.26*cos(t),0.19*sin(t));
    float vapor = fbm(q+vec2(fbm(q*1.36)*1.25));
    float edge = fbm(q*vec2(2.6,8.3)+vec2(vapor*1.54));
    float cloud = smoothstep(0.39,0.77,vapor*0.77+edge*0.35);
    vec3 color = mix(vec3(0.00471,0.03294,0.08784),vec3(0.25412,0.52518,0.54776),exp(-4.1*h));
    color = mix(color,color*0.31+vec3(1.37,1.12286,0.84886)*(0.24+0.38*edge)*exp(-3.8*radius),cloud);
    color += vec3(1.37,1.12286,0.84886)*(0.66*exp(-5.1*radius)+1.6*exp(-22.0*radius)+5.0*(1.0-smoothstep(0.03,0.03+0.002,radius)))*(1.0-0.64*cloud);

    vec2 index = vec2(floor(382.0*slope.x),floor(382.0*slope.y));
    float seed = hashCell(index);
    vec2 site = fract(382.0*slope)-vec2(0.5);
    float star = smoothstep(0.975,1.0,seed)*exp(-13.0*dot(site,site));
    color += vec3(0.53,0.72,1.0)*star*(0.72+0.28*cos(t*3.0+seed*93.0));

    vec2 orbit = (slope-vec2(-0.21,0.294))/0.196;
    float edgeD = length(orbit);
    float heightD = sqrt(max(0.0,1.0-dot(orbit,orbit)));
    float lunar = fbm(orbit*3.8+vec2(0.21*heightD));
    float incidence = max(0.0,dot(vec3(orbit,heightD),normalize(vec3(-0.72,0.39,0.4))));
    vec3 maria = vec3(1.37,1.12286,0.84886)*(0.21+0.87*lunar)*incidence+vec3(0.00471,0.03294,0.08784)*(0.32+0.54*lunar);
    color = mix(color,maria,(1.0-smoothstep(0.989,1.0,edgeD))*(1.0-0.47*cloud));
    color += vec3(1.37,1.12286,0.84886)*0.19*exp(-8.0*abs(edgeD-1.0));

    vec2 rings = turn(slope-vec2(-0.21,0.294),-0.37);
    float ring = length(rings*vec2(1.0,5.7));
    if (rings.y < 0.0 || edgeD > 1.0) {
        color += vec3(0.52,0.87,1.0)*wash*smoothstep(0.24,0.31,ring)*(1.0-smoothstep(0.44,0.48,ring))*(0.7+0.31*cos(301.0*ring));
    }

    // Reproject the mountain profiles at their own distances.
    for (int i = 0; i < 4; i++) {
        float j = float(i);
        float x = eye.x+slope.x*(187.0-j*43.0-eye.z);
        vec2 m = vec2(x*0.054,71.21*j);
        float rock = fbm(m);
        float ridge = (0.022+0.33*rock-0.04*j)*0.49;
        float top = ridge-slope.y;
        float snow = smoothstep(0.47,0.73,rock+0.23*noise2(m*6.3)-1.72*max(top,0.0));
        vec3 peak = mix(vec3(0.01631,0.02761,0.06275),vec3(0.25412,0.52518,0.54776),0.79-0.193*j);
        peak += vec3(1.37,1.12286,0.84886)*(snow*0.44+0.08)*exp(-max(0.0,top)*13.0)*(0.4+0.6*edge);
        peak += vec3(1.37,1.12286,0.84886)*0.32*exp(-radius*7.0);
        color = mix(color,peak,smoothstep(-0.001,0.001,top));
    }
    return color;
}

vec3 ground(vec3 p, vec3 ray, float t, float sunlit) {
    float e = 0.073;
    vec2 off = vec2(e,0.0);
    vec3 normal = normalize(vec3(floorAt(p.xz-off)-floorAt(p.xz+off),2.0*e,
                                 floorAt(p.xz-off.yx)-floorAt(p.xz+off.yx)));
    float vein = fbm(p.xz*1.8+vec2(9.63));
    float grain = fbm(p.xz*34.0+vec2(vein*0.91));
    float bank = smoothstep(0.09,0.92,p.y+vein-0.33);
    float lambert = sat(dot(normal,sun())+0.46*(grain-0.45));
    float glaze = max(0.0,dot(reflect(ray,normal),sun()));
    float rough = 0.21+0.76*grain;
    vec3 base = mix(vec3(0.01631,0.02761,0.06275),vec3(0.0949,0.176,0.20533),sat(1.3*vein+0.39*bank-0.39));
    vec3 color = base*rough*(0.29+sunlit*lambert*1.67);
    color += vec3(1.37,1.12286,0.84886)*sunlit*pow(glaze,51.0)*sq(grain);

    return color;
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

    float cut = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    float tip = q.y+q.x*0.64+q.z*0.46;
    if (size.y-0.31*size.x-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = sign(tip)*normalize(v.xyz+0.64*u.xyz+0.46*w.xyz);
    }

    float facing = abs(dot(ray,normal));
    float diffuse = sat(dot(normal,sun()));
    float fresnel = sq(sq(1.0-facing));
    float spec = max(0.0,dot(reflect(ray,normal),sun()));
    float anchor = sat((p.y-floorAt(p.xz))*1.7);

    vec2 face = vec2(q.x+0.69*q.z,q.y+0.42*q.z);
    float vein = fbm(face*vec2(4.1,2.0)+vec2(key*11.0));
    float grain = fbm(face*vec2(23.0,16.0)+vec2(vein*2.7));
    float light = (0.21+0.83*diffuse*sunlit)*(0.41+0.59*anchor);
    float rim = 0.13+0.87*fresnel;
    float rhythm = 0.5+0.5*cos(t*2.0+key*5.0-1.4*p.y);
    vec3 base = mix(vec3(0.01631,0.02761,0.06275),vec3(0.0949,0.176,0.20533),smoothstep(0.27,0.71,vein));
    vec3 color = base*light*(0.29+1.12*grain);

    float beds = sin(58.0*p.y+vein*19.0+3.0*grain);
    float fractures = smoothstep(0.34,0.52,abs(vein+grain*0.43-0.62));
    float flake = smoothstep(0.1,0.86,grain+0.12*beds);
    color *= 0.51+0.87*flake+0.43*fractures;
    color += vec3(1.37,1.12286,0.84886)*(0.18+0.72*sunlit)*rim*sq(grain)*0.59;
    color += vec3(0.0949,0.176,0.20533)*sat(normal.y)*flake*sunlit;

    color += vec3(0.13,0.46,0.52)*exp(-4.7*abs(p.y-0.32))*(0.26+grain);
    color += vec3(1.37,1.12286,0.84886)*pow(spec,19.0)*vein;

    return color*(0.23+0.77*anchor);

}

vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {
    float path = min(depth,60.0);
    float mass = 0.0;
    float shafts = 0.0;
    float alignment = exp(-4.7*length(ray-sun()));
    vec2 breeze = vec2(sin(t),cos(t))*0.52;
    for (int j = 0; j < 10; j++) {
        vec3 p = eye+ray*(path*(float(j)+offset)*0.1);
        float f = 0.28+0.88*noise2(p.xz*0.21+vec2(0.26*p.y)+breeze);
        float fog = (0.31+0.93*exp(-abs(p.y-0.84)*0.73))*f;
        mass += fog;
        shafts += fog*transmission(p);
    }
    float density = 0.018*path*(0.25+veil)*0.1;
    float tau = mass*density;
    vec3 inscatter = vec3(0.25412,0.52518,0.54776)*(0.41+0.76*shafts/max(0.001,mass));
    inscatter += vec3(1.37,1.12286,0.84886)*(0.14+alignment*1.68)*(shafts*0.096);
    return mix(col,inscatter,1.0-exp(-tau))+vec3(1.37,1.12286,0.84886)*alignment*shafts*0.013*min(1.0,path*0.12);
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float level = 0.065;
    float waterT = min(180.0,(eye.y-level)/max(0.0001,-ray.y));
    vec3 hit = trace(eye,ray,waterT);
    float landT = terrain(eye,ray,hit.x);
    float depth = min(hit.x,landT);
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (landT < hit.x) {
        color = ground(p,ray,t,transmission(p));
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (waterT < 180.0) {
        vec2 flow = vec2(cos(t*2.0),sin(t*2.0));
        float eddy = fbm(p.xz*vec2(3.2,5.0)+flow);
        float current = noise2(p.xz*vec2(8.0,23.0)+flow*1.1+vec2(eddy*2.3));
        vec3 up = normalize(vec3((eddy-0.5)*0.21,1.0,(current-0.5)*0.16));
        vec3 bounce = reflect(ray,up);
        bounce.y = max(0.002,bounce.y);
        bounce = normalize(bounce);
        vec3 rh = trace(p,bounce,65.0);
        vec3 reflection = vec3(0.25412,0.52518,0.54776)+vec3(1.37,1.12286,0.84886)*0.87*exp(-9.0*length(bounce-sun()));
        if (rh.y > -0.5) {
            vec3 rp = p+bounce*rh.x;
            reflection = mix(objectLight(rp,bounce,rh,t,transmission(rp)),reflection,1.0-exp(-0.035*rh.x));
        }
        float rim = exp(-62.0*abs(level-floorAt(p.xz)));
        color = mix(vec3(0.009,0.058,0.046),reflection,0.17+0.69*sq(1.0+ray.y));
        color += vec3(1.37,1.12286,0.84886)*(0.14*rim*current+exp(-length(bounce-sun())*39.0)*transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    return vec4(mist(eye,ray,color,depth,t,hashCell(floor(uv*resolution))),depth);
}

void main() { fragColor = draw(v_texCoord); }

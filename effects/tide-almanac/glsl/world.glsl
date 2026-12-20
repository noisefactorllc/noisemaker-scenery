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
    float phase = 6.28318530718*fract(time);
    return vec3(1.41*(travel-0.5),0.71+0.84*altitude+0.28*sin(3.0*phase)*wash,3.4*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.036*sin(2.0*phase));
    vec2 yz = turn(vec2(film.y,0.85),-(0.114-0.071*altitude));
    vec2 xz = turn(vec2(film.x,yz.y),-(0.28*(travel-0.5)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 20; g++) {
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

            // Clip both sloped pairs of faces of the hexagonal prism.
            for (int j = 0; j < 2; j++) {
                vec2 n = vec2(0.8660254,float(j)-0.5);
                float id = 1.0/(dot(n,d.xz)+1e-8);
                float c0 = -dot(n,o.xz)*id;
                nearT = max(nearT,c0-extent.z*abs(id));
                farT = min(farT,c0+extent.z*abs(id));
            }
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

    vec2 orbit = (slope-vec2(0.21,0.247))/0.283;
    float edgeD = length(orbit);
    float heightD = sqrt(max(0.0,1.0-dot(orbit,orbit)));
    float lunar = fbm(vec2(orbit.x*2.71,orbit.y*31.0+heightD*3.64));
    float incidence = max(0.0,dot(vec3(orbit,heightD),normalize(vec3(0.91,0.11,-0.19))));
    vec3 maria = vec3(1.37,1.12286,0.84886)*(0.21+0.87*lunar)*incidence+vec3(0.00471,0.03294,0.08784)*(0.32+0.54*lunar);
    color = mix(color,maria,(1.0-smoothstep(0.989,1.0,edgeD))*(1.0-0.23*cloud));
    color += vec3(1.37,1.12286,0.84886)*(0.19+incidence*3.26)*exp(-81.0*abs(edgeD-1.0));

    vec2 rings = turn(slope-vec2(0.21,0.247),0.15);
    float ring = length(rings*vec2(1.0,5.7));
    if (rings.y < 0.0 || edgeD > 1.0) {
        color += vec3(0.52,0.87,1.0)*wash*smoothstep(0.33,0.39,ring)*(1.0-smoothstep(0.58,0.66,ring))*(0.7+0.31*cos(301.0*ring));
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


    float bevel = min(size.z-abs(q.z),size.z-dot(abs(q.xz),vec2(0.8660254,0.5)));
    vec2 uv = vec2(q.x+q.z,p.y+q.z*0.71);
    float flow = fbm(uv*vec2(14.11,3.84));
    float pores = noise2(uv*91.0);
    float crown = smoothstep(0.0,0.021,size.y-q.y);
    float wet = exp(-2.1*abs(p.y-0.24));
    vec3 rock = mix(vec3(0.003,0.008,0.014),vec3(0.041,0.071,0.092),sq(flow));
    rock += vec3(0.21,0.144,0.009)*smoothstep(0.54,0.91,flow)*smoothstep(1.0,3.6,p.y);
    rock += vec3(0.11,0.21,0.34)*(1.0-crown+exp(-42.0*bevel))*pores;
    rock += vec3(0.41,0.63,0.68)*wet*pow(0.58*pores+0.54*flow,5.0)*wash;
    return rock*(0.36+0.77*sunlit);

}

vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.019*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(0.13,0.24,0.37)*(0.5+vapor),path);

    return color;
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

        vec2 tide = vec2(cos(t),sin(t));
        float gust = fbm(p.xz*vec2(1.11,3.02)+tide);
        float foam = noise2(p.xz*vec2(4.7,24.0)+vec2(4.4*gust));
        float base = sin(3.17*p.z+1.71*p.x-4.0*t+2.11*gust);
        float crest = smoothstep(0.59,1.14,base)*sq(gust+0.19);
        float shore = exp(-0.51*abs(p.x-2.21*sin(p.z*0.41)+0.54+0.21*p.z));
        float breakers = smoothstep(0.63,1.06,foam*0.61+crest*wash+(0.31+0.67*wash)*shore);
        vec3 up = normalize(vec3(0.18*(foam-0.5),1.0,0.61*(gust-0.5)+0.11*base));
        vec3 r = reflect(ray,up);
        vec3 reflected = vec3(0.14,0.26,0.44)*exp(-7.0*abs(r.y));
        if (r.x < 0.0) {
            vec3 rh = trace(p,r,24.0);
            if (rh.y > -0.5) { reflected = objectLight(p+r*rh.x,r,rh,t,1.0); }
        }
        color = vec3(0.001,0.084,0.117)*(0.27+gust+1.8*crest)+reflected*sq(1.0+ray.y);
        color += vec3(0.71,0.94,1.13)*(breakers+0.11*pow(foam,6.0));

    } else {
        color = horizon(eye,ray,t);
    }
    return vec4(mist(eye,ray,color,depth,t,hashCell(floor(uv*resolution))),depth);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float spread;
uniform float twist;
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
    return vec3(1.42*sin(phase)+0.57*(travel-0.5),1.21+0.74*altitude,3.26*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.043*sin(phase));
    vec2 yz = turn(vec2(film.y,0.74),-(0.13+0.27*spread));
    vec2 xz = turn(vec2(film.x,yz.y),-(-0.33*sin(phase)+0.11*cos(2.0*phase)));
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
            vec3 a = o/extent;
            vec3 b = d/extent;
            float scale = 1.0/dot(b,b);
            float mid = -dot(a,b)*scale;
            vec3 foot = a+b*mid;
            float r2 = 1.0-dot(foot,foot);
            if (r2 <= 0.0) { continue; }
            float halfT = sqrt(r2*scale);
            float nearT = mid-halfT;
            float farT = mid+halfT;
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}
vec3 sun() { return normalize(vec3(0.23,0.24,1.0)); }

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
    vec3 high = vec3(0.029,0.061,0.044);
    vec3 low = vec3(1.11,0.86,0.43);
    vec3 sky = mix(high,low,exp(-4.7*max(0.0,dir.y-0.13*vapor)))*(0.23+1.2*vapor*vapor);
    float glare = length(ray-sun());
    sky += low*(0.66*exp(-4.0*glare)+3.51*exp(-38.0*glare));
    for (int k = 0; k < 4; k++) {
        float f = float(k);
        float farZ = 141.0-27.0*f;
        vec2 a = (eye.xy+dir*(farZ-eye.z))/farZ;
        float x = a.x*(4.1-f*0.44)+61.71*f;
        float peak = fbm(vec2(x,8.23+f));
        float h = (0.054+0.99*sq(peak))*(1.0-0.205*f)*(1.73);
        float below = h-a.y;
        if (below > 0.0) {
            float crag = fbm(vec2(18.0*x,9.0*below+32.0*peak));
            float stone = (0.23+1.01*crag)*exp(-below*4.13);
            sky = mix(vec3(0.016,0.062,0.041)*stone,low,0.016+(3.0-f)*0.098);

        }
    }
    return sky;
}

vec3 ground(vec3 p, vec3 ray, float t, float sunlit) {

    vec2 d = vec2(0.081,0.0);
    vec3 norm = normalize(vec3(floorAt(p.xz-d)-floorAt(p.xz+d),0.162,floorAt(p.xz-d.yx)-floorAt(p.xz+d.yx)));
    float fine = fbm(p.xz*13.9);
    float field = fbm(p.xz*1.86);
    float light = max(0.0,dot(norm,sun()))*sunlit;
    float glare = pow(max(0.0,dot(reflect(ray,norm),sun())),14.0);
    vec3 soil = mix(vec3(0.029,0.016,0.009),vec3(0.33,0.41,0.036),smoothstep(0.29,0.76,field));
    return soil*(0.3+1.8*fine*fine)*(0.24+1.22*light)+vec3(0.36)*glare*fine*sunlit;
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

    vec3 grad = st/size;
    vec3 normal = normalize(grad.x*u.xyz+grad.y*v.xyz+grad.z*w.xyz);

    float u0 = dot(ray,normal);
    float rim = sq(1.0-abs(u0));
    vec2 wood = vec2(p.x+p.z+0.16*p.y+0.29*sin(p.y*2.17),p.y);
    float glaze = fbm(wood*vec2(4.91,1.93));
    float fold = noise2(wood*vec2(43.1,1.02)+vec2(4.2*glaze));
    vec3 bronze = mix(vec3(0.013,0.064,0.047),vec3(0.57,0.13,0.034),smoothstep(0.39,0.63,glaze));
    if (key >= 1.0) {
        float vein = st.x/(1.34+st.y);
        fold = 0.56+0.31*sin(31.0*vein+2.13*glaze)+0.21*fold;
        bronze = mix(vec3(0.19,0.047,0.013),vec3(1.61,0.54,0.16),fold*glaze);
        normal = normalize(normal+u.xyz*0.46*(fold-0.5)-v.xyz*0.29*st.y);
    }
    float shine = pow(sat(dot(reflect(ray,normal),sun())),13.1);
    vec3 col = bronze*(0.22+0.84*sunlit)*(0.31+fold+1.27*rim);
    return col+vec3(3.71,1.91,0.86)*shine*(0.23+sunlit)*glaze;

}

vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.031*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(0.19,0.21,0.13)*(0.5+vapor),path);

    float shaft = 0.0;
    for (int i = 0; i < 7; i++) {
        float d = (float(i)+offset)*min(17.0,depth)/7.0;
        shaft += transmission(eye+ray*d);
    }
    color += vec3(0.71,0.37,0.14)*shaft*exp(-4.18*length(ray-sun()))*path;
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
    float dither = hashCell(floor(uv*resolution));
    return vec4(mist(eye,ray,color,depth,t,dither),depth);
}

void main() { fragColor = draw(v_texCoord); }

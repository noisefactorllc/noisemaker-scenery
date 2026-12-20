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
uniform float curl;
uniform float pulse;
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
    return vec3(0.69*sin(phase*2.0)+0.91*(travel-0.5),0.57+0.67*altitude,1.16*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.038*cos(phase*2.0));
    vec2 yz = turn(vec2(film.y,0.76),-(0.184+0.079*sin(phase)));
    vec2 xz = turn(vec2(film.x,yz.y),-(0.21*cos(phase*2.0+1.11)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 14; g++) {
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
vec3 sun() { return normalize(vec3(0.036,0.12,1.0)); }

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


float grotto(vec3 p) {
    float u = p.z*0.1745329252+6.28318531*fract(time);
    vec2 q = vec2(p.x-0.76*sin(u*2.0),p.y-0.87);
    float arch = length(q*vec2(0.78,1.0));
    float flute = 0.39*cos(q.x*2.14+5.0*u)+0.21*sin(2.84*q.y-9.0*u);
    return 4.01+flute+0.76*cos(u*6.0)-arch;
}

vec3 vaultLight(vec3 p, float t) {
    vec2 d = vec2(0.012,0.0);
    vec3 n = normalize(vec3(grotto(p+d.xyy),grotto(p+d.yxy),grotto(p+d.yyx))-vec3(grotto(p)));
    float u = p.z*0.1745329252+t;
    vec2 coord = vec2(p.x+p.y+3.61*cos(u),p.y+5.71*sin(u));
    float calcite = fbm(coord*4.1);
    float pits = noise2(coord*21.3);
    vec3 wet = mix(vec3(0.004,0.019,0.014),vec3(0.17,0.21,0.061),sq(calcite));
    float light = pulse*sq(sat(cos(4.0*u-2.0*t)));
    return wet*(0.26+1.61*pits)*(0.54-n.y*0.53+light)+vec3(0.011,0.19,0.21)*sat(n.z)*calcite;
}
vec3 horizon(vec3 eye, vec3 ray, float t) {
    return vec3(0.026,0.28,0.31);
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


    float beat = 0.42+0.58*sin(3.0*t+p.z*0.89);
    float drop = smoothstep(0.46,0.96,st.y)*step(0.71,key);
    return vec3(0.31,0.49,0.009)*(0.41+pulse+beat)*sq(0.58+key)+vec3(5.11,3.41,0.031)*drop;

}

vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.053*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(0.016,0.23,0.24)*(0.5+vapor),path);

    return color;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float level = 0.065;
    float waterT = min(180.0,(eye.y-level)/max(0.0001,-ray.y));
    vec3 hit = trace(eye,ray,waterT);
    float landT = 180.0;
    float d = 0.19;
    for (int i = 0; i < 84; i++) {
        if (d > hit.x || d > 46.0) { break; }
        float h = grotto(eye+ray*d);
        if (h < 0.005) { landT = d; break; }
        d += max(0.121,h*0.48);
    }
    float depth = min(hit.x,landT);
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (landT < hit.x) {
        color = vaultLight(p,t)*transmission(p);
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
        vec3 reflection = vec3(0.009,0.093,0.11)*(0.41+eddy);
        if (rh.y > -0.5) {
            vec3 rp = p+bounce*rh.x;
            reflection = mix(objectLight(rp,bounce,rh,t,transmission(rp)),reflection,1.0-exp(-0.035*rh.x));
        }
        float sheen = 0.18+0.18*floorAt(p.xz)+sq(1.0+ray.y)*0.76;
        color = reflection*sheen+vec3(0.003,0.084,0.067)*current;
    } else {
        color = horizon(eye,ray,t);
    }
    return vec4(mist(eye,ray,color,depth,t,hashCell(floor(uv*resolution))),depth);
}

void main() { fragColor = draw(v_texCoord); }

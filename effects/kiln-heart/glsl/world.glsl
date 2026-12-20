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
uniform float incline;
uniform float lift;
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
    return vec3(3.21*(travel-0.5),1.01+1.64*altitude+0.51*lift,3.31*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.097*sin(phase*2.0));
    vec2 yz = turn(vec2(film.y,0.83),-(0.21+0.076*sin(phase+1.11)));
    vec2 xz = turn(vec2(film.x,yz.y),-(-0.29*(travel-0.5)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 24; g++) {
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
vec3 sun() { return normalize(vec3(-0.05,0.23,1.0)); }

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

    float smog = fbm(5.1*ray.xy+vec2(0.41*cos(t),0.41*sin(t)));
    return vec3(0.91,0.11,0.009)*sq(smog)*exp(-2.81*abs(ray.y));
}

vec3 ground(vec3 p, vec3 ray, float t, float sunlit) {

    float r = length(p.xz-vec2(0.0,13.71));
    float embers = noise2(p.xz*17.17);
    float cracks = abs(fbm(p.xz*1.41+vec2(0.13*cos(t),0.13*sin(t)))-0.47);
    vec3 bed = vec3(0.16,0.071,0.033)*(0.41+sunlit)*embers;
    return bed+vec3(4.11,0.39,0.013)*exp(-max(0.0,r-3.91)*0.19)*(0.31+embers)*(exp(-61.0*cracks)+1.0-smoothstep(3.91,4.13,r));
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


    vec2 sheet = vec2(q.x+q.z,q.y);
    float rust = fbm(sheet*4.91);
    float pock = noise2(sheet*53.0);
    vec3 iron = vec3(0.081,0.047,0.041)*rust*(0.18+pock+sunlit);
    vec3 hot = vec3(3.91,0.43,0.016);
    if (key > 4.0) {
        float seam = exp(-56.0*abs(fract(0.73*p.y)-0.51));
        float grill = pow(abs(cos(17.0*p.z)),12.0);
        return iron+hot*(0.18*seam+0.11*grill)*sq(pock);
    }
    float underside = 1.0-smoothstep(-0.4,0.23,st.x+0.41*st.y+0.43*rust);
    float ridges = pow(abs(cos(4.7*st.y+1.71*st.x)),7.0);
    float weld = exp(-42.0*abs(abs(st.y)-0.97));
    return iron+hot*(0.36+0.86*pock)*(1.21*underside+0.091*ridges+0.37*weld);

}

vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.023*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(0.38,0.067,0.006)*(0.5+vapor),path);

    for (int j = 0; j < 6; j++) {
        float a = float(j)*1.04719755+t;
        vec2 offsetXZ = vec2(0.0,13.71)+vec2(cos(a),sin(a))*1.46-eye.xz;
        float d = dot(offsetXZ,ray.xz)/max(0.01,dot(ray.xz,ray.xz));
        float y = eye.y+d*ray.y;
        float r = length(offsetXZ-d*ray.xz);
        float spill = 1.0-smoothstep(3.19+lift,3.51+lift,y);
        float mask = smoothstep(d-0.41,d,depth)*smoothstep(0.16,0.51,y);
        color += vec3(4.36,0.54,0.023)*(exp(-46.0*r)+0.06*exp(-6.0*r))*mask*spill*(0.67+0.26*sin(y*23.0+7.0*t));
    }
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

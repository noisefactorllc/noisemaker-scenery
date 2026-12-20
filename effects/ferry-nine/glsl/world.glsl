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
uniform float traffic;
uniform float wave;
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
    return vec3(3.4*(travel-0.5),1.06+0.49*altitude+0.143*wave*sin(5.0*phase),2.6*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,wave*(0.031*sin(3.0*phase)+0.011*cos(7.0*phase)));
    vec2 yz = turn(vec2(film.y,0.83),-(0.074+0.017*wave*cos(5.0*phase)));
    vec2 xz = turn(vec2(film.x,yz.y),-(0.23*(0.5-travel)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 19; g++) {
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
vec3 sun() { return normalize(vec3(-0.39,0.236,1.0)); }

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
    vec3 high = vec3(0.021,0.051,0.16);
    vec3 low = vec3(1.71,0.54,0.21);
    vec3 sky = mix(high,low,exp(-4.7*max(0.0,dir.y-0.13*vapor)))*(0.23+1.2*vapor*vapor);
    float glare = length(ray-sun());
    sky += low*(0.66*exp(-4.0*glare)+3.51*exp(-38.0*glare));
    for (int k = 0; k < 4; k++) {
        float f = float(k);
        float farZ = 141.0-27.0*f;
        vec2 a = (eye.xy+dir*(farZ-eye.z))/farZ;
        float x = a.x*(4.1-f*0.44)+61.71*f;
        float peak = fbm(vec2(x,8.23+f));
        float h = (0.054+0.99*sq(peak))*(1.0-0.205*f)*(0.21);
        float below = h-a.y;
        if (below > 0.0) {
            float crag = fbm(vec2(18.0*x,9.0*below+32.0*peak));
            float stone = (0.23+1.01*crag)*exp(-below*4.13);
            sky = mix(vec3(0.057,0.071,0.11)*stone,low,0.016+(3.0-f)*0.098);

        }
    }

    vec2 skyline = eye.xy+dir*(84.0-eye.z);
    float block = floor(skyline.x*0.33);
    float h = hashCell(vec2(block,9.3));
    if (skyline.y < 1.9+12.0*sq(h) && abs(fract(skyline.x*0.33)-0.5) < 0.45) {
        vec2 w = skyline*vec2(1.9,2.11);
        float lit = smoothstep(0.69,0.94,hashCell(floor(w)));
        sky = vec3(0.049,0.068,0.091)+vec3(2.36,1.11,0.42)*lit*step(length(fract(w)-vec2(0.5)),0.29);
    }
    return sky;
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
    vec3 base = mix(vec3(0.01843,0.03133,0.0682),vec3(0.09141,0.20259,0.25694),sat(1.3*vein+0.39*bank-0.39));
    vec3 color = base*rough*(0.29+sunlit*lambert*1.67);
    color += vec3(2.1,1.34235,0.53529)*sunlit*pow(glaze,51.0)*sq(grain);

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


    vec2 face = vec2(q.x+q.z,q.y);
    float grit = fbm(face*9.1);
    float ribs = pow(fract((p.z*0.825+p.x*0.565)*2.37),8.0);
    vec3 color = vec3(0.021,0.031,0.054)*(0.41+1.01*grit+1.75*ribs)*(0.4+0.6*sunlit);
    float chase = sq(sq(sat(cos(0.86*p.z-2.0*t+traffic*3.0))));
    float rivet = exp(-53.0*abs(fract(p.z*1.2)-0.5));
    vec3 bulb = vec3(2.7,0.83,0.16);
    if (key == 2.0) { color += bulb*(0.11+chase)*rivet; }
    if (key < 1.0) {
        color += bulb*exp(-16.0*abs(p.y-6.36))*(0.031+rivet*chase*3.11);
        color += vec3(0.41,0.16,0.033)*grit*pow(abs(st.x*st.y),8.0);
    } else if (key == 3.0) {
        color += vec3(0.001,0.091,0.076)*grit+bulb*0.25*step(0.54,st.y);
    } else if (key == 4.0) {
        float windowY = 1.0-smoothstep(0.61,0.78,abs(st.y));
        color += bulb*windowY*smoothstep(0.04,0.12,abs(fract(face.x*2.36)-0.5))*grit;
    } else if (key == 5.0) { color += vec3(0.71,0.64,0.47)*(0.21+grit); }
    return color;

}

vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.012*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(0.14,0.13,0.16)*(0.5+vapor),path);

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

        vec2 flow = vec2(sin(t*2.0),cos(t*2.0));
        vec2 hull = p.xz-vec2(traffic*11.9-6.4,13.7);
        float wake = abs(abs(hull.y)-1.13+0.24*hull.x);
        float foam = exp(-wake*3.5)*smoothstep(-2.7,0.4,-hull.x)*exp(-0.11*abs(hull.x));
        float roll = fbm(p.xz*vec2(1.21,4.2)+flow);
        float chop = noise2(p.xz*vec2(6.1,23.0)-flow+vec2(4.2*roll));
        vec3 up = normalize(vec3((chop-0.5)*0.16,1.0,(roll-0.5)*(0.39+wave*0.68)));
        vec3 r = reflect(ray,up);
        r.y = abs(r.y);
        vec3 rh = trace(p,r,58.0);
        vec3 reflected = vec3(0.37,0.24,0.31)*exp(-6.1*r.y);
        if (rh.y > -0.5) { reflected = objectLight(p+r*rh.x,r,rh,t,1.0); }
        float froth = smoothstep(0.69,0.91,roll+foam*chop);
        color = vec3(0.011,0.046,0.093)*(0.43+1.61*chop)+reflected*sq(1.0+ray.y)*0.72;
        color += vec3(0.71,0.82,0.94)*(froth+0.71*foam*chop);
        color += vec3(1.92,0.68,0.25)*exp(-12.1*length(r-sun()))*sq(chop);

    } else {
        color = horizon(eye,ray,t);
    }
    return vec4(mist(eye,ray,color,depth,t,hashCell(floor(uv*resolution))),depth);
}

void main() { fragColor = draw(v_texCoord); }

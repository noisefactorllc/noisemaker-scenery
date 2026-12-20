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
uniform float energy;
uniform float transit;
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
    return vec3(2.34*(travel-0.5),1.09+0.45*(altitude-0.5),4.51*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    vec2 yz = turn(vec2(film.y,1.04),-(0.161));
    vec2 xz = turn(vec2(film.x,yz.y),0.16*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    float endBay = 23.0;
    if (limit < 70.0 && eye.y < 0.09) { endBay = 8.0; }
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 23; g++) {
        if (float(g) >= endBay) { break; }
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
vec3 sun() { return normalize(vec3(-0.42,0.28,1.0)); }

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


vec3 horizon(vec3 eye, vec3 ray, float t) {
    vec2 slope = ray.xy/max(ray.z,0.15);
    float sky = fbm(slope*vec2(5.0,8.0)+vec2(0.12*cos(t),0.12*sin(t)));
    vec3 col = vec3(0.086,0.35,0.57)*sq(0.6+sky);
    for (int j = 0; j < 5; j++) {
        float k = float(j);
        vec2 p = eye.xy+slope*(155.0-24.0*k-eye.z);
        float u = p.x*0.104+k*5.17;
        float id = hashCell(vec2(floor(u),k));
        float flank = abs(fract(u)-0.5);
        float top = (14.0+66.0*sq(id))*(1.09-0.183*k);
        float roof = top-p.y;
        float w = 0.28+0.18*id;
        float edge = w-flank;
        if (edge > 0.0 && roof > 0.0) {
            vec2 floorUV = p*vec2(1.24,1.09);
            float lamp = hashCell(floor(floorUV));
            vec2 cell = abs(fract(floorUV)-vec2(0.5));
            float lit = step(max(cell.x,cell.y),0.213)*smoothstep(0.53,0.96,lamp);
            vec3 wall = vec3(0.007,0.048,0.071)*(0.27+0.69*flank+0.34*fract(p.x));
            wall += vec3(0.08,0.29,0.56)*exp(-edge*58.0);
            wall += mix(vec3(0.31,0.87,1.0),vec3(1.2,0.49,0.12),id)*lit;
            wall += vec3(1.31,0.009,0.04)*exp(-abs(roof-0.67)*6.9)*step(0.61,id);
            col = mix(wall,vec3(0.067,0.27,0.44),0.69-0.152*k);
        }
        float mast = abs(flank-0.12);
        if (mast < 0.009 && abs(roof) < 5.1) { col *= 0.24; }
        col += vec3(1.02,0.003,0.008)*exp(-12.0*mast-3.7*abs(roof+5.1));
    }
    return col*(0.62+0.58*sky);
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
    float grime = fbm(face*7.14);
    float wet = noise2(face*94.0);
    vec3 copper = vec3(0.32,0.067,0.016);
    vec3 blue = vec3(0.021,0.84,1.64);
    float rivet = length(vec2(abs(q.x)-size.x+0.048,fract(q.y*5.34)-0.5));
    float rim = smoothstep(0.93,1.0,max(abs(st.x),abs(st.y)));
    vec3 color = mix(vec3(0.011,0.035,0.053),copper,0.53*smoothstep(0.42,0.83,grime));
    color *= (0.16+wet*1.15)*(0.48+0.71*abs(normal.z));
    color += blue*energy*(0.08+0.41*wet)*exp(-1.36*abs(4.12-p.y));
    color += copper*(rim*0.19+0.71*exp(-130.0*rivet));
    if (key > 3.9 && key < 5.1) {
        vec2 pane = vec2(fract(0.82*q.x+0.5)-0.5,q.y-0.15);
        float frame = max(abs(pane.x)*2.57,abs(pane.y)*1.91);
        float lamp = 0.38+0.67*noise2(vec2(floor(q.x*0.82+0.5),floor(43.0*key)));
        float interior = smoothstep(0.26,0.87,noise2(face*vec2(8.0,2.41)));
        float tubes = exp(-48.0*abs(q.y-0.46));
        color += vec3(2.17,0.88,0.16)*(0.37+0.63*interior+3.1*tubes)*lamp*(1.0-smoothstep(0.92,1.0,frame));
        color += vec3(0.44,0.091,0.014)*exp(-13.0*abs(q.y+0.69));
        color += blue*sq(wet)*0.066;
        color *= 0.26+0.74*smoothstep(0.01,0.19,size.x-abs(q.x));
    }
    if (key == 6.0) { color = blue*(2.0+3.0*energy); }
    if (key == 7.0) {
        float r = length(q.xy-vec2(0.0,0.16));
        color += vec3(14.0,0.32,0.031)*exp(-256.0*r*r);
    }
    return color;


}


vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {
    vec2 q = ray.xy/max(0.16,ray.z);
    float steam = fbm(q*vec2(13.0,10.8)+vec2(sin(t),cos(t))*0.44);
    float bank = exp(-3.1*abs(q.y))*steam;
    float tau = min(depth,75.0)*(0.003+0.021*veil)*(0.74+bank);
    vec3 color = mix(col,vec3(0.044,0.32,0.41)*(0.34+2.3*bank*bank),1.0-exp(-tau));
    for (int j = 0; j < 8; j++) {
        float f = float(j);
        float z = 3.61+6.7*floor(f*0.5);
        vec3 pos = vec3(-1.73+6.33*step(0.25,fract(f*0.5)),1.92,z)-eye;
        float d = length(pos);
        vec3 aim = normalize(pos);
        float r = length(aim-ray)*d;
        color += vec3(1.07,0.003,0.011)*(exp(-r*4.1)+0.09*exp(-1.61*r))*smoothstep(d-0.61,d,depth);
    }
    return color;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float level = 0.031;
    float waterT = min(180.0,(eye.y-level)/max(0.0001,-ray.y));
    vec3 hit = trace(eye,ray,waterT);
    float depth = hit.x;
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (hit.y >= 0.0) {

        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (waterT < 180.0) {
        vec2 flow = vec2(cos(t*2.0),sin(t*2.0));
        float eddy = fbm(p.xz*vec2(3.2,5.0)+flow);
        float current = noise2(p.xz*vec2(8.0,23.0)+flow*1.1+vec2(eddy*2.3));
        vec3 up = normalize(vec3((eddy-0.5)*0.022,1.0,(current-0.5)*0.051));
        vec3 bounce = reflect(ray,up);
        bounce.y = max(0.002,bounce.y);
        bounce = normalize(bounce);
        vec3 rh = vec3(65.0,-1.0,0.0);
        if (p.z < 33.0 && bounce.y > 0.057) { rh = trace(p,bounce,65.0); }
        vec3 reflection = vec3(0.046,0.21,0.34)*(0.3+0.9*eddy);
        if (rh.y > -0.5) {
            vec3 rp = p+bounce*rh.x;
            reflection = mix(objectLight(rp,bounce,rh,t,transmission(rp)),reflection,1.0-exp(-0.035*rh.x));
        }
        if (rh.y < -0.5 && depth < 25.0) { reflection = horizon(p,bounce,t); }
        float rim = smoothstep(0.15,0.74,0.4+floorAt(p.xz)*0.71);
        color = mix(vec3(0.009,0.058,0.046),reflection,(0.5+rim*0.36)*(0.38+0.62*sq(1.0+ray.y)));
        color += vec3(0.11,0.52,0.75)*(0.021*rim*current+0.25*exp(-length(bounce-sun())*39.0)*transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    if (waterT < 180.0 && depth == waterT) {
        color += vec3(2.4,0.012,0.009)*sq(noise2(p.xz*vec2(2.4,32.0)))*exp(-4.0*min(abs(p.x+1.73),abs(p.x-4.6)));
        float x = abs(p.x-1.81+0.0031*p.z*p.z);
        float rail = abs(x-1.14);
        float gleam = exp(-51.0*rail);
        float seam = abs(fract(p.z*1.36)-0.5);
        float grain = fbm(p.xz*32.0);
        float slab = max(abs(fract(p.x*1.53)-0.5),abs(fract(p.z*0.78)-0.5));
        color *= (0.36+1.21*grain)*(1.0-0.71*smoothstep(0.486,0.5,slab));
        color += vec3(0.057,0.18,0.22)*sq(grain)*exp(-3.0*abs(p.x+1.65));
        color *= 0.46+0.54*smoothstep(0.015,0.113,abs(rail-0.12));
        color += vec3(0.23,0.43,0.59)*grain*pow(fract(8.41*p.z),6.0)*exp(-3.1*rail);
        color += vec3(0.32,0.71,0.91)*gleam*(0.41+0.83*grain);
        color += vec3(0.91,0.17,0.023)*exp(-16.0*seam)*exp(-12.0*rail);
        color += vec3(1.61,0.009,0.018)*exp(-7.1*abs(p.x+1.73))*sq(grain);
    }
    return vec4(mist(eye,ray,color,depth,t,hashCell(floor(uv*resolution))),depth);
}

void main() { fragColor = draw(v_texCoord); }

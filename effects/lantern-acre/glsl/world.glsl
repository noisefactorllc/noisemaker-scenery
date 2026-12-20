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
uniform float draft;
uniform float flame;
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
    return vec3(1.41*(travel-0.5),0.41+0.73*altitude+1.14*sq(0.5-0.5*cos(phase)),2.34*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.0);
    vec2 yz = turn(vec2(film.y,0.92),-(0.203-0.196*sq(0.5-0.5*cos(phase))));
    vec2 xz = turn(vec2(film.x,yz.y),-(0.115*(0.5-travel)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 25; g++) {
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
vec3 sun() { return normalize(vec3(-0.14,0.07,1.0)); }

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
    vec3 high = vec3(0.018,0.051,0.18);
    vec3 low = vec3(0.31,0.53,0.89);
    vec3 sky = mix(high,low,exp(-4.7*max(0.0,dir.y-0.13*vapor)))*(0.23+1.2*vapor*vapor);
    float glare = length(ray-sun());
    sky += low*(0.66*exp(-4.0*glare)+3.51*exp(-38.0*glare));
    for (int k = 0; k < 4; k++) {
        float f = float(k);
        float farZ = 141.0-27.0*f;
        vec2 a = (eye.xy+dir*(farZ-eye.z))/farZ;
        float x = a.x*(4.1-f*0.44)+61.71*f;
        float peak = fbm(vec2(x,8.23+f));
        float h = (0.054+0.99*sq(peak))*(1.0-0.205*f)*(0.71+1.0*abs(a.x));
        float below = h-a.y;
        if (below > 0.0) {
            float crag = fbm(vec2(18.0*x,9.0*below+32.0*peak));
            float stone = (0.23+1.01*crag)*exp(-below*4.13);
            sky = mix(vec3(0.006,0.026,0.049)*stone,low,0.002+(3.0-f)*0.052);

            vec2 uv = a*vec2(116.0,179.0);
            float lantern = hashCell(floor(uv));
            float glow = exp(-54.0*dot(fract(uv)-vec2(0.5),fract(uv)-vec2(0.5)));
            sky += vec3(4.96,1.19,0.21)*glow*step(0.72,lantern)*exp(-18.0*abs(a.y))*flame;
            sky += vec3(0.21,0.33,0.51)*sq(vapor)*exp(-43.0*abs(a.y-0.14*crag));
        }
    }
    return sky;
}

vec3 ground(vec3 p, vec3 ray, float t, float sunlit) {

    vec2 stalk = p.xz*vec2(10.0,3.0)+vec2(0.13*sin(t+p.z),0.0);
    float blade = sq(noise2(stalk));
    float tuft = noise2(stalk*vec2(4.2,1.21));
    vec3 leaves = mix(vec3(0.003,0.012,0.014),vec3(0.058,0.14,0.009),blade);
    return leaves*(0.23+tuft*sunlit)+vec3(0.11,0.29,0.37)*pow(tuft,5.0);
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


    // Light falls through rice paper from a burner below the equator.
    vec2 panel = vec2(st.x+0.27*st.z,st.y);
    float fiber = fbm(panel*vec2(51.0,28.0));
    float fold = noise2(panel*vec2(9.4,4.0));
    float rib = pow(abs(cos(st.y*10.7)),87.0);
    float wire = pow(abs(cos(12.8*panel.x)),62.0);
    float knot = pow(abs(cos(4.7*panel.x+st.y*6.9)),99.0);
    float lamp = 1.0/(0.131+sq(st.y+0.64)*3.8);
    float burn = flame*(0.83+0.17*cos(8.0*t+key*23.0));
    vec3 paper = mix(vec3(0.83,0.037,0.013),vec3(2.61,0.78,0.069),sat(lamp*0.23));
    vec3 lit = paper*(0.22+0.69*lamp*burn)*(0.33+0.83*fiber+0.42*fold);
    lit += vec3(0.031,0.062,0.16)*sat(normal.y);
    float rim = 1.0-sq(dot(normal,ray));
    return lit*(1.0-0.52*rim)*(1.0-0.79*max(max(wire,rib),knot*0.51));

}

vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.015*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(0.036,0.097,0.19)*(0.5+vapor),path);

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
        vec2 flow = vec2(cos(t*2.0),sin(t*2.0));
        float eddy = fbm(p.xz*vec2(3.2,5.0)+flow);
        float current = noise2(p.xz*vec2(8.0,23.0)+flow*1.1+vec2(eddy*2.3));
        vec3 up = normalize(vec3((eddy-0.5)*0.05,1.0,(current-0.5)*0.09));
        vec3 bounce = reflect(ray,up);
        bounce.y = max(0.002,bounce.y);
        bounce = normalize(bounce);
        vec3 rh = trace(p,bounce,65.0);
        vec3 reflection = vec3(0.052,0.148,0.31)*(0.44+eddy);
        if (rh.y > -0.5) {
            vec3 rp = p+bounce*rh.x;
            reflection = mix(objectLight(rp,bounce,rh,t,transmission(rp)),reflection,1.0-exp(-0.035*rh.x));
        }
        float rim = exp(-62.0*abs(level-floorAt(p.xz)));
        color = mix(vec3(0.009,0.058,0.046),reflection,0.17+0.69*sq(1.0+ray.y));
        color += vec3(0.59047,0.20259,0.20012)*(0.14*rim*current+exp(-length(bounce-sun())*39.0)*transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    return vec4(mist(eye,ray,color,depth,t,hashCell(floor(uv*resolution))),depth);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float suspension;
uniform float striation;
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
    return vec3(0.92*sin(2.0*phase)+0.31*(travel-0.5),1.41+0.71*altitude+0.097*cos(3.0*phase),0.86*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,-0.076*sin(2.0*phase+0.58));
    vec2 yz = turn(vec2(film.y,0.81),-(0.126+0.063*sin(3.0*phase)));
    vec2 xz = turn(vec2(film.x,yz.y),-(0.33*cos(2.0*phase+0.78)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 7; g++) {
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
            vec3 face = vec3(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.042+o.z*0.028);
            vec3 rate = vec3(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.042+d.z*0.028);
            vec3 halfSize = vec3(vec2(0.55*extent.x+0.74*extent.z),extent.y-0.12*extent.y);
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
vec3 sun() { return normalize(vec3(0.024,0.29,1.0)); }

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


// Signed clearance to the walls. The bed moves in phase with the flakes.
float canyon(vec3 p) {
    float y = p.y+0.17*suspension;
    float z = p.z+25.13274123*fract(time);
    float course = 1.33*sin(z*0.5)+0.71*sin(1.41*y+z*0.75);
    float aperture = 2.64+0.53*cos(z*1.25-y*0.59)+0.24*sin(3.2*y+1.75*z+sin(z));
    return max(aperture-abs(p.x-course),y-8.69-1.83*cos(z));
}

float wallDepth(vec3 eye, vec3 ray, float limit) {
    float previous = 0.0;
    float d = 0.035;
    for (int i = 0; i < 86; i++) {
        float h = canyon(eye+ray*d);
        if (h <= 0.0004) {
            float a = previous;
            float b = d;
            for (int j = 0; j < 9; j++) {
                float m = (a+b)*0.5;
                if (canyon(eye+ray*m) > 0.0) { a = m; } else { b = m; }
            }
            return b;
        }
        previous = d;
        d += max(0.066+0.003*d,0.47*h);
        if (d >= limit || d > 29.0) { break; }
    }
    return 180.0;
}

vec3 sandstone(vec3 p, vec3 ray) {
    vec2 e = vec2(0.006,0.0);
    float h = canyon(p);
    vec3 normal = normalize(vec3(canyon(p+e.xyy),canyon(p+e.yxy),canyon(p+e.yyx))-vec3(h));
    float theta = p.z*0.25+6.28318531*fract(time);
    vec2 rock = vec2(4.0*sin(theta)+0.21*p.x,p.y+1.4*cos(theta));
    float fleck = fbm(rock*13.1);
    float v = rock.y+0.33*sin(6.0*theta+0.27*p.y)+0.23*sin(1.67*p.y+0.74*p.x)+0.18*fbm(rock*2.3);
    float band = noise2(vec2(v*23.0,0.72*rock.x));
    float lamina = sin(121.0*v+5.0*fleck);
    vec3 stone = mix(vec3(0.31,0.015,0.006),vec3(1.62,0.31,0.094),0.52+0.39*cos(3.7*v)+0.18*fleck);
    float light = 0.116+0.61*sat(normal.y)+0.24*sat(-normal.z);
    float cavity = sat(canyon(p+normal*0.71)/0.71);
    float slot = exp(-2.1*abs(p.z-5.9+0.34*p.y));
    float shell = 0.83+striation*(0.82*(band-0.4)+0.21*lamina);
    vec3 color = stone*light*shell*(0.18+0.82*cavity)*(0.29+1.26*fleck);
    color += vec3(2.34,1.16,0.64)*(0.07+0.94*slot)*sat(normal.y)*band;
    color += vec3(0.54,0.19,0.083)*sq(1.0-abs(dot(ray,normal)))*fleck;
    return color;
}
vec3 horizon(vec3 eye, vec3 ray, float t) {
    return vec3(3.1,2.11,1.67);
}

vec3 ground(vec3 p, vec3 ray, float t, float sunlit) {

    vec2 d = vec2(0.081,0.0);
    vec3 norm = normalize(vec3(floorAt(p.xz-d)-floorAt(p.xz+d),0.162,floorAt(p.xz-d.yx)-floorAt(p.xz+d.yx)));
    float u = 0.25*p.z+t;
    vec2 sand = vec2(p.x+1.71*cos(u),4.0*sin(u));
    float fine = fbm(sand*13.9);
    float field = fbm(sand*1.86);
    float light = max(0.0,dot(norm,sun()))*sunlit;
    float glare = pow(max(0.0,dot(reflect(ray,norm),sun())),14.0);
    vec3 soil = mix(vec3(0.83,0.26,0.061),vec3(1.71,0.88,0.34),smoothstep(0.29,0.76,field));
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

    vec3 edge = size-abs(q);
    vec3 normal = u.xyz*sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sign(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sign(q.z); }

    float cut = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    float tip = q.y+q.x*0.042+q.z*0.028;
    if (size.y-0.12*size.y-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = sign(tip)*normalize(v.xyz+0.042*u.xyz+0.028*w.xyz);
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
    vec3 base = mix(vec3(0.11576,0.02965,0.03106),vec3(1.10816,0.40651,0.10024),smoothstep(0.27,0.71,vein));
    vec3 color = base*light*(0.29+1.12*grain);

    float beds = sin(58.0*p.y+vein*19.0+3.0*grain);
    float fractures = smoothstep(0.34,0.52,abs(vein+grain*0.43-0.62));
    float flake = smoothstep(0.1,0.86,grain+0.12*beds);
    color *= 0.51+0.87*flake+0.43*fractures;
    color += vec3(2.2,1.96706,1.30275)*(0.18+0.72*sunlit)*rim*sq(grain)*0.59;
    color += vec3(1.10816,0.40651,0.10024)*sat(normal.y)*flake*sunlit;

    float band = sin(4.1*p.y+0.61*grain+1.7*vein);
    color = mix(color,color*vec3(2.2,1.14,0.68),0.5+0.5*band);
    color += vec3(2.2,1.96706,1.30275)*(0.8+grain)*exp(-41.0*abs(band))*rim;

    return color*(0.23+0.77*anchor);

}

vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.034*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(1.1,0.38,0.14)*(0.5+vapor),path);

    for (int j = 0; j < 9; j++) {
        float d = (float(j)+offset)*min(depth,12.0)/9.0;
        vec3 p = eye+ray*d;
        float beam = exp(-3.7*sq(3.4*sin(p.z*0.5+2.0*t-2.95+0.17*p.y))-1.9*sq(p.x-0.82-0.26*p.y));
        color += vec3(0.18,0.103,0.071)*beam*(0.61+vapor)*min(depth,12.0)*0.16;
    }
    return color;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec3 hit = trace(eye,ray,180.0);
    float landT = terrain(eye,ray,hit.x);
    float wall = wallDepth(eye,ray,min(hit.x,landT));
    float depth = min(wall,min(hit.x,landT));
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (wall < min(hit.x,landT)) {
        color = sandstone(p,ray);
    } else if (landT < hit.x) {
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

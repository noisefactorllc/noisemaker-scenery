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
uniform float filaments;
uniform float fluting;
uniform float spread;
uniform float undulation;
uniform float transmission;
uniform float dew;
uniform float veil;
uniform float focus;
uniform float aperture;
uniform float drift;
uniform highp sampler2D tissueTex;
uniform highp sampler2D bedTex;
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

float phase() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = phase();
    float z = (approach-0.5)*1.571;
    return vec3(-0.133+0.89*(travel-0.5)+0.117*sin(2.0*t),0.611+0.381*altitude-0.091*cos(t),z);
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    float tall = 1.0-smoothstep(0.67,1.439,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.271*resolution.x);
    p = turn(p,0.033*sin(t+0.171)+0.013*cos(2.0*t));
    vec2 yz = turn(vec2(p.y,0.91-0.211*tall),-0.249+0.117*(altitude-0.5)-0.041*cos(t));
    vec2 xz = turn(vec2(p.x,yz.y),-0.039-0.171*tall-0.091*(0.5-travel));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float curl(float a, float t) {
    return 0.127*sin(5.0*a+0.331*sin(t))+0.091*cos(8.0*a-0.471)+0.061*cos(13.0*a+0.31*sin(2.0*t))+0.043*sin(21.0*a);
}
float border(float a) {
    return 2.24+0.171*sin(3.0*a-0.971)+0.089*cos(7.0*a-1.31)+0.071*sin(13.0*a+1.0);
}
float azimuth(vec2 v) { return atan(v.y,v.x+0.0000001); }

vec4 folds(float angle, float h) {
    vec2 q = vec2(fract(angle*0.15915494309)*1536.0-0.5,clamp(h*256.0-0.5,0.0,254.9));
    vec2 f = fract(q);
    ivec2 i = ivec2(floor(q));
    int k = (i.x+1536)%1536;
    int j = (k+1)%1536;
    vec4 a = mix(texelFetch(tissueTex,ivec2(k,i.y),0),texelFetch(tissueTex,ivec2(j,i.y),0),f.x);
    vec4 b = mix(texelFetch(tissueTex,ivec2(k,i.y+1),0),texelFetch(tissueTex,ivec2(j,i.y+1),0),f.x);
    return mix(a,b,f.y);
}
vec4 cluster(int i) {
    if (i == 0) { return vec4(1.391,0.0,4.071,1.0); }
    if (i == 1) { return vec4(-4.391,0.361,7.81,0.721); }
    if (i == 2) { return vec4(-3.117,0.071,9.711,0.61); }
    if (i == 3) { return vec4(-1.61,0.0,13.761,0.391); }
    if (i == 4) { return vec4(1.91,0.0,16.671,0.741); }
    return vec4(5.171,0.0,9.11,0.631);
}
vec3 curved(vec3 p, float id, float t) {
    float u = smoothstep(0.0,3.31,p.y);
    float s = 1.0-2.0*step(0.5,id);
    float lean = u*(0.27*s+0.139*sin(t+id)+0.139*sin(2.117*p.y+id));
    return vec3(p.x+lean,p.y,p.z-0.111*u*sin(t+id));
}
// A quarter circle meets the stalk vertically and the cap horizontally.
// The distance is perturbed along its normal before intersecting the rim.
vec4 cap(vec3 local, float id, float t) {
    vec3 p = curved(local,id,t);
    float r = length(p.xz);
    float angle = azimuth(p.xz)+id*2.13;
    float a = sat(0.219*(p.y-0.131)+0.173*(r-0.247));
    vec4 leaf = folds(angle,a);
    float swell = 0.851+0.257*spread;
    float radius = leaf.w*swell;
    float ripples = leaf.z*(0.47+0.81*undulation);
    float uplift = smoothstep(0.41,radius,r);
    float y = p.y-uplift*(ripples+0.137*cos(angle+1.13));
    float width = 0.421+0.083*sq(sat(1.0-y))+0.019*sin(6.0*angle+2.0*y);
    float extent = radius-width;
    float h = 2.891-extent;
    vec2 radial = vec2(max(0.0,radius-r),max(y-h,0.0));
    float gills = extent-length(radial)-leaf.x;
    float skin = y-3.091+0.671*bell(r*1.171);
    float brim = r-radius;
    float d = max(max(skin,gills),brim);
    float corner = length(vec2(max(skin+0.083,0.0),max(brim+0.083,0.0)))-0.083;
    if (max(skin,brim) > -0.081) { d = max(d,corner); }
    return vec4(d,a,leaf.y,brim);
}
vec3 traceCap(vec3 eye, vec3 ray, float limit, float t) {
    vec3 hit = vec3(limit,-1.0,0.0);
    for (int i = 0; i < 6; i++) {
        vec4 seed = cluster(i);
        vec3 origin = (eye-seed.xyz)/seed.w;
        float high = min(hit.x/seed.w,22.0/seed.w);
        float low = 0.071;
        if (abs(ray.y)>0.00001) {
            float top = (3.701-origin.y)/ray.y;
            float foot = (-0.671-origin.y)/ray.y;
            low = max(low,min(top,foot));
            high = min(high,max(top,foot));
        }
        float b = dot(origin.xz,ray.xz);
        float a = max(0.000001,dot(ray.xz,ray.xz));
        float c = dot(origin.xz,origin.xz)-sq(3.42);
        float disc = b*b-a*c;
        if (disc < 0.0) { continue; }
        float d = max(low,(-b-sqrt(disc))/a);
        high = min(high,(-b+sqrt(disc))/a);
        float pre = d;
        for (int j = 0; j < 96; j++) {
            if (d > high) { break; }
            vec3 p = origin+d*ray;
            float h = cap(p,float(i),t).x;
            if (h < 0.0011+0.00033*d) {
                for (int k = 0; k < 5; k++) {
                    float mid = 0.5*(d+pre);
                    if (cap(origin+mid*ray,float(i),t).x < 0.0011+0.00033*mid) { d = mid; } else { pre = mid; }
                }
                hit = vec3(d*seed.w,float(i),h);
                break;
            }
            pre = d;
            float advance = mix(0.281,0.561,smoothstep(0.047,0.191,h));
            d += max(h*advance,0.0021+0.00051*d);
        }
    }
    return hit;
}
vec3 mainSun() { return normalize(vec3(-0.571,0.589,0.997)); }
vec3 flesh(vec3 p, vec3 ray, float id, float t) {
    vec3 local = curved(p,id,t);
    float e = 0.0117+0.00171*id;
    vec3 dx = vec3(e,0.0,0.0);
    vec4 h = cap(p,id,t);
    vec3 n = vec3(cap(p+dx,id,t).x,cap(p+dx.yxy,id,t).x,cap(p+dx.yyx,id,t).x)-vec3(h.x);
    vec3 opposite = vec3(cap(p-dx,id,t).x,cap(p-dx.yxy,id,t).x,cap(p-dx.yyx,id,t).x);
    n = normalize(n+vec3(h.x)-opposite+vec3(0.000001));
    vec2 uv = local.xz+vec2(0.171,0.431)*local.y;
    float pigment = fbm(uv*2.37);
    float micro = noise2(uv*61.71);
    float speck = noise2(uv*47.7);
    float facing = sat(dot(n,mainSun()));
    float rim = pow(1.0-sat(abs(dot(n,-ray))),3.0);
    float back = sat(dot(ray,mainSun()));
    float fibers = h.z;
    float tissueLight = smoothstep(0.27,0.937,h.y);
    float through = transmission*(0.191+0.871*pow(back,2.31)+0.279*facing);
    vec3 stem = mix(vec3(0.373,0.117,0.043),vec3(1.31,0.671,0.291),pigment);
    vec3 apricot = mix(vec3(2.411,0.419,0.061),vec3(3.131,1.231,0.217),pigment);
    vec3 radiance = stem*(0.211+facing*1.47+0.417*rim);
    radiance += apricot*tissueLight*through*(0.191+1.27*pow(1.0-fibers,2.0)+0.291*rim);
    radiance += vec3(1.661,0.371,0.069)*transmission*bell(9.331*h.w)*(0.61+back);
    radiance *= (0.791+0.37*micro)*(1.0-0.43*smoothstep(0.841,0.93,speck));
    radiance += vec3(0.611,0.517,0.71)*pow(sat(dot(reflect(ray,n),mainSun())),51.31);
    float warm = bell((local.y-1.29)*1.31)*bell((local.x+0.317)*4.17);
    radiance += vec3(1.041,0.361,0.071)*warm*(0.61+speck);
    return radiance;
}

vec4 humus(vec2 p) {
    vec2 pixel = clamp(vec2(p.x/0.0167+447.5,(p.y+1.07)/0.0247-0.5),vec2(0.0),vec2(894.99,718.99));
    ivec2 i = ivec2(floor(pixel));
    vec2 w = fract(pixel);
    vec4 a = mix(texelFetch(bedTex,i,0),texelFetch(bedTex,i+ivec2(1,0),0),w.x);
    vec4 b = mix(texelFetch(bedTex,i+ivec2(0,1),0),texelFetch(bedTex,i+ivec2(1,1),0),w.x);
    return mix(a,b,w.y);
}
float traceBed(vec3 eye, vec3 ray) {
    if (ray.y > 0.491) { return 47.0; }
    float d = 0.17;
    float pre = d;
    for (int i = 0; i < 83; i++) {
        vec3 p = eye+d*ray;
        if (p.z > 16.47 || p.y > 1.471) { break; }
        float h = p.y-humus(p.xz).x;
        if (h < 0.0) {
            for (int j = 0; j < 5; j++) {
                float mid = 0.5*(pre+d);
                vec3 v = eye+ray*mid;
                if (v.y > humus(v.xz).x) { pre = mid; } else { d = mid; }
            }
            return d;
        }
        pre = d;
        d += clamp(0.37*h,0.016+0.0091*d,0.671);
    }
    return 47.0;
}
vec3 moss(vec3 p, vec3 ray, float t) {
    vec2 s = p.xz;
    vec4 f = humus(s);
    float a = humus(s+vec2(0.019,0.0)).x;
    float b = humus(s+vec2(0.0,0.019)).x;
    float fuzz = fbm(s*71.13);
    vec3 n = normalize(vec3(f.x-a,0.019,f.x-b));
    float light = sat(dot(n,mainSun()));
    float grit = noise2(s*191.0);
    float glint = pow(sat(dot(reflect(ray,n),mainSun())),17.0);
    vec3 green = mix(vec3(0.031,0.047,0.011),vec3(0.573,0.647,0.117),sat(f.z*0.69+f.w*0.31+fuzz-0.541));
    float soil = smoothstep(0.49,0.67,f.y+f.w*0.19);
    green = mix(vec3(0.117,0.053,0.019),green,soil);
    float shade = smoothstep(0.331,0.811,length(s-vec2(1.391,4.071)));
    float dapple = smoothstep(0.19,0.671,fbm(s*1.311+vec2(0.071*sin(t))));
    vec3 lit = vec3(0.091,0.111,0.163)+vec3(2.37,1.81,0.711)*light*dapple*shade;
    return green*lit*(0.41+0.831*grit)+vec3(4.11,3.13,1.471)*glint*sq(grit)*dew;
}
vec3 canopy(vec3 eye, vec3 ray, float t) {
    vec2 q = ray.xy/max(0.09,ray.z);
    float a = noise2(q*7.611+vec2(0.131*cos(t),0.0));
    float fog = fbm(q*4.17+vec2(0.117*sin(t)));
    float crown = smoothstep(0.21,0.591,q.y);
    float leaf = fbm(q*31.1+vec2(0.073*cos(t),0.071*sin(t)));
    vec3 c = mix(vec3(0.17,0.139,0.381),vec3(0.731,0.69,1.317),fog);
    c *= 1.0+crown*(smoothstep(0.37,0.611,leaf)*2.3-0.83);
    for (int i = 0; i < 5; i++) {
        float id = float(i);
        float z = 59.91-9.731*id;
        vec2 p = eye.xy+(z-eye.z)*q;
        float k = floor((p.x+1.61*p.y*0.041+11.91*id)/8.671);
        float shift = hashCell(vec2(k,id));
        float x = p.x+11.91*id-(k+0.21+0.53*shift)*8.671;
        x += 0.11*p.y*sin(17.71*shift)+0.271*sin(0.471*p.y+id);
        float size = 0.491+0.671*shift+0.29*bell(p.y*0.391);
        float bark = fbm(vec2(x*6.171,p.y*0.717));
        float mask = 1.0-smoothstep(size-0.19,size+0.171,abs(x)+0.271*(bark-0.49));
        vec3 trunk = mix(vec3(0.013,0.009,0.031),vec3(0.091,0.073,0.111),bark);
        c = mix(c,trunk,mask*(0.21+0.133*id));
    }
    float sun = length(ray-mainSun());
    c += vec3(16.717,6.91,1.71)*bell(33.11*sun)+vec3(2.891,1.27,0.537)*bell(sun*9.1);
    return c*(0.37+0.63*a);
}

vec4 webbing(vec3 eye, vec3 ray, vec4 src, float t) {
    if (ray.x < -0.389 || ray.x > 0.78 || ray.y > 0.479 || ray.y < -0.551 || src.a < 1.411) { return src; }
    vec3 sum = vec3(0.0);
    vec3 sun = mainSun();
    for (int i = 0; i < 15; i++) {
        float id = float(i);
        float seed = hashCell(vec2(id,21.0));
        float rand = hashCell(vec2(id,5.0));
        float h = 1.171+0.691*seed;
        vec3 point = vec3(1.081,h,3.869+0.091*rand);
        vec3 d = point-cluster(0).xyz;
        vec3 anchor = point+d-curved(d,0.0,t);
        vec2 foot = vec2(-0.631+1.211*rand,2.711+1.17*rand+0.13*seed);
        vec3 stalk = vec3(foot.x,humus(foot).x-0.046,foot.y);
        vec3 axis = anchor-stalk;
        vec2 n = vec2(axis.z,-axis.x);
        float side = dot(ray.xz,n);
        if (abs(side) < 0.01) { continue; }
        float lengthZ = dot(stalk.xz-eye.xz,n)/side;
        if (lengthZ > src.a || lengthZ < 0.31) { continue; }
        vec3 pos = eye+ray*lengthZ-stalk;
        float s = dot(axis.xz,pos.xz)/max(0.001,dot(axis.xz,axis.xz));
        if (s < 0.0 || s > 1.0) { continue; }
        float droop = 4.0*s*(1.0-s)*(0.061+0.319*rand+0.011*sin(2.0*t+17.71*seed));
        float line = abs(pos.y-s*axis.y+droop);
        float wd = 0.0009+lengthZ/max(resolution.y,171.0);
        float glitter = 0.73+2.13*pow(sat(0.5+0.5*sin(s*71.71+id+2.0*t)),11.0);
        sum += vec3(1.731,0.917,0.371)*bell(line/wd)*glitter*(0.217+0.911*seed);
    }
    return vec4(src.rgb+sum*filaments,src.a);
}
// Sparse blades rise at irregular intervals on the shadowed bank.
// As the camera approaches, their tips bow toward the outer edge.
vec4 grass(vec3 eye, vec3 ray, vec4 src, float t) {
    if (ray.y > 0.611) { return src; }
    vec4 result = src;
    for (int i = 0; i < 11; i++) {
        float id = float(10-i);
        float z = 1.131+id*0.451;
        float d = (z-eye.z)/max(0.011,ray.z);
        if (d <= 0.151 || d > result.a+0.071) { continue; }
        vec2 p = eye.xy+ray.xy*d;
        float spacing = 0.419+0.041*sin(id*13.0);
        float cell = floor(p.x/spacing);
        float h = hashCell(vec2(cell,id));
        float b = hashCell(vec2(id,cell+17.0));
        float x = spacing*(cell+0.451+0.113*b);
        float base = humus(vec2(x,z)).x-0.071;
        float bank = smoothstep(0.119,0.911,abs(x+0.41+0.29*sin(1.11*z)));
        float growth = (0.13+0.317*h)*bank;
        float v = (p.y-base)/max(growth,0.00001);
        if (v <= 0.0 || v > 1.0 || bank < 0.37) { continue; }
        float sway = 0.031*sin(2.0*t+1.371*x+z)+0.041*sign(x)*bell((z-eye.z)*0.831);
        float lean = 0.109*sin(cell*23.71+id);
        float mid = x+v*(lean+0.47*sway)+v*v*(sway-0.81*lean);
        mid += 0.37*lean*sin(2.91*v);
        float width = (0.005+0.009*b)*(1.0-v*v);
        float offset = p.x-mid;
        float aa = 0.00041+0.00071*d;
        float mask = (1.0-smoothstep(0.0,aa,abs(offset)-width))*smoothstep(0.151,0.371,d);
        if (mask > 0.001 && d < result.a) {
            float vein = bell(offset*491.0);
            float edge = bell((abs(offset)-width)*731.0);
            vec3 green = mix(vec3(0.031,0.041,0.007),vec3(0.537,0.513,0.061),v*h);
            vec3 lit = green*(0.219+0.781*b+0.179*vein)+vec3(1.71,1.131,0.271)*edge*v*sq(h);
            float shine = bell((v-0.841)*71.71)*sq(b);
            lit += vec3(5.17,4.71,2.11)*shine*dew;
            result = vec4(mix(result.rgb,lit,mask),mix(result.a,d,smoothstep(0.0,0.74,mask)));
        }
    }
    return result;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float t = phase();
    float ground = traceBed(eye,ray);
    vec3 hit = traceCap(eye,ray,ground,t);
    vec3 p = eye+ray*hit.x;
    vec3 c = vec3(0.0);
    if (hit.y >= 0.0) {
        vec4 seed = cluster(int(hit.y));
        c = flesh((p-seed.xyz)/seed.w,ray,hit.y,t);
    } else if (ground < 40.0) { c = moss(p,ray,t); }
    else { c = canopy(eye,ray,t); }
    float fog = 1.0-exp(-0.0091*sq(max(0.0,hit.x-3.17))*veil);
    if (hit.x < 40.0) { c = mix(c,vec3(0.317,0.211,0.391),fog); }
    vec3 diff = ray-mainSun();
    float shaft = bell((0.81*diff.x+diff.y)*7.73);
    c += vec3(0.911,0.43,0.171)*shaft*(1.0-exp(-0.087*hit.x))*veil;
    return webbing(eye,ray,grass(eye,ray,vec4(c,hit.x),t),t);
}

void main() { fragColor = draw(v_texCoord); }

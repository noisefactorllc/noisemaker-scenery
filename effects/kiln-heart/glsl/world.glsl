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
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D feedTex;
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

float turnTime() { return fract(time)*6.28318530718; }
float bell(float a) { return exp(-a*a); }
float sideOf(float x) { return 2.0*step(0.0,x)-1.0; }
float reciprocal(float x) { return sideOf(x)/max(0.00000001,abs(x)); }
vec3 inverseRay(vec3 d) {
    return (2.0*step(vec3(0.0),d)-vec3(1.0))/max(abs(d),vec3(0.00000001));
}
vec3 camera() {
    return vec3(2.717*(travel-0.5),2.719+0.93*(altitude-0.5),2.19*(approach-0.5));
}
vec3 sun() { return vec3(-0.213,1.0,0.171); }
vec2 projectSun(vec3 p) {
    return (p.xz-p.y*sun().xz-vec2(0.0,14.31))/12.0;
}
// The tilt frame carries the tooth roots, heated rims, suspension
// and discharge nozzles. Only the rim and teeth turn in this frame.
float wheelR(float k) { return 1.817+1.907*k; }
float wheelA(float k) {
    return (incline-0.51)*(0.173-0.049*k)*cos(2.91*k)+0.023*sin(turnTime()+k*2.1);
}
float spin(float k) {
    float t = turnTime();
    return t*(1.0-4.0*fract(0.5*k))+0.079*sin(3.0*t+k)+0.191*k;
}
float gauge(float k) { return 0.193+0.061*k; }
vec3 wheel(float k) {
    return vec3(0.0,5.371+1.373*k+0.719*(lift-0.5),14.31);
}
vec3 axial(float k) {
    float a = wheelA(k);
    return vec3(0.0,cos(a),sin(a));
}
vec3 radiusAxis(float k, float theta) {
    float a = wheelA(k);
    return vec3(cos(theta),-sin(theta)*sin(a),sin(theta)*cos(a));
}
vec3 viewRay(vec2 uv) {
    vec3 eye = camera();
    float t = turnTime();
    float aspect = resolution.x/resolution.y;
    float narrow = 1.0-smoothstep(0.69,1.41,aspect);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.191);
    film = turn(film,0.019*sin(t*2.0));
    float pitch = 0.233+0.021*eye.z-0.047*(eye.y-2.719)+0.013*cos(t);
    vec2 yz = turn(vec2(film.y,1.141-0.311*narrow),-pitch);
    vec2 xz = turn(vec2(film.x,yz.y),0.069*eye.x-0.013*sin(t));
    return normalize(vec3(xz.x,yz.x,max(0.001,xz.y)));
}
vec4 ironAt(vec2 p) {
    vec2 q = abs(fract(p/9.0)*2.0-vec2(1.0))*766.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(landTex,i,0),texelFetch(landTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0),texelFetch(landTex,i+ivec2(1,1),0),f.x),f.y);
}
float transmission(vec3 p) {
    vec2 uv = projectSun(p);
    vec2 q = clamp((uv+vec2(1.0))*192.0-vec2(0.5),vec2(0.0),vec2(382.999));
    ivec2 base = ivec2(q);
    vec2 f = fract(q);
    vec4 z = vec4(texelFetch(solarTex,base,0).x,texelFetch(solarTex,base+ivec2(1,0),0).x,
                  texelFetch(solarTex,base+ivec2(0,1),0).x,texelFetch(solarTex,base+ivec2(1,1),0).x);
    vec4 amount = smoothstep(vec4(-0.087),vec4(0.137),vec4(p.y)-z+vec4(0.13));
    float light = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    return mix(light,1.0,smoothstep(0.89,0.999,max(abs(uv.x),abs(uv.y))));
}
// A shared set of masks projects exact oriented components into
// perspective tiles and the overhead transmission atlas.
vec3 trace(vec3 eye, vec3 ray, float limit, vec2 tileUV, int viewId) {
    vec3 best = vec3(limit,-1.0,0.0);
    ivec2 tile = clamp(ivec2((tileUV+vec2(1.0))*vec2(32.0,24.0)),ivec2(0),ivec2(63,47));
    for (int g = 0; g<14; g++) {
        vec4 words = texelFetch(binsTex,tile+ivec2(64*g,48*viewId),0);
        if (dot(words,vec4(1.0))==0.0) { continue; }
        for (int lane = 0; lane<4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j<20; j++) {
                if (bits==0u) { break; }
                int i = 80*g+20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 origin = texelFetch(poseTex,ivec2(0,i),0);
                vec4 u = texelFetch(poseTex,ivec2(1,i),0);
                vec4 v = texelFetch(poseTex,ivec2(2,i),0);
                vec4 w = texelFetch(poseTex,ivec2(3,i),0);
                vec3 rel = eye-origin.xyz;
                vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
                vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
                vec3 extent = vec3(u.w,v.w,w.w);
                vec3 inv = inverseRay(d);
                vec3 c0 = (-extent-o)*inv;
                vec3 c1 = (extent-o)*inv;
                vec3 lo = min(c0,c1);
                vec3 hi = max(c0,c1);
                float nearT = max(lo.x,max(lo.y,lo.z));
                float farT = min(hi.x,min(hi.y,hi.z));
                if (nearT>=min(best.x,farT) || farT<0.0) { continue; }
                if (origin.w>=20.0) {
                    float a = dot(d.xz,d.xz);
                    if (a>0.000000001) {
                        float middle = -dot(o.xz,d.xz)/a;
                        vec2 r = o.xz+d.xz*middle;
                        float h = sq(extent.x)-dot(r,r);
                        if (h<=0.0) { continue; }
                        float span = sqrt(h/a);
                        nearT = max(nearT,middle-span);
                        farT = min(farT,middle+span);
                    } else if (dot(o.xz,o.xz)>sq(extent.x)) { continue; }
                }
                if (nearT>0.0 && nearT<min(best.x,farT)) {
                    best = vec3(nearT,float(i),farT-nearT);
                }
            }
        }
    }
    return best;
}
// Intersect an annular cylinder, retaining both intervals across the bore.
float sleeve(vec3 o, vec3 d, float ring, float bore, float h) {
    vec2 slab = (vec2(-h,h)-vec2(o.y))*reciprocal(d.y);
    float lo = min(slab.x,slab.y);
    float hi = max(slab.x,slab.y);
    float a = dot(d.xz,d.xz);
    if (a<0.000000001) {
        float r = length(o.xz);
        if (r<ring && r>=bore && lo>0.0) { return lo; }
        return 131.0;
    }
    float mid = -dot(d.xz,o.xz)/a;
    vec2 c = o.xz+d.xz*mid;
    float dist = dot(c,c);
    float disc = ring*ring-dist;
    if (disc<=0.0) { return 131.0; }
    float delta = sqrt(disc/a);
    lo = max(lo,mid-delta);
    hi = min(hi,mid+delta);
    float inside = bore*bore-dist;
    if (inside>0.0) {
        float core = sqrt(inside/a);
        if (lo>=mid-core && lo<mid+core) { lo = mid+core; }
    }
    if (lo<hi && lo>0.0) { return lo; }
    return 131.0;
}
vec3 machine(vec3 eye, vec3 ray, vec3 raw) {
    vec3 hit = raw;
    for (int i = 0; i<3; i++) {
        float k = float(i);
        vec3 rel = eye-wheel(k);
        float a = -wheelA(k);
        vec3 o = vec3(rel.x,turn(rel.yz,a));
        vec3 d = vec3(ray.x,turn(ray.yz,a));
        float r = wheelR(k);
        float distanceT = sleeve(o,d,r+0.017,r-0.311-0.081*k,gauge(k));
        if (distanceT<hit.x) { hit = vec3(distanceT,1120.0+k,0.0); }
    }
    vec3 local = eye-vec3(0.0,1.011,14.31);
    float apron = sleeve(local,ray,3.931,3.679,1.107);
    if (apron<hit.x) { hit = vec3(apron,1123.0,0.0); }
    float lip = sleeve(local-vec3(0.0,0.991,0.0),ray,4.047,3.661,0.11);
    if (lip<hit.x) { hit = vec3(lip,1124.0,0.0); }
    float steel = sleeve(local-vec3(0.0,1.059,0.0),ray,3.701,0.0,0.037);
    if (steel<hit.x) { hit = vec3(steel,1125.0,0.0); }
    return hit;
}
// Polished ridges, scale, and reflected glow from the bath and the
// overhead belt. The roughness varies within the same casting.
vec3 foundry(vec3 p, vec3 ray, vec3 n, vec2 sheet, float rough, float sunlit) {
    vec4 m = ironAt(sheet*0.891);
    vec4 f = ironAt(sheet*2.371);
    float rust = smoothstep(0.317,0.71,0.5*m.x+0.37*f.x+0.31*m.y);
    vec3 gunmetal = mix(vec3(0.037,0.047,0.053),vec3(0.091,0.063,0.047),rust*rough);
    gunmetal *= (0.39+0.79*m.y+0.431*f.z)*(1.0-0.371*rough*f.w);
    vec3 furnace = vec3(0.0,2.13,14.31)-p;
    float atten = 1.0/(1.0+0.037*dot(furnace,furnace));
    vec3 dir = normalize(furnace);
    vec3 g = normalize(n+0.179*rough*(m.xyz-vec3(0.5)));
    vec3 r = reflect(ray,g);
    float fres = pow(sat(1.0+dot(ray,g)),3.2);
    float spec = pow(sat(dot(r,dir)),23.0);
    float underLit = sat(dot(g,dir)*0.711+0.29);
    float coolTop = sat(g.y*0.57+0.43);
    vec3 c = gunmetal*(vec3(0.47,0.579,0.71)*coolTop*(0.61+0.91*sunlit)+vec3(3.731,1.131,0.231)*underLit*atten);
    c += vec3(1.31,0.53,0.137)*spec*atten*(0.43+0.6*f.z);
    c += vec3(0.231,0.273,0.331)*fres*coolTop*(0.271+0.73*m.y);
    float along = max(0.0,dot(furnace.xz,r.xz)/max(dot(r.xz,r.xz),0.0001));
    float miss = length(furnace.xz-r.xz*along);
    float rise = p.y+along*r.y;
    float belt = (1.0-smoothstep(4.31,6.81,miss))*bell(0.531*(rise-7.771));
    c += vec3(0.217,0.091,0.019)*belt*(0.311+0.917*sq(f.y));
    float rim = pow(sat(dot(r,normalize(sun()))),71.0);
    c += vec3(1.21,1.31,1.417)*rim*sunlit;
    return c;
}
vec3 melt(float x) {
    vec3 red = vec3(2.711,0.231,0.005);
    vec3 gold = vec3(7.31,2.09,0.179);
    vec3 hot = vec3(13.51,9.211,3.419);
    return mix(mix(red,gold,smoothstep(0.193,0.691,x)),hot,smoothstep(0.69,0.97,x));
}
vec3 steelwork(vec3 p, vec3 ray, vec3 hit, float t, float sunlit) {
    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex, ivec2(0, i), 0);
    vec4 u = texelFetch(poseTex, ivec2(1, i), 0);
    vec4 v = texelFetch(poseTex, ivec2(2, i), 0);
    vec4 w = texelFetch(poseTex, ivec2(3, i), 0);
    vec3 rel = p - origin.xyz;
    vec3 q = vec3(dot(u.xyz, rel), dot(v.xyz, rel), dot(w.xyz, rel));
    vec3 size = vec3(u.w, v.w, w.w);
    vec3 st = q / size;
    float key = origin.w;

    vec3 edge = size - abs(q);
    vec3 normal = u.xyz * mix(-1.0, 1.0, step(0.0, q.x));
    if (edge.y < edge.x) { normal = v.xyz * mix(-1.0, 1.0, step(0.0, q.y)); }
    if (edge.z < min(edge.x, edge.y)) { normal = w.xyz * mix(-1.0, 1.0, step(0.0, q.z)); }

    float bevel = min(max(edge.x,edge.y),min(max(edge.y,edge.z),max(edge.z,edge.x)));
    vec2 sheet = vec2(q.x+q.z,q.y);
    if (edge.y<min(edge.x,edge.z)) { sheet = q.xz; }
    if (key>=20.0) {
        float radius = length(q.xz);
        float radial = size.x-radius;
        float angle = atan(q.z,sideOf(q.x)*max(0.000001,abs(q.x)));
        if (i>=360 && i<520 && (i-360)%80>=6 && (i-360)%80<12) { angle -= t*sideOf(p.x); }
        bevel = max(edge.y,radial);
        if (radial<edge.y) {
            normal = normalize(q.x*u.xyz+q.z*w.xyz);
            sheet = vec2(radius*cos(angle)+0.53*radius*sin(angle),q.y);
        } else {
            normal = v.xyz*sideOf(q.y);
            sheet = vec2(cos(angle),sin(angle))*radius;
        }
    }
    vec4 alloy = ironAt(sheet*1.71);
    float lip = 1.0-smoothstep(0.0,0.013+0.011*alloy.x,bevel);
    vec3 lit = foundry(p,ray,normal,sheet,1.0,sunlit);
    float edgeLight = sat(0.31-0.57*normal.z-0.33*normal.y);
    lit += vec3(0.261,0.207,0.159)*lip*edgeLight*(0.51+0.69*alloy.z);
    if (key<3.0) {
        float bevelLight = smoothstep(0.171,0.93,0.49-0.47*normal.x);
        float polish = pow(sat(1.0+dot(ray,normal)),3.0);
        float root = 1.0-smoothstep(-0.931,-0.719,st.y-0.07*alloy.y);
        float heat = sat(root*(0.571+0.431*alloy.x));
        float cut = 0.5+0.5*sin(q.y*137.11+alloy.x*7.711);
        float temper = smoothstep(0.043,0.111,abs(st.z))*sq(alloy.y);
        lit *= 0.83+0.711*bevelLight+0.19*cut;
        lit += vec3(0.17,0.157,0.139)*temper*sat(-normal.z);
        lit += vec3(0.219,0.211,0.201)*polish*sunlit;
        lit += vec3(0.261,0.091,0.017)*sq(sat(0.57-0.53*st.y))*alloy.y;
        lit += melt(heat)*heat*(0.047+0.071*alloy.z);
        return lit;
    }
    if (key==6.0) {
        vec3 light = vec3(11.771,4.71,1.091);
        if (p.y>9.71) { light = vec3(3.71,4.51,5.111); }
        float housing = sat(-normal.x*sideOf(p.x)+0.93*sat(-normal.z)+0.29*normal.y);
        vec2 windowUV = st.yz;
        if (abs(normal.z)>0.53) { windowUV = st.xy; }
        float lens = 1.0-smoothstep(0.47,0.93,length(windowUV));
        return lit+light*housing*lens*(0.27+1.731*alloy.y);
    }
    if (key==7.0 || key==9.0) {
        lit += vec3(0.511,0.18,0.009)*sat(0.53-0.21*normal.y-0.47*normal.z)*alloy.x;
    }
    if (key>=20.0) {
        float stripe = bell((abs(st.y)-0.81)*19.0);
        float joint = 0.59+0.41*smoothstep(0.67,0.971,abs(st.y));
        lit *= joint;
        lit += vec3(0.231,0.131,0.071)*stripe*alloy.y;
        if (key==24.0) { lit += vec3(0.131,0.117,0.103)*alloy.y; }
        vec3 spout = vec3(sideOf(p.x)*4.171,3.451,9.91)-p;
        float spill = 1.0/(0.131+dot(spout,spout)*2.17);
        lit += vec3(0.561,0.117,0.009)*spill*sat(0.091+dot(normal,normalize(spout+vec3(0.00001))))*alloy.y;
        float scratch = smoothstep(0.661,0.887,alloy.y+0.171*alloy.z);
        lit += vec3(0.31,0.137,0.051)*scratch*sq(sat(normal.x*-sideOf(p.x)+0.11));
    }
    if (key==5.0 || key==8.0) {
        vec2 grid = fract(0.811*sheet)-vec2(0.5);
        float seam = max(abs(grid.x),abs(grid.y));
        float rivet = bell((length(abs(grid)-vec2(0.411))-0.027)*91.0);
        lit *= 1.0-0.59*smoothstep(0.461,0.491,seam);
        lit += vec3(0.09,0.073,0.059)*rivet*alloy.z;
    }
    if (i>=240 && i<360) {
        float bearing = length(st.xz);
        float edgeBand = bell(17.31*(bearing-0.79));
        if (key==22.0) {
            lit *= 0.511+0.51*bearing;
            lit += vec3(0.171,0.139,0.097)*edgeBand;
            lit += vec3(0.311,0.197,0.093)*(1.0-smoothstep(0.231,0.317,bearing))*alloy.x;
        }
        float heat = smoothstep(0.411,0.97,alloy.x+0.31*alloy.y);
        lit += vec3(0.291,0.091,0.019)*lip*heat;
        lit *= 0.57+0.731*alloy.x;
    }
    vec3 lamp = vec3(4.921*sideOf(p.x),2.671,7.291)-p;
    float glare = sat(dot(normalize(lamp+vec3(0.00001)),normal));
    lit += vec3(0.137,0.047,0.009)*glare*alloy.y/(0.091+dot(lamp,lamp));
    float spill = bell((abs(p.x)-5.47)*1.071)*bell((p.y-2.997)*0.911)*bell((p.z-9.41)*0.71);
    lit += vec3(0.231,0.079,0.017)*sq(alloy.y)*spill*sat(-normal.z+0.317);
    return lit;
}
vec3 moltenRing(vec3 p, vec3 ray, float k, float sunlit) {
    vec3 q = p-wheel(k);
    vec3 axis = axial(k);
    float h = dot(axis,q);
    vec3 radial = q-axis*h;
    float radius = length(radial);
    vec3 unit = radial/radius;
    float r = wheelR(k);
    float outside = r+0.017-radius;
    float inside = radius-r+0.311+0.081*k;
    vec3 n = sideOf(h)*axis;
    float rim = min(outside,inside);
    if (rim<gauge(k)-abs(h)) { n = sideOf(outside-inside)*unit; }
    vec2 ring = turn(vec2(q.x,dot(q,radiusAxis(k,1.57079633))),-spin(k));
    vec4 fire = ironAt(ring*0.971+vec2(h));
    vec4 grit = ironAt(ring*2.131+vec2(0.117*cos(turnTime()),0.137*sin(turnTime())));
    float bottom = (1.0-smoothstep(0.01,0.13,h+gauge(k)-0.047*fire.y));
    float alloy = sat(0.19*fire.z+0.77*fire.x+0.51*grit.y+0.39*grit.w-0.42);
    float heat = bottom*(0.171+0.829*alloy)+0.09*bell(9.0*(inside-0.09));
    vec3 c = foundry(p,ray,n,ring,0.79,sunlit);
    c += melt(alloy)*heat*(0.17+1.31*fire.y+0.29*grit.z);
    float channel = bell(47.1*(inside-0.131));
    c += melt(grit.y)*channel*bottom*sq(fire.y);
    c += vec3(1.31,0.231,0.007)*bell(71.0*(inside-0.037))*sat(0.17-h);
    return c;
}
vec3 bath(vec3 p, vec3 ray, int id, float t, float sunlit) {
    vec2 rel = p.xz-vec2(0.0,14.31);
    float r = length(rel);
    float angle = atan(rel.y,sideOf(rel.x)*max(abs(rel.x),0.00001));
    vec4 metal = ironAt(p.xz+vec2(0.093*cos(t),0.091*sin(t)));
    if (id==1125) {
        vec4 flow = ironAt(turn(rel,t)*0.61+0.19*(metal.yx-vec2(0.5)));
        float boil = sat(0.431*flow.x+0.479*flow.y+0.19*metal.z+0.437*flow.w);
        return melt(boil)*(0.57+1.17*flow.x+0.411*metal.z);
    }
    if (id==1123 || id==1124) {
        vec3 radial = normalize(vec3(rel.x,0.0,rel.y));
        vec3 n = radial;
        if (r<3.711) { n = -n; }
        if (p.y>2.109 && r<4.046) { n = vec3(0.0,1.0,0.0); }
        vec2 uv = vec2(p.x+0.311*p.z,p.y);
        vec3 c = foundry(p,ray,n,uv,0.91,sunlit);
        vec4 scale = ironAt(uv*0.971);
        vec4 runoff = ironAt(uv*vec2(1.311,0.39)+vec2(0.0,9.0*fract(time)));
        float crest = bell(19.7*(p.y-2.11));
        float seam = bell(13.31*sin(angle*13.0));
        c *= (0.71+0.471*scale.z)*(1.0-0.73*seam);
        c += vec3(0.21,0.047,0.013)*scale.x*(0.37+0.91*crest);
        float spill = smoothstep(0.59,0.913,0.911*runoff.x+0.31*runoff.y+0.19*runoff.w);
        float width = 0.231+0.19*scale.x;
        float flow = bell((p.x-0.279-0.117*sin(3.91*p.y+3.0*t))/width)*step(p.z,14.31);
        float edge = (0.11+0.57*spill)*crest+(0.051+0.619*spill)*flow;
        float crust = 0.29+1.49*sq(scale.x);
        edge += bell(63.71*(p.y-1.539))*sq(scale.y)*0.057;
        c *= crust;
        c += vec3(0.219,0.101,0.047)*sq(radial.x)*scale.z;
        vec4 patina = ironAt(uv*2.731);
        float stud = length(vec2(0.53*sin(angle*23.0),p.y-1.891));
        c += vec3(0.211,0.137,0.071)*bell((stud-0.031)*171.0)*scale.x;
        float molten = bell(0.91*(abs(p.x)-3.517))*sq(scale.y);
        c += vec3(0.831,0.231,0.037)*molten*sq(patina.z);
        float oxidation = smoothstep(0.341,0.731,0.771*scale.x+0.231*patina.z+0.131*patina.y);
        float mottled = 0.19+0.391*patina.z+1.131*oxidation;
        c *= mottled;
        c += vec3(0.071,0.053,0.047)*patina.w*oxidation;
        c += vec3(0.417,0.079,0.011)*sq(scale.y)*sq(radial.x)*sq(patina.z);
        c += vec3(0.531,0.097,0.007)*sq(spill)*sat(2.2-p.y)*sq(oxidation);
        return c+melt(runoff.y+0.19*metal.z)*edge;
    }
    float slag = metal.x;
    float groove = abs(slag-0.49);
    vec3 floorC = vec3(0.021,0.031,0.037)*(0.41+0.871*metal.y);
    vec2 grid = abs(fract(p.xz*0.45)-vec2(0.5));
    floorC *= 0.43+0.57*smoothstep(0.01,0.04,min(grid.x,grid.y));
    float wet = exp(-0.431*max(0.0,r-3.91));
    float river = exp(-57.0*groove)*sq(metal.y);
    float light = bell(0.79*(r-5.711));
    return floorC+vec3(0.411,0.071,0.017)*wet*metal.z+melt(slag)*(0.611+1.27*metal.w+river)*(river*wet+light);
}
vec3 pours(vec3 eye, vec3 ray, vec3 under, float depth, float t) {
    vec3 sum = under;
    float inv = 1.0/max(dot(ray.xz,ray.xz),0.001);
    for (int i = 0; i<21; i++) {
        vec4 source = texelFetch(feedTex,ivec2(0,i),0);
        vec2 xz = source.xz-eye.xz;
        float d = dot(xz,ray.xz)*inv;
        float y = eye.y+d*ray.y;
        if (d>depth+1.71 || y>source.y+0.631 || y< -0.71) { continue; }
        vec2 off = xz-d*ray.xz;
        float view = dot(off,off);
        if (view>2.21) { continue; }
        vec4 jet = texelFetch(feedTex,ivec2(1,i),0);
        float fall = max(0.0,source.y-y);
        vec2 aim = xz+jet.xy*sqrt(fall);
        d = dot(aim,ray.xz)*inv;
        if (d>depth+0.491) { continue; }
        y = eye.y+d*ray.y;
        if (y>source.y+0.119 || y<jet.z-0.191) { continue; }
        float k = float(i);
        float phase = 11.71*sqrt(0.051+max(0.0,source.y-y))-13.0*t+3.71*k;
        float wobble = 0.009*sin(phase)+0.005*cos(phase*2.0+3.711*k);
        vec2 across = normalize(vec2(ray.z,-ray.x));
        float u = dot(across,aim-d*ray.xz)+wobble*smoothstep(0.01,0.411,fall);
        float mask = smoothstep(-0.117,0.017,depth-d)*smoothstep(-0.11,0.01,source.y-y);
        mask *= smoothstep(-0.137,0.071,y-jet.z);
        float scale = source.w*(1.0+0.171*sin(phase*3.0))*inversesqrt(1.0+0.37*fall);
        vec4 fold = ironAt(vec2(3.71*u+0.073*sin(phase),0.57*y+9.0*fract(time)+k));
        float strand = abs(u)/scale+0.917*(fold.x-0.51);
        float core = 1.0-smoothstep(0.531,1.391,strand);
        float halo = 0.079*bell(0.41*strand)+0.031*bell(9.1*u);
        float ripple = sat(0.411*fold.x+0.771*fold.y+0.39*fold.w);
        float feed = 0.531+0.27*fold.x;
        if (i<15) { feed *= 0.51+0.49*sq(sat(0.5+0.5*sin(4.0*t+k*3.71))); }
        if (i>=17) {
            float spill = smoothstep(0.371,0.739,fold.y+0.231*fold.x+0.17*cos(k+3.0*t));
            feed *= 0.11+0.731*spill;
        }
        if (i==1) {
            float sideA = 0.171+0.079*fold.x+0.037*cos(2.71*y-7.0*t);
            float sideB = 0.217+0.061*fold.y+0.017*cos(4.71*y-11.0*t);
            float breakUp = smoothstep(0.39,0.83,fold.x+0.33*fold.y);
            float splash = bell(39.71*(u-sideA))+bell(27.11*(u+sideB));
            core += smoothstep(0.0,1.17,fall)*splash*breakUp;
            feed = 0.97+0.311*breakUp;
        }
        if (i==2 || i==3 || i==11 || i==14 || i==6 || i==9) { feed += 0.419; }
        if (i==0 || i==5 || i==10) { feed *= 0.031*sq(fold.w); }
        sum += melt(ripple*0.91)*(core+halo)*mask*feed*(0.47+1.13*fold.z);
    }
    return sum;
}
vec3 horizon(vec3 eye, vec3 ray, float t) {
    float smog = fbm(4.8 * ray.xy + vec2(0.32 * cos(t), 0.32 * sin(t)));
    float highSteam = fbm(ray.xy * vec2(8.5, 3.6) + vec2(0.0, -0.45 * sin(t)));
    // Dark smoky steel-foundry vault with warm molten furnace underglow & cool grey steam columns.
    vec3 vault = vec3(0.022, 0.026, 0.032) + vec3(0.11, 0.125, 0.145) * smoothstep(0.32, 0.78, highSteam) * smoothstep(-0.1, 0.55, ray.y);
    float coreLift = exp(-sq(ray.x * 2.2)) * exp(-2.2 * abs(ray.y - 0.08));
    vault += vec3(0.279, 0.073, 0.009) * (0.45 + 0.55 * sq(smog)) * coreLift;
    return vault;
}

vec4 draw(vec2 uv) {
    float t = turnTime();
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec2 tile = ray.xy/(abs(ray.xy)+vec2(ray.z));
    vec3 hit = trace(eye,ray,37.0,tile,0);
    hit = machine(eye,ray,hit);
    if (ray.y< -0.001) {
        float d = -eye.y/ray.y;
        if (d<hit.x) { hit = vec3(d,1126.0,0.0); }
    }
    vec3 p = eye+ray*hit.x;
    float vis = transmission(p);
    vec3 c = vec3(0.0);
    if (hit.y<0.0) {
        c = horizon(eye,ray,t);
    } else if (hit.y<1120.0) {
        c = steelwork(p,ray,hit,t,vis);
    } else if (hit.y<1123.0) {
        c = moltenRing(p,ray,hit.y-1120.0,vis);
    } else {
        c = bath(p,ray,int(hit.y),t,vis);
    }
    return vec4(pours(eye,ray,c,hit.x,t),hit.x);
}

void main() { fragColor = draw(v_texCoord); }

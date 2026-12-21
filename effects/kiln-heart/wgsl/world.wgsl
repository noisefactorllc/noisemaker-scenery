// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    incline: f32,
    lift: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var ironSampler: sampler;
@group(0) @binding(2) var poseTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;
@group(0) @binding(4) var landTex: texture_2d<f32>;
@group(0) @binding(5) var binsTex: texture_2d<f32>;
@group(0) @binding(6) var feedTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn turnTime() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(a: f32) -> f32 { return exp(-a*a); }
fn sideOf(x: f32) -> f32 { return 2.0*step(0.0,x)-1.0; }
fn reciprocal(x: f32) -> f32 { return sideOf(x)/max(0.00000001,abs(x)); }
fn inverseRay(d: vec3f) -> vec3f {
    return (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.00000001));
}
fn camera() -> vec3f {
    return vec3f(2.717*(uniforms.travel-0.5),2.719+0.93*(uniforms.altitude-0.5),2.19*(uniforms.approach-0.5));
}
fn sun() -> vec3f { return vec3f(-0.213,1.0,0.171); }
fn projectSun(p: vec3f) -> vec2f {
    return (p.xz-p.y*sun().xz-vec2f(0.0,14.31))/12.0;
}
// The tilt frame carries the tooth roots, heated rims, suspension
// and discharge nozzles. Only the rim and teeth turn in this frame.
fn wheelR(k: f32) -> f32 { return 1.817+1.907*k; }
fn wheelA(k: f32) -> f32 {
    return (uniforms.incline-0.51)*(0.173-0.049*k)*cos(2.91*k)+0.023*sin(turnTime()+k*2.1);
}
fn spin(k: f32) -> f32 {
    var t: f32 = turnTime();
    return t*(1.0-4.0*fract(0.5*k))+0.079*sin(3.0*t+k)+0.191*k;
}
fn gauge(k: f32) -> f32 { return 0.193+0.061*k; }
fn wheel(k: f32) -> vec3f {
    return vec3f(0.0,5.371+1.373*k+0.719*(uniforms.lift-0.5),14.31);
}
fn axial(k: f32) -> vec3f {
    var a: f32 = wheelA(k);
    return vec3f(0.0,cos(a),sin(a));
}
fn radiusAxis(k: f32, theta: f32) -> vec3f {
    var a: f32 = wheelA(k);
    return vec3f(cos(theta),-sin(theta)*sin(a),sin(theta)*cos(a));
}
fn viewRay(uv: vec2f) -> vec3f {
    var eye: vec3f = camera();
    var t: f32 = turnTime();
    var aspect: f32 = uniforms.resolution.x/uniforms.resolution.y;
    var narrow: f32 = 1.0-smoothstep(0.69,1.41,aspect);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.191);
    film = turn(film,0.019*sin(t*2.0));
    var pitch: f32 = 0.233+0.021*eye.z-0.047*(eye.y-2.719)+0.013*cos(t);
    var yz: vec2f = turn(vec2f(film.y,1.141-0.311*narrow),-pitch);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.069*eye.x-0.013*sin(t));
    return normalize(vec3f(xz.x,yz.x,max(0.001,xz.y)));
}
fn ironAt(p: vec2f) -> vec4f {
    let q = abs(fract(p/9.0)*2.0-vec2f(1.0))*766.999;
    return textureSampleLevel(landTex,ironSampler,(q+vec2f(0.5))/768.0,0.0);
}
fn transmission(p: vec3f) -> f32 {
    var uv: vec2f = projectSun(p);
    var q: vec2f = clamp((uv+vec2f(1.0))*192.0-vec2f(0.5),vec2f(0.0),vec2f(382.999));
    var base: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    var z: vec4f = vec4f(textureLoad(solarTex,base,0).x,textureLoad(solarTex,base+vec2i(1,0),0).x,
                  textureLoad(solarTex,base+vec2i(0,1),0).x,textureLoad(solarTex,base+vec2i(1,1),0).x);
    var amount: vec4f = smoothstep(vec4f(-0.087),vec4f(0.137),vec4f(p.y)-z+vec4f(0.13));
    var light: f32 = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    return mix(light,1.0,smoothstep(0.89,0.999,max(abs(uv.x),abs(uv.y))));
}
// A shared set of masks projects exact oriented components into
// perspective tiles and the overhead transmission atlas.
fn trace(eye: vec3f, ray: vec3f, limit: f32, tileUV: vec2f, viewId: i32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var tile: vec2i = clamp(vec2i((tileUV+vec2f(1.0))*vec2f(32.0,24.0)),vec2i(0),vec2i(63,47));
    for (var g: i32 = 0; g<14; g++) {
        var words: vec4f = textureLoad(binsTex,tile+vec2i(64*g,48*viewId),0);
        if (dot(words,vec4f(1.0))==0.0) { continue; }
        for (var lane: i32 = 0; lane<4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j<20; j++) {
                if (bits==0u) { break; }
                var i: i32 = 80*g+20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var origin: vec4f = textureLoad(poseTex,vec2i(0,i),0);
                var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
                var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
                var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
                var rel: vec3f = eye-origin.xyz;
                var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
                var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
                var extent: vec3f = vec3f(u.w,v.w,w.w);
                var inv: vec3f = inverseRay(d);
                var c0: vec3f = (-extent-o)*inv;
                var c1: vec3f = (extent-o)*inv;
                var lo: vec3f = min(c0,c1);
                var hi: vec3f = max(c0,c1);
                var nearT: f32 = max(lo.x,max(lo.y,lo.z));
                var farT: f32 = min(hi.x,min(hi.y,hi.z));
                if (nearT>=min(best.x,farT) || farT<0.0) { continue; }
                if (origin.w>=20.0) {
                    var a: f32 = dot(d.xz,d.xz);
                    if (a>0.000000001) {
                        var middle: f32 = -dot(o.xz,d.xz)/a;
                        var r: vec2f = o.xz+d.xz*middle;
                        var h: f32 = sq(extent.x)-dot(r,r);
                        if (h<=0.0) { continue; }
                        var span: f32 = sqrt(h/a);
                        nearT = max(nearT,middle-span);
                        farT = min(farT,middle+span);
                    } else if (dot(o.xz,o.xz)>sq(extent.x)) { continue; }
                }
                if (nearT>0.0 && nearT<min(best.x,farT)) {
                    best = vec3f(nearT,f32(i),farT-nearT);
                }
            }
        }
    }
    return best;
}
// Intersect an annular cylinder, retaining both intervals across the bore.
fn sleeve(o: vec3f, d: vec3f, ring: f32, bore: f32, h: f32) -> f32 {
    var slab: vec2f = (vec2f(-h,h)-vec2f(o.y))*reciprocal(d.y);
    var lo: f32 = min(slab.x,slab.y);
    var hi: f32 = max(slab.x,slab.y);
    var a: f32 = dot(d.xz,d.xz);
    if (a<0.000000001) {
        var r: f32 = length(o.xz);
        if (r<ring && r>=bore && lo>0.0) { return lo; }
        return 131.0;
    }
    var mid: f32 = -dot(d.xz,o.xz)/a;
    var c: vec2f = o.xz+d.xz*mid;
    var dist: f32 = dot(c,c);
    var disc: f32 = ring*ring-dist;
    if (disc<=0.0) { return 131.0; }
    var delta: f32 = sqrt(disc/a);
    lo = max(lo,mid-delta);
    hi = min(hi,mid+delta);
    var inside: f32 = bore*bore-dist;
    if (inside>0.0) {
        var core: f32 = sqrt(inside/a);
        if (lo>=mid-core && lo<mid+core) { lo = mid+core; }
    }
    if (lo<hi && lo>0.0) { return lo; }
    return 131.0;
}
fn machine(eye: vec3f, ray: vec3f, raw: vec3f) -> vec3f {
    var hit: vec3f = raw;
    for (var i: i32 = 0; i<3; i++) {
        var k: f32 = f32(i);
        var rel: vec3f = eye-wheel(k);
        var a: f32 = -wheelA(k);
        var o: vec3f = vec3f(rel.x,turn(rel.yz,a));
        var d: vec3f = vec3f(ray.x,turn(ray.yz,a));
        var r: f32 = wheelR(k);
        var distanceT: f32 = sleeve(o,d,r+0.017,r-0.311-0.081*k,gauge(k));
        if (distanceT<hit.x) { hit = vec3f(distanceT,1120.0+k,0.0); }
    }
    var local: vec3f = eye-vec3f(0.0,1.011,14.31);
    var apron: f32 = sleeve(local,ray,3.931,3.679,1.107);
    if (apron<hit.x) { hit = vec3f(apron,1123.0,0.0); }
    var lip: f32 = sleeve(local-vec3f(0.0,0.991,0.0),ray,4.047,3.661,0.11);
    if (lip<hit.x) { hit = vec3f(lip,1124.0,0.0); }
    var steel: f32 = sleeve(local-vec3f(0.0,1.059,0.0),ray,3.701,0.0,0.037);
    if (steel<hit.x) { hit = vec3f(steel,1125.0,0.0); }
    return hit;
}
// Polished ridges, scale, and reflected glow from the bath and the
// overhead belt. The roughness varies within the same casting.
fn foundry(p: vec3f, ray: vec3f, n: vec3f, sheet: vec2f, rough: f32, sunlit: f32) -> vec3f {
    var m: vec4f = ironAt(sheet*0.891);
    var f: vec4f = ironAt(sheet*2.371);
    var rust: f32 = smoothstep(0.317,0.71,0.5*m.x+0.37*f.x+0.31*m.y);
    var gunmetal: vec3f = mix(vec3f(0.037,0.047,0.053),vec3f(0.091,0.063,0.047),rust*rough);
    gunmetal *= (0.39+0.79*m.y+0.431*f.z)*(1.0-0.371*rough*f.w);
    var furnace: vec3f = vec3f(0.0,2.13,14.31)-p;
    var atten: f32 = 1.0/(1.0+0.037*dot(furnace,furnace));
    var dir: vec3f = normalize(furnace);
    var g: vec3f = normalize(n+0.179*rough*(m.xyz-vec3f(0.5)));
    var r: vec3f = reflect(ray,g);
    var fres: f32 = pow(sat(1.0+dot(ray,g)),3.2);
    var spec: f32 = pow(sat(dot(r,dir)),23.0);
    var underLit: f32 = sat(dot(g,dir)*0.711+0.29);
    var coolTop: f32 = sat(g.y*0.57+0.43);
    var c: vec3f = gunmetal*(vec3f(0.47,0.579,0.71)*coolTop*(0.61+0.91*sunlit)+vec3f(3.731,1.131,0.231)*underLit*atten);
    c += vec3f(1.31,0.53,0.137)*spec*atten*(0.43+0.6*f.z);
    c += vec3f(0.231,0.273,0.331)*fres*coolTop*(0.271+0.73*m.y);
    var along: f32 = max(0.0,dot(furnace.xz,r.xz)/max(dot(r.xz,r.xz),0.0001));
    var miss: f32 = length(furnace.xz-r.xz*along);
    var rise: f32 = p.y+along*r.y;
    var belt: f32 = (1.0-smoothstep(4.31,6.81,miss))*bell(0.531*(rise-7.771));
    c += vec3f(0.217,0.091,0.019)*belt*(0.311+0.917*sq(f.y));
    var rim: f32 = pow(sat(dot(r,normalize(sun()))),71.0);
    c += vec3f(1.21,1.31,1.417)*rim*sunlit;
    return c;
}
fn melt(x: f32) -> vec3f {
    var red: vec3f = vec3f(2.711,0.231,0.005);
    var gold: vec3f = vec3f(7.31,2.09,0.179);
    var hot: vec3f = vec3f(13.51,9.211,3.419);
    return mix(mix(red,gold,smoothstep(0.193,0.691,x)),hot,smoothstep(0.69,0.97,x));
}
fn steelwork(p: vec3f, ray: vec3f, hit: vec3f, t: f32, sunlit: f32) -> vec3f {
    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex, vec2i(0, i), 0);
    var u: vec4f = textureLoad(poseTex, vec2i(1, i), 0);
    var v: vec4f = textureLoad(poseTex, vec2i(2, i), 0);
    var w: vec4f = textureLoad(poseTex, vec2i(3, i), 0);
    var rel: vec3f = p - origin.xyz;
    var q: vec3f = vec3f(dot(u.xyz, rel), dot(v.xyz, rel), dot(w.xyz, rel));
    var size: vec3f = vec3f(u.w, v.w, w.w);
    var st: vec3f = q / size;
    var key: f32 = origin.w;

    var edge: vec3f = size - abs(q);
    var normal: vec3f = u.xyz * mix(-1.0, 1.0, step(0.0, q.x));
    if (edge.y < edge.x) { normal = v.xyz * mix(-1.0, 1.0, step(0.0, q.y)); }
    if (edge.z < min(edge.x, edge.y)) { normal = w.xyz * mix(-1.0, 1.0, step(0.0, q.z)); }

    var bevel: f32 = min(max(edge.x,edge.y),min(max(edge.y,edge.z),max(edge.z,edge.x)));
    var sheet: vec2f = vec2f(q.x+q.z,q.y);
    if (edge.y<min(edge.x,edge.z)) { sheet = q.xz; }
    if (key>=20.0) {
        var radius: f32 = length(q.xz);
        var radial: f32 = size.x-radius;
        var angle: f32 = atan2(q.z,sideOf(q.x)*max(0.000001,abs(q.x)));
        if (i>=360 && i<520 && (i-360)%80>=6 && (i-360)%80<12) { angle -= t*sideOf(p.x); }
        bevel = max(edge.y,radial);
        if (radial<edge.y) {
            normal = normalize(q.x*u.xyz+q.z*w.xyz);
            sheet = vec2f(radius*cos(angle)+0.53*radius*sin(angle),q.y);
        } else {
            normal = v.xyz*sideOf(q.y);
            sheet = vec2f(cos(angle),sin(angle))*radius;
        }
    }
    var alloy: vec4f = ironAt(sheet*1.71);
    var lip: f32 = 1.0-smoothstep(0.0,0.013+0.011*alloy.x,bevel);
    var lit: vec3f = foundry(p,ray,normal,sheet,1.0,sunlit);
    var edgeLight: f32 = sat(0.31-0.57*normal.z-0.33*normal.y);
    lit += vec3f(0.261,0.207,0.159)*lip*edgeLight*(0.51+0.69*alloy.z);
    if (key<3.0) {
        var bevelLight: f32 = smoothstep(0.171,0.93,0.49-0.47*normal.x);
        var polish: f32 = pow(sat(1.0+dot(ray,normal)),3.0);
        var root: f32 = 1.0-smoothstep(-0.931,-0.719,st.y-0.07*alloy.y);
        var heat: f32 = sat(root*(0.571+0.431*alloy.x));
        var cut: f32 = 0.5+0.5*sin(q.y*137.11+alloy.x*7.711);
        var temper: f32 = smoothstep(0.043,0.111,abs(st.z))*sq(alloy.y);
        lit *= 0.83+0.711*bevelLight+0.19*cut;
        lit += vec3f(0.17,0.157,0.139)*temper*sat(-normal.z);
        lit += vec3f(0.219,0.211,0.201)*polish*sunlit;
        lit += vec3f(0.261,0.091,0.017)*sq(sat(0.57-0.53*st.y))*alloy.y;
        lit += melt(heat)*heat*(0.047+0.071*alloy.z);
        return lit;
    }
    if (key==6.0) {
        var light: vec3f = vec3f(11.771,4.71,1.091);
        if (p.y>9.71) { light = vec3f(3.71,4.51,5.111); }
        var housing: f32 = sat(-normal.x*sideOf(p.x)+0.93*sat(-normal.z)+0.29*normal.y);
        var windowUV: vec2f = st.yz;
        if (abs(normal.z)>0.53) { windowUV = st.xy; }
        var lens: f32 = 1.0-smoothstep(0.47,0.93,length(windowUV));
        return lit+light*housing*lens*(0.27+1.731*alloy.y);
    }
    if (key==7.0 || key==9.0) {
        lit += vec3f(0.511,0.18,0.009)*sat(0.53-0.21*normal.y-0.47*normal.z)*alloy.x;
    }
    if (key>=20.0) {
        var stripe: f32 = bell((abs(st.y)-0.81)*19.0);
        var joint: f32 = 0.59+0.41*smoothstep(0.67,0.971,abs(st.y));
        lit *= joint;
        lit += vec3f(0.231,0.131,0.071)*stripe*alloy.y;
        if (key==24.0) { lit += vec3f(0.131,0.117,0.103)*alloy.y; }
        var spout: vec3f = vec3f(sideOf(p.x)*4.171,3.451,9.91)-p;
        var spill: f32 = 1.0/(0.131+dot(spout,spout)*2.17);
        lit += vec3f(0.561,0.117,0.009)*spill*sat(0.091+dot(normal,normalize(spout+vec3f(0.00001))))*alloy.y;
        var scratch: f32 = smoothstep(0.661,0.887,alloy.y+0.171*alloy.z);
        lit += vec3f(0.31,0.137,0.051)*scratch*sq(sat(normal.x*-sideOf(p.x)+0.11));
    }
    if (key==5.0 || key==8.0) {
        var grid: vec2f = fract(0.811*sheet)-vec2f(0.5);
        var seam: f32 = max(abs(grid.x),abs(grid.y));
        var rivet: f32 = bell((length(abs(grid)-vec2f(0.411))-0.027)*91.0);
        lit *= 1.0-0.59*smoothstep(0.461,0.491,seam);
        lit += vec3f(0.09,0.073,0.059)*rivet*alloy.z;
    }
    if (i>=240 && i<360) {
        var bearing: f32 = length(st.xz);
        var edgeBand: f32 = bell(17.31*(bearing-0.79));
        if (key==22.0) {
            lit *= 0.511+0.51*bearing;
            lit += vec3f(0.171,0.139,0.097)*edgeBand;
            lit += vec3f(0.311,0.197,0.093)*(1.0-smoothstep(0.231,0.317,bearing))*alloy.x;
        }
        var heat: f32 = smoothstep(0.411,0.97,alloy.x+0.31*alloy.y);
        lit += vec3f(0.291,0.091,0.019)*lip*heat;
        lit *= 0.57+0.731*alloy.x;
    }
    var lamp: vec3f = vec3f(4.921*sideOf(p.x),2.671,7.291)-p;
    var glare: f32 = sat(dot(normalize(lamp+vec3f(0.00001)),normal));
    lit += vec3f(0.137,0.047,0.009)*glare*alloy.y/(0.091+dot(lamp,lamp));
    var spill: f32 = bell((abs(p.x)-5.47)*1.071)*bell((p.y-2.997)*0.911)*bell((p.z-9.41)*0.71);
    lit += vec3f(0.231,0.079,0.017)*sq(alloy.y)*spill*sat(-normal.z+0.317);
    return lit;
}
fn moltenRing(p: vec3f, ray: vec3f, k: f32, sunlit: f32) -> vec3f {
    var q: vec3f = p-wheel(k);
    var axis: vec3f = axial(k);
    var h: f32 = dot(axis,q);
    var radial: vec3f = q-axis*h;
    var radius: f32 = length(radial);
    var unit: vec3f = radial/radius;
    var r: f32 = wheelR(k);
    var outside: f32 = r+0.017-radius;
    var inside: f32 = radius-r+0.311+0.081*k;
    var n: vec3f = sideOf(h)*axis;
    var rim: f32 = min(outside,inside);
    if (rim<gauge(k)-abs(h)) { n = sideOf(outside-inside)*unit; }
    var ring: vec2f = turn(vec2f(q.x,dot(q,radiusAxis(k,1.57079633))),-spin(k));
    var fire: vec4f = ironAt(ring*0.971+vec2f(h));
    var grit: vec4f = ironAt(ring*2.131+vec2f(0.117*cos(turnTime()),0.137*sin(turnTime())));
    var bottom: f32 = (1.0-smoothstep(0.01,0.13,h+gauge(k)-0.047*fire.y));
    var alloy: f32 = sat(0.19*fire.z+0.77*fire.x+0.51*grit.y+0.39*grit.w-0.42);
    var heat: f32 = bottom*(0.171+0.829*alloy)+0.09*bell(9.0*(inside-0.09));
    var c: vec3f = foundry(p,ray,n,ring,0.79,sunlit);
    c += melt(alloy)*heat*(0.17+1.31*fire.y+0.29*grit.z);
    var channel: f32 = bell(47.1*(inside-0.131));
    c += melt(grit.y)*channel*bottom*sq(fire.y);
    c += vec3f(1.31,0.231,0.007)*bell(71.0*(inside-0.037))*sat(0.17-h);
    return c;
}
fn bath(p: vec3f, ray: vec3f, id: i32, t: f32, sunlit: f32) -> vec3f {
    var rel: vec2f = p.xz-vec2f(0.0,14.31);
    var r: f32 = length(rel);
    var angle: f32 = atan2(rel.y,sideOf(rel.x)*max(abs(rel.x),0.00001));
    var metal: vec4f = ironAt(p.xz+vec2f(0.093*cos(t),0.091*sin(t)));
    if (id==1125) {
        var flow: vec4f = ironAt(turn(rel,t)*0.61+0.19*(metal.yx-vec2f(0.5)));
        var boil: f32 = sat(0.431*flow.x+0.479*flow.y+0.19*metal.z+0.437*flow.w);
        return melt(boil)*(0.57+1.17*flow.x+0.411*metal.z);
    }
    if (id==1123 || id==1124) {
        var radial: vec3f = normalize(vec3f(rel.x,0.0,rel.y));
        var n: vec3f = radial;
        if (r<3.711) { n = -n; }
        if (p.y>2.109 && r<4.046) { n = vec3f(0.0,1.0,0.0); }
        var uv: vec2f = vec2f(p.x+0.311*p.z,p.y);
        var c: vec3f = foundry(p,ray,n,uv,0.91,sunlit);
        var scale: vec4f = ironAt(uv*0.971);
        var runoff: vec4f = ironAt(uv*vec2f(1.311,0.39)+vec2f(0.0,9.0*fract(uniforms.time)));
        var crest: f32 = bell(19.7*(p.y-2.11));
        var seam: f32 = bell(13.31*sin(angle*13.0));
        c *= (0.71+0.471*scale.z)*(1.0-0.73*seam);
        c += vec3f(0.21,0.047,0.013)*scale.x*(0.37+0.91*crest);
        var spill: f32 = smoothstep(0.59,0.913,0.911*runoff.x+0.31*runoff.y+0.19*runoff.w);
        var width: f32 = 0.231+0.19*scale.x;
        var flow: f32 = bell((p.x-0.279-0.117*sin(3.91*p.y+3.0*t))/width)*step(p.z,14.31);
        var edge: f32 = (0.11+0.57*spill)*crest+(0.051+0.619*spill)*flow;
        var crust: f32 = 0.29+1.49*sq(scale.x);
        edge += bell(63.71*(p.y-1.539))*sq(scale.y)*0.057;
        c *= crust;
        c += vec3f(0.219,0.101,0.047)*sq(radial.x)*scale.z;
        var patina: vec4f = ironAt(uv*2.731);
        var stud: f32 = length(vec2f(0.53*sin(angle*23.0),p.y-1.891));
        c += vec3f(0.211,0.137,0.071)*bell((stud-0.031)*171.0)*scale.x;
        var molten: f32 = bell(0.91*(abs(p.x)-3.517))*sq(scale.y);
        c += vec3f(0.831,0.231,0.037)*molten*sq(patina.z);
        var oxidation: f32 = smoothstep(0.341,0.731,0.771*scale.x+0.231*patina.z+0.131*patina.y);
        var mottled: f32 = 0.19+0.391*patina.z+1.131*oxidation;
        c *= mottled;
        c += vec3f(0.071,0.053,0.047)*patina.w*oxidation;
        c += vec3f(0.417,0.079,0.011)*sq(scale.y)*sq(radial.x)*sq(patina.z);
        c += vec3f(0.531,0.097,0.007)*sq(spill)*sat(2.2-p.y)*sq(oxidation);
        return c+melt(runoff.y+0.19*metal.z)*edge;
    }
    var slag: f32 = metal.x;
    var groove: f32 = abs(slag-0.49);
    var floorC: vec3f = vec3f(0.021,0.031,0.037)*(0.41+0.871*metal.y);
    var grid: vec2f = abs(fract(p.xz*0.45)-vec2f(0.5));
    floorC *= 0.43+0.57*smoothstep(0.01,0.04,min(grid.x,grid.y));
    var wet: f32 = exp(-0.431*max(0.0,r-3.91));
    var river: f32 = exp(-57.0*groove)*sq(metal.y);
    var light: f32 = bell(0.79*(r-5.711));
    return floorC+vec3f(0.411,0.071,0.017)*wet*metal.z+melt(slag)*(0.611+1.27*metal.w+river)*(river*wet+light);
}
fn pours(eye: vec3f, ray: vec3f, under: vec3f, depth: f32, t: f32) -> vec3f {
    var sum: vec3f = under;
    var inv: f32 = 1.0/max(dot(ray.xz,ray.xz),0.001);
    for (var i: i32 = 0; i<21; i++) {
        var source: vec4f = textureLoad(feedTex,vec2i(0,i),0);
        var xz: vec2f = source.xz-eye.xz;
        var d: f32 = dot(xz,ray.xz)*inv;
        var y: f32 = eye.y+d*ray.y;
        if (d>depth+1.71 || y>source.y+0.631 || y< -0.71) { continue; }
        var off: vec2f = xz-d*ray.xz;
        var view: f32 = dot(off,off);
        if (view>2.21) { continue; }
        var jet: vec4f = textureLoad(feedTex,vec2i(1,i),0);
        var fall: f32 = max(0.0,source.y-y);
        var aim: vec2f = xz+jet.xy*sqrt(fall);
        d = dot(aim,ray.xz)*inv;
        if (d>depth+0.491) { continue; }
        y = eye.y+d*ray.y;
        if (y>source.y+0.119 || y<jet.z-0.191) { continue; }
        var k: f32 = f32(i);
        var phase: f32 = 11.71*sqrt(0.051+max(0.0,source.y-y))-13.0*t+3.71*k;
        var wobble: f32 = 0.009*sin(phase)+0.005*cos(phase*2.0+3.711*k);
        var across: vec2f = normalize(vec2f(ray.z,-ray.x));
        var u: f32 = dot(across,aim-d*ray.xz)+wobble*smoothstep(0.01,0.411,fall);
        var mask: f32 = smoothstep(-0.117,0.017,depth-d)*smoothstep(-0.11,0.01,source.y-y);
        mask *= smoothstep(-0.137,0.071,y-jet.z);
        var scale: f32 = source.w*(1.0+0.171*sin(phase*3.0))*inverseSqrt(1.0+0.37*fall);
        var fold: vec4f = ironAt(vec2f(3.71*u+0.073*sin(phase),0.57*y+9.0*fract(uniforms.time)+k));
        var strand: f32 = abs(u)/scale+0.917*(fold.x-0.51);
        var core: f32 = 1.0-smoothstep(0.531,1.391,strand);
        var halo: f32 = 0.079*bell(0.41*strand)+0.031*bell(9.1*u);
        var ripple: f32 = sat(0.411*fold.x+0.771*fold.y+0.39*fold.w);
        var feed: f32 = 0.531+0.27*fold.x;
        if (i<15) { feed *= 0.51+0.49*sq(sat(0.5+0.5*sin(4.0*t+k*3.71))); }
        if (i>=17) {
            var spill: f32 = smoothstep(0.371,0.739,fold.y+0.231*fold.x+0.17*cos(k+3.0*t));
            feed *= 0.11+0.731*spill;
        }
        if (i==1) {
            var sideA: f32 = 0.171+0.079*fold.x+0.037*cos(2.71*y-7.0*t);
            var sideB: f32 = 0.217+0.061*fold.y+0.017*cos(4.71*y-11.0*t);
            var breakUp: f32 = smoothstep(0.39,0.83,fold.x+0.33*fold.y);
            var splash: f32 = bell(39.71*(u-sideA))+bell(27.11*(u+sideB));
            core += smoothstep(0.0,1.17,fall)*splash*breakUp;
            feed = 0.97+0.311*breakUp;
        }
        if (i==2 || i==3 || i==11 || i==14 || i==6 || i==9) { feed += 0.419; }
        if (i==0 || i==5 || i==10) { feed *= 0.031*sq(fold.w); }
        sum += melt(ripple*0.91)*(core+halo)*mask*feed*(0.47+1.13*fold.z);
    }
    return sum;
}
fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var smog: f32 = fbm(4.8 * ray.xy + vec2f(0.32 * cos(t), 0.32 * sin(t)));
    var highSteam: f32 = fbm(ray.xy * vec2f(8.5, 3.6) + vec2f(0.0, -0.45 * sin(t)));
    // Dark smoky steel-foundry vault with warm molten furnace underglow & cool grey steam columns.
    var vault: vec3f = vec3f(0.022, 0.026, 0.032) + vec3f(0.11, 0.125, 0.145) * smoothstep(0.32, 0.78, highSteam) * smoothstep(-0.1, 0.55, ray.y);
    var coreLift: f32 = exp(-sq(ray.x * 2.2)) * exp(-2.2 * abs(ray.y - 0.08));
    vault += vec3f(0.279, 0.073, 0.009) * (0.45 + 0.55 * sq(smog)) * coreLift;
    return vault;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = turnTime();
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var tile: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var hit: vec3f = trace(eye,ray,37.0,tile,0);
    hit = machine(eye,ray,hit);
    if (ray.y< -0.001) {
        var d: f32 = -eye.y/ray.y;
        if (d<hit.x) { hit = vec3f(d,1126.0,0.0); }
    }
    var p: vec3f = eye+ray*hit.x;
    var vis: f32 = transmission(p);
    var c: vec3f = vec3f(0.0);
    if (hit.y<0.0) {
        c = horizon(eye,ray,t);
    } else if (hit.y<1120.0) {
        c = steelwork(p,ray,hit,t,vis);
    } else if (hit.y<1123.0) {
        c = moltenRing(p,ray,hit.y-1120.0,vis);
    } else {
        c = bath(p,ray,i32(hit.y),t,vis);
    }
    return vec4f(pours(eye,ray,c,hit.x,t),hit.x);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

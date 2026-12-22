// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    blossom: f32,
    sunbeams: f32,
    breeze: f32,
    moss: f32,
    petals: f32,
    drift: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var gardenTex: texture_2d<f32>;
@group(0) @binding(2) var bedTex: texture_2d<f32>;
@group(0) @binding(3) var sprigsTex: texture_2d<f32>;
@group(0) @binding(4) var latticeTex: texture_2d<f32>;
@group(0) @binding(5) var occlusionTex: texture_2d<f32>;
@group(0) @binding(6) var lightTex: texture_2d<f32>;
@group(0) @binding(7) var softTex: texture_2d<f32>;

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

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn residue(x: f32, p: f32) -> f32 { return x-p*floor(x/p); }
// Only integral row names come through here. Division followed by
// fract can round a row down by one after the walk wraps.

fn walk() -> f32 { return 24.0*fract(uniforms.travel); }

fn bendX(z: f32) -> f32 {
    var a: f32 = z*0.2617993878;
    return 1.117*sin(a)-0.351*cos(2.0*a+0.45);
}

fn camera() -> vec3f {
    var t: f32 = clockPhase();
    return vec3f(bendX(walk())+0.72*(uniforms.drift-0.5)+0.055*sin(t),1.48+0.032*cos(2.0*t),0.0);
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var eye: vec3f = camera();
    var aim: vec3f = vec3f(bendX(walk()+10.0)+0.2*(eye.x-bendX(walk())),1.54,11.5);
    var fwd: vec3f = normalize(aim-eye);
    var right: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),fwd));
    return normalize(0.82*fwd+film.x*right+film.y*cross(fwd,right));
}

fn sun() -> vec3f { return normalize(vec3f(0.883,1.0,0.937)); }

fn field(p: vec2f, period: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    var y: f32 = i.y-period*floor(i.y/period);
    var z: f32 = y+1.0;
    if (z>=period) { z=0.0; }
    return mix(mix(hashCell(vec2f(i.x,y)),hashCell(vec2f(i.x+1.0,y)),f.x),
               mix(hashCell(vec2f(i.x,z)),hashCell(vec2f(i.x+1.0,z)),f.x),f.y);
}
fn periodic(p: vec2f, freq: f32) -> f32 { return field(p*freq,24.0*freq); }

fn filterbed(uv: vec2f) -> vec4f {
    var q: vec2f = uv*vec2f(512.0,768.0)-vec2f(0.5);
    var a: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var y: i32 = a.y;
    var z: i32 = a.y+1;
    if (y<0) { y=767; }
    if (z>=768) { z=0; }
    var l: vec4f = textureLoad(bedTex,vec2i(a.x,y),0);
    var r: vec4f = textureLoad(bedTex,vec2i(a.x+1,y),0);
    var s: vec4f = textureLoad(bedTex,vec2i(a.x,z),0);
    var t: vec4f = textureLoad(bedTex,vec2i(a.x+1,z),0);
    return mix(mix(l,r,f.x),mix(s,t,f.x),f.y);
}
fn underfoot(xz: vec2f) -> vec4f {
    var st: vec2f = vec2f(clamp(xz.x/16.0+0.5,0.0011,0.9989),fract(xz.y/24.0));
    return filterbed(st);
}
fn filtersoft(uv: vec2f) -> vec4f {
    var q: vec2f = uv*vec2f(512.0,160.0)-vec2f(0.5);
    var a: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var y: i32 = a.y;
    var z: i32 = a.y+1;

    var l: vec4f = textureLoad(softTex,vec2i(a.x,y),0);
    var r: vec4f = textureLoad(softTex,vec2i(a.x+1,y),0);
    var s: vec4f = textureLoad(softTex,vec2i(a.x,z),0);
    var t: vec4f = textureLoad(softTex,vec2i(a.x+1,z),0);
    return mix(mix(l,r,f.x),mix(s,t,f.x),f.y);
}
fn filtergarden(uv: vec2f) -> vec4f {
    var q: vec2f = uv*vec2f(1024.0,320.0)-vec2f(0.5);
    var a: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var y: i32 = a.y;
    var z: i32 = a.y+1;

    var l: vec4f = textureLoad(gardenTex,vec2i(a.x,y),0);
    var r: vec4f = textureLoad(gardenTex,vec2i(a.x+1,y),0);
    var s: vec4f = textureLoad(gardenTex,vec2i(a.x,z),0);
    var t: vec4f = textureLoad(gardenTex,vec2i(a.x+1,z),0);
    return mix(mix(l,r,f.x),mix(s,t,f.x),f.y);
}
fn atlas(kind: f32, uv: vec2f, footprint: f32) -> vec4f {
    var coord: vec2f = vec2f(96.0*kind,0.0)+uv*vec2f(96.0,320.0);
    if (kind>=6.0) {
        var i: f32 = kind-6.0;
        var cell: vec2f = vec2f(residue(i,2.0),floor(i*0.5));
        coord = vec2f(576.0,0.0)+(cell+vec2f(uv.x,1.0-uv.y))*vec2f(224.0,160.0);
    }
    var st: vec2f = clamp(coord,vec2f(1.01),vec2f(1022.99,318.99))/vec2f(1024.0,320.0);
    if (footprint<0.91) { return filtergarden(st); }
    if (footprint>1.97) { return filtersoft(st); }
    return mix(filtergarden(st),filtersoft(st),smoothstep(0.91,1.97,footprint));
}
fn filterlight(uv: vec2f) -> vec4f {
    var q: vec2f = uv*vec2f(432.0,864.0)-vec2f(0.5);
    var a: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var y: i32 = a.y;
    var z: i32 = a.y+1;
    if (y<0) { y=863; }
    if (z>=864) { z=0; }
    var l: vec4f = textureLoad(lightTex,vec2i(a.x,y),0);
    var r: vec4f = textureLoad(lightTex,vec2i(a.x+1,y),0);
    var s: vec4f = textureLoad(lightTex,vec2i(a.x,z),0);
    var t: vec4f = textureLoad(lightTex,vec2i(a.x+1,z),0);
    return mix(mix(l,r,f.x),mix(s,t,f.x),f.y);
}
fn shaft(p: vec3f) -> vec4f {
    var floorPoint: vec2f = p.xz-sun().xz*(p.y/sun().y);
    return filterlight(vec2f(clamp(floorPoint.x/12.0+0.5,0.0012,0.9988),fract(floorPoint.y/24.0)));
}

fn tileFor(ray: vec3f) -> vec2i {
    var slope: vec2f = ray.xy/max(0.0001,ray.z);
    return clamp(vec2i(floor(slope*vec2f(16.0,16.0)))+vec2i(40,24),vec2i(0),vec2i(79,47));
}

fn sky(ray: vec3f) -> vec3f {
    var lift: f32 = smoothstep(-0.07,0.39,ray.y);
    var v: f32 = noise2(ray.xy*3.17)+0.61*noise2(ray.xy*11.7)+0.42*noise2(ray.xy*43.1)+0.27*noise2(ray.xy*117.0);
    var hole: f32 = smoothstep(1.37,1.76,v);
    var flare: f32 = pow(sat(dot(ray,sun())),8.0);
    return vec3f(0.023,0.029,0.009)*(0.57+0.61*v)+vec3f(0.731,0.69,0.39)*(0.51+2.7*flare)*lift*hole;
}

fn air(color: vec3f, z: f32, ray: vec3f) -> vec3f {
    var f: f32 = smoothstep(3.91,21.0,z);
    var warm: f32 = pow(sat(dot(ray,sun())),6.0);
    var halo: f32 = exp(-19.1*sq(ray.y-0.091));
    var slope: vec2f = ray.xy/max(0.19,ray.z);
    var leaves: vec2f = vec2f(slope.x*11.73+camera().x*0.37,slope.y*17.0);
    var foliage: f32 = 0.191+0.331*noise2(leaves)+0.17*noise2(leaves*5.31)+0.091*noise2(leaves*11.7);
    var disk: f32 = exp(-43.0*dot(ray.xy-vec2f(0.283,0.143),ray.xy-vec2f(0.283,0.143)));
    var grove: vec3f = mix(vec3f(0.021,0.037,0.014),vec3f(0.227,0.231,0.129),halo*foliage);
    var fog: vec3f = grove+vec3f(0.49,0.371,0.231)*(warm+0.57*disk);
    return mix(color,fog,f);
}
fn carpentry(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var tile: vec2i = tileFor(ray);
    for (var g: i32 = 0; g < 4; g++) {
        var data: vec4f = textureLoad(occlusionTex,tile+vec2i(0,1152+48*g),0);
        for (var k: i32 = 0; k < 4; k++) {
            var bits: u32 = u32(data[k]);
            for (var l: i32 = 0; l < 24; l++) {
                if (bits==0u) { break; }
                var first: u32 = bits & (~bits+1u);
                var slot: i32 = i32(bitcast<u32>(f32(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                var i: i32 = 96*g+24*k+slot;
                var center: vec4f = textureLoad(latticeTex,vec2i(0,i),0);
                var u: vec4f = textureLoad(latticeTex,vec2i(1,i),0);
                var v: vec4f = textureLoad(latticeTex,vec2i(2,i),0);
                var w: vec4f = textureLoad(latticeTex,vec2i(3,i),0);
                var rel: vec3f = eye-center.xyz;
                var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
                var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
                var extent: vec3f = vec3f(u.w,v.w,w.w);
                var inv: vec3f = (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.000001));
                var l1: vec3f = (-extent-o)*inv;
                var l2: vec3f = (extent-o)*inv;
                var lo: vec3f = min(l1,l2);
                var hi: vec3f = max(l1,l2);
                var fromT: f32 = max(lo.x,lo.y);
                var toT: f32 = min(hi.x,hi.y);
                if (center.w!=1.0) {
                    var f: f32 = max(0.0000001,dot(d.xy,d.xy));
                    var t: f32 = -dot(o.xy,d.xy)/f;
                    var q: vec2f = o.xy+t*d.xy;
                    var disc: f32 = (u.w*u.w-dot(q,q))/f;
                    if (disc<0.0) { continue; }
                    fromT = t-sqrt(disc);
                    toT = t+sqrt(disc);
                }
                var hit: f32 = max(fromT,lo.z);
                if (center.w==2.0 && abs(o.z+hit*d.z)>extent.z-extent.x) {
                    var endZ: f32 = clamp(o.z+hit*d.z,-extent.z+extent.x,extent.z-extent.x);
                    var off: vec3f = o-vec3f(0.0,0.0,endZ);
                    var at: f32 = -dot(off,d);
                    var q: vec3f = off+d*at;
                    var chord: f32 = extent.x*extent.x-dot(q,q);
                    if (chord<0.0) { continue; }
                    hit = at-sqrt(chord);
                }
                if (hit>0.001 && hit<min(best.x,min(toT,hi.z))) {
                    best = vec3f(hit,f32(i),center.w);
                }
            }
        }
    }
    return best;
}

fn cedar(hit: vec3f, p: vec3f) -> vec3f {
    var i: i32 = i32(hit.y);
    var rel: vec3f = p-textureLoad(latticeTex,vec2i(0,i),0).xyz;
    var u: vec4f = textureLoad(latticeTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(latticeTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(latticeTex,vec2i(3,i),0);
    var q: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    var n: vec3f = u.xyz*q.x+v.xyz*q.y;
    if (hit.z==2.0) { n += w.xyz*(q.z-clamp(q.z,-w.w+u.w,w.w-u.w)); }
    if (hit.z==1.0) {
        var d: vec3f = abs(q)/vec3f(u.w,v.w,w.w);
        n = u.xyz*q.x;
        if (d.y>d.x) { n=v.xyz*q.y; }
        if (d.z>max(d.x,d.y)) { n=w.xyz*q.z; }
    }
    n = normalize(n+vec3f(0.00001));
    var st: vec2f = vec2f((q.x+q.y)*19.0,q.z*1.41);
    var t: f32 = fbm(st);
    var grain: f32 = noise2(vec2f(st.x*9.73+2.11*t,st.y*3.71));
    var scar: f32 = smoothstep(0.17,0.23,grain+0.23*t);
    var bark: f32 = 0.24+0.893*sq(t)+0.83*grain+0.17*scar;
    var rind: f32 = smoothstep(0.53,0.77,0.41*t+0.59*noise2(st*vec2f(0.23,1.31))-0.17*p.y);
    var wood: vec3f = mix(vec3f(0.047,0.037,0.023),vec3f(0.053,0.071,0.017),uniforms.moss*rind);
    var side: f32 = sat(dot(n,sun()));
    var light: f32 = shaft(p+vec3f(0.0,0.0,walk())).x;
    var ao: f32 = 0.21+0.79*smoothstep(0.071,0.47,p.y);
    if (hit.z>=2.0) { wood *= vec3f(0.417,0.469,0.293); }
    return wood*ao*bark*(0.41+0.24*n.y+side*0.77+vec3f(8.71,6.31,3.13)*light*(0.17+0.83*side));
}
fn traceBed(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var t: f32 = 0.73;
    if (ray.y>0.52) { return limit; }
    var last: f32 = 0.0;
    for (var i: i32 = 0; i<71; i++) {
        if (t>=limit) { break; }
        var p: vec3f = eye+t*ray;
        if (p.y>3.39 || abs(p.x)>7.97) { break; }
        var h: f32 = p.y-underfoot(p.xz).x;
        if (h<0.0) {
            for (var k: i32 = 0; k < 6; k++) {
                var m: f32 = 0.5*(t+last);
                var q: vec3f = eye+m*ray;
                if (q.y>underfoot(q.xz).x) { last=m; } else { t=m; }
            }
            return t;
        }
        last=t;
        t+=max(0.057+0.014*t,h*0.47);
    }
    return limit;
}

fn flagstone(p: vec3f) -> vec3f {
    var q: vec2f = p.xz;
    var bed: vec4f = underfoot(q);
    var e: vec2f = vec2f(0.023,0.0);
    var n: vec3f = normalize(vec3f(underfoot(q-e).x-underfoot(q+e).x,2.0*e.x,underfoot(q-e.yx).x-underfoot(q+e.yx).x));
    var fine: f32 = periodic(q+vec2f(p.y*0.713,0.0),111.0);
    var grain: f32 = periodic(q+vec2f(0.0,p.y*0.871),29.0);
    var edges: f32 = abs(q.x-bendX(q.y));
    var patches: f32 = periodic(q,5.0)+0.63*periodic(q,11.0);
    var green: f32 = sat((1.0-bed.y)*uniforms.moss+bed.z+0.67*smoothstep(1.19,1.51,patches));
    var rock: vec3f = mix(vec3f(0.041,0.027,0.019),vec3f(0.131,0.113,0.087),bed.y*bed.w+0.211*grain);
    var turf: vec3f = vec3f(0.037,0.039,0.017)*(0.47+1.69*uniforms.moss*sq(patches));
    var base: vec3f = mix(rock,turf,green);
    var r: vec2f = q*27.0;
    var j: vec2f = floor(r);
    j.y = residue(j.y,648.0);
    var b: f32 = hashCell(j);
    var petal: vec2f = turn(fract(r)-vec2f(0.5),b*41.0);
    var drop: f32 = length(petal*vec2f(1.39,2.27));
    var drifted: f32 = 0.069+0.477*exp(-7.91*abs(edges-1.17))+0.097*smoothstep(1.47,2.11,edges);
    var fallen: f32 = smoothstep(0.49,0.89,n.y)*(1.0-smoothstep(0.31,0.63,drop))*step(b,uniforms.petals*drifted);
    base = mix(base,vec3f(0.387,0.207,0.317),fallen);
    var spot: f32 = shaft(p).x;
    var light: f32 = sat(dot(n,sun()));
    var contact: f32 = smoothstep(0.101,0.437,length(vec2f(edges-2.18,3.0*fract(p.z/3.0+0.5)-1.5)));
    var ao: f32 = 0.19+0.81*contact;
    return base*(0.39+0.69*grain+0.51*fine)*ao*(0.57+0.471*n.y+vec3f(8.17,6.39,3.71)*light*spot);
}
fn arbor(eye: vec3f, ray: vec3f, back: vec3f, limit: f32) -> vec4f {
    var tile: vec2i = tileFor(ray);
    var color: vec3f = vec3f(0.0);
    var remaining: f32 = 1.0;
    var depth: f32 = 0.0;
    for (var g: i32 = 0; g < 24; g++) {
        if (remaining<0.013 || f32(g)-1.717>=limit*ray.z) { break; }
        var data: vec4f = textureLoad(occlusionTex,tile+vec2i(0,g*48),0);
        for (var k: i32 = 0; k < 4; k++) {
            var bits: u32 = u32(data[k]);
            for (var j: i32 = 0; j<24; j++) {
                if (bits==0u || remaining<0.013) { break; }
                var first: u32 = bits & (~bits+1u);
                var slot: i32 = i32(bitcast<u32>(f32(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                var i: i32 = g*96+24*k+slot;
                var root: vec4f = textureLoad(sprigsTex,vec2i(0,i),0);
                var axis: vec4f = textureLoad(sprigsTex,vec2i(1,i),0);
                var rel: vec3f = root.xyz-eye;
                var denom: f32 = ray.z-axis.z*ray.x;
                if (denom<=0.012) { continue; }
                var d: f32 = (rel.z-axis.z*rel.x)/denom;
                if (d<=0.017 || d>=limit) { continue; }
                var delta: vec2f = d*ray.xy-rel.xy;
                var v: f32 = delta.y/axis.y;
                if (v<=0.0 || v>=1.0) { continue; }
                var tint: vec4f = textureLoad(sprigsTex,vec2i(2,i),0);
                var flex: f32 = axis.w*v*v+0.019*sin(tint.w+4.71*v)*v;
                var lead: f32 = min(0.211,0.41*abs(tint.z));
                var join: f32 = smoothstep(0.0,0.039+lead,v);
                flex += tint.z*(1.0-join);
                var u: f32 = 0.5+(delta.x-flex)/axis.x;
                if (u<=0.0 || u>=1.0) { continue; }
                var density: f32 = 160.0;
                if (root.w<6.0) { density=320.0; }
                var footprint: f32 = d*density/(max(0.071,abs(axis.y))*0.82*min(uniforms.resolution.y,uniforms.resolution.x*1.24));
                var flowerV: f32 = max(0.0,v-lead)/(1.0-lead);
                var leaf: vec4f = atlas(root.w,vec2f(u,flowerV),footprint);
                if (v<lead) {
                    var width: f32 = 0.0051+0.003*join;
                    var cover: f32 = min(0.017,0.0011*d);
                    var stem: f32 = 1.0-smoothstep(width-cover,width+cover,abs(u-0.5)*axis.x);
                    leaf = vec4f(0.041,0.032,0.011,1.0)*stem;
                }
                if (leaf.w<=0.001) { continue; }
                var p: vec3f = eye+ray*d;
                p.z += walk();
                var light: vec4f = shaft(p);
                var skyLight: f32 = 0.39+0.57*light.w+0.47*light.y;
                var wax: f32 = 0.61+0.47*u+0.29*tint.y;
                var gain: f32 = 0.421;
                if (root.w<6.0) { gain=0.673*(0.671+0.329*smoothstep(1.87,2.73,root.y)); }
                var lit: vec3f = leaf.rgb*gain*tint.x*(skyLight+vec3f(3.71,2.79,1.71)*light.x*wax);
                lit += leaf.rgb*sq(v)*vec3f(0.291,0.289,0.227)*uniforms.sunbeams;
                var fade: f32 = 1.0-smoothstep(17.0,22.91,root.z);
                color += remaining*fade*air(lit/leaf.w,d,ray)*leaf.w;
                depth += d*remaining*leaf.w*fade;
                remaining *= 1.0-leaf.w*fade;
            }
        }
    }
    return vec4f(color+remaining*back,depth+limit*remaining);
}
// Integrate the illuminated gaps over the depth actually visible
// between leaves. The shaft cross section is fixed in light space.
fn sunDust(eye: vec3f, ray: vec3f, limit: f32, jitter: f32) -> vec3f {
    var sum: f32 = 0.0;
    var slope: vec2f = sun().xz/sun().y;
    var origin: vec2f = eye.xz-eye.y*slope;
    var dir: vec2f = ray.xz-ray.y*slope;
    for (var j: i32 = 0; j < 34; j++) {
        var u: f32 = f32(j)+0.047*jitter;
        var d: f32 = 0.731+u*(0.141+0.00771*u);
        if (d>=limit) { break; }
        var uv: vec2f = origin+d*dir;
        var h: f32 = eye.y+d*ray.y;
        if (h>3.71 || h<0.0) { break; }
        var density: f32 = smoothstep(1.89,4.39,d)*(1.0-smoothstep(8.91,13.0,d));
        var lit: vec4f = shaft(eye+ray*d);
        var dx: f32 = uv.x-bendX(uv.y)-0.031;
        var beam: f32 = exp(-1.231*dx*dx);
        var w: f32 = (0.141+0.01542*u)*density*smoothstep(0.0,0.83,limit-d);
        sum += w*beam*(lit.x+0.037*lit.z)*(0.417+0.83*lit.y);
    }
    var lobe: f32 = 0.27+1.741*pow(sat(dot(ray,sun())),3.0);
    return vec3f(1.0,0.693,0.411)*sum*sq(uniforms.sunbeams)*lobe*0.487;
}

fn falling(origin: vec3f, ray: vec3f, limit: f32, back: vec3f) -> vec3f {
    var color: vec3f = back;
    var t: f32 = clockPhase();
    for (var k: i32 = 0; k<11; k++) {
        var row: f32 = floor(origin.z*0.5)+f32(k);
        var id: f32 = residue(row,12.0);
        var z: f32 = 2.0*(row+0.5)+0.31*sin(t+id);
        var d: f32 = (z-origin.z)/ray.z;
        if (d<0.54 || d>limit) { continue; }
        var p: vec3f = origin+ray*d;
        var x: f32 = p.x-bendX(z);
        var st: vec2f = vec2f(2.09*x+0.73*sin(2.0*t+id),1.71*p.y+6.0*fract(uniforms.time)+0.27*sin(t+id));
        var cell: vec2f = floor(st);
        cell.y = residue(cell.y,6.0);
        var a: f32 = hashCell(cell+vec2f(47.0*id,0.0));
        if (a>0.173*uniforms.petals) { continue; }
        var q: vec2f = fract(st)-vec2f(0.5)-0.29*sin(vec2f(613.0,473.0)*a+vec2f(t,2.0*t));
        var pt: vec2f = turn(q,a*317.0+t*2.0);
        var span: f32 = length(vec2f(pt.x,pt.y*(1.21+1.47*sq(cos(3.0*t+id)))));
        var edge: f32 = 0.011+0.0017*d;
        var petal: f32 = 1.0-smoothstep(0.029-edge,0.029+edge,span);
        var alpha: f32 = petal*smoothstep(0.81,1.91,d)*(1.0-smoothstep(13.7,18.7,d));
        alpha *= smoothstep(0.1,0.57,p.y)*(1.0-smoothstep(2.83,3.17,p.y));
        if (alpha>0.0) {
            color=mix(color,vec3f(0.54,0.29,0.413)*(0.67+1.79*shaft(p).x),alpha);
        }
    }
    return color;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var hit: vec3f = carpentry(eye,ray,27.0);
    var ground: f32 = traceBed(eye+vec3f(0.0,0.0,walk()),ray,hit.x);
    var p: vec3f = eye+ground*ray;
    var base: vec3f = vec3f(0.0);
    if (ground<hit.x) { base=flagstone(p+vec3f(0.0,0.0,walk())); }
    else if (hit.y>=0.0) { base=cedar(hit,p); }
    else { base=sky(ray); }
    base = air(base,ground,ray);
    var leaves: vec4f = arbor(eye,ray,base,ground);
    var worldEye: vec3f = eye+vec3f(0.0,0.0,walk());
    var col: vec3f = falling(worldEye,ray,leaves.w,leaves.rgb);
    col += sunDust(worldEye,ray,leaves.w,fract(52.982*fract(dot(floor(uv*uniforms.resolution),vec2f(0.06711056,0.00583715)))));
    return vec4f(col,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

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
    wind: f32,
    runnel: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;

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

fn sq(a: f32) -> f32 { return a*a; }

fn sun() -> vec3f { return normalize(vec3f(0.613,0.554,1.0)); }

// Clip the fitted river stones by bedding and oblique joint planes.
// The same cuts apply below the surface and in the canopy shadow pass.
fn joint(side: i32, seed: f32) -> vec4f {
    if (side==0) { return vec4f(0.28,1.0,0.17,0.74+0.18*seed); }
    if (side==1) { return vec4f(0.75,0.17,0.68,0.76+0.19*seed); }
    if (side==2) { return vec4f(-0.69,0.61,-0.51,0.92-0.13*seed); }
    return vec4f(0.38,0.53,-0.84,0.97-0.27*seed);
}
fn brokenStone(p: vec3f, d: vec3f, entry: f32, exitT: f32, seed: f32) -> vec2f {
    var slab: vec2f = vec2f(entry,exitT);
    for (var j: i32 = 0; j<4; j++) {
        var cut: vec4f = joint(j,seed);
        var delta: f32 = cut.w-dot(cut.xyz,p);
        var slope: f32 = dot(cut.xyz,d);
        if (abs(slope)<0.0000001) {
            if (delta<0.0) { return vec2f(1.0,-1.0); }
        } else if (slope<0.0) {
            slab.x = max(slab.x,delta/slope);
        } else {
            slab.y = min(slab.y,delta/slope);
        }
    }
    return slab;
}

fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = (2.0*step(vec3f(0.0),ray)-vec3f(1.0))/max(abs(ray),vec3f(0.0000001));
    for (var g: i32 = 0; g < 35; g++) {
        var lo: vec4f = textureLoad(boundsTex,vec2i(0,g),0);
        var hi: vec4f = textureLoad(boundsTex,vec2i(1,g),0);
        var t0g: vec3f = (lo.xyz-eye)*inv;
        var t1g: vec3f = (hi.xyz-eye)*inv;
        var entry: vec3f = min(t0g,t1g);
        var exitT: vec3f = max(t0g,t1g);
        var start: f32 = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (var i: i32 = i32(lo.w); i < i32(hi.w); i++) {
            var rel: vec3f = eye-textureLoad(poseTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var extent: vec3f = vec3f(u.w,v.w,w.w);
            var a: vec3f = o/extent;
            var b: vec3f = d/extent;
            var scale: f32 = 1.0/dot(b,b);
            var mid: f32 = -dot(a,b)*scale;
            var foot: vec3f = a+b*mid;
            var r2: f32 = 1.0-dot(foot,foot);
            if (r2 <= 0.0) { continue; }
            var halfT: f32 = sqrt(r2*scale);
            var nearT: f32 = mid-halfT;
            var farT: f32 = mid+halfT;
            if (g>=18 && g<32 && nearT<best.x) {
                var slab: vec2f = brokenStone(foot,b,-halfT,halfT,fract(textureLoad(poseTex,vec2i(0,i),0).w));
                nearT = mid+slab.x;
                farT = mid+slab.y;
            }
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}

// Orthographic canopy extinction. A second channel admits pools of light
// through high, wind-driven foliage even where there is no visible trunk.
fn draw(pixel: vec2f) -> vec4f {
    var xy: vec2f = (pixel-vec2f(288.0,220.5))*0.045333333;
    var dir: vec3f = sun()/sun().z;
    var hit: vec3f = trace(vec3f(xy,0.0)+dir*36.0,-dir,40.0);
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var q: vec2f = xy+0.16*uniforms.wind*vec2f(cos(t),sin(t*2.0));
    var leaves: f32 = fbm(2.8*q)+0.24*noise2(q*23.0);
    var gap: f32 = exp(-sq((q.x+2.67)*0.47)-sq((q.y+1.86)*0.46));
    var light: f32 = smoothstep(0.57,0.77,leaves+0.23*gap);
    return vec4f(36.0-hit.x,light,0.0,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

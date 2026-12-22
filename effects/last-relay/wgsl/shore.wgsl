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
    scan: f32,
    ion: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var landTex: texture_2d<f32>;
@group(0) @binding(3) var rangeTex: texture_2d<f32>;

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

fn fbm4(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 4; i++) {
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
fn ridge(d: f32, w: f32) -> f32 { return exp(-sq(d/w)); }
fn flank(x: f32) -> f32 { return mix(-1.0,1.0,step(0.0,x)); }
fn safeUnit(p: vec3f) -> vec3f { return p*inverseSqrt(max(1.0e-12,dot(p,p))); }

fn loopTime() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn camera() -> vec3f {
    var t: f32 = loopTime();
    return vec3f(-0.27+1.713*(uniforms.travel-0.5),1.113+0.484*(uniforms.altitude-0.5)+0.051*sin(t),-2.01+1.71*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var portrait: f32 = 1.0-smoothstep(0.711,1.493,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.211);
    film = turn(film,0.0063*sin(2.0*loopTime()+0.13));
    var yz: vec2f = turn(vec2f(film.y,1.011-0.061*portrait),-0.191+0.027*(uniforms.altitude-0.5)-0.039*portrait);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.072*(uniforms.travel-0.5)+0.317*portrait);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn landAt(p: vec2f) -> vec4f {
    let uv = vec2f(p.x/(2.619*(p.y+4.0))+0.5,log(max(0.0001,1.0+p.y/4.0))/2.917);
    return textureSampleLevel(landTex,fieldSampler,clamp(uv,vec2f(0.5)/vec2f(1024.0,704.0),vec2f(1.0)-vec2f(0.501)/vec2f(1024.0,704.0)),0.0);
}
// Traverse the projected strips in depth order. Only a strip above
// the actual ray needs fine samples and a waterline intersection.
fn terrain(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var stop: f32 = min(60.0,limit);
    var inv: f32 = 1.0/max(0.0001,ray.z);
    var near: f32 = (0.008295-eye.z)*inv;
    var ground: f32 = (eye.y-0.071)/max(0.0001,-ray.y);
    if (ground<=near && ground<stop) { return ground; }
    if (near>=stop || ray.y>0.311) { return limit; }
    var x: f32 = floor(320.0*ray.x*inv+512.0);
    var sy: f32 = ray.y*inv;
    for (var i: i32 = 0; i<22; i++) {
        var envelope: vec4f = vec4f(1000.0);
        if (x>=0.0 && x<1024.0) { envelope = textureLoad(rangeTex,vec2i(i32(x),i),0); }
        if (sy>max(max(envelope.x,envelope.y),max(envelope.z,envelope.w))) {
            continue;
        }
        var start: f32 = 4.0*exp((f32(i)*32.0+0.5)*(2.917/704.0));
        for (var lane: i32 = 0; lane<4; lane++) {
            var first: f32 = (start-4.0-eye.z)*inv;
            if (first>=stop) { return limit; }
            if (sy<=envelope[lane]) {
                var last: f32 = first;
                var width: f32 = start;
                for (var j: i32 = 0; j<=24; j++) {
                    var t: f32 = min(stop,(width-4.0-eye.z)*inv);
                    var p: vec3f = eye+ray*t;
                    if (p.y<landAt(p.xz).x) {
                        for (var b: i32 = 0; b<5; b++) {
                            var q: f32 = 0.5*(last+t);
                            var m: vec3f = eye+ray*q;
                            if (m.y>landAt(m.xz).x) { last = q; } else { t = q; }
                        }
                        return t;
                    }
                    if (t>=stop) { return limit; }
                    last = t;
                    width *= 1.001382110;
                }
            }
            start *= 1.033703234;
        }
    }
    return limit;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var water: f32 = min(140.0,eye.y/max(0.0001,-ray.y));
    var land: f32 = terrain(eye,ray,water);
    if (land==water && water<62.0 && landAt(eye.xz+ray.xz*water).x<0.002) {
        return vec4f(water,1.0,0.0,1.0);
    }
    return vec4f(land,0.0,0.0,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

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
    gust: f32,
    furl: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;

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

const TAU: f32 = 6.28318530718;
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn sun() -> vec3f { return normalize(vec3f(0.136,0.135,1.0)); }

// Rise from behind the nearest inflorescence into the passing gust.
fn camera() -> vec3f {
    var t: f32 = TAU*fract(uniforms.time);
    var lean: f32 = 0.42*(uniforms.travel-0.5);
    return vec3f(lean,1.69+0.48*(uniforms.altitude-0.5)+0.156*sin(t),0.49*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var phase: f32 = TAU*fract(uniforms.time);
    var portrait: f32 = 1.0-smoothstep(0.65,1.4,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    film = turn(film,0.018*uniforms.gust*cos(phase));
    var pitch: f32 = 0.142+0.047*sin(phase)+0.128*(uniforms.altitude-0.5);
    var yz: vec2f = turn(vec2f(film.y,0.983),pitch);
    var xz: vec2f = turn(vec2f(film.x,yz.y),-0.086*(0.5-uniforms.travel)-0.245*portrait);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn cameraBin(slope: vec2f) -> vec2f {
    return clamp(vec2f(0.5,0.61)+vec2f(0.34,0.691)*slope,vec2f(0.0),vec2f(0.99999));
}
fn solarBin(xy: vec2f) -> vec2f {
    return clamp(vec2f(0.5,0.54296875)+xy*vec2f(0.0625,0.125),vec2f(0.0),vec2f(0.99999));
}
// Project conservative world extents onto both ray families. The
// stem's control hull includes its caps and every bend in the stalk.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.y);
    var root: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var r: vec3f = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w;
    var lo: vec3f = root.xyz-r;
    var hi: vec3f = root.xyz+r;
    if (root.w > 1.9) {
        var pad: vec3f = vec3f(u.w);
        lo = min(root.xyz,min(u.xyz,v.xyz))-pad;
        hi = max(root.xyz,max(u.xyz,v.xyz))+pad;
    }
    lo -= vec3f(0.0001);
    hi += vec3f(0.0001);
    if (pixel.x < 1.0) {
        var eye: vec3f = camera();
        var a: vec3f = lo-eye;
        var b: vec3f = hi-eye;
        if (a.z <= 0.001) { return vec4f(0.0,0.0,1.0,1.0); }
        return vec4f(cameraBin(min(a.xy/a.z,a.xy/b.z)),cameraBin(max(b.xy/a.z,b.xy/b.z)));
    }
    var slope: vec2f = sun().xy/sun().z;
    return vec4f(solarBin(lo.xy-slope*hi.z),solarBin(hi.xy-slope*lo.z));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

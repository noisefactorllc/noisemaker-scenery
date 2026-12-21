// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    drift: f32,
    altitude: f32,
    sunbeam: f32,
    clarity: f32,
    caustics: f32,
    ripples: f32,
    foliage: f32,
    mist: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var rootTex: texture_2d<f32>;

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

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn sunSlope() -> vec2f { return vec2f(0.419,0.604); }
fn airSun() -> vec3f { return normalize(vec3f(sunSlope().x,1.0,sunSlope().y)); }
fn underwaterSun() -> vec3f { return -refract(-airSun(),vec3f(0.0,1.0,0.0),0.75019); }
fn camera() -> vec3f {
    var t: f32 = tau();
    return vec3f((uniforms.drift-0.5)*3.19+0.19*sin(t),1.41+1.07*(uniforms.altitude-0.5)+0.069*cos(t),-8.217+0.491*sin(t-0.51));
}
fn sight(uv: vec2f) -> vec3f {
    var eye: vec3f = camera();
    var fwd: vec3f = normalize(vec3f(-0.071+0.269*eye.x,2.541+0.27*(eye.y-1.4),2.37)-eye);
    var right: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),fwd));
    var up: vec3f = cross(fwd,right);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.257);
    return normalize(fwd*0.859+p.x*right+p.y*up);
}
fn smin(a: f32, b: f32, k: f32) -> f32 {
    var h: f32 = sat(0.5+0.5*(b-a)/k);
    return mix(b,a,h)-k*h*(1.0-h);
}
// Bound the interpolated strands in azimuth and vertical slope.
// Both eyes share the horizontal position. Include the full fern reach
// and the depth range of every iterate used to find a strand.
fn draw(pixel: vec2f) -> vec4f {
    var id: i32 = i32(pixel.x);
    var eye: vec3f = camera();
    if (pixel.y>1.0) { eye.y = -eye.y; }
    var lo: vec2f = vec2f(99.0);
    var hi: vec2f = vec2f(-99.0);
    var base: f32 = 8.0;
    for (var j: i32 = 0; j<256; j++) {
        var p: vec4f = textureLoad(rootTex,vec2i(id,j),0);
        lo = min(lo,p.xy-eye.xz);
        hi = max(hi,p.xy-eye.xz);
        if (p.z>=0.00009) { base = min(base,(f32(j)-0.5)/32.0); }
    }
    var a: vec2f = lo-vec2f(0.579);
    var b: vec2f = hi+vec2f(0.579);
    var x0: f32 = a.x/max(0.001,length(a));
    var x1: f32 = b.x/max(0.001,length(vec2f(b.x,a.y)));
    if (a.x>0.0) { x0 = a.x/length(vec2f(a.x,b.y)); }
    if (b.x<0.0) { x1 = b.x/length(b); }
    var z0: f32 = sqrt(max(0.0,1.0-max(x0*x0,x1*x1)));
    var nearD: f32 = lo.y*z0+min(min(x0*lo.x,x0*hi.x),min(x1*lo.x,x1*hi.x));
    var farD: f32 = length(max(abs(lo),abs(hi)));
    var y0: f32 = (base-eye.y)/farD;
    var y1: f32 = (7.861-eye.y)/max(0.001,nearD);
    if (base<eye.y) { y0 = (base-eye.y)/max(0.001,nearD); }
    var rect: vec4f = vec4f(x0,y0,x1,y1);
    if (a.y<=0.0 || nearD<0.001) { rect = vec4f(-1.0,-8.0,1.0,8.0); }
    return floor(rect*vec4f(96.0,32.0,96.0,32.0)+vec4f(96.0,24.0,96.0,24.0)+vec4f(-0.002,-0.002,0.002,0.002));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

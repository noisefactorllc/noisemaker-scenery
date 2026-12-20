// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    corrosion: f32,
    mistDepth: f32,
    wetness: f32,
    cutting: f32,
    sprayMist: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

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
fn yard() -> f32 { return 48.0*fract(uniforms.travel); }
fn saw(z: f32, scale: f32) -> f32 { return z-scale*floor(z/scale); }
fn center(z: f32, scale: f32) -> f32 { return z-scale*floor(z/scale+0.5); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = clockPhase();
    return vec3f((uniforms.approach-0.5)*0.831+0.037*sin(5.0*t),1.011+0.571*uniforms.altitude+0.013*sin(16.0*t),yard());
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var narrow: f32 = 1.0-smoothstep(0.51,1.76,uniforms.resolution.x/uniforms.resolution.y);
    var f: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.31);
    f = turn(f,0.0071*sin(7.0*t)+0.0061*sin(13.0*t));
    var yz: vec2f = turn(vec2f(f.y,0.939-0.271*narrow),-0.117-0.021*cos(2.0*t)-0.071*narrow);
    var xz: vec2f = turn(vec2f(f.x,yz.y),0.097*(uniforms.approach-0.5)+0.011*cos(3.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn rustNoise(p: vec2f, cells: f32) -> f32 {
    var q: vec2f = vec2f(p.x,p.y*cells/48.0);
    var f: vec2f = fract(q);
    f = f*f*(vec2f(3.0)-2.0*f);
    var a: vec2f = floor(q);
    var y: f32 = saw(a.y,cells);
    var z: f32 = saw(a.y+1.0,cells);
    return mix(mix(hashCell(vec2f(a.x,y)),hashCell(vec2f(a.x+1.0,y)),f.x),
               mix(hashCell(vec2f(a.x,z)),hashCell(vec2f(a.x+1.0,z)),f.x),f.y);
}
fn rustLayer(p: vec2f, cells: f32) -> f32 {
    return 0.51*rustNoise(p,cells)+0.271*rustNoise(vec2f(p.x*2.1,p.y),cells*2.0)
        +0.143*rustNoise(vec2f(p.x*4.31,p.y),cells*4.0)+0.073*rustNoise(vec2f(p.x*8.911,p.y),cells*8.0);
}
fn arcZ(t: f32) -> f32 { return 12.61+0.93*sin(2.0*t); }
fn arcY(t: f32) -> f32 { return 5.617+0.717*cos(2.0*t)+0.147*sin(6.0*t); }
fn arcPower(t: f32) -> f32 {
    return uniforms.cutting*(0.871+0.117*sin(22.0*t)+0.17*sin(51.0*t)+0.061*cos(7.0*t));
}
fn arcSource(z: f32, t: f32) -> vec3f {
    return vec3f(5.571,arcY(t),z);
}

fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.x);
    var t: f32 = clockPhase();
    var src: vec3f = vec3f(0.0);
    var f: f32 = f32(i);
    var h: f32 = hashCell(vec2f(f,11.0));
    var turnOff: f32 = hashCell(vec2f(f,77.0));
    var r: f32 = hashCell(vec2f(f,21.0));
    var age: f32 = fract(fract(uniforms.time)*(8.0+floor(4.0*r))+h);
    var u: f32 = min(1.0,1.29*age);
    var fall: f32 = arcY(t)-0.117;
    var vel: vec3f = vec3f(-1.13-2.241*r+0.361*cos(f*3.3),-0.171-2.171*h,(turnOff-0.51)*3.61);
    var grav: f32 = fall+vel.y;
    var pos: vec3f = src+vel*u-vec3f(0.0,grav*u*u,0.0);
    var v: vec3f = vel-vec3f(0.0,2.0*grav*u,0.0);
    if (age > 1.0/1.29) {
        var a: f32 = (age-1.0/1.29)*4.448;
        var jump: f32 = 0.41+2.31*h;
        pos += vec3f(-1.71*r*a,jump*a*(1.0-a),a*(turnOff-0.5)*1.937);
        v = vec3f(-1.71*r,jump*(1.0-2.0*a),(turnOff-0.5)*1.937)*3.0;
    }
    if (pixel.y < 1.0) { return vec4f(pos,age); }
    return vec4f(v,0.003+0.009*h);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

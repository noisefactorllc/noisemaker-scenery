// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    twist: f32,
    lightning: f32,
    sunbreak: f32,
    wind: f32,
    focus: f32,
    motes: f32,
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
fn rut(p: vec2f) -> f32 {
    var x: f32 = p.x+0.293*p.y+0.057*sin(1.24*p.y)-0.051;
    return abs(abs(x)-0.356);
}
fn keyLight(p: vec2f, t: f32) -> f32 {
    var ray: f32 = 0.24*p.x-0.77*p.y+sin(0.713*p.y+0.27*p.x)+0.62*sin(t*2.0);
    var v: f32 = 0.39+0.29*sin(ray+t)+0.41*noise2(p*0.33+vec2f(sin(t),cos(t)));
    var level: f32 = smoothstep(0.49,0.89,v);
    var ridge: f32 = exp(-sq(0.16*(p.x-13.1))-sq(0.37*(p.y-19.2)));
    return (0.31+0.81*max(level,ridge))*(0.181+0.96*uniforms.sunbreak);
}

fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = fract(uniforms.time)*6.28318531;
    var i: f32 = floor(pixel.y);
    var key: f32 = hashCell(vec2f(i,31.0));
    var z: f32 = 0.941+0.098*i+0.078*key+0.00154*i*i;
    var cell: f32 = floor(pixel.x)-468.0;
    var root: f32 = (cell+0.5-71.0*key)/13.71;
    var seed: f32 = hashCell(vec2f(cell,i));
    var id: f32 = hashCell(vec2f(cell,i+151.0));
    var arc: f32 = hashCell(vec2f(cell,i+207.0));
    var row: f32 = smoothstep(0.094,0.206,rut(vec2f(root,z)));
    var height: f32 = (0.26+0.28*seed+0.404*id)*row;
    var sunlight: f32 = keyLight(vec2f(root,z),t);
    return vec4f(seed,arc,height,sunlight);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

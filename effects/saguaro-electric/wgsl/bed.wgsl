// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunset: f32,
    lightning: f32,
    rain: f32,
    spines: f32,
    wind: f32,
    blossoms: f32,
    petals: f32,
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

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn wash(z: f32) -> f32 {
    return 1.514+0.139*z+1.43*sin(0.412*z-1.141)+0.775*sin(0.891*z+0.671);
}
fn groundLevel(p: vec2f) -> f32 {
    var bank: f32 = 1.0-bell((p.x-wash(p.y))/(0.48+0.039*p.y));
    var ridge: f32 = smoothstep(0.2,14.21,p.y);
    var farH: f32 = 0.487*fbm(0.142*p)+0.561*noise2(0.223*p+vec2f(8.187));
    var h: f32 = -0.175*p.y+0.112*sin(0.772*p.y+2.19*p.x);
    h += 0.076*noise2(p*3.53)+0.158*noise2(p*1.41);
    h += (0.211+0.551*ridge)*bank-0.327;
    h += 0.119*abs(p.x)*(0.781+farH*0.36);
    h += ridge*(0.987+0.069*p.y)*(farH-0.47);
    return h;
}

fn draw(pixel: vec2f) -> vec4f {
    var z: f32 = 2.0*exp(pixel.y*0.005936)-3.5;
    var x: f32 = (pixel.x-320.0)*(0.01572+0.0042*z);
    var p: vec2f = vec2f(x,z);
    var h: f32 = groundLevel(p);
    var grit: f32 = noise2(p*31.6);
    var wet: f32 = abs(x-wash(z))/(0.171+z*0.022+0.148*grit);
    var seep: f32 = smoothstep(2.7,6.81,z)*(1.0-smoothstep(0.86,1.07,wet));
    var stone: f32 = noise2(p*7.589);
    h += (1.0-seep)*(0.042*grit+0.12*sq(stone));
    return vec4f(h,seep,stone,grit);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

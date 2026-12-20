// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    erosion: f32,
    vents: f32,
    current: f32,
    plumes: f32,
    sunlight: f32,
    focus: f32,
    snow: f32,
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

fn spine(z: f32) -> f32 {
    return 3.931*cos(0.143*z+0.271)-2.031;
}
fn trench(z: f32) -> f32 {
    return -0.024*z+0.127*sin(1.237*z);
}
fn smoothMin(a: f32, b: f32, r: f32) -> f32 {
    var h: f32 = max(r-abs(a-b),0.0);
    return min(a,b)-0.25*h*h/r;
}

fn draw(pixel: vec2f) -> vec4f {
    var z: f32 = 2.0*exp(pixel.y*0.00489)-3.1;
    var x: f32 = (pixel.x-384.0)*(0.0123+0.0041*z);
    var q: vec2f = vec2f(x,z);
    var bed: f32 = fbm(q*1.169);
    var shelf: f32 = smoothstep(2.171,4.611,abs(x-spine(z)+0.111*z));
    var rubble: f32 = noise2(q*5.77);
    var grit: f32 = noise2(q*37.71);
    var rock: f32 = 0.847*sq(bed)+0.102*rubble+0.061*sq(grit);
    var stone: f32 = 1.0-smoothstep(0.131,0.452,abs(x-spine(z)));
    var h: f32 = trench(z)+0.105*(bed-0.5)+0.007*grit+0.034*rubble;
    h += (0.227+1.296*shelf)*(1.0-0.87*stone)*rock-0.117;
    var shoal: f32 = smoothstep(0.381,0.679,noise2(q*2.731))*(0.059+0.089*rubble);
    h += shoal*(1.0-stone);
    return vec4f(h,rock+0.371*shoal,rubble,grit);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

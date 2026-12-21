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

fn heightAt(p: vec2f) -> f32 {
    var h: f32 = noise2(0.419*p)*0.14+0.04*noise2(p*2.1);
    var range: f32 = smoothstep(3.0,14.0,p.y);
    var rolling: f32 = 0.45*sin(p.x*0.33+p.y*0.43)+0.21*sin(p.x*0.738-p.y*0.17);
    return h+0.024*p.x-0.043*p.y+range*rolling;
}
// Each culm grows from the ground along a bowed axis with independent
// azimuth and lean. Late seed heads sit on the most exposed ground.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = TAU*fract(uniforms.time);
    var j: f32 = floor(pixel.x);
    var row: f32 = floor(pixel.y/3.0);
    var part: f32 = floor(pixel.y)-3.0*row;
    var id: vec2f = vec2f(j,row+17.0);
    var seed: f32 = hashCell(id);
    var a: f32 = hashCell(id+vec2f(0.0,175.0));
    var b: f32 = hashCell(id+vec2f(0.0,339.0));
    var c: f32 = hashCell(id+vec2f(133.0,41.0));
    var r: f32 = row+0.78*a;
    var z: f32 = 1.091+r*(0.127+0.0146*r);
    var x: f32 = ((j+0.92*b)/96.0-0.5)*(2.31*z+1.08);
    var wind: f32 = 0.63*sin(t*2.0+0.827*z-1.18*x)+0.37*sin(3.0*t-0.58*z+2.317*x);
    var breeze: f32 = 0.153+uniforms.gust*wind*0.473;
    var patchy: f32 = noise2(vec2f(1.76*x,1.49*z));
    var h: f32 = (0.46+0.531*c+0.32*patchy)*(1.0+0.128*sin(1.46*x+0.863*z));
    var yaw: f32 = (b-0.5)*0.91;
    var drift: f32 = (a-0.5)*0.221;
    var rootLean: f32 = (seed-0.49)*0.862;
    var curve: f32 = (b-0.476)*0.874+breeze+0.091*c;
    var width: f32 = (0.0119+0.016*a)*(1.0+0.062*row);
    if (row > 6.0 && row < 21.0 && seed > 0.892) { seed = 0.943+0.496*(seed-0.892); }
    var oat: bool = seed > 0.942;
    if (oat) {
        width = (0.027+0.026*c)*(1.0+0.049*row);
        h *= 1.225+0.138*a;
        curve += 0.18*seed;
    }
    if (row < 5.0) {
        h *= 0.68+0.156*patchy;
        yaw *= 0.48;
        drift *= 0.59;
        if (row == 1.0 && j >= 11.0 && j <= 14.0) {
            h = 1.079+0.392*c;
            x = -1.82+0.17*(j-11.0);
            curve = 0.57+breeze*0.38+0.14*a;
            rootLean = -0.132+0.188*b;
            width = 0.043+0.023*a;
            seed = 0.38+0.38*a;
            b = 0.933;
        }
        if (j == 34.0 && row == 3.0) {
            h = 2.095;
            x = -1.635;
            rootLean = -0.051;
            curve = 0.565+breeze*0.21;
            width = 0.066;
            seed = 0.963;
        }
        if (j == 55.0 && row == 4.0) {
            h = 2.193;
            x = -0.921;
            rootLean = 0.073;
            curve = 0.343+breeze*0.654;
            width = 0.047;
            seed = 0.964;
        }
        if (j == 82.0 && row == 3.0) {
            h = 1.83;
            x = 0.596;
            curve = 0.38*breeze+0.315;
            rootLean = -0.068;
            width = 0.034;
            seed = 0.975;
        }
        if (row < 3.0 && a > 0.45 && j > 14.0 && seed < 0.91) {
            width *= 1.7;
            curve += 0.227+0.397*wind;
            rootLean *= 0.73;
            h *= 1.218;
            b = 0.81+0.17*c;
        }
    }
    if (part < 0.5) { return vec4f(x,heightAt(vec2f(x,z))-0.026,z,h); }
    if (part < 1.5) { return vec4f(cos(yaw),sin(yaw),drift,width); }
    return vec4f(rootLean*h,curve*h,seed,b);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

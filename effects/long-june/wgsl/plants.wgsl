// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    bloom: f32,
    sunset: f32,
    motes: f32,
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

// Store the moving receptacle, corolla axis, root and joint once per plant.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = fract(uniforms.time)*6.28318531;
    var i: f32 = floor(pixel.y);
    var k: f32 = floor(i*0.5);
    var signX: f32 = 1.0-4.0*fract(i*0.5);
    var a: f32 = hashCell(vec2f(i,13.0));
    var b: f32 = hashCell(vec2f(i,37.0));
    var c: f32 = hashCell(vec2f(i,79.0));
    var z: f32 = 10.0*fract((k+0.73*b)/18.0+0.09-fract(uniforms.time))-0.51;
    var x: f32 = signX*(0.39+1.41*sq(a));
    var r: f32 = 0.045+0.107*sq(c);
    var h: f32 = 0.38+0.74*b;
    if (fract(k*0.25) == 0.0) {
        x = signX*(0.42+0.23*c);
        r = 0.171+0.089*a;
        h = 0.49+0.33*c;
    }
    if (i == 0.0) { x = 0.62; z = 10.0*fract(0.151-fract(uniforms.time))-0.51; h = 0.59; r = 0.34; }
    var u: f32 = 3.0*t+1.31*x+1.1*k;
    var swing: f32 = uniforms.wind*(0.13*sin(u)+0.081*cos(t*2.0+7.4*c));
    var lean: f32 = 0.091*(a-0.47)+swing;
    var bow: f32 = -0.036-0.54*a;
    if (r > 0.19) { bow = -0.74; }
    var axis: vec3f = normalize(vec3f(-0.33*signX+lean,0.61+0.46*b,bow));
    var root: vec3f = vec3f(x,-0.16,z);
    var joint: vec3f = vec3f(x+0.26*lean,0.46*h,z+0.071*cos(u));
    var tip: vec3f = vec3f(x+lean,h+0.31*swing,z+0.074*sin(u));
    if (pixel.x < 1.0) { return vec4f(tip,r); }
    if (pixel.x < 2.0) { return vec4f(axis,a); }
    if (pixel.x < 3.0) { return vec4f(joint,b); }
    return vec4f(root,c);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    caustics: f32,
    coral: f32,
    clarity: f32,
    surface: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2f(i.x, y0)), hashCell(vec2f(i.x + 1.0, y0)), u.x),
        mix(hashCell(vec2f(i.x, y1)), hashCell(vec2f(i.x + 1.0, y1)), u.x),
        u.y
    );
}

fn fbm3Z(p: vec2f, repY: f32) -> f32 {
    var v: f32 = 0.0;
    var a: f32 = 0.52;
    var q: vec2f = p;
    var r: f32 = repY;
    for (var i: i32 = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2f(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

// Curved caustic folds drift across the sand and feed the upper interface.
fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = (pixel-vec2f(1.0))/64.0;
    var t: f32 = phase();
    var swell: f32 = 0.77+0.54*uniforms.surface;
    var ax: f32 = p.x*5.181+2.792527*p.y+1.115*sin(1.3962634*p.y-t+p.x);
    var bx: f32 = p.y*6.2831853-2.27*p.x+0.83*sin(p.x*4.3+0.698132*p.y+t);
    var a: f32 = sin(ax+0.92*cos(bx+t)-t)+0.46*sin(1.711*p.x-9.773844*p.y-t);
    var b: f32 = sin(bx+0.81*cos(ax-2.0*t)+t)+0.39*cos(p.x*7.54+4.886922*p.y+2.0*t);
    var dim: vec2f = vec2f(cos(phase()),sin(phase()));
    var detail: f32 = fbm3Z(p*3.0+dim*1.79,27.0)-0.42;
    var sparkle: f32 = noise2Z(22.0*p+dim*5.0,198.0);
    var x: f32 = bell((a+b*0.51+detail*0.47-0.64)*8.2);
    var y: f32 = bell((b-a*0.53+detail*0.55-0.26)*10.3);
    var caustic: f32 = (x+y)*(0.75+detail)+0.27*bell((b+a*0.42-0.77)*7.8);
    return vec4f(caustic,swell*(a*0.18+0.59*detail),swell*(b*0.14+0.58*detail+sparkle*0.13),sparkle);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

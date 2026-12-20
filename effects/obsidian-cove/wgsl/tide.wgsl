// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    surf: f32,
    foam: f32,
    basalt: f32,
    horizonGlow: f32,
    mist: f32,
    exposure: f32,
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

fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn course() -> f32 {
    return 48.0*fract(uniforms.travel)-3.2*sin(6.28318530718*fract(uniforms.travel));
}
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

// Sweeping black-sand beach centerline curving gently along the sea-cave arcade
fn coveCenterX(pzLin: f32) -> f32 {
    var a: f32 = pzLin * (6.28318530718 / 24.0);
    return 0.72 * sin(a) - 0.24 * cos(2.0 * a + 0.4);
}

// Mirror-wet sloping volcanic black sand shore descending into Atlantic surf on the right
fn beachHeight(xz: vec2f, zScroll: f32) -> f32 {
    var pzLin: f32 = xz.y + zScroll;
    var cx: f32 = coveCenterX(pzLin);
    var dx: f32 = xz.x - cx;
    var slope: f32 = -0.062 * clamp(dx,-4.5,6.0) + 0.08 * smoothstep(-3.4, -1.2, -dx);
    var undul: f32 = (noise2Z(vec2f(xz.x * 0.75, pzLin * 0.5), 12.0) - 0.5) * 0.055;
    return -0.22 + slope + undul;
}

// Rolling North Atlantic surf heightfield surging onto the volcanic beach
fn surfHeight(xz: vec2f, zScroll: f32, t: f32) -> f32 {
    var pzLin: f32 = xz.y + zScroll;
    var cx: f32 = coveCenterX(pzLin);
    var dx: f32 = xz.x - cx;
    var sAmp: f32 = 0.45 + 0.75 * sat(uniforms.surf);
    var shoreFade: f32 = smoothstep(-0.2, 2.2, dx);
    var k1: f32 = 6.28318530718 / 8.0;
    var k2: f32 = 6.28318530718 / 4.0;
    var rollA: f32 = sin(dx * 1.45 - pzLin * k1 + t * 5.0);
    var rollB: f32 = sin(dx * 2.45 - pzLin * k2 + t * 7.0 + 1.2);
    var swash: f32 = sin(dx * 0.95 + pzLin * (6.28318530718 / 12.0) + t) * 0.055;
    var crestA: f32 = sq(max(0.0, 0.55 + 0.45 * rollA));
    var crestB: f32 = sq(max(0.0, 0.50 + 0.50 * rollB));
    var chop: f32 = (noise2Z(vec2f(xz.x * 2.2 + 0.25 * sin(t), pzLin * 2.0), 48.0) - 0.5) * 0.07;
    return -0.34 + swash + shoreFade * sAmp * (0.165 * crestA + 0.09 * crestB + chop);
}


// Heights are periodic along the shore. The axes here are beach space.
fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = (pixel-vec2f(0.5))/16.0-vec2f(9.0,0.0);
    var t: f32 = 6.28318530718*fract(uniforms.time);
    return vec4f(surfHeight(p,0.0,t),beachHeight(p,0.0),0.0,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

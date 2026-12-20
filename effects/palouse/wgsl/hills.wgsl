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

fn hill(p: vec2f) -> f32 {
    var x: f32 = p.x;
    var z: f32 = p.y;
    var base: f32 = 0.071*sin(0.71*x-0.41*z)-0.045*sin(1.26*z+0.76*x);
    var valley: f32 = 0.38*sin(0.35*x+0.39*z)+0.48*sin(0.143*x-0.293*z+1.7);
    valley += 0.11*sin(0.74*x+0.83*z+0.91*sin(x*0.36));
    valley += 1.91*(noise2(p*vec2f(0.071,0.16))-0.51)+0.39*(fbm(p*0.171)-0.5);
    var loft: f32 = smoothstep(21.0,51.0,z);
    var h: f32 = mix(base,-2.41+valley+loft*0.95,smoothstep(4.7,13.0,z));
    var ridge: f32 = exp(-sq((z-19.7+0.31*(x-11.9))*0.31)-sq((x-13.1)*0.134));
    h = mix(h,-0.37+0.091*(x-11.6)+0.071*sin(x*0.53),ridge);
    return h+0.014*noise2(p*2.27)-1.34*smoothstep(52.1,67.9,max(abs(x),z));
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = (pixel-vec2f(256.0,11.0))*vec2f(0.25,0.19);
    var h: f32 = hill(p);
    var ax: f32 = (hill(p+vec2f(0.086,0.0))-hill(p-vec2f(0.086,0.0)))/0.172;
    var az: f32 = (hill(p+vec2f(0.0,0.086))-hill(p-vec2f(0.0,0.086)))/0.172;
    return vec4f(h,ax,az,0.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

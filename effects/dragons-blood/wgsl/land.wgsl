// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    spread: f32,
    wind: f32,
    veil: f32,
    resin: f32,
    sunset: f32,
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

fn plateau(p: vec2f) -> f32 {
    var z: f32 = p.y;
    var edge: f32 = 4.06+0.69*sin(p.y*0.571)+0.91*sin(p.y*0.24+0.6);
    return 0.041-0.057*p.x+0.086*sin(p.x*0.76+z*0.81)+0.069*cos(z*0.49)-3.91*smoothstep(edge,edge+1.3,p.x);
}
fn karst(p: vec2f) -> f32 {
    var x: f32 = p.x-0.19-0.071*p.y-0.41*sin(p.y*0.69+0.73);
    var bank: f32 = smoothstep(0.26,1.21,abs(x));
    var small: f32 = noise2(p*11.0);
    var rock: f32 = noise2(p*vec2f(1.56,1.11)+vec2f(0.116*small));
    var shelf: f32 = noise2(p*3.67);
    var crack: f32 = smoothstep(0.12,0.36,abs(rock-0.42));
    var fall: f32 = smoothstep(0.0,7.4,max(-p.x-16.3,p.y-26.3));
    return plateau(p)-7.11*fall+0.019*small+0.081*shelf+bank*(0.093*rock+0.27*crack+0.061*small+0.089*shelf)*smoothstep(0.51,1.91,distance(p,vec2f(-2.86,7.53)));
}

fn draw(px: vec2f) -> vec4f {
    var p: vec2f = (px-vec2f(699.0,124.0))*0.028;
    p.x += 1.37*min(p.x+10.0,0.0);
    p.y += 2.41*max(p.y-18.0,0.0);
    var h: f32 = karst(p);
    return vec4f(h,0.0,0.0,0.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

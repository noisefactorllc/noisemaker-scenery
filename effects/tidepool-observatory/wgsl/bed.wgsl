// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    revolve: f32,
    tide: f32,
    basalt: f32,
    rain: f32,
    patina: f32,
    ember: f32,
    storm: f32,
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



fn honey(p: vec2f) -> vec2f {
    var s: vec2f = vec2f(1.0,1.7320508);
    var a: vec2f = (fract(p/s+vec2f(0.5))-vec2f(0.5))*s;
    var b: vec2f = (fract(p/s)-vec2f(0.5))*s;
    if (dot(a,a)<dot(b,b)) { return a; }
    return b;
}
fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = pixel/768.0*vec2f(14.0,15.0)-vec2f(7.0,1.0);
    var crust: f32 = fbm(p*3.31);
    var fleck: f32 = noise2(p*71.0);
    var warp: vec2f = vec2f(crust-0.5,noise2(p*4.71)-0.5);
    var q: vec2f = p*1.411+warp*0.237;
    var u: vec2f = honey(q);
    var key: vec2f = floor((q-u)*4.0+vec2f(0.5));
    var a: f32 = hashCell(key);
    var b: f32 = hashCell(key+vec2f(117.0,31.0));
    var h: f32 = max(abs(u.x),dot(abs(u),vec2f(0.5,0.8660254)));
    var crack: f32 = smoothstep(0.381,0.493,h);
    var edge: f32 = smoothstep(0.331,0.481,h);
    var beach: f32 = (0.619+0.631*a)*0.27;
    var inlet: f32 = 1.0-smoothstep(0.491,0.911,abs(p.x-0.419-0.11*p.y-0.19*sin(2.37*p.y)));
    var pool: f32 = 1.0-smoothstep(-0.31,0.471,b-0.411);
    var shelf: f32 = beach-0.117+0.053*(crust-0.5)-0.071*edge-0.119*crack;
    shelf += 0.011*fleck+0.041*uniforms.basalt-0.341*inlet-0.071*pool;
    shelf -= smoothstep(7.31,12.31,p.y)*0.511+smoothstep(3.91,5.71,-p.x)*0.41;
    return vec4f(shelf,crust,b,edge);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

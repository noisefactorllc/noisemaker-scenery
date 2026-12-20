// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    ochre: f32,
    torch: f32,
    karst: f32,
    skylight: f32,
    embers: f32,
    pools: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}



fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cellAt(x: f32, d: f32) -> f32 { return (fract(x/d+0.5)-0.5)*d; }

fn tile(p: vec2f, size: f32) -> f32 {
    var l: vec2f = floor(p);
    var f: vec2f = fract(p);
    f *= f*(vec2f(3.0)-2.0*f);
    var a: vec2f = l-floor(l/size)*size;
    var b: vec2f = a+vec2f(1.0);
    b -= floor(b/size)*size;
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}
fn mineral(p: vec2f, size: f32) -> f32 {
    var v: vec2f = vec2f(p*size/12.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

// A section along the gallery. X samples the wall by elevation or
// the pool bed and roof by lateral position. Z wraps down the passage.
fn draw(pixel: vec2f) -> vec4f {
    var z: f32 = pixel.y/64.0;
    var y: f32 = pixel.x/84.0;
    var x: f32 = y-2.7;
    var p: vec2f = vec2f(y,z);
    var ebb: f32 = mineral(p,3.0);
    var fold: f32 = mineral(p+vec2f(0.0,ebb),11.0);
    var q: vec2f = p+vec2f(0.237*fold,0.27*ebb);
    var fracture: f32 = abs(mineral(q,21.0)-0.471);
    var grit: f32 = mineral(q,91.0);
    var relief: f32 = 0.791+0.39*uniforms.karst;
    var ripple: f32 = pow(0.461+0.461*sin(29.0*y+11.7*fold),3.0);
    var ribs: f32 = pow(tile(vec2f(0.49*y+0.37*fold,14.0*z+ebb),168.0),3.7);
    var foot: f32 = bell((y-0.33)*1.71);
    var brow: f32 = smoothstep(2.69,4.37,y);
    var bulge: f32 = 0.59*foot+1.11*brow;
    var wall: f32 = 4.037-relief*(0.93*ebb+0.371*fold+0.231*fracture+0.079*grit);
    wall -= bulge*(0.39+1.37*fold+0.217*ribs+0.119*ripple);
    wall += 0.491*bell(cellAt(z-7.1,12.0)*0.73);
    var st: vec2f = vec2f(x,z);
    var rippleFloor: f32 = mineral(st,23.0);
    var slab: f32 = tile(st*2.25,27.0);
    var rocks: f32 = smoothstep(0.49,0.81,slab+0.331*rippleFloor);
    var bank: f32 = smoothstep(0.371,1.751,abs(x-1.131));
    var bed: f32 = -0.471+0.39*rippleFloor+0.27*bank+0.31*smoothstep(0.531,0.871,slab)*rocks;
    bed += 0.101*grit+0.171*fracture;
    var roof: f32 = 4.97-1.417*mineral(st,7.0)-0.413*fold-0.231*grit;
    var mineralRim: f32 = bell((x-1.731)*1.671);
    var teeth: f32 =  pow(sat(tile(st*5.5,66.0)),7.0);
    roof -= (0.47+0.73*uniforms.karst)*teeth;
    roof += 2.47*bell((x-0.31)*1.11);
    var drapery: f32 = tile(vec2f(0.47*x+fold*0.39,13.0*z),156.0);
    roof -= mineralRim*(0.311+1.371*pow(drapery,3.0));
    // Water feeding a fracture line grows pendant, fluted columns along
    // the lip. Keep the tapered tip part of the traced roof profile.
    var u: f32 = z*4.0;
    var k: f32 = floor(u);
    var salt: f32 = hashCell(vec2f(k,19.0));
    var reach: f32 = hashCell(vec2f(k,71.0));
    var lip: f32 = 1.37+0.31*cos(1.57079633*z)+0.39*salt;
    var dist: vec2f = vec2f(x-lip,0.25*(fract(u)-0.5));
    var spike: f32 = sat(length(dist)/0.131);
    var origin: f32 = 2.291+0.811*reach;
    var tip: f32 = origin+(0.91+0.211*salt)*sqrt(spike)+0.271*spike+0.037*grit;
    var tooth: f32 = mix(tip,roof,smoothstep(0.53,0.97,spike));
    roof = min(roof,tooth);
    return vec4f(wall,bed,max(2.21,roof),grit);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

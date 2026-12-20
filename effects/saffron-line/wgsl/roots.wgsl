// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    curve: f32,
    snowline: f32,
    sunburst: f32,
    gold: f32,
    windage: f32,
    needles: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var cutTex: texture_2d<f32>;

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

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn lineZ() -> f32 { return 48.0*fract(uniforms.travel); }
fn curveX(z: f32) -> f32 {
    return 0.0043*z*z*(0.58+0.89*uniforms.curve);
}
fn camera() -> vec3f {
    var t: f32 = clockPhase();
    var sway: f32 = sin(6.0*t+0.61)*0.025+sin(t*4.0)*0.037;
    return vec3f(-0.218+0.38*(uniforms.approach-0.5)+sway,1.34+0.51*(uniforms.altitude-0.5)+0.013*sin(t*8.0),0.0);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var up: f32 = 1.0-smoothstep(0.56,1.53,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.26);
    p = turn(p,0.011*sin(4.0*t)+0.004*cos(6.0*t));
    var yz: vec2f = turn(vec2f(p.y,1.04-0.172*up),0.066+0.023*sin(2.0*t+0.36));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.15-0.116*up+0.048*sin(t)-0.06*(uniforms.approach-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn saw(p: f32, size: f32) -> f32 { return p-floor(p/size)*size; }
fn ridge(p: f32, width: f32) -> f32 { return exp(-sq(p/width)); }

fn periodic(p: vec2f, cells: f32) -> f32 {
    var q: vec2f = vec2f(p.x,p.y*cells/48.0);
    var f: vec2f = fract(q);
    f = f*f*(vec2f(3.0)-2.0*f);
    var a: vec2f = floor(q);
    var y: f32 = saw(a.y,cells);
    var z: f32 = saw(a.y+1.0,cells);
    return mix(mix(hashCell(vec2f(a.x,y)),hashCell(vec2f(a.x+1.0,y)),f.x),
               mix(hashCell(vec2f(a.x,z)),hashCell(vec2f(a.x+1.0,z)),f.x),f.y);
}

fn slopeData(x: f32, z: f32) -> vec4f {
    var g: vec2f = vec2f(clamp(x/0.047+271.5,0.0,638.99),16.0*(z+lineZ())-0.5);
    var f: vec2f = fract(g);
    var y: i32 = i32(saw(floor(g.y),768.0));
    var a: vec2i = vec2i(i32(g.x),y);
    var b: vec2i = vec2i(i32(g.x),(y+1)%768);
    var c: vec4f = mix(textureLoad(cutTex,a,0),textureLoad(cutTex,a+vec2i(1,0),0),f.x);
    var d: vec4f = mix(textureLoad(cutTex,b,0),textureLoad(cutTex,b+vec2i(1,0),0),f.x);
    return mix(c,d,f.y);
}
fn elevation(p: vec3f) -> f32 {
    return slopeData(p.x-curveX(p.z),p.z).x;
}


// Store tree axes once. Trees wrap well beyond the far fog bank and
// fall behind the eye before being recycled.
fn draw(pixel: vec2f) -> vec4f {
    var id: i32 = i32(floor(pixel.y));
    var row: i32 = id/24;
    var k: f32 = f32(id%24);
    var seed: f32 = hashCell(vec2f(k,f32(row)));
    var age: f32 = hashCell(vec2f(k+11.0,f32(row)));
    var a: f32 = 2.0*k+0.19+1.51*age;
    var x: f32 = 2.876+seed*1.482;
    var h: f32 = 2.51+4.16*age;
    if (row == 1) { x = 4.651+seed*2.308; h *= 1.57; }
    if (row == 2) {
        x = -2.638-2.076*seed;
        h = 1.32+2.73*age;
        if (id%8 == 1) {
            x = -3.14;
            h = 7.413;
            a = 2.0*k+1.63;
        }
    }
    if (row == 3) { x = -6.711-5.03*seed; h = 3.76+2.18*age; }
    var z: f32 = saw(a-lineZ()+2.26,48.0)-2.26;
    var y: f32 = slopeData(x,z).x-0.207;
    return vec4f(curveX(z)+x,y,z,h);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

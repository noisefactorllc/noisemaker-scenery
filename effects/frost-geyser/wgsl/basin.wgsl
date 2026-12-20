// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunrise: f32,
    eruption: f32,
    wind: f32,
    steam: f32,
    frost: f32,
    clarity: f32,
    ripples: f32,
    flurries: f32,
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

fn bell(x: f32) -> f32 { return exp(-x*x); }
// Sinter builds a rounded lip just upwind of the point of overflow.
fn shelf(prev: vec4f, q: vec2f, radius: vec2f, level: f32, key: vec2f, rough: f32) -> vec4f {
    var edge: f32 = (length(q/radius)-1.0)*radius.y;
    edge += rough*0.079+0.067*key.y;
    if (edge > 1.63) { return prev; }
    var brim: f32 = level+0.053*bell(edge*4.91)+0.043*rough;
    brim -= 0.279*smoothstep(0.067,0.571,edge)+0.63*smoothstep(0.47,1.63,edge);
    var depth: f32 = 0.151+0.299*smoothstep(0.0,0.611,-edge)+0.274*smoothstep(0.44,0.99,-edge);
    var h: f32 = brim-depth*smoothstep(0.0,0.161,-edge);
    var wt: f32 = -3.0;
    if (edge < 0.043) { wt = level; }
    if (max(h,wt) < max(prev.x,prev.y)) { return prev; }
    return vec4f(h,wt,edge,key.x);
}
fn basalt(p: vec2f) -> vec2f {
    var v: vec2f = vec2f(p.x,p.y*0.8660254);
    var g: vec2f = v/vec2f(1.0,1.5);
    var a: vec2f = fract(g)-vec2f(0.5);
    var b: vec2f = fract(g+vec2f(0.5))-vec2f(0.5);
    a.y *= 1.5;
    b.y *= 1.5;
    var q: vec2f = a;
    if (dot(b,b) < dot(a,a)) { q = b; }
    var k: f32 = hashCell(floor((v-q)*4.0+vec2f(0.1)));
    var u: vec2f = abs(q);
    return vec2f(k,max(u.x,dot(u,normalize(vec2f(0.5,0.866)))));
}
// Log distance packs the shallowest water and the near ice crystals tightly.
fn draw(pixel: vec2f) -> vec4f {
    var z: f32 = exp(pixel.y*0.0042)*3.03-7.0;
    var x: f32 = (pixel.x-480.0)*(z+7.0)*0.002931;
    var p: vec2f = vec2f(x,z);
    var f: f32 = fbm(p*0.813);
    var a: f32 = noise2(p*2.071);
    var g: f32 = noise2(p*9.16);
    var b: f32 = noise2(p*26.71);
    var k: f32 = noise2(p*73.71);
    var shift: vec2f = vec2f(1.331*f+0.44*g-0.753,0.777*a+0.191*b-0.516);
    var q: vec2f = p+shift*vec2f(0.497,0.501);
    var rough: f32 = 0.301*a+0.671*g+0.467*b+0.191*k-0.776;
    var scale: f32 = (length((q-vec2f(2.317,6.611))/vec2f(5.161,4.161))-1.0)*4.237;
    var snow: f32 = smoothstep(0.143,0.701,f-0.087*rough);
    var h: f32 = 0.049+0.079*(f-0.5)+0.023*rough+0.009*b+0.026*snow;
    var cell: vec2f = p*1.31+vec2f(0.177*f,0.231*a);
    var id: vec2f = floor(cell);
    var pick: f32 = hashCell(id);
    var seed: f32 = hashCell(id+vec2f(11.0,61.0));
    var uv: vec2f = turn(fract(cell)-vec2f(0.5)+vec2f(0.27*(seed-0.5),0.29*(pick-0.5)),pick*6.283);
    uv.y *= 1.24;
    var pq: vec2f = abs(uv);
    var l: f32 = max(dot(pq,vec2f(0.51,0.87)),max(pq.x,pq.y));
    var lid: f32 = 0.171+0.201*pick;
    var rocks: f32 = smoothstep(-0.01,0.231,min(lid-0.61*uv.x-0.047*g,(lid-l)*1.19+0.043*g));
    rocks *= smoothstep(0.31,0.51,seed)*smoothstep(0.113,0.471,scale);
    h += (0.061+0.161*pick-0.157*uv.x+0.111*rough)*rocks+0.037*smoothstep(0.711,0.96,g);
    h += (0.057+0.049*(g-0.5))*bell(8.39*scale)+0.051*(b-0.5)*bell(5.7*scale);
    var wt: f32 = -3.0;
    if (scale < 0.061) {
        wt = 0.017;
        var trough: f32 = length((q-vec2f(3.247,6.591))*vec2f(0.53,0.631));
        var lip: f32 = 0.119+0.206*f+0.13*a+0.113*rough;
        h -= smoothstep(-0.03,0.34,-scale)*lip;
        h -= 0.147*smoothstep(0.41,0.531,-scale)+0.131*smoothstep(0.861,0.961,-scale);
        h -= (0.056*a+0.037*rough)*smoothstep(0.0,0.39,-scale);
        h -= 0.713*(1.0-smoothstep(0.87,1.96,trough))+1.47*(1.0-smoothstep(0.69,1.217,trough));
    }
    var layer: vec4f = vec4f(h,wt,scale,rocks);
    if (z > 6.11 && z < 31.0) {
        var key: vec2f = vec2f(-1.0,f-0.411);
        layer = shelf(layer,q-vec2f(-3.63,12.131),vec2f(4.761,2.811),0.354,key,rough);
        layer = shelf(layer,q-vec2f(1.231,12.714),vec2f(4.014,2.651),0.374,key,rough);
        layer = shelf(layer,q-vec2f(10.89,15.27),vec2f(6.311,4.19),0.496,key,rough);
        layer = shelf(layer,q-vec2f(-2.897,15.71),vec2f(6.63,3.721),0.633,key,rough);
        layer = shelf(layer,q-vec2f(3.167,16.74),vec2f(3.61,3.91),0.731,key,rough);
        layer = shelf(layer,q-vec2f(-4.811,19.61),vec2f(6.27,3.641),1.094,key,rough);
        layer = shelf(layer,q-vec2f(-2.29,22.76),vec2f(6.211,3.131),1.371,key,rough);
        layer = shelf(layer,q-vec2f(-6.31,25.34),vec2f(6.221,3.671),1.631,key,rough);
    }
    var wall: f32 = x+0.231*z-23.71+0.127*rough+2.97*noise2(p*0.175);
    if (wall > -6.0) {
        var block: vec2f = basalt(p*0.457+vec2f(0.033*f,0.011*g));
        var slope: f32 = 0.051+2.413*smoothstep(-6.0,0.741,wall)*(0.641+0.417*a+0.267*g);
        var spire: f32 = (5.371+1.691*block.x+1.131*f-1.341*smoothstep(0.404,0.537,block.y))*smoothstep(-1.07,0.117,wall);
        var cliff: f32 = slope+spire+0.193*rough;
        if (cliff > max(layer.x,layer.y)) { layer = vec4f(cliff,-3.0,2.0,2.0+block.x); }
    }
    return layer;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

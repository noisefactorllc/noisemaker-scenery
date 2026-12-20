// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    erosion: f32,
    lamps: f32,
    sunlight: f32,
    haze: f32,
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
    for (var i: i32 = 0; i < 4; i++) {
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
// Cross sections through the gorge, sampled in height and distance along
// the river. The channel can undercut both banks and overhang the path.
fn draw(pixel: vec2f) -> vec4f {
    var z: f32 = 13.0*exp(pixel.x*0.004212)-19.0;
    var y: f32 = pixel.y*0.15957-21.3;
    var p: vec2f = vec2f(z,y);
    var crag: f32 = fbm(p*vec2f(0.11,0.043));
    var bands: f32 = fbm(p*vec2f(0.119,0.713));
    var fine: f32 = noise2(p*4.613);
    var apron: f32 = 1.0-smoothstep(-17.0,-8.61,y);
    var crest: f32 = 2.31+10.11*fbm(vec2f(z*0.079,17.0));
    var revetment: f32 = 6.17*smoothstep(crest-1.461,crest+1.241,y);
    var ripple: f32 = 2.761*sin(z*0.113)+1.271*cos(z*0.211);
    var river: f32 = -9.714-0.331*z+ripple;
    var base: f32 = -20.11-0.213*z+4.891*sin(z*0.089);
    var left: f32 = base+(crag-0.51)*13.61+2.371*(bands-0.571)+0.211*fine-revetment;
    left -= smoothstep(crest+1.131,crest+3.831,y)*18.0+max(0.0,y-crest-3.831)*4.0;
    left = mix(min(left,river-1.4),river-1.417-0.817*fine-0.961*bands,apron);
    left += 48.0*smoothstep(79.0,122.0,z)*(1.0-smoothstep(crest,crest+4.0,y));
    var cutaway: f32 = fbm(vec2f(z*0.17+11.4,y*0.069));
    var x: f32 = 3.571-0.307*z;
    var right: f32 = x+0.131+2.971*(cutaway-0.711)+1.701*(bands-0.517)+0.133*fine;
    right += 6.93*smoothstep(crest,crest+3.441,y);
    right += 38.0*smoothstep(crest+5.71,crest+9.31,y);
    right = mix(right,river+1.161+0.831*bands+0.071*fine,apron);
    return vec4f(left,right,bands,crag);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

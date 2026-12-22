// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    filaments: f32,
    fluting: f32,
    spread: f32,
    undulation: f32,
    transmission: f32,
    dew: f32,
    veil: f32,
    focus: f32,
    aperture: f32,
    drift: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sq(a: f32) -> f32 { return a*a; }

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn humus(p: vec2f) -> vec4f {
    var pixel: vec2f = clamp(vec2f(p.x/0.0167+447.5,(p.y+1.07)/0.0247-0.5),vec2f(0.0),vec2f(894.99,718.99));
    var i: vec2i = vec2i(floor(pixel));
    var w: vec2f = fract(pixel);
    var a: vec4f = mix(textureLoad(bedTex,i,0),textureLoad(bedTex,i+vec2i(1,0),0),w.x);
    var b: vec4f = mix(textureLoad(bedTex,i+vec2i(0,1),0),textureLoad(bedTex,i+vec2i(1,1),0),w.x);
    return mix(a,b,w.y);
}
fn runnel(z: f32) -> f32 {
    return -0.67+0.331*sin(z*1.471-2.311)+0.159*cos(z*3.319+0.197)+0.151*sin(z*0.473);
}
fn brook(p: vec2f) -> f32 {
    var side: f32 = abs(p.x-runnel(p.y));
    return side-0.093-0.077*sin(3.137*p.y)-0.091*cos(1.731*p.y);
}
fn cluster(i: i32) -> vec4f {
    if (i == 0) { return vec4f(1.591,0.0,4.371,1.0); }
    if (i == 1) { return vec4f(-4.871,0.417,8.511,0.751); }
    if (i == 2) { return vec4f(-2.771,0.131,9.971,0.651); }
    if (i == 3) { return vec4f(-1.61,0.0,13.761,0.391); }
    if (i == 4) { return vec4f(1.91,0.0,16.671,0.681); }
    return vec4f(5.131,0.0,11.11,0.561);
}
fn curved(p: vec3f, id: f32, t: f32) -> vec3f {
    var u: f32 = smoothstep(0.0,2.53,p.y);
    var s: f32 = 1.0-2.0*step(0.5,id);
    var lean: f32 = u*(0.039*s+0.107*sin(t+id)+0.173*sin(2.117*p.y+id));
    lean += step(0.5,id)*0.417*sin(1.831*id)*u;
    return vec3f(p.x+lean,p.y,p.z-0.111*u*sin(t+id));
}
// Resolve the roots against the displaced bed once. The first rows
// carry the two ends of the silk spans.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = phase();
    var id: f32 = floor(pixel.x);
    if (pixel.y<2.0) {
        var seed: f32 = hashCell(vec2f(id,21.0));
        var rand: f32 = hashCell(vec2f(id,5.0));
        var h: f32 = 1.117+0.991*rand;
        var phi: f32 = -3.11+1.211*seed;
        var point: vec3f = cluster(0).xyz+vec3f(0.397*cos(phi),h,0.397*sin(phi));
        var d: vec3f = point-cluster(0).xyz;
        var anchor: vec3f = point+d-curved(d,0.0,t);
        var foot: vec2f = vec2f(-0.731+1.331*hashCell(vec2f(id,71.0)),2.471+1.371*seed+0.197*rand);
        var stalk: vec3f = vec3f(foot.x,max(0.109,humus(foot).x)-0.041,foot.y);
        var axis: vec3f = anchor-stalk;
        if (pixel.y<1.0) { return vec4f(stalk,seed); }
        return vec4f(axis,0.067+0.341*seed+0.017*sin(2.0*t+17.71*seed));
    }
    var row: f32 = floor(pixel.y)-2.0;
    var cell: f32 = id-32.0;
    var z: f32 = 1.531+row*0.291;
    var spacing: f32 = 0.361+0.037*sin(row*13.0);
    var h: f32 = hashCell(vec2f(cell,row));
    var b: f32 = hashCell(vec2f(row,cell+17.0));
    var x: f32 = spacing*(cell+0.413+0.171*b);
    var base: f32 = humus(vec2f(x,z)).x-0.051;
    var bank: f32 = smoothstep(-0.019,0.33,brook(vec2f(x,z)));
    var growth: f32 = (0.121+0.337*sq(h))*bank;
    return vec4f(x,base,growth,b);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

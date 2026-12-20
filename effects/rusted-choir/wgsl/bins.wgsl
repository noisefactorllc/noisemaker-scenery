// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    corrosion: f32,
    mistDepth: f32,
    wetness: f32,
    cutting: f32,
    sprayMist: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var embersTex: texture_2d<f32>;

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
fn yard() -> f32 { return 48.0*fract(uniforms.travel); }
fn saw(z: f32, scale: f32) -> f32 { return z-scale*floor(z/scale); }
fn center(z: f32, scale: f32) -> f32 { return z-scale*floor(z/scale+0.5); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = clockPhase();
    return vec3f((uniforms.approach-0.5)*0.831+0.037*sin(5.0*t),1.011+0.571*uniforms.altitude+0.013*sin(16.0*t),yard());
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var narrow: f32 = 1.0-smoothstep(0.51,1.76,uniforms.resolution.x/uniforms.resolution.y);
    var f: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.31);
    f = turn(f,0.0071*sin(7.0*t)+0.0061*sin(13.0*t));
    var yz: vec2f = turn(vec2f(f.y,0.939-0.271*narrow),-0.117-0.021*cos(2.0*t)-0.071*narrow);
    var xz: vec2f = turn(vec2f(f.x,yz.y),0.097*(uniforms.approach-0.5)+0.011*cos(3.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn rustNoise(p: vec2f, cells: f32) -> f32 {
    var q: vec2f = vec2f(p.x,p.y*cells/48.0);
    var f: vec2f = fract(q);
    f = f*f*(vec2f(3.0)-2.0*f);
    var a: vec2f = floor(q);
    var y: f32 = saw(a.y,cells);
    var z: f32 = saw(a.y+1.0,cells);
    return mix(mix(hashCell(vec2f(a.x,y)),hashCell(vec2f(a.x+1.0,y)),f.x),
               mix(hashCell(vec2f(a.x,z)),hashCell(vec2f(a.x+1.0,z)),f.x),f.y);
}
fn rustLayer(p: vec2f, cells: f32) -> f32 {
    return 0.51*rustNoise(p,cells)+0.271*rustNoise(vec2f(p.x*2.1,p.y),cells*2.0)
        +0.143*rustNoise(vec2f(p.x*4.31,p.y),cells*4.0)+0.073*rustNoise(vec2f(p.x*8.911,p.y),cells*8.0);
}
fn arcZ(t: f32) -> f32 { return 12.61+0.93*sin(2.0*t); }
fn arcY(t: f32) -> f32 { return 5.617+0.717*cos(2.0*t)+0.147*sin(6.0*t); }
fn arcPower(t: f32) -> f32 {
    return uniforms.cutting*(0.871+0.117*sin(22.0*t)+0.17*sin(51.0*t)+0.061*cos(7.0*t));
}
fn arcSource(z: f32, t: f32) -> vec3f {
    return vec3f(5.571,arcY(t),z);
}

fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = clockPhase();
    var eye: vec3f = camera();
    var groupIndex: i32 = i32(pixel.x)/24;
    var row: i32 = i32(pixel.y)/24;
    var cluster: i32 = row/2;
    var mirror: bool = row-2*cluster == 1;
    if (mirror) { eye.y = -eye.y; }
    var z: f32 = saw(arcZ(t)-eye.z+1.0,24.0)-1.0+24.0*f32(cluster);
    if (z < 1.31 || z > 45.01) { return vec4f(0.0); }
    var tile: vec2f = (pixel-24.0*vec2f(f32(groupIndex),f32(row)))*0.4375-vec2f(6.5,8.5);
    var src: vec3f = arcSource(z+eye.z,t)-eye;
    var words: vec4f = vec4f(0.0);
    for (var c: i32 = 0; c < 4; c++) {
        var bits: u32 = 0u;
        for (var i: i32 = 0; i < 20; i++) {
            var id: i32 = groupIndex*80+20*c+i;
            var p: vec3f = textureLoad(embersTex,vec2i(id,0),0).xyz+src;
            if (p.z < 0.071) { continue; }
            var uv: vec2f = p.xy*(z/p.z)-src.xy;
            var gap: vec2f = abs(uv-tile);
            var bound: f32 = 0.231+(0.241+0.0061*z)*max(1.0,z/p.z);
            if (mirror) { bound += 0.017*z; }
            if (max(gap.x,gap.y) < bound) { bits = bits | (1u << u32(i)); }
        }
        words[c] = f32(bits);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

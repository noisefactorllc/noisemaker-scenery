// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    surf: f32,
    sheen: f32,
    twilight: f32,
    incandescence: f32,
    steam: f32,
    ejecta: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}



fn sq(a: f32) -> f32 { return a*a; }

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = wave();
    return vec3f(2.371+2.471*(uniforms.approach-0.5)+0.237*cos(2.0*t),3.117+1.611*uniforms.altitude,24.0*fract(uniforms.travel));
}
fn impact(id: f32) -> vec2f {
    if (id < 0.5) { return vec2f(0.77,3.19); }
    if (id < 1.5) { return vec2f(3.671,5.89); }
    if (id < 2.5) { return vec2f(0.411,15.51); }
    return vec2f(3.511,18.11);
}

// Independent grains of spatter and water start at each entry point.
fn draw(pixel: vec2f) -> vec4f {
    var id: f32 = floor(pixel.x);
    var k: f32 = floor(id/160.0);
    var mouth: vec2f = impact(k);
    var eye: vec3f = camera();
    var z: f32 = 24.0*fract((mouth.y-eye.z+3.0)/24.0)-3.0;
    var a: f32 = hashCell(vec2f(id,17.0));
    var b: f32 = hashCell(vec2f(id,23.0));
    var c: f32 = hashCell(vec2f(id,61.0));
    var angle: f32 = 6.2831853*c;
    var life: f32 = fract(a+(5.0+floor(5.0*b))*fract(uniforms.time));
    var push: f32 = 0.61+0.317*cos(wave()*5.0+1.91*k);
    var reach: f32 = 0.411+1.311*b;
    var up: f32 = 2.11+6.317*sq(hashCell(vec2f(id,71.0)))*push;
    var v: vec3f = vec3f(0.611+cos(angle)*reach,up,sin(angle)*reach-0.391);
    var p: vec3f = vec3f(mouth.x-eye.x+0.171+0.241*(a-0.5),0.11-eye.y,z-0.171);
    p += v*life-vec3f(0.0,(up+0.11)*life*life,0.0);
    var bright: f32 = smoothstep(0.0,0.071,life)*(1.0-smoothstep(0.53,1.0,life))*smoothstep(0.0,1.17,z)*(1.0-smoothstep(13.0,20.0,z));
    return vec4f(p,bright);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

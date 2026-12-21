// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    flowers: f32,
    breeze: f32,
    sunlight: f32,
    petals: f32,
    wetness: f32,
    lamps: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn street(z: f32) -> f32 {
    var a: f32 = 6.28318530718 * fract(z / 40.0);
    return 0.78 * sin(a - 0.17) + 0.14 * cos(a * 2.0 + 1.271);
}

fn camera() -> vec3f {
    var z: f32 = 40.0*fract(uniforms.travel);
    return vec3f(street(z)-0.711+1.291*(uniforms.approach-0.5),0.974+0.966*uniforms.altitude+0.039*sin(4.0*season()),z);
}
fn draw(pixel: vec2f) -> vec4f {
    var id: f32 = floor(pixel.x);
    var seed: f32 = hashCell(vec2f(id,3.0));
    var randomZ: f32 = hashCell(vec2f(id,181.0));
    var cycle: f32 = 2.0+floor(4.0*hashCell(vec2f(id,51.0)));
    var life: f32 = fract(seed+fract(uniforms.time)*cycle);
    var angle: f32 = 6.28318531*life;
    var sway: f32 = season()*3.0+11.7*seed;
    var z: f32 = 40.0*randomZ+0.481*cos(sway)+0.417*sin(angle*2.0);
    var x: f32 = 9.7*(hashCell(vec2f(id,41.0))-0.5)+street(z);
    x += 0.317*cos(angle*2.0)+uniforms.breeze*(1.7*life+0.617*sin(sway+angle));
    var y: f32 = 4.71-4.591*life+0.143*sin(angle*3.0+sway);
    var eye: vec3f = camera();
    var dz: f32 = 40.0*fract((z-eye.z+3.0)/40.0)-3.0;
    var alpha: f32 = smoothstep(0.0,0.11,life)*(1.0-smoothstep(0.87,1.0,life));
    alpha *= smoothstep(0.41,1.3,dz)*(1.0-smoothstep(22.0,34.0,dz));
    return vec4f(x-eye.x,y-eye.y,dz,alpha);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

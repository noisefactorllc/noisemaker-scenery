// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    caustics: f32,
    coral: f32,
    clarity: f32,
    surface: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bend(z: f32) -> f32 {
    var p: f32 = z*0.3490658504;
    return 0.303*sin(p)+0.188*cos(2.0*p+1.34)+0.043*sin(5.0*p);
}
fn camera() -> vec3f {
    var z: f32 = 18.0*fract(uniforms.travel);
    return vec3f(bend(z)+(uniforms.drift-0.5)*0.93,1.837+1.13*(uniforms.altitude-0.5),z);
}

// Eddies carry each shoal around a closed orbit. Orient the tapered
// silhouettes by the velocity of the orbit with independent fin beats.
fn draw(pixel: vec2f) -> vec4f {
    var row: i32 = i32(pixel.y);
    var bank: f32 = f32(row/11);
    var id: f32 = f32(row%11);
    var side: f32 = 1.0-4.0*fract(bank*0.5);
    var t: f32 = phase();
    var key: vec2f = vec2f(bank,31.0);
    var rnd: f32 = hashCell(key);
    var offset: f32 = t+6.28*rnd;
    var seed: f32 = hashCell(vec2f(id,bank+4.0));
    var a: f32 = offset+0.17*sin(3.0*t+seed*6.28);
    var p: vec3f = vec3f(side*(1.51+0.46*sin(a)),1.13+1.31*hashCell(key+vec2f(12.0))+0.25*cos(2.0*a),1.5*bank+0.46*cos(a));
    var r: f32 = 0.043+0.048*seed;
    if (id==0.0) { r = 1.58; }
    if (id>0.0) {
        p += vec3f((hashCell(vec2f(bank,id+18.0))-0.5)*1.38,0.92*(hashCell(vec2f(id+31.0,bank))-0.5),hashCell(vec2f(bank,id+29.0))-0.5);
    }
    p.z = camera().z+wrapMod(p.z-camera().z+2.0,18.0)-2.0;
    if (pixel.x<1.0) { return vec4f(p,r); }
    var swim: vec3f = normalize(vec3f(side*cos(a),-0.29*sin(2.0*a),-sin(a)+0.23*sin(t*13.0+seed*21.0)));
    return vec4f(swim,seed);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

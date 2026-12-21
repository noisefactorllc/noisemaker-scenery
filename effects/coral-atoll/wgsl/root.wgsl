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
@group(0) @binding(1) var bedTex: texture_2d<f32>;

fn bedLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(bedTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }

fn bend(z: f32) -> f32 {
    var p: f32 = z*0.3490658504;
    return 0.303*sin(p)+0.188*cos(2.0*p+1.34)+0.043*sin(5.0*p);
}
fn camera() -> vec3f {
    var z: f32 = 18.0*fract(uniforms.travel);
    return vec3f(bend(z)+(uniforms.drift-0.5)*0.93,1.837+1.13*(uniforms.altitude-0.5),z);
}

fn bedAt(p: vec2f) -> vec4f {
    return bedLinear(vec2f(clamp(0.5+p.x/9.6,0.001,0.999),(fract(p.y/18.0)*1080.0+1.0)/1082.0));
}

// Anchor colonies in staggered shelves on the measured reef surface.
// Each root and its whole family share a wrap in front of the swimmer.
fn draw(pixel: vec2f) -> vec4f {
    var i: f32 = floor(pixel.y);
    var row: f32 = floor(i/6.0);
    var side: f32 = 1.0-4.0*fract(i*0.5);
    var tier: f32 = floor((i-6.0*row)*0.5);
    var id: vec2f = vec2f(i,13.0);
    var seed: f32 = hashCell(id);
    var hue: f32 = hashCell(id+vec2f(60.0));
    var z: f32 = (row+0.53*tier+0.31*side+0.72*seed)*1.125;
    var x: f32 = bend(z)+side*(1.479+0.616*tier+0.316*hashCell(id+vec2f(16.0)));
    var y: f32 = bedAt(vec2f(x,z)).x;
    var size: f32 = (0.449+0.322*hashCell(id+vec2f(24.0)))*(0.65+0.48*uniforms.coral);
    var kind: f32 = hashCell(id+vec2f(72.0));
    if (tier<0.5 && kind<0.235) { size *= 0.819; }
    size *= 1.0+0.071*tier;
    if (tier<0.5 && kind>=0.235 && kind<0.394) { kind = 0.531+0.36*seed; }
    if (tier>0.5 && tier<1.5 && seed<0.313) { kind = 0.131; }
    var dz: f32 = wrapMod(z-camera().z+1.34,18.0)-1.34;
    if (pixel.x<1.0) {
        return vec4f(x,y-0.121,camera().z+dz,size);
    }
    return vec4f(seed,hue,kind,side);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

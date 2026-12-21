// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    icebergs: f32,
    glacierBlue: f32,
    ripples: f32,
    twilight: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var groupTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = phase();
    return vec3f(9.672+24.0*fract(uniforms.travel)-0.713*sin(t),0.881+uniforms.altitude*0.673+0.037*cos(2.0*t),0.07*sin(t));
}

// Conservative projected bounds. The mirror eye has the same XZ origin.
fn draw(pixel: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var az: f32 = (pixel.x/1536.0-0.5)*2.24-0.479;
    var large: u32 = 0u;
    var small: u32 = 0u;
    // Secondary rays leave any point on the swash. Bin their origins
    // independently of the eye, splitting left and right travel.
    var row: f32 = floor(pixel.x/128.0);
    var startX: f32 = (pixel.x-128.0*row)*0.1875;
    var startZ: f32 = row*0.375;
    var leftBits: u32 = 0u;
    var rightBits: u32 = 0u;
    var slope: f32 = tan(az);
    var span: f32 = max(abs(tan(az+0.00075)-slope),abs(tan(az-0.00075)-slope));
    for (var k: i32 = 0; k<45; k++) {
        var pos: vec3f = textureLoad(groupTex,vec2i(0,k),0).xyz;
        var box: vec3f = textureLoad(groupTex,vec2i(1,k),0).xyz;
        var dz: f32 = pos.z-eye.z;
        var x: f32 = wrapMod(eye.x+slope*dz-pos.x+12.0,24.0)-12.0;
        var allowance: f32 = box.x+abs(slope)*box.z+(abs(dz)+box.z)*span;
        if (abs(x)<=allowance+0.002 || az< -1.51) {
            if (k<21) { large |= 1u<<u32(k); }
            else { small |= 1u<<u32(k-21); }
        }
        if (k>=21 && pos.z+box.z>=startZ-0.002 && pos.z-box.z<=startZ+3.377) {
            var rel: f32 = startX-pos.x;
            var reach: f32 = box.x+1.597;
            if (abs(wrapMod(rel+10.5,24.0)-12.0)<=reach) { leftBits |= 1u<<u32(k-21); }
            if (abs(wrapMod(rel+13.5,24.0)-12.0)<=reach) { rightBits |= 1u<<u32(k-21); }
        }
    }
    return vec4f(f32(large),f32(small),f32(leftBits),f32(rightBits));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

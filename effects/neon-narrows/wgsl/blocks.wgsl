// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    neon: f32,
    windows: f32,
    vapor: f32,
    traffic: f32,
    rain: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

// Rows of tenements descend toward the highway. Leave its serpentine
// easement open between the inner faces of the towers.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.y);
    var f: f32 = f32(i);
    var a: f32 = hashCell(vec2f(f,27.0));
    var b: f32 = hashCell(vec2f(f,91.0));
    var c: f32 = hashCell(vec2f(f,11.0));
    var j: f32 = f32(i/2);
    var s: f32 = 4.0*fract(0.5*f)-1.0;
    var layer: i32 = i/48;
    var k: f32 = f32(layer);
    var row: f32 = j-k*24.0;
    var z: f32 = 39.0+22.0*row+10.0*k+6.0*(a-0.5);
    var w: f32 = 6.7+5.67*b;
    var d: f32 = 6.91+4.79*c;
    var h: f32 = (0.86*b-0.611)*min(z,141.0);
    var x: f32 = s*(11.6+w+0.088*z+6.3*c+k*28.0)+0.049*z;
    if (layer > 0) { h += 13.19*k; }
    if (layer == 3) {
        x = (j-83.37)*22.2+9.21*(a-0.5);
        z = 599.0+52.0*b;
        h = -71.0+181.0*c;
    }
    if (i == 0) { x = -21.67; z = 28.0; w = 10.61; d = 9.72; h = 28.17; }
    if (i == 1) { x = 27.81; z = 33.51; w = 8.68; d = 10.91; h = 31.4; }
    if (i == 2) { x = -25.42; z = 46.0; w = 10.97; d = 8.53; h = 9.92; }
    if (i == 3) { x = 23.71; z = 50.41; w = 6.13; d = 6.19; h = -22.5; }
    if (i == 4) { x = -18.01; z = 65.2; w = 6.24; d = 6.6; h = -20.64; }
    if (i == 5) { x = 34.19; z = 82.41; w = 7.31; d = 8.19; h = -16.311; }
    if (i == 6) { x = -21.56; z = 116.8; w = 8.31; d = 11.181; h = 17.36; }
    if (i == 7) { x = 51.71; z = 114.14; w = 11.74; d = 12.33; h = 15.987; }
    if (i == 8) { x = 28.7; z = 418.0; w = 7.6; d = 9.4; h = 97.31; }
    if (i == 9) { x = 15.0; z = 337.0; w = 13.75; d = 8.19; h = 44.19; }
    if (i == 10) { x = -5.1; z = 266.0; w = 10.17; d = 7.19; h = -3.19; }
    if (pixel.x < 1.0) { return vec4f(x,z,w,d); }
    return vec4f(h,a,b,c);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

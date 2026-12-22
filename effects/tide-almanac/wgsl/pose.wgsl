// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    heave: f32,
    wash: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn bell(a: f32) -> f32 { return exp(-a*a); }

// Columns interlock from the cliff to the intertidal pavement.
// Store each cell's cap, inradius and the slopes of its tilted top.
fn draw(pixel: vec2f) -> vec4f {
    var index: vec2f = floor(pixel)-vec2f(28.0,4.0);
    var p: vec2f = vec2f(index.x+fract(index.y*0.5),index.y*0.8660254);
    var x: f32 = p.x;
    var z: f32 = p.y;
    var a: f32 = hashCell(index);
    var b: f32 = hashCell(index+vec2f(71.0,19.0));
    var c: f32 = hashCell(index+vec2f(11.0,37.0));
    var line: f32 = -1.131-0.117*z+1.431*sin(0.631*z+1.931)+0.417*cos(0.317*z);
    var inland: f32 = line-x;
    var uplift: f32 = (uniforms.heave-0.5)*sin(x*1.931+1.371*z);
    var h: f32 = -2.71;
    if (inland> -1.17 && z>0.0) {
        h = 0.371+0.611*b+0.171*uplift+0.371*inland;
        h += 0.671*smoothstep(1.1,2.1,inland)+0.231*cos(0.89*z);
        h += (0.611+0.919*a)*smoothstep(2.31,3.739,inland);
        h += min(3.0,0.517*max(0.0,inland-4.0));
    }
    if (z<4.51+0.481*sin(1.97*x) && x> -3.0) {
        h = 0.561+0.197*a+0.119*c+0.231*uplift;
        if (x==0.0 && z>3.0) { h -= 0.331; }
        if (x>3.1) { h -= 0.33+0.67*(x-3.1); }
        if (x< -1.0) { h += 0.171+0.37*b; }
        if (x>=0.0 && z>3.8) { h -= 0.411; }
    }
    if (x==2.0 && index.y==4.0) { h = 1.057+0.131*uplift; }
    if (z>=4.51 && z<7.11 && x> -1.71 && x<2.731) {
        h = 0.171+0.319*c+0.161*uplift+0.447*bell(0.911*x);
        if (b<0.29) { h -= 0.517; }
    }
    if (x==0.0 && index.y==6.0) { h -= 0.317; }
    if (x==0.5 && index.y==7.0) { h = 0.811+0.191*uplift; }
    if (z>18.1) { h -= 0.79*(z-18.1); }
    return vec4f(h,0.469+0.027*b,0.113*(a-0.5),0.107*(c-0.5));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

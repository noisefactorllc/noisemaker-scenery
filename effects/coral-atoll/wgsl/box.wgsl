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
@group(0) @binding(1) var rootTex: texture_2d<f32>;
@group(0) @binding(2) var stemTex: texture_2d<f32>;

fn bend(z: f32) -> f32 {
    var p: f32 = z*0.3490658504;
    return 0.303*sin(p)+0.188*cos(2.0*p+1.34)+0.043*sin(5.0*p);
}
fn camera() -> vec3f {
    var z: f32 = 18.0*fract(uniforms.travel);
    return vec3f(bend(z)+(uniforms.drift-0.5)*0.93,1.837+1.13*(uniforms.altitude-0.5),z);
}

// Conservative angular rectangles for each spray and its parent colony.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.y);
    var arm: i32 = i32(pixel.x);
    var eye: vec3f = camera();
    var lohi: vec4f = vec4f(90.0,90.0,-90.0,-90.0);
    var gene: vec4f = textureLoad(rootTex,vec2i(1,i),0);
    for (var j: i32 = 0; j<8; j++) {
        var ix: i32 = 16*arm+2*j;
        var a: vec4f = textureLoad(stemTex,vec2i(ix,i),0);
        var b: vec3f = textureLoad(stemTex,vec2i(ix+1,i),0).xyz;
        var r: vec3f = vec3f(a.w);
        if (gene.z<0.235 && arm>0) {
            r.y *= 0.22;
            a = vec4f(b,a.w);
        }
        var lo: vec3f = min(a.xyz,b)-r-eye;
        var hi: vec3f = max(a.xyz,b)+r-eye;
        var z0: f32 = max(0.001,lo.z);
        var z1: f32 = max(0.001,hi.z);
        lohi = vec4f(min(lohi.xy,min(lo.xy/z0,lo.xy/z1)),max(lohi.zw,max(hi.xy/z0,hi.xy/z1)));
        if (gene.z<0.394 && arm>0) { break; }
    }
    return lohi;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

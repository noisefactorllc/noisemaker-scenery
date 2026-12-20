// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    surge: f32,
    altitude: f32,
    sunrays: f32,
    kelpGlow: f32,
    clarity: f32,
    school: f32,
    plankton: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hash21(p: vec2f) -> f32 {
    var b: vec3f = fract(vec3f(p.xyx)*0.1031);
    b += vec3f(dot(b,b.yzx+vec3f(33.33)));
    return fract((b.x+b.y)*b.z);
}
// The draw below tabulates the two banks of stipes and the school.
// Reuse the same coordinates, yaw and size for every ray this frame.
fn draw(pixel: vec2f) -> vec4f {
    var i: f32 = floor(pixel.x);
    var line: f32 = floor(pixel.y);
    if (line<1.0) {
        var h1: f32 = hash21(vec2f(i*5.7+1.3,19.1));
        var h2: f32 = hash21(vec2f(i*9.3+4.7,31.7));
        var h3: f32 = hash21(vec2f(i*13.1+8.2,47.3));
        var t: f32 = 6.28318530718*fract(uniforms.time);
        var x: f32 = (h2-0.5)*7.8+1.55*sin(t+i*0.34);
        var y: f32 = 2.51+0.64*sin(x*0.45+0.4)+(h3-0.5)*1.65+0.32*cos(t+h2*6.28318530718);
        return vec4f(x,y,5.4+7.7*h1,0.116+0.099*h3);
    }
    var row: f32 = floor(i*0.25);
    var fc: f32 = 2.0*fract(0.5*i);
    var side: f32 = step(0.5,fract(0.25*i))*2.0-1.0;
    var a: f32 = hash21(vec2f(row*7.3+fc*3.1,side*19.0+5.0));
    var b: f32 = hash21(vec2f(row*11.7+fc*5.9,side*29.0+13.0));
    var c: f32 = hash21(vec2f(row*17.1+fc*9.3,side*37.0+7.0));
    var d: f32 = hash21(vec2f(row*23.3+fc*11.7,side*41.0+17.0));
    if (line<2.0) { return vec4f(a,b,c,d); }
    var gap: f32 = 0.28+0.67*step(0.620001,d)-0.5*(1.0-step(0.25,d));
    var yaw: f32 = (c-0.5)*1.25+side*0.24;
    return vec4f(side*(3.15+fc*1.95+gap+0.86*(a-0.5)),(b-0.5)*1.65,sin(yaw),cos(yaw));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

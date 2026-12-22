// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    twist: f32,
    lightning: f32,
    sunbreak: f32,
    wind: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var hillsTex: texture_2d<f32>;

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

fn sq(a: f32) -> f32 { return a*a; }

fn fieldData(p: vec2f) -> vec3f {
    var coord: vec2f = p/vec2f(0.25,0.19)+vec2f(255.5,10.5);
    var k: vec2i = clamp(vec2i(floor(coord)),vec2i(0),vec2i(510,382));
    var w: vec2f = fract(coord);
    var a: vec3f = textureLoad(hillsTex,k,0).xyz;
    var b: vec3f = textureLoad(hillsTex,k+vec2i(1,0),0).xyz;
    var c: vec3f = textureLoad(hillsTex,k+vec2i(0,1),0).xyz;
    var d: vec3f = textureLoad(hillsTex,k+vec2i(1),0).xyz;
    return mix(mix(a,b,w.x),mix(c,d,w.x),w.y);
}

// The wheel pair, crop buffers and the eroded clay all follow this meander.
fn lane(p: vec2f) -> f32 {
    var z: f32 = p.y;
    return p.x+0.397*z+0.011+0.187*z*smoothstep(3.91,9.37,z)-0.21*z*smoothstep(9.1,14.57,z)+0.057*sin(z*1.357);
}
fn rut(p: vec2f) -> f32 {
    return abs(abs(lane(p))-0.441);
}

fn keyLight(p: vec2f, t: f32) -> f32 {
    var ray: f32 = 0.33*p.x-0.78*p.y+0.88*sin(0.531*p.y+0.227*p.x)+0.51*sin(t*2.0);
    var v: f32 = 0.39+0.29*sin(ray+t)+0.41*noise2(p*0.33+vec2f(sin(t),cos(t)));
    var level: f32 = smoothstep(0.49,0.87,v);
    var ridge: f32 = exp(-sq(0.091*(p.x-13.1))-sq(0.37*(p.y-19.2)));
    return (0.331+0.731*max(level,ridge))*(0.273+0.974*uniforms.sunbreak);
}
fn depthRow(row: f32) -> f32 {
    return 1.06+row*0.144+0.083*hashCell(vec2f(row,19.0))+0.00083*row*row;
}
fn originX(id: vec2f) -> f32 {
    return (id.x-63.5+0.79*(hashCell(id)-0.5))*0.3125;
}
// Pin each tuft to the relief once. The wind front reaches its ears later than its roots.
fn draw(pixel: vec2f) -> vec4f {
    var id: vec2f = floor(pixel);
    var z: f32 = depthRow(id.y);
    var x: f32 = originX(id);
    var p: vec2f = vec2f(x,z);
    var d: f32 = rut(p);
    var rank: f32 = smoothstep(0.182,0.422,d+0.031*hashCell(id+vec2f(0.0,173.0)));
    var t: f32 = fract(uniforms.time)*6.28318531;
    var sun: f32 = keyLight(p,t);
    var wave: f32 = 0.531*sin(2.0*t-2.37*z+0.81*x)+0.319*sin(3.0*t+2.13*x-1.81*z);
    var seed: f32 = hashCell(id+vec2f(7.0,0.0));
    var bend: f32 = (0.209+uniforms.wind*(0.59+0.56*wave)+0.361*(seed-0.5))*(0.52+0.48*smoothstep(0.23,0.761,d));
    var height: f32 = (0.409+0.316*seed)*(0.79+0.21*rank-0.086*wave)*rank;
    var shoulder: f32 = smoothstep(0.61,1.73,abs(lane(p)));
    height *= 1.0-0.621*smoothstep(2.0,7.3,z)*(1.0-shoulder);
    height *= 1.0-0.646*smoothstep(4.7,12.0,z);
    return vec4f(fieldData(p).x-0.035,height,bend,sun);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

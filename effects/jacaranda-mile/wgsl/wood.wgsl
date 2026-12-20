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
    var a: f32 = 6.28318530718*fract(z/40.0);
    return 0.91*sin(a-0.17)+0.481*cos(a*2.0+1.271);
}
fn camera() -> vec3f {
    var z: f32 = 40.0*fract(uniforms.travel);
    return vec3f(street(z)+1.351*(uniforms.approach-0.5),1.091+1.071*uniforms.altitude+0.039*sin(4.0*season()),z);
}

fn trunk(k: f32, id: f32, signX: f32) -> vec3f {
    var u: f32 = k/4.0;
    var x: f32 = 0.281*sin(k*1.319+id*1.1)*u-signX*0.37*u;
    var y: f32 = 2.931+0.719*hashCell(vec2f(id,171.0));
    return vec3f(x,y*u-0.117,u*0.471*sin(id*31.0+k*0.571));
}
fn bough(k: f32, id: f32, side: f32, v: f32) -> vec3f {
    var seed: f32 = id*7.3+k*1.89;
    var pitch: f32 = 0.171+0.319*hashCell(vec2f(k,id+21.0));
    var start: vec3f = trunk(3.0+step(1.5,k),id,side);
    var dir: vec3f = vec3f(0.0);
    if (k < 0.5) { dir = vec3f(-side*4.31,1.973,0.911); }
    else if (k < 1.5) { dir = vec3f(-side*2.787,2.141,-3.91); }
    else if (k < 2.5) { dir = vec3f(-side*2.819,3.231,3.761); }
    else if (k < 3.5) { dir = vec3f(side*1.671,3.31,-2.711); }
    else { dir = vec3f(side*1.91,3.571,2.911); }
    var curl: vec3f = vec3f(0.219*cos(seed+v*13.7),pitch*sin(v*4.37)+0.19*sin(seed)*sin(v*6.28),0.211*sin(3.01*seed+v*9.11));
    curl += vec3f(1.27*sin(seed*3.31),0.93*sin(seed),0.719*cos(seed))*v;
    return start+v*dir+curl*smoothstep(0.0,0.23,v);
}
fn twig(k: f32, j: f32, id: f32, side: f32, u: f32) -> vec3f {
    var r: f32 = hashCell(vec2f(id+3.0*j,11.0+k));
    var az: f32 = 2.3971*j+1.91*k+id*3.11;
    var v: f32 = 0.25+floor(0.5*j)*0.25;
    var start: vec3f = bough(k,id,side,v);
    var dir: vec3f = vec3f(cos(az),0.31+0.711*r,sin(az))*(0.91+1.311*r);
    var wind: f32 = uniforms.breeze*sin(2.0*season()+id*3.17+1.391*k);
    return start+dir*u+vec3f(0.141*wind,0.051*cos(az+season()),0.041*wind)*u*u;
}
// Grow the same hierarchy on each side of the seam. Segment endpoints
// are stored relative to the eye to preserve precision at the nearest tree.
fn draw(pixel: vec2f) -> vec4f {
    var tree: i32 = i32(pixel.y)/2;
    var order: i32 = tree%8;
    var id: f32 = f32(order);
    var side: f32 = 2.0*f32(order%2)-1.0;
    var z: f32 = 6.811+10.0*f32(order/2)+side*0.431+1.317*(hashCell(vec2f(id,11.0))-0.5);
    var x: f32 = street(z)+side*(4.811+0.31*hashCell(vec2f(id,3.0)));
    var eye: vec3f = camera();
    var dz: f32 = 40.0*fract((z-eye.z+8.0)/40.0)-8.0+40.0*f32(tree/8);
    var root: vec3f = vec3f(x-eye.x,-eye.y,dz);
    var index: i32 = i32(pixel.x);
    var end: f32 = f32(i32(pixel.y)%2);
    var p: vec3f = vec3f(0.0);
    var size: f32 = 0.0;
    if (index < 4) {
        var k: f32 = f32(index)+end;
        p = trunk(k,id,side);
        size = 0.517-0.067*k+0.273*bell(k*1.57);
    } else if (index < 24) {
        var k: f32 = f32((index-4)/4);
        var v: f32 = (f32(index%4)+end)*0.25;
        p = bough(k,id,side,v);
        size = 0.241-0.201*v+0.037*hashCell(vec2f(id,k+3.0));
    } else if (index < 64) {
        var k: f32 = f32((index-24)/8);
        var j: f32 = f32(index%8);
        p = twig(k,j,id,side,end);
        size = 0.073-0.051*end;
        if (end > 0.5) { size = 0.79+0.531*hashCell(vec2f(j+id*17.31,k+7.0)); }
    } else {
        var k: f32 = f32((index-64)%5);
        var j: f32 = 2.0*floor(f32(index-64)/5.0);
        var dir: vec3f = vec3f(sin(17.71*k+j),0.391,cos(id*7.19+j));
        p = twig(k,j,id,side,0.61)+dir*(0.971*end);
        size = 0.039;
        if (end > 0.5) { size = 0.611+0.371*hashCell(vec2f(id,f32(index))); }
    }
    return vec4f(root+p,size);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

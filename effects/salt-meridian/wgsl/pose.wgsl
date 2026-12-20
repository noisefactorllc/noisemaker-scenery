// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fan: f32,
    sunrise: f32,
    luster: f32,
    chop: f32,
    salinity: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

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

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

// Store the local frame and the surface key once per solid.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var g: f32 = floor(pixel.y/12.0);
    var j: f32 = floor(pixel.y)-g*12.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    // Selenite twins rise from a common foot, then fan away from the vein.
    var row: f32 = floor(g*0.5);
    var scale: f32 = 1.0+row*0.132;
    var z: f32 = 7.2+row*(4.7+0.26*row)+2.65*seed;
    var x: f32 = side*(3.91+z*0.34*seed+0.65*sin(g*1.71));
    if (g == 3.0) { x = -4.9; }
    if (g == 1.0) { x = -3.9; z = 5.91; }
    if (g == 6.0) { x = 6.1; }
    if (row > 2.0) { x = side*max(abs(x),z*(0.15+0.09*seed)+3.7)+0.052*z; }
    var radius: f32 = 0.19+0.56*seed;
    var height: f32 = (2.63+6.7*hashCell(vec2f(g,91.0)))*scale;
    var spread: f32 = j/11.0;
    var lean: f32 = (0.23+uniforms.fan*0.89)*(a-0.53)*spread*2.8;
    var angle: f32 = seed*6.28+j*2.4;
    var width: f32 = radius*scale*(1.14-0.9*spread)*(0.71+a*0.39);
    var lengthY: f32 = height*(1.0-spread*0.8)*(0.68+b*0.38);
    var foot: vec3f = vec3f(x+cos(angle)*spread*scale*2.1,-width-0.3,z+sin(angle)*spread*scale*2.8);
    var direction: vec3f = vec3f(-side*0.094+lean+0.71*(seed-0.5),1.0,0.53*(c-0.5));
    var reach: f32 = max(0.0,(abs(foot.x-0.052*z)-0.073*z-width*1.4)/lengthY);
    direction.x = side*max(direction.x*side,-reach);
    var extent: vec3f = vec3f(width,lengthY*0.5,width*(0.37+c*0.42));
    var center: vec3f = foot+normalize(direction)*extent.y;
    var yaw: f32 = angle+0.34*sin(t+seed*7.0)*uniforms.fan;

    var axis: vec3f = normalize(direction);
    var right: vec3f = normalize(cross(axis,vec3f(sin(yaw),0.0,cos(yaw))));
    var front: vec3f = cross(right,axis);
    if (pixel.x < 1.0) { return vec4f(center,key); }
    if (pixel.x < 2.0) { return vec4f(right,extent.x); }
    if (pixel.x < 3.0) { return vec4f(axis,extent.y); }
    return vec4f(front,extent.z);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

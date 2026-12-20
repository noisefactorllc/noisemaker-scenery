// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    flight: f32,
    wingbeat: f32,
    silkTint: f32,
    lanterns: f32,
    mist: f32,
    ripples: f32,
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

fn bank(p: vec2f) -> f32 {
    var x: f32 = abs(p.x+0.071*sin(2.11*p.y+0.029*p.x));
    var coast: f32 = x-0.627-0.087*sin(p.y*1.761)+0.074*cos(p.y*4.81);
    var h: f32 = 0.537*coast+0.163*max(0.0,x-1.311);
    var rocks: f32 = noise2(p*vec2f(3.367,2.714))+0.43*noise2(p*11.91);
    return h+0.306*(rocks-0.697)+0.041*cos(5.81*x+2.311*p.y);
}

fn fiddle(seed: f32, u: f32, t: f32) -> vec3f {
    var q: vec2f = vec2f(0.091*u,0.681*u);
    if (u > 0.481) {
        var v: f32 = (u-0.481)/0.519;
        var theta: f32 = 9.611*v;
        var r: f32 = 0.119*exp(-1.971*v);
        q = vec2f(0.162+0.01*v-r*cos(theta),0.328+r*sin(theta));
    }
    var motion: f32 = 0.021*u*sin(3.0*t+seed*4.73);
    var size: f32 = 0.791+0.231*cos(1.67*seed);
    var x: f32 = -1.047+seed*0.131;
    var z: f32 = 1.231+0.116*seed;
    var h: f32 = bank(vec2f(x,z));
    return vec3f(x+size*q.x+motion,h-0.036+q.y*size,z-0.041*u+motion);
}

// Low branches overhang the water. Long veins converge at the tips of the leaves.
fn overhang(k: f32, u: f32, t: f32) -> vec3f {
    var s: f32 = 2.0*k-1.0;
    var x: f32 = s*(1.791-1.04*u+0.13*sin(u*4.711));
    var y: f32 = 1.861-0.391*u+0.041*cos(7.81*u)+0.031*u*sin(t*2.0+k*1.41);
    var z: f32 = 1.191+1.91*k+u*0.471;
    if (k > 0.5) { y += 1.313; x *= 2.114; }
    return vec3f(x,y,z);
}
fn draw(pixel: vec2f) -> vec4f {
    var i: f32 = floor(pixel.y);
    var t: f32 = 6.28318531*fract(uniforms.time);
    if (i >= 384.0) {
        var j: f32 = i-384.0;
        var k: f32 = floor(j/48.0);
        var u: f32 = fract(j/48.0)*48.0;
        if (u < 12.0) {
            if (pixel.x < 1.0) { return vec4f(overhang(k,u/12.0,t),0.023-0.001*u); }
            return vec4f(overhang(k,(u+1.0)/12.0,t),-1.0);
        }
        var a: f32 = hashCell(vec2f(i,46.0));
        var b: f32 = hashCell(vec2f(i,23.0));
        var v: f32 = (u-12.0+0.951*a)/36.0;
        var root: vec3f = overhang(k,v,t);
        var theta: f32 = 2.431*i+0.173*sin(t*2.0+3.14159*v);
        var size: f32 = (0.231+0.36*b)*(1.0+0.471*k);
        var tip: vec3f = root+size*normalize(vec3f(0.791*cos(theta),-0.441-0.83*b,sin(theta)));
        if (pixel.x < 1.0) { return vec4f(root,size*(0.19+0.111*a)); }
        return vec4f(tip,a);
    }
    if (i >= 192.0 && i < 288.0) {
        var k: f32 = floor((i-192.0)/48.0);
        var u: f32 = fract(i/48.0);
        var foot: vec3f = fiddle(k,u,t);
        var end: vec3f = fiddle(k,u+1.0/48.0,t);
        if (pixel.x < 1.0) { return vec4f(foot,0.0191-0.009*u); }
        return vec4f(end,0.33+0.31*k);
    }
    if (i >= 288.0) {
        var a: f32 = hashCell(vec2f(i,57.0));
        var b: f32 = hashCell(vec2f(i,31.0));
        var c: f32 = hashCell(vec2f(i,171.0));
        var side: f32 = -1.0;
        if (i > 355.5) { side = 1.0; }
        var x: f32 = side*(0.621+0.469*a);
        var z: f32 = 0.81+1.39*b;
        var h: f32 = bank(vec2f(x,z));
        var foot: vec3f = vec3f(x,h-0.041,z);
        var tip: vec3f = vec3f(x+0.067*cos(i*3.7)+0.016*sin(2.0*t+11.0*b),h+0.033+0.146*c,z+0.039*a);
        if (pixel.x < 1.0) { return vec4f(foot,0.0031+0.012*sq(a)); }
        return vec4f(tip,b);
    }
    var group: f32 = floor(i/8.0);
    var order: f32 = i-8.0*group;
    var k: f32 = floor(group*0.5);
    var side: f32 = 1.0-4.0*fract(0.5*group);
    var a: f32 = hashCell(vec2f(i,73.0));
    var b: f32 = hashCell(vec2f(i,9.0));
    var c: f32 = hashCell(vec2f(i,11.0));
    var id: f32 = hashCell(vec2f(group,319.0));
    var z: f32 = 1.54+1.461*k+0.179*k*k+(b-0.51)*(1.311+0.12*k);
    var x: f32 = side*(0.741+id*0.491+0.611*a+0.061*k);
    var h: f32 = (0.143+0.247*b)*(0.891+0.49*c);
    var r: f32 = (0.036+0.059*c)*(0.891+0.61*b);
    if (k == 0.0 && side < 0.0) { z += 1.046; x -= 0.173; }
    if (group == 0.0) {
        z = 1.103+0.871*c;
        x = 1.019+0.651*b;
        if (order == 0.0) { x = 1.311; z = 1.721; r = 0.207; h = 0.564; }
        if (order == 1.0) { x = 1.239; z = 1.939; r = 0.166; h = 0.431; }
        if (order == 2.0) { x = 1.131; z = 1.771; r = 0.103; h = 0.291; }
    }
    var y: f32 = bank(vec2f(x,z));
    var base: vec3f = vec3f(x,y-0.249,z);
    var cap: vec3f = vec3f(x-side*h*(0.111+0.37*a),y+h,z+h*0.27*(c-0.31));
    if (pixel.x < 1.0) { return vec4f(base,r); }
    return vec4f(cap,c);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

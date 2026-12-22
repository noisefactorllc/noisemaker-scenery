// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    foliage: f32,
    daylight: f32,
    steam: f32,
    ripple: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sq(a: f32) -> f32 { return a*a; }

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn bole(u: f32) -> vec3f {
    var a: f32 = u*6.91;
    return vec3f(2.87-3.211*sq(u)+0.231*sin(a),-0.31+6.61*u+0.29*sin(a*1.71),9.671-1.913*u+0.39*cos(a*0.87));
}
fn branch(k: i32, t: f32, u: f32) -> vec4f {
    var id: f32 = f32(k/8);
    var a: f32 = hashCell(vec2f(id,1.13));
    var b: f32 = hashCell(vec2f(id,3.31));
    var r: f32 = 0.079+0.543*(1.0-u);
    var p: vec3f = bole(u);
    if (id>0.0) {
        var phi: f32 = 2.399*id+0.711;
        var start: f32 = 0.37+0.521*b;
        if (id<5.0) { start = 0.071; }
        var root: vec3f = bole(start);
        var depth: f32 = (1.77+2.13*a)*u;
        var dir: vec2f = vec2f(sin(phi),cos(phi));
        var d: vec2f = depth*dir+vec2f(dir.y,-dir.x)*(sin(9.71*u+id)-sin(id))*0.171;
        var y: f32 = 1.91*sq(u)+0.219*sin(13.19*u+id)*u;
        if (id<5.0) { y = -0.437*u+0.13*sin(4.71*u); d *= 0.51; }
        if (id==9.0) { d = vec2f(-2.711*u,-1.691*u); y = 0.27*sin(u*7.0)+1.411*u; }
        p = root+vec3f(d.x,y,d.y);
        r = 0.023+(0.127+0.161*a)*sq(1.0-u);
    }
    if (id>=20.0) {
        var z: f32 = 1.611+3.71*floor((id-20.0)*0.31);
        var x: f32 = 5.911*(a-0.5);
        var roof: f32 = 3.551+3.281*sqrt(max(0.0,1.0-sq(x/3.281)));
        var len: f32 = 1.73+3.319*b;
        var sway: f32 = 0.11*sin(t+id+u*1.17)*u+0.013*sin(9.71*u);
        p = vec3f(x+sway,roof+0.071-u*len,z+0.051*sin(5.0*u+id)*u);
        r = (0.051+0.067*b)*(1.07-0.71*u);
    }
    return vec4f(p,r);
}
// Arched rachis. Each rosette unfurls independently in a patch of wall or masonry.
fn draw(pixel: vec2f) -> vec4f {
    var k: i32 = i32(pixel.x);
    var id: f32 = floor(pixel.y/2.0);
    if (id>=12.0) {
        var index: i32 = i32(id-12.0)*80+k;
        return branch(index,season(),(f32(k%8)+floor(pixel.y-2.0*id))*0.125);
    }
    var j: f32 = id*80.0+f32(k);
    var g: f32 = floor(j/10.0);
    var h: f32 = floor(g*0.5);
    var side: f32 = f32(i32(g)%2)*2.0-1.0;
    var s: f32 = hashCell(vec2f(g,39.0));
    var v: f32 = hashCell(vec2f(g,31.0));
    var a: f32 = hashCell(vec2f(j,41.0));
    var b: f32 = hashCell(vec2f(j,91.0));
    var c: f32 = hashCell(vec2f(j,51.0));
    var u: f32 = hashCell(vec2f(g,61.0));
    var t: f32 = season();
    var z: f32 = 0.84+h*0.459+0.37*s;
    var y: f32 = 0.211;
    var x: f32 = 2.937;
    var extent: f32 = 0.253+0.221*u;
    if (v>0.37) { y = 0.937; x = 3.011; }
    if (i32(h)%5==1) { extent *= 1.91; }
    if (i32(h)%7==4) { y = 3.41; x = 3.169; }
    if (h==3.0 && side<0.0) { y = 0.93; x = 3.091; z = 3.17; extent = 0.54; }
    var az: f32 = 2.399*j+0.071*sin(t+g*1.31);
    var len: f32 = extent*(0.67+0.491*a)*(0.81+0.37*uniforms.foliage);
    var base: vec3f = vec3f(side*x,y-0.031,z);
    if (side<0.0 && h<3.0) {
        base = vec3f(-3.017,0.197+0.131*h,0.781+0.417*h);
        len *= 0.939;
    }
    if (side<0.0 && h==3.0) {
        base = vec3f(-3.031,0.919,2.811);
        len = 0.411+0.63*a;
        if (j<64.0) { az = 0.057+0.379*(j-60.0)+0.071*cos(t); len += 0.119; }
    }
    if (h>=40.0) {
        var u0: f32 = 0.219+0.571*s;
        var v0: f32 = floor(u0*8.0)*0.125;
        base = mix(bole(v0),bole(v0+0.125),fract(8.0*u0));
        len = (0.371+0.71*a)*(0.731+0.37*uniforms.foliage);
    }
    if (h>=36.0 && h<40.0) {
        base = vec3f(2.931*side,0.171,0.49+0.57*(h-36.0));
        len = 0.17+0.33*a;
    }
    if (pixel.y-2.0*id<1.0) { return vec4f(base,len); }
    var rise: f32 = 1.071+1.679*b+0.17*sin(az+2.0*t);
    var droop: f32 = 1.73+0.571*c;
    if (y<0.5) { droop = min(droop,rise+0.271); }
    return vec4f(cos(az),sin(az),rise,droop);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

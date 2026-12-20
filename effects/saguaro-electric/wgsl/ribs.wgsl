// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunset: f32,
    lightning: f32,
    rain: f32,
    spines: f32,
    wind: f32,
    blossoms: f32,
    petals: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;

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

fn silt(p: vec2f) -> vec4f {
    var g: vec2f = vec2f(319.5+p.x/(0.01572+0.0042*p.y),log(0.5*(p.y+3.5))/0.005936-0.5);
    g = clamp(g,vec2f(0.0),vec2f(638.99,638.99));
    var a: vec2i = vec2i(floor(g));
    var f: vec2f = fract(g);
    var lo: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

// Join the column and its upturned arms with overlapping capsules.
// Store the local arc length so the ribs wrap around the elbow.
fn elbow(f: f32, branch: vec3f, side: vec3f, up: vec3f, len: f32, rise: f32) -> vec3f {
    var a: f32 = 1.5707963*min(1.0,f);
    return branch+side*len*sin(a)+up*(0.713*len*(1.0-cos(a))+rise*max(0.0,f-1.0));
}
fn draw(pixel: vec2f) -> vec4f {
    var n: i32 = i32(floor(pixel.y));
    var group: i32 = n/16;
    var j: i32 = n%16;
    var g: f32 = f32(group);
    var r: f32 = hashCell(vec2f(g,8.0));
    var s: f32 = hashCell(vec2f(g,9.0));
    var c: f32 = hashCell(vec2f(g,21.0));
    var signX: f32 = 1.0-4.0*fract(g*0.5);
    var z: f32 = 15.41+48.0*s;
    var x: f32 = signX*(0.081+0.94*r)*z;
    var height: f32 = 1.033+3.11*c;
    var thick: f32 = (0.031+0.022*r)*height;
    if (group == 0) { x = -4.041; z = 5.53; height = 5.785; thick = 0.311; }
    if (group == 1) { x = 5.51; z = 7.32; height = 4.099; thick = 0.219; }
    if (group == 2) { x = -5.676; z = 12.331; height = 4.106; thick = 0.193; }
    if (group > 2 && z < 14.0 && abs(x) < 2.68) { x += 4.0*signX; }
    var y: f32 = silt(vec2f(x,z)).x-0.127;
    var root: vec3f = vec3f(x,y,z);
    var up: vec3f = normalize(vec3f((s-0.5)*0.139,1.0,(r-0.5)*0.095));
    var a: vec3f = root;
    var b: vec3f = a+height*up;
    var radius: f32 = thick;
    var lengthA: f32 = 0.0;
    if (j > 0) {
        var k: f32 = f32((j-1)/5);
        var slot: f32 = f32((j-1)%5);
        var id: f32 = hashCell(vec2f(g,k+35.0));
        var f: f32 = hashCell(vec2f(g,k+58.0));
        var theta: f32 = 0.313+2.553*k+2.17*s+0.33*id;
        if (group == 0) { theta = 2.922*k-0.163; }
        if (group == 1) { theta = 3.14159*k+0.328; }
        if (group == 2) { theta = 2.767*k-0.431; }
        if (k == 2.0 && group < 3) { theta = -1.192; }
        var level: f32 = 0.238+0.337*f;
        if (group == 0) { level = 0.412+0.109*k; }
        if (group == 1) { level = 0.267+0.096*k; }
        var joint: vec3f = root+height*level*up;
        var side: vec3f = vec3f(cos(theta),0.0,sin(theta));
        var span: f32 = height*(0.128+0.122*id);
        var rise: f32 = height*(1.046-level)*(0.106+0.474*hashCell(vec2f(g,k+19.0)));
        var start: f32 = slot*0.25;
        var end: f32 = (slot+1.0)*0.25;
        if (slot == 4.0) { end = 2.0; }
        a = elbow(start,joint,side,up,span,rise);
        b = elbow(end,joint,side,up,span,rise);
        radius *= 0.631+0.128*f;
        lengthA = 1.331*start*span;
    }
    if (pixel.x < 1.0) { return vec4f(a,radius); }
    return vec4f(b,lengthA);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

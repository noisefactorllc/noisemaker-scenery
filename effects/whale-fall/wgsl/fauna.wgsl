// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    erosion: f32,
    vents: f32,
    current: f32,
    plumes: f32,
    sunlight: f32,
    focus: f32,
    snow: f32,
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

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    var z: f32 = 3.091*uniforms.approach-0.49;
    var x: f32 = 0.964*(uniforms.travel-0.29)+0.137*sin(2.0*t)-0.101*z;
    return vec3f(x,0.931+0.672*uniforms.altitude+0.057*sin(3.0*t),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.57,1.45,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.19);
    p = turn(p,0.049*sin(t)-0.021*cos(2.0*t));
    var yz: vec2f = turn(vec2f(p.y,0.938-0.194*tall),0.118+0.058*uniforms.altitude-0.051*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.011+0.103*uniforms.approach-0.069*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn seabed(p: vec2f) -> vec4f {
    var g: vec2f = vec2f(383.5+p.x/(0.0123+0.0041*p.y),log(0.5*(p.y+3.1))/0.00489-0.5);
    g = clamp(g,vec2f(0.0),vec2f(766.99,702.99));
    var a: vec2i = vec2i(floor(g));
    var f: vec2f = fract(g);
    var lo: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn draw(pixel: vec2f) -> vec4f {
    var i: f32 = floor(pixel.y);
    var a: f32 = hashCell(vec2f(i,8.0));
    var b: f32 = hashCell(vec2f(i,99.0));
    var c: f32 = hashCell(vec2f(i,75.0));
    var t: f32 = tau();
    var side: f32 = 4.0*fract(i*0.5)-1.0;
    if (i < 192.0) {
        var z: f32 = 2.471+sq(a)*15.41;
        var x: f32 = side*(1.381+0.43*b+0.61*c+0.1*z);
        if (side < 0.0) { x = x-0.31*z+0.631; }
        if (i < 18.0) { z = 1.39+1.62*b; x = side*(1.129+0.689*c+0.059*z); }
        if (i == 0.0) { z = 1.73; x = -0.967; }
        if (i == 2.0) { z = 1.481; x = -1.357; }
        if (i == 4.0) { z = 1.84; x = -1.539; }
        if (i == 6.0) { z = 2.31; x = -1.832; }
        if (i > 34.0) { z += 1.31; }
        if (side > 0.0 && z < 5.041) { x += 0.947; }
        var root: vec3f = vec3f(x,seabed(vec2f(x,z)).x-0.046,z);
        var r: f32 = 0.083+0.063*c;
        var h: f32 = 0.097+0.247*b+0.171*a;
        if (i < 7.0) { h = 0.354+0.227*a; r = 0.161; }
        var tip: vec3f = root+vec3f(0.226*(c-0.5)-0.229*side+uniforms.current*0.11*sin(2.0*t+x+z),h,0.11*sin(41.17*b));
        if (pixel.x < 1.0) { return vec4f(root,0.238*r); }
        return vec4f(tip,r);
    }
    if (i < 480.0) {
        var r: f32 = 0.414+2.454*sq(a);
        var phase: f32 = 86.017*b+2.91*a;
        var angle: f32 = phase+t+0.227*sin(phase+2.0*t);
        var y: f32 = 4.171+0.501*r*sin(angle)+0.229*(c-0.5);
        var x: f32 = 5.631+r*cos(angle);
        var z: f32 = 12.283+0.361*r*sin(angle)+0.573*(b-0.5);
        var axis: vec3f = normalize(vec3f(-sin(angle),0.597*cos(angle),0.361*cos(angle)));
        var size: f32 = 0.073+0.138*c;
        var center: vec3f = vec3f(x,y,z);
        if (pixel.x < 1.0) { return vec4f(center-axis*size,size); }
        return vec4f(center+axis*size,size);
    }
    var j: f32 = floor((i-480.0)/6.0);
    var z: f32 = 9.71+2.67*j;
    var group: f32 = 4.0*fract(0.5*j)-1.0;
    var x: f32 = group*(5.071+z*0.163+1.973*hashCell(vec2f(j,16.0)));
    x += 2.13*(c-0.5);
    if (j == 0.0) { x = -6.517+1.14*(a-0.5); }
    if (j == 1.0) { x = 9.731+0.714*(a-0.5); }
    var h: f32 = (0.91+4.41*b)*uniforms.vents;
    if (fract((i-480.0)/6.0) < 0.01) { h = (2.64+2.316*c)*uniforms.vents; }
    var start: vec3f = vec3f(x,-1.51,z+2.41*(a-0.5));
    var end: vec3f = start+vec3f(0.417*(b-0.5),1.511+h,0.0);
    if (pixel.x < 1.0) { return vec4f(start,0.211+0.613*a); }
    return vec4f(end,0.117+0.17*c);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

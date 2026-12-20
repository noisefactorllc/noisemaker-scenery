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

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn flash() -> f32 {
    var t: f32 = tau();
    var a: f32 = pow(sat(0.5+0.5*cos(t)),41.0);
    var b: f32 = pow(sat(0.5+0.5*cos(t-2.74)),74.0);
    var c: f32 = pow(sat(0.5+0.5*cos(t-4.22)),35.0);
    return (a+0.83*b+0.51*c)*uniforms.lightning;
}
fn camera() -> vec3f {
    var t: f32 = tau();
    var x: f32 = 1.61*(uniforms.travel-0.5)+0.067*sin(2.0*t);
    var z: f32 = 1.88*(uniforms.approach-0.5)+0.118*cos(3.0*t);
    return vec3f(x,0.653+1.52*uniforms.altitude+0.027*sin(3.0*t),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var up: f32 = 1.0-smoothstep(0.56,1.43,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.23);
    p = turn(p,0.019*sin(2.0*t)-0.016*sin(t));
    var yz: vec2f = turn(vec2f(p.y,0.971-0.289*up),0.032+0.088*uniforms.altitude-0.014*cos(3.0*t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.19*(uniforms.travel-0.5)-0.026*sin(t)-0.102*up);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.263,0.052+0.061*uniforms.sunset,1.0)); }
fn forkX() -> f32 { return 0.335+0.077*sin(tau())+0.116*(cos(tau())-1.0); }

fn silt(p: vec2f) -> vec4f {
    var g: vec2f = vec2f(319.5+p.x/(0.01572+0.0042*p.y),log(0.5*(p.y+3.5))/0.005936-0.5);
    g = clamp(g,vec2f(0.0),vec2f(638.99,638.99));
    var a: vec2i = vec2i(floor(g));
    var f: vec2f = fract(g);
    var lo: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = tau();
    var i: f32 = floor(pixel.y);
    var a: f32 = hashCell(vec2f(i,9.0));
    var b: f32 = hashCell(vec2f(i,17.0));
    var c: f32 = hashCell(vec2f(i,32.0));
    var s: f32 = 1.0-4.0*fract(0.5*i);
    var z: f32 = 1.483+5.73*sq(a);
    var x: f32 = s*(0.497+0.635*z*b);
    var r: f32 = 0.03+0.107*sq(c);
    var h: f32 = 0.27+0.258*b;
    if (i >= 138.0) {
        var j: f32 = i-138.0;
        var level: f32 = floor(j/18.0);
        var index: f32 = j-level*18.0;
        var f: f32 = floor(index/6.0);
        var lane: f32 = index-f*6.0;
        var side: f32 = (lane-2.5)/2.5;
        var px: f32 = 3.041;
        var pz: f32 = 4.61;
        if (f > 0.5) { px = -3.811; pz = 7.862; }
        if (f > 1.5) { px = -2.027; pz = 4.26; }
        var bend: f32 = (side*0.68+0.61*(a-0.5))*(1.0+abs(side)*0.11);
        var jr: f32 = hashCell(vec2f(index,55.0));
        var sep: f32 = 0.28+0.095*jr;
        var base: vec2f = vec2f(px+0.417*side,pz+(jr-0.5)*0.556);
        var foot: vec3f = vec3f(base.x,silt(base).x-0.071,base.y);
        var center: vec3f = foot+vec3f(side*0.227,sep*(1.0-0.34*abs(side)),(jr-0.5)*0.19)*(level+0.601);
        var axis: vec3f = normalize(vec3f(bend,0.97,0.269*(b-0.5)));
        if (pixel.x < 1.0) { return vec4f(center,0.192+0.075*c); }
        if (pixel.x < 2.0) { return vec4f(axis,level); }
        return vec4f(center,b);
    }
    var purple: bool = i >= 108.0;
    if (purple) { r *= 0.513; h += 0.217; }
    if (i == 0.0) { x = -0.486; z = 1.013; r = 0.237; h = 0.319; }
    if (i == 1.0) { x = -0.929; z = 1.442; r = 0.19; h = 0.441; }
    if (i == 2.0) { x = 1.315; z = 2.33; r = 0.091; h = 0.349; }
    if (i == 108.0) { x = -0.859; z = 1.812; r = 0.101; h = 0.927; }
    if (i == 109.0) { x = -0.141; z = 2.321; r = 0.11; h = 0.617; }
    var root: vec3f = vec3f(x,silt(vec2f(x,z)).x-0.034,z);
    var gust: f32 = uniforms.wind*(0.143*sin(t*2.0+0.78*x+1.65*z)+0.048*cos(t*3.0+5.49*c));
    var axis: vec3f = normalize(vec3f(0.31*(b-0.45)+gust,0.811,-0.383+0.304*a));
    var joint: vec3f = root+vec3f(gust*0.354,0.454*h,0.031*cos(t+4.21*c));
    var tip: vec3f = root+vec3f(gust*h,0.999*h-0.54*gust*gust,0.046*sin(2.0*t+i));
    if (pixel.x < 1.0) { return vec4f(tip,r); }
    if (pixel.x < 2.0) { return vec4f(axis,b); }
    if (pixel.x < 3.0) { return vec4f(joint,c); }
    return vec4f(root,a);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

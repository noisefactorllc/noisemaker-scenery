// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    incline: f32,
    lift: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var feedTex: texture_2d<f32>;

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

fn turnTime() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(a: f32) -> f32 { return exp(-a*a); }
fn sideOf(x: f32) -> f32 { return 2.0*step(0.0,x)-1.0; }
fn reciprocal(x: f32) -> f32 { return sideOf(x)/max(0.00000001,abs(x)); }
fn inverseRay(d: vec3f) -> vec3f {
    return (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.00000001));
}
fn camera() -> vec3f {
    return vec3f(2.717*(uniforms.travel-0.5),2.719+0.93*(uniforms.altitude-0.5),2.19*(uniforms.approach-0.5));
}
fn sun() -> vec3f { return vec3f(-0.213,1.0,0.171); }
fn projectSun(p: vec3f) -> vec2f {
    return (p.xz-p.y*sun().xz-vec2f(0.0,14.31))/12.0;
}
// Parcels rise from the impact zone and follow ballistic arcs.
// Fade at launch and re-entry, so wrapping a path is continuous.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.y);
    var id: f32 = floor(pixel.y);
    var a: f32 = hashCell(vec2f(id,3.0));
    var b: f32 = hashCell(vec2f(id,17.0));
    var c: f32 = hashCell(vec2f(id,29.0));
    var d: f32 = hashCell(vec2f(id,53.0));
    var phase: f32 = hashCell(vec2f(id,91.0));
    var outlet: i32 = 1+i32(step(0.69,b));
    var life: f32 = fract(fract(uniforms.time)*(7.0+floor(9.0*c))+phase);
    var t: f32 = turnTime();
    var angle: f32 = 6.2831853*a+0.31*cos(t);
    var axis: vec2f = vec2f(cos(angle),sin(angle));
    var source: vec4f = textureLoad(feedTex,vec2i(0,outlet),0);
    var jet: vec4f = textureLoad(feedTex,vec2i(1,outlet),0);
    var impact: vec2f = source.xz+jet.xy*sqrt(source.y-2.09);
    var burst: f32 = 0.71+0.29*cos(5.0*t+f32(outlet));
    var height: f32 = 0.091+(2.11+1.19*burst)*sq(d);
    var run: f32 = 0.11+3.311*sq(d);
    var loc: vec2f = impact+axis*(0.019+run*life);
    var y: f32 = 2.091+4.0*height*life*(1.0-life);
    if (i>=720 && i<1200) {
        var plume: f32 = 0.37+1.17*sq(b);
        loc = vec2f(0.0,14.31)+axis*(1.131+1.419*d+plume*life);
        y = 2.09+4.0*life*(1.0-life)*(0.17+1.71*sq(c));
    }
    if (i>=1200 && i<1600) {
        var feed: i32 = i%15;
        source = textureLoad(feedTex,vec2i(0,feed),0);
        var h: f32 = sq(life)*min(5.11,source.y-2.11);
        loc = source.xz+axis*(0.091+1.93*life*sq(b));
        y = source.y-h;
    }
    if (i>=1600) {
        loc = vec2f(0.0,14.31)+axis*(2.91+2.211*b+0.417*sin(4.0*t+a));
        y = 1.931+7.917*life;
    }
    var p: vec3f = vec3f(loc.x,y,loc.y)-camera();
    var radius: f32 = 0.00671+0.0137*sq(phase)+0.004*sq(d);
    var power: f32 = (0.29+1.41*c)*smoothstep(0.0,0.071,life)*(1.0-smoothstep(0.771,1.0,life));
    if (pixel.x<1.0) { return vec4f(p,radius); }
    return vec4f((p.xy/p.z+vec2f(0.87,0.41))*vec2f(31.0,29.0),power,0.29+0.71*d);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

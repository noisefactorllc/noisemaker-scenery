// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    azure: f32,
    dunes: f32,
    breach: f32,
    lift: f32,
    gilt: f32,
    sunburst: f32,
    spindrift: f32,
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

fn lap() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn wrap(z: f32) -> f32 { return z-64.0*floor(z/64.0); }
fn runZ() -> f32 { return 64.0*fract(uniforms.travel); }
fn cycle(n: f32) -> f32 { return n-5.0*floor(n/5.0); }

fn camera() -> vec3f {
    var t: f32 = lap();
    var sway: f32 = 0.67*sin(2.0*t)+0.12*sin(5.0*t);
    return vec3f(sway+1.358*(uniforms.approach-0.5),1.306+1.06*(uniforms.altitude-0.5)+0.085*sin(3.0*t),0.0);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = lap();
    var up: f32 = 1.0-smoothstep(0.56,1.61,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    p = turn(p,0.041*sin(2.0*t)+0.019*sin(5.0*t));
    var yz: vec2f = turn(vec2f(p.y,0.94-0.321*up+0.033*cos(t)),-0.097-0.046*sin(2.0*t+0.3));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.079*sin(2.0*t)+0.061*(uniforms.approach-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn daylight() -> vec3f {
    return normalize(vec3f(0.817+0.134*sin(lap()),0.553+0.023*cos(lap()),1.0));
}
fn gauss(d: f32) -> f32 { return exp(-d*d); }

// Position the five wheel-thrown rims along a closed route. A moving
// coordinate frame keeps the same vessel visible until it passes behind.
fn kettle(i: f32) -> vec4f {
    var t: f32 = lap();
    var x: f32 = 1.11*sin(i*4.51)+0.47*cos(i*6.78);
    var y: f32 = -0.191-0.41*uniforms.lift*(0.5-0.5*sin(t+i));
    var z: f32 = 6.43+12.8*i+1.456*sin(4.01*i);
    var r: f32 = 4.97+0.724*cos(4.53*i)+0.24*sin(t+i);
    if (i == 0.0) { x = -0.262; r = 5.69; y = 0.081; z = 5.46; }
    if (i == 1.0) { z = 15.18; r = 5.642; x = -0.49; }
    if (i == 2.0) { z = 27.73; y -= 0.486; }
    if (i == 3.0) { r += 0.526; }
    return vec4f(x,y,z,r);
}
fn band(i: f32) -> vec4f {
    var t: f32 = lap();
    var w: f32 = 1.412+0.358*cos(8.5*i);
    var halfZ: f32 = 0.453+0.121*sin(9.27*i);
    var yaw: f32 = 0.308*cos(3.07*i+0.35)+0.076*sin(t+2.91*i);
    var lean: f32 = 0.154*cos(4.41*i)+0.085*uniforms.lift*sin(2.0*t+3.33*i);
    if (i == 1.0) { yaw = 0.493; lean = -0.22; }
    if (i == 2.0) { yaw = -0.054; w *= 0.61; }
    if (i == 3.0) { yaw = -0.328; lean = 0.32; }
    return vec4f(w,halfZ,yaw,lean);
}
fn rupture(i: f32) -> f32 {
    if (i == 1.0) { return 0.139+0.184*sin(lap()+0.2); }
    if (i == 2.0) { return -1.21+0.081*cos(lap()*2.0); }
    return 0.671*cos(3.89*i)-0.182*sin(7.2*i)+0.172*sin(lap()*2.0+2.55*i);
}
fn aperture(i: f32) -> f32 {
    if (i == 3.0) { return 0.431+0.204*uniforms.breach; }
    return 0.097+0.246*uniforms.breach+0.063*sin(3.0*lap()+1.123*i);
}
fn toArc(p: vec3f, frame: vec4f) -> vec3f {
    var a: vec2f = turn(p.xz,frame.z);
    return vec3f(a.x,turn(vec2f(p.y,a.y),frame.w));
}
fn fromArc(p: vec3f, frame: vec4f) -> vec3f {
    var a: vec2f = turn(p.yz,-frame.w);
    return vec3f(turn(vec2f(p.x,a.y),-frame.z),a.x).xzy;
}

fn tileNoise(p: vec2f, count: f32) -> f32 {
    var q: vec2f = vec2f(p.x,p.y*count/64.0);
    var i: vec2f = floor(q);
    var u: vec2f = fract(q);
    u = u*u*(vec2f(3.0)-2.0*u);
    var j: f32 = i.y-count*floor(i.y/count);
    var k: f32 = j+1.0-count*floor((j+1.0)/count);
    return mix(mix(hashCell(vec2f(i.x,j)),hashCell(vec2f(i.x+1.0,j)),u.x),
               mix(hashCell(vec2f(i.x,k)),hashCell(vec2f(i.x+1.0,k)),u.x),u.y);
}

fn ergs(p: vec2f) -> f32 {
    var crosswind: f32 = tileNoise(vec2f(0.146*p.x,p.y),6.0);
    var u: f32 = p.y*0.09817477;
    var bank: f32 = smoothstep(2.21,10.91,abs(p.x)+1.93*crosswind);
    var dune: f32 = 0.5+0.5*sin(0.854*p.x+4.0*u+4.11*crosswind);
    var drift: f32 = tileNoise(vec2f(0.436*p.x,p.y),22.0);
    var h: f32 = 0.213*(drift-0.34)+0.322*(crosswind-0.53);
    h += bank*(0.36+1.23*uniforms.dunes)*(0.145+0.947*sq(dune)+0.692*crosswind);
    h += 0.023*sin(3.561*p.x+12.0*u+4.2*drift);
    return h;
}

fn draw(pixel: vec2f) -> vec4f {
    var z: f32 = pixel.y/14.0;
    var x: f32 = (pixel.x-384.0)/17.0;
    var h: f32 = ergs(vec2f(x,z));
    var drift: f32 = tileNoise(vec2f(x*2.413,z),118.0);
    var crumb: f32 = tileNoise(vec2f(x*7.31,z),375.0);
    h += 0.039*(drift-0.5)+0.012*(crumb-0.5);
    var p: vec3f = vec3f(x,h,z);
    var sun: vec3f = daylight();
    var shade: f32 = 0.0;
    for (var j: i32 = 0; j < 5; j++) {
        var i: f32 = f32(j);
        var arc: vec4f = kettle(i);
        var rz: f32 = wrap(arc.z-z+5.0)-5.0;
        if (rz > 19.0) { continue; }
        var frame: vec4f = band(i);
        var o: vec3f = toArc(vec3f(x-arc.x,h-arc.y,-rz),frame);
        var rd: vec3f = toArc(sun,frame);
        var d: f32 = -o.z/rd.z;
        var q: vec2f = o.xy+rd.xy*d;
        var r: f32 = length(q);
        var pole: vec2f = vec2f(sin(rupture(i)),cos(rupture(i)));
        var cut: f32 = dot(q,pole)-r*cos(aperture(i));
        var rim: f32 = max(r-arc.w,arc.w-frame.x-r);
        var occ: f32 = max(max(cut*3.1,rim),-d);
        var blur: f32 = 0.051+0.017*max(d,0.0);
        var penumbra: f32 = 1.0-smoothstep(-blur,blur,occ);
        shade = max(shade,penumbra);
        var nearRim: f32 = length(toArc(vec3f(x-arc.x,h-arc.y,-rz),frame).xy);
        var base: f32 = max(nearRim-arc.w,arc.w-frame.x-nearRim);
        var border: f32 = length(max(vec2f(base,abs(o.z)-frame.y),vec2f(0.0)));
        shade = max(shade,0.89*gauss(border*3.6));
    }
    return vec4f(h,shade,drift,crumb);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

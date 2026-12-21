// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    surge: f32,
    altitude: f32,
    sunrays: f32,
    kelpGlow: f32,
    clarity: f32,
    school: f32,
    plankton: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var crestTex: texture_2d<f32>;
@group(0) @binding(2) var cellTex: texture_2d<f32>;
@group(0) @binding(3) var coneTex: texture_2d<f32>;

const PI: f32 = 3.14159265359;
const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;
const SURF_Y: f32 = 9.4;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }
fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}
fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2f(1.0, 0.0)), u.x),
        mix(hash21(i + vec2f(0.0, 1.0)), hash21(i + vec2f(1.0, 1.0)), u.x),
        u.y
    );
}

// Seamless integer-periodic Y noise
fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2f(i.x, y0)), hash21(vec2f(i.x + 1.0, y0)), u.x),
        mix(hash21(vec2f(i.x, y1)), hash21(vec2f(i.x + 1.0, y1)), u.x),
        u.y
    );
}

fn phase() -> f32 { return TAU*fract(uniforms.time); }
fn shiftZ() -> f32 { return PERIOD_Z*fract(uniforms.travel); }
fn reefCenterX(z: f32) -> f32 {
    var a: f32 = z*0.2617993878;
    return 0.67*sin(a)-0.391*cos(2.0*a+0.5)+0.11*sin(3.0*a);
}
fn camera() -> vec3f {
    var t: f32 = phase();
    var yaw: f32 = (uniforms.surge-0.5)*0.91+0.139*sin(t);
    var lift: f32 = 2.769+(uniforms.altitude-0.5)*1.13+0.17*cos(t);
    return vec3f(0.761*reefCenterX(shiftZ())+yaw,lift,0.0);
}
fn viewRay(uv: vec2f) -> vec3f {
    var eye: vec3f = camera();
    var t: f32 = phase();
    var q: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.21);
    var a: f32 = 0.041*cos(2.0*t+0.37);
    q = q*cos(a)+vec2f(-q.y,q.x)*sin(a);
    var aim: vec3f = vec3f(reefCenterX(shiftZ()+9.71),3.01+0.17*sin(t),11.71);
    var dir: vec3f = normalize(aim-eye);
    var lateral: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),dir));
    return normalize(dir*0.821+lateral*q.x+cross(dir,lateral)*q.y);
}
// A ray crosses a bilinear patch as a quadratic. Keep the entering
// root even when a ray starts in the opposite half of a saddle.
fn entering(a: f32, b: f32, c: f32) -> f32 {
    var det: f32 = b*b-4.0*a*c;
    if (det<0.0) { return 131.0; }
    var s: f32 = sqrt(det);
    if (b<0.0) { return 2.0*c/max(0.000000001,s-b); }
    if (a< -0.000000001) { return (-b-s)/(2.0*a); }
    return 131.0;
}
fn relief(eye: vec3f, ray: vec3f, start: f32, extent: f32, ocean: bool) -> f32 {
    var extentUV: vec2f = vec2f(336.0,504.0);
    var scale: f32 = 21.0;
    var shift: vec2f = vec2f(167.5,0.5);
    var direction: f32 = 1.0;
    if (ocean) {
        extentUV = vec2f(384.0,576.0);
        scale = 24.0;
        shift = vec2f(0.5);
        direction = -1.0;
    }
    var edges: vec2f = step(vec2f(0.0),ray.xz);
    var velocity: vec2f = scale*ray.xz;
    var inv: vec2f = vec2f(1.0)/max(vec2f(0.0000001),abs(velocity));
    var home: vec2f = eye.xz+vec2f(0.0,shiftZ());
    var d: f32 = start;
    for (var i: i32 = 0; i<1264; i++) {
        if (d>extent) { break; }
        var y: f32 = eye.y+ray.y*d;
        var uv: vec2f = (home+d*ray.xz)*scale+shift;
        var lo: vec2f = mix(ceil(uv)-vec2f(1.0),floor(uv),edges);
        var cell: vec2i = vec2i(lo-extentUV*floor(lo/extentUV));
        var toEdge: vec2f = abs((floor(lo/8.0)+edges)*8.0-uv)*inv;
        var stepD: f32 = min(toEdge.x,toEdge.y);
        var limits: vec2f = textureLoad(coneTex,cell/8,0).xy;
        var margin: f32 = y-limits.x;
        if (ocean) { margin = limits.y-y; }
        if (margin+min(0.0,direction*ray.y)*stepD>0.0) {
            d += stepD+0.0000071;
            continue;
        }
        var f: vec2f = (home-(lo-shift)/scale+d*ray.xz)*scale;
        toEdge = abs(edges-f)*inv;
        stepD = min(toEdge.x,toEdge.y);
        var h: vec4f = vec4f(0.0);
        if (ocean) {
            h = vec4f(SURF_Y)+2.66666667*textureLoad(crestTex,cell,0);
        } else {
            h = textureLoad(cellTex,cell,0);
        }
        var diff: vec2f = h.yz-vec2f(h.x);
        var twist: f32 = h.w-h.z-diff.x;
        var c: f32 = direction*(y-h.x-dot(diff,f)-twist*f.x*f.y);
        if (c<=0.0) { return d; }
        var b: f32 = direction*(ray.y-dot(diff,velocity)-twist*dot(f.yx,velocity));
        var a: f32 = -direction*twist*velocity.x*velocity.y;
        var hit: f32 = entering(a,b,c);
        if (hit>=0.0 && hit<=stepD && d+hit<=extent) { return d+hit; }
        d += stepD+0.0000071;
    }
    return 61.0;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var sea: f32 = 61.0;
    if (ray.y>0.101) {
        sea = relief(eye,ray,(8.59-eye.y)/ray.y,min(54.0,(10.21-eye.y)/ray.y),true);
    }
    var stop: f32 = min(sea,23.9);
    if (ray.y>0.01) { stop = min(stop,(7.11-eye.y)/ray.y); }
    var reef: f32 = relief(eye,ray,0.17,stop,false);
    return vec4f(reef,sea,0.0,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

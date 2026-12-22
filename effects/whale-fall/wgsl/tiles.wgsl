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
@group(0) @binding(1) var faunaTex: texture_2d<f32>;

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn camera() -> vec3f {
    var t: f32 = tau();
    var z: f32 = 3.091*uniforms.approach-0.49;
    var x: f32 = 0.964*(uniforms.travel-0.29)+0.137*sin(2.0*t)-0.101*z;
    return vec3f(x,0.931+0.672*uniforms.altitude+0.057*sin(3.0*t),z);
}
fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}
fn sq(a: f32) -> f32 { return a*a; }
fn spine(z: f32) -> f32 {
    return 3.931*cos(0.143*z+0.271)-2.031;
}
fn trench(z: f32) -> f32 {
    return -0.024*z+0.127*sin(1.237*z);
}
// The quarter ellipse is contained in a chain of chords expanded
// by their sagitta, the blade width and the furthest hit tolerance.
// Project the shear along with the thickness onto each tile plane.
fn archMask(lo: vec2f, hi: vec2f, eye: vec3f) -> f32 {
    var mask: u32 = 0u;
    for (var i: i32 = 0; i < 24; i++) {
        var f: f32 = f32(i);
        var k: f32 = f32(i/2);
        var side: f32 = fract(f*0.5)*4.0-1.0;
        var a: f32 = hashCell(vec2f(f,22.0));
        var b: f32 = hashCell(vec2f(f,32.0));
        var z: f32 = 3.411+3.71*k+0.461*b;
        if (i == 0) { z -= 0.547; }
        if (i == 1) { z += 1.439; }
        var bend: f32 = 0.114*(a-0.5);
        var lean: f32 = 0.269+0.264*b;
        var shrink: f32 = 1.0-0.029*k;
        var r: f32 = 0.274+0.136*a;
        if (i == 0) { r = 0.493; }
        var x: f32 = spine(z)*0.627;
        var shatter: f32 = 0.131+0.626*sq(a);
        if (i == 0) { shatter = 0.113; }
        if (i == 1) { shatter = 0.711; }
        if (i == 2) { shatter = 0.159; }
        if (i == 3) { shatter = 0.318; }
        var shape: vec4f = vec4f(shrink*(3.49+0.671*a),shrink*(3.861+0.416*b),shatter,r*shrink);
        var shear: vec2f = vec2f(bend,lean);
        var origin: vec3f = vec3f(x,trench(z)-0.231,z)-eye;
        var arm: vec2f = vec2f(side*shape.x,shape.y);
        var width: f32 = shape.w*1.39+0.11;
        var span: f32 = 1.117*shape.w+width*(abs(bend)+lean);
        var low: vec2f = vec2f(width)+abs(lo)*span;
        var high: vec2f = vec2f(width)+abs(hi)*span;
        var v: vec2f = vec2f(1.0,0.0);
        var p: vec3f = origin+vec3f(arm.x,0.0,arm.x*bend);
        for (var j: i32 = 0; j < 5; j++) {
            v = 0.9510565163*v+0.3090169944*vec2f(-v.y,v.x);
            var tip: vec2f = arm*v;
            var q: vec3f = origin+vec3f(tip,dot(tip,shear));
            var fromEdge: vec2f = max(p.xy-lo*p.z,q.xy-lo*q.z)+low;
            var toEdge: vec2f = max(hi*p.z-p.xy,hi*q.z-q.xy)+high;
            if (min(min(fromEdge.x,fromEdge.y),min(toEdge.x,toEdge.y)) >= -0.0001) {
                mask = mask | (1u << u32(i));
                break;
            }
            if (v.x < shape.z) { break; }
            p = q;
        }
    }
    return f32(mask);
}

// Conservative local bounds around the centrum, transverse processes
// and dorsal blade in each segment. Keep the original march steps in
// every partly visible tile, even where the plane crosses the eye.
fn spineExtent(lo: vec2f, hi: vec2f, eye: vec3f) -> vec2f {
    var first: f32 = 101.0;
    var last: f32 = -1.0;
    for (var i: i32 = 0; i < 31; i++) {
        var id: f32 = f32(i)-1.0;
        var z: f32 = (id+0.5)*1.138;
        if (z+0.57 < eye.z) { continue; }
        var c: vec3f = vec3f(spine(z),trench(z)+0.037+0.057*cos(z*0.918),z)-eye;
        for (var j: i32 = 0; j < 2; j++) {
            var mid: vec2f = c.xy+vec2f(0.0,0.017);
            var r: vec2f = vec2f(1.451,0.611);
            if (j==1) { mid.y += 0.861; r = vec2f(0.689,0.581); }
            var lower: vec2f = mid-lo*c.z+r+0.57*abs(lo);
            var upper: vec2f = hi*c.z-mid+r+0.57*abs(hi);
            if (min(min(lower.x,lower.y),min(upper.x,upper.y)) >= -0.0001) {
                first = min(first,c.z-0.571);
                last = max(last,c.z+0.571);
            }
        }
    }
    return vec2f(first,last);
}
fn draw(pixel: vec2f) -> vec4f {
    var page: i32 = i32(floor(pixel.x/96.0));
    var lo: vec2f = (floor(pixel)-vec2f(96.0*f32(page)+48.0,40.0))*0.03125;
    var hi: vec2f = lo+vec2f(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    var a: vec2f = sqrt(vec2f(1.0)+lo*lo);
    var b: vec2f = sqrt(vec2f(1.0)+hi*hi);
    var bins: vec4f = vec4f(0.0);
    var eye: vec3f = camera();
    if (page == 6) { return vec4f(archMask(lo,hi,eye),spineExtent(lo,hi,eye),0.0); }
    for (var k: i32 = 0; k < 4; k++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var i: i32 = page*96+k*24+j;
            var root: vec4f = textureLoad(faunaTex,vec2i(0,i),0);
            var r: vec3f = root.xyz-eye;
            var s: vec3f = textureLoad(faunaTex,vec2i(1,i),0).xyz-eye;
            var width: f32 = 1.36*root.w;
            if (i < 192) { width = root.w*9.12; }
            var below: vec2f = max(r.xy-lo*r.z,s.xy-lo*s.z)+a*width;
            var above: vec2f = max(hi*r.z-r.xy,hi*s.z-s.xy)+b*width;
            if (min(min(below.x,below.y),min(above.x,above.y)) >= -0.0001) {
                bits = bits | (1u << u32(j));
            }
        }
        bins[k] = f32(bits);
    }
    return bins;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

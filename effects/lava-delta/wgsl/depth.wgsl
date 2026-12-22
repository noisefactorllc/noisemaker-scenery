// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    surf: f32,
    sheen: f32,
    twilight: f32,
    incandescence: f32,
    steam: f32,
    ejecta: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var pillowTex: texture_2d<f32>;
@group(0) @binding(2) var swellTex: texture_2d<f32>;
@group(0) @binding(3) var crestTex: texture_2d<f32>;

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

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cycle(s: f32) -> f32 { return 24.0*fract(s/24.0+0.5)-12.0; }
fn cp(q: f32) -> f32 { return 6.28318530718*fract(q/24.0); }
fn camera() -> vec3f {
    var t: f32 = wave();
    var coast: f32 = fract(uniforms.travel);
    return vec3f(3.173+2.471*(uniforms.approach-0.5)+0.237*cos(2.0*t),3.321+1.421*uniforms.altitude,24.0*fract(coast+0.6041666667));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var tall: f32 = 1.0-smoothstep(0.61,1.51,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.217*uniforms.resolution.x);
    p = turn(p,0.0071*sin(t*2.0+1.61));
    var yz: vec2f = turn(vec2f(p.y,1.031-0.207*tall),0.217+0.071*tall+0.073*(uniforms.altitude-0.5)+0.019*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.137+0.071*tall+0.271*(uniforms.approach-0.5)+0.071*sin(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn ceilingAt(p: vec2f) -> vec4f {
    var i: i32 = clamp(i32(floor(p.x/0.15))+244,0,531);
    var j: i32 = i32(floor(fract(p.y/24.0)*160.0))%160;
    return textureLoad(crestTex,vec2i(i,j),0);
}

// Walk each crossed cell exactly once. Intersecting a bilinear
// height patch with a ray gives a quadratic, including grazing hits
// whose two endpoints both lie above the surface.
fn patchTrace(eye: vec3f, ray: vec3f, span: f32, oceanLayer: bool) -> f32 {
    var size: f32 = 40.0;
    var offset: vec2f = vec2f(383.5,-0.5);
    if (oceanLayer) {
        size = 640.0/24.0;
        offset = vec2f(-0.5);
    }
    var q: vec2f = eye.xz*size+offset;
    var v: vec2f = ray.xz*size;
    var cell: vec2f = floor(q);
    var positive: vec2f = step(vec2f(0.0),v);
    var side: vec2f = positive*2.0-vec2f(1.0);
    var stride: vec2f = vec2f(1.0)/max(abs(v),vec2f(0.000001));
    var edges: vec2f = abs(positive-fract(q))*stride;
    var entry: f32 = 0.0;
    for (var k: i32 = 0; k<20; k++) {
        // Offsets span the entire bounded ray interval in both maps.
        var ix: i32 = i32(cell.x);
        var iz: i32 = i32(cell.y);
        var corners: vec4f = vec4f(0.0);
        if (oceanLayer) {
            corners = textureLoad(swellTex,vec2i((ix+1280)%640,(iz+1280)%640),0);
        } else {
            var col: i32 = ix;
            if (ix<0) { col = min(-ix-1,304); }
            corners = textureLoad(pillowTex,vec2i(min(col,766),(iz+1920)%960),0);
            if (ix<0) { corners = corners.yxwz; }
            if (ix< -304) { corners = corners.yyww; }
        }
        var endT: f32 = min(min(edges.x,edges.y),span);
        var lengthT: f32 = max(0.0,endT-entry);
        var a: vec2f = q-cell+entry*v;
        var b: vec2f = v*lengthT;
        var xy: f32 = corners.x+corners.w-corners.y-corners.z;
        var grad: vec2f = corners.yz-vec2f(corners.x);
        var c: f32 = eye.y+ray.y*entry-(corners.x+dot(grad,a)+xy*a.x*a.y);
        if (c<=0.0) { return entry; }
        var slope: f32 = dot(grad+xy*a.yx,b)-ray.y*lengthT;
        var curve: f32 = -xy*b.x*b.y;
        var disc: f32 = slope*slope-4.0*c*curve;
        if (disc>=0.0) {
            var den: f32 = slope+sqrt(disc);
            if (den>=2.0*c) { return entry+lengthT*(2.0*c/den); }
        }
        if (endT>=span) { break; }
        if (edges.x<edges.y) {
            cell.x += side.x;
            edges.x += stride.x;
        } else {
            cell.y += side.y;
            edges.y += stride.y;
        }
        entry = endT;
    }
    return 211.0;
}

fn trace(eye: vec3f, ray: vec3f) -> vec2f {
    if (ray.y>=0.0) { return vec2f(211.0,0.0); }
    var start: f32 = max(0.117,(eye.y-3.131)/max(0.0001,-ray.y));
    for (var cell: i32 = 0; cell<32; cell++) {
        var d: f32 = start+f32(cell)*1.19;
        if (d>37.1) { break; }
        var far: vec3f = eye+ray*(d+1.19);
        var coarse: vec4f = ceilingAt(eye.xz+ray.xz*(d+0.595));
        if (far.y>max(coarse.x,coarse.y)+0.0001) { continue; }
        for (var row: i32 = 0; row<4; row++) {
            var a: f32 = d+f32(row)*0.2975;
            if (a>37.1) { break; }
            var b: vec3f = eye+ray*(a+0.2975);
            var peak: vec4f = ceilingAt(eye.xz+ray.xz*(a+0.14875));
            var hit: f32 = 211.0;
            var p: vec3f = eye+ray*a;
            var span: f32 = min(0.2975,37.1-a);
            if (b.y<=peak.z+0.0001) { hit = patchTrace(p,ray,span,false); }
            if (b.y<=peak.w+0.0001) {
                var water: f32 = patchTrace(p,ray,min(hit,span),true);
                if (water<hit && water<=span) { return vec2f(a+water,1.0); }
            }
            if (hit<=span) { return vec2f(a+hit,0.0); }
        }
    }
    return vec2f(211.0,0.0);
}
fn draw(uv: vec2f) -> vec4f {
    var hit: vec2f = trace(camera(),viewRay(uv));
    return vec4f(hit,0.0,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

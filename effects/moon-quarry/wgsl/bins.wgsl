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
    orbHeight: f32,
    orbit: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var boundsTex: texture_2d<f32>;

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

fn tau() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }

fn camera() -> vec3f {
    var a: f32 = tau();
    return vec3f(2.631*(uniforms.travel-0.5)+0.451*sin(2.0*a),1.071+1.141*uniforms.altitude,3.271*(uniforms.approach-0.5));
}
fn source() -> vec3f {
    return vec3f(0.513,4.141+1.971*uniforms.orbHeight,13.1);
}
fn viewRay(uv: vec2f) -> vec3f {
    var phase: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.61,1.37,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.201);
    film = turn(film,0.017*sin(phase)+0.017*sin(3.0*phase));
    var offset: vec3f = source()-camera();
    var yaw: f32 = atan2(offset.x,offset.z)-0.193+0.211*tall+0.045*sin(phase)+0.057*sin(2.0*phase);
    var pitch: f32 = atan2(offset.y,length(offset.xz))-0.117-0.051*tall;
    var yz: vec2f = turn(vec2f(film.y,0.989-0.369*tall),-pitch);
    var xz: vec2f = turn(vec2f(film.x,yz.y),-yaw);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

// Compactify the slopes of the camera and downward light hemispheres.
// Reject an AABB only if it lies wholly beyond a separating plane.
fn draw(pixel: vec2f) -> vec4f {
    var solar: bool = pixel.y>=64.0;
    var groupId: i32 = i32(pixel.x)/96;
    var eye: vec3f = camera();
    if (solar) { eye = source(); }
    var grid: vec2f = vec2f(48.0,32.0);
    var tile: vec2f = floor(pixel)-vec2f(f32(groupId)*96.0,64.0*step(64.0,pixel.y));
    var lo: vec2f = tile/grid-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0)/grid;
    var low: vec2f = vec2f(1.0)-abs(lo);
    var high: vec2f = vec2f(1.0)-abs(hi);
    var words: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane<4; lane++) {
        var mask: u32 = 0u;
        for (var k: i32 = 0; k<24; k++) {
            var j: i32 = 96*groupId+lane*24+k;
            var center: vec3f = textureLoad(boundsTex,vec2i(0,j),0).xyz-eye;
            var ext: vec3f = textureLoad(boundsTex,vec2i(1,j),0).xyz;
            if (solar) {
                center = vec3f(center.x,center.z,-center.y);
                ext = ext.xzy;
            }
            if (center.z+ext.z< -0.001) { continue; }
            var left: vec2f = (center.xy+ext.xy)*low-center.z*lo+abs(lo)*ext.z;
            var right: vec2f = center.z*hi+abs(hi)*ext.z-(center.xy-ext.xy)*high;
            if (min(min(left.x,left.y),min(right.x,right.y))> -0.001) {
                mask = mask | (1u<<u32(k));
            }
        }
        words[lane] = f32(mask);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

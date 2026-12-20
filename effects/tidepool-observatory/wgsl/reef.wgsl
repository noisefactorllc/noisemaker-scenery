// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    revolve: f32,
    tide: f32,
    basalt: f32,
    rain: f32,
    patina: f32,
    ember: f32,
    storm: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}




fn tauTime() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn seaLevel() -> f32 { return 0.079*(uniforms.tide-0.5)+0.013*sin(tauTime()*2.0); }

fn atlas(p: vec2f) -> vec4f {
    var cell: vec2f = ((p+vec2f(7.0,1.0))/vec2f(14.0,15.0))*768.0-vec2f(0.5);
    var q: vec2f = clamp(cell,vec2f(0.0),vec2f(766.991));
    var a: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    var x: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var y: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1,1),0),f.x);
    return mix(x,y,f.y);
}

// Each mussel bed hugs the sampled rock height. A cluster's envelope
// is formed from actual ellipsoid extents, including the tide line.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.x);
    var k: f32 = f32(i);
    var j: f32 = f32(i%80);
    var bedId: f32 = floor(k/80.0);
    var u: f32 = hashCell(vec2f(k,11.0));
    var v: f32 = hashCell(vec2f(k,97.0));
    var r: f32 = hashCell(vec2f(k,39.0));
    var t: f32 = tauTime();
    var az: f32 = j*2.39996+0.19*r;
    var ring: f32 = 0.039*sqrt(j);
    var base: vec2f = vec2f(-0.631-1.17*hashCell(vec2f(bedId,13.0)),1.411+bedId*0.351);
    if (bedId>8.5) { base = vec2f(1.311+0.73*hashCell(vec2f(bedId,3.0)),1.611+(bedId-9.0)*0.57); }
    if (bedId>=13.0) { base = vec2f(-0.131-0.091*(bedId-13.0),1.791+0.641*(bedId-13.0)); }
    var q: vec2f = base+ring*vec2f(cos(az),sin(az))*vec2f(0.731,1.0);
    var height: f32 = atlas(q).x;
    var p: vec3f = vec3f(q.x,height-0.0051,q.y);
    var radius: f32 = 0.0091+0.021*u*u;
    var kind: f32 = step(0.47,v);
    var axis: vec3f = normalize(vec3f(0.77*cos(az),1.0,0.97*sin(az)));
    var len: f32 = radius*(2.391-1.57*kind);
    if (bedId>=13.0) {
        var phi: f32 = j*2.39996;
        var drift: f32 = 0.217*sin(t+phi)+0.11*cos(2.0*t-bedId);
        var head: vec2f = base+vec2f(0.061*cos(bedId),0.073*sin(bedId));
        var y: f32 = max(atlas(head).x-0.031,seaLevel()-0.069);
        axis=normalize(vec3f(cos(phi)+drift,0.83+0.91*v,sin(phi)));
        p=vec3f(head.x,y,head.y)+axis*0.039;
        len=0.039+0.059*u;
        radius=0.005+0.0037*v;
        kind=2.0;
    }
    if (pixel.y<1.0) { return vec4f(p+axis*len*0.53,radius); }
    if (pixel.y<2.0) { return vec4f(axis,len); }
    return vec4f(abs(axis)*len+vec3f(radius),kind);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

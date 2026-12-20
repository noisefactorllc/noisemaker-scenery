// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sag: f32,
    sunrise: f32,
    overgrowth: f32,
    haze: f32,
    enamel: f32,
    swing: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var karstTex: texture_2d<f32>;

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

fn cycle() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn wrap(v: f32, per: f32) -> f32 { return per*fract(v/per+0.5)-0.5*per; }
fn bell(v: f32) -> f32 { return exp(-v*v); }
fn lineHeight(z: f32) -> f32 {
    var x: f32 = wrap(z-10.0,48.0)/24.0;
    return (x*x-1.0)*(1.171+0.511*uniforms.sag);
}
fn camera() -> vec3f {
    var z: f32 = 48.0*fract(uniforms.travel);
    var t: f32 = cycle();
    return vec3f(-2.031+0.17*sin(3.0*t)+0.191*(uniforms.approach-0.5),lineHeight(z)-3.041+(uniforms.altitude-0.5)*1.1,z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = cycle();
    var tall: f32 = 1.0-smoothstep(0.69,1.59,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.157*uniforms.resolution.x);
    p = turn(p,0.023*sin(3.0*t+0.431)+0.009*cos(t));
    var yz: vec2f = turn(vec2f(p.y,1.11-0.32*tall),0.117+0.037*sin(2.0*t+0.171)+0.031*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.067-0.17*(uniforms.approach-0.5)-0.071*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.277,0.042+0.073*uniforms.sunrise,1.0)); }

fn field(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(clamp(p.x*10.66666667+511.5,0.0,1022.99),p.y*10.66666667-0.5);
    var f: vec2f = fract(q);
    var k: i32 = i32(q.x);
    var m: i32 = (i32(floor(q.y))+512)%512;
    var n: i32 = (m+1)%512;
    var a: vec4f = mix(textureLoad(karstTex,vec2i(k,m),0),textureLoad(karstTex,vec2i(k+1,m),0),f.x);
    var b: vec4f = mix(textureLoad(karstTex,vec2i(k,n),0),textureLoad(karstTex,vec2i(k+1,n),0),f.x);
    return mix(a,b,f.y);
}

// Root pines on the same sampled summits used by the rock tracer.
// Adjacent depth periods coexist while the far stand dissolves in cloud.
fn draw(pixel: vec2f) -> vec4f {
    var tree: f32 = floor(pixel.x);
    var row: f32 = floor(pixel.y);
    var k: f32 = floor(tree/9.0);
    var a: vec2f = vec2f(tree,317.0);
    var theta: f32 = tree*2.39996;
    var scale: f32 = hashCell(a+vec2f(17.0));
    var center: vec3f = vec3f(-12.71,9.71,4.831);
    if (k == 1.0) { center = vec3f(-11.47,16.13,2.491); }
    if (k == 2.0) { center = vec3f(-14.51,24.19,3.117); }
    if (k == 3.0) { center = vec3f(-15.71,38.11,4.91); }
    if (k == 4.0) { center = vec3f(12.117,17.11,3.71); }
    if (k == 5.0) { center = vec3f(15.1,38.0,4.39); }
    if (k == 6.0) { center = vec3f(10.39,43.0,2.91); }
    if (k == 7.0) { center = vec3f(1.71,6.51,2.37); }
    if (k == 8.0) { center = vec3f(-3.11,29.11,2.17); }
    if (k == 9.0) { center = vec3f(0.0,34.0,4.173); }
    var u: f32 = 0.161+0.681*hashCell(a);
    if (k == 9.0) { u = 0.83; }
    var root: vec2f = center.xy+center.z*u*vec2f(sin(theta),cos(theta));
    var top: vec4f = field(root);
    var z: f32 = 48.0*fract((root.y-camera().z+4.0)/48.0)-4.0+48.0*row;
    var size: f32 = 0.791+2.311*sq(scale);
    if (tree < 7.0) {
        var y: f32 = -2.93-tree*0.731;
        var pos: f32 = 10.831+1.79*sin(tree*2.37);
        var x: f32 = -11.61;
        for (var i: i32 = 0; i < 51; i++) {
            if (field(vec2f(x,pos)).x > -0.471) { break; }
            x += 0.111;
        }
        z = 48.0*fract((pos-camera().z+4.0)/48.0)-4.0+48.0*row;
        return vec4f(x-0.241,y,z,1.37+1.161*scale);
    }
    return vec4f(root.x,top.y-0.331,z,size);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    twist: f32,
    lightning: f32,
    sunbreak: f32,
    wind: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var hillsTex: texture_2d<f32>;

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

fn camera() -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    return vec3f(0.41*(uniforms.travel-0.5)+0.073*sin(2.0*t),1.61+0.4*(uniforms.altitude-0.5)+0.04*sin(3.0*t),0.86*(uniforms.approach-0.5));
}
fn fieldData(p: vec2f) -> vec3f {
    var coord: vec2f = p/vec2f(0.25,0.19)+vec2f(255.5,10.5);
    var k: vec2i = clamp(vec2i(floor(coord)),vec2i(0),vec2i(510,382));
    var w: vec2f = fract(coord);
    var a: vec3f = textureLoad(hillsTex,k,0).xyz;
    var b: vec3f = textureLoad(hillsTex,k+vec2i(1,0),0).xyz;
    var c: vec3f = textureLoad(hillsTex,k+vec2i(0,1),0).xyz;
    var d: vec3f = textureLoad(hillsTex,k+vec2i(1),0).xyz;
    return mix(mix(a,b,w.x),mix(c,d,w.x),w.y);
}
fn rut(p: vec2f) -> f32 {
    var x: f32 = p.x+0.293*p.y+0.057*sin(1.24*p.y)-0.051;
    return abs(abs(x)-0.356);
}

fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = fract(uniforms.time)*6.28318531;
    var k: f32 = floor(pixel.y);
    var i: i32 = i32(k);
    var side: f32 = 1.0-4.0*fract(0.5*k);
    var a: f32 = hashCell(vec2f(k,31.0));
    var b: f32 = hashCell(vec2f(k,67.0));
    var c: f32 = hashCell(vec2f(k,4.0));
    var z: f32 = 1.65+3.36*a;
    var x: f32 = side*(0.29+b*2.71);
    var h: f32 = 0.44+0.329*c;
    if (i == 0) { x = -2.08; z = 1.57; h = 2.104; }
    if (i == 1) { x = -2.069; z = 1.78; h = 1.693; }
    if (i == 2) { x = -1.81; z = 1.91; h = 1.091; }
    if (i == 3) { x = 0.841; z = 2.21; h = 0.81; }
    if (i > 3 && rut(vec2f(x,z)) < 0.116) { return vec4f(0.0); }

    var root: vec3f = vec3f(x,fieldData(vec2f(x,z)).x-0.071,z);
    var gust: f32 = uniforms.wind*(0.31+0.132*sin(2.0*t+z*1.91)+0.089*sin(4.0*t+x*2.21));
    var tip: vec3f = root+vec3f((0.129+gust)*h+0.081*b,h*(1.0-0.21*gust),0.046*sin(t*3.0+k));
    var base: vec3f = root;
    var joint: vec3f = mix(base,tip,0.57)-vec3f(0.057+0.131*gust,0.0,0.0);
    var axis: vec3f = normalize(vec3f(0.41+gust+0.27*b,0.941-1.21*gust-0.27*b,0.57*c-0.31));
    var head: vec3f = tip+axis*(0.203+0.11*b);

    if (pixel.x < 1.0) { return vec4f(root,1.0); }
    if (pixel.x < 2.0) { return vec4f(joint,b); }
    if (pixel.x < 3.0) { return vec4f(tip,c); }
    if (pixel.x < 4.0) { return vec4f(head,a); }
    var eye: vec3f = camera();
    var p: vec3f = root-eye;
    var q: vec3f = head+axis*0.29-eye;
    var m: vec3f = tip-eye;
    var lo: vec2f = min(min(p.xy/p.z,q.xy/q.z),m.xy/m.z);
    var hi: vec2f = max(max(p.xy/p.z,q.xy/q.z),m.xy/m.z);
    var pad: f32 = 0.34/max(0.09,min(p.z,min(q.z,m.z)));
    return vec4f(lo-vec2f(pad),hi+vec2f(pad));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

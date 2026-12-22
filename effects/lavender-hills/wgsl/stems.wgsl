// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    lavender: f32,
    sunlight: f32,
    breeze: f32,
    haze: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var landTex: texture_2d<f32>;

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
fn cp(q: f32) -> f32 { return 6.28318530718*fract(q/24.0); }
fn tile(p: vec2f, count: vec2f) -> f32 {
    var l: vec2f = floor(p);
    var f: vec2f = fract(p);
    f *= f*(vec2f(3.0)-2.0*f);
    var a: vec2f = l-count*floor(l/count);
    var b: vec2f = a+vec2f(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}

fn ribbon(z: f32) -> f32 {
    var a: f32 = cp(z);
    return 1.301*sin(a-0.719)+0.173*sin(2.0*a+0.811);
}

fn camera() -> vec3f {
    var t: f32 = wave();
    var z: f32 = fract(uniforms.travel)*24.0;
    var x: f32 = ribbon(z)+0.473+2.791*(uniforms.drift-0.5)+0.161*sin(2.0*t);
    var y: f32 = 1.577+0.976*(uniforms.altitude-0.48)+0.119*cos(cp(z)*2.0)+0.073*sin(t);
    return vec3f(x,y,z);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var tall: f32 = 1.0-smoothstep(0.62,1.51,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.21*uniforms.resolution.x);
    p = turn(p,0.0057*sin(t*2.0));
    var yz: vec2f = turn(vec2f(p.y,1.046-0.179*tall),0.071+0.071*(uniforms.altitude-0.48)+0.011*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.126-0.151*tall+0.036*sin(t+0.691)+0.113*(uniforms.drift-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn mas() -> vec3f {
    var a: f32 = cp(camera().z);
    return vec3f(6.37,1.285,15.81-1.413*sin(a));
}
fn anchor() -> f32 { return floor(camera().z*32.0); }
// Each entry holds the middle and slope of one real plant stalk.
// Keep the lattice locked to the roots, including across the repeat.
fn draw(samplePos: vec2f) -> vec4f {
    var pixel: vec2f = vec2f(samplePos.x,2.0*floor(samplePos.y)+0.5+2.0*fract(anchor()*0.5));
    var p: vec2f = (pixel-vec2f(384.0,-anchor()))/32.0;
    var index: vec2i = vec2i(pixel)+vec2i(192,0);
    var f: vec4f = textureLoad(landTex,index,0);
    // Fill the steep last step down to the furrow. A root on the low
    // side can reach up the bank, but never seed a bare path or yard.
    var low: f32 = 1.0-smoothstep(0.21,0.66,f.y);
    var rise: f32 = 0.0;
    var amount: f32 = f.y;
    if (f.y<0.43) {
        var toward: i32 = 1-2*i32(step(0.0,f.z));
        var inner: vec4f = textureLoad(landTex,index+vec2i(toward,0),0);
        var support: f32 = smoothstep(0.061,0.231,max(f.y*2.4,inner.y));
        if (support<=0.0) { return vec4f(-4.0); }
        amount = f.y+support-1.0;
        rise = clamp(inner.x-f.x,0.0,0.151)*(1.0-smoothstep(0.31,0.43,f.y));
    }
    var cell: vec2f = vec2f(floor(pixel.x),floor(fract(p.y/24.0)*768.0));
    var seed: f32 = hashCell(cell);
    var axis: f32 = hashCell(cell+vec2f(78.0,19.0));
    var t: f32 = wave();
    var ripple: f32 = sin(5.0*cp(p.y)+1.071*p.x+2.0*t)+0.411*cos(9.0*cp(p.y)-t+1.471*p.x);
    var bend: f32 = 0.231*uniforms.breeze*ripple+0.59*(axis-0.5);
    var slope: f32 = clamp(f.z*2.61+bend,-0.891,0.891);
    var y: f32 = f.x+0.047*seed+0.019*f.w+0.019*f.y;
    y += low*(0.009+0.021*axis+rise*(0.17+0.47*seed));
    var crossed: f32 = smoothstep(0.69,0.91,fract(seed*13.29+axis));
    slope = mix(slope,(0.891-1.741*crossed)*f.z+1.31*bend,low);
    return vec4f(y,slope,seed,amount);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

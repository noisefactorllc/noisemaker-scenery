// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    heat: f32,
    glaze: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var clayTex: texture_2d<f32>;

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



fn turnTime() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn gradeY(z: f32) -> f32 { return 0.117*z; }
fn camera() -> vec3f {
    var t: f32 = turnTime();
    var z: f32 = -0.107+1.317*(uniforms.approach-0.5)+0.113*sin(2.0*t);
    return vec3f(0.517+0.651*(uniforms.travel-0.5),1.117+0.411*(uniforms.altitude-0.5)+gradeY(z),z);
}

fn clayAt(q: vec2f) -> vec4f {
    var st: vec2f = abs(fract(q/9.0)*2.0-vec2f(1.0));
    return textureLoad(clayTex,vec2i(st*959.99),0);
}

fn draw(pixel: vec2f) -> vec4f {
    var uv: vec2f = pixel/vec2f(1280.0,384.0);
    var q: vec2f = uv*vec2f(2.19,0.911)-vec2f(1.313,0.0);
    var t: f32 = turnTime();
    var c: vec3f = vec3f(1.117,1.491,1.731)*(1.191-0.57*q.y);
    for (var i: i32 = 0; i<4; i++) {
        var k: f32 = f32(i);
        var x: f32 = q.x+0.009*k*camera().x;
        var n: f32 = noise2(vec2f(4.711*x,43.39*k));
        var edge: f32 = 0.479-0.087*k+0.133*n+0.031*noise2(vec2f(71.1*x,k));
        var skip: f32 = sin(17.13*x+2.391*k);
        var need: f32 = 0.039*hashCell(vec2f(floor(x*139.71),k));
        var pine: f32 = 1.0-abs(fract(x*139.71)-0.5)*2.0;
        var h: f32 = q.y-edge-0.081*skip;
        var mist: vec4f = clayAt(vec2f(x*1.91+0.131*sin(t),q.y*9.711+0.117*cos(t))+vec2f(k*2.41));
        var fog: f32 = smoothstep(0.39,0.79,mist.x-h*3.171-0.131);
        var woods: vec3f = vec3f(0.147,0.231,0.217)*(0.71+0.67*mist.y);
        var air: vec3f = mix(vec3f(0.811,0.911,1.031),woods,0.31*k);
        c = mix(c,air,smoothstep(-0.001,0.001,need*pine-h));
        c += fog*vec3f(0.139,0.171,0.211);
    }
    return vec4f(c,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

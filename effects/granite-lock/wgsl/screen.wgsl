// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fill: f32,
    pressure: f32,
    lamps: f32,
    weather: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;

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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn tide() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn level() -> f32 { return -0.291+0.761*uniforms.fill+0.037*sin(2.0*tide()); }

fn camera() -> vec3f {
    var t: f32 = tide();
    return vec3f(-2.465+0.876*(uniforms.travel-0.5)+0.171*cos(t),1.916+0.487*(uniforms.altitude-0.5),0.43+1.549*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var narrow: f32 = 1.0-smoothstep(0.69,1.31,uniforms.resolution.x/uniforms.resolution.y);
    var screen: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.271);
    var yz: vec2f = turn(vec2f(screen.y,1.024-0.031*narrow),-0.004+0.031*sin(tide()));
    var xz: vec2f = turn(vec2f(screen.x,yz.y),-0.216-0.059*narrow+0.091*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,max(0.01,xz.y)));
}

// Classify primary rays by horizontal and vertical projective angle.
// Testing against each wedge plane works across the near plane too.
fn draw(pixel: vec2f) -> vec4f {
    var row: i32 = i32(pixel.y);
    var axis: i32 = row/2;
    var left: f32 = floor(pixel.x)/384.0-1.0;
    var right: f32 = left+1.0/384.0;
    var a: f32 = 1.0-abs(left);
    var b: f32 = 1.0-abs(right);
    var lanes: vec4f = vec4f(0.0);
    var eye: vec3f = camera();
    for (var j: i32 = 0; j < 3; j++) {
        var word: u32 = 0u;
        for (var k: i32 = 0; k < 21; k++) {
            var i: i32 = (row%2)*63+j*21+k;
            var p: vec3f = textureLoad(poseTex,vec2i(0,i),0).xyz-eye;
            var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var high: f32 = p[axis]*a-p.z*left+abs(u[axis]*a-u.z*left)*u.w+abs(v[axis]*a-v.z*left)*v.w+abs(w[axis]*a-w.z*left)*w.w;
            var low: f32 = p[axis]*b-p.z*right-abs(u[axis]*b-u.z*right)*u.w-abs(v[axis]*b-v.z*right)*v.w-abs(w[axis]*b-w.z*right)*w.w;
            if (high >= -0.0001 && low <= 0.0001) { word = word | (1u<<u32(k)); }
        }
        lanes[j] = f32(word);
    }
    return lanes;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

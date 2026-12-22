// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    neon: f32,
    windows: f32,
    vapor: f32,
    traffic: f32,
    rain: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var vaporTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}
fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    return vec3f(1.397*(uniforms.travel-0.5)+0.143*sin(2.0*t),1.921+1.064*uniforms.altitude+0.079*sin(t),1.217*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.63,1.57,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.271);
    p = turn(p,0.069+0.021*sin(t)+0.011*sin(3.0*t));
    var yz: vec2f = turn(vec2f(p.y,1.018-0.249*tall),0.121+0.118*uniforms.altitude+0.013*sin(2.0*t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.063*(uniforms.travel-0.5)+0.039*sin(t)+0.113*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
// Integrate extinction in depth intervals. Cloud sheets climb through
// gaps in the blocks while the rain wind shears them across the road.
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var d: vec3f = viewRay(uv);
    var layers: vec4f = vec4f(0.0);
    var u: f32 = fract(uniforms.time);
    for (var k: i32 = 0; k < 4; k++) {
        var scale: f32 = exp2(f32(k));
        for (var j: i32 = 0; j < 5; j++) {
            var z: f32 = 12.0+46.0*(scale-1.0)+(f32(j)+0.5)*9.2*scale;
            var p: vec3f = eye+d*z;
            var a: vec3f = p*vec3f(0.0067,0.0109,0.0064);
            var f: vec2f = volumeAt(a-vec3f(u,u,0.0));
            var curl: f32 = 0.091*(f.x-0.5)+0.0037*f.y;
            var v: f32 = volumeAt(a*3.481+vec3f(curl)-vec3f(u,2.0*u,u)).x;
            var rho: f32 = smoothstep(0.393,0.681,0.64*f.x+0.36*v+0.013*f.y);
            var bar: f32 = bell((p.y+26.0-39.0*(v-0.5))*0.047);
            var sea: f32 = bell((p.y-21.0-37.0*f.x)*0.044);
            layers[k] += rho*(0.137+1.947*bar+0.741*sea)*0.20;
        }
    }
    return layers;
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

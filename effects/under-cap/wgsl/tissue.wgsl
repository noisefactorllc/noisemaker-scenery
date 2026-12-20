// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    filaments: f32,
    fluting: f32,
    spread: f32,
    undulation: f32,
    transmission: f32,
    dew: f32,
    veil: f32,
    focus: f32,
    aperture: f32,
    drift: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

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

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }

fn curl(a: f32, t: f32) -> f32 {
    return 0.127*sin(5.0*a+0.331*sin(t))+0.091*cos(8.0*a-0.471)+0.061*cos(13.0*a+0.31*sin(2.0*t))+0.043*sin(21.0*a);
}
fn border(a: f32) -> f32 {
    return 2.24+0.171*sin(3.0*a-0.971)+0.089*cos(7.0*a-1.31)+0.071*sin(13.0*a+1.0);
}
fn azimuth(v: vec2f) -> f32 { return atan2(v.y,v.x+0.0000001); }

// Each primary ridge forks gradually along the arc from stalk to cap.
// Work around a closed cylinder so the angular seam has matching relief.
fn draw(pixel: vec2f) -> vec4f {
    var a: f32 = pixel.x*(6.28318530718/1536.0);
    var u: f32 = pixel.y/256.0;
    var ring: vec2f = vec2f(cos(a),sin(a));
    var bend: f32 = noise2(7.171*ring+vec2f(u*2.71,0.371*u));
    var warp: f32 = noise2(21.1*ring+vec2f(6.71*u));
    var f: f32 = 37.0*a+2.81*bend+0.491*sin(13.0*a+u*3.11)+0.431*warp;
    var branch: f32 = smoothstep(0.29,0.809,u+0.471*(bend-0.511)+0.23*(warp-0.47));
    var fork: f32 = 0.631+0.237*sin(23.0*a+0.417);
    var major: f32 = 1.0-smoothstep(0.017,0.381,abs(fract(f/6.28318530718)-0.5));
    var minor: f32 = 1.0-smoothstep(0.021,0.231,abs(fract(f/6.28318530718+branch*fork)-0.5));
    var gill: f32 = max(major,minor*branch);
    var vein: f32 = pow(max(0.0,cos(3.0*f+warp*3.71)),4.0);
    var width: f32 = smoothstep(0.131,0.481,u)*(1.0-smoothstep(0.931,1.0,u));
    var ridge: f32 = (0.039*gill+0.0047*vein)*width*(0.391+0.917*uniforms.fluting);
    return vec4f(ridge,gill,curl(a,phase()),border(a));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

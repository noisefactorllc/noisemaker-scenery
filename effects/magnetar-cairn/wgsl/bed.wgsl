// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    umbra: f32,
    storm: f32,
    corona: f32,
    current: f32,
    flux: f32,
    lift: f32,
    mercury: f32,
    roughness: f32,
    dustfall: f32,
    focus: f32,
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



// A meander whose wavelength increases down-valley.
fn bend(z: f32) -> f32 {
    var arm: f32 = 1.5-0.68*exp(-sq((z-3.67)*1.35))+0.31*sin(3.05*z);
    var curve: f32 = 2.08*cos(0.824*z+1.842)+0.949*cos(0.375*z-0.412);
    return mix(arm,curve,smoothstep(4.39,8.86,z));
}

fn channel(p: vec2f) -> vec2f {
    var width: f32 = 0.816+0.16*cos(1.427*p.y)+0.12*sin(p.y*0.43)+0.008*p.y;
    return vec2f(p.x-bend(p.y),width);
}
// Perspective-spaced terrain. The stream and dry banks share one surface,
// including the travelling magnetic pressure wave down the center.
fn draw(pixel: vec2f) -> vec4f {
    var z: f32 = 2.5*exp(0.00561*pixel.y)-4.0;
    var x: f32 = (pixel.x-384.0)*(0.016+0.0041*z);
    var p: vec2f = vec2f(x,z);
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var c: vec2f = channel(p);
    var foot: f32 = fbm(p*0.514);
    var chips: f32 = noise2(p*8.375);
    var grit: f32 = noise2(p*23.24);
    var ridge: f32 = abs(c.x)-c.y+(chips-0.44)*0.073+(foot-0.5)*0.471;
    var k: f32 = smoothstep(-0.018,0.231,ridge);
    var hummock: f32 = 0.067+0.076*sin(x*1.09+0.91*z)+0.56*(foot-0.39);
    var debris: f32 = 0.042*chips+0.053*sq(grit)+0.063*noise2(p*4.14);
    var gravel: f32 = max(0.037,hummock*smoothstep(0.0,1.69,ridge))+debris;
    gravel += 0.19*sq(noise2(p*2.01))*smoothstep(0.14,0.69,ridge);
    var wave: f32 = sin(1.99*z+0.94*c.x-2.0*t);
    var wavelet: f32 = sin(5.83*z-3.3*c.x+3.0*t);
    var surface: f32 = 0.15+(0.033+0.094*uniforms.flux)*sq(0.5+0.5*wave)+0.022*wavelet;
    surface += 0.048*sq(c.x/max(0.55,c.y))*exp(-sq(ridge*2.8));
    var level: f32 = mix(surface,gravel,k);
    return vec4f(level,ridge,c.x,foot);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

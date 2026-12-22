// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunset: f32,
    lightning: f32,
    rain: f32,
    spines: f32,
    wind: f32,
    blossoms: f32,
    petals: f32,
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

fn sq(a: f32) -> f32 { return a*a; }

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn wash(z: f32) -> f32 {
    return 0.73+0.159*z+(0.21+0.043*z)*sin(1.23*z-0.11)+0.291*sin(0.614*z+0.71)+0.084*sin(3.23*z+0.27);
}
fn groundLevel(p: vec2f) -> f32 {
    var bank: f32 = 1.0-bell((p.x-wash(p.y))/(0.48+0.039*p.y));
    var ridge: f32 = smoothstep(0.2,14.21,p.y);
    var farH: f32 = 0.487*fbm(0.142*p)+0.561*noise2(0.223*p+vec2f(8.187));
    var h: f32 = -0.152*p.y+0.112*sin(0.772*p.y+2.19*p.x);
    h += 0.076*noise2(p*3.53)+0.158*noise2(p*1.41);
    h += (0.191+0.431*ridge)*bank-0.327;
    h += 0.144*abs(p.x)*(0.781+farH*0.36);
    h += ridge*(0.987+0.069*p.y)*(farH-0.47);
    return h;
}

fn draw(pixel: vec2f) -> vec4f {
    var z: f32 = 2.0*exp(pixel.y*0.005936)-3.5;
    var x: f32 = (pixel.x-320.0)*(0.01572+0.0042*z);
    var p: vec2f = vec2f(x,z);
    var h: f32 = groundLevel(p);
    var grit: f32 = noise2(p*31.6);
    var across: f32 = abs(x-wash(z));
    var width: f32 = max(0.081,0.053+z*0.011+0.091*grit+0.079*sin(z*3.1)+0.051*noise2(p*2.7));
    var wet: f32 = across/width;
    var seep: f32 = smoothstep(1.49,3.77,z)*(1.0-smoothstep(0.81,1.073,wet));
    var stone: f32 = noise2(p*7.589);
    var strata: f32 = fbm(vec2f(x-0.61*z,z+0.31*x)*3.18);
    var outcrop: f32 = smoothstep(0.46,0.77,strata)*smoothstep(0.61,1.39,wet);
    h += (1.0-seep)*(0.046*grit+0.079*sq(stone)+0.16*outcrop);
    var stream: f32 = -0.104*z-0.095+0.041*sin(z*1.641);
    var edge: f32 = smoothstep(0.77,1.83,wet);
    var bank: f32 = stream+edge*(0.083*stone+0.037*grit+0.021);
    var path: f32 = 1.0-smoothstep(1.17,3.77,wet);
    h = mix(h,mix(bank,max(h,bank),edge),path*smoothstep(0.73,2.41,z));
    var cobble: f32 = smoothstep(0.501,0.761,noise2(vec2f(4.71*x,4.11*z))+0.111*grit)*path*smoothstep(1.0,2.37,z);
    h += 0.113*cobble;
    seep *= 1.0-smoothstep(0.071,0.37,cobble);
    return vec4f(h,seep,stone,grit);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

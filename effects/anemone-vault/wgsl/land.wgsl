// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    curl: f32,
    pulse: f32,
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

// Unroll a scalloped limestone gallery around its longitudinal axis.
// Store a radius, translucency, iron stain and cavity mask. Distance
// between stations increases toward the deep blue opening.
fn draw(pixel: vec2f) -> vec4f {
    var angle: f32 = (pixel.x-1.0)*0.0122718463-1.57079633;
    var z: f32 = sq((pixel.y-1.0)/166.0)-1.63;
    var n: vec2f = vec2f(cos(angle),sin(angle));
    var p: vec2f = vec2f(angle*4.31,z);
    var u: vec2f = p+0.623*vec2f(noise2(p*0.83),noise2(vec2f(7.3)+p*0.76));
    var fluted: f32 = fbm(u*vec2f(0.921,0.516));
    var pocket: f32 = noise2(u*vec2f(2.13,1.67)+vec2f(fluted*2.13));
    var crevasse: f32 = abs(noise2(p*vec2f(0.973,0.83)+vec2f(2.26*fluted))-0.483);
    var grit: f32 = noise2(p*11.71+vec2f(pocket*1.82));
    var throat: f32 = 0.5+0.5*cos(1.331*z+0.47*n.x+1.94*fluted);
    var ledge: f32 = bell((n.y+0.618+0.196*fluted)*6.1);
    var pore: f32 = smoothstep(0.607,0.837,pocket+0.131*grit);
    var vault: f32 = 3.782+1.13*throat+0.39*cos(3.0*angle+0.651*z);
    vault -= 1.07*ledge*(0.536+0.26*sin(z*1.43+2.61*n.x));
    vault += 1.128*(fluted-0.51)+0.326*pore+0.451*sqrt(crevasse)+0.061*grit;
    vault += 0.223*n.x*bell((z-3.32)*0.441);
    // The roof scallops in bays, with a raised lip at each wet joint.
    var lip: f32 = cos(1.056*z+0.691*n.x+0.553*n.y+0.791*fluted);
    var rim: f32 = smoothstep(0.553,0.97,lip)*smoothstep(3.1,11.3,z);
    vault -= (0.29+0.873*rim)*smoothstep(7.1,12.1,z);
    vault -= 0.371*rim*smoothstep(0.41,0.72,n.y);
    return vec4f(max(2.1,vault),fluted,crevasse,pore);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

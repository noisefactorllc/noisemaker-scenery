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

fn cluster(i: i32) -> vec4f {
    if (i == 0) { return vec4f(1.391,0.0,4.071,1.0); }
    if (i == 1) { return vec4f(-4.391,0.361,7.81,0.721); }
    if (i == 2) { return vec4f(-3.117,0.071,9.711,0.61); }
    if (i == 3) { return vec4f(-1.61,0.0,13.761,0.391); }
    if (i == 4) { return vec4f(1.91,0.0,16.671,0.741); }
    return vec4f(5.171,0.0,9.11,0.631);
}
fn curved(p: vec3f, id: f32, t: f32) -> vec3f {
    var u: f32 = smoothstep(0.0,3.31,p.y);
    var s: f32 = 1.0-2.0*step(0.5,id);
    var lean: f32 = u*(0.27*s+0.139*sin(t+id)+0.139*sin(2.117*p.y+id));
    return vec3f(p.x+lean,p.y,p.z-0.111*u*sin(t+id));
}

fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = phase();
    var idx: f32 = floor(pixel.x);
    var id: f32 = floor(idx/56.0);
    var u: f32 = idx-56.0*id;
    var seed: vec4f = cluster(i32(id));
    var rand: f32 = hashCell(vec2f(idx,17.0));
    var size: f32 = 0.013+0.073*sq(rand);
    var a: f32 = 6.28318530718*(u+0.53*hashCell(vec2f(idx,8.0)))/56.0;
    var phi: f32 = a-2.13*id;
    var r: f32 = border(a)*(0.851+0.257*uniforms.spread)-0.027+0.191*size;
    var y: f32 = 2.891+curl(a,t)*(0.47+0.81*uniforms.undulation)+0.137*cos(a+1.13)-0.41*size;
    if (id > 0.5) {
        id = 0.0;
        seed = cluster(0);
        phi = -0.071-3.117*(u+rand)/56.0;
        y = 0.419+1.111*hashCell(vec2f(idx,14.0));
        size *= 0.571;
        r = 0.421+0.083*sq(sat(1.0-y))+0.019*sin(6.0*phi+2.0*y)+size*0.41;
    }
    var pos: vec3f = vec3f(r*cos(phi),y,r*sin(phi));
    var rest: vec3f = 2.0*pos-curved(pos,id,t);
    return vec4f(seed.xyz+seed.w*rest,seed.w*size*(0.47+0.631*uniforms.dew));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

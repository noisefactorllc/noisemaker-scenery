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
    breath: f32,
    curl: f32,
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

fn spine(z: f32) -> f32 {
    return 1.831*sin(0.291*z)+0.093*z+8.691*smoothstep(13.0,29.0,z);
}
fn scaleAt(z: f32) -> f32 {
    return 1.0-0.842*smoothstep(11.0,27.0,z);
}
fn crest(z: f32) -> f32 {
    return 0.251*sin(z*0.631)+0.049*z+1.137*smoothstep(16.0,22.0,z)-1.31*smoothstep(22.0,26.3,z);
}

// Transverse vertebral saddles support a narrow, eroded ridge.
fn heightAt(p: vec2f) -> f32 {
    var size: f32 = scaleAt(p.y);
    var x: f32 = min(2.7,abs(p.x-spine(p.y))/size);
    var z: f32 = (p.y-2.569-0.213*sin((p.y-2.569)*1.153))/1.663;
    var fold: f32 = abs(fract(z+0.5)-0.5);
    var baseY: f32 = crest(p.y)+0.067+0.036*noise2(p*1.11)+0.069*fbm(p*4.71);
    var inlet: f32 = max(0.0,1.0-1.53*fold);
    var buckle: f32 = abs(fract(z+0.5+0.043*sin(4.71*x+0.93*p.y)+0.063*(noise2(2.1*p)-0.5))-0.5);
    var ridge: f32 = 0.209*exp(-71.0*buckle*buckle)+0.161*x*x*smoothstep(0.37,1.56,x)*inlet;
    ridge -= 0.059*exp(-761.0*sq(buckle-0.173))*(0.31+noise2(3.0*p));
    var m: f32 = smoothstep(0.51,0.763,fbm(p*2.0));
    ridge += m*(0.039+0.183*noise2(p*3.71))*smoothstep(0.17,1.46,x);
    var edge: f32 = smoothstep(1.491,2.091,x+0.111*noise2(3.13*p)+0.339*fold);
    var grit: vec2f = turn(p,0.371)*4.39;
    var id: vec2f = floor(grit);
    var drift: vec2f = vec2f(hashCell(id),hashCell(id+vec2f(3.0)))-vec2f(0.5);
    var q: vec2f = fract(grit)-vec2f(0.5)-0.229*drift;
    var r: f32 = 0.117+0.251*hashCell(id+vec2f(5.0));
    var gritH: f32 = sqrt(max(0.0,r*r-dot(q,q)))*0.413;
    var coarse: vec2f = turn(p,0.917)*1.97;
    var toothCell: vec2f = floor(coarse);
    var gOffset: vec2f = vec2f(hashCell(toothCell+vec2f(67.0)),hashCell(toothCell+vec2f(43.0)))-vec2f(0.5);
    var lip: vec2f = fract(coarse)-vec2f(0.5)-gOffset*0.247;
    var w: f32 = 0.13+0.223*hashCell(toothCell+vec2f(31.0));
    var tooth: f32 = sqrt(max(0.0,w*w-dot(lip,lip)))*(0.33+0.395*hashCell(toothCell));
    ridge += tooth*smoothstep(0.513,0.813,noise2(p*0.83)+0.083*x);
    ridge += 0.041*noise2(p*17.41)*noise2(2.9*p);
    ridge += gritH*smoothstep(0.406,0.712,noise2(p*0.951)+x*0.13);
    return baseY+ridge*size-edge*2.07-smoothstep(1.86,2.237,x)*8.0-smoothstep(24.11,28.0,p.y)*9.0;
}

fn draw(pixel: vec2f) -> vec4f {
    // Follow the meandering spine so lateral samples are concentrated
    // on the narrow walkable ledge, even where it curves away.
    var z: f32 = (pixel.y-65.0)*0.027;
    var p: vec2f = vec2f(spine(z)+(pixel.x-160.0)*0.014,z);
    return vec4f(heightAt(p),0.0,0.0,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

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
fn crag(id: i32, t: f32) -> vec4f {
    var s: f32 = f32(id);
    var split: f32 = 0.72+0.66*uniforms.lift;
    var index: f32 = floor(s/3.0);
    var layer: f32 = s-3.0*index;
    var anchor: vec3f = vec3f(-6.974,0.0,16.63);
    var size: f32 = 1.0;
    if (index == 1.0) { anchor = vec3f(-7.117,0.0,39.88); size = 0.644; }
    if (index == 2.0) { anchor = vec3f(-1.33,0.0,51.3); size = 0.281; }
    if (index == 3.0) { anchor = vec3f(-16.71,0.0,60.13); size = 0.35; }
    if (index == 4.0) { anchor = vec3f(29.04,0.0,65.39); size = 0.35; }
    var x: f32 = (0.066+0.131*layer)*sin(t+2.71*s);
    var h: f32 = 1.866+0.193*sin(t*2.0+index)+layer*(1.915+0.148*layer+0.58*(split-0.77));
    var r: f32 = 1.392+0.926*layer;
    return vec4f(anchor+size*vec3f(x,h,0.317*cos(t+2.27*s)),r*size);
}

// A single table holds the moving solids and their conservative extents.
// Streams of liquid beads advance by whole bead spacings each cycle.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var i: i32 = i32(floor(pixel.y));
    var s: f32 = f32(i);
    var a: f32 = hashCell(vec2f(s,9.0));
    var b: f32 = hashCell(vec2f(s,12.0));
    var c: f32 = hashCell(vec2f(s,67.0));
    if (i < 15) { return crag(i,t); }
    if (i == 15) { return vec4f(-2.535,0.311,3.091,0.607); }
    if (i == 16) { return vec4f(-3.481,0.235,4.165,0.642); }
    if (i == 17) { return vec4f(-7.22,0.51,8.73,1.09); }
    if (i == 18) { return vec4f(4.74,0.34,5.14,1.06); }
    if (i < 144) {
        var z: f32 = 2.27+sq(b)*17.61;
        var x: f32 = (2.0*a-1.0)*(1.046*z);
        var line: vec2f = channel(vec2f(x,z));
        var r: f32 = (0.082+sq(c)*0.446)*smoothstep(0.0,0.657,abs(line.x)-line.y);
        return vec4f(x,0.175+0.038*c,z,r);
    }
    if (i < 288) {
        var k: f32 = floor((s-144.0)/48.0);
        var slab: vec4f = crag(i32(k),t);
        var az: f32 = a*6.2831853+0.226*sin(t*2.0+c*49.0);
        var rad: f32 = (0.68+0.715*b)*slab.w;
        var h: f32 = slab.y+slab.w*0.37*(0.35+1.73*cos(az*8.0+t+c*21.0));
        var scale: f32 = 0.037+0.172*sq(c)*sq(c);
        return vec4f(slab.x+rad*cos(az),h,slab.z+rad*sin(az),scale);
    }
    if (i < 384) {
        var clump: f32 = floor((s-288.0)/16.0);
        var site: vec2f = vec2f(-1.363,4.483);
        if (clump == 1.0) { site = vec2f(4.42,6.803); }
        if (clump == 2.0) { site = vec2f(-5.935,10.754); }
        if (clump == 3.0) { site = vec2f(5.5,15.693); }
        if (clump == 4.0) { site = vec2f(-5.0,6.17); }
        if (clump == 5.0) { site = vec2f(2.632,8.12); }
        var q: vec2f = (vec2f(a,b)-vec2f(0.5))*vec2f(1.1,0.84);
        var tall: f32 = 0.265+0.25*c+0.235*(0.5+0.5*cos(3.0*t+5.0*a));
        return vec4f(site.x+q.x,0.265+tall*0.31,site.y+q.y,tall);
    }
    var g: f32 = floor((s-384.0)/48.0);
    var r: f32 = (s-384.0)-g*48.0;
    var u: f32 = fract(r/48.0+fract(uniforms.time));
    var z: f32 = 2.99+25.8*sq(u);
    var theta: f32 = 0.431*z+g*1.723+0.296*sin(2.0*t+g);
    var x: f32 = 0.131*bend(z)+(1.245+0.106*z)*cos(theta)+1.146*(g-1.49);
    var h: f32 = 0.407+(0.78+1.11*uniforms.current)*(0.482+0.468*sin(theta+0.074*z));
    var scale: f32 = (0.021+0.048*sq(a))*(0.766+0.236*sin(t+b*6.28));
    scale *= smoothstep(0.0,0.091,u)*(1.0-smoothstep(0.72,1.0,u));
    return vec4f(x,h,z,scale);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

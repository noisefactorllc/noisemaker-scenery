// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sag: f32,
    sunrise: f32,
    overgrowth: f32,
    haze: f32,
    enamel: f32,
    swing: f32,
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

// Lay out a repeating valley. Store the signed radius of each column,
// its crown height, and two scales of erosion at the same horizontal point.
fn crag(p: vec2f, axis: vec2f, w: f32, h: f32, prev: vec2f) -> vec2f {
    var v: vec2f = p-axis;
    v.y -= 48.0*floor(v.y/48.0+0.5);
    var d: f32 = length(v)-w;
    if (d < prev.x) { return vec2f(d,h); }
    return prev;
}
fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = (pixel-vec2f(512.0,0.0))*0.09375;
    var s: vec2f = vec2f(71.0,-43.0);
    var side: f32 = sign(p.x);
    var row: f32 = floor(p.y/12.0);
    var lane: f32 = max(0.0,floor((abs(p.x)-14.0)/10.0));
    for (var j: i32 = -1; j <= 1; j++) {
        for (var i: i32 = -1; i <= 1; i++) {
            var u: f32 = lane+f32(i);
            if (u < 0.0) { continue; }
            var v: f32 = row+f32(j);
            var id: f32 = 4.0*fract(v*0.25);
            var k: vec2f = vec2f((1.0+u)*side,id);
            var x: f32 = 18.1+10.0*u+5.711*hashCell(k);
            var z: f32 = (0.219+hashCell(k+vec2f(5.0))*0.511+v)*12.0;
            var h: f32 = -29.61+28.17*hashCell(k+vec2f(13.0))+u*2.01;
            var w: f32 = 2.1+3.11*hashCell(k+vec2f(131.0));
            s = crag(p,vec2f(x*side,z),w,h,s);
        }
    }
    s = crag(p,vec2f(-12.71,9.71),4.831,2.79,s);
    s = crag(p,vec2f(-11.47,16.13),2.491,-11.3,s);
    s = crag(p,vec2f(-14.51,24.19),3.117,-7.9,s);
    s = crag(p,vec2f(-15.71,38.11),4.91,-14.3,s);
    s = crag(p,vec2f(12.117,17.11),3.71,-16.31,s);
    s = crag(p,vec2f(15.1,38.0),4.39,-6.91,s);
    s = crag(p,vec2f(10.39,43.0),2.91,-11.1,s);
    s = crag(p,vec2f(1.71,6.51),2.37,-24.1,s);
    s = crag(p,vec2f(-3.11,29.11),2.17,-16.91,s);
    s = crag(p,vec2f(0.0,34.0),4.173,-13.631,s);
    p.y = abs(p.y-24.0);
    p.x += 0.41*p.y;
    var grit: f32 = fbm(p*2.33);
    var lobe: f32 = fbm(p*0.517+vec2f(17.0));
    var d: f32 = s.x+(1.271+0.421*uniforms.overgrowth)*(lobe-0.51)+0.913*(grit-0.511);
    var h: f32 = s.y+6.311*(lobe-0.491)+1.913*(grit-0.517)-1.1*max(0.0,s.x+0.57);
    var base: vec2f = pixel*0.09375-vec2f(48.0,34.0);
    var apron: f32 = 1.0-smoothstep(1.71,3.91,length(base));
    var pad: f32 = 1.0-smoothstep(0.491,1.871,length(base-vec2f(15.1,4.0)));
    h = mix(h,-13.141+0.11*grit,apron);
    h = mix(h,-6.711+0.09*grit,pad);
    return vec4f(d,h,grit,lobe);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

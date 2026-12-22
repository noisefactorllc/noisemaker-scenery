// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    erosion: f32,
    vents: f32,
    current: f32,
    plumes: f32,
    sunlight: f32,
    focus: f32,
    snow: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sq(a: f32) -> f32 { return a*a; }

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn seabed(p: vec2f) -> vec4f {
    var g: vec2f = vec2f(383.5+p.x/(0.0123+0.0041*p.y),log(0.5*(p.y+3.1))/0.00489-0.5);
    g = clamp(g,vec2f(0.0),vec2f(766.99,702.99));
    var a: vec2i = vec2i(floor(g));
    var f: vec2f = fract(g);
    var lo: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn draw(pixel: vec2f) -> vec4f {
    var i: f32 = floor(pixel.y);
    var a: f32 = hashCell(vec2f(i,8.0));
    var b: f32 = hashCell(vec2f(i,99.0));
    var c: f32 = hashCell(vec2f(i,75.0));
    var t: f32 = tau();
    var side: f32 = 4.0*fract(i*0.5)-1.0;
    if (i < 192.0) {
        var z: f32 = 2.471+sq(a)*15.41;
        var x: f32 = side*(1.381+0.43*b+0.61*c+0.1*z);
        if (side < 0.0) { x = x-0.31*z+0.631; }
        if (i < 18.0) { z = 1.39+1.62*b; x = side*(1.129+0.689*c+0.059*z); }
        if (i == 0.0) { z = 1.291; x = -1.101; }
        if (i == 2.0) { z = 1.117; x = -1.31; }
        if (i == 4.0) { z = 1.493; x = -1.499; }
        if (i == 6.0) { z = 1.843; x = -1.613; }
        if (i > 34.0) { z += 1.31; }
        if (side > 0.0 && z < 5.041) { x += 0.947; }
        var root: vec3f = vec3f(x,seabed(vec2f(x,z)).x-0.046,z);
        var r: f32 = 0.083+0.063*c;
        var h: f32 = 0.097+0.247*b+0.171*a;
        if (i < 7.0) { h = 0.297+0.131*a; r = 0.173+0.047*b; }
        if (i == 8.0 || i == 10.0) { x = -1.261-0.61*b; z = 1.53+0.149*c; h = 0.543; r = 0.201; }
        if (i == 12.0 || i == 14.0) { x = -0.843-0.231*b; z = 1.191+0.23*c; h = 0.143; r = 0.193; }
        h *= 0.77+0.27*c;
        if (side>0.0 || z>3.7) { h *= 0.693; }
        var tip: vec3f = root+vec3f(0.226*(c-0.5)-0.137*side+uniforms.current*0.11*sin(2.0*t+x+z),h,0.11*sin(41.17*b));
        if (pixel.x < 1.0) { return vec4f(root,0.238*r); }
        return vec4f(tip,r);
    }
    if (i < 480.0) {
        var r: f32 = 0.414+2.454*sq(a);
        var phase: f32 = 86.017*b+2.91*a;
        var angle: f32 = phase+t+0.227*sin(phase+2.0*t);
        var y: f32 = 4.171+0.501*r*sin(angle)+0.229*(c-0.5);
        var x: f32 = 5.631+r*cos(angle);
        var z: f32 = 12.283+0.361*r*sin(angle)+0.573*(b-0.5);
        var axis: vec3f = normalize(vec3f(-sin(angle),0.597*cos(angle),0.361*cos(angle)));
        var size: f32 = 0.071+0.153*c;
        var center: vec3f = vec3f(x,y,z);
        if (pixel.x < 1.0) { return vec4f(center-axis*size,size); }
        return vec4f(center+axis*size,size);
    }
    var j: f32 = floor((i-480.0)/6.0);
    var z: f32 = 9.71+2.67*j;
    var group: f32 = 4.0*fract(0.5*j)-1.0;
    var x: f32 = group*(5.071+z*0.163+1.973*hashCell(vec2f(j,16.0)));
    x += 2.13*(c-0.5);
    if (j == 0.0) { x = -6.517+1.14*(a-0.5); }
    if (j == 1.0) { x = 9.731+0.714*(a-0.5); }
    var h: f32 = (0.91+4.41*b)*uniforms.vents;
    if (fract((i-480.0)/6.0) < 0.01) { h = (2.97+2.391*c)*uniforms.vents; }
    var start: vec3f = vec3f(x,-1.51,z+2.41*(a-0.5));
    var end: vec3f = start+vec3f(0.417*(b-0.5),1.511+h,0.0);
    if (pixel.x < 1.0) { return vec4f(start,0.173+0.537*a); }
    return vec4f(end,0.087+0.097*c);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

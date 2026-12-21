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
    wind: f32,
    ember: f32,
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
fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.823*(uniforms.travel-0.5)+0.127*sin(phase),0.933+0.274*uniforms.altitude+0.21*sq(uniforms.approach),1.071*(uniforms.approach-0.5));
}


// A terrain slice for each camera bearing. The fire front follows a
// saddle on the middle ridge, with folded gullies facing the viewer.
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn draw(pixel: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var z: f32 = 8.5+(pixel.y-0.5)*0.33;
    var x: f32 = eye.x+(pixel.x-640.0)/424.0*(z-eye.z);
    var p: vec2f = vec2f(x,z);
    var swell: f32 = noise2(p*0.17);
    var hill: f32 = fbm(p*vec2f(0.133,0.173)+vec2f(0.38*swell));
    var twist: f32 = 1.29*hill+0.36*noise2(p*0.937);
    var r: f32 = abs(noise2(vec2f(0.78*x+z*0.47,0.29*z)+vec2f(0.94*hill))*2.0-1.0);
    var b: f32 = 1.0-abs(2.0*noise2(p*vec2f(2.11,0.83)+vec2f(r*0.473))-1.0);
    var gully: f32 = sq(b)*0.17+0.46*sq(r)+hill*0.38;
    var prom: f32 = smoothstep(0.073,0.48,abs(x)/z);
    var fold: f32 = 1.09+0.43*sin(0.37*x-0.17)+0.21*cos(0.149*x)+0.36*hill;
    var saddle: f32 = 32.7+2.61*sin(0.19*x)-3.71*hill;
    var middle: f32 = 3.03+0.46*sin(0.237*x-0.23)+0.53*hill+0.26*swell;
    var hilltop: f32 = 4.56+4.91*prom+1.56*sin(0.163*x-1.76)+1.04*hill;
    var crest: f32 = fold*bell((z-19.1+2.7*twist)/5.34);
    crest = max(crest,middle*bell((z-saddle)/6.91));
    crest = max(crest,hilltop*bell((z-59.7+4.0*sin(0.126*x)+1.5*hill)/13.27));
    var height: f32 = 0.31+crest+0.69*hill+gully*0.89-1.18;
    var activeFire: f32 = noise2(vec2f(0.409*x,0.394*z));
    var line: f32 = saddle-1.83+0.72*hill+0.36*twist;
    var hot: f32 = bell((z-line)*1.89)*smoothstep(0.537,0.877,activeFire);
    hot = max(hot,bell((z-line)*1.31)*0.86*bell((x-4.2)*0.483)*smoothstep(0.28,0.61,noise2(vec2f(1.91*x,12.7))));
    var grit: f32 = noise2(p*vec2f(2.71,1.27));
    height += 0.195*sq(grit)*smoothstep(43.0,56.0,z);
    return vec4f(height,hot,hill,gully);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

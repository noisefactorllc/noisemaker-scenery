// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fill: f32,
    pressure: f32,
    lamps: f32,
    weather: f32,
    focus: f32,
    motes: f32,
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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn tide() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn level() -> f32 { return -0.291+0.761*uniforms.fill+0.037*sin(2.0*tide()); }

fn camera() -> vec3f {
    var t: f32 = tide();
    return vec3f(-2.465+0.876*(uniforms.travel-0.5)+0.171*cos(t),1.916+0.487*(uniforms.altitude-0.5),0.43+1.549*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var narrow: f32 = 1.0-smoothstep(0.69,1.31,uniforms.resolution.x/uniforms.resolution.y);
    var screen: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.271);
    var yz: vec2f = turn(vec2f(screen.y,1.024-0.031*narrow),-0.004+0.031*sin(tide()));
    var xz: vec2f = turn(vec2f(screen.x,yz.y),-0.216-0.059*narrow+0.091*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,max(0.01,xz.y)));
}

// Logarithmic radial spacing preserves detail in the nearer glens.
fn ridgeDistance(row: f32) -> f32 { return 13.0*exp2(row/47.0); }
fn compass(col: f32) -> vec2f {
    var a: f32 = (col-895.5)*(3.144/1792.0);
    return vec2f(sin(a),cos(a));
}
// Sample the glen in the ground plane. Sharp ridgelines alternate
// with saddles that descend toward the glow at the head of the lock.
fn draw(pixel: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var r: f32 = ridgeDistance(floor(pixel.y));
    var p: vec2f = eye.xz+r*compass(floor(pixel.x));
    var depth: f32 = length(p);
    var q: vec2f = p*vec2f(0.027,0.034)+vec2f(57.31,19.79);
    var gran: f32 = 0.0;
    var detail: f32 = 0.0;
    var gain: f32 = 1.0;
    var amplitude: f32 = 0.56;
    for (var i: i32 = 0; i < 6; i++) {
        var a: f32 = noise2(q);
        var crest: f32 = 1.0-abs(2.0*a-1.0);
        gran += amplitude*gain*sq(crest);
        detail += amplitude*a;
        q = vec2f(1.83*q.x+1.07*q.y,1.83*q.y-1.07*q.x)+vec2f(12.41,3.731);
        gain = sat(1.38*crest);
        amplitude *= 0.493;
    }
    var passDir: f32 = p.x/depth;
    var gap: f32 = bell((passDir-0.427+0.053*cos(p.y*0.187))*6.45);
    var highlands: f32 = smoothstep(22.0,151.0,depth);
    var slope: f32 = 0.16+0.079*highlands+0.091*gran+0.053*detail-0.076*gap;
    var knoll: f32 = 0.026*sin(0.187*p.y+0.081*p.x)+0.018*cos(0.29*p.y-0.067*p.x);
    var mass: f32 = slope+knoll+0.042*bell((passDir-0.119)*5.87);
    var h: f32 = mass*depth;
    return vec4f((h-eye.y)/r,h,highlands,detail);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

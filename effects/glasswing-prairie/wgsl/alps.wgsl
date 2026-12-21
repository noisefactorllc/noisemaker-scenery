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
    gust: f32,
    furl: f32,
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

const TAU: f32 = 6.28318530718;
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn sun() -> vec3f { return normalize(vec3f(0.136,0.135,1.0)); }

// Rise from behind the nearest inflorescence into the passing gust.
fn camera() -> vec3f {
    var t: f32 = TAU*fract(uniforms.time);
    var lean: f32 = 0.42*(uniforms.travel-0.5);
    return vec3f(lean,1.69+0.48*(uniforms.altitude-0.5)+0.156*sin(t),0.49*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var phase: f32 = TAU*fract(uniforms.time);
    var portrait: f32 = 1.0-smoothstep(0.65,1.4,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    film = turn(film,0.018*uniforms.gust*cos(phase));
    var pitch: f32 = 0.142+0.047*sin(phase)+0.128*(uniforms.altitude-0.5);
    var yz: vec2f = turn(vec2f(film.y,0.983),pitch);
    var xz: vec2f = turn(vec2f(film.x,yz.y),-0.086*(0.5-uniforms.travel)-0.245*portrait);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
// Logarithmic radial slices allocate comparable projected resolution
// to the close pasture and to the glaciated peaks behind it.
fn ridgeDistance(row: f32) -> f32 { return 13.0*exp2(row/47.0); }
fn compass(col: f32) -> vec2f {
    var a: f32 = (col-895.5)*(3.144/1792.0);
    return vec2f(sin(a),cos(a));
}
fn draw(pixel: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var radius: f32 = ridgeDistance(floor(pixel.y));
    var p: vec2f = eye.xz+radius*compass(floor(pixel.x));
    var h: f32 = 0.0;
    var stone: f32 = smoothstep(69.0,109.0,length(p));
    var cut: f32 = 0.0;
    if (stone < 1.0) {
        var hummocks: f32 = fbm(0.046*p+vec2f(71.3,32.6));
        var rolling: f32 = 0.037*sin(0.106*p.x+0.236*p.y)+0.024*cos(0.18*p.x-0.158*p.y);
        h = length(p)*(rolling+0.11*hummocks-0.031)-1.49;
        h -= 2.83*bell((p.x-0.167*p.y-6.0*sin(p.y*0.082))*0.067);
        cut = hummocks;
    }
    if (stone > 0.0) {
        var granite: f32 = 0.0;
        var amp: f32 = 1.0;
        var strength: f32 = 0.53;
        var q: vec2f = p*vec2f(0.038,0.028)+vec2f(8.17,13.5);
        for (var j: i32 = 0; j < 6; j++) {
            var crest: f32 = 1.0-abs(2.0*noise2(q)-1.0);
            granite += strength*amp*crest*crest;
            amp = sat(1.56*crest);
            strength *= 0.471;
            q = vec2f(1.81*q.x-1.04*q.y,1.04*q.x+1.81*q.y)+vec2f(17.27,9.67);
        }
        var mountain: f32 = 0.066+0.077*granite;
        var shoulder: f32 = max(0.0,0.094-0.0034*abs(p.x+49.0)-0.0039*abs(p.y-125.0));
        mountain += shoulder+0.021*bell((p.x-68.0)*0.053)*bell((p.y-122.0)*0.039);
        mountain *= 1.0-0.221*bell(4.78*(p.x/length(p)-0.136));
        mountain *= 1.0-0.251*smoothstep(0.15,0.454,p.x/length(p));
        mountain *= 0.84+0.185*cos(0.079*p.y+0.034*p.x);
        h = mix(h,length(p)*mountain,stone);
        cut = mix(cut,granite,stone);
    }
    return vec4f((h-eye.y)/radius,h,stone,cut);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

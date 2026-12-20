// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    icebergs: f32,
    glacierBlue: f32,
    ripples: f32,
    twilight: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var grainTex: texture_2d<f32>;

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn mineral(p: vec2f) -> vec4f {
    var q: vec2f = abs(fract(p*0.5)*2.0-vec2f(1.0));
    return textureLoad(grainTex,vec2i(q*575.99),0);
}

// A high layer of wind-streaked cirrus. Integrate optical thickness
// and sample the same layer toward the low sun for shadowing.
fn vapour(p: vec3f) -> f32 {
    var q: vec2f = vec2f(0.59,0.27)+p.xz*vec2f(0.046,0.034)+vec2f(0.03,0.17)*p.y;
    var broad: f32 = mineral(q).x;
    var striae: f32 = mineral(q*3.111+vec2f(0.19*broad)).x;
    return sat(3.12*(0.57*broad+0.43*striae-0.391)-1.11*sq(p.y-1.17));
}

fn draw(pixel: vec2f) -> vec4f {
    var az: f32 = (pixel.x/1024.0-0.5)*2.24-0.479;
    var y: f32 = sq(pixel.y/256.0);
    var rd: vec3f = vec3f(sin(az)*sqrt(1.0-y*y),y,cos(az)*sqrt(1.0-y*y));
    var sun: vec3f = normalize(vec3f(-0.883,0.055,0.469));
    var mu: f32 = sat(dot(rd,sun));
    var slit: f32 = bell((az+1.111)*1.479);
    var strength: f32 = (0.159+1.51*uniforms.twilight);
    var gold: vec3f = vec3f(1.0,0.537,0.319)*strength;
    var sky: vec3f = mix(vec3f(0.023,0.066,0.131),vec3f(0.156,0.213,0.323),exp(-5.71*y));
    sky += gold*slit*(0.039+0.897*exp(-5.93*y))*bell(4.53*(y-0.113));
    var trans: f32 = 1.0;
    var scatter: vec3f = vec3f(0.0);
    var t: f32 = phase();
    var stepSize: f32 = 0.142/(0.042+y);
    var forward: f32 = 0.087/pow(1.49-1.4*mu,1.5);
    for (var k: i32 = 0; k<9; k++) {
        var h: f32 = 0.541+0.142*f32(k);
        var p: vec3f = vec3f(rd.x*h/(y+0.042)+1.071*cos(t),h,rd.z*h/(y+0.042)+0.47*sin(t));
        var d: f32 = vapour(p);
        if (d<=0.0) { continue; }
        var vis: f32 = exp(-2.31*vapour(p+sun*1.61)-0.87*d);
        var opacity: f32 = 1.0-exp(-d*stepSize*0.479);
        var fill: vec3f = vec3f(0.053,0.087,0.143)*(0.71+vis);
        var warm: vec3f = gold*(0.161*slit+forward*(0.131+0.681*vis));
        scatter += (fill+warm)*trans*opacity;
        trans *= 1.0-opacity;
    }
    return vec4f(scatter+sky*trans,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

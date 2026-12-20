// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    surf: f32,
    foam: f32,
    basalt: f32,
    horizonGlow: f32,
    mist: f32,
    exposure: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var grainTex: texture_2d<f32>;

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

fn mineral(p: vec2f) -> vec4f {
    var q: vec2f = abs(fract(p*0.5)*2.0-vec2f(1.0));
    return textureLoad(grainTex,vec2i(q*575.99),0);
}

fn deck(p: vec3f) -> f32 {
    var q: vec2f = vec2f(0.58,0.29)+p.xz*0.092+vec2f(-0.13,0.31)*p.y;
    var warp: f32 = mineral(q).x;
    var d: f32 = mineral(q*2.93+vec2f(0.0,0.71*warp)).x;
    return sat(3.21*(0.68*warp+0.32*d-0.401)+0.23-1.17*sq(p.y-1.49));
}

// A storm deck lit from the sea. Advect the density, probe into the sun
// for self-shadow, and accumulate single scattering front to back.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var az: f32 = (pixel.x/576.0-0.5)*3.6;
    var el: f32 = pixel.y/208.0;
    var rd: vec3f = vec3f(sin(az)*sqrt(1.0-el*el),el,cos(az)*sqrt(1.0-el*el));
    var sun: vec3f = normalize(vec3f(0.639,0.022,1.0));
    var mu: f32 = sat(dot(sun,rd));
    var glow: f32 = 0.36+0.94*uniforms.horizonGlow;
    var slit: f32 = exp(-sq((az-0.569)*5.21));
    var rayleigh: f32 = 1.0-exp(-5.1*el);
    var sky: vec3f = mix(vec3f(0.271,0.349,0.486),vec3f(0.087,0.148,0.259),rayleigh);
    sky += glow*vec3f(0.988,0.384,0.047)*slit*exp(-el*9.17);
    sky += glow*vec3f(3.371,1.651,0.197)*slit*exp(-sq((el-0.021)*113.0));
    var tau: f32 = 1.0;
    var clouds: vec3f = vec3f(0.0);
    var range: f32 = 1.68/(0.101+el);
    var origin: vec3f = vec3f(0.61*sin(t),0.0,0.32*cos(t));
    var phase: f32 = 0.067/pow(1.4489-1.34*mu,1.5);
    for (var i: i32 = 0; i<12; i++) {
        var s: f32 = (f32(i)+0.5)/12.0;
        var distance: f32 = (0.571+1.68*s)/(el+0.061);
        var q: vec3f = rd*distance+origin;
        q.y += 0.019*distance;
        var rho: f32 = deck(q);
        if (rho<=0.0) { continue; }
        var d: f32 = 0.68*deck(q+sun*0.27)+0.32*deck(q+sun*0.74);
        var light: f32 = exp(-4.21*d-0.73*rho);
        var stepA: f32 = 1.0-exp(-rho*range*0.43);
        var ambient: vec3f = mix(vec3f(0.136,0.173,0.24),vec3f(0.44,0.559,0.723),sat(0.38+0.77*(q.y-1.21)-0.42*rho));
        var gold: vec3f = glow*vec3f(1.0,0.549,0.216)*(0.019+0.32*phase)*light*(0.183+slit);
        var local: vec3f = ambient+gold+vec3f(0.081,0.122,0.197)*light;
        clouds += tau*stepA*local;
        tau *= 1.0-stepA;
        if (tau<0.01) { break; }
    }
    var cloudMask: f32 = smoothstep(0.008,0.016+0.034*slit,el);
    return vec4f(mix(sky,clouds+tau*sky,cloudMask),1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    surf: f32,
    sheen: f32,
    twilight: f32,
    incandescence: f32,
    steam: f32,
    ejecta: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var seaTex: texture_2d<f32>;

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

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cycle(s: f32) -> f32 { return 24.0*fract(s/24.0+0.5)-12.0; }
fn cp(q: f32) -> f32 { return 6.28318530718*fract(q/24.0); }
fn camera() -> vec3f {
    var t: f32 = wave();
    var coast: f32 = fract(uniforms.travel);
    return vec3f(3.173+2.471*(uniforms.approach-0.5)+0.237*cos(2.0*t),3.321+1.421*uniforms.altitude,24.0*fract(coast+0.6041666667));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var tall: f32 = 1.0-smoothstep(0.61,1.51,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.217*uniforms.resolution.x);
    p = turn(p,0.0071*sin(t*2.0+1.61));
    var yz: vec2f = turn(vec2f(p.y,1.031-0.207*tall),0.217+0.071*tall+0.073*(uniforms.altitude-0.5)+0.019*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.137+0.071*tall+0.271*(uniforms.approach-0.5)+0.071*sin(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn impact(id: f32) -> vec2f {
    if (id < 0.5) { return vec2f(0.77,3.19); }
    if (id < 1.5) { return vec2f(3.671,5.89); }
    if (id < 2.5) { return vec2f(0.411,15.51); }
    return vec2f(3.511,18.11);
}
fn coastline(z: f32) -> f32 {
    var a: f32 = cp(z);
    return 2.237+2.291*cos(2.0*a-4.189)+0.319*sin(7.0*a+1.73)+0.139*cos(a*19.0+0.71);
}

// The spatter launches from the same mouths as the steam.
fn draw(pixel: vec2f) -> vec4f {
    var id: f32 = floor(pixel.x);
    var k: f32 = floor(id/160.0);
    var mouth: vec2f = impact(k);
    var eye: vec3f = camera();
    var z: f32 = 24.0*fract((mouth.y-eye.z+3.0)/24.0)-3.0;
    var a: f32 = hashCell(vec2f(id,17.0));
    var b: f32 = hashCell(vec2f(id,23.0));
    var c: f32 = hashCell(vec2f(id,61.0));
    var angle: f32 = 6.2831853*c;
    var life: f32 = fract(a+(5.0+floor(5.0*b))*fract(uniforms.time));
    // The wind strips the crests. Each droplet follows its own arc
    // above a fixed patch of the breaking wave.
    if (id>=640.0) {
        var key: f32 = floor((id-640.0)/32.0);
        var az: f32 = 24.0*hashCell(vec2f(key,7.0));
        var ax: f32 = coastline(az)+0.521+3.773*sq(hashCell(vec2f(key,213.0)));
        var samplePos: vec2f = vec2f(ax,az)+vec2f(0.491*(c-0.5),0.613*(b-0.5));
        var sea: vec4f = textureLoad(seaTex,vec2i(floor(fract(samplePos/24.0)*640.0)),0);
        var lift: f32 = (0.461+2.711*a*a)*(0.331+0.897*uniforms.surf);
        var rz: f32 = 24.0*fract((samplePos.y-eye.z+3.0)/24.0)-3.0;
        var breeze: f32 = 0.639-1.33*b;
        var drift: f32 = (0.211+0.63*uniforms.surf)*life;
        var seed: vec3f = vec3f(samplePos.x-eye.x,sea.x-eye.y,rz);
        var pos: vec3f = seed+vec3f(-drift,life*(1.0-life)*lift,drift*breeze);
        var cover: f32 = smoothstep(0.0,0.13,life)*(1.0-smoothstep(0.51,1.0,life));
        cover *= smoothstep(0.23,1.617,rz)*(1.0-smoothstep(11.0,18.0,rz));
        var crest: f32 = smoothstep(0.043,0.341,sea.r+0.193*sea.w);
        return vec4f(pos,cover*crest);
    }
    var push: f32 = 0.61+0.317*cos(wave()*5.0+1.91*k);
    var reach: f32 = 0.411+1.311*b;
    var up: f32 = 2.11+6.317*sq(hashCell(vec2f(id,71.0)))*push;
    var v: vec3f = vec3f(0.611+cos(angle)*reach,up,sin(angle)*reach-0.391);
    var p: vec3f = vec3f(mouth.x-eye.x+0.171+0.241*(a-0.5),0.11-eye.y,z-0.171);
    p += v*life-vec3f(0.0,(up+0.11)*life*life,0.0);
    var bright: f32 = smoothstep(0.0,0.071,life)*(1.0-smoothstep(0.53,1.0,life))*smoothstep(0.0,1.17,z)*(1.0-smoothstep(13.0,20.0,z));
    return vec4f(p,bright);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

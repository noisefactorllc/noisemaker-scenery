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
    draft: f32,
    flame: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var riceTex: texture_2d<f32>;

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
fn ridge(d: f32, w: f32) -> f32 { return exp(-sq(d/w)); }
fn flank(x: f32) -> f32 { return mix(-1.0,1.0,step(0.0,x)); }
fn safeUnit(p: vec3f) -> vec3f { return p*inverseSqrt(max(1.0e-12,dot(p,p))); }

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = clockPhase();
    return vec3f(0.774*(uniforms.travel-0.5),1.282+0.321*(uniforms.altitude-0.5)+0.066*sin(t),0.882*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var portrait: f32 = 1.0-smoothstep(0.631,1.466,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = turn((uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.131),0.013*sin(t*2.0));
    var yz: vec2f = turn(vec2f(p.y,0.961+0.04*portrait),-0.009+0.018*cos(t+0.1)+0.051*portrait);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.082*(uniforms.travel-0.5)+0.119*portrait);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
// Project a tight span of each parabolic leaf into a slope tile.
// The eye and its mirror each get exact 20-bit words per tile.
fn draw(pixel: vec2f) -> vec4f {
    var panel: i32 = i32(pixel.y)/96;
    var layer: i32 = panel%2;
    var eye: vec3f = camera();
    if (panel>=2) { eye.y = -eye.y; }
    var lo: vec2f = (floor(pixel)-vec2f(64.0,48.0+96.0*f32(panel)))/vec2f(32.0,48.0);
    var hi: vec2f = lo+vec2f(0.03125,0.020833334);
    var words: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane < 4; lane++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 20; j++) {
            var i: i32 = layer*80+lane*20+j;
            var a: vec4f = textureLoad(riceTex,vec2i(0,i),0);
            var b: vec4f = textureLoad(riceTex,vec2i(1,i),0);
            var p: vec3f = a.xyz-eye;
            var r: f32 = a.w*1.29+0.004;
            var low: f32 = min(p.x-lo.x*p.z,p.x+b.x-lo.x*(p.z+b.z));
            var high: f32 = max(p.x-hi.x*p.z,p.x+b.x-hi.x*(p.z+b.z));
            if (low>r+0.03125*max(p.z,p.z+b.z) || high< -r-0.03125*max(p.z,p.z+b.z)) { continue; }
            var v: f32 = b.y-lo.y*b.z;
            var u: f32 = sat(0.5*v/b.w);
            var peak: f32 = p.y-lo.y*p.z+u*(v-u*b.w);
            var foot: f32 = p.y-hi.y*p.z+min(0.0,b.y-b.w-hi.y*b.z);
            if (peak>=-r && foot<=r) { bits = bits | (1u<<u32(j)); }
        }
        words[lane] = f32(bits);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

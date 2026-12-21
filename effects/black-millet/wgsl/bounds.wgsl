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
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var grainsTex: texture_2d<f32>;

fn sq(a: f32) -> f32 { return a*a; }

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.823*(uniforms.travel-0.5)+0.127*sin(phase),0.933+0.274*uniforms.altitude+0.21*sq(uniforms.approach),1.071*(uniforms.approach-0.5));
}

// Clip the hull, including the kernel fan, against the eye plane.
// A nearby stem can still lie entirely outside the film.
fn closeUp(a: vec3f, b: vec3f, c: vec3f, radius: f32) -> vec4f {
    var lo: vec3f = min(a,min(b,c))-vec3f(radius);
    var hi: vec3f = max(a,max(b,c))+vec3f(radius);
    if (hi.z<0.0001) { return vec4f(100.0,100.0,-100.0,-100.0); }
    var z: f32 = max(0.0001,lo.z);
    var lower: vec2f = min(lo.xy/z,lo.xy/hi.z);
    var upper: vec2f = max(hi.xy/z,hi.xy/hi.z);
    return vec4f(lower-vec2f(0.013),upper+vec2f(0.013));
}

// Project the control hull into ray slope coordinates. All stems lean
// into the wind independently, so bounds follow their live endpoints.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.y);
    var eye: vec3f = camera();
    var a: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var b: vec3f = textureLoad(poseTex,vec2i(1,i),0).xyz-eye;
    var c: vec3f = textureLoad(poseTex,vec2i(2,i),0).xyz-eye;
    var p: vec3f = a.xyz-eye;
    var z: f32 = min(p.z,min(b.z,c.z));
    var r: f32 = 1.18*a.w;
    if (i%4==1) { r = 4.93*a.w; }
    if (z<0.11) { return closeUp(p,b,c,r); }
    var l: vec2f = min(min(p.xy/p.z,b.xy/b.z),c.xy/c.z);
    var h: vec2f = max(max(p.xy/p.z,b.xy/b.z),c.xy/c.z);
    var pad: f32 = a.w;
    if (i%4==1) {
        // A sphere large enough for a whole foreground awn overfills
        // the tile set. Project its moving end points explicitly.
        if (i<273) {
            for (var j: i32 = 0; j<72; j++) {
                for (var k: i32 = 0; k<3; k++) {
                    if (k==2 && i>=48) { continue; }
                    var seed: vec3f = textureLoad(grainsTex,vec2i(3*j+k,i/4),0).xyz-eye;
                    if (seed.z<=0.11) { return closeUp(p,b,c,r); }
                    l = min(l,seed.xy/seed.z);
                    h = max(h,seed.xy/seed.z);
                    z = min(z,seed.z);
                }
            }
        } else { pad *= 1.42; }
    }
    if (i%4>=2) { pad *= 1.17; }
    var extra: vec2f = vec2f(0.0035)+(vec2f(1.0)+max(abs(h),abs(l)))*(pad/max(0.0001,z-pad));
    return vec4f(l-extra,h+extra);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

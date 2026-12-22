// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    glide: f32,
    altitude: f32,
    sunrise: f32,
    mist: f32,
    ripples: f32,
    foliage: f32,
    clouds: f32,
    shimmer: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var orchardTex: texture_2d<f32>;

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn camera() -> vec3f {
    var t: f32 = season();
    return vec3f(3.71*(uniforms.glide-0.5)+0.27*sin(t),7.231+1.97*(uniforms.altitude-0.5)+0.107*cos(t),0.0);
}

// A horizontal mirror preserves azimuth. One set of angular bins covers
// both paths, even where the eye is reflected about a different level.
fn draw(pixel: vec2f) -> vec4f {
    var slope: f32 = (pixel.x-96.0)*(1.51/96.0);
    var g: i32 = i32(pixel.y)%3;
    var slice: i32 = i32(pixel.y)/3;
    var angle: f32 = (f32(slice)-0.5)*0.041-1.0;
    var eye: vec3f = camera();
    // Mirror rows index the virtual eye height and rising ray slope.
    // Intersect those bits with the all-elevations azimuth mask.
    if (slice>=33) {
        angle = pixel.x*0.007;
        eye.y = (f32(slice-33)+0.5)*0.5-10.0;
    }
    var result: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane<4; lane++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j<20; j++) {
            var k: i32 = g*80+lane*20+j;
            var plant: vec4f = textureLoad(orchardTex,vec2i(k,0),0);
            var radius: f32 = plant.w*0.591;
            var mid: f32 = 0.341*plant.w;
            var tall: f32 = 0.571*plant.w;
            if (k<20) {
                radius = plant.w*0.633;
                mid = 0.671*plant.w;
                tall = 0.677*plant.w+0.139;
            }
            var d: f32 = plant.x-eye.x-plant.z*slope;
            var dy: f32 = plant.y+mid-eye.y-plant.z*angle;
            var band: f32 = tall+radius*(abs(angle)+0.021)+plant.z*0.021+0.001;
            if (slice>=33) {
                var r: f32 = tall+0.251+plant.z*0.00351+radius*(angle+0.00351);
                if (abs(dy)<r) { bits = bits | (1u<<u32(j)); }
                continue;
            }
            if ((slice==0 || abs(dy)<band) && abs(d)<=radius*(0.009+sqrt(1.0+slope*slope))+plant.z*0.008) { bits = bits | (1u<<u32(j)); }
        }
        result[lane] = f32(bits);
    }
    return result;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

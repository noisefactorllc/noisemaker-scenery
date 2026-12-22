// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fan: f32,
    sunrise: f32,
    luster: f32,
    chop: f32,
    salinity: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var boundsTex: texture_2d<f32>;

fn sq(a: f32) -> f32 { return a*a; }
fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(2.32*(uniforms.travel-0.5)+0.62*sin(phase*2.0),0.54+0.88*uniforms.altitude+0.32*sq(sin(phase)),4.22*(uniforms.approach-0.5));

}

fn sun() -> vec3f { return normalize(vec3f(0.234,0.042+0.137*uniforms.sunrise,1.0)); }
// Tile the direct view, its reflection and the parallel shadow projection.
// Reject an AABB only if it lies wholly beyond a separating plane.
fn draw(pixel: vec2f) -> vec4f {
    var solar: bool = pixel.y>=128.0;
    var groupId: i32 = i32(pixel.x)/96;
    var eye: vec3f = camera();
    if (pixel.y>=64.0) { eye.y = -eye.y; }
    if (solar) { eye = vec3f(0.0); }
    var grid: vec2f = vec2f(48.0,32.0);
    var tile: vec2f = floor(pixel)-vec2f(f32(groupId)*96.0,64.0*floor(pixel.y/64.0));
    var lo: vec2f = tile/grid-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0)/grid;
    var low: vec2f = vec2f(1.0)-abs(lo);
    var high: vec2f = vec2f(1.0)-abs(hi);
    var words: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane<4; lane++) {
        var mask: u32 = 0u;
        for (var k: i32 = 0; k<24; k++) {
            var j: i32 = 96*groupId+lane*24+k;
            var center: vec3f = textureLoad(boundsTex,vec2i(0,j),0).xyz-eye;
            var ext: vec3f = textureLoad(boundsTex,vec2i(1,j),0).xyz;
            if (solar) {
                var tilt: vec2f = sun().xy/sun().z;
                var pos: vec2f = center.xy-tilt*center.z;
                var reach: vec2f = ext.xy+abs(tilt)*ext.z;
                var diff: vec2f = abs(pos-(tile+vec2f(0.5)-vec2f(32.0,16.0))*0.616)-reach;
                if (max(diff.x,diff.y)<0.313) { mask = mask | (1u<<u32(k)); }
                continue;
            }
            if (pixel.y>=64.0) { ext += vec3f(0.37); }
            if (center.z+ext.z< -0.001) { continue; }
            var left: vec2f = (center.xy+ext.xy)*low-center.z*lo+abs(lo)*ext.z;
            var right: vec2f = center.z*hi+abs(hi)*ext.z-(center.xy-ext.xy)*high;
            if (min(min(left.x,left.y),min(right.x,right.y))> -0.001) {
                mask = mask | (1u<<u32(k));
            }
        }
        words[lane] = f32(mask);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    mist: f32,
    foliage: f32,
    water: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var peakTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }

// Gently meandering coastal redwood ravine creek centerline.
fn creekCenterX(pzLin: f32) -> f32 {
    var a: f32 = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.

// Project the same crown openings onto the understory and onto the
// suspended droplets. Follow the light path rather than the view plane.

// Fixed tree lines beyond the ravine. Reproject the same canopy from
// the water hit so its reflected crowns track the moving viewpoint.

// Square timbers, through-bolted sway braces and low stone footings.

// A single stem position for bark and crown, including the deck clearing.

// Trace towering furrowed coastal redwood trunks flanking the ravine.

// Sample both layers on the same footprint for the wet contact line.

// Solve the rib curvature in the local frond frame. Invert the oblique
// leaflet pitch so the mask and venation track the very same pinna.

fn camera() -> vec3f {
    var t: f32 = TAU*fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.travel)*PERIOD_Z;
    var swayX: f32 = (sat(uniforms.drift)-0.5)*1.45+0.14*sin(t);
    var altY: f32 = 1.27+(sat(uniforms.altitude)-0.5)*0.75+0.04*cos(2.0*t);
    return vec3f(creekCenterX(zScroll)+swayX,altY,zScroll);
}
// Bound a pencil of forward rays against the exact tile maxima. All
// columns between the two extreme slopes are included at both faces.
fn draw(pixel: vec2f) -> vec4f {
    var o: vec3f = camera();
    var sx: vec2f = (vec2f(pixel.x-192.0)+vec2f(-0.501,0.501))/120.0;
    var sy: vec4f = (pixel.y*4.0-130.01+vec4f(0.0,1.0,2.0,3.0))/128.0;
    var starts: vec4f = vec4f(0.0);
    var openRay: vec4f = vec4f(1.0);
    var lo: f32 = 0.0;
    var tile: i32 = i32(floor((o.z-0.015625)*4.0));
    for (var j: i32 = 0; j<137; j++) {
        var hi: f32 = f32(tile+j+1)*0.25+0.015625-o.z;
        var a: vec2f = sx*lo;
        var b: vec2f = sx*hi;
        var start: i32 = i32(floor(4.0*(o.x+min(a.x,b.x))+31.935));
        var endX: i32 = i32(floor(4.0*(o.x+max(a.y,b.y))+31.94));
        var upper: f32 = 0.014;
        var y: i32 = (tile+j+192)%96;
        for (var i: i32 = 0; i<5; i++) {
            if (start+i>endX) { break; }
            upper = max(upper,textureLoad(peakTex,vec2i(clamp(start+i,0,63),y),0).x);
        }
        var minY: vec4f = o.y+min(sy*lo,sy*hi);
        if (minY.w<=upper+0.0008) { break; }
        openRay *= step(vec4f(upper+0.0008),minY);
        starts = mix(starts,vec4f(hi),openRay);
        lo = hi;
        if (minY.x>7.71 && sy.x>=0.0) { starts = mix(starts,vec4f(35.0),openRay); break; }
    }
    return starts;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

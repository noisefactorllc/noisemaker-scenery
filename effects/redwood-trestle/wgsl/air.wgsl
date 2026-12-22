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

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2f(i.x, y0)), hash21(vec2f(i.x + 1.0, y0)), u.x),
        mix(hash21(vec2f(i.x, y1)), hash21(vec2f(i.x + 1.0, y1)), u.x),
        u.y
    );
}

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

fn camera() -> vec3f {
    var t: f32 = TAU*fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.travel)*PERIOD_Z;
    var swayX: f32 = (sat(uniforms.drift)-0.5)*1.45+0.14*sin(t);
    var altY: f32 = 1.27+(sat(uniforms.altitude)-0.5)*0.75+0.04*cos(2.0*t);
    return vec3f(creekCenterX(zScroll)+swayX,altY,zScroll);
}

// Prefix integrals of the sun shafts along the camera ray. The surface
// resolve still stops at the depth of each individual blade.
fn draw(uv: vec2f) -> vec4f {
    var res: vec2f = max(uniforms.resolution, vec2f(1.0));
    var film: vec2f = (uv - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    var t: f32 = fract(uniforms.time) * TAU;
    var zScroll: f32 = fract(uniforms.travel) * PERIOD_Z;

    var swayX: f32 = (sat(uniforms.drift) - 0.5) * 1.45 + 0.14 * sin(t);
    var eye: vec3f = camera();
    var lookAt: vec3f = vec3f(creekCenterX(zScroll + 14.0) + swayX * 0.25, 2.77 + (sat(uniforms.altitude) - 0.5) * 0.35, 16.0+zScroll);
    var fwd: vec3f = normalize(lookAt - eye);
    var right: vec3f = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    var up: vec3f = cross(fwd, right);
    var ray: vec3f = normalize(fwd * 1.084 + right * film.x + up * film.y);

    var sunDir: vec3f = normalize(vec3f(-0.34, 0.558, 0.79));

    var layers: vec4f = vec4f(0.0);
    var scatter: f32 = 0.0;
    for (var k: i32 = 0; k<12; k++) {
        var a: f32 = f32(k)*1.91;
        var width: f32 = 1.91;
        var p: vec3f = eye+ray*(a+width*0.5);
        var s: vec2f = p.xz-p.y*sunDir.xz/sunDir.y;
        var gate: f32 = wrapMod(s.y-9.2,PERIOD_Z)-12.0;
        var dx: f32 = s.x-1.89;
        var envelope: f32 = exp(-0.49*dx*dx-0.064*gate*gate)*smoothstep(0.0,2.6,7.3-p.y);
        if (envelope<0.000001) { layers[k/3] = scatter; continue; }
        var shaft: f32 = noise2Z(vec2f(2.84*dx+0.14*sin(t),gate/3.0),8.0);
        var fine: f32 = noise2Z(vec2f(7.03*dx-0.091*cos(t),gate*0.25),6.0);
        scatter += envelope*(0.075+sq(0.62*shaft+0.38*fine))*width*smoothstep(0.0,1.45,p.y);
        layers[k/3] = scatter;
    }
    return layers;
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

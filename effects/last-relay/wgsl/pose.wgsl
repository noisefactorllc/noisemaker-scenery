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
    scan: f32,
    ion: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var landTex: texture_2d<f32>;

fn floorAt(p: vec2f) -> f32 {
    var px: vec2f = clamp(p / 0.125 + vec2f(255.5, 47.5), vec2f(0.0), vec2f(510.999, 510.999));
    var i: vec2i = vec2i(floor(px));
    var f: vec2f = fract(px);
    return mix(mix(textureLoad(landTex, i, 0).r, textureLoad(landTex, i + vec2i(1, 0), 0).r, f.x),
               mix(textureLoad(landTex, i + vec2i(0, 1), 0).r, textureLoad(landTex, i + vec2i(1, 1), 0).r, f.x), f.y);
}

fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var row: i32 = i32(floor(pixel.y));
    var d: i32 = row / 4;
    var slot: i32 = row - d * 4;

    var baseXZ: vec2f = vec2f(-5.45, 13.1);
    var radius: f32 = 4.25;
    var focal: f32 = 3.05;
    var plinthH: f32 = 2.90;
    var yawBase: f32 = 1.12;
    var elevBase: f32 = 0.60;
    var phase: f32 = 0.0;
    var side: f32 = 1.0;

    if (d == 1) {
        baseXZ = vec2f(-17.0, 24.5);
        radius = 2.95;
        focal = 2.15;
        plinthH = 2.55;
        yawBase = 1.02;
        elevBase = 0.68;
        phase = 1.25;
        side = 1.0;
    } else if (d == 2) {
        baseXZ = vec2f(-0.55, 29.0);
        radius = 2.65;
        focal = 1.95;
        plinthH = 2.40;
        yawBase = 0.94;
        elevBase = 0.72;
        phase = 2.45;
        side = 1.0;
    } else if (d == 3) {
        baseXZ = vec2f(6.55, 19.6);
        radius = 3.45;
        focal = 2.50;
        plinthH = 2.85;
        yawBase = 1.06;
        elevBase = 0.64;
        phase = 3.65;
        side = -1.0;
    } else if (d == 4) {
        baseXZ = vec2f(14.8, 30.2);
        radius = 2.80;
        focal = 2.05;
        plinthH = 2.50;
        yawBase = 1.16;
        elevBase = 0.70;
        phase = 4.85;
        side = -1.0;
    } else if (d == 5) {
        baseXZ = vec2f(25.4, 41.5);
        radius = 2.55;
        focal = 1.88;
        plinthH = 2.35;
        yawBase = 1.22;
        elevBase = 0.74;
        phase = 5.75;
        side = -1.0;
    }

    var groundY: f32 = floorAt(baseXZ);
    var scanShift: f32 = (uniforms.scan - 0.5);
    var elev: f32 = clamp(elevBase + 0.34 * scanShift + 0.14 * sin(t + phase) + 0.045 * cos(2.0 * t - phase), 0.32, 1.12);
    var yaw: f32 = yawBase + 0.18 * scanShift * side + 0.08 * cos(t + phase);

    var axis: vec3f = normalize(vec3f(sin(yaw) * cos(elev), sin(elev), -cos(yaw) * cos(elev)));
    var right: vec3f = normalize(cross(vec3f(0.0, 1.0, 0.0), axis));
    var pivot: vec3f = vec3f(baseXZ.x, groundY + plinthH + 0.42 * radius, baseXZ.y);
    var hub: vec3f = pivot + axis * (0.14 * radius);

    var boundCenter: vec3f = vec3f(baseXZ.x, groundY + plinthH * 0.55 + 0.45 * radius, baseXZ.y) + axis * (0.32 * radius);
    var boundRadius: f32 = max(plinthH * 0.78 + radius * 1.28, radius * 1.55 + focal * 0.48);

    if (slot == 0) { return vec4f(hub, radius); }
    if (slot == 1) { return vec4f(axis, focal); }
    if (slot == 2) { return vec4f(right, groundY); }
    return vec4f(boundCenter, boundRadius);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

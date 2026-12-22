// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    uplight: f32,
    brine: f32,
    mist: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var glowTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x)) * 1597334677u) ^ (u32(i32(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sq(x: f32) -> f32 { return x * x; }
fn turn(p: vec2f, a: f32) -> vec2f { return p * cos(a) + vec2f(-p.y, p.x) * sin(a); }

fn camera(t: f32) -> vec3f {
    var bob: f32 = 0.025 * sin(2.0 * t);
    return vec3f(0.55 * (uniforms.travel - 0.5), 1.62 + 0.48 * (uniforms.altitude - 0.5) + bob, 1.8 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f, t: f32) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    var yz: vec2f = turn(vec2f(film.y, 0.741), -(0.061 - 0.03 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.06 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c, vec3f(0.0));
    var peak: f32 = max(light.r, max(light.g, light.b));
    var y: f32 = dot(light, vec3f(0.24, 0.68, 0.08));
    var hot: f32 = smoothstep(1.35, 6.2, y);
    var x: vec3f = mix(light, vec3f(y), 0.22 * hot);
    var film: vec3f = x * (x + vec3f(0.038)) / (x * (x + vec3f(0.25)) + vec3f(0.32));
    var colorGain: vec3f = light * ((peak + 0.056) / (peak * (peak + 0.28) + 0.28));
    return sqrt(mix(film, colorGain, 0.24 - 0.17 * hot));
}

// Sparkling crystalline salt dust & damp mineral mist motes illuminated by amber and cyan floor sconces.
fn saltMotes(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    var uBoost: f32 = 0.45 + 0.85 * uniforms.uplight;
    for (var k: i32 = 0; k < 6; k++) {
        var fk: f32 = f32(k);
        var z: f32 = fk * 3.2 + 2.2;
        var dist: f32 = (z - eye.z) / max(0.08, ray.z);
        if (dist <= 0.45 || dist >= depth) { continue; }
        var p: vec2f = eye.xy + ray.xy * dist;
        if (abs(p.x) > 5.2 || p.y < 0.05 || p.y > 6.6) { continue; }
        var span: f32 = 0.62 + 0.035 * z;
        var flow: vec2f = (p - vec2f(0.34 * sin(t + z * 0.7), 0.24 * cos(2.0 * t + z * 0.5))) / span + vec2f(z * 11.0, fk * 4.3);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id, hashCell(cell + vec2f(7.0, 29.0)));
        var delta: vec2f = fract(flow) - vec2f(0.5) - (shift - vec2f(0.5)) * 0.64;
        delta += vec2f(sin(t * 2.0 + id * 39.0), cos(t + id * 61.0)) * 0.075;
        var blur: f32 = min(0.018, 0.0034 * abs(dist - (2.2 + 12.0 * uniforms.focus)));
        var rad: f32 = (0.0016 + 0.0024 * id + 0.38 * blur + dist * 0.00060) / span;
        var r: f32 = dot(delta, delta) / sq(rad);
        var glint: f32 = sq(0.45 + 0.55 * sin(2.0 * t + id * 57.0));
        var fade: f32 = smoothstep(0.45, 1.8, dist) * smoothstep(0.0, 0.55, depth - dist);
        var cyanMix: f32 = smoothstep(0.4, 0.85, 0.5 + 0.5 * sin(z * 0.65 + id * 3.0));
        var col: vec3f = mix(vec3f(2.25, 1.55, 0.85), vec3f(0.65, 1.55, 1.95), cyanMix) * uBoost;
        light += col * (exp(-r) + 0.07 * exp(-0.18 * r)) * fade * glint / (1.0 + blur * 55.0);
    }
    return light * uniforms.motes * 0.82;
}

fn sampleGlow(uv: vec2f) -> vec3f {
    var dims: vec2f = vec2f(textureDimensions(glowTex, 0));
    var xy: vec2f = clamp(uv * dims - vec2f(0.5), vec2f(0.0), dims - vec2f(1.001));
    var i: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var c00: vec3f = textureLoad(glowTex, i, 0).rgb;
    var c10: vec3f = textureLoad(glowTex, i + vec2i(1, 0), 0).rgb;
    var c01: vec3f = textureLoad(glowTex, i + vec2i(0, 1), 0).rgb;
    var c11: vec3f = textureLoad(glowTex, i + vec2i(1, 1), 0).rgb;
    return mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
}

fn draw(uv: vec2f) -> vec4f {
    var dims: vec2i = vec2i(textureDimensions(worldTex, 0));
    var pixel: vec2i = clamp(vec2i(uv * vec2f(dims)), vec2i(0), dims - vec2i(1));
    var scene: vec4f = textureLoad(worldTex, pixel, 0);
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var radiance: vec3f = scene.rgb + sampleGlow(uv) * 0.22;
    radiance += saltMotes(camera(t), viewRay(uv, t), scene.a, t);
    var grain: f32 = (hashCell(vec2f(pixel)) - 0.5) * 0.0065;
    return vec4f(clamp(expose(radiance) + vec3f(grain), vec3f(0.0), vec3f(1.0)), 1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

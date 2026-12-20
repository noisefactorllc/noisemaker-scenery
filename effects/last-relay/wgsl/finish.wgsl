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
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var glowTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x)) * 1597334677u) ^ (u32(i32(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn turn(p: vec2f, a: f32) -> vec2f { return p * cos(a) + vec2f(-p.y, p.x) * sin(a); }

fn camera() -> vec3f {
    return vec3f(-0.35 + 2.4 * (uniforms.travel - 0.5), 1.05 + 0.48 * (uniforms.altitude - 0.5), -2.05 + 2.2 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    var yz: vec2f = turn(vec2f(film.y, 1.01), -(0.202 - 0.035 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), 0.14 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c, vec3f(0.0));
    var peak: f32 = max(light.r, max(light.g, light.b));
    var y: f32 = dot(light, vec3f(0.24, 0.68, 0.08));
    var hot: f32 = smoothstep(1.35, 6.2, y);
    var x: vec3f = mix(light, vec3f(y), 0.24 * hot);
    var film: vec3f = x * (x + vec3f(0.038)) / (x * (x + vec3f(0.24)) + vec3f(0.32));
    var colorGain: vec3f = light * ((peak + 0.056) / (peak * (peak + 0.27) + 0.28));
    return sqrt(mix(film, colorGain, 0.24 - 0.18 * hot));
}

fn wrapMod(x: f32, m: f32) -> f32 {
    return x - m * floor(x / m);
}

fn stormRain(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var surge: f32 = pow(sat(0.46 + 0.54 * sin(t - 0.45) + 0.24 * sin(3.0 * t + 0.55)), 2.8);
    var flash: f32 = (0.35 + 0.65 * uniforms.ion) * (0.45 + 0.95 * surge);
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 6; k++) {
        var fk: f32 = f32(k);
        var z: f32 = fk * 2.85 + 1.95;
        var dist: f32 = (z - eye.z) / max(0.08, ray.z);
        if (dist <= 0.40 || dist >= depth) { continue; }
        var p: vec2f = eye.xy + ray.xy * dist;
        var span: f32 = 0.58 + 0.045 * z;
        var flow: vec2f = (p - vec2f(-0.20 * p.y + 0.12 * sin(t + z), -span * fract(uniforms.time) * 8.0)) / span + vec2f(z * 13.0, 0.0);
        var cell: vec2f = floor(flow);
        cell.y = wrapMod(cell.y, 8.0);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id, hashCell(cell + vec2f(5.0, 29.0)));
        var delta: vec2f = fract(flow) - vec2f(0.5) - (shift - vec2f(0.5)) * 0.64;
        var blur: f32 = 0.00085 * abs(dist - (1.8 + 8.5 * uniforms.focus));
        var rad: f32 = (0.00046 + 0.00055 * id + blur + dist * 0.00044) / span;
        delta.x += 0.16 * delta.y;
        delta.y *= 0.064;
        var r: f32 = dot(delta, delta) / sq(rad);
        var glint: f32 = 0.30 + 0.70 * sq(0.5 + 0.5 * sin(2.0 * t + id * 51.0));
        var fade: f32 = smoothstep(0.40, 1.6, dist) * smoothstep(0.0, 0.55, depth - dist);
        light += vec3f(0.24, 0.42, 0.26) * flash * (exp(-r) + 0.04 * exp(-0.18 * r)) * fade * glint / (1.0 + blur * 88.0);
    }
    return light * uniforms.motes * 0.62;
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
    var radiance: vec3f = scene.rgb + sampleGlow(uv) * 0.30;
    radiance += stormRain(camera(), viewRay(uv), scene.a, t);
    radiance *= 1.06;
    var grain: f32 = (hashCell(vec2f(pixel)) - 0.5) * 0.0065;
    return vec4f(clamp(expose(radiance) + vec3f(grain), vec3f(0.0), vec3f(1.0)), 1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x, 1.0 - uv.y));
}

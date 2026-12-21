// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    swell: f32,
    sunlight: f32,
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

fn camera() -> vec3f {
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var bob: f32 = 0.09 * uniforms.swell * sin(2.0 * t + 0.5);
    return vec3f(1.05 * (uniforms.travel - 0.5), 1.56 + 0.36 * (uniforms.altitude - 0.5) + bob, 2.2 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    film = turn(film, 0.018 * uniforms.swell * cos(t + 0.3));
    var yz: vec2f = turn(vec2f(film.y, 0.827), -(0.084 - 0.03 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.09 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c, vec3f(0.0));
    var peak: f32 = max(light.r, max(light.g, light.b));
    var y: f32 = dot(light, vec3f(0.24, 0.68, 0.08));
    var hot: f32 = smoothstep(1.4, 6.4, y);
    var x: vec3f = mix(light, vec3f(y), 0.22 * hot);
    var film: vec3f = x * (x + vec3f(0.036)) / (x * (x + vec3f(0.24)) + vec3f(0.32));
    var colorGain: vec3f = light * ((peak + 0.056) / (peak * (peak + 0.27) + 0.28));
    return sqrt(mix(film, colorGain, 0.24 - 0.17 * hot));
}

// Sunlit coastal sea-spray droplets drifting smoothly along the cavern air current.
fn sprayMotes(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    var sunScale: f32 = 0.45 + 0.85 * uniforms.sunlight;
    for (var k: i32 = 0; k < 6; k++) {
        var fk: f32 = f32(k);
        var z: f32 = fk * 3.1 + 2.2;
        var dist: f32 = (z - eye.z) / max(0.08, ray.z);
        if (dist <= 0.45 || dist >= depth) { continue; }
        var p: vec2f = eye.xy + ray.xy * dist;
        if (abs(p.x) > 4.2 || p.y < -0.1 || p.y > 5.2) { continue; }
        var span: f32 = 0.62 + 0.04 * z;
        var flow: vec2f = (p - vec2f(0.45 * sin(t + z * 0.7), 0.28 * cos(2.0 * t + z))) / span + vec2f(z * 11.0, 3.7 * fk);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id, hashCell(cell + vec2f(7.0, 23.0)));
        var delta: vec2f = fract(flow) - vec2f(0.5) - (shift - vec2f(0.5)) * 0.64;
        delta += vec2f(sin(t * 2.0 + id * 39.0), cos(t + id * 61.0)) * 0.075;
        var blur: f32 = 0.0023 * abs(dist - (2.0 + 13.0 * uniforms.focus));
        var rad: f32 = (0.0022 + 0.0034 * id + 0.65 * blur + dist * 0.00085) / span;
        var r: f32 = dot(delta, delta) / sq(rad);
        var glint: f32 = sq(0.45 + 0.55 * sin(2.0 * t + id * 57.0));
        var fade: f32 = smoothstep(0.45, 1.8, dist) * smoothstep(0.0, 0.55, depth - dist);
        var archLit: f32 = (1.0 - smoothstep(0.4, 3.4, abs(p.x - 0.5))) * smoothstep(0.0, 14.0, z);
        var col: vec3f = mix(vec3f(0.38, 0.84, 0.80), vec3f(2.85, 2.00, 0.92) * sunScale, archLit);
        light += col * (exp(-r) + 0.10 * exp(-0.18 * r)) * fade * glint / (1.0 + blur * 52.0);
    }
    return light * uniforms.motes * 0.79;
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
    var q: vec2f = clamp(uv*vec2f(dims)-vec2f(0.5),vec2f(0.0),vec2f(dims)-vec2f(1.001));
    var i: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    var lo: vec4f = mix(textureLoad(worldTex,i,0),textureLoad(worldTex,i+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(worldTex,i+vec2i(0,1),0),textureLoad(worldTex,i+vec2i(1),0),f.x);
    var scene: vec4f = mix(lo,hi,f.y);
    scene.a = textureLoad(worldTex,pixel,0).a;
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var radiance: vec3f = scene.rgb + sampleGlow(uv) * 0.20;
    radiance += sprayMotes(camera(), viewRay(uv), scene.a, t);
    radiance *= 1.02;
    var grain: f32 = (hashCell(vec2f(pixel)) - 0.5) * 0.0065;
    return vec4f(clamp(expose(radiance) + vec3f(grain), vec3f(0.0), vec3f(1.0)), 1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

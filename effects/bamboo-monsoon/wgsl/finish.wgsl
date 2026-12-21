// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    rain: f32,
    lanterns: f32,
    mist: f32,
    wind: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var glowTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

fn sq(x: f32) -> f32 { return x * x; }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(floor(p.x*71.0+4.0)))*1597334677u) ^ (u32(i32(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return f32(h^(h>>16u))*2.32830643654e-10;
}

fn pathX(z: f32) -> f32 {
    var a: f32 = z*(TAU/PERIOD_Z);
    return 0.807*sin(a+0.21)-0.339*cos(2.0*a+0.32)+0.16*sin(3.0*a-1.13);
}
fn camera(t: f32) -> vec3f {
    var z: f32 = fract(uniforms.time)*PERIOD_Z+1.46*(uniforms.approach-0.5);
    var bob: f32 = 0.026*sin(4.0*t);
    return vec3f(pathX(z)+0.63*(uniforms.travel-0.5),1.473+0.37*(uniforms.altitude-0.5)+bob,z);
}
fn viewRay(uv: vec2f, t: f32) -> vec3f {
    var eye: vec3f = camera(t);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/max(1.0,min(uniforms.resolution.y,uniforms.resolution.x*1.24));
    var aim: vec3f = vec3f(pathX(eye.z+9.46),1.85+0.28*(uniforms.altitude-0.5),eye.z+9.46);
    var f: vec3f = normalize(aim-eye);
    var r: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),f));
    return normalize(0.98*f+r*film.x+cross(f,r)*film.y);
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

// Falling silver monsoon rain streaks & warm out-of-focus rain-mist droplets catching the stone lantern light.
fn monsoonRain(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    var rAmp: f32 = 0.30 + 0.95 * uniforms.rain;
    var lBoost: f32 = 0.40 + 0.85 * uniforms.lanterns;
    var slant: f32 = 0.053 + 0.093 * uniforms.wind;
    for (var k: i32 = 0; k < 5; k++) {
        var fk: f32 = f32(k);
        var z: f32 = fk * 2.8 + 1.8;
        var dist: f32 = (z - 1.46*(uniforms.approach-0.5)) / max(0.08, ray.z);
        if (dist <= 0.45 || dist >= depth) { continue; }
        var p: vec2f = eye.xy + ray.xy * dist;
        if (abs(p.x) > 5.5 || p.y < 0.02 || p.y > 7.5) { continue; }
        // Diagonal falling raindrop streaks .
        var spanX: f32 = 0.24 + 0.024 * z;
        var spanY: f32 = 1.95 + 0.10 * z;
        var fall: f32 = fract(uniforms.time) * 8.0;
        var flow: vec2f = vec2f((p.x + p.y * slant) / spanX + fk * 7.0, (p.y / spanY) + fall + fk * 3.1);
        var cell: vec2f = floor(flow);
        var id: f32 = hash21(vec2f(cell.x, wrapMod(cell.y, 8.0) + fk * 19.0));
        var f: vec2f = fract(flow) - vec2f(0.5);
        var dx: f32 = f.x - (id - 0.5) * 0.65;
        var dy: f32 = f.y;
        var blur: f32 = min(0.010, 0.0022 * abs(dist - (2.2 + 12.5 * uniforms.focus)));
        var wx: f32 = (0.00078 + 0.17 * blur) / spanX;
        var wy: f32 = 0.092 + 0.058 * id;
        var streak: f32 = exp(-sq(dx / max(0.0038, wx))) * (1.0 - smoothstep(0.0, wy, abs(dy)));
        var fade: f32 = smoothstep(0.65, 2.4, dist) * smoothstep(0.0, 0.55, depth - dist);
        var warmL: f32 = exp(-sq((abs(p.x) - 1.55) * 1.4)) * exp(-sq((p.y - 1.25) * 1.2));
        var col: vec3f = mix(vec3f(0.45, 0.58, 0.52), vec3f(1.85, 1.18, 0.45) * lBoost, warmL * 0.72);
        light += col * streak * fade * (0.22 + 0.78 * id) / (1.0 + blur * 55.0);
    }
    return light * rAmp * 0.24;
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
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var radiance: vec3f = scene.rgb + sampleGlow(uv) * 0.24;
    radiance += monsoonRain(camera(t), viewRay(uv, t), scene.a, t);
    var grain: f32 = (hash21(vec2f(pixel)) - 0.5) * 0.006;
    return vec4f(clamp(expose(radiance) + vec3f(grain), vec3f(0.0), vec3f(1.0)), 1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

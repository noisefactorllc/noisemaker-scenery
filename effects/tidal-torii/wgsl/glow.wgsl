struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    tide: f32,
    dusk: f32,
    lanterns: f32,
    mist: f32,
    ripple: f32,
    weathering: f32,
    drift: f32,
    _pad0: f32,
};

@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldSampler: sampler;
@group(0) @binding(2) var worldTex: texture_2d<f32>;

fn softThreshold(c: vec3f, thresh: f32) -> vec3f {
    let l = max(c.r, max(c.g, c.b));
    let w = smoothstep(thresh, thresh + 0.55, l);
    return max(c - vec3f(thresh * 0.72), vec3f(0.0)) * w;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f {
    let uv = pos.xy / max(uniforms.resolution * 0.5, vec2f(1.0));
    let px = 1.0 / max(uniforms.resolution, vec2f(1.0));
    let thresh = mix(0.88, 0.74, clamp(uniforms.lanterns, 0.0, 1.0));

    var acc = vec3f(0.0);
    var wSum = 0.0;
    for (var j = -2; j <= 2; j++) {
        for (var i = -2; i <= 2; i++) {
            let fi = f32(i);
            let fj = f32(j);
            let off = vec2f(fi, fj) * px * 3.2;
            let w = exp(-0.22 * (fi * fi + fj * fj));
            let s = textureSample(worldTex, worldSampler, clamp(uv + off, vec2f(0.001), vec2f(0.999))).rgb;
            acc += softThreshold(s, thresh) * w;
            wSum += w;
        }
    }
    let glow = acc / max(wSum, 0.0001);
    let tint = mix(vec3f(1.04, 0.96, 0.88), vec3f(1.10, 0.94, 0.82), clamp(uniforms.dusk, 0.0, 1.0));
    return vec4f(glow * tint, 1.0);
}

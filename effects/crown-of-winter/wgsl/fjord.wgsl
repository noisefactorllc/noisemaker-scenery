// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    curtain: f32,
    braid: f32,
    power: f32,
    beacon: f32,
    ripples: f32,
    wind: f32,
    snow: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var weatherTex: texture_2d<f32>;
@group(0) @binding(2) var cityTex: texture_2d<f32>;

fn phaseAngle() -> f32 {
    return 6.28318530718*fract(uniforms.time);
}

fn zoom() -> f32 {
    return mix(1.083,1.346,uniforms.approach);
}

fn projectView(pixel: vec2f) -> vec2f {
    var span: f32 = max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x);
    return (pixel-vec2f(0.5,0.211+0.052*uniforms.altitude)*uniforms.resolution)*span/uniforms.resolution.y;
}
fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}


fn field(p: vec2f) -> vec4f {
    var g: vec2f = fract(p)*512.0;
    var i: vec2i = vec2i(floor(g));
    var j: vec2i = (i+vec2i(1)) & vec2i(511);
    var f: vec2f = fract(g);
    return mix(mix(textureLoad(weatherTex,i,0),textureLoad(weatherTex,vec2i(j.x,i.y),0),f.x),
               mix(textureLoad(weatherTex,vec2i(i.x,j.y),0),textureLoad(weatherTex,j,0),f.x),f.y);
}

fn mirror(uv: vec2f) -> vec4f {
    var dims: vec2i = vec2i(textureDimensions(cityTex,0));
    var q: vec2f = uv*vec2f(dims)-vec2f(0.5);
    var base: vec2i = vec2i(floor(q));
    var t: vec2f = fract(q);
    var hi: vec2i = dims-vec2i(1);
    var i: vec2i = clamp(base,vec2i(0),hi);
    var j: vec2i = clamp(base+vec2i(1),vec2i(0),hi);
    return mix(mix(textureLoad(cityTex,i,0),textureLoad(cityTex,vec2i(j.x,i.y),0),t.x),
               mix(textureLoad(cityTex,vec2i(i.x,j.y),0),textureLoad(cityTex,j,0),t.x),t.y);
}

// Pin the Fresnel reflection to the same eye as the mountain and its lights.
fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = projectView(pixel);
    var uv: vec2f = pixel/uniforms.resolution;
    if (p.y>=0.0) { return textureLoad(cityTex,vec2i(pixel),0); }
    var ph: f32 = phaseAngle();
    var orbit: vec2f = vec2f(cos(ph),sin(ph));
    var dep: f32 = -p.y;
    var world: vec2f = vec2f(p.x,0.89)/(dep+0.045);
    world.x += 1.36*(uniforms.travel-0.5);
    var n: vec3f = field(world*vec2f(0.084,0.81)+0.086*orbit).rgb;
    var crest: f32 = field(world*vec2f(0.21,1.82)+0.07*orbit.yx).r;
    var wave: f32 = n.r-0.5+0.46*(crest-0.5);
    var rough: f32 = (0.013+dep*0.27)*(0.43+uniforms.ripples);
    var y: f32 = 0.211+uniforms.altitude*0.052;
    var pos: vec2f = vec2f(uv.x,2.0*y-uv.y);
    pos += vec2f(0.084*(n.g-0.5),wave)*rough;
    // Collapse the central reconstruction tap into the mirror sample.
    // Fade grazing waves at the shore and keep every sample on the sky
    // side of the waterline even when the reflected image is cropped.
    var ridge: f32 = y+0.6/uniforms.resolution.y;
    pos.y = max(ridge,pos.y);
    var reflected: vec3f = mirror(pos).rgb;
    var glimmer: vec3f = vec3f(0.0);
    for (var i: i32 = 1;i<=2;i++) {
        var drift: vec2f = vec2f(0.004,crest)*f32(i)*rough;
        glimmer += mirror(pos+drift).rgb;
        glimmer += mirror(vec2f(pos.x-drift.x,max(ridge,pos.y-drift.y))).rgb;
    }
    var lake: vec3f = reflected*0.68+glimmer*0.08;
    lake *= vec3f(0.76,0.84,0.94)*(0.66-0.81*min(0.54,dep));
    // A broken path of moon glitter follows the crescent horizontally.
    // Use the same field as the waves so the highlights ride the crests.
    var mx: f32 = p.x-min(0.544,0.366+0.215*max(0.0,uniforms.resolution.x/uniforms.resolution.y-0.72))+0.06*uniforms.travel;
    var spread: f32 = 0.017+0.21*dep;
    var pathX: f32 = (mx+0.82*spread*(n.g-0.5))/spread;
    var sheen: f32 = exp(-1.55*pathX*pathX);
    var scale: f32 = min(1.0,dep*5.4);
    var normal: f32 = wave+0.37*(crest-0.5)+0.16*(n.g-0.5);
    var glitter: f32 = smoothstep(0.111,0.248,normal)*smoothstep(0.40,0.64,crest);
    lake += vec3f(0.45,0.86,1.09)*sheen*scale*(0.039+2.14*glitter);
    var spec: f32 = smoothstep(0.26,0.38,wave);
    lake += vec3f(0.05,0.29,0.36)*spec;

    // Crisp polygonal Arctic ice floes & drifting brash-ice slabs breaking up the mirrored fjord water.
    if (dep > 0.028) {
        var floeWorld: vec2f = world * vec2f(0.24, 0.35);
        var air: vec3f = field(floeWorld * 2.4).rgb;
        var shoreIce: f32 = smoothstep(0.028, 0.18, dep);
        var bankCluster: f32 = smoothstep(0.095, 0.56, abs(p.x + 0.21 * (uniforms.travel - 0.5)) + 0.16 * dep);
        var patchMask: f32 = field(floeWorld * 0.72 + 0.05 * (air.rg - vec2f(0.5))).r;

        // Voronoi polygonal ice plates with dark unfrozen melt channels and crisp snow-rimmed bevels
        var plateCoord: vec2f = world * vec2f(1.18, 1.85) + 0.34 * (air.rg - vec2f(0.5));
        var cell: vec2f = floor(plateCoord);
        var f: vec2f = fract(plateCoord);
        var closest: f32 = 4.0;
        var second: f32 = 4.0;
        var cellId: f32 = 0.0;
        for (var j: i32 = -1; j <= 1; j++) {
            for (var i: i32 = -1; i <= 1; i++) {
                var off: vec2f = vec2f(f32(i), f32(j));
                var cid: vec2f = cell + off;
                var seed: vec2f = vec2f(hashCell(cid), hashCell(cid + vec2f(17.0, 38.0)));
                var v: vec2f = off + vec2f(0.14) + 0.72 * seed - f;
                var d: f32 = dot(v, v);
                if (d < closest) {
                    second = closest;
                    closest = d;
                    cellId = hashCell(cid + vec2f(53.0, 91.0));
                } else {
                    second = min(second, d);
                }
            }
        }
        var edgeGap: f32 = sqrt(second) - sqrt(closest);
        var floePresent: f32 = smoothstep(0.43, 0.56, patchMask + 0.57 * bankCluster + 0.26 * cellId - 0.46);
        // Carve crisp open water leads between individual floating ice plates
        var plateBody: f32 = smoothstep(0.045, 0.125, edgeGap) * floePresent * shoreIce;
        var snowRim: f32 = smoothstep(0.032, 0.095, edgeGap) * (1.0 - smoothstep(0.11, 0.22, edgeGap)) * floePresent * shoreIce;
        var fineRime: f32 = field(world * vec2f(4.2, 6.4) + vec2f(cellId * 3.1, 0.4)).r;

        // Pale glacial blue-white slabs tinted subtly by aurora emerald and warm golden citadel reflection
        var warmBounce: vec3f = vec3f(0.072, 0.035, 0.012) * uniforms.beacon * exp(-5.5 * p.x * p.x) * (1.0 - smoothstep(0.03, 0.35, dep));
        var auroraTint: vec3f = vec3f(0.018, 0.033, 0.026) * uniforms.power;
        var plateCol: vec3f = mix(vec3f(0.14, 0.28, 0.42), vec3f(0.38, 0.58, 0.74), 0.38 + 0.44 * fineRime + 0.18 * cellId);
        plateCol += auroraTint * (0.4 + 0.6 * air.g) + warmBounce * (0.55 + 0.45 * fineRime);
        // Beveled snow-white ice slab edge catching moonlight
        var rimCol: vec3f = vec3f(0.725, 1.0, 1.2) * (0.65 + 0.35 * air.r) + warmBounce * 1.4;
        plateCol = mix(plateCol, rimCol, snowRim * 0.78);

        // Subtle slushy brash-ice fringe along the immediate dark-water seam
        var brash: f32 = smoothstep(0.012, 0.052, edgeGap) * (1.0 - plateBody) * floePresent * shoreIce * smoothstep(0.45, 0.82, air.b);
        lake = mix(lake, vec3f(0.18, 0.36, 0.48), brash * 0.42);
        lake = mix(lake, plateCol * (0.48 + 0.3 * fineRime), plateBody * (0.76 + 0.20 * shoreIce));
    }
    return vec4f(lake, min(22.0, 1.3 / (dep + 0.015)));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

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
    return mix(0.92,1.16,uniforms.approach);
}

fn projectView(pixel: vec2f) -> vec2f {
    var span: f32 = max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x);
    return (pixel-vec2f(0.5,0.277+0.055*uniforms.altitude)*uniforms.resolution)*span/uniforms.resolution.y;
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
    world.x += 1.36*uniforms.travel;
    var n: vec3f = field(world*vec2f(0.068,0.34)+0.086*orbit).rgb;
    var crest: f32 = field(world*vec2f(0.154,0.94)+0.07*orbit.yx).r;
    var wave: f32 = n.r-0.5+0.46*(crest-0.5);
    var rough: f32 = (0.024+dep*0.44)*(0.43+uniforms.ripples);
    var y: f32 = 0.277+uniforms.altitude*0.055;
    var pos: vec2f = vec2f(uv.x,2.0*y-uv.y);
    pos += vec2f(0.21*(n.g-0.5),wave)*rough;
    var reflected: vec3f = mirror(pos).rgb;
    var glimmer: vec3f = vec3f(0.0);
    for (var i: i32 = -2;i<=2;i++) {
        var k: f32 = f32(i);
        var drift: vec2f = vec2f(0.004*k,crest*k)*rough;
        glimmer += mirror(pos+drift).rgb;
    }
    var lake: vec3f = mix(reflected,glimmer*0.2,0.51);
    lake *= vec3f(0.63,0.84,0.94)*(0.71-0.9*min(0.54,dep));
    var spec: f32 = smoothstep(0.26,0.38,wave);
    lake += vec3f(0.05,0.29,0.36)*spec;
    // Dark fissures break the ice in the foreground.
    var frost: f32 = field(world*vec2f(0.105,0.154)).r+0.16*(n.r-0.5);
    var ice: f32 = smoothstep(0.58,0.616,frost)*smoothstep(0.08,0.34,dep);
    lake = mix(lake,vec3f(0.05,0.164,0.245)*(0.51+1.18*n.r),ice);
    lake += vec3f(0.16,0.41,0.48)*ice*exp(-87.0*abs(frost-0.618));
    return vec4f(lake,min(22.0,1.3/(dep+0.015)));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

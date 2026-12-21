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
@group(0) @binding(2) var sheetTex: texture_2d<f32>;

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

fn field(p: vec2f) -> vec4f {
    var g: vec2f = fract(p)*512.0;
    var i: vec2i = vec2i(floor(g));
    var j: vec2i = (i+vec2i(1)) & vec2i(511);
    var f: vec2f = fract(g);
    return mix(mix(textureLoad(weatherTex,i,0),textureLoad(weatherTex,vec2i(j.x,i.y),0),f.x),
               mix(textureLoad(weatherTex,vec2i(i.x,j.y),0),textureLoad(weatherTex,j,0),f.x),f.y);
}

// Store only the foreground haze and auroral emission. The sky gradient
// belongs behind the lunar disc and is resolved in the summits pass.
fn draw(uv: vec2f) -> vec4f {
    var p: vec2f = projectView(uv*uniforms.resolution);
    p.x += 0.08*(uniforms.travel-0.5);
    var ph: f32 = phaseAngle();
    // Only the portion above the fjord enters the mountain composite.
    if (p.y < -0.012) { return vec4f(0.0,0.0,0.0,1.0); }
    var light: vec3f = vec3f(0.0);
    var column: i32 = i32(uv.x*f32(textureDimensions(sheetTex,0).x));
    for (var i: i32 = 0; i < 72; i++) {
        var fold: vec4f = textureLoad(sheetTex,vec2i(column,i),0);
        var s: f32 = fold.w;
        var band: f32 = exp(-92.0*max(0.0,p.y-fold.x)-34.0*max(0.0,fold.x-p.y))+0.46*exp(-62.0*abs(p.y-fold.y));
        var tint: vec3f = mix(vec3f(0.014,1.27,0.44),vec3f(0.013,0.83,0.94),smoothstep(0.02,0.22,s));
        tint = mix(tint,vec3f(0.44,0.134,0.77),smoothstep(0.15,0.45,s));
        light += 0.63*tint*fold.z*band;
    }
    var drift: vec2f = vec2f(sin(ph),cos(ph));
    var veil: f32 = field(vec2f(p.x*0.23,p.y*1.78)+0.04*drift).r;
    var streak: f32 = field(vec2f(p.x*0.68,p.y*3.4)+0.08*drift).r;
    var frost: f32 = smoothstep(0.39,0.83,0.58*veil+0.42*streak);
    var cloud: f32 = field(vec2f(0.46*p.x,4.8*p.y)+0.22*(vec2f(veil,streak)-vec2f(0.5))+0.047*drift).r;
    var air: vec3f = vec3f(0.14,0.178,0.233)*frost*(0.17+0.98*cloud)*(1.0-smoothstep(0.23,0.61,p.y));
    // Resolve separated rays and a pink lower edge at the front of the
    // curtain. Fan rays towards a common magnetic zenith above the frame.
    var nearFold: vec4f = textureLoad(sheetTex,vec2i(column,0),0);
    if (nearFold.w>0.5) { nearFold = textureLoad(sheetTex,vec2i(column,71),0); }
    var dy: f32 = p.y-nearFold.x;
    var rayX: f32 = p.x*(1.0-0.17*p.y)+0.057*sin(ph)+0.031*p.y;
    var fibre: vec2f = field(vec2f(rayX*3.36+0.018*cos(ph*2.0),0.62+0.016*sin(ph))).rg;
    var ray: f32 = smoothstep(0.33,0.87,0.24*fibre.x+0.76*fibre.y);
    var hem: f32 = exp(-205.0*abs(dy+0.006));
    var fall: f32 = smoothstep(-0.028,0.026,dy)*exp(-10.0*max(0.0,dy));
    var density: f32 = 0.4+min(1.31,nearFold.z);
    light *= 0.53+1.24*ray;
    light += density*vec3f(0.93,0.061,0.48)*hem*(0.22+0.92*ray);
    light += density*mix(vec3f(0.09,0.92,0.56),vec3f(0.53,0.14,0.87),smoothstep(0.0,0.19,dy))*fall*ray;
    air += (0.026+0.181*uniforms.power)*light;
    return vec4f(air,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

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
    wind: f32,
    runnel: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fernTex: texture_2d<f32>;
@group(0) @binding(2) var solarTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn camera() -> vec3f {
    return vec3f(0.791*(uniforms.travel-0.5),0.839+0.37*(uniforms.altitude-0.5),1.37*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var yz: vec2f = turn(vec2f(film.y,0.89),-(0.099+0.033*(uniforms.altitude-0.5)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.12*(uniforms.travel-0.5)-0.036);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn sun() -> vec3f { return normalize(vec3f(0.613,0.554,1.0)); }

fn shaft(p: vec3f) -> f32 {
    var at: vec2f = (p.xy-p.z*sun().xy/sun().z)/0.045333333+vec2f(287.5,220.0);
    var pos: vec2f = clamp(at,vec2f(0.0),vec2f(382.999,286.999));
    var i: vec2i = vec2i(floor(pos));
    var f: vec2f = fract(pos);
    var a: vec2f = textureLoad(solarTex,i,0).rg;
    var b: vec2f = textureLoad(solarTex,i+vec2i(1,0),0).rg;
    var c: vec2f = textureLoad(solarTex,i+vec2i(0,1),0).rg;
    var d: vec2f = textureLoad(solarTex,i+vec2i(1,1),0).rg;
    var lit: vec4f = vec4f(a.y,b.y,c.y,d.y)*smoothstep(vec4f(-0.04),vec4f(0.11),vec4f(p.z+0.083)-vec4f(a.x,b.x,c.x,d.x));
    var sunlit: f32 = mix(mix(lit.x,lit.y,f.x),mix(lit.z,lit.w,f.x),f.y);
    return mix(sunlit,0.22,smoothstep(0.0,16.0,length(pos-at)));
}

// Integrate direct light separately. Upsampling rejects beams behind
// near leaves and tree roots using the opaque distance of each ray.
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var size: vec2f = vec2f(textureDimensions(fernTex,0));
    var depth: f32 = textureLoad(fernTex,vec2i(uv*size),0).a;
    var path: f32 = min(depth,20.0);
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var seed: f32 = hashCell(floor(uv*size));
    var haze: f32 = 0.0;
    var sunlit: f32 = 0.0;
    for (var j: i32 = 0; j < 19; j++) {
        var d: f32 = (f32(j)+seed)*path/19.0;
        var p: vec3f = eye+ray*d;
        var bank: f32 = (0.36+0.57*exp(-abs(1.07-p.y)*1.07))*smoothstep(1.41,5.71,d);
        var transmission: f32 = shaft(p);
        // Louvered gaps in the high crown cast ribbons along the solar axis.
        var aperture: vec2f = p.xy-p.z*sun().xy/sun().z;
        var lateral: f32 = aperture.y-0.793*aperture.x;
        var sway: f32 = uniforms.wind*0.052*sin(t*2.0+aperture.x*0.71);
        var windowLight: f32 = 1.31*exp(-sq((lateral-0.73+sway)*5.2));
        windowLight += 0.96*exp(-sq((lateral-1.16+sway)*5.7));
        windowLight += 0.84*exp(-sq((lateral-1.96-sway)*6.1));
        windowLight += 0.39*exp(-sq((lateral-2.35+sway)*11.4));
        var wisps: f32 = noise2(vec2f(0.51*p.z+0.32*sin(t),0.68*p.y+0.33*cos(t)));
        haze += bank;
        sunlit += bank*transmission*(wisps+0.39)*(0.089+1.47*windowLight);
    }
    var strength: f32 = (0.25+uniforms.veil)*path/19.0;
    var air: f32 = 1.0-exp(-0.093*haze*strength);
    var halo: f32 = exp(-4.13*length(ray-sun()));
    var scatter: f32 = sunlit*strength*(0.039+0.379*halo);
    return vec4f(air,scatter,halo,path);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

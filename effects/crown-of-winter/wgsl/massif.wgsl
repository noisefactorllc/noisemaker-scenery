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

fn field(p: vec2f) -> vec4f {
    var g: vec2f = fract(p)*512.0;
    var i: vec2i = vec2i(floor(g));
    var j: vec2i = (i+vec2i(1)) & vec2i(511);
    var f: vec2f = fract(g);
    return mix(mix(textureLoad(weatherTex,i,0),textureLoad(weatherTex,vec2i(j.x,i.y),0),f.x),
               mix(textureLoad(weatherTex,vec2i(i.x,j.y),0),textureLoad(weatherTex,j,0),f.x),f.y);
}

// Cross sections through a single folded relief. The horizontal coordinate
// follows the eye ray, so a section can be shared by every pixel in the column.
fn arete(arm: vec2f, skew: f32) -> f32 {
    var sloped: vec2f = vec2f(arm.x+arm.y*skew,arm.y-0.21*arm.x);
    var ridge: vec2f = abs(sloped);
    var cliff: f32 = max(ridge.x+0.23*ridge.y,0.59*ridge.x+0.71*ridge.y);
    return max(cliff,0.32*ridge.x+1.36*ridge.y);
}

fn draw(pixel: vec2f) -> vec4f {
    var dims: vec2f = uniforms.resolution;
    var u: f32 = (pixel.x/uniforms.resolution.x-0.5)*max(1.03,dims.x/dims.y);
    var z: f32 = (pixel.y-0.5)/191.0;
    var depth: f32 = 0.97+0.68*z-0.065*uniforms.approach;
    var x: f32 = u*depth+0.323*(uniforms.travel-0.5);
    var xy: vec2f = vec2f(x,z);
    var bend: vec2f = field(xy*vec2f(0.51,0.71)+vec2f(0.3,0.17)).rg-vec2f(0.5);
    var eroded: vec2f = xy+vec2f(0.097,0.065)*bend;
    var coarse: vec2f = field(eroded*vec2f(1.27,1.37)+vec2f(0.03,0.57)).rg;
    var fracture: vec2f = field(eroded*vec2f(3.43,2.8)+vec2f(0.53,0.11)).rg;
    var grain: vec2f = field(xy*vec2f(10.1,5.1)+vec2f(0.06,0.71)).rg;
    var ridge: vec2f = eroded+0.011*(fracture-vec2f(0.5));
    var rear: f32 = 0.39+0.39*bend.x+0.16*(coarse.r-0.5)-1.67*abs(ridge.y-0.88);
    var west: f32 = 0.612-1.34*arete(ridge-vec2f(-0.715,0.638),-0.43);
    var east: f32 = 0.511-0.99*arete(ridge-vec2f(0.91,0.72),0.71);
    var saddle: f32 = 0.369-0.91*arete(ridge-vec2f(0.59,0.588),-0.56);
    var nearWest: f32 = 0.39-0.82*arete(ridge-vec2f(-0.99,0.34),0.48);
    var nearEast: f32 = 0.28-0.69*arete(ridge-vec2f(0.77,0.25),-0.44);
    var mountain: f32 = max(max(max(west,east),saddle),max(nearWest,nearEast));
    var facet: f32 = 1.0-abs(2.0*coarse.x-1.0);
    var couloir: f32 = 1.0-abs(2.0*fracture.x-1.0);
    var base: f32 = 0.058+0.124*smoothstep(0.27,0.91,abs(x))+0.23*bend.x-0.78*abs(z-0.27);
    var h: f32 = max(base,max(rear,mountain));
    h += 0.066*(facet-0.75)+0.014*(couloir-0.74)+0.008*(grain.r-0.48);
    h -= (0.047+0.019*uniforms.altitude)*(1.0-z);
    h = min(h,-0.036+1.24*z);
    return vec4f(h/depth,x,coarse.y,grain.y);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

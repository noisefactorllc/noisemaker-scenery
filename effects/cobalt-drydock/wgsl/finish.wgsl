// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    weathering: f32,
    rain: f32,
    focus: f32,
    lamps: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}



fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c,vec3f(0.0));
    var peak: f32 = max(light.r,max(light.g,light.b));
    var y: f32 = dot(light,vec3f(0.24,0.68,0.08));
    var hot: f32 = smoothstep(1.2,6.0,y);
    var x: vec3f = mix(light,vec3f(y),0.26*hot);
    var film: vec3f = x*(x+vec3f(0.046))/(x*(x+vec3f(0.25))+vec3f(0.32));
    var colorGain: vec3f = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    var displayColor: vec3f = sqrt(mix(film,colorGain,0.22-0.17*hot));
    var top: f32 = max(max(displayColor.r,displayColor.g),displayColor.b);
    var bright: f32 = max(0.0,top-0.761);
    return displayColor*((0.761+bright/(1.0+3.51*bright))/max(0.761,top));
}

fn cycle() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = cycle();
    return vec3f(0.351+0.537*(uniforms.travel-0.5),0.871+0.319*(uniforms.altitude-0.5)+0.027*sin(4.0*t),2.117*(uniforms.approach-0.5)+0.231*sin(2.0*t));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = cycle();
    var portrait: f32 = 1.0-smoothstep(0.67,1.511,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.29);
    var yz: vec2f = turn(vec2f(film.y,0.979-0.213*portrait),-0.173+0.013*cos(t));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.051+0.027*sin(t+0.13));
    return normalize(vec3f(xz.x,yz.x,max(0.001,xz.y)));
}
// The inboard ends of the shores and the shell use this same quadratic section.
fn spacing(i: f32) -> f32 { return 7.117+4.611*i; }
fn lamp(i: f32) -> vec3f { return vec3f(-3.611,4.731,spacing(i*2.0)+0.411); }
fn sodium() -> vec3f { return vec3f(1.0,0.363,0.101)*(0.137+1.61*uniforms.lamps); }

fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var c: vec3f = vec3f(0.0);
    for (var j: i32 = 0; j<9; j++) {
        var k: f32 = f32(j);
        var z: f32 = 2.117+0.731*k+0.271*k*k;
        var d: f32 = (z-eye.z)/max(0.01,ray.z);
        if (d>depth || d<0.1) { continue; }
        var p: vec3f = eye+ray*d;
        var slant: f32 = 0.111+0.03*sin(t*2.0+k*0.171);
        var st: vec2f = vec2f((p.x-slant*p.y)*7.117,p.y*1.713+fract(uniforms.time)*96.0)+vec2f(3.711*k);
        var coord: vec2f = floor(st);
        var id: f32 = hashCell(vec2f(coord.x,coord.y-96.0*floor(coord.y/96.0)));
        var q: vec2f = fract(st)-vec2f(0.5);
        q.x -= 0.339*sin(id*47.113);
        var blur: f32 = 0.013*abs(d-1.71-9.311*uniforms.focus);
        var radius: f32 = 0.027+blur;
        var a: f32 = bell(q.x/radius)*bell(q.y/(0.091+0.111*id));
        var local: f32 = bell(length(p-lamp(0.0))*0.297);
        var brightness: f32 = a*smoothstep(0.591,0.961,id)*smoothstep(0.0,0.31,depth-d);
        c += brightness*(vec3f(0.071,0.103,0.179)+1.49*local*sodium())*(0.021/radius);
    }
    return c*uniforms.rain;
}

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = textureLoad(worldTex,pixel,0);
    var radiance: vec3f = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

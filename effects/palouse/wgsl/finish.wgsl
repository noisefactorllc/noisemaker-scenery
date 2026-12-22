// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    twist: f32,
    lightning: f32,
    sunbreak: f32,
    wind: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn camera() -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    return vec3f(0.41*(uniforms.travel-0.5)+0.073*sin(2.0*t),1.61+0.4*(uniforms.altitude-0.5)+0.04*sin(3.0*t),0.86*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    var plane: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.42);
    plane = turn(plane,0.019*sin(t)+0.007*cos(3.0*t));
    var yz: vec2f = turn(vec2f(plane.y,0.986),-0.084+0.039*(uniforms.altitude-0.5)+0.014*sin(2.0*t));
    var xz: vec2f = turn(vec2f(plane.x,yz.y),0.081*(uniforms.travel-0.5)-0.028*cos(t)+0.254*(1.0-smoothstep(0.637,1.32,uniforms.resolution.x/uniforms.resolution.y)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c,vec3f(0.0));
    var peak: f32 = max(light.r,max(light.g,light.b));
    var y: f32 = dot(light,vec3f(0.24,0.68,0.08));
    var hot: f32 = smoothstep(1.2,6.0,y);
    var x: vec3f = mix(light,vec3f(y),0.26*hot);
    var film: vec3f = x*(x+vec3f(0.046))/(x*(x+vec3f(0.25))+vec3f(0.32));
    var colorGain: vec3f = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}
// Airborne husks follow periodic arcs, silhouetted against the bright dry slot.
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 9; k++) {
        var z: f32 = 1.71+0.87*f32(k);
        var dist: f32 = (z-eye.z)/max(0.12,ray.z);
        if (dist > depth) { continue; }
        var p: vec2f = eye.xy+dist*ray.xy;
        var h: f32 = t+z*1.61;
        var q: vec2f = p+vec2f(1.91*sin(h)+0.36*cos(3.0*t-z),0.42*sin(3.0*t+z));
        var span: f32 = 0.41+0.12*z;
        q = q/span;
        var tile: vec2f = floor(q);
        var id: f32 = hashCell(tile+vec2f(z*11.0));
        var b: f32 = hashCell(tile+vec2f(z*63.0));
        var uv: vec2f = fract(q)-vec2f(0.17)-0.66*vec2f(id,b);
        uv += 0.081*vec2f(cos(t*2.0+41.0*id),sin(t+31.0*b));
        var local: vec2f = turn(uv*span,h*2.0+b*13.71);
        var blur: f32 = 0.0042*abs(dist-7.0*uniforms.focus);
        var r: f32 = length(local/vec2f(0.013+blur+0.017*b,0.005+blur));
        var cover: f32 = 1.0-smoothstep(0.26,1.19,r);
        var arc: f32 = exp(-0.61*sq(p.x+0.69*z)-1.01*sq(p.y-1.61));
        var sun: f32 = 0.27+0.71*sq(sin(2.0*h+id*11.7));
        light += vec3f(0.67,0.51,0.143)*cover*arc*sun*smoothstep(0.0,0.24,depth-dist);
    }
    return light*uniforms.motes;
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

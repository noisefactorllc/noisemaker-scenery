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
    arc: f32,
    drift: f32,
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

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(1.91*(uniforms.travel-0.5),1.41+0.46*uniforms.altitude-0.33*uniforms.approach,4.2*(uniforms.approach-0.5));

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.032*cos(2.0*phase));
    var yz: vec2f = turn(vec2f(film.y,0.83),-(0.19-0.15*uniforms.approach));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(0.14*(0.5-uniforms.travel)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

// World-aligned sheets, each with its own wind phase and focus distance.
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 9; k++) {
        var layer: f32 = f32(k);
        var z: f32 = 1.491+2.637*layer;
        var d: f32 = (z-eye.z)/max(0.051,ray.z);
        if (d <= 0.19 || d>=depth) { continue; }
        var p: vec2f = eye.xy+d*ray.xy;
        var span: f32 = 0.397+0.011*z;
        var angle: f32 = 0.423+0.113*sin(1.37*z+2.0*t);
        var pos: vec2f = turn(p,-0.423)/span;
        var period: f32 = 9.0+floor(3.411*fract(layer*0.641));
        var flow: vec2f = pos+vec2f(-period*fract(uniforms.time),37.17*layer-0.437*uniforms.drift*cos(t+z));
        var cell: vec2f = floor(flow);
        cell.x -= period*floor(cell.x/period);
        var id: f32 = hashCell(cell);
        var delta: vec2f = fract(flow)-vec2f(0.5)-(vec2f(id,hashCell(cell+vec2f(7.0,31.0)))-vec2f(0.5))*0.479;
        delta.y += 0.091*sin(t*3.0+id*21.7);
        delta = turn(delta,0.423-angle);
        var blur: f32 = min(0.027,0.00073*abs(d-6.0*uniforms.focus-1.2)/span);
        var width: f32 = blur+(0.00181+0.00231*id+0.000281*d)/span;
        var tail: f32 = (0.083+0.147*uniforms.drift)*(0.37+0.63*id);
        var r: f32 = sq(delta.x/(tail+blur))+sq(delta.y/width);
        var spot: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = smoothstep(0.193,1.371,d)*smoothstep(0.0,0.431,depth-d);
        var lightCone: f32 = exp(-4.911*length(ray-normalize(vec3f(0.771,0.281,1.0))));
        var tint: vec3f = vec3f(1.311,1.671,1.911)+vec3f(2.731,1.37,0.47)*lightCone;
        var falloff: f32 = (1.0-smoothstep(0.159,0.237,abs(delta.x)))*(1.0-smoothstep(0.109,0.137,abs(delta.y)));
        light += tint*exp(-r)*fade*falloff*(0.21+0.791*smoothstep(4.91,13.17,depth))*(0.051+0.631*spot)/(1.0+blur*41.0);
    }
    return light*uniforms.motes;
}

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = textureLoad(worldTex,pixel,0);
    var radiance: vec3f = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var halo: vec3f = vec3f(0.0);
    var hi: vec2i = vec2i(textureDimensions(worldTex,0))-vec2i(1);
    for (var i: i32 = 0; i < 8; i++) {
        var a: f32 = f32(i)*2.39996;
        var delta: vec2f = vec2f(cos(a),sin(a))*(0.96+0.14*f32(i*i))*uniforms.resolution.y/720.0;
        var spill: vec3f = textureLoad(worldTex,clamp(pixel+vec2i(round(delta)),vec2i(0),hi),0).rgb;
        halo += max(spill-vec3f(0.54),vec3f(0.0));
    }
    radiance += halo*0.026;
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

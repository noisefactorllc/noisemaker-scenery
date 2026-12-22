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
    shutter: f32,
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

fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}
fn camera() -> vec3f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.373*(uniforms.travel-0.5)-0.19,1.564+0.357*(uniforms.altitude-0.5)+0.019*cos(4.0*t),0.811*(uniforms.approach-0.5)-0.241);
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.29);
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var tall: f32 = 1.0-smoothstep(0.61,1.42,uniforms.resolution.x/uniforms.resolution.y);
    film = turn(film,0.006*sin(2.0*t));
    var yz: vec2f = turn(vec2f(film.y,0.929-0.052*tall),-0.152-0.021*cos(t+0.69)-0.09*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-0.031-0.021*(uniforms.travel-0.5)+0.143*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 9; k++) {
        var z: f32 = f32(k)*1.72+1.193;
        var dist: f32 = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        var p: vec2f = eye.xy+ray.xy*dist;
        var span: f32 = 0.286+0.026*z;
        var flow: vec2f = (p-(vec2f(0.072*sin(t+z),-span*fract(uniforms.time)*21.0)))/span+vec2f(z*17.0);
        var cell: vec2f = floor(flow);
        cell.y = fract(cell.y/21.0)*21.0;
        cell.y = floor(cell.y+0.5);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id,hashCell(cell+vec2f(3.0,27.0)));
        var delta: vec2f = fract(flow)-vec2f(0.5)-(shift-vec2f(0.5))*0.65;
        delta += vec2f(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        var blur: f32 = 0.000154*abs(dist-6.0*uniforms.focus-1.2);
        var rad: f32 = (0.00057+0.00061*id+blur+dist*0.00051)/span;
        delta.x += 0.193*delta.y;
        delta.y *= 0.043;
        var r: f32 = dot(delta,delta)/sq(rad);
        var shine: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3f(0.223,0.317,0.389)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*uniforms.motes;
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

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = textureLoad(worldTex,pixel,0);
    var radiance: vec3f = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var contact: f32 = 0.0;
    var halo: vec3f = vec3f(0.0);
    var hi: vec2i = vec2i(textureDimensions(worldTex,0))-vec2i(1);
    for (var i: i32 = 0; i < 8; i++) {
        var a: f32 = f32(i)*2.39996;
        var delta: vec2f = vec2f(cos(a),sin(a))*(0.96+0.14*f32(i*i))*uniforms.resolution.y/720.0;
        var tap: vec4f = textureLoad(worldTex,clamp(pixel+vec2i(round(delta)),vec2i(0),hi),0);
        var spill: vec3f = tap.rgb;
        var depth: f32 = (sampleColor.w-tap.w)/max(0.31,sampleColor.w);
        contact += smoothstep(0.009,0.047,depth)*(1.0-smoothstep(0.107,0.449,depth));
        halo += max(spill-vec3f(0.54),vec3f(0.0));
    }
    radiance *= exp(-0.119*contact);
    radiance += halo*0.021;
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

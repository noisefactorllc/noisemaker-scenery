// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    neon: f32,
    windows: f32,
    vapor: f32,
    traffic: f32,
    rain: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;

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

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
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

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    return vec3f(1.77*(uniforms.travel-0.5)+0.143*sin(2.0*t),1.921+1.064*uniforms.altitude+0.079*sin(t),1.217*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.63,1.57,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.271);
    p = turn(p,0.021*sin(t)+0.011*sin(3.0*t));
    var yz: vec2f = turn(vec2f(p.y,1.018-0.249*tall),0.121+0.118*uniforms.altitude+0.013*sin(2.0*t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.063*(uniforms.travel-0.5)+0.039*sin(t)+0.113*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn scatter(eye: vec3f, d: vec3f, depth: f32, t: f32) -> vec3f {
    var rainColor: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i < 6; i++) {
        var k: f32 = f32(i);
        var z: f32 = 1.411+k*(0.949+0.23*k);
        var dist: f32 = (z-eye.z)/d.z;
        if (dist >= depth) { continue; }
        var p: vec2f = eye.xy+d.xy*dist;
        var x: f32 = p.x-0.167*p.y;
        var q: vec2f = vec2f(x*13.16,p.y*1.713)+vec2f(43.01*k,fract(uniforms.time)*31.0);
        var cell: vec2f = floor(q);
        cell.y = floor(31.0*fract(cell.y/31.0)+0.01);
        var id: f32 = hashCell(cell);
        var dx: f32 = fract(q.x)-0.157-0.685*id;
        var len: f32 = fract(q.y)-0.491;
        var width: f32 = 0.011+0.0061*dist+uniforms.focus*0.023;
        var streak: f32 = bell(dx/width)*bell(len*6.817)*sq(id);
        var fade: f32 = smoothstep(0.0,0.271,depth-dist);
        var tint: vec3f = mix(vec3f(0.213,0.47,0.736),vec3f(1.371,0.083,0.419),smoothstep(0.231,0.73,-d.x));
        rainColor += tint*streak*fade*(0.261+0.12*cos(4.0*t+k));
    }
    return rainColor*uniforms.rain;
}

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = textureLoad(worldTex,pixel,0);
    var radiance: vec3f = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var extent: vec2i = vec2i(textureDimensions(worldTex,0))-vec2i(1);
    var centered: vec2f = uv-vec2f(0.5);
    var dispersion: f32 = 1.846*dot(centered,centered)*uniforms.resolution.y/720.0;
    var delta: vec2i = vec2i(round(3.0*dispersion*centered));
    var a: vec3f = textureLoad(worldTex,clamp(pixel+delta,vec2i(0),extent),0).rgb;
    var b: vec3f = textureLoad(worldTex,clamp(pixel-delta,vec2i(0),extent),0).rgb;
    radiance += vec3f(a.r-sampleColor.r,0.0,b.b-sampleColor.b)*0.287;
    var flare: vec3f = vec3f(0.0);
    var streak: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i < 12; i++) {
        var j: f32 = f32(i);
        var angle: f32 = j*2.39996;
        var size: f32 = (1.0+0.55*j)*uniforms.resolution.y/720.0;
        var offset: vec2f = vec2f(cos(angle),sin(angle));
        var tap: vec2i = pixel+vec2i(round(offset*size));
        var light: vec3f = textureLoad(worldTex,clamp(tap,vec2i(0),extent),0).rgb;
        var lum: f32 = max(light.r,max(light.g,light.b));
        flare += light*smoothstep(0.71,1.79,lum)/(1.0+0.37*j);
        var axis: vec2i = pixel+vec2i(i32((j-5.5)*4.01),0);
        var spark: vec3f = textureLoad(worldTex,clamp(axis,vec2i(0),extent),0).rgb;
        streak += spark*smoothstep(2.0,6.0,max(spark.r,spark.b))/(1.0+abs(j-5.5));
    }
    radiance += flare*0.054+streak*vec3f(0.026,0.042,0.071);
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

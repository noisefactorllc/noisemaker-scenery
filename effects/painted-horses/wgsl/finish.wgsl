// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    ochre: f32,
    torch: f32,
    karst: f32,
    skylight: f32,
    embers: f32,
    pools: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}



fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn cycle() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = cycle();
    return vec3f(-0.197+0.891*(uniforms.approach-0.5)+0.181*sin(t*2.0),1.017+0.57*uniforms.altitude+0.031*cos(t*5.0),12.0*fract(uniforms.travel));
}
fn viewRay(uv: vec2f) -> vec3f {
    var portrait: f32 = 1.0-smoothstep(0.63,1.317,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.23);
    p = turn(p,0.019*cos(cycle()));
    var yz: vec2f = turn(vec2f(p.y,0.967-0.31*portrait),-0.081-0.063*sin(cycle()*2.0));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.683-0.059*cos(cycle())-0.157*portrait);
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

// Track sparks in the same periodic corridor as the mural.
fn cinders(ray: vec3f, zMax: f32) -> vec3f {
    if (ray.z<0.071) { return vec3f(0.0); }
    var eye: vec3f = camera();
    var total: vec3f = vec3f(0.0);
    var t: f32 = cycle();
    for (var j: i32 = 0; j < 8; j++) {
        var z: f32 = 1.5*f32(j)+0.73;
        var d: f32 = (12.0*fract((z-eye.z)/12.0))/ray.z;
        if (d<0.19 || d>min(zMax,9.731)) { continue; }
        var p: vec2f = eye.xy+ray.xy*d;
        var band: f32 = f32(j);
        var m: vec2f = (p-vec2f(0.23*sin(3.0*t+band),0.19*cos(t+band)))/0.391;
        var i: vec2f = floor(m)+vec2f(0.0,band*37.0);
        var seed: f32 = hashCell(i);
        var q: vec2f = fract(m)-vec2f(0.5)-0.617*(vec2f(seed,hashCell(i+vec2f(1.0,37.0)))-vec2f(0.5));
        q += 0.079*vec2f(sin(2.0*t+seed*137.0),cos(3.0*t+seed*23.0));
        var radius: f32 = (0.0013+0.0041*seed+0.00071*d+0.0021*abs(d-3.7))/0.391;
        var r: f32 = dot(q,q)/sq(radius);
        var light: f32 = sq(sq(sat(0.47+0.53*sin(seed*87.0+t*4.0))));
        var fade: f32 = smoothstep(0.19,1.17,d)*(1.0-smoothstep(5.37,9.61,d))*smoothstep(0.0,0.17,zMax-d);
        var c: vec3f = mix(vec3f(1.37,0.471,0.091),vec3f(0.117,0.33,0.671),smoothstep(2.3,5.37,d));
        total += c*fade*light*(exp(-r)+0.035*exp(-0.137*r));
    }
    return total*uniforms.embers;
}

fn kernel(f: f32) -> vec4f {
    var g: f32 = 1.0-f;
    return vec4f(-0.5*f*g*g, g*(1.0+f*(1.0-1.5*f)), f*(1.0+g*(1.0-1.5*g)), -0.5*g*f*f);
}
fn reconstruct(uv: vec2f) -> vec4f {
    var size: vec2i = vec2i(textureDimensions(worldTex,0));
    var p: vec2f = uv*vec2f(size)-vec2f(0.5);
    var base: vec2i = vec2i(floor(p));
    var wx: vec4f = kernel(fract(p.x));
    var wy: vec4f = kernel(fract(p.y));
    var v: vec3f = vec3f(0.0);
    var hi: vec3f = vec3f(0.0);
    var lo: vec3f = vec3f(100.0);
    var wet: vec4f = vec4f(0.0);
    for (var j: i32 = 0; j < 4; j++) {
        for (var i: i32 = 0; i < 4; i++) {
            var pos: vec2i = clamp(base+vec2i(i-1,j-1),vec2i(0),size-vec2i(1));
            var tap: vec4f = textureLoad(worldTex,pos,0);
            var c: vec3f = tap.rgb;
            if (tap.a<0.0) {
                var delta: vec2f = vec2f(pos)-p;
                var w: f32 = 1.0/(1.0+dot(delta,delta)*1.31);
                wet += vec4f(c,1.0)*w;
            }
            if (i > 0 && i < 3 && j > 0 && j < 3) {
                lo = min(lo,c);
                hi = max(hi,c);
            }
            v += c*wx[i]*wy[j];
        }
    }
    var z: f32 = textureLoad(worldTex,clamp(vec2i(p+vec2f(0.5)),vec2i(0),size-vec2i(1)),0).a;
    var radiance: vec3f = clamp(v,lo,hi);
    if (z<0.0) { radiance = mix(radiance,wet.rgb/max(wet.a,0.001),0.71); }
    return vec4f(radiance,abs(z));
}

fn draw(uv: vec2f) -> vec4f {
    var scene: vec4f = reconstruct(uv);
    var grit: f32 = hashCell(floor(uv*uniforms.resolution))-0.5;
    return vec4f(clamp(expose(scene.rgb+cinders(viewRay(uv),scene.a))+vec3f(0.013*grit),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

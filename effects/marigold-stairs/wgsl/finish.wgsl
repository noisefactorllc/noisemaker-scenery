// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    turquoise: f32,
    sunlight: f32,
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
    return displayColor*((0.761+bright/(1.0+2.731*bright))/max(0.761,top));
}

fn phase() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn camera() -> vec3f {
    var t: f32 = phase();
    return vec3f(-1.191+1.317*(uniforms.travel-0.5),1.231+0.387*(uniforms.altitude-0.5),1.431*(uniforms.approach-0.5)+0.111*sin(t*2.0));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = phase();
    var portrait: f32 = 1.0-smoothstep(0.661,1.491,uniforms.resolution.x/uniforms.resolution.y);
    var gate: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.281);
    var yz: vec2f = turn(vec2f(gate.y,1.071-0.283*portrait),-0.171+0.031*cos(t));
    var xz: vec2f = turn(vec2f(gate.x,yz.y),0.071+0.041*sin(t)-0.111*portrait);
    return normalize(vec3f(xz.x,yz.x,max(0.001,xz.y)));
}

// World-aligned sheets, each with its own wind phase and focus distance.
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 7; k++) {
        var z: f32 = f32(k)*2.45+1.5;
        var dist: f32 = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        var p: vec2f = eye.xy+ray.xy*dist;
        var span: f32 = 0.56+0.04*z;
        var flow: vec2f = (p-(vec2f(1.3*sin(t+z),0.56*cos(t*2.0+z))))/span+vec2f(z*17.0);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id,hashCell(cell+vec2f(3.0,27.0)));
        var delta: vec2f = fract(flow)-vec2f(0.5)-(shift-vec2f(0.5))*0.65;
        delta += vec2f(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        var blur: f32 = 0.0024*abs(dist-6.0*uniforms.focus-1.2);
        var rad: f32 = (0.0027+0.004*id+blur+dist*0.00074)/span;
        var r: f32 = dot(delta,delta)/sq(rad);
        var shine: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = (1.0-smoothstep(0.19,0.39,ray.y))*(1.0-smoothstep(3.01,6.11,p.y))*smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3f(1.97,0.917,0.137)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*uniforms.motes;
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
    for (var j: i32 = 0; j < 4; j++) {
        for (var i: i32 = 0; i < 4; i++) {
            var pos: vec2i = clamp(base+vec2i(i-1,j-1),vec2i(0),size-vec2i(1));
            var c: vec3f = textureLoad(worldTex,pos,0).rgb;
            if (i > 0 && i < 3 && j > 0 && j < 3) {
                lo = min(lo,c);
                hi = max(hi,c);
            }
            v += c*wx[i]*wy[j];
        }
    }
    var z: f32 = textureLoad(worldTex,clamp(vec2i(p+vec2f(0.5)),vec2i(0),size-vec2i(1)),0).a;
    return vec4f(clamp(v,lo,hi),z);
}
fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = reconstruct(uv);
    var radiance: vec3f = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

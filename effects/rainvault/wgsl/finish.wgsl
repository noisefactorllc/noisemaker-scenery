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
@group(0) @binding(2) var lightTex: texture_2d<f32>;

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
    return vec3f(0.791*(uniforms.travel-0.5),0.839+0.37*(uniforms.altitude-0.5),1.37*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var yz: vec2f = turn(vec2f(film.y,0.89),-(0.099+0.033*(uniforms.altitude-0.5)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.12*(uniforms.travel-0.5)-0.036);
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

// World-aligned sheets, each with its own wind phase and focus distance.
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 7; k++) {
        var z: f32 = f32(k)*2.45+1.5;
        var dist: f32 = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        var p: vec2f = eye.xy+ray.xy*dist;
        var span: f32 = 0.56+0.04*z;
        var flow: vec2f = (p-(vec2f(0.43*sin(t+z)+0.057*sin(t*3.0+z),0.17*cos(t*2.0+z))))/span+vec2f(z*17.0);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id,hashCell(cell+vec2f(3.0,27.0)));
        var delta: vec2f = fract(flow)-vec2f(0.5)-(shift-vec2f(0.5))*0.65;
        delta += vec2f(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        var blur: f32 = 0.0024*abs(dist-6.0*uniforms.focus-1.2);
        var rad: f32 = (0.0017+0.0023*id+0.38*blur+dist*0.00061)/span;
        var r: f32 = dot(delta,delta)/sq(rad);
        var shine: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3f(2.71,1.84,0.59)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*uniforms.motes;
}

fn tap(pixel: vec2i, d: f32) -> vec4f {
    var fog: vec4f = textureLoad(lightTex,pixel,0);
    var w: f32 = 1.0/(1.0+sq((fog.a-d)*2.1));
    return vec4f(w*fog.rgb,w);
}

fn radianceAt(uv: vec2f, depth: f32) -> vec3f {
    var size: vec2f = vec2f(textureDimensions(lightTex,0));
    var xy: vec2f = clamp(uv*size-vec2f(0.5),vec2f(0.0),size-vec2f(1.001));
    var i: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var d: f32 = min(20.0,depth);
    var sum: vec4f = mix(mix(tap(i,d),tap(i+vec2i(1,0),d),f.x),
                   mix(tap(i+vec2i(0,1),d),tap(i+vec2i(1,1),d),f.x),f.y);
    var air: vec3f = sum.rgb/max(0.002,sum.w);
    var ambient: f32 = mix(1.0-exp(-0.055*d*uniforms.veil),air.r,smoothstep(0.04,0.72,sum.a));
    var scatter: f32 = air.g*smoothstep(0.02,0.62,sum.a);
    return vec3f(0.117,0.281,0.391)*ambient*smoothstep(2.37,12.1,d)+vec3f(1.0,0.81,0.49)*scatter;
}

fn draw(uv: vec2f) -> vec4f {
    var i: vec2i = vec2i(uv*vec2f(textureDimensions(fernTex,0)));
    var s: vec4f = textureLoad(fernTex,i,0);
    var ray: vec3f = viewRay(uv);
    var eye: vec3f = camera();
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var jitter: f32 = hashCell(vec2f(i));
    var light: vec3f = s.rgb*exp(-0.047*min(s.a,23.0)*uniforms.veil);
    light += radianceAt(uv,s.a)+scatter(eye,ray,s.a,t);
    light *= 0.91;
    return vec4f(clamp(expose(light)+vec3f((jitter-0.5)*0.006),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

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
    suspension: f32,
    striation: f32,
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

fn passage(z: f32) -> f32 {
    var a: f32 = 0.25*z+6.28318530718*fract(uniforms.time);
    return 0.611*sin(2.0*a)+0.321*sin(3.0*a+0.713)+0.157*sin(5.0*a-0.617);
}

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var z: f32 = 0.571+0.397*(uniforms.approach-0.5);
    var x: f32 = mix(passage(z),passage(5.37),0.433)+0.25*(uniforms.travel-0.5)+0.109*sin(3.0*phase);
    return vec3f(x,1.041+0.56*uniforms.altitude+0.079*cos(3.0*phase),z);
}

fn viewRay(uv: vec2f) -> vec3f {
    var eye: vec3f = camera();
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.31);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,-0.029*sin(2.0*phase+0.58));
    var yz: vec2f = turn(vec2f(film.y,0.937),-0.013-0.041*sin(3.0*phase));
    var turnAngle: f32 = 0.201*(passage(5.37)-eye.x)-0.047+0.019*sin(phase);
    var xz: vec2f = turn(vec2f(film.x,yz.y),turnAngle);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

// World-aligned sheets, each with its own wind phase and focus distance.
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 7; k++) {
        var z: f32 = 25.13274123*fract(f32(k)/7.0-fract(uniforms.time));
        var dist: f32 = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        var p: vec2f = eye.xy+ray.xy*dist;
        var span: f32 = 0.71+0.036*f32(k);
        var flow: vec2f = (p-(vec2f(0.63*sin(t+f32(k)),0.31*cos(t*2.0+f32(k)))))/span+vec2f(f32(k)*17.0);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id,hashCell(cell+vec2f(3.0,27.0)));
        var delta: vec2f = fract(flow)-vec2f(0.5)-(shift-vec2f(0.5))*0.65;
        delta += vec2f(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        var blur: f32 = 0.0024*abs(dist-6.0*uniforms.focus-1.2);
        var rad: f32 = (0.0027+0.004*id+blur+dist*0.00074)/span;
        var r: f32 = dot(delta,delta)/sq(rad);
        var shine: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = (1.0-smoothstep(16.0,24.0,z))*smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3f(2.0,1.24706,0.41569)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*uniforms.motes;
}

fn intensity(c: vec3f) -> f32 { return dot(c,vec3f(0.299,0.587,0.114)); }

fn resolve(p: vec2i) -> vec3f {
    var hi: vec2i = vec2i(textureDimensions(worldTex,0))-vec2i(1);
    var c: vec4f = textureLoad(worldTex,p,0);
    var l: vec4f = textureLoad(worldTex,max(p-vec2i(1,0),vec2i(0)),0);
    var r: vec4f = textureLoad(worldTex,min(p+vec2i(1,0),hi),0);
    var b: vec4f = textureLoad(worldTex,max(p-vec2i(0,1),vec2i(0)),0);
    var t: vec4f = textureLoad(worldTex,min(p+vec2i(0,1),hi),0);
    var jump: vec2f = abs(vec2f(r.a-l.a,t.a-b.a))/max(0.1,c.a);
    var silhouette: vec2f = smoothstep(vec2f(0.04),vec2f(0.32),jump);
    var gx: f32 = abs(intensity(r.rgb-l.rgb))+0.34*silhouette.x;
    var gy: f32 = abs(intensity(t.rgb-b.rgb))+0.34*silhouette.y;
    var contrast: f32 = abs(intensity(4.0*c.rgb-l.rgb-r.rgb-b.rgb-t.rgb));
    var detail: f32 = contrast/(0.10+contrast+gx+gy);
    var edge: f32 = max(silhouette.x,silhouette.y);
    var direction: f32 = (gx+0.023)/(gx+gy+0.046);
    var along: vec3f = mix(l.rgb+r.rgb,t.rgb+b.rgb,mix(direction,0.5,edge*0.28));
    var blend: f32 = mix(0.041+0.079*detail,0.51,edge);
    return mix(c.rgb,0.5*along,blend);
}

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = textureLoad(worldTex,pixel,0);
    var radiance: vec3f = resolve(pixel)+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

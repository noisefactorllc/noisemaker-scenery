// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    spread: f32,
    wind: f32,
    veil: f32,
    resin: f32,
    sunset: f32,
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

fn camera() -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    return vec3f(0.11+1.28*(uniforms.travel-0.5),1.81+0.71*(uniforms.altitude-0.5)+0.057*sin(3.0*t),-0.33+1.72*(uniforms.approach-0.5)+0.27*sin(2.0*t));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.32);
    var yz: vec2f = turn(vec2f(film.y,0.896),-0.047+0.03*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.117*(uniforms.travel-0.5)+0.034);
    return normalize(vec3f(xz.x,yz.x,xz.y));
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
        var flow: vec2f = (p-(vec2f(1.56*sin(t*2.0+z),0.81*cos(t+z))))/span+vec2f(z*17.0);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id,hashCell(cell+vec2f(3.0,27.0)));
        var delta: vec2f = fract(flow)-vec2f(0.5)-(shift-vec2f(0.5))*0.53;
        delta += vec2f(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        var blur: f32 = 0.0024*abs(dist-6.0*uniforms.focus-1.2);
        var rad: f32 = (0.0019+0.0031*id+0.44*blur+dist*0.00074)/span;
        var r: f32 = dot(delta,delta)/sq(rad);
        var shine: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3f(3.11,1.51,0.39)*(exp(-r)+0.058*exp(-0.14*r))*(1.0-smoothstep(0.092,0.148,length(delta)))*fade*shine/(1.0+blur*82.0);
    }
    light *= 0.19;
    // A backlit seed has fine vanes around a dark moving husk.
    for (var i: i32 = 0; i < 4; i++) {
        var k: f32 = f32(i);
        var z: f32 = 3.76+k*0.927+0.471*cos(t+k);
        var d: f32 = (z-eye.z)/max(0.07,ray.z);
        if (d < 0.21 || d > depth) { continue; }
        var a: f32 = k*3.11;
        var stem: vec2f = vec2f(2.41+0.55*k+1.64*sin(t+a),1.74+0.44*cos(t*2.0+a));
        var q: vec2f = eye.xy+ray.xy*d-stem;
        if (length(q) > 0.18) { continue; }
        q = turn(q,0.44*sin(t*3.0+a)+0.19*k);
        var radius: f32 = length(q);
        var blur: f32 = 0.001*abs(d-4.7*uniforms.focus-1.41);
        var width: f32 = 0.0011+0.00057*d+blur;
        var radial: vec2f = q/max(0.0001,radius);
        var feather: f32 = noise2(7.14*radial+vec2f(k*11.0));
        var halo: f32 = exp(-403.0*sq(radius))*smoothstep(-0.021,0.061,q.y);
        var silk: f32 = halo*(0.051+0.76*smoothstep(0.48,0.88,feather));
        var glint: f32 = exp(-sq(radius/width));
        var fiber: f32 = exp(-sq((q.x-0.091*q.y)/width))*smoothstep(-0.12,-0.061,q.y)*smoothstep(0.0,0.021,-q.y);
        light += vec3f(4.31,2.04,0.83)*(silk+glint+0.16*fiber)*smoothstep(0.0,0.39,depth-d);
    }
    return light*uniforms.motes;
}


// Opposing depth slopes cancel on a flat slope and accumulate in
// fissures, at fork joints and beneath overhanging roots.
fn obscurance(uv: vec2f, depth: f32) -> f32 {
    if (depth > 36.0) { return 1.0; }
    var sum: f32 = 0.0;
    var size: vec2i = vec2i(textureDimensions(worldTex,0));
    var center: vec2i = vec2i(uv*vec2f(size));
    var r: f32 = clamp(0.118*min(uniforms.resolution.x*1.32,uniforms.resolution.y)/max(0.21,depth),2.0,22.0);
    var spoke: vec2f = vec2f(0.942,0.335);
    for (var j: i32 = 0; j<8; j++) {
        var pixels: f32 = 1.0+r*(0.089+0.11*f32(j));
        var span: vec2f = floor(spoke*pixels+vec2f(0.5));
        var shift: vec2i = vec2i(span);
        var a: f32 = textureLoad(worldTex,clamp(center-shift,vec2i(0),size-vec2i(1)),0).a;
        var b: f32 = textureLoad(worldTex,clamp(center+shift,vec2i(0),size-vec2i(1)),0).a;
        var delta: vec2f = vec2f(depth)-vec2f(a,b);
        var len: f32 = depth*length(span)/min(uniforms.resolution.x*1.32,uniforms.resolution.y);
        var slope: vec2f = delta*inverseSqrt(delta*delta+vec2f(1.31*len*len+0.000003));
        var weight: vec2f = vec2f(1.0)-smoothstep(vec2f(0.097),vec2f(0.49),abs(delta));
        var factor: f32 = slope.x*weight.x+slope.y*weight.y;
        sum += clamp(factor-0.11,0.0,1.71);
        spoke = vec2f(0.36236*spoke.x-0.93204*spoke.y,0.93204*spoke.x+0.36236*spoke.y);
    }
    return exp(-sum*0.12);
}

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = textureLoad(worldTex,pixel,0);
    var radiance: vec3f = sampleColor.rgb*obscurance(uv,sampleColor.a)+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

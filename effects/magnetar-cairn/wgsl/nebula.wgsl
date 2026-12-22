// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    umbra: f32,
    storm: f32,
    corona: f32,
    current: f32,
    flux: f32,
    lift: f32,
    mercury: f32,
    roughness: f32,
    dustfall: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var mistTex: texture_2d<f32>;
@group(0) @binding(3) var vaporTex: texture_2d<f32>;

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
    for (var i: i32 = 0; i < 4; i++) {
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

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = clockPhase();
    var x: f32 = 2.18*(uniforms.travel-0.5)+0.366*sin(2.0*t);
    var y: f32 = 1.614+0.761*(uniforms.altitude-0.5)+0.053*sin(t*3.0);
    var z: f32 = 2.99*(uniforms.approach-0.5);
    return vec3f(x,y,z);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var up: f32 = 1.0-smoothstep(0.62,1.55,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.188);
    p = turn(p,0.032*sin(2.0*t+0.451));
    var yz: vec2f = turn(vec2f(p.y,0.967-0.437*up-0.061*(uniforms.approach-0.5)),-0.003+0.064*(uniforms.altitude-0.5)+0.024*cos(t+0.17));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.127*(uniforms.travel-0.5)+0.079*up+0.056*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn ridge(d: f32, w: f32) -> f32 { return exp(-sq(d/w)); }

fn eclipseAxis(t: f32) -> vec3f {
    return normalize(vec3f(0.342+0.026*cos(t),0.332+0.019*sin(t),1.0));
}

fn clouds(p: vec2f) -> vec4f {
    var uv: vec2f = fract(p)*512.0-vec2f(0.5);
    if (min(uv.x,uv.y)>=0.0 && max(uv.x,uv.y)<511.0) { return textureSampleLevel(mistTex,fieldSampler,fract(p),0.0); }
    var a: vec2i = (vec2i(floor(uv))+vec2i(512))%vec2i(512);
    var b: vec2i = (a+vec2i(1))%vec2i(512);
    var x: vec4f = textureLoad(mistTex,a,0);
    var y: vec4f = textureLoad(mistTex,vec2i(b.x,a.y),0);
    var z: vec4f = textureLoad(mistTex,vec2i(a.x,b.y),0);
    var w: vec4f = textureLoad(mistTex,b,0);
    var f: vec2f = fract(uv);
    return mix(mix(x,y,f.x),mix(z,w,f.x),f.y);
}

fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
// A directional sky shared by the direct view, liquid metal and droplets.
// Follow a curved density field through the storm with a short front-to-back
// integral. Transmitted plasma flares through thin spots in the cloud wall.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = clockPhase();
    var dir: vec2f = vec2f((pixel.x/1024.0-0.5)*2.431,pixel.y/384.0);
    // Give the horizon the most samples and extend the tail up to the zenith.
    if (dir.y>0.5) { dir.y = 0.5-0.5*log(max(0.00001,2.0*(1.0-dir.y))); }
    var axis: vec3f = eclipseAxis(t);
    var pole: vec2f = vec2f(atan2(axis.x,axis.z),axis.y/length(axis.xz));
    var q: vec2f = dir-pole;
    var r: f32 = length(q);
    var swell: vec2f = vec2f(cos(t),sin(t));
    var v: vec2f = turn(q,-1.211*exp(-2.71*r)+0.061*sin(t));
    var u: vec2f = v*vec2f(0.471,1.031)+0.067*swell;
    var a: vec4f = clouds(u);
    var knot: vec2f = 0.139*turn(a.xy-vec2f(0.5),a.z*3.71+0.391);
    var b: vec4f = clouds(u+knot+vec2f(0.31,0.041));
    var vortex: vec2f = u+0.071*(b.xz-vec2f(0.5))+0.021*(a.wz-vec2f(0.5))+0.511*knot;
    var flame: vec4f = clouds(vortex*2.33);
    var stripe: f32 = abs(0.461*b.z+0.41*a.x+0.139*flame.w-0.537);
    var hole: f32 = 0.071*bell(r*5.31)+0.13*bell(dir.y*6.1);
    var charge: f32 = 0.337*uniforms.storm-0.159+0.411*(a.y-0.5)+0.271*(b.z-0.5);
    var energy: f32 = 0.691+0.417*uniforms.storm;
    var low: f32 = exp(-4.31*dir.y);
    var light: vec3f = vec3f(0.0);
    var tr: f32 = 1.0;
    for (var j: i32 = 0; j<8; j++) {
        var z: f32 = f32(j)/7.0;
        var p: vec3f = vec3f(vortex+0.171*z*q,0.377*z+0.053*swell.x);
        var n: vec2f = volumeAt(p);
        var fine: vec2f = volumeAt(p*5.217+vec3f(0.121*b.w,0.113*n.x,0.071*swell.y));
        var d: f32 = n.x+0.471*(fine.x-0.5)+0.261*(flame.z-0.5)+charge-hole;
        var tau: f32 = smoothstep(0.416,0.751,d)*0.773;
        var direct: f32 = sat(0.153-0.331*n.y-0.151*fine.y-3.107*(d-0.57));
        var shadow: vec3f = vec3f(0.011,0.0023,0.0067)*(0.463+1.39*fine.x);
        var scatter: vec3f = vec3f(0.531,0.019,0.027)*(sq(direct)+0.093*sq(flame.w));
        light += tr*tau*(shadow+scatter+vec3f(0.151,0.037,0.039)*low);
        tr *= 1.0-tau;
        if (tr<0.017) { break; }
    }
    var fork: f32 = bell(stripe*113.0)*pow(sat(flame.x+0.387*flame.z),3.0);
    var plasma: vec3f = vec3f(1.623,0.011,0.017)*(0.147+0.911*sq(b.y)+1.093*sq(flame.z));
    plasma += vec3f(3.911,0.087,0.031)*(0.173+0.827*uniforms.storm)*fork;
    var cirrus: vec4f = clouds(vortex*4.33+0.057*flame.xw);
    var jets: f32 = sq(sat(1.0-abs(0.451*flame.x+0.371*cirrus.w+0.211*b.y-0.541)*27.0));
    plasma += vec3f(1.771,0.139,0.073)*jets*sq(cirrus.w);
    light += tr*plasma+vec3f(1.173,0.035,0.016)*tr*sq(1.0-tr)*sq(flame.w);
    light += vec3f(0.717,0.217,0.167)*sq(low);
    light += vec3f(2.431,0.073,0.017)*sq(1.0-tr)*fork*sq(cirrus.z);
    return vec4f(light*energy,tr);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }

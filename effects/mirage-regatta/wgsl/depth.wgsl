// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    spray: f32,
    daylight: f32,
    caustics: f32,
    breakers: f32,
    cloudsHigh: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var seaTex: texture_2d<f32>;
@group(0) @binding(2) var boundTex: texture_2d<f32>;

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

fn tau() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }

fn camera() -> vec3f {
    var t: f32 = tau();
    return vec3f(1.917*(uniforms.travel-0.5),0.711+0.517*uniforms.altitude+0.117*sin(4.0*t),1.717*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.61,1.4,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.11);
    p = turn(p,0.021*sin(3.0*t)+0.015*sin(t));
    var yz: vec2f = turn(vec2f(p.y,0.917-0.341*tall),0.009+0.013*sin(t)+0.009*sin(5.0*t)-0.142*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.111*(uniforms.travel-0.5)+0.039*sin(t)-0.251*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

// Clip the ray to each block. Within a cell the gap from the water
// is quadratic in distance, including at grazing angles.
fn surface(eye: vec3f, ray: vec3f, stepX: f32) -> f32 {
    if (ray.y>= -0.0013) { return 501.0; }
    var slope: f32 = -ray.y;
    var plane: f32 = eye.y/slope;
    if (slope<0.017) { return plane; }
    var start: vec2f = (eye.xz+vec2f(stepX,0.0))*64.0;
    var walk: vec2f = ray.xz*64.0;
    var dir: vec2f = step(vec2f(0.0),walk);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(walk),vec2f(0.000001));
    var s: f32 = (eye.y-0.469)/slope;
    if (s*ray.z>4.31 || s*ray.x>0.79) { s = (eye.y-0.181)/slope; }
    for (var stepIndex: i32 = 0; stepIndex<68; stepIndex++) {
        var local: vec2f = start+s*walk;
        var base: vec2f = floor((local+0.00029*(dir-vec2f(0.5)))/8.0);
        var exitAt: vec2f = ((base+dir)*8.0-start)*inv;
        var end: f32 = min(exitAt.x,exitAt.y);
        var cell: vec2i = (vec2i(base)+vec2i(96,64)*16)%vec2i(96,64);
        var caps: vec2f = textureLoad(boundTex,cell,0).xy;
        var nearWave: bool = s*ray.z<6.0 && abs(s*ray.x)<5.69;
        var cap: f32 = caps.x;
        if (nearWave) { cap = caps.y; }
        var t: f32 = max(s,(eye.y-cap)/slope);
        if (t<=end) {
            for (var j: i32 = 0; j<17; j++) {
                if (t>end) { break; }
                var at: vec2f = start+t*walk;
                var tile: vec2f = floor(at+0.00031*(dir-vec2f(0.5)));
                var farP: vec2f = (tile+dir-start)*inv;
                var hi: f32 = min(end,min(farP.x,farP.y));
                var loCell: vec2i = (vec2i(tile)+vec2i(768,512)*16)%vec2i(768,512);
                var hiCell: vec2i = (loCell+vec2i(1))%vec2i(768,512);
                var a: vec4f = textureLoad(seaTex,loCell,0);
                var b: vec4f = textureLoad(seaTex,vec2i(hiCell.x,loCell.y),0);
                var c: vec4f = textureLoad(seaTex,vec2i(loCell.x,hiCell.y),0);
                var d: vec4f = textureLoad(seaTex,hiCell,0);
                var h: vec4f = vec4f(a.x,b.x,c.x,d.x);
                if (nearWave) { h += 0.271*vec4f(a.w,b.w,c.w,d.w); }
                var height: f32 = eye.y-t*slope;
                if (eye.y-hi*slope<=max(max(h.x,h.y),max(h.z,h.w))) {
                    var p: vec2f = at-tile;
                    var g: vec2f = vec2f(h.y,h.z)-vec2f(h.x);
                    var crossTerm: f32 = h.x-h.y-h.z+h.w;
                    var cc: f32 = height-h.x-dot(g,p)-crossTerm*p.x*p.y;
                    var bb: f32 = -slope-dot(g,walk)-crossTerm*dot(p,walk.yx);
                    var aa: f32 = -crossTerm*walk.x*walk.y;
                    if (cc<=0.0) { return t; }
                    var disc: f32 = bb*bb-4.0*aa*cc;
                    if (disc>=0.0) {
                        var denom: f32 = sqrt(disc)-bb;
                        if (denom>0.0) {
                            var dt: f32 = 2.0*cc/denom;
                            if (dt<=hi-t+0.000002) { return t+dt; }
                        }
                    }
                }
                t = hi+0.000003;
            }
        }
        s = end+0.000005;
    }
    return plane;
}
fn draw(uv: vec2f) -> vec4f {
    var d: f32 = surface(camera(),viewRay(uv),tau()*1.909859317);
    return vec4f(d,0.0,0.0,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

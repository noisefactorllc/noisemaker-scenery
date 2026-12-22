// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    aurora: f32,
    lichen: f32,
    foliage: f32,
    ripples: f32,
    stars: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var crestTex: texture_2d<f32>;
@group(0) @binding(2) var patchTex: texture_2d<f32>;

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

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cp(q: f32) -> f32 { return 6.28318530718*fract(q/24.0); }
fn tile(p: vec2f, count: vec2f) -> f32 {
    var l: vec2f = floor(p);
    var f: vec2f = fract(p);
    f *= f*(vec2f(3.0)-2.0*f);
    var a: vec2f = l-count*floor(l/count);
    var b: vec2f = a+vec2f(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}

fn braid(z: f32) -> f32 {
    var a: f32 = cp(z);
    return 0.497*sin(a*2.0-0.97)+0.307*cos(a*3.0+0.913)-0.533*sin(a-0.56);
}

fn camera() -> vec3f {
    var t: f32 = wave();
    var z: f32 = fract(uniforms.travel)*24.0;
    var x: f32 = 0.617*braid(z+1.33)+2.511*(uniforms.drift-0.5)+0.147*sin(t);
    var h: f32 = 1.313+0.719*(uniforms.altitude-0.5)+0.079*cos(cp(z)*2.0-1.681);
    return vec3f(x,h,z);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var tall: f32 = 1.0-smoothstep(0.67,1.537,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.211*uniforms.resolution.x);
    p = turn(p,0.0091*sin(t*2.0+0.37));
    var yz: vec2f = turn(vec2f(p.y,1.031-0.193*tall),0.073+0.097*(uniforms.altitude-0.51)+0.014*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.026+0.057*tall-0.039*sin(t+0.71)+0.101*(uniforms.drift-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn anchor() -> f32 { return floor(camera().z*32.0); }
// Sum the slopes of dispersive capillaries. Opposite sweeps carry
// the small ripples through the wider standing wave at the fork.
fn waterNormal(p: vec2f) -> vec3f {
    var t: f32 = wave();
    var a: f32 = cp(p.y);
    var u: f32 = cos(3.11*p.x+19.0*a-2.0*t+0.57*sin(3.0*a));
    var v: f32 = cos(-9.611*p.x+33.0*a+3.0*t+1.1*u);
    var w: f32 = cos(12.0*p.x+57.0*a-4.0*t+0.71*v);
    var grit: f32 = tile(p*vec2f(13.17,29.0),vec2f(1024.0,696.0))-0.5;
    var fine: f32 = tile(p*vec2f(16.67,49.0)+vec2f(0.39*v,0.39*u),vec2f(1024.0,1176.0))-0.5;
    return normalize(vec3f((u-1.41*v+0.71*w+1.57*fine)*0.0057*uniforms.ripples,1.0,(2.37*u+1.03*v-0.56*w+1.937*grit+0.641*fine)*0.0073*uniforms.ripples));
}
// Solve for the nearest crossing on each bilinear patch, including
// the double root along the skyline of an arch.
fn patchTrace(eye: vec3f, ray: vec3f, span: f32) -> f32 {
    var size: f32 = 32.0;
    var offset: vec2f = vec2f(575.5,-0.5-anchor());
    var q: vec2f = eye.xz*size+offset;
    var v: vec2f = ray.xz*size;
    var cell: vec2f = floor(q);
    var positive: vec2f = step(vec2f(0.0),v);
    var side: vec2f = positive*2.0-vec2f(1.0);
    var stride: vec2f = vec2f(1.0)/max(abs(v),vec2f(0.000001));
    var edges: vec2f = abs(positive-fract(q))*stride;
    var entry: f32 = 0.0;
    for (var k: i32 = 0; k<20; k++) {
        // Offsets span the entire bounded ray interval in both maps.
        var ix: i32 = i32(cell.x);
        var iz: i32 = i32(cell.y);
        var lo: vec2i = clamp(vec2i(ix,iz),vec2i(0),vec2i(1151,767));
        var corners: vec4f = textureLoad(patchTex,lo,0);
        if (ix<0) { corners = corners.xxzz; }
        var endT: f32 = min(min(edges.x,edges.y),span);
        var lengthT: f32 = max(0.0,endT-entry);
        var a: vec2f = q-cell+entry*v;
        var b: vec2f = v*lengthT;
        var xy: f32 = corners.x+corners.w-corners.y-corners.z;
        var grad: vec2f = corners.yz-vec2f(corners.x);
        var c: f32 = eye.y+ray.y*entry-(corners.x+dot(grad,a)+xy*a.x*a.y);
        if (c<=0.0) { return entry; }
        var slope: f32 = dot(grad+xy*a.yx,b)-ray.y*lengthT;
        var curve: f32 = -xy*b.x*b.y;
        var disc: f32 = slope*slope-4.0*c*curve;
        if (disc>=0.0) {
            var den: f32 = slope+sqrt(disc);
            if (den>=2.0*c) { return entry+lengthT*(2.0*c/den); }
        }
        if (endT>=span) { break; }
        if (edges.x<edges.y) {
            cell.x += side.x;
            edges.x += stride.x;
        } else {
            cell.y += side.y;
            edges.y += stride.y;
        }
        entry = endT;
    }
    return 211.0;
}

fn ceilingAt(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(p.x*32.0+576.0,p.y*32.0-anchor());
    return textureLoad(crestTex,clamp(vec2i(q/6.0),vec2i(0),vec2i(191,127)),0);
}

fn march(eye: vec3f, ray: vec3f, last: f32, start: f32) -> f32 {
    for (var stepId: i32 = 0; stepId<24; stepId++) {
        var d: f32 = start+f32(stepId)*1.46;
        if (d>last) { break; }
        var coarse: vec4f = ceilingAt(eye.xz+ray.xz*(d+0.73));
        if (eye.y+ray.y*d+min(0.0,ray.y*1.46)>coarse.x+0.0001) { continue; }
        for (var row: i32 = 0; row<4; row++) {
            var a: f32 = d+f32(row)*0.365;
            if (a>=last) { break; }
            var peak: vec4f = ceilingAt(eye.xz+ray.xz*(a+0.1825));
            var p: vec3f = eye+ray*a;
            if (p.y+min(0.0,ray.y*0.365)>peak.z+0.0001) { continue; }
            var hit: f32 = patchTrace(p,ray,min(last-a,0.365));
            if (hit<1.0) { return a+hit; }
        }
    }
    return 211.0;
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    if (ray.y>=0.0) { return vec4f(211.0); }
    var maxT: f32 = min(34.0,23.737/max(0.01,ray.z));
    var soak: f32 = -eye.y/ray.y;
    var first: f32 = max(0.131,(eye.y-1.065)/max(0.00001,-ray.y));
    var land: f32 = march(eye,ray,min(maxT,soak+0.031),first);
    if (soak<land && soak<maxT) {
        var point: vec3f = eye+ray*soak;
        var bounce: vec3f = reflect(ray,waterNormal(point.xz));
        var reach: f32 = min(14.0,(23.749-point.z+eye.z)/max(0.017,bounce.z));
        var bank: f32 = march(point,bounce,reach,0.001);
        return vec4f(soak,bank,1.0,1.0);
    }
    return vec4f(land,211.0,0.0,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

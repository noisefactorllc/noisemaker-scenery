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
    orbHeight: f32,
    orbit: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var binsTex: texture_2d<f32>;
@group(0) @binding(4) var landTex: texture_2d<f32>;
@group(0) @binding(5) var peakTex: texture_2d<f32>;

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
    var a: f32 = tau();
    return vec3f(2.631*(uniforms.travel-0.5)+0.451*sin(2.0*a),1.071+1.141*uniforms.altitude,3.271*(uniforms.approach-0.5));
}
fn source() -> vec3f {
    return vec3f(0.513,4.141+1.971*uniforms.orbHeight,13.1);
}
fn viewRay(uv: vec2f) -> vec3f {
    var phase: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.61,1.37,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.201);
    film = turn(film,0.017*sin(phase)+0.017*sin(3.0*phase));
    var offset: vec3f = source()-camera();
    var yaw: f32 = atan2(offset.x,offset.z)-0.193+0.211*tall+0.045*sin(phase)+0.057*sin(2.0*phase);
    var pitch: f32 = atan2(offset.y,length(offset.xz))-0.117-0.051*tall;
    var yz: vec2f = turn(vec2f(film.y,0.989-0.369*tall),-pitch);
    var xz: vec2f = turn(vec2f(film.x,yz.y),-yaw);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn polarity(x: f32) -> f32 { return 2.0*step(0.0,x)-1.0; }

fn reciprocal(ray: vec3f) -> vec3f {
    var direction: vec3f = 2.0*step(vec3f(0.0),ray)-vec3f(1.0);
    return direction/max(abs(ray),vec3f(0.0000001));
}

// Transform into crystal coordinates before clipping. Each cut removes
// a pair of opposing corners. The same planes give the normals at the hit.
fn cutA(k: f32) -> vec3f { return vec3f(1.0,0.193*k,0.83); }
fn cutB(k: f32) -> vec3f { return vec3f(-0.78,0.127*k,1.0); }
fn cutC(k: f32) -> vec3f { return vec3f(0.63*k,1.0,-0.97); }
fn cutD(k: f32) -> vec3f { return vec3f(-0.41,1.0,0.91); }
fn cutE(k: f32) -> vec3f { return vec3f(1.0,-1.0,0.29*k); }
fn cutF(k: f32) -> vec3f { return vec3f(0.88,0.86,-0.19*k); }

fn limitsA(k: f32, blocky: f32) -> vec3f {
    return vec3f(1.21+0.17*k,1.32-0.19*k,1.28+0.23*k)+vec3f(0.391,0.397,0.711)*blocky;
}
fn limitsB(k: f32, blocky: f32) -> vec3f {
    return vec3f(1.42-0.21*k,1.19+0.19*k,1.22-0.11*k)+vec3f(0.771,0.791,0.633)*blocky;
}

fn clipSlabs(o: vec3f, d: vec3f, ext: vec3f, span: vec2f) -> vec2f {
    var inv: vec3f = reciprocal(d);
    var a: vec3f = (-ext-o)*inv;
    var b: vec3f = (ext-o)*inv;
    var enter: vec3f = min(a,b);
    var leave: vec3f = max(a,b);
    return vec2f(max(max(enter.x,enter.y),max(enter.z,span.x)),min(min(leave.x,leave.y),min(leave.z,span.y)));
}
fn axesA(q: vec3f, k: f32) -> vec3f {
    return vec3f(dot(cutA(k),q),dot(cutB(k),q),dot(cutC(k),q));
}
fn axesB(q: vec3f, k: f32) -> vec3f {
    return vec3f(dot(cutD(k),q),dot(cutE(k),q),dot(cutF(k),q));
}
// Cut fissures into the solid after analytic clipping. The interval
// bounds the search even for a grazing ray through a narrow chip.
fn facets(p: vec3f) -> vec3f {
    return vec3f(dot(p,vec3f(1.91,-0.31,0.57)),dot(p,vec3f(0.51,1.37,0.47)),dot(p,vec3f(-0.91,0.69,2.11)));
}
fn chisel(q: vec3f, k: f32) -> f32 {
    var p: vec3f = q+vec3f(k,0.411*k,-0.731*k);
    var a: vec3f = abs(fract(facets(p))-vec3f(0.5));
    var ridge: f32 = max(a.x,max(a.y,a.z));
    var b: vec3f = abs(fract(4.37*p.zxy+1.61*a)-vec3f(0.5));
    var seam: f32 = min(b.x,min(b.y,b.z));
    return 0.009+0.149*ridge+0.119*seam+0.183*max(0.0,0.161-abs(a.x-a.y));
}
fn relief(q: vec3f, k: f32) -> f32 {
    var r: vec3f = max(abs(q),max(abs(axesA(q,k))/limitsA(k,0.0),abs(axesB(q,k))/limitsB(k,0.0)));
    return max(r.x,max(r.y,r.z))-1.0+chisel(q,k);
}
// Walk the ray between creases of the folded coordinates. While those
// slopes are fixed, the active support planes bound the largest facets
// from below. The seam can close from either side of each groove.
fn nearestCut(v: vec3f) -> f32 { return min(v.x,min(v.y,v.z)); }
fn leading(p: vec3f, slope: vec3f) -> vec2f {
    var x: vec3f = abs(p);
    if (x.x>=max(x.y,x.z)) { return vec2f(x.x,polarity(p.x)*slope.x); }
    if (x.y>=x.z) { return vec2f(x.y,polarity(p.y)*slope.y); }
    return vec2f(x.z,polarity(p.z)*slope.z);
}
fn crag(o: vec3f, d: vec3f, k: f32, span: vec2f) -> f32 {
    var u: vec3f = facets(d);
    var delta: vec3f = reciprocal(u);
    var offsets: vec3f = vec3f(k,0.411*k,-0.731*k);
    var da: vec3f = axesA(d,k)/limitsA(k,0.0);
    var db: vec3f = axesB(d,k)/limitsB(k,0.0);
    var speed: f32 = max(length(d),0.0001);
    var eps: f32 = 0.000012/speed;
    var entry: vec3f = o+d*span.x;
    var t: f32 = 0.0;
    for (var j: i32 = 0; j<96; j++) {
        var q: vec3f = entry+d*t;
        var p: vec3f = q+offsets;
        var m: vec3f = facets(p);
        var f: vec3f = fract(m)-vec3f(0.5);
        var a: vec3f = abs(f);
        var slope: vec3f = u*(2.0*step(vec3f(0.0),f)-vec3f(1.0));
        var nextFold: vec3f = (0.5*step(vec3f(0.0),u)-0.5*fract(2.0*m))*delta;
        var stopAt: f32 = nearestCut(nextFold+vec3f(1000000.0)*(vec3f(1.0)-step(vec3f(0.0000001),abs(u))));
        var b: vec3f = fract(4.37*p.zxy+1.61*a+vec3f(0.5));
        var dbdt: vec3f = 4.37*d.zxy+1.61*slope;
        var plane: vec2f = leading(q,d);
        var pa: vec2f = leading(axesA(q,k)/limitsA(k,0.0),da);
        var pb: vec2f = leading(axesB(q,k)/limitsB(k,0.0),db);
        if (pa.x>plane.x) { plane = pa; }
        if (pb.x>plane.x) { plane = pb; }
        var ridge: vec2f = leading(f,u);
        var width: f32 = a.x-a.y;
        var rate: f32 = polarity(width)*(slope.x-slope.y);
        if (rate<0.0) { stopAt = min(stopAt,-abs(width)/rate); }
        var lip: vec2f = vec2f(0.161-abs(width),-rate);
        var g: vec2f = plane+vec2f(-0.992,0.0)+0.149*ridge+0.183*step(0.0,lip.x)*lip;
        var left: vec3f = vec3f(g.x)+0.119*b;
        var right: vec3f = vec3f(g.x)+0.119*(vec3f(1.0)-b);
        if (nearestCut(min(left,right))<0.000002) { return span.x+t; }
        var rise: vec3f = vec3f(g.y)+0.119*dbdt;
        var fall: vec3f = vec3f(g.y)-0.119*dbdt;
        var skip: f32 = nearestCut(min(left/max(vec3f(0.0000001),-rise),right/max(vec3f(0.0000001),-fall)));
        t += max(eps,min(stopAt,skip));
        if (t>=span.y-span.x) { break; }
    }
    return span.y;
}
fn trace(eye: vec3f, ray: vec3f, dir: vec3f, row: i32, limit: f32) -> vec2f {
    var best: vec2f = vec2f(limit,-1.0);
    var slope: vec2f = dir.xy/max(vec2f(0.000001),abs(dir.xy)+vec2f(max(dir.z,0.0)));
    var cell: vec2i = clamp(vec2i((slope+vec2f(1.0))*vec2f(48.0,32.0)),vec2i(0),vec2i(95,63));
    for (var g: i32 = 0; g<9; g++) {
        var bits: vec4f = textureLoad(binsTex,cell+vec2i(96*g,row),0);
        if (dir.z<=0.0) { bits = vec4f(16777215.0); }
        if (dot(bits,vec4f(1.0))<0.5) { continue; }
        for (var lane: i32 = 0; lane<4; lane++) {
            var mask: u32 = u32(bits[lane]);
            for (var j: i32 = 0; j<24; j++) {
                if (mask==0u) { break; }
                var first: u32 = mask & (~mask+1u);
                mask = mask & (mask-1u);
                var i: i32 = 96*g+24*lane+i32(bitcast<u32>(f32(first))>>23u)-127;
                var center: vec4f = textureLoad(boundsTex,vec2i(0,i),0);
                var rel: vec3f = eye-center.xyz;
                var box: vec3f = textureLoad(boundsTex,vec2i(1,i),0).xyz;
                var test: vec2f = clipSlabs(rel,ray,box,vec2f(0.0,best.x));
                if (test.y<=test.x) { continue; }
                var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
                var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
                var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
                var size: vec3f = max(vec3f(u.w,v.w,w.w),vec3f(0.0001));
                var o: vec3f = vec3f(dot(rel,u.xyz),dot(rel,v.xyz),dot(rel,w.xyz))/size;
                var d: vec3f = vec3f(dot(ray,u.xyz),dot(ray,v.xyz),dot(ray,w.xyz))/size;
                var span: vec2f = clipSlabs(o,d,vec3f(1.0),vec2f(0.0,best.x));
                if (span.y<=span.x) { continue; }
                var k: f32 = center.w;
                var wall: f32 = 1.0-step(288.0,f32(i));
                span = clipSlabs(axesA(o,k),axesA(d,k),limitsA(k,wall),span);
                span = clipSlabs(axesB(o,k),axesB(d,k),limitsB(k,wall),span);
                if (i>=288 && i<480 && span.x>0.0 && span.x<span.y) { span.x = crag(o,d,k,span); }
                if (span.x>0.0 && span.x<span.y) { best = vec2f(span.x,f32(i)); }
            }
        }
    }
    return best;
}
// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
fn terrain(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var origin: vec2f = eye.xz/0.084+vec2f(319.5,85.5);
    var velocity: vec2f = ray.xz/0.084;
    var inv: vec2f = reciprocal(ray).xz*0.084;
    var dir: vec2f = step(vec2f(0.0),velocity);
    var span: f32 = min(33.0,limit);
    var a: f32 = 0.0;
    var checkTo: f32 = 0.0;
    for (var k: i32 = 0; k<256; k++) {
        if (a>=span) { break; }
        var h: f32 = eye.y+ray.y*a;
        if (ray.y>=0.0 && h>3.34) { break; }
        var g: vec2f = origin+velocity*(a+0.000015);
        if (min(g.x,g.y)<0.0 || g.x>=639.0 || g.y>=511.0) { break; }
        if (a>=checkTo-0.00001) {
            var tile: vec2f = floor(g*0.125);
            var boundary: vec2f = ((tile+dir)*8.0-origin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            var ceiling: f32 = textureLoad(peakTex,vec2i(tile),0).x;
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var next: vec2f = (cell+dir-origin)*inv;
        var b: f32 = min(span,min(next.x,next.y));
        var i: vec2i = vec2i(cell);
        var h00: f32 = textureLoad(landTex,i,0).x;
        var h10: f32 = textureLoad(landTex,i+vec2i(1,0),0).x;
        var h01: f32 = textureLoad(landTex,i+vec2i(0,1),0).x;
        var h11: f32 = textureLoad(landTex,i+vec2i(1,1),0).x;
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            var uv: vec2f = origin+velocity*a-cell;
            var sl: vec2f = vec2f(h10-h00,h01-h00);
            var twist: f32 = h00-h10-h01+h11;
            var c: f32 = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            var m: f32 = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            var q: f32 = -twist*velocity.x*velocity.y;
            var disc: f32 = m*m-4.0*q*c;
            if (disc>=0.0) {
                var denom: f32 = sqrt(disc)-m;
                if (denom>0.0000001) {
                    var root: f32 = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 180.0;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var v: vec3f = source()-eye;
    var d: f32 = dot(v,ray);
    var radial: vec3f = v-ray*d;
    var h: f32 = 2.941*2.941-dot(radial,radial);
    var limit: f32 = 55.0;
    var index: f32 = -1.0;
    if (h>0.0 && d>0.0) {
        limit = d-sqrt(h);
        index = -2.0;
    }
    var hit: vec2f = trace(eye,ray,ray,0,limit);
    if (hit.y<0.0) { hit.y = index; }
    var floorD: f32 = terrain(eye,ray,hit.x);
    if (floorD<hit.x) { hit = vec2f(floorD,-3.0); }
    return vec4f(hit,0.0,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

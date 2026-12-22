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
    aperture: f32,
    sway: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var poseTex: texture_2d<f32>;
@group(0) @binding(3) var boundsTex: texture_2d<f32>;
@group(0) @binding(4) var solarTex: texture_2d<f32>;
@group(0) @binding(5) var binsTex: texture_2d<f32>;
@group(0) @binding(6) var peakTex: texture_2d<f32>;
@group(0) @binding(7) var crestTex: texture_2d<f32>;
@group(0) @binding(8) var cloudTex: texture_2d<f32>;
@group(0) @binding(9) var vaporTex: texture_2d<f32>;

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

fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }
fn bell(x: f32) -> f32 { return exp(-x*x); }

fn reciprocal(d: vec3f) -> vec3f {
    return (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.000001));
}
fn clipSlabs(o: vec3f, d: vec3f, ext: vec3f, span: vec2f) -> vec2f {
    var inv: vec3f = reciprocal(d);
    var a: vec3f = (-ext-o)*inv;
    var b: vec3f = (ext-o)*inv;
    var enter: vec3f = min(a,b);
    var leave: vec3f = max(a,b);
    return vec2f(max(max(enter.x,enter.y),max(enter.z,span.x)),min(min(leave.x,leave.y),min(leave.z,span.y)));
}

// Break the rounded cobbles along three joint planes.
fn facets(q: vec3f) -> vec3f {
    return vec3f(q.x+0.77*q.y+0.131*q.z,q.y-0.739*q.z-0.413*q.x,q.z-0.557*q.x+0.73*q.y);
}
fn widths(key: f32) -> vec3f {
    var shift: f32 = 0.151*fract(key);
    return vec3f(0.837+shift,0.923-0.619*shift,1.016-shift);
}
// The lip can curl back over the mouth. Test both crossings of the flared sheet.
fn ruffledOrchidPetalCutout(st: vec2f, seed: f32) -> f32 {
    var u: f32 = sat((st.y+1.0)*0.5);
    var flare: f32 = 0.067+0.431*sq(u)+0.339*u;
    var ruffle: f32 = (0.043*sin(u*8.0+seed*11.3)+0.031*cos(u*15.0-seed*7.1))*smoothstep(0.28,0.92,u);
    var tip: f32 = 0.069*sin(st.x*13.0+seed*6.2831853)+0.033*sin(st.x*21.3+seed*3.71);
    var border: f32 = 0.897+tip-0.119*sq(st.x)-st.y;
    return min(flare+ruffle-abs(st.x),min(border,st.y+1.0));
}

fn flutedSheet(o: vec3f, d: vec3f, seed: f32, span: vec2f) -> f32 {
    var p: vec3f = o+span.x*d;
    var a: f32 = 0.413*sq(d.y)+0.201*sq(d.x);
    var b: f32 = 0.413*(p.y+1.0)*d.y+0.201*p.x*d.x-0.5*d.z;
    var c: f32 = 0.413*sq(p.y+1.0)+0.201*sq(p.x)-0.841-p.z;
    var disc: f32 = b*b-a*c;
    if (disc<=0.0) { return 1000.0; }
    var safe: f32 = -b-(step(0.0,b)*2.0-1.0)*sqrt(disc);
    var nearest: f32 = 1000.0;
    for (var passId: i32 = 0; passId<2; passId++) {
        var dist: f32 = c/safe;
        if (passId==1) {
            if (abs(a)<0.0000001) { continue; }
            dist = safe/a;
        }
        var hit: f32 = span.x+dist;
        if (hit<span.x-0.00001 || hit>=min(nearest,span.y+0.00001)) { continue; }
        var uv: vec2f = p.xy+d.xy*dist;
        if (ruffledOrchidPetalCutout(uv,seed)>0.0) { nearest = hit; }
    }
    return nearest;
}
// Recover the local parabola from the endpoints and midpoint. Each chord
// is clipped to a narrow axial slab before solving its circular cross section.
fn fiber(o: vec3f, d: vec3f, arc: vec4f, span: vec2f, key: f32) -> f32 {
    var nearest: f32 = 1000.0;
    for (var k: i32 = 0; k<4; k++) {
        var y: f32 = -1.0+0.5*f32(k);
        var offset: vec2f = arc.xy*(1.0-y*y);
        var slope: vec2f = -arc.xy*(2.0*y+0.5)/arc.z;
        var p: vec2f = o.xz-offset-(o.y-y*arc.z)*slope;
        var v: vec2f = d.xz-d.y*slope;
        // Solve a conic frustum over each chord, with identical radii at the joins.
        var flare: f32 = 0.0;
        if (key>2.5 && key<3.0) { flare = 0.359*arc.w; }
        var slopeR: f32 = flare*(0.625+0.5*y)/arc.z;
        var startR: f32 = arc.w+flare*sq(0.5*y+0.5);
        var R: f32 = startR+(o.y-y*arc.z)*slopeR;
        var dr: f32 = d.y*slopeR;
        var aa: f32 = dot(v,v)-dr*dr;
        var inv: f32 = (step(0.0,d.y)*2.0-1.0)/max(0.0000001,abs(d.y));
        var head: f32 = (y*arc.z-o.y-0.003*arc.w)*inv;
        var tail: f32 = ((y+0.5)*arc.z-o.y+0.003*arc.w)*inv;
        var lo: f32 = max(span.x,min(head,tail));
        var hi: f32 = min(span.y,max(head,tail));
        if (lo>=hi) { continue; }
        var base: vec2f = p+v*lo;
        var rad: f32 = R+dr*lo;
        var c: f32 = dot(base,base)-rad*rad;
        if (c<=0.0) { nearest = min(nearest,lo); continue; }
        var b: f32 = dot(base,v)-rad*dr;
        var disc: f32 = b*b-aa*c;
        if (disc<=0.0) { continue; }
        var denom: f32 = sqrt(disc)-b;
        if (denom>0.0 && c<(hi-lo)*denom) { nearest = min(nearest,lo+c/denom); }
    }
    return nearest;
}

// A wrack frond drapes back down toward the pool on either side of its arch.
fn wrack(p: vec3f, d: vec3f, span: vec2f, seed: f32) -> f32 {
    var q: vec3f = p+d*span.x;
    var b: f32 = q.y*d.y+0.5*d.z;
    var c: f32 = q.y*q.y+q.z-0.841;
    var a: f32 = d.y*d.y;
    var disc: f32 = b*b-a*c;
    if (disc<=0.0) { return 1000.0; }
    var safe: f32 = -b-(step(0.0,b)*2.0-1.0)*sqrt(disc);
    var nearest: f32 = 1000.0;
    for (var k: i32 = 0; k<2; k++) {
        var dt: f32 = c/safe;
        if (k==1) {
            if (a<0.0000001) { continue; }
            dt = safe/a;
        }
        var t: f32 = dt+span.x;
        if (t<span.x || t>=min(nearest,span.y)) { continue; }
        var st: vec2f = q.xy+dt*d.xy;
        var mid: f32 = 0.271*sin(st.y*5.33+seed*12.0);
        var width: f32 = (0.601+0.123*sin(st.y*17.3+seed*0.737))*sqrt(max(0.0,1.0-st.y*st.y));
        if (abs(st.x-mid)<width) { nearest = t; }
    }
    return nearest;
}
fn trace(eye: vec3f, ray: vec3f, row: i32, start: f32, limit: f32, sunCell: vec2i) -> vec4f {
    var best: vec4f = vec4f(limit,-1.0,limit,-1.0);
    var dir: vec3f = ray;
    var slope: vec2f = dir.xy/max(vec2f(0.000001),abs(dir.xy)+vec2f(max(dir.z,0.0)));
    var cell: vec2i = clamp(vec2i((slope+vec2f(1.0))*vec2f(48.0,32.0)),vec2i(0),vec2i(95,63));
    if (row == 128) { cell = sunCell; }
    for (var g: i32 = 0; g<8; g++) {
        var bits: vec4f = textureLoad(binsTex,cell+vec2i(96*g,row),0);
        if (dir.z<=0.0 && row<128) { bits = vec4f(16777215.0); }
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
                var test: vec2f = clipSlabs(rel,ray,box,vec2f(start,best.z));
                if (test.y<=test.x) { continue; }
                var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
                var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
                var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
                var o: vec3f = vec3f(dot(rel,u.xyz),dot(rel,v.xyz),dot(rel,w.xyz));
                var d: vec3f = vec3f(dot(ray,u.xyz),dot(ray,v.xyz),dot(ray,w.xyz));
                var extent: vec3f = vec3f(u.w,v.w,w.w);
                var slab: vec2f = clipSlabs(o,d,extent,vec2f(start,best.z));
                if (slab.x>=slab.y) { continue; }
                var p: vec3f = o/extent;
                var delta: vec3f = d/extent;
                var t: f32 = slab.x;
                if (center.w<1.0) {
                    t = flutedSheet(p,delta,center.w,slab);
                } else if (center.w>=2.0 && center.w<4.0) {
                    var arc: vec4f = textureLoad(poseTex,vec2i(4,i),0);
                    t = fiber(o,d,arc,slab,center.w);
                } else if ((center.w>=5.0 && center.w<6.0) || center.w>=7.0) {
                    t = wrack(p,delta,slab,center.w);
                } else {
                    if (center.w>=6.0 && center.w<7.0) {
                        slab = clipSlabs(facets(p),facets(delta),widths(center.w),slab);
                        if (slab.x>=slab.y) { continue; }
                        t = slab.x;
                    }
                    var aa: f32 = max(dot(delta,delta),0.0000001);
                    var mid: f32 = -dot(p,delta)/aa;
                    var radial: vec3f = p+mid*delta;
                    var gap: f32 = 1.0-dot(radial,radial);
                    if (gap<=0.0) { continue; }
                    var dt: f32 = sqrt(gap/aa);
                    t = max(t,mid-dt);
                    if (t>=min(mid+dt,slab.y)) { continue; }
                }
                if (t<=start || t>=best.z) { continue; }
                if (t<best.x) {
                    best = vec4f(t,f32(i),best.x,best.y);
                    if (center.w>=1.0 || row!=0) { best.z = best.x; best.w = -1.0; }
                } else {
                    best.z = t;
                    best.w = f32(i);
                }
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(0.611,0.231,1.0)); }
fn camera() -> vec3f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.481*(uniforms.travel-0.5)-0.067,0.496+0.311*(uniforms.altitude-0.5)+0.041*cos(t),0.691*(uniforms.approach-0.5)-0.231);
}
fn viewRay(uv: vec2f) -> vec3f {
    var portrait: f32 = 1.0-smoothstep(0.67,1.471,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.53);
    var t: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.014*uniforms.sway*sin(t));
    var yz: vec2f = turn(vec2f(film.y,0.941-0.251*portrait),-0.093-0.031*cos(t*2.0)-0.131*portrait);
    var xz: vec2f = turn(vec2f(film.x,yz.y),-0.051+0.047*(uniforms.travel-0.5)-0.061*portrait);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn transmission(p: vec3f) -> f32 {
    var xy: vec2f = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2f(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    var base: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var z: vec4f = vec4f(textureLoad(solarTex,base,0).x,textureLoad(solarTex,base+vec2i(1,0),0).x,
                  textureLoad(solarTex,base+vec2i(0,1),0).x,textureLoad(solarTex,base+vec2i(1,1),0).x);
    var amount: vec4f = smoothstep(vec4f(-0.15),vec4f(0.36),vec4f(p.z)-z+vec4f(0.29));
    var light: f32 = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    var border: f32 = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}
// Inside a grid cell the ray cuts each bilinear patch in a quadratic.
// Use the nearer positive root, including a tangent within the interval.
fn cutPatch(h: vec4f, uv: vec2f, vel: vec2f, height: f32, dy: f32, span: f32) -> f32 {
    if (height+dy*span>max(max(h.x,h.y),max(h.z,h.w))) { return 100.0; }
    var sl: vec2f = h.yz-vec2f(h.x);
    var twist: f32 = h.x-h.y-h.z+h.w;
    var c: f32 = height-h.x-dot(uv,sl)-twist*uv.x*uv.y;
    if (c<=0.0) { return 0.0; }
    var m: f32 = dy-dot(vel,sl)-twist*dot(uv,vel.yx);
    var q: f32 = -twist*vel.x*vel.y;
    var disc: f32 = m*m-4.0*q*c;
    if (disc>=0.0) {
        var denom: f32 = sqrt(disc)-m;
        if (denom>0.0000001) {
            var root: f32 = 2.0*c/denom;
            if (root<=span) { return root; }
        }
    }
    return 100.0;
}

fn shoreHit(eye: vec3f, ray: vec3f, limit: f32, scroll: f32) -> vec2f {
    var origin: vec2f = (eye.xz+vec2f(18.0,scroll))*12.0;
    var velocity: vec2f = ray.xz*12.0;
    var dir: vec2f = step(vec2f(0.0),velocity);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(velocity),vec2f(0.0000001));
    var span: f32 = min(36.0,limit);
    var a: f32 = (eye.y-0.117)/max(0.000001,-ray.y);
    var checkTo: f32 = 0.0;
    for (var k: i32 = 0; k<184; k++) {
        if (a>=span) { break; }
        var h: f32 = eye.y+ray.y*a;
        var g: vec2f = origin+velocity*(a+0.00002);
        if (g.x<0.0 || g.x>=512.0) { break; }
        if (a>=checkTo-0.000001) {
            var tile: vec2f = floor(g*0.125);
            var boundary: vec2f = ((tile+dir)*8.0-origin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            var ceiling: f32 = textureLoad(peakTex,vec2i(i32(tile.x),(i32(tile.y)%72+72)%72),0).x;
            if (eye.y+ray.y*checkTo>ceiling) {
                a = max(a+0.000015,checkTo);
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var next: vec2f = (cell+dir-origin)*inv;
        var b: f32 = min(span,min(next.x,next.y));
        var i: vec2i = vec2i(i32(cell.x),(i32(cell.y)%576+576)%576);
        var uv: vec2f = origin+velocity*a-cell;
        var beach: f32 = cutPatch(textureLoad(crestTex,i+vec2i(0,576),0),uv,velocity,h,ray.y,b-a);
        var sea: f32 = cutPatch(textureLoad(crestTex,i,0),uv,velocity,h,ray.y,b-a);
        if (min(beach,sea)<99.0) { return vec2f(a+min(sea,beach),step(sea,beach)); }
        a = max(a+0.000015,b);
    }
    return vec2f(100.0,0.0);
}

fn heightAt(p: vec2f, zScroll: f32, band: i32) -> f32 {
    var q: vec2f = (p+vec2f(18.0,zScroll))*12.0;
    q.x = clamp(q.x,0.0,511.999);
    q.y = wrapMod(q.y,576.0);
    var h: vec4f = textureLoad(crestTex,vec2i(q)+vec2i(0,band),0);
    var f: vec2f = fract(q);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
fn surfHeight(xz: vec2f, scroll: f32) -> f32 { return heightAt(xz,scroll,0); }
fn beachHeight(xz: vec2f, scroll: f32) -> f32 { return heightAt(xz,scroll,576); }
fn openSky(slope: vec2f) -> vec3f {
    var grid: vec2f = vec2f(816.0,336.0);
    var q: vec2f = (slope+vec2f(1.205,0.017))/vec2f(2.41,0.963)*grid-vec2f(0.5);
    var pt: vec2f = clamp(q,vec2f(0.0),grid-vec2f(1.001));
    var i: vec2i = vec2i(pt);
    var f: vec2f = fract(pt);
    var a: vec3f = mix(textureLoad(cloudTex,i,0),textureLoad(cloudTex,i+vec2i(1,0),0),f.x).rgb;
    var b: vec3f = mix(textureLoad(cloudTex,i+vec2i(0,1),0),textureLoad(cloudTex,i+vec2i(1),0),f.x).rgb;
    return mix(a,b,f.y);
}

fn horizon(eye: vec3f, ray: vec3f) -> vec3f {
    var slope: vec2f = ray.xy/max(0.071,ray.z);
    var color: vec3f = openSky(slope);
    if (slope.y>0.319) { return color; }
    for (var i: i32 = 0; i<3; i++) {
        var j: f32 = f32(i);
        var z: f32 = 116.1-36.0*j;
        var x: f32 = eye.x+slope.x*(z-eye.z);
        var y: f32 = (eye.y+slope.y*(z-eye.z))/z;
        var u: f32 = x*(0.019+0.031*j)+0.193+1.79*j;
        var id: f32 = hashCell(vec2f(floor(u),312.0+j));
        var frac: f32 = fract(u)-0.413-0.239*id;
        var bare: f32 = fbm(vec2f(x*0.337,71.3+j*4.21));
        var swell: f32 = 0.41+0.59*smoothstep(0.187,0.719,id);
        var summit: f32 = swell* (0.013+0.089*id)*(1.11-0.237*j)*bell(frac*(4.21+0.43*id));
        var top: f32 = summit+0.057*(bare-0.577)+0.027*(1.0-j);
        if (j<0.5) { top += 0.043*bell((slope.x-0.334)*5.61); }
        var tree: f32 = fract(x*2.191);
        var height: f32 = 0.0027+0.0061*hashCell(vec2f(floor(2.191*x),j));
        var pine: f32 = height*(1.0-abs(2.0*tree-1.0));
        pine *= 0.317+1.339*noise2(vec2f(0.739*x,13.0));
        top += 0.031*(fbm(vec2f(x*0.119+11.43*j,y*6.919))-0.591);
        var under: f32 = top+pine-y;
        if (under< -0.001) { continue; }
        var rock: vec3f = mix(vec3f(0.121,0.077,0.141),vec3f(0.037,0.024,0.054),0.5*j);
        var face: f32 = noise2(vec2f(1.491*x+19.71*y,y*41.93));
        rock *= 0.519+0.327*face+0.767*sat(frac*3.13);
        var spray: f32 = 0.21*fbm(vec2f(x*0.141+0.71*sin(6.28318530718*fract(uniforms.time)),y*121.3));
        var mist: f32 = sat(0.131+0.221*(2.0-j)+exp(-31.0*max(0.0,y))*(0.367+0.433*uniforms.veil+1.419*spray));
        rock = mix(rock,vec3f(0.497,0.311,0.437),mist);
        color = mix(color,rock,smoothstep(-0.001,0.002,under));
    }
    var surf: f32 = exp(-sq(slope.y*37.0));
    return mix(color,vec3f(0.627,0.411,0.566),0.573*surf);
}
fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
fn tidalRock(p: vec3f, n: vec3f, ray: vec3f, key: f32, light: f32) -> vec3f {
    var grain: vec2f = volumeAt(p*1.73);
    var chip: vec2f = volumeAt(p*7.11+vec3f(0.133*grain.x));
    var dust: vec2f = volumeAt(p*27.71);
    var strata: f32 = grain.x;
    var fine: f32 = sat(0.517+1.97*(chip.x-0.5));
    var slip: f32 = sat(0.53+0.079*grain.y);
    var pores: f32 = sat(0.43+1.611*(dust.x-0.471));
    var pebble: vec3f = normalize(n+vec3f(0.051*chip.y+0.21*(pores-0.49),0.053*dust.y+0.63*(fine-0.49),0.079*grain.y));
    var reflection: vec3f = reflect(ray,pebble);
    var fres: f32 = pow(1.0-sat(-dot(ray,pebble)),3.0);
    var wet: f32 = sat(0.67+slip-1.391*p.y);
    var moss: f32 = smoothstep(0.491,0.751,strata+0.233*pebble.y+0.071*slip);
    var basalt: vec3f = vec3f(0.064,0.039,0.083)*(0.43+0.891*strata);
    var kelp: vec3f = mix(vec3f(0.061,0.021,0.011),vec3f(0.194,0.117,0.043),step(6.47,key));
    var stone: vec3f = mix(basalt,kelp,moss)*(0.511+0.739*fine+0.53*pores);
    stone *= 0.226+0.421*sat(pebble.y)+0.337*sat(dot(pebble,sun()))*light;
    var glint: f32 = pow(sat(dot(reflection,sun())),51.0);
    stone += vec3f(0.291,0.204,0.337)*(0.071+fres)*wet*sat(reflection.y);
    stone += vec3f(0.981,0.591,0.461)*wet*(glint+0.291*pow(pores,7.0))*light;
    return stone*(0.613+0.39*smoothstep(0.027,0.121,p.y));
}
fn ruffledOrchidNormalAndRim(baseN: vec3f, uAxis: vec3f, wAxis: vec3f, st: vec2f, seed: f32) -> vec4f {
  var u: f32 = clamp((st.y + 0.95) * 0.52, 0.0, 1.0);
  var flareW: f32 = 0.22 + 0.86 * pow(sin(u * 2.55), 0.72);
  var edgeProx: f32 = smoothstep(0.52, 1.0, abs(st.x) / max(0.08, flareW));
  var fluteWave: f32 = cos(st.x * 12.0 + sin(u * 9.0 + seed * 6.28) * 1.4);
  var frillCurl: f32 = sin(u * 11.0 + abs(st.x) * 16.0 + seed * 9.1) * edgeProx;
  var n: vec3f = normalize(baseN + uAxis * (0.117 * fluteWave + 0.167 * frillCurl) + wAxis * (0.18 * frillCurl));
  // Thin crystal-glass rim iridescence + dewdrop edge sparkle along crinkled outer edge
  var marginGlow: f32 = clamp(edgeProx * edgeProx + smoothstep(0.72, 0.96, u) * 0.65, 0.0, 1.0);
  return vec4f(n,marginGlow);
}

fn nacre(eye: vec3f, ray: vec3f, hit: vec2f) -> vec4f {
    var p: vec3f = eye+ray*hit.x;
    var sunlit: f32 = transmission(p);
    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex, vec2i(0, i), 0);
    var u: vec4f = textureLoad(poseTex, vec2i(1, i), 0);
    var v: vec4f = textureLoad(poseTex, vec2i(2, i), 0);
    var w: vec4f = textureLoad(poseTex, vec2i(3, i), 0);
    var rel: vec3f = p - origin.xyz;
    var q: vec3f = vec3f(dot(u.xyz, rel), dot(v.xyz, rel), dot(w.xyz, rel));
    var size: vec3f = vec3f(u.w, v.w, w.w);
    var st: vec3f = q / size;
    var key: f32 = origin.w;

    var grad: vec3f = st / size;
    var normal: vec3f = normalize(grad.x * u.xyz + grad.y * v.xyz + grad.z * w.xyz);
    var ndv: f32 = sat(abs(dot(normal, ray)));
    var fresnel: f32 = pow(1.0 - ndv, 2.4);

    if ((key>=5.0 && key<6.0) || key>=7.0) {
        var mid: f32 = 0.271*sin(st.y*5.33+key*12.0);
        var roll: f32 = st.x-mid;
        var blade: vec3f = normalize(w.xyz+v.xyz*(2.0*st.y*size.z/size.y)+u.xyz*(0.379*roll+0.421*sin(roll*11.41+st.y)));
        var fiberLight: f32 = 0.5+0.5*cos(49.71*roll+1.471*st.y);
        var wet: f32 = pow(1.0-sat(abs(dot(ray,blade))),3.1);
        var rim: f32 = pow(sat(dot(sun(),reflect(ray,blade))),23.0);
        var amber: vec3f = mix(vec3f(0.051,0.012,0.013),vec3f(0.113,0.099,0.021),fract(key));
        return vec4f(amber*(0.391+0.323*st.y+0.217*fiberLight+0.497*bell(roll*23.0))+vec3f(0.761,0.443,0.317)*(rim+0.317*wet),1.0);
    }
    if (key>=6.0) {
        var clip: vec3f = facets(st);
        var weight: vec3f = smoothstep(vec3f(-0.131),vec3f(0.0),abs(clip)-widths(key));
        var signs: vec3f = (2.0*step(vec3f(0.0),clip)-vec3f(1.0))*weight;
        var n: vec3f = st*0.491+signs.x*vec3f(1.0,0.77,0.131)+signs.y*vec3f(-0.413,1.0,-0.739)+signs.z*vec3f(-0.557,0.73,1.0);
        n = n/size;
        var facet: vec3f = normalize(u.xyz*n.x+v.xyz*n.y+w.xyz*n.z);
        return vec4f(tidalRock(p,facet,ray,key,sunlit),1.0);
    }
    if (key>=4.0) {
        var pollen: vec3f = vec3f(4.61,2.19,0.217)*(0.29+0.781*sat(normal.y)+fresnel);
        pollen += vec3f(1.17,0.47,0.16)*noise2(st.xy*11.71);
        return vec4f(pollen,1.0);
    }
    if (key>=3.0) {
        return vec4f(mix(vec3f(1.173,0.461,0.173),vec3f(2.139,1.143,0.479),fresnel),1.0);
    }
    if (key>=2.0) {
        var arc: vec4f = textureLoad(poseTex,vec2i(4,i),0);
        var spine: f32 = clamp(q.y/arc.z,-1.0,1.0);
        var off: vec2f = q.xz-arc.xy*(1.0-spine*spine);
        var slope: f32 = 2.0*spine*dot(off,arc.xy)/arc.z;
        slope -= step(2.5,key)*length(off)*0.359*arc.w*(0.5+0.5*spine)/arc.z;
        var curved: vec3f = normalize(u.xyz*off.x+w.xyz*off.y+v.xyz*(slope+0.000001));
        var glint: f32 = pow(1.0-sat(abs(dot(ray,curved))),2.3);
        var flute: f32 = 0.5+0.5*cos(atan2(off.x,off.y+0.0001)*13.0+p.y*1.731);
        var fleck: f32 = noise2(p.xy*49.71);
        var mottling: f32 = noise2(p.yz*13.31);
        var tint: f32 = sat(key-1.979+st.y*0.25);
        var stem: vec3f = mix(vec3f(0.013,0.023,0.019),vec3f(0.097,0.043,0.031),tint);
        return vec4f(stem*(0.531+flute)*(0.131+0.91*fleck+mottling)+vec3f(0.143,0.091,0.159)*glint,1.0);
    }
    if (key>=1.0) {
        var rib: f32 = 0.5+0.5*cos(atan2(st.x,st.z+0.0001)*13.0+st.y*0.631);
        var calyx: vec3f = mix(vec3f(0.017,0.019,0.011),vec3f(0.191,0.077,0.061),smoothstep(-0.867,0.731,st.y));
        var vein: f32 = 0.337+0.541*rib+0.269*noise2(st.xy*6.39);
        return vec4f(calyx*vein+vec3f(0.213,0.089,0.117)*fresnel,1.0);
    }
    var axis: vec3f = vec3f(-0.402*st.x/size.x,-0.826*(st.y+1.0)/size.y,1.0/size.z);
    var base: vec3f = normalize(axis.x*u.xyz+axis.y*v.xyz+axis.z*w.xyz);
    var crimp: vec4f = ruffledOrchidNormalAndRim(base,u.xyz,w.xyz,st.xy,key);
    var edge: f32 = ruffledOrchidPetalCutout(st.xy,key);
    var rim: f32 = exp(-abs(edge)*61.41);
    var radial: f32 = sat(0.5+0.5*st.y);
    var thin: f32 = 0.067+0.431*sq(radial)+0.339*radial;
    var chord: f32 = st.x/thin;
    var silk: f32 = noise2(vec2f(chord*89.1,st.y*4.71));
    var warp: f32 = sin(st.y*4.9+key)*0.021+0.007*silk+0.031*sin(4.19*chord+radial*7.1+key);
    var flute: f32 = 0.5+0.5*cos(19.73*(chord+warp));
    var fine: f32 = 0.5+0.5*sin(68.97*(chord+warp)+1.71*flute);
    var line: f32 = pow(flute,9.0);
    var facing: f32 = sat(abs(dot(crimp.xyz,ray)));
    var fres: f32 = pow(1.0-facing,2.4);
    var burn: f32 = bell((radial-0.409)*5.77)*bell(chord*2.39);
    var fleck: f32 = pow(noise2(st.xy*vec2f(71.17,93.17)+vec2f(key*17.0)),6.0);
    var sparkle: f32 = pow(noise2(st.xy*vec2f(29.31,39.77)+vec2f(key*37.0)),8.0);
    var fire: vec3f = vec3f(5.319,2.117,0.413)*burn*(0.511+0.789*uniforms.aperture);
    var tissue: vec3f = mix(vec3f(0.271,0.061,0.079),vec3f(0.601,0.279,0.351),radial);
    tissue = mix(vec3f(0.071,0.039,0.027),tissue,smoothstep(0.0,0.41,radial));
    var opal: vec3f = vec3f(0.597,0.451,0.871)+0.417*sin(vec3f(0.9,2.7,4.6)+vec3f(9.5*fres+key*3.0+0.831*flute));
    var color: vec3f = (tissue+fire)*(0.46+0.59*sunlit+0.191*fine)*(0.597+0.36*silk+0.223*flute);
    color *= 1.0-0.483*line;
    color += opal*(0.041+0.251*fres+0.147*crimp.w)*(0.193+0.801*radial);
    color += (opal+vec3f(0.217,0.121,0.073))*(0.613*rim+fleck*0.531+sparkle*0.907)*radial;
    var pearl: f32 = bell((flute-0.419)*9.3)*smoothstep(0.23,0.91,radial)*crimp.w;
    color += vec3f(0.371,0.731,0.853)*pearl*(0.183+sparkle);
    var iridescence: vec3f = mix(vec3f(0.131,0.771,1.171),vec3f(0.791,0.391,1.171),flute);
    color += iridescence*(0.319+0.741*fres+0.431*silk)*rim*smoothstep(0.53,0.93,radial);
    return vec4f(color,clamp(1.071-0.421*radial+0.319*fres+0.141*line,0.38,1.0));
}
fn lagoon(eye: vec3f, ray: vec3f, t: f32, wave: vec2f) -> vec3f {
    var p: vec3f = eye+ray*wave.x;
    var xz: vec2f = p.xz;
    var h: f32 = surfHeight(xz,0.0);
    var soil: f32 = beachHeight(xz,0.0);
    var e: vec2f = vec2f(0.043,0.0);
    var gradient: vec2f = vec2f(surfHeight(xz-e,0.0)-surfHeight(xz+e,0.0),surfHeight(xz-e.yx,0.0)-surfHeight(xz+e.yx,0.0))/0.086;
    var rough: f32 = noise2(xz*vec2f(11.31,22.71)+vec2f(0.237*cos(t),0.477*sin(t)));
    var grain: f32 = noise2(xz*vec2f(21.31,61.07)+vec2f(0.091*sin(t),0.59*cos(t)));
    var n: vec3f = normalize(vec3f(gradient.x*0.397+0.039*(grain-0.5),1.0,gradient.y*0.491+0.067*(rough-0.5)));
    var d: vec3f = reflect(ray,n);
    var slope: vec2f = d.xy/max(0.071,d.z);
    var image: vec3f = openSky(slope);
    image = mix(image,vec3f(0.441,0.297,0.429),0.801*bell(slope.y*8.49));
    var mirror: vec3f = eye;
    mirror.y = 0.062-eye.y;
    var bounce: vec3f = vec3f(ray.x,-ray.y,ray.z);
    var start: f32 = max(0.0,(eye.y-0.031)/max(-ray.y,0.0001));
    if (start<23.0) {
        bounce = normalize(bounce+vec3f(0.033*n.x,0.31*n.z+0.031*(grain-0.5),0.0));
        var other: vec4f = trace(mirror,bounce,64,start,46.0,vec2i(0));
        if (other.y>=0.0) {
            var specimen: vec4f = nacre(mirror,bounce,other.xy);
            image = mix(image,specimen.rgb,specimen.w*(1.0-smoothstep(14.0,23.0,start)));
        }
    }
    var fres: f32 = pow(1.0-sat(-dot(n,ray)),3.17);
    var clear: f32 = smoothstep(-0.003,0.027,h-soil);
    var mud: vec3f = vec3f(0.081,0.04,0.067)*(0.431+0.519*grain);
    var water: vec3f = mix(mud,image,0.123+0.591*fres+0.103*clear);
    var path: f32 = bell((d.x/max(d.z,0.01)-0.761)*11.87);
    var fire: f32 = path*bell((d.y-0.167)*8.021)*pow(sat(0.271+grain+0.213*rough),9.0);
    water += vec3f(3.511,1.411,0.521)*fire;
    var cap: f32 = h-0.016*cos(t);
    var foam: f32 = smoothstep(0.031,0.054,cap-0.177*gradient.y+0.013*(rough-0.5));
    var current: f32 = 0.5+0.5*cos(1.671*p.z+0.229*p.x+2.0*t+1.711*rough);
    var lace: f32 = smoothstep(0.29,0.79,grain+0.491*current-0.221);
    var breaker: f32 = foam*(0.131+0.881*lace)*smoothstep(1.83,5.73,p.z)*(1.0-smoothstep(8.3,19.3,p.z));
    water += vec3f(0.719,0.551,0.661)*breaker*(0.361+grain);
    return water;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var hit: vec4f = trace(eye,ray,0,0.001,141.0,vec2i(0));
    var wave: vec2f = vec2f(100.0,0.0);
    if (ray.y< -0.004) { wave = shoreHit(eye,ray,min(hit.x,35.0),0.0); }
    var c: vec3f = vec3f(0.0);
    var depth: f32 = hit.x;
    if (wave.x<min(hit.x,99.0)) {
        c = lagoon(eye,ray,t,wave);
        depth = wave.x;
    } else if (hit.y>=0.0) {
        var specimen: vec4f = nacre(eye,ray,hit.xy);
        c = specimen.rgb;
        if (specimen.w<0.999) {
            var through: vec3f = vec3f(0.0);
            if (hit.w>=0.0) { through = nacre(eye,ray,hit.zw).rgb; }
            else { through = openSky(ray.xy/max(ray.z,0.031)); }
            c = mix(through*vec3f(1.113,0.763,1.034),c,specimen.w);
        }
    } else {
        c = horizon(eye,ray);
        if (ray.y<0.0) { c *= 1.0-0.339*smoothstep(0.0,0.021,-ray.y); }
        return vec4f(c,depth);
    }
    var air: f32 = (1.0-exp(-sq(depth*0.041)))*(0.59+0.421*uniforms.veil);
    return vec4f(mix(c,vec3f(0.511,0.321,0.471),air),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

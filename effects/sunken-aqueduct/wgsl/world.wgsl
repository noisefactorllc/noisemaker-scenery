// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunlight: f32,
    ripples: f32,
    mist: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var wavesTex: texture_2d<f32>;
@group(0) @binding(3) var reliefTex: texture_2d<f32>;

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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn phase() -> f32 { return 6.28318531*fract(uniforms.time); }
fn repeatAt(x: f32, period: f32) -> f32 { return x-period*floor(x/period); }
fn centerAt(x: f32, period: f32) -> f32 { return x-period*floor(x/period+0.5); }

fn lane(z: f32) -> f32 { return repeatAt(z,16.2); }
fn course(z: f32) -> f32 { return centerAt(z+0.79,5.4); }

fn camera(t: f32) -> vec3f {
    var heave: f32 = 0.045 * sin(2.0 * t + 0.4);
    return vec3f(0.69 * (uniforms.travel - 0.5), 1.387 + 0.42 * (uniforms.altitude - 0.5) + heave, 2.2 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f, t: f32) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    film = turn(film, 0.010 * cos(t + 0.2));
    var yz: vec2f = turn(vec2f(film.y, 0.821), -(0.101 - 0.03 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.07 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn scroll() -> f32 { return 1.119+16.2*fract(uniforms.time); }
fn spanZ() -> f32 { return scroll()+22.4-1.93*(uniforms.approach-0.5); }
fn sunDirVec() -> vec3f {
    return normalize(vec3f(-0.633,0.129+0.101*uniforms.sunlight,0.829));
}

fn mineral(q: vec2f) -> vec4f {
    return textureSampleLevel(reliefTex,fieldSampler,fract(q),0.0);
}

// Each primitive returns ray distance, material, local face and object key.
fn safeInv(ray: vec3f) -> vec3f {
    return (step(vec3f(0.0),ray)*2.0-vec3f(1.0))/max(abs(ray),vec3f(0.0000001));
}
fn slabs(o: vec3f, inv: vec3f, center: vec3f, radii: vec3f) -> vec3f {
    var mid: vec3f = (center-o)*inv;
    var ext: vec3f = abs(inv)*radii;
    var a: vec3f = mid-ext;
    var b: vec3f = mid+ext;
    var lo: f32 = max(a.x,max(a.y,a.z));
    var side: f32 = 1.0-2.0*step(0.0,inv.x);
    if (lo==a.y) { side = 2.0-4.0*step(0.0,inv.y); }
    if (lo==a.z) { side = 3.0-6.0*step(0.0,inv.z); }
    return vec3f(lo,min(b.x,min(b.y,b.z)),side);
}
fn box(o: vec3f, inv: vec3f, center: vec3f, radii: vec3f, mat: f32, key: f32, hit: vec4f) -> vec4f {
    var band: vec3f = slabs(o,inv,center,radii);
    if (band.x>0.00001 && band.x<min(band.y,hit.x)) { return vec4f(band.x,mat,band.z,key); }
    return hit;
}
fn norm(face: f32) -> vec3f {
    var side: f32 = step(0.0,face)*2.0-1.0;
    if (abs(face)==1.0) { return vec3f(side,0.0,0.0); }
    if (abs(face)==2.0) { return vec3f(0.0,side,0.0); }
    return vec3f(0.0,0.0,side);
}
fn ellipse(local: vec3f, rd: vec3f, radii: vec3f) -> vec2f {
    var o: vec3f = local/radii;
    var d: vec3f = rd/radii;
    var k: f32 = dot(d,d);
    var a: f32 = -dot(d,o)/k;
    var p: vec3f = o+d*a;
    var det: f32 = (1.0-dot(p,p))/k;
    if (det<=0.0) { return vec2f(129.0,-1.0); }
    var r: f32 = sqrt(det);
    return vec2f(a-r,a+r);
}
// Trace the actual ripple mesh on a periodic grid. The vertical bracket
// bounds the crest, so steep rays traverse very few cells.
fn water(eye: vec3f, rd: vec3f) -> vec3f {
    if (rd.y>=-0.017) { return vec3f(129.0,0.0,0.0); }
    var g: vec2f = eye.xz*vec2f(16.0,31.60493827)+vec2f(128.0,0.0);
    var v: vec2f = rd.xz*vec2f(16.0,31.60493827);
    var dir: vec2f = step(vec2f(0.0),v);
    var inv: vec2f = (2.0*dir-vec2f(1.0))/max(abs(v),vec2f(0.0000001));
    var height: f32 = 0.02913*(0.089+0.574*uniforms.ripples);
    var enter: f32 = (eye.y-height)/(-rd.y);
    var endT: f32 = min(79.0,(eye.y+height)/(-rd.y));
    for (var k: i32 = 0; k<81; k++) {
        if (enter>=endT) { break; }
        var tile: vec2f = floor(g+v*(enter+0.000013));
        if (tile.x<0.0 || tile.x>=256.0) { break; }
        var leave: vec2f = (tile+dir-g)*inv;
        var next: f32 = min(leave.x,leave.y);
        var i: vec2i = vec2i(i32(tile.x),i32(repeatAt(tile.y,512.0)));
        var j: vec2i = vec2i(i.x,i32(repeatAt(tile.y+1.0,512.0)));
        var a: vec3f = textureLoad(wavesTex,i,0).xyz;
        var b: vec3f = textureLoad(wavesTex,i+vec2i(1,0),0).xyz;
        var c: vec3f = textureLoad(wavesTex,j,0).xyz;
        var d: vec3f = textureLoad(wavesTex,j+vec2i(1,0),0).xyz;
        var u: vec2f = g+v*enter-tile;
        var mixed: f32 = a.x-b.x-c.x+d.x;
        var slope: vec2f = vec2f(b.x-a.x,c.x-a.x);
        var gap: f32 = eye.y+rd.y*enter-a.x-dot(u,slope)-mixed*u.x*u.y;
        var speed: f32 = rd.y-dot(v,slope)-mixed*dot(u,v.yx);
        var det: f32 = sq(speed)+4.0*mixed*v.x*v.y*gap;
        if (det>=0.0 || gap<=0.0) {
            var stepT: f32 = max(0.0,2.0*gap)/max(0.00000001,sqrt(max(0.0,det))-speed);
            if (enter+stepT<=next) {
                var h: vec2f = u+v*stepT;
                var n: vec2f = mix(mix(a.yz,b.yz,h.x),mix(c.yz,d.yz,h.x),h.y);
                return vec3f(enter+stepT,n);
            }
        }
        enter = max(enter+0.000012,next);
    }
    return vec3f(129.0,0.0,0.0);
}
// Carve the spring and the semicircular vault as one convex opening.
// Work in the wall frame. The same exit solve handles either arcade,
// both tiers and the return bridge beyond the colonnade.
fn barrel(o: vec3f, v: vec3f, inv: vec3f, front: vec3f, crossSpan: f32, hit: vec4f) -> vec4f {
    var nearT: f32 = max(front.x,0.0);
    var farT: f32 = min(front.y,hit.x);
    if (nearT>=farT) { return hit; }
    var p: vec3f = o+nearT*v;
    var high: f32 = step(5.037,p.y);
    var halfGap: f32 = mix(1.891,0.933,high);
    var spring: f32 = mix(2.337,6.244,high);
    var along: f32 = p.z+0.79-2.7+1.35*high;
    var width: f32 = mix(5.4,2.7,high);
    if (crossSpan>0.0) {
        halfGap = mix(2.863,0.897,high);
        spring = mix(1.397,6.013,high);
        along = p.z;
    }
    var dz: f32 = centerAt(along,width);
    if (crossSpan>0.0 && high==0.0) { dz = along; }
    var centre: f32 = p.z-dz;
    var q: vec2f = vec2f(dz,p.y-spring);
    var edge: vec2f = vec2f(q.x,max(0.0,q.y));
    if (dot(edge,edge)>=sq(halfGap) || (high>0.0 && p.y<5.351)) {
        return vec4f(nearT,1.0+crossSpan,front.z,high);
    }
    var leave: f32 = (halfGap*(2.0*step(0.0,v.z)-1.0)-dz)*inv.z;
    var face: f32 = -3.0+6.0*step(v.z,0.0);
    if (v.y*leave+q.y>0.0 || q.y>0.0) {
        var a: f32 = max(0.00000001,dot(v.zy,v.zy));
        var b: f32 = dot(q,v.zy);
        var c: f32 = dot(q,q)-halfGap*halfGap;
        var root: f32 = (-b+sqrt(max(0.0,b*b-a*c)))/a;
        if (q.y+v.y*root>=0.0) { leave = root; face = 4.0; }
    }
    if (high>0.0 && v.y<0.0 && p.y+v.y*leave<5.351) {
        leave = (5.351-p.y)*inv.y;
        face = 2.0;
    }
    if (nearT+leave<farT) { return vec4f(nearT+leave,3.0+crossSpan,face,centre); }
    return hit;
}

// At the splash line use a rounded plinth cut by veins of soft stone.
// Trace the eroded boundary only while inside its enclosing block.
fn toe(q: vec3f) -> f32 {
    var a: vec3f = abs(q)-vec3f(0.821,0.163,0.863);
    var u: vec2f = q.xz+vec2f(0.711,0.473)*q.y;
    var coarse: f32 = noise2(u*7.13);
    var chips: f32 = noise2(u*31.77+vec2f(q.y*17.31));
    var r: f32 = 0.059+0.091*(coarse-0.5)+0.033*(chips-0.5);
    var stain: f32 = length(max(a,vec3f(0.0)))+min(0.0,max(a.x,max(a.y,a.z)));
    return stain-max(0.011,r);
}

fn foot(o: vec3f, v: vec3f, inv: vec3f, z: f32, prior: vec4f) -> vec4f {
    var local: vec3f = o-vec3f(3.851,0.053,z);
    var fit: vec3f = slabs(local,inv,vec3f(0.0),vec3f(0.948,0.291,0.992));
    var d: f32 = max(fit.x,0.0);
    var last: f32 = min(fit.y,prior.x);
    for (var i: i32 = 0; i<23; i++) {
        if (d>=last) { break; }
        var gap: f32 = toe(local+d*v);
        if (gap<0.002) { return vec4f(d,9.0,fit.z,z); }
        d += gap*0.627;
    }
    return prior;
}

fn toeNormal(point: vec3f) -> vec3f {
    var h: vec3f = vec3f(0.0067,0.0,0.0);
    var slope: vec3f = vec3f(toe(point+h.xyy)-toe(point-h.xyy),
                      toe(point+h.yxy)-toe(point-h.yxy),
                      toe(point+h.yyx)-toe(point-h.yyx));
    return slope/max(0.00001,length(slope));
}

fn pier(o: vec3f, v: vec3f, inv: vec3f, z: f32, old: vec4f) -> vec4f {
    var fit: vec3f = slabs(o,inv,vec3f(3.851,1.063,z),vec3f(0.951,1.639,0.997));
    if (fit.x>=min(old.x,fit.y) || fit.y<=0.0) { return old; }
    var hit: vec4f = box(o,inv,vec3f(3.893,0.997,z),vec3f(0.738,1.182,0.844),5.0,z,old);
    hit = foot(o,v,inv,z,hit);
    hit = box(o,inv,vec3f(3.862,2.123,z),vec3f(0.741,0.067,0.909),6.0,z,hit);
    hit = box(o,inv,vec3f(3.842,2.239,z),vec3f(0.881,0.057,0.971),6.0,z,hit);
    // Project the sloping cap planes onto the side and front faces.
    var c: vec3f = o-vec3f(2.961,2.296,z);
    var n: vec3f = vec3f(c.x-1.85*c.y,0.971-c.z-0.709*c.y,0.971+c.z-0.709*c.y);
    var speed: vec3f = vec3f(v.x-1.85*v.y,-v.z-0.709*v.y,v.z-0.709*v.y);
    var roots: vec3f = -n*safeInv(speed);
    var nearD: vec3f = mix(vec3f(-131.0),roots,step(vec3f(0.0),speed));
    var entry: f32 = max(max(nearD.x,nearD.y),nearD.z);
    var u: vec3f = c+entry*v;
    if (entry>0.0 && entry<hit.x && u.y>=0.0 && u.y<=0.394 && u.x<1.761 && min(u.x-u.y*1.85,0.971-abs(u.z)-0.709*u.y)>=-0.000024) {
        var face: f32 = 5.0;
        if (entry==nearD.y) { face = 6.0; }
        if (entry==nearD.z) { face = -6.0; }
        hit = vec4f(entry,6.0,face,z);
    }
    return hit;
}
fn arcade(eye: vec3f, ray: vec3f, endT: f32) -> vec4f {
    var side: f32 = 2.0*step(0.0,ray.x)-1.0;
    var o: vec3f = vec3f(side*eye.x,eye.yz);
    var v: vec3f = vec3f(abs(ray.x),ray.yz);
    var inv: vec3f = safeInv(v);
    var hit: vec4f = vec4f(endT,0.0,0.0,0.0);
    var z: f32 = spanZ();
    var crossO: vec3f = eye.zyx;
    var crossV: vec3f = ray.zyx;
    var crossInv: vec3f = safeInv(crossV);
    if (eye.z<z+1.157) {
        var bridge: vec3f = slabs(crossO,crossInv,vec3f(z,3.53,0.0),vec3f(1.157,3.732,4.91));
        hit = barrel(crossO,crossV,crossInv,bridge,1.0,hit);
        hit = box(o,inv,vec3f(0.0,5.047,z),vec3f(4.859,0.115,1.281),7.0,z,hit);
        hit = box(o,inv,vec3f(0.0,7.247,z),vec3f(4.859,0.089,1.297),7.0,z,hit);
    }
    if (hit.x*ray.z+eye.z>z+8.19) {
        var second: vec3f = slabs(crossO,crossInv,vec3f(z+9.41,3.53,0.0),vec3f(1.157,3.732,4.91));
        hit = barrel(crossO,crossV,crossInv,second,1.0,hit);
    }
    var start: f32 = (2.893-o.x)*inv.x;
    if (start>=hit.x) { return hit; }
    var wall: vec3f = slabs(o,inv,vec3f(4.081,3.671,scroll()+18.0),vec3f(0.641,3.981,24.0));
    hit = barrel(o,v,inv,wall,0.0,hit);
    hit = box(o,inv,vec3f(3.496,5.031,scroll()+18.0),vec3f(0.443,0.093,24.0),8.0,0.0,hit);
    hit = box(o,inv,vec3f(3.478,4.892,scroll()+18.0),vec3f(0.357,0.048,24.0),8.0,1.0,hit);
    hit = box(o,inv,vec3f(3.361,7.593,scroll()+18.0),vec3f(0.253,0.082,24.0),8.0,2.0,hit);
    if (min(o.y+max(0.0,start)*v.y,o.y+hit.x*v.y)<2.71) {
        var at: f32 = o.z+v.z*max(0.0,start);
        var base: f32 = at-course(at);
        var inc: f32 = 5.4*(2.0*step(0.0,v.z)-1.0);
        for (var j: i32 = 0; j<3; j++) {
            var key: f32 = base+inc*f32(j);
            if ((key-o.z)*inv.z-1.0*abs(inv.z)>=hit.x) { break; }
            hit = pier(o,v,inv,key,hit);
        }
    }
    return hit;
}

fn wallNormal(p: vec3f, hit: vec4f, side: f32) -> vec3f {
    var f: f32 = hit.z;
    var n: vec3f = norm(f);
    if (hit.y==9.0) {
        n = toeNormal(vec3f(abs(p.x)-3.851,p.y-0.053,p.z-hit.w));
        return vec3f(side*n.x,n.yz);
    }
    if (abs(f)==4.0) {
        var u: f32 = p.z;
        if (hit.y==4.0) { u = p.x; }
        var spring: f32 = 2.337;
        if (p.y>5.037) { spring = 6.244; }
        if (hit.y==4.0) { spring = mix(1.397,6.013,step(5.037,p.y)); }
        n = normalize(vec3f(0.0,spring-p.y,hit.w-u));
    }
    if (f==5.0) { n = normalize(vec3f(-1.0,1.85,0.0)); }
    if (abs(f)==6.0) { n = normalize(vec3f(0.0,0.709,f/6.0)); }
    if (hit.y==2.0 || hit.y==4.0 || hit.y==7.0) {
        if (hit.y==7.0) { return n; }
        return n.zyx;
    }
    return vec3f(side*n.x,n.yz);
}

// Project both lips of the sunward wall. The matching circular
// openings form a tunnel for the low light rather than a single mask.
fn windowLight(point: vec2f, softness: f32) -> f32 {
    var u: f32 = abs(course(point.y));
    var arc: f32 = length(vec2f(2.7-u,max(point.x-2.337,0.0)))-1.891;
    var twin: f32 = max(5.351-point.x,length(vec2f(u-1.35,max(point.x-6.244,0.0)))-0.933);
    var distanceToEdge: f32 = min(min(arc,twin),7.675-point.x);
    return 1.0-smoothstep(-softness,softness,distanceToEdge);
}

fn lit(p: vec3f, sun: vec2f, softness: f32) -> f32 {
    var a: vec2f = p.yz+sun*max(0.0,p.x+3.44);
    var b: vec2f = p.yz+sun*max(0.0,p.x+4.722);
    var enter: f32 = windowLight(a,softness);
    if (p.x< -3.439) { enter = 1.0; }
    var leave: f32 = windowLight(b,softness);
    if (p.x< -4.721) { leave = 1.0; }
    return enter*leave;
}
// Switch to radial bed joints through the arch ring. Inside the
// vault carry each voussoir along the barrel to the outside face.
fn travertine(p: vec3f, rd: vec3f, hit: vec4f) -> vec3f {
    var n: vec3f = wallNormal(p,hit,2.0*step(0.0,rd.x)-1.0);
    var bridge: bool = hit.y==2.0 || hit.y==4.0 || hit.y==7.0;
    var inside: bool = hit.y==3.0 || hit.y==4.0;
    var ledge: bool = hit.y>=6.0;
    var hi: f32 = step(5.037,p.y);
    var axis: f32 = p.z;
    var deep: f32 = p.x;
    var dz: f32 = centerAt(p.z+0.79-2.7+1.35*hi,5.4-2.7*hi);
    var spring: f32 = mix(2.337,6.244,hi);
    var radius: f32 = mix(1.891,0.933,hi);
    var along: vec3f = vec3f(0.0,0.0,1.0);
    var across: vec3f = vec3f(1.0,0.0,0.0);
    if (bridge) {
        along = vec3f(1.0,0.0,0.0);
        across = vec3f(0.0,0.0,1.0);
        axis = p.x;
        deep = p.z-spanZ()-9.41*step(4.78,p.z-spanZ());
        dz = mix(p.x,centerAt(p.x,2.7),hi);
        spring = mix(1.397,6.013,hi);
        radius = mix(2.863,0.897,hi);
    }
    if (inside) { dz = axis-hit.w; }
    var dy: f32 = p.y-spring;
    var radial: vec2f = vec2f(dz,dy);
    var r: f32 = length(radial);
    var ring: f32 = r-radius;
    var pitch: f32 = 0.392-0.107*hi;
    var side: f32 = axis;
    var u: vec3f = along;
    if (abs(dot(n,along))>0.67 || inside) {
        side = deep;
        u = across;
    }
    if (abs(n.y)>0.99) { u = along; side = axis; }
    var seam: f32 = smoothstep(0.001,0.391,abs(p.y-4.967));
    var st: vec2f = vec2f(side,p.y);
    if (abs(n.y)>0.99) { st.y = deep; }
    var brick: vec2f = vec2f(st.x*(15.0/16.2),st.y*(2.857+0.781*hi));
    brick.x += hashCell(vec2f(floor(brick.y),37.0))*0.91;
    var key: vec2f = vec2f(repeatAt(floor(brick.x),15.0),floor(brick.y));
    var rim: f32 = 0.0;
    var ringBlock: f32 = 0.0;
    if (dy>=0.0 && (inside || (ring>=-0.0002 && ring<pitch && hit.y<=2.0))) {
        var arc: f32 = atan2(dy,dz);
        var polar: f32 = arc*mix(5.41127,3.50141,hi);
        var path: f32 = clamp(ring/pitch,0.0,1.0);
        if (inside) {
            path = deep*1.11;
            st.y = arc*radius;
        } else {
            u = (along*dy-vec3f(0.0,dz,0.0))/max(0.01,r);
            rim = 1.0-smoothstep(0.011,0.097,ring);
            ringBlock = 1.0;
        }
        brick = vec2f(polar,path);
        key = floor(brick)+vec2f(47.0,2.0*hi);
    }
    if (ledge) { brick.y = 0.5; }
    var a: vec4f = mineral(st*vec2f(0.24691358,0.287));
    var b: vec4f = mineral(st*vec2f(0.61728395,0.851)+vec2f(0.311,0.133));
    var seed: f32 = hashCell(key);
    var joint: vec2f = fract(brick)-vec2f(0.5);
    var width: vec2f = (vec2f(0.5)-abs(joint))*vec2f(1.99-1.073*ringBlock,1.0);
    var corner: f32 = max(0.0,0.167-width.x-width.y);
    var gap: f32 = min(width.x,width.y)-corner*(0.13+0.537*seed)+0.053*(b.y-0.597)+0.057*(a.y-0.431);
    var softness: f32 = min(0.051,0.0021*hit.x);
    var bevel: f32 = 1.0-smoothstep(-0.017,0.061+softness,gap);
    var grout: f32 = 1.0-smoothstep(0.003-softness,0.017+softness,gap);
    var slope: vec2f = (a.zw*1.39+b.zw*0.891)*(1.0-0.791*smoothstep(5.0,32.0,hit.x));
    var edge: vec2f = vec2f(step(width.x,width.y),step(width.y,width.x));
    slope += edge*joint*bevel*1.71;
    var bitangent: vec3f = cross(n,u);
    var relief: vec3f = normalize(n+slope.x*u+slope.y*bitangent);
    var sun: vec3f = sunDirVec();
    var visible: f32 = lit(p+n*0.013,sun.yz/(-sun.x),0.067+0.018*hit.x);
    var lambert: f32 = max(0.0,dot(relief,sun));
    var direct: f32 = visible*lambert*smoothstep(-0.21,0.23,dot(n,sun));
    var wet: f32 = 1.0-smoothstep(0.083,0.39,p.y+0.163*(b.x-0.5));
    var tide: f32 = (1.0-smoothstep(0.026,0.417,p.y-0.187*a.x))*smoothstep(0.379,0.68,b.x);
    var ochre: f32 = sat(0.21+0.797*seed+0.881*(a.x-0.5));
    var stone: vec3f = mix(vec3f(0.633,0.527,0.408),vec3f(0.773,0.561,0.331),ochre);
    stone *= clamp(1.049+1.21*(a.x-0.5)+0.418*(b.y-0.5)+0.317*(a.y-0.5),0.163,1.421);
    stone *= (1.0-0.271*bevel-0.39*grout)*(0.781+0.539*hashCell(key+vec2f(83.31,42.76))+ringBlock*0.437);
    var root: f32 = p.z-course(p.z);
    var ivy: f32 = hashCell(vec2f(floor(lane(root)/5.4),2.0*step(0.0,p.x)-1.0+17.0*hi));
    var hanging: f32 = mix(5.161,7.751,hi)-p.y;
    var veil: f32 = (1.0-smoothstep(0.019,0.279+0.851*ivy,abs(course(p.z)+0.137)))*smoothstep(0.16,0.41,ivy);
    var drape: f32 = smoothstep(0.0,0.13,hanging)*(1.0-smoothstep(0.091,1.93+1.33*ivy,hanging));
    if (!bridge) { stone *= 1.0-veil*drape*(0.371+0.643*a.x); }
    var age: f32 = 1.0-smoothstep(0.071,0.633,p.y-0.211*(a.x+b.y-1.0));
    var moss: f32 = smoothstep(0.37,0.679,0.491*a.x+0.573*b.y)*age;
    stone = mix(stone,vec3f(0.239,0.261,0.059),max(moss,tide));
    stone *= (1.0-0.477*age)*(0.761+0.239*smoothstep(0.13,0.379,p.y));
    stone *= 1.0-0.523*wet;
    if (hit.y==9.0) {
        var growth: f32 = sat(0.323+0.613*n.y+0.297*a.y-0.532*wet);
        stone = mix(vec3f(0.013,0.018,0.017),vec3f(0.221,0.231,0.087),growth);
        stone *= 0.773+0.39*b.y;
    }
    var sky: f32 = sat(0.533+0.497*relief.y);
    var access: f32 = 0.693+0.307*seam;
    if (inside) { access *= 0.627+0.293*sky; }
    if (p.y<2.1) { access *= 0.69+0.31*smoothstep(0.0,0.513,abs(p.y-2.067)); }
    var light: vec3f = vec3f(0.083,0.079,0.079)+vec3f(0.321,0.351,0.399)*sky;
    light += vec3f(0.127,0.069,0.031)*sat(-n.y+0.41);
    light *= access*(0.69+0.31*smoothstep(0.0,0.73,p.y));
    light += vec3f(1.93,1.197,0.603)*(0.17+0.99*uniforms.sunlight)*direct;
    var halfDir: vec3f = (sun-rd)/max(0.00001,length(sun-rd));
    var spec: f32 = pow(sat(dot(halfDir,relief)),24.0);
    var sparkle: f32 = smoothstep(0.009,0.027,p.y)*(1.0-smoothstep(0.029,0.061,p.y+0.019*(b.y-0.5)));
    return stone*light+vec3f(0.091,0.079,0.053)*sparkle*sky+vec3f(1.0,0.75,0.427)*(0.067+wet*0.911)*direct*spec+stone*rim*0.141;
}
// Intersect the foliage hull, then test successively deeper clumps.
// Tangential rays break through to the sky between the sprays.
fn canopy(eye: vec3f, rd: vec3f, pos: vec3f, radius: vec3f, seed: f32, prior: vec4f) -> vec4f {
    var span: vec2f = ellipse(eye-pos,rd,radius);
    if (span.x>prior.w || span.y<=0.0) { return prior; }
    // Mirror the oblique grain on the two banks. Otherwise an
    // oblique view through the arch can collapse a spray to a line.
    var slant: f32 = 1.0-2.0*step(0.0,pos.x);
    var thick: f32 = (span.y-span.x)/6.0;
    var begin: f32 = max(span.x,0.0);
    var sun: vec3f = sunDirVec();
    for (var i: i32 = 0; i<5; i++) {
        var d: f32 = begin+(f32(i)+0.37)*thick;
        if (d>=prior.w) { break; }
        var q: vec3f = (eye+rd*d-pos)/radius;
        var plane: vec2f = vec2f(q.x+q.z*(0.671*slant),q.y-0.293*q.z);
        var grain: vec4f = mineral(plane*radius.xy*0.379+vec2f(seed));
        var density: f32 = 0.79*grain.x+0.41*grain.y;
        var sprig: vec2f = (plane+vec2f(0.41*slant,0.41)*q.zy)*radius.xy;
        var fringe: f32 = noise2(sprig*13.773+vec2f(seed))+0.371*noise2(sprig*37.317)-0.672;
        var edge: f32 = dot(q,q)+0.811*fringe;
        if (radius.y>radius.x*2.0) {
            edge += max(0.0,q.y)*(0.33+dot(q.xz,q.xz)*1.33);
            edge += 0.143*sin(9.0*q.y+7.71*seed);
        }
        if (edge>density*1.173+0.061 || density<0.361) { continue; }
        var normQ: vec3f = normalize(q/radius+vec3f(grain.zw*3.74,0.0));
        var key: f32 = sat(0.263+0.947*dot(normQ,sun));
        var gold: f32 = pow(sat(dot(rd,sun)),12.0)*smoothstep(0.147,0.971,edge);
        var leaf: f32 = sat(2.31*(grain.y-0.273));
        var tint: vec3f = mix(vec3f(0.022,0.041,0.016),vec3f(0.362,0.337,0.083),leaf*key);
        tint += vec3f(1.671,0.971,0.173)*gold*(0.183+0.817*leaf);
        tint *= (0.611+0.497*seed)*(0.5+0.619*density);
        return vec4f(tint,d);
    }
    return prior;
}

// Strands root in the cap flashing. A pair of heart-shaped lobes
// and a taper form each blade around its midrib. Stagger the layers
// in depth so the curved stems separate from their shadows.
fn creeper(eye: vec3f, ray: vec3f, side: f32, old: vec4f) -> vec4f {
    var front: vec4f = old;
    if (abs(ray.x)<0.081 || (eye.x+ray.x*old.w)*side<2.628) { return front; }
    var inv: f32 = 1.0/abs(ray.x);
    var base: f32 = (2.677-side*eye.x)*inv;
    if (eye.y+max(base,old.w*step(0.0,ray.y))*ray.y<1.37) { return front; }
    var phaseT: f32 = phase();
    for (var j: i32 = 0; j<4; j++) {
        var layer: f32 = f32(j);
        var v: f32 = 3.163-0.113*layer;
        var d: f32 = (v-side*eye.x)*inv;
        if (d<=0.0 || d>=front.w) { continue; }
        var p: vec3f = eye+ray*d;
        if (p.y<1.381 || p.y>7.741) { continue; }
        var tier: f32 = step(5.153,p.y);
        var y: f32 = mix(5.161,7.751,tier)-p.y;
        var key: f32 = layer+4.0*tier+13.1*side;
        var dz: f32 = course(p.z);
        var id: f32 = hashCell(vec2f(floor(lane(p.z-dz)/5.4),side+17.0*tier));
        var range: f32 = 0.169+0.657*id;
        var swing: f32 = 0.027*sin(phaseT*2.0+y*4.7+key);
        var z: f32 = dz+0.049*layer+0.191*sin(phaseT+y*0.87+3.17*id)*y;
        var lengthY: f32 = (1.57+2.417*id)*(1.0-smoothstep(0.049,range,abs(z)));
        if (id<0.23 || y>lengthY || y<0.0) { continue; }
        var laneZ: f32 = (z+0.047*sin(5.0*y+key)+swing)*8.517;
        var seed: f32 = hashCell(vec2f(floor(laneZ),key+0.5));
        if (y>lengthY*(0.391+0.613*seed)) { continue; }
        var node: f32 = y*11.31+seed*6.31;
        var signZ: f32 = 1.0-2.0*step(0.5,fract(floor(node)*0.5));
        var vein: f32 = fract(laneZ)-0.5;
        var st: vec2f = turn(vec2f(vein,fract(node)-0.5),signZ*(0.19+0.541*seed)+swing);
        var leaf: f32 = length(vec2f(abs(st.x)-0.107,st.y+0.09))-0.327;
        var cut: f32 = abs(st.x)+0.581*st.y-0.341;
        if (st.y>0.0) { leaf = max(cut,st.y-0.571); }
        var gap: f32 = min(leaf,abs(vein)-0.047);
        var aa: f32 = clamp(d*0.013,0.021,0.219);
        var alpha: f32 = 1.0-smoothstep(-aa,aa,gap);
        if (alpha<0.007) { continue; }
        var fold: f32 = sat(0.5-0.731*st.x+0.319*signZ);
        var midrib: f32 = 1.0-smoothstep(0.0,0.069,abs(st.x));
        var light: f32 = sat(0.313+0.278*side-0.053*layer+0.347*fold);
        var olive: vec3f = mix(vec3f(0.013,0.027,0.009),vec3f(0.187,0.249,0.053),light*seed);
        olive += vec3f(0.117,0.163,0.047)*(0.27+fold)*midrib;
        olive += vec3f(0.261,0.177,0.039)*smoothstep(0.87,1.0,seed)*fold;
        front = vec4f(mix(front.rgb,olive,alpha),mix(front.w,d,alpha));
    }
    return front;
}

fn grove(eye: vec3f, ray: vec3f, old: vec4f) -> vec4f {
    var c: vec4f = creeper(eye,ray,2.0*step(0.0,ray.x)-1.0,old);
    var inv: vec3f = safeInv(ray);
    var side: f32 = 2.0*step(0.0,ray.x)-1.0;
    var reach: f32 = eye.z+max(0.0,(7.267-eye.y)*inv.y)*ray.z;
    if (ray.y>0.0 && reach<spanZ()+8.1 && eye.y+c.w*ray.y>7.23) {
        var first: f32 = reach-course(reach);
        for (var i: i32 = 0; i<4; i++) {
            var root: f32 = first+5.4*f32(i);
            var seed: f32 = hashCell(vec2f(floor(lane(root)/5.4),side));
            var height: f32 = 3.071+3.69*seed;
            var base: vec3f = vec3f(side*(3.311+0.137*seed),7.251,root+0.917*seed);
            c = canopy(eye,ray,base+vec3f(0.0,0.48*height,0.0),vec3f(0.297,0.739*height,0.433),seed,c);
            var pine: vec3f = base+vec3f(0.377*side,0.881+0.701*seed,1.183);
            c = canopy(eye,ray,pine,vec3f(0.971+0.561*seed,0.437+0.231*seed,0.937),1.0-seed,c);
            c = canopy(eye,ray,pine+vec3f(-0.67*side,-0.117,0.57),vec3f(0.817,0.369,0.891),0.73*seed,c);
            c = canopy(eye,ray,pine+vec3f(0.14*side,0.191,0.61),vec3f(0.993,0.517,0.899),0.937-0.37*seed,c);
            c = canopy(eye,ray,pine-vec3f(0.023,0.719,0.177),vec3f(0.111,0.921,0.089),0.19,c);
        }
    }
    if (abs(eye.x+ray.x*c.w)>4.74 && ray.y<0.451) {
        var t: f32 = (side*6.63-eye.x)*inv.x;
        var z: f32 = eye.z+t*ray.z;
        var first: f32 = z-course(z);
        for (var i: i32 = -1; i<=1; i++) {
            var key: f32 = first+f32(i)*5.4;
            var id: f32 = hashCell(vec2f(floor(lane(key)/5.4),side+21.0));
            var pos: vec3f = vec3f(side*(6.31+1.13*id),0.601+0.491*id,key+1.17);
            c = canopy(eye,ray,pos,vec3f(1.617,1.037+0.641*id,2.07),id,c);
            c = canopy(eye,ray,pos+vec3f(side*1.631,0.481,2.1),vec3f(1.617,1.531,2.063),1.0-id,c);
        }
    }
    if (eye.z+c.w*ray.z>spanZ()-1.0 && abs(ray.x)<0.31) {
        c = canopy(eye,ray,vec3f(0.69,0.367,spanZ()+14.7),vec3f(2.07,1.341,2.81),0.731,c);
        for (var j: i32 = 0; j<4; j++) {
            var k: f32 = f32(j);
            var pos: vec3f = vec3f(side*(3.209+1.067*sin(4.1*k+1.031*side)),1.13+0.731*cos(4.6*k),spanZ()+2.17+3.03*k);
            c = canopy(eye,ray,pos,vec3f(1.539,1.975,1.732),fract(0.317*k+0.27),c);
            c = canopy(eye,ray,pos+vec3f(0.49*side,1.233,0.711),vec3f(0.573,2.771,0.683),fract(0.711*k),c);
        }
    }
    return c;
}
fn distanceLight(ray: vec3f) -> vec3f {
    var sun: vec3f = sunDirVec();
    var m: f32 = sat(dot(ray,sun));
    var halo: f32 = pow(m,7.0);
    var g: f32 = sat(ray.y*1.57);
    var t: f32 = phase();
    var uv: vec2f = ray.xz/max(ray.y+0.117,0.059);
    var bank: vec4f = mineral(uv*vec2f(0.069,0.211)+vec2f(0.017*cos(t),0.031*sin(t)));
    var sky: vec3f = mix(vec3f(2.731,1.791,0.869),vec3f(0.673,0.671,0.769),g);
    sky += vec3f(1.0,0.73,0.369)*halo*(1.97+0.391*bank.x);
    sky += vec3f(0.51,0.41,0.31)*(bank.x-0.5);
    sky += vec3f(1.0,0.819,0.527)*(3.7*pow(m,149.0)+13.0*pow(m,1211.0));
    var q: vec2f = vec2f(ray.x*0.733+ray.z*0.131,ray.y);
    var canopy: vec4f = mineral(q*vec2f(1.373,2.57));
    var edge: f32 = -0.027+0.101*abs(ray.x)+0.083*canopy.x+0.019*canopy.y;
    var shore: vec3f = mix(vec3f(0.023,0.043,0.022),vec3f(0.441,0.379,0.096),sat(0.73*canopy.x+0.81*canopy.y-0.4));
    return mix(shore,sky,smoothstep(edge-0.037,edge+0.017,ray.y+0.019*bank.y));
}

// Integrate each shaft over the actual interval where the ray
// sees daylight through both faces of the vault. Fine gaps in the
// overhanging branches project into the mist along the same sun ray.
fn fan(eye: vec3f, ray: vec3f, slope: vec2f, depth: f32) -> f32 {
    var o: vec2f = eye.yz+slope*(eye.x+3.44);
    var v: vec2f = ray.yz+slope*ray.x;
    var shift: vec2f = slope*(4.722-3.44);
    var side: f32 = step(0.0,v.y)*2.0-1.0;
    var last: f32 = min(depth,15.7);
    var origin: f32 = o.y+shift.y*0.5;
    var first: f32 = origin-course(origin)+2.7-5.4*step(course(origin),0.0);
    var lengthInv: f32 = side/max(0.000001,abs(v.y));
    var ratio: f32 = 1.853-shift.y*0.5;
    var base: f32 = min((first-origin-ratio)*lengthInv,(first-origin+ratio)*lengthInv);
    var radius: f32 = ratio*abs(lengthInv);
    var total: f32 = 0.0;
    for (var i: i32 = 0; i<6; i++) {
        var start: f32 = base+5.4*f32(i)*abs(lengthInv);
        if (start>=last) { break; }
        var a: f32 = max(start,0.0);
        var b: f32 = min(start+2.0*radius,last);
        if (b<=a) { continue; }
        var y: f32 = o.x+shift.x+(a+b)*0.5*v.x;
        var top: f32 = 1.0-smoothstep(2.51,4.073,y);
        var centre: f32 = (a+b)*0.5;
        var span: f32 = b-a;
        var len: f32 = span*abs(v.x)*0.33;
        var blades: f32 = 0.317+0.371*sin(17.3*y+0.71)*exp(-sq(5.3*len));
        blades += 0.261*sin(30.7*y-0.13)*exp(-sq(8.7*len));
        blades += 0.187*sin(61.7*y+0.7)*exp(-sq(17.7*len));
        var density: f32 = exp(-0.093*centre)*(0.069+1.919*sq(max(0.0,blades)));
        total += span*top*density;
    }
    return total;
}

fn scatter(col: vec3f, eye: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var sun: vec3f = sunDirVec();
    var forward: f32 = sat(dot(ray,sun));
    var acc: f32 = fan(eye,ray,sun.yz/(-sun.x),depth);
    var tint: vec3f = mix(vec3f(0.389,0.373,0.309),vec3f(0.819,0.641,0.423),forward*forward);
    var extinction: f32 = exp(-min(depth,45.0)*(0.0021+0.009*uniforms.mist));
    var shaft: vec3f = vec3f(1.37,0.799,0.317)*uniforms.sunlight*acc*(0.061+0.203*uniforms.mist)*(0.097+pow(forward,6.0));
    return mix(tint,col,extinction)+shaft;
}

fn bankLight(eye: vec3f, ray: vec3f, hit: vec4f) -> vec3f {
    if (hit.y<0.5) { return distanceLight(ray); }
    var p: vec3f = eye+ray*hit.x;
    var c: vec3f = travertine(p,ray,hit);
    if (hit.x>32.0) { c = mix(c,distanceLight(ray),smoothstep(32.0,41.0,hit.x)); }
    return c;
}

// Project a small patch of the moving wave grid along the refracted
// sunlight. Its signed area on the bed gives a bounded caustic gain.
fn landing(edge: vec2i, depth: f32, beam: vec3f) -> vec2f {
    var cell: vec2i = vec2i(clamp(edge.x,0,256),(edge.y+512)%512);
    var waves: vec3f = textureLoad(wavesTex,cell,0).xyz;
    var normal: vec3f = normalize(vec3f(-waves.y,1.0,-waves.z));
    var ray: vec3f = refract(beam,normal,0.751);
    return ray.xz*(depth+waves.x)/max(0.161,-ray.y);
}

fn focusAt(cell: vec2i, depth: f32, beam: vec3f) -> f32 {
    var f: vec2f = landing(cell,depth,beam);
    var a: vec2f = vec2f(1.0,0.0)+(landing(cell+vec2i(1,0),depth,beam)-f)*16.0;
    var b: vec2f = vec2f(0.0,1.0)+(landing(cell+vec2i(0,1),depth,beam)-f)*31.60493827;
    var area: f32 = abs(a.x*b.y-a.y*b.x);
    return 1.0/max(0.231,area);
}

fn poolLight(q: vec3f, sun: vec3f, depth: f32) -> f32 {
    var ray: vec3f = refract(-sun,vec3f(0.0,1.0,0.0),0.751);
    var u: vec2f = q.xz+ray.xz*depth/ray.y;
    var z: vec2f = u*vec2f(16.0,31.60493827)+vec2f(128.0,0.0);
    var c: vec2i = vec2i(floor(z));
    var f: vec2f = fract(z);
    var low: f32 = mix(focusAt(c,depth,-sun),focusAt(c+vec2i(1,0),depth,-sun),f.x);
    var high: f32 = mix(focusAt(c+vec2i(0,1),depth,-sun),focusAt(c+vec2i(1,1),depth,-sun),f.x);
    return mix(low,high,f.y);
}

fn surface(p: vec3f, rd: vec3f, surf: vec3f) -> vec3f {
    var up: vec3f = normalize(vec3f(-surf.y,1.0,-surf.z));
    var refRay: vec3f = reflect(rd,up);
    var start: vec3f = p+0.003*up;
    var bounce: vec4f = arcade(start,refRay,55.0);
    var reflection: vec4f = grove(start,refRay,vec4f(bankLight(start,refRay,bounce),bounce.x));
    var mirror: vec3f = reflection.rgb;
    var lengthW: f32 = min(reflection.w,29.0);
    mirror = mix(mirror*vec3f(1.209,1.093,0.963),vec3f(0.431,0.357,0.226),1.0-exp(-lengthW*(0.003+0.009*uniforms.mist)));
    var under: f32 = 0.917+0.193*min(1.0,surf.x*0.037);
    var cosine: f32 = dot(-rd,up);
    var beam: vec3f = 0.751*rd+(0.751*cosine-sqrt(0.435999+0.564001*cosine*cosine))*up;
    var floorP: vec3f = p+beam*under/max(0.217,-beam.y);
    var tiles: vec2f = floorP.xz*vec2f(0.891,1.11111111);
    tiles.x += hashCell(vec2f(repeatAt(floor(tiles.y),18.0),0.0));
    var q: vec2f = abs(fract(tiles)-vec2f(0.5));
    var sand: vec4f = mineral(floorP.xz*vec2f(0.477,0.308641975));
    var rocks: f32 = 1.0-smoothstep(0.417,0.507,max(q.x,q.y)+0.057*(sand.y-0.5));
    var sun: vec3f = sunDirVec();
    var path: vec3f = refract(-sun,vec3f(0.0,1.0,0.0),0.751);
    var aperture: vec3f = floorP+path*(under/path.y);
    var through: f32 = lit(aperture,sun.yz/(-sun.x),0.137);
    if (through>0.001 && surf.x<9.0) {
        var gain: f32 = poolLight(floorP,sun,under);
        through *= mix(gain,1.0,smoothstep(4.7,9.0,surf.x));
    }
    var bottom: vec3f = vec3f(0.419,0.349,0.149)*sand.x*(0.291+0.871*rocks)*(0.169+0.731*through);
    var patina: f32 = hashCell(vec2f(floor(tiles.x),repeatAt(floor(tiles.y),18.0)));
    bottom *= 0.591+0.931*patina;
    var waterCol: vec3f = mix(bottom,vec3f(0.009,0.021,0.013),0.337+0.549*smoothstep(2.0,11.0,surf.x));
    var angle: f32 = sat(dot(up,-rd));
    var fresnel: f32 = 0.121+0.789*pow(1.0-angle,2.741);
    var glint: f32 = pow(sat(dot(refRay,sun)),1107.0)*lit(p,sun.yz/(-sun.x),0.057);
    return mix(waterCol,mirror,fresnel)+vec3f(5.17,3.77,1.87)*glint;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = phase();
    var eye: vec3f = camera(t)+vec3f(0.0,0.0,scroll());
    var ray: vec3f = viewRay(uv,t);
    var surf: vec3f = water(eye,ray);
    var hit: vec4f = arcade(eye,ray,min(59.0,surf.x));
    var color: vec3f = vec3f(0.0);
    if (hit.y<0.5 && surf.x<59.0) {
        color = surface(eye+ray*surf.x,ray,surf);
    } else {
        color = bankLight(eye,ray,hit);
    }
    var litScene: vec4f = grove(eye,ray,vec4f(color,hit.x));
    return vec4f(scatter(litScene.rgb,eye,ray,litScene.w),litScene.w);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

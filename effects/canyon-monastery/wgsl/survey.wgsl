// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    erosion: f32,
    lamps: f32,
    sunlight: f32,
    haze: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var mesaTex: texture_2d<f32>;
@group(0) @binding(2) var pathTex: texture_2d<f32>;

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

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    var z: f32 = 3.931*uniforms.approach-2.661;
    return vec3f(-1.691+0.601*(uniforms.travel-0.5)-0.307*z+0.131*sin(2.0*t),1.871+0.741*uniforms.altitude+0.056*sin(8.0*t),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.67,1.49,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.241);
    p = turn(p,0.019*sin(2.0*t)-0.016*cos(t));
    var yz: vec2f = turn(vec2f(p.y,1.029-0.347*tall),0.011+0.061*(0.5-uniforms.altitude)+0.026*cos(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.202-0.098*(uniforms.travel-0.5)-0.154*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn keyLight() -> vec3f { return normalize(vec3f(-1.131,0.417,1.0)); }
fn faceX(z: f32) -> f32 { return 3.917-0.307*z; }
fn lip(z: f32) -> f32 {
    return -4.421+0.594*sin(0.841*z+0.33)+0.151*sin(1.78*z)+0.49*smoothstep(5.7,8.7,z);
}
fn meander(z: f32) -> f32 {
    return -12.97-0.494*z+3.831*sin(z*0.251+0.781)+1.13*sin(0.413*z)+1.317*sin(0.586*z);
}
fn bench(z: f32) -> f32 {
    return -3.01*smoothstep(14.71,18.41,z)-4.33*smoothstep(17.13,34.71,z)-3.69*smoothstep(34.71,41.19,z)-3.14*smoothstep(41.19,60.0,z);
}

fn strata(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(log((21.0+p.x)/16.0)/0.00290,(p.y+20.0)/0.086667)-vec2f(0.5);
    q = clamp(q,vec2f(0.0),vec2f(846.99,510.99));
    var i: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var a: vec4f = mix(textureLoad(mesaTex,i,0),textureLoad(mesaTex,i+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(mesaTex,i+vec2i(0,1),0),textureLoad(mesaTex,i+vec2i(1),0),f.x);
    return mix(a,b,f.y);
}
fn box(p: vec3f, w: vec3f) -> f32 {
    var q: vec3f = abs(p)-w;
    return length(max(q,vec3f(0.0)))+min(0.0,max(q.x,max(q.y,q.z)));
}
fn wrap(x: f32, span: f32) -> f32 {
    return (fract(x/span+0.5)-0.5)*span;
}

fn trailAt(p: vec2f) -> vec4f {
    var q: vec2f = (p+vec2f(6.0,0.521))*vec2f(73.0,61.0)-vec2f(0.5);
    var over: f32 = min(q.x,0.0)/73.0;
    q = clamp(q,vec2f(0.0),vec2f(510.99,830.99));
    var i: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var a: vec4f = mix(textureLoad(pathTex,i,0),textureLoad(pathTex,i+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(pathTex,i+vec2i(0,1),0),textureLoad(pathTex,i+vec2i(1),0),f.x);
    return mix(a,b,f.y)+vec4f(0.0,over,0.0,0.0);
}
fn bay(x: f32, y: f32, z: f32) -> vec4f {
    var b: vec4f = vec4f(0.0,0.917,4.877,2.507);
    if (z>14.81) {
        b = vec4f(-3.131,0.271,3.13,2.143);
        if (y>4.212) { b = vec4f(-2.411,4.961,5.041,2.411); }
        if (y< -1.817) { b = vec4f(-4.131,-6.831,3.571,2.49); }
    }
    if (z>36.41) {
        b = vec4f(-7.64,2.013,3.373,2.013);
        if (y<0.731) { b = vec4f(-8.571,-4.911,3.731,2.571); }
    }
    if (z>14.81 && z<=36.41) { b.x += -0.717-0.197*(z-17.63); }
    if (z>36.41) { b.x += -4.241-0.181*(z-39.431); }
    return b;
}
fn hall(z: f32) -> vec2f {
    if (z<14.81) { return vec2f(6.11,13.63); }
    if (z<36.41) { return vec2f(17.63,33.161); }
    return vec2f(39.431,54.721);
}
fn sdf(p: vec3f) -> vec3f {
    var x: f32 = p.x-faceX(p.z);
    var r: vec4f = strata(p.zy);
    var west: f32 = p.x-r.x;
    var bed: f32 = p.y+13.03;
    var rock: f32 = min(west,bed);
    var mat: f32 = 1.0;
    if (bed<west) { mat = 2.0; }
    var east: f32 = r.y-p.x;
    var key: f32 = 0.0;
    if (p.z<14.81) {
        var frame: f32 = max(5.813-p.z,max(-p.y-0.39,p.y-6.37));
        east = max(east,min(-frame,0.61-x));
        if (x<0.77 && p.z<12.97 && x> -9.91) {
            var path: vec4f = trailAt(vec2f(x,p.z));
            var ledge: f32 = max(-path.y,p.z-12.411);
            var trail: f32 = max(ledge,p.y-path.x);
            var base: f32 = max(max(ledge-0.31+0.111*p.y+0.146*(r.w-1.71),p.y-path.x+0.131),p.z-12.714);
            if (base<rock) { rock = base; mat = 1.125; }
            if (trail<rock) { rock = trail; mat = 3.0; key = path.z; }
        }
    }
    if (p.z<5.03 || p.z>56.0 || p.y< -9.41 || p.y>11.041 || x< -19.11) {
        if (p.z<5.03) { east = min(east,5.43-p.z); }
        if (east<rock) { return vec3f(east,1.0,0.0); }
        return vec3f(rock,mat,key);
    }
    var b: vec4f = bay(x,p.y,p.z);
    var rn: vec2f = hall(p.z);
    var rim: f32 = max(rn.x-p.z,p.z-rn.y);
    var q: vec3f = vec3f(x-b.x,p.y-b.y,wrap(p.z-rn.x-0.391,b.w));
    var lid: f32 = abs(q.y - 0.5 * b.z) - 0.5 * b.z;
    var broad: f32 = max(rim - 0.617, lid - 0.591);
    east = min(east, max(broad, -q.x + 0.24));
    east = max(east, min(-broad, -q.x + 0.24));
    var cut: f32 = max(rim, max(lid, q.x - 4.75));
    east = max(east, -cut);
    var gap: f32 = abs(q.z) - 0.5 * b.w;
    var portal: f32 = length(vec2f(gap, max(q.y - 1.517, 0.0))) - 0.72;
    var niche: f32 = max(portal, max(q.x - 6.65, max(-q.y, rim)));
    east = max(east, -niche);
    // Let the stone under each gallery spread back into the cliff.
    var dropY: f32 = max(0.0, -(q.y + 0.24));
    var talus: f32 = smoothstep(0.0,1.541,dropY);
    var toe: f32 = 0.44 - dropY * 0.78 + 0.241*talus*(r.w-1.53);
    var corbelSlope: f32 = -q.x - toe;
    var corbel: f32 = max(rim - 0.58 + dropY*0.21, max(corbelSlope, max(q.y + 0.04, -q.y - 2.45)));
    east = min(east, corbel);
    if (east < rock) { rock = east; mat = 1.0; }
    rock = min(rock, max(0.761, max(-q.x - 0.691, broad)));
    if (broad > 0.641 || q.x < -1.91) { return vec3f(rock, mat, key); }
    var cornice: f32 = abs(q.y - b.z - 0.201);
    var entab: f32 = max(rim - 0.311, max(-q.x - 0.44 - 0.14 * smoothstep(0.257, 0.323, cornice), cornice - 0.33));
    var apron: f32 = max(rim - 0.56, max(-q.x - 0.46, abs(q.y + 0.22) - 0.24));
    var shelf: f32 = min(apron, entab);
    if (shelf < rock) { rock = shelf; mat = 4.0; key = 0.0; }
    if (q.x > 3.25 && rim < 0.0) {
        var carved: f32 = max(max(abs(portal - 0.087) - 0.079, abs(q.x - 4.68) - 0.14), -q.y);
        if (carved < rock) { rock = carved; mat = 4.0; }
    }
    // The wide carving and lintel are resolved above. Bound the
    // column, basin, and lantern together before carving the capital.
    var outer: f32 = max(rim,max(-q.x-0.713,q.x-1.011));
    if (outer>=rock) { return vec3f(rock,mat,key); }
    var capital: f32 = min(q.y,b.z-0.941-q.y);
    var radius: f32 = 0.229+0.063*sq(1.0-q.y/b.z);
    radius += 0.141*(1.0-smoothstep(0.114,0.42,capital));
    radius += 0.081*bell(25.71*(capital-0.339))+0.044*bell(36.31*(capital-0.467));
    var petal: f32 = 0.0;
    if (capital<0.891) {
        var rot: vec2f = q.xz/max(0.001,length(q.xz));
        for (var i: i32 = 0; i<4; i++) {
            rot = vec2f(sq(rot.x)-sq(rot.y),2.0*rot.x*rot.y);
        }
        var leaf: f32 = 0.5+0.5*rot.x;
        var foliage: f32 = smoothstep(0.131,0.357,capital)*(1.0-smoothstep(0.51,0.791,capital+0.079*leaf));
        var bud: f32 = bell((capital-0.614+0.097*leaf)*26.71);
        petal = foliage*(0.019+0.033*leaf)+0.023*bud;
    }
    var col: f32 = length(q.xz)-radius-petal;
    var foot: f32 = box(q-vec3f(0.0,0.09,0.0),vec3f(0.434,0.124,0.434))-0.021;
    var head: f32 = box(q-vec3f(0.0,b.z-1.021,0.0),vec3f(0.441,0.103,0.441))-0.029;
    var pillar: f32 = min(min(foot,head),max(col,-capital));
    var v: f32 = q.y-b.z+1.19;
    var barrel: f32 = length(vec2f(gap,max(v,0.0)));
    var arch: f32 = max(abs(q.x)-0.341,max(-v-0.041,0.391*b.w-barrel));
    arch = max(arch,q.y-b.z);
    var trim: f32 = max(abs(q.x)-0.421,max(abs(barrel-0.421*b.w)-0.047,-v));
    var shell: f32 = max(rim,min(pillar,min(arch,trim)));
    if (shell<rock) { mat = 4.0; rock = shell; key = capital; }
    var lamp: vec3f = vec3f(q.x-0.817,q.y-b.z+1.831,gap);
    var pot: f32 = length(lamp*vec3f(1.0,1.421,1.0))-0.184;
    var thread: f32 = max(length(lamp.xz)-0.017,abs(lamp.y-0.951)-0.931);
    var fire: f32 = max(rim,min(pot,thread));
    if (fire<rock) { rock = fire; mat = 5.0; key = lamp.y; }
    // Raised votive basins at the entry to each excavated bay.
    var bowl: vec2f = vec2f(q.x-0.431,gap+0.291);
    var basin: f32 = max(rim,max(length(bowl)-0.241-0.031*cos(q.y*37.0),abs(q.y-0.137)-0.149));
    if (basin<rock) { rock = basin; mat = 4.0; key = 0.0; }
    var wick: f32 = max(rim,length(vec3f(bowl.x,0.64*(q.y-0.361),bowl.y))-0.087);
    if (wick<rock) { rock = wick; mat = 6.0; key = q.y-0.361; }
    return vec3f(rock,mat,key);
}

// The cliffs are height fields in ZY. When the sight line leaves the
// galleries, switch to bracketing and refining the bank intersection.
// A lower bound on advance avoids pinning the ray to a grazing ridge.
fn valley(p: vec3f) -> vec2f {
    var limits: vec2f = strata(p.zy).xy;
    var r: f32 = p.y+13.03;
    var side: f32 = min(p.x-limits.x,limits.y-p.x);
    if (r < side) { return vec2f(r,2.0); }
    return vec2f(side,1.0);
}
fn hitWorld(eye: vec3f, ray: vec3f) -> vec4f {
    if (ray.x+ray.z*0.307 < -0.391 || (ray.x+ray.z*0.307 < -0.251 && ray.y>0.091)) {
        var z: f32 = 5.31;
        var pre: f32 = z;
        for (var k: i32 = 0; k < 103; k++) {
            var u: vec3f = eye+ray*z;
            if (u.z > 149.0 || u.y > 31.91) { return vec4f(230.0,0.0,0.0,0.0); }
            var s: vec2f = valley(u);
            if (s.x < 0.0) {
                for (var j: i32 = 0; j < 6; j++) {
                    var mid: f32 = 0.5*(pre+z);
                    if (valley(eye+ray*mid).x < 0.0) { z = mid; } else { pre = mid; }
                }
                return vec4f(z,valley(eye+ray*z).y,0.0,f32(k));
            }
            pre = z;
            z += clamp(s.x*0.89,0.19+0.0117*z,1.77+0.039*z);
        }
        return vec4f(230.0,0.0,0.0,0.0);
    }
    var d: f32 = 1.817;
    if (ray.y> -0.06) { d = max(4.019,(5.21-eye.z)/max(0.1,ray.z)); }
    var lo: f32 = d;
    for (var i: i32 = 0; i < 94; i++) {
        var p: vec3f = eye+d*ray;
        if (p.y > 31.91 || p.z > 149.0) { break; }
        if (p.z<12.13 && p.x-faceX(p.z)< -1.19) {
            var path: vec4f = trailAt(vec2f(p.x-faceX(p.z),p.z));
            var gap: f32 = max(-path.y-0.89,p.y-path.x);
            var span: f32 = min(gap,min(12.61-p.z,faceX(p.z)-p.x-0.87));
            if (span>0.023) {
                lo = d;
                d += max(0.031,0.901*span);
                continue;
            }
        }
        var gorge: bool = p.x-faceX(p.z) < -17.71 || p.z > 55.71 || p.y > 12.1;
        var h: vec3f = vec3f(0.0);
        if (gorge) { h = vec3f(valley(p),0.0); }
        else { h = sdf(p); }
        if (h.x < 0.0019+0.000221*d) {
            var hi: f32 = d;
            if (gorge || h.x < -0.0021) {
                for (var j: i32 = 0; j < 4; j++) {
                    var mid: f32 = 0.5*(lo+hi);
                    if (sdf(eye+ray*mid).x < 0.0019+0.000221*mid) { hi = mid; } else { lo = mid; }
                }
                h = sdf(eye+ray*hi);
            }
            return vec4f(hi,h.yz,f32(i));
        }
        lo = d;
        var stepLength: f32 = max(0.0091+d*0.00193,h.x*0.78);
        if (p.z < 3.41 && p.y > 1.317) {
            var reach: f32 = 3.51-p.z;
            if (ray.y < -0.001) { reach = min(reach,(p.y-1.211)/(-ray.y)); }
            stepLength = max(stepLength,reach*0.93);
        }
        if (gorge) { stepLength = clamp(0.61*h.x,0.149+0.011*d,1.457+0.027*d); }
        d += stepLength;
    }
    return vec4f(230.0,0.0,0.0,0.0);
}



fn draw(uv: vec2f) -> vec4f {
    return hitWorld(camera(),viewRay(uv));
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

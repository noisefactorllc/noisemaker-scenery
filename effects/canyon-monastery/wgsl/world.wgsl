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

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    var z: f32 = 4.17*uniforms.approach-2.577;
    return vec3f(-1.297+0.571*(uniforms.travel-0.5)-0.307*z+0.131*sin(2.0*t),1.701+0.671*uniforms.altitude+0.056*sin(8.0*t),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.67,1.49,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.241);
    p = turn(p,0.019*sin(2.0*t)-0.016*cos(t));
    var yz: vec2f = turn(vec2f(p.y,0.949-0.316*tall),0.017+0.121*(0.5-uniforms.altitude)+0.043*cos(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.131-0.134*(uniforms.travel-0.5)-0.219*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn strata(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(log((19.0+p.x)/13.0)/0.004212,(p.y+21.3)/0.15957)-vec2f(0.5);
    q = clamp(q,vec2f(0.0),vec2f(660.99,358.99));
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
fn faceX(z: f32) -> f32 {
    return 4.331-0.307*z;
}
// Each excavated hall uses the local vertical, a face parallel to the
// cliff and a common bay width. Windows and doorways run into the rock.
fn bay(x: f32, y: f32, z: f32) -> vec4f {
    var b: vec4f = vec4f(0.0,0.841,4.411,2.617);
    if (z > 15.47) {
        b = vec4f(-1.121,-0.719,3.631,2.317);
        if (y > 3.743) { b = vec4f(-0.431,4.617,4.641,2.491); }
        if (y < -2.171) { b = vec4f(-1.441,-6.641,3.371,2.49); }
    }
    if (z > 37.831) { b = vec4f(0.731,1.471,4.971,2.841); }
    return b;
}
fn sdf(p: vec3f) -> vec3f {
    var x: f32 = p.x-faceX(p.z);
    var r: vec4f = vec4f(-11.41,faceX(p.z)-2.14,0.0,0.0);
    if (x < -4.71 || p.y < -0.61 || p.z > 11.71 || p.y > 6.1) { r = strata(p.zy); }
    var west: f32 = p.x-r.x;
    var river: f32 = p.y+17.01;
    var rock: f32 = min(west,river);
    var mat: f32 = 1.0;
    if (river < west) { mat = 2.0; }
    if (p.y > 32.31) { return vec3f(3.1,1.0,0.0); }
    var east: f32 = r.y-p.x;
    if (p.z < 12.831) {
        east = max(east,min(12.831-p.z,min(p.y+0.31,0.731-x)));
    }
    if (p.z > 9.741 && p.z < 59.0) {
        var stepBack: f32 = min(1.71,min(p.z-9.741,59.0-p.z));
        var support: f32 = max(-x-0.817*stepBack,max(p.y-8.71,-16.719-p.y));
        east = min(east,support);
    }
    if (p.y > 6.17 && p.z > 6.71) {
        var lid: f32 = max(6.71-p.z,max(6.17-p.y,r.y-p.x-0.71-2.417*(r.w-0.341)));
        east = min(east,lid);
    }
    if (x < -5.17 || p.z > 76.0 || p.y < -10.71 || p.y > 13.91) {
        if (east < rock) { return vec3f(east,1.0,0.0); }
        return vec3f(rock,mat,0.0);
    }

    var edge: f32 = -x-3.671+0.131*sin(p.z*1.619)-0.115*cos(p.z*2.61);
    var ledge: f32 = max(edge,p.z-11.69);
    var w: f32 = clamp(floor((p.z-4.617)/0.483),0.0,6.0);
    var h: f32 = 0.149*w;
    var riser: f32 = 4.617+(w+1.0)*0.483;
    var stair: f32 = min(p.y-h,max(riser-p.z,p.y-h-0.149));
    if (w > 5.5) { stair = p.y-h; }
    var trail: f32 = max(ledge,stair);
    if (p.y < 0.761 && p.z < 14.0 && x < -1.41) {
        var s: vec4f = strata(p.zy);
        var offset: f32 = 0.471*(s.z-0.43)+0.14*(s.w-0.43);
        var base: f32 = max(p.z-12.71,max(edge-0.813+0.319*p.y+offset,p.y+0.261+0.41*offset));
        if (base < rock) { rock = base; mat = 1.0; }
    }
    if (trail < rock) { rock = trail; mat = 3.0; }
    var b: vec4f = bay(x,p.y,p.z);
    var start: f32 = 4.91;
    var end: f32 = 14.371;
    if (p.z > 15.47) { start = 16.611; end = 36.741; }
    if (p.z > 37.831) { start = 39.81; end = 57.71; }
    var rim: f32 = max(start-p.z,p.z-end);
    var q: vec3f = vec3f(x-b.x,p.y-b.y,wrap(p.z-start-0.391,b.w));
    var apron: f32 = max(rim-0.741,max(-q.x-0.876,abs(q.y+0.351)-0.361));
    var entab: f32 = max(rim-0.213,max(-q.x-0.561,abs(q.y-b.z-0.167)-0.341));
    var cut: f32 = max(rim,max(abs(q.y-b.z*0.5)-b.z*0.5, q.x-4.171));
    east = max(east,-cut);
    var nearGate: f32 = max(rim-0.441,abs(q.y-0.5*b.z)-0.5*b.z-0.621);
    east = max(east,min(-nearGate,-q.x+0.31));
    var gap: f32 = abs(q.z)-0.5*b.w;
    var portal: f32 = length(vec2f(gap,max(q.y-1.517,0.0)))-0.689;
    var niche: f32 = max(portal,max(q.x-6.217,max(-q.y,rim)));
    east = max(east,-niche);
    if (east < rock) { rock = east; mat = 1.0; }
    if (min(apron,entab) < rock) { rock = min(apron,entab); mat = 4.0; }
    var key: f32 = 0.0;
    if (q.x > 3.41 && rim < 0.0 && q.y > -0.01 && q.y < 2.7) {
        var carved: f32 = max(max(abs(portal-0.087)-0.079,abs(q.x-4.121)-0.131),-q.y);
        if (carved < rock) { rock = carved; mat = 4.0; }
    }
    if (rim < 1.231 && q.y > -0.91 && q.y < b.z+0.941) {
        var radius: f32 = 0.214+0.073*sq(1.0-q.y/b.z);
        var capital: f32 = min(q.y,b.z-0.93-q.y);
        radius += (1.0-smoothstep(0.037,0.431,capital))*0.129;
        radius += 0.071*bell(27.31*(capital-0.341))+0.037*bell(44.1*(capital-0.471));
        var col: f32 = length(q.xz)-radius;
        var foot: f32 = box(q-vec3f(0.0,0.121,0.0),vec3f(0.411,0.139,0.411));
        var head: f32 = box(q-vec3f(0.0,b.z-1.021,0.0),vec3f(0.453,0.141,0.453));
        var pillar: f32 = min(min(foot,head),max(col,max(-q.y,q.y-b.z+0.91)));
        var u: f32 = abs(q.z)-b.w*0.5;
        var v: f32 = q.y-b.z+1.19;
        var barrel: f32 = length(vec2f(u,max(v,0.0)));
        var arch: f32 = max(abs(q.x)-0.341,max(-v-0.041,0.391*b.w-barrel));
        arch = max(arch,q.y-b.z);
        var trim: f32 = max(abs(q.x)-0.421,max(abs(barrel-0.421*b.w)-0.047,-v));
        var shell: f32 = max(rim,min(pillar,min(arch,trim)));
        if (shell < rock) { mat = 4.0; rock = shell; key = capital; }
        var lamp: vec3f = vec3f(q.x-1.041,q.y-b.z+1.371,u);
        var pot: f32 = length(lamp*vec3f(1.0,1.421,1.0))-0.213;
        var thread: f32 = max(length(lamp.xz)-0.024,abs(lamp.y-0.781)-0.761);
        var fire: f32 = max(rim,min(pot,thread));
        if (fire < rock) { rock = fire; mat = 5.0; key = lamp.y; }
    }
    return vec3f(rock,mat,key);
}

// The cliffs are height fields in ZY. When the sight line leaves the
// galleries, switch to bracketing and refining the bank intersection.
// A lower bound on advance avoids pinning the ray to a grazing ridge.
fn valley(p: vec3f) -> vec2f {
    var limits: vec2f = strata(p.zy).xy;
    var r: f32 = p.y+17.01;
    var side: f32 = min(p.x-limits.x,limits.y-p.x);
    if (r < side) { return vec2f(r,2.0); }
    return vec2f(side,1.0);
}
fn hitWorld(eye: vec3f, ray: vec3f) -> vec4f {
    if (ray.x+ray.z*0.307 < -0.121 && eye.x-faceX(eye.z) < -4.817) {
        var z: f32 = 2.03;
        var pre: f32 = z;
        for (var k: i32 = 0; k < 67; k++) {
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
            z += clamp(s.x*0.72,0.461+0.031*z,2.53+0.063*z);
        }
        return vec4f(230.0,0.0,0.0,0.0);
    }
    var d: f32 = 1.281;
    var lo: f32 = d;
    for (var i: i32 = 0; i < 116; i++) {
        var p: vec3f = eye+d*ray;
        if (p.y > 31.91 || p.z > 149.0) { break; }
        var h: vec3f = sdf(p);
        var gorge: bool = p.x-faceX(p.z) < -5.121 || p.z > 62.31 || p.y > 12.1;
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
        var stepLength: f32 = max(0.0047+d*0.00147,h.x*0.877);
        if (p.z < 3.41 && p.y > 0.0) {
            var reach: f32 = 3.51-p.z;
            if (ray.y < -0.001) { reach = min(reach,p.y/(-ray.y)); }
            stepLength = max(stepLength,reach*0.93);
        }
        if (gorge) { stepLength = clamp(0.61*h.x,0.296+0.019*d,1.671+0.049*d); }
        d += stepLength;
    }
    return vec4f(230.0,0.0,0.0,0.0);
}

fn keyLight() -> vec3f { return normalize(vec3f(-0.761,0.441,0.681)); }
fn sky(d: vec3f, t: f32) -> vec3f {
    var s: vec2f = d.xy/max(0.063,d.z);
    var g: f32 = fbm(s*vec2f(2.141,7.31)+vec2f(0.071*sin(t),0.061*cos(t)));
    var n: f32 = fbm(s*14.671+vec2f(0.97*g));
    var sun: f32 = length(d-keyLight());
    var c: vec3f = mix(vec3f(0.981,0.671,0.429),vec3f(0.167,0.161,0.25),smoothstep(0.09,0.49,d.y));
    c *= 0.3+0.631*g+0.371*n;
    c += vec3f(0.817,0.347,0.131)*smoothstep(0.551,0.78,0.61*g+0.39*n);
    c += vec3f(1.141,0.761,0.341)*exp(-2.271*sun);
    c += vec3f(3.71,1.971,0.871)*exp(-7.611*sun);
    var az: f32 = s.x+0.031*sin(s.x*37.0);
    for (var ridge: i32 = 0; ridge < 4; ridge++) {
        var f: f32 = f32(ridge);
        var terrace: f32 = fbm(vec2f(az*4.7,11.0+9.717*f));
        var peak: f32 = 0.149+0.046*terrace-0.079*f+floor(terrace*6.0)*0.009+terrace*0.073+0.071*abs(s.x);
        var veil: f32 = smoothstep(peak-0.002,peak+0.001,s.y);
        var rock: vec3f = vec3f(0.819,0.417,0.291)*(1.0-0.177*f);
        c = mix(rock*(0.731+0.25*noise2(s*71.7)),c,veil);
    }
    return c;
}
fn normalAt(p: vec3f, e: f32) -> vec3f {
    var a: vec3f = vec3f(e,-e,-e);
    var b: vec3f = a.yxy;
    var c: vec3f = a.yyx;
    var v: vec3f = vec3f(e);
    var n: vec3f = a*sdf(p+a).x+b*sdf(p+b).x+c*sdf(p+c).x+v*sdf(p+v).x;
    return n/max(0.00001,length(n));
}
fn shadow(p: vec3f, n: vec3f, dist: f32) -> f32 {
    var l: vec3f = keyLight();
    var d: f32 = 0.071;
    var sh: f32 = 1.0;
    for (var i: i32 = 0; i < 10; i++) {
        var v: vec3f = p+l*d+n*(0.029+0.00031*dist);
        var h: f32 = sdf(v).x;
        sh = min(sh,13.7*h/d);
        if (sh < 0.001 || d > 16.3) { break; }
        d += clamp(h,0.031,2.43);
    }
    return sat(sh);
}
fn river(p: vec3f, ray: vec3f, t: f32) -> vec3f {
    var a: f32 = fbm(p.xz*vec2f(0.731,3.71)+vec2f(0.73*cos(t),0.71*sin(t)));
    var g: f32 = noise2(p.xz*4.313);
    var line: f32 = bell(15.711*(ray.x+0.554+0.131*(g-0.5)));
    var water: vec3f = mix(vec3f(0.013,0.041,0.063),vec3f(0.041,0.097,0.12),a);
    return water+vec3f(4.31,2.531,0.711)*sq(line)*smoothstep(0.431,0.691,a+0.131*g);
}
fn stone(p: vec3f, ray: vec3f, hit: vec4f, t: f32) -> vec3f {
    var e: f32 = 0.0047+hit.x*0.000619;
    var norm: vec3f = normalAt(p,e);
    var ao: f32 = sat(sdf(p+norm*0.239).x*4.173);
    var occlusion: f32 = sat(sdf(p+norm*0.871).x*1.117);
    var x: f32 = p.x-faceX(p.z);
    var b: vec4f = bay(x,p.y,p.z);
    var start: f32 = 4.91;
    if (p.z > 15.47) { start = 16.611; }
    if (p.z > 37.831) { start = 39.81; }
    var q: vec3f = vec3f(x-b.x,p.y-b.y,wrap(p.z-start-0.391,b.w));
    var lantern: vec3f = vec3f(q.x-1.041,q.y-b.z+1.371,abs(q.z)-0.5*b.w);
    var d: f32 = length(lantern);
    // Attach flicker to the fixture. Blend the phase where adjacent
    // lamps contribute equally at the dividing column.
    var fixture: f32 = p.z-q.z+b.w*(smoothstep(-0.411,0.411,q.z)-0.5);
    var fire: f32 = uniforms.lamps*(0.79+0.097*sin(7.0*t+fixture)+0.091*cos(13.0*t+1.217*fixture));
    if (hit.y > 4.5) {
        if (hit.z > -0.013 && hit.z < 0.137) {
            var wick: f32 = bell((hit.z-0.043)*23.7);
            var lattice: f32 = 0.24+0.76*smoothstep(0.0,0.71,abs(sin(lantern.x*41.711)));
            return vec3f(19.17,4.171,0.231)*fire*lattice*(0.31+wick);
        }
        return vec3f(0.861,0.291,0.071)*(0.671+0.591*norm.y)*fire;
    }
    var uv: vec2f = vec2f(0.831*p.z+p.x*0.371,p.y+p.x*0.171);
    if (hit.y > 2.5 && hit.y < 3.5) {
        uv = vec2f(p.x+0.117*p.y,p.z+0.911*p.y);
    }
    var patchy: f32 = fbm(0.741*uv);
    var seams: f32 = fbm(vec2f(0.671*uv.x,7.11*(uv.y+0.471*patchy)));
    var crust: f32 = fbm(17.541*uv);
    var grain: f32 = mix(noise2(uv*111.1),0.51,smoothstep(2.31,14.0,hit.x));
    var veins: f32 = noise2(vec2f(8.31*uv.x,36.41*(uv.y+0.081*seams)));
    var n: vec3f = normalize(norm+vec3f(veins-0.5,crust-0.51,grain-0.5)*(0.161+0.631*uniforms.erosion));
    var v: f32 = 0.44*patchy+0.349*seams+0.251*crust;
    var pale: vec3f = vec3f(1.131,0.677,0.43);
    var red: vec3f = vec3f(0.213,0.072,0.049);
    var mat: vec3f = mix(red,pale,smoothstep(0.341,0.76,v));
    mat *= (0.331+0.471*veins+0.376*grain+0.317*crust);
    if (hit.y > 3.5) {
        var flute: f32 = cos(57.41*q.z)*cos(57.41*q.x);
        var arc: f32 = length(vec2f(abs(q.z)-b.w*0.5,max(q.y-1.517,0.0)));
        var ring: f32 = bell((arc-0.781)*36.71);
        if (q.x > 3.4) { mat *= 0.731+0.671*ring; }
        var framing: f32 = min(q.y,b.z-0.93-q.y);
        var fret: f32 = (0.51+0.49*cos(117.71*q.z))*bell(14.11*(framing-0.531));
        mat *= 1.0+0.79*fret+0.33*bell((framing-0.661)*64.7);
        mat *= 1.161+0.146*flute;
        var block: f32 = abs(wrap(q.y,0.561));
        mat *= 0.441+0.573*smoothstep(0.0,0.017+0.0004*hit.x,block);
    }
    if (hit.y > 2.5 && hit.y < 3.5) {
        var coord: vec2f = p.xz*vec2f(1.371,2.1231);
        coord.x += floor(coord.y)*0.5;
        var tile: vec2f = abs(fract(coord)-vec2f(0.5));
        var edge: f32 = max(tile.x,tile.y);
        mat *= 0.91*(1.0-0.46*smoothstep(0.459,0.497,edge));
    }
    var sun: vec3f = keyLight();
    var direct: f32 = sat(dot(n,sun));
    var bounce: f32 = 0.173*sat(-n.y)+0.12*sat(-n.x)+0.211*sat(n.y);
    var ambient: vec3f = vec3f(0.217,0.139,0.211)*(0.441+0.636*sat(n.y))+vec3f(0.571,0.271,0.143)*bounce;
    var sh: f32 = 0.0;
    if (direct > 0.0) {
        var masonry: f32 = smoothstep(-7.17,-3.73,x);
        if (masonry < 1.0) {
            var shadeX: f32 = p.x-strata(p.zy+vec2f(1.31,0.91)).x;
            sh = smoothstep(0.87,1.741,shadeX)*smoothstep(-19.1,1.0,p.y);
        }
        if (masonry > 0.0) { sh = mix(sh,shadow(p,norm,hit.x),masonry); }
    }
    var light: vec3f = vec3f(2.791,1.731,1.131)*direct*sh*uniforms.sunlight;
    var facing: f32 = sat(dot(n,-lantern/max(0.014,d)));
    var lamp: vec3f = vec3f(13.11,3.931,0.371)*fire*facing*exp(-d*0.861)/(0.097+d*d);
    var cavity: f32 = 0.19+0.81*ao*(0.21+0.79*occlusion);
    var col: vec3f = mat*(ambient*cavity+light+lamp);
    if (q.x > 3.9 && p.z > 5.0 && p.z < 58.0) {
        var pools: f32 = bell(4.71*(abs(q.z)-0.5*b.w))*bell(3.731*(q.y-0.311));
        var area: f32 = smoothstep(5.91,6.17,q.x);
        var dish: f32 = abs(q.z)-b.w*0.5;
        var votive: f32 = bell(16.1*(q.y-0.321))*bell(dish*3.73);
        var candles: f32 = pow(sat(cos(dish*38.1+0.06*sin(11.0*t))),3.0);
        col += area*fire*(vec3f(5.731,1.19,0.061)*pools+vec3f(31.13,8.611,0.671)*votive*candles);
    }
    col += vec3f(1.13,0.271,0.033)*fire*bell(d*2.23)*smoothstep(4.91,5.41,p.z);
    col += vec3f(2.91,1.33,0.381)*sh*pow(sat(dot(sun,reflect(ray,n))),21.0)*sat(grain-0.711);
    return col;
}
fn atmosphere(eye: vec3f, ray: vec3f, c: vec3f, dist: f32, t: f32) -> vec3f {
    var angle: f32 = length(ray-keyLight());
    var fog: vec3f = mix(vec3f(0.219,0.171,0.211),vec3f(0.671,0.341,0.217),exp(-2.11*angle));
    var depth: f32 = 1.0-exp(-max(0.0,dist-4.21)*(0.0031+0.011*uniforms.haze));
    var col: vec3f = mix(c,fog,depth);
    if (dist > 190.0) { col = c; }
    var reach: f32 = min(dist,84.0);
    var u: f32 = ray.y+ray.x*0.491;
    var v: f32 = ray.x-0.51*ray.y;
    var w: f32 = fbm(vec2f(u*51.97+0.131*sin(t),v*2.911+0.173*cos(t)));
    var beam: f32 = bell((u-0.026)*11.8)*(0.331+0.961*w);
    col += vec3f(0.791,0.31,0.127)*beam*uniforms.sunlight*(1.0-exp(-0.073*reach));
    col += vec3f(0.551,0.241,0.131)*exp(-4.617*angle);
    return col;
}
fn draw(uv: vec2f) -> vec4f {
    var t: f32 = tau();
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var hit: vec4f = hitWorld(eye,ray);
    var p: vec3f = eye+ray*hit.x;
    var c: vec3f = vec3f(0.0);
    if (hit.y < 0.5) { c = sky(ray,t); }
    else if (hit.y > 1.5 && hit.y < 2.5) { c = river(p,ray,t); }
    else { c = stone(p,ray,hit,t); }
    return vec4f(atmosphere(eye,ray,c,hit.x,t),hit.x);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

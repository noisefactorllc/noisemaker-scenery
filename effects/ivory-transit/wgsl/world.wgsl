// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sundial: f32,
    moon: f32,
    brine: f32,
    polish: f32,
    encounter: f32,
    exposureLevel: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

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

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn mile() -> f32 { return 144.0*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = phase();
    return vec3f(0.51*(uniforms.travel-0.5)+0.087*sin(4.0*t),1.412+0.57*(uniforms.altitude-0.5)+0.029*sin(8.0*t),mile());
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = phase();
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.21);
    film = turn(film,0.008*sin(3.0*t)+0.009*(uniforms.travel-0.5));
    var yz: vec2f = turn(vec2f(film.y,0.982+0.09*uniforms.approach),0.031+0.027*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-0.376-0.109*(uniforms.travel-0.5)+0.079*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn wrap(x: f32, period: f32) -> f32 { return period*(fract(x/period+0.5)-0.5); }
fn stripe(x: f32, period: f32) -> f32 { return abs(wrap(x,period)); }
fn pulse(x: f32) -> f32 { return sq(sq(x)); }
fn sunRay() -> vec3f { return normalize(vec3f(-0.531,1.0,-0.681+0.37*(uniforms.sundial-0.5))); }
fn alloy(n: vec3f, rd: vec3f, gloss: f32) -> vec3f {
    var r: vec3f = reflect(rd,n);
    var key: f32 = sat(dot(r,sunRay()));
    var edge: f32 = pulse(1.0-sat(-dot(rd,n)));
    var c: vec3f = mix(vec3f(0.091,0.081,0.127),vec3f(0.74,0.811,1.071),smoothstep(-0.09,0.11,r.y));
    c += vec3f(1.27,1.176,1.01)*(0.67*smoothstep(0.78,0.97,-r.y)+0.41*exp(-19.0*abs(r.y+0.159)));
    c += vec3f(0.39,0.217,0.144)*exp(-29.0*abs(r.y-0.53));
    return c*(0.41+gloss*0.57+0.61*edge)+vec3f(19.1,16.1,12.1)*pow(key,271.0);
}
fn box(eye: vec3f, rd: vec3f, center: vec3f, halfSize: vec3f) -> vec4f {
    var inv: vec3f = mix(vec3f(-1.0),vec3f(1.0),step(vec3f(0.0),rd))/max(abs(rd),vec3f(0.000001));
    var m: vec3f = (center-eye)*inv;
    var h: vec3f = halfSize*abs(inv);
    var a: vec3f = m-h;
    var b: vec3f = m+h;
    var d: f32 = max(a.x,max(a.y,a.z));
    if (d < 0.0001 || d > min(b.x,min(b.y,b.z))) { return vec4f(0.0,0.0,0.0,200.0); }
    return vec4f(-sign(rd)*step(vec3f(d),a),d);
}

// Clip a ray from the interior against nested profiles of the vault.
// The resulting interval spans the only possible pier crossings, including reflected rays.
fn bound(eye: vec2f, dir: vec2f, n: vec2f, k: f32, w: f32, pair: vec4f) -> vec4f {
    var hit: vec4f = pair;
    var d: f32 = dot(dir,n);
    if (d > 0.00001) {
        var a: f32 = (k-dot(eye,n))/d;
        if (a < hit.z) { hit = vec4f(-n,a,hit.w); }
        hit.w = min(hit.w,a+w/d);
    }
    return hit;
}
fn family(eye: vec3f, rd: vec3f, hit: vec4f, tilt: f32, offset: f32) -> vec4f {
    var x: f32 = eye.z-1.38-tilt*(eye.x-2.31)-offset;
    var k: f32 = rd.z-tilt*rd.x;
    var local: f32 = wrap(x+hit.z*k,12.0);
    if (abs(local) < 0.497) { return vec4f(hit.xy,0.0,hit.z); }
    if (abs(k) < 0.00001) { return vec4f(0.0,0.0,0.0,200.0); }
    var reach: f32 = (12.0*step(0.0,local*k)-sign(k)*local-0.497)/abs(k);
    if (reach+hit.z > hit.w) { return vec4f(0.0,0.0,0.0,200.0); }
    return vec4f(normalize(vec3f(tilt,0.0,-1.0))*sign(k),hit.z+reach);
}
fn arcade(eye: vec3f, rd: vec3f) -> vec4f {
    var q: vec2f = eye.xy-vec2f(2.31,0.0);
    var h: vec4f = vec4f(0.0,0.0,200.0,200.0);
    h = bound(q,rd.xy,vec2f(0.0,1.0),7.481,0.599,h);
    for (var j: i32 = 0; j < 2; j++) {
        var s: f32 = 2.0*f32(j)-1.0;
        h = bound(q,rd.xy,vec2f(s*0.891,0.454),7.572,0.599,h);
        // Exact tangent fillet between the inclined wall and the soffit.
        var delta: vec2f = q-vec2f(3.656*s,5.801);
        var vv: f32 = max(0.0000001,dot(rd.xy,rd.xy));
        var mid: f32 = -dot(delta,rd.xy)/vv;
        var foot: vec2f = delta+rd.xy*mid;
        for (var j2: i32 = 0; j2 < 2; j2++) {
            var r: f32 = 1.68+0.599*f32(j2);
            var disc: f32 = r*r-dot(foot,foot);
            if (disc < 0.0) { continue; }
            var at: f32 = mid+sqrt(disc/vv);
            var n: vec2f = (delta+rd.xy*at)/r;
            if (n.y <= 0.454 || n.x*s < 0.0 || at < 0.0) { continue; }
            if (j2 == 0 && at < h.z) { h = vec4f(-n,at,h.w); }
            if (j2 == 1) { h.w = min(h.w,at); }
        }
    }
    if (rd.y < -0.00001) { h.w = min(h.w,(-3.72-eye.y)/rd.y); }
    if (h.z > h.w || h.z >= 177.0) { return vec4f(0.0,0.0,0.0,200.0); }
    var a: vec4f = family(eye,rd,h,0.713,0.0);
    var b: vec4f = family(eye,rd,h,-0.713,6.0);
    if (b.a < a.a) { return b; }
    return a;
}
fn awning(p: vec3f) -> f32 {
    var k: f32 = arcade(p,sunRay()).a;
    return smoothstep(121.0,169.0,k);
}
fn concrete(p: vec3f, n: vec3f, rd: vec3f) -> vec3f {
    var lift: f32 = p.y+0.46*abs(p.x-2.31);
    if (abs(n.y) > 0.53) { lift = p.x; }
    var span: f32 = wrap(p.z-1.38-0.713*(p.x-2.31),12.0);
    if (abs(span) > 0.501) { span = wrap(p.z-1.38+0.713*(p.x-2.31)-6.0,12.0); }
    var q: vec2f = vec2f(span,lift);
    if (abs(n.z) > 0.36) { q.x = abs(p.x-2.31)+0.47*p.y; }
    var silt: f32 = fbm(q*vec2f(12.37,2.13));
    var pore: f32 = noise2(q*117.0);
    var pit: f32 = 1.0-smoothstep(0.021,0.054,length(vec2f(stripe(q.x+0.21,0.651),stripe(q.y,1.451))));
    var divide: f32 = 1.0-smoothstep(0.001,0.012,stripe(q.y+0.144,1.451));
    var age: f32 = (0.73+0.37*silt+0.171*pore)*(1.0-0.61*pit-0.27*divide);
    var lamp: f32 = sat(dot(n,sunRay()));
    var hairline: f32 = 1.0-smoothstep(0.0,0.013,stripe(q.x,0.463));
    var patina: f32 = noise2(13.0*q+vec2f(0.49*silt));
    var edge: f32 = 1.0-smoothstep(0.0,0.033,0.501-abs(span));
    age *= 0.91+0.19*patina-0.17*hairline+edge*0.11;
    age *= 1.0-0.41*smoothstep(0.64,0.791,silt*0.61+pore*0.39);
    var under: vec3f = mix(vec3f(0.416,0.387,0.479),vec3f(0.678,0.523,0.479),sat(-n.y));
    under += vec3f(0.011,0.101,0.147)*uniforms.brine*sat(0.19-n.y)*(1.0-0.49*sat(0.14*p.y));
    var col: vec3f = under+vec3f(2.16,1.91,1.61)*lamp;
    col *= 0.71+0.29*smoothstep(-3.62,0.34,p.y);
    return col*age*(0.92+0.16*sat(1.0+dot(n,rd)));
}
// The approach eases through a close pass. The wrap is beyond atmospheric extinction.
fn station() -> f32 {
    var u: f32 = fract(uniforms.time+0.5+0.059*(uniforms.encounter-0.5))-0.5;
    return 5.191-346.0*(u-0.153*sin(6.28318531*u));
}

fn air(rd: vec3f) -> vec3f {
    var h: f32 = max(rd.y,0.0);
    var c: vec3f = mix(vec3f(0.117,0.343,0.949),vec3f(0.003,0.111,0.421),smoothstep(0.014,0.381,h));
    c = mix(c,vec3f(0.003,0.033,0.153),smoothstep(0.381,0.89,h));
    c += vec3f(0.59,0.621,0.672)*exp(-41.0*h);
    return c;
}
fn mesas(rd: vec3f, softness: f32) -> vec3f {
    var h: f32 = rd.y;
    var c: vec3f = air(rd);
    // Forward scattering around the limb stays visible when the disc passes behind a pier.
    var axis: vec3f = normalize(vec3f(1.21,0.436,1.0));
    c += vec3f(0.101,0.141,0.211)*uniforms.moon*pow(sat(dot(rd,axis)),13.0);
    if (h > 0.141) {
        var orbit: vec3f = axis;
        var v: vec3f = rd-orbit*dot(orbit,rd);
        var radius: f32 = 0.049+0.052*uniforms.moon;
        var d: f32 = dot(v,v)/(radius*radius);
        if (d < 1.0 && dot(orbit,rd) > 0.0) {
            var n: vec3f = normalize(v/radius-orbit*sqrt(1.0-d));
            var light: f32 = sat(0.09+dot(n,normalize(vec3f(-0.831,0.91,0.09))));
            var marble: f32 = fbm(n.xy*7.21+vec2f(fbm(n.yz*19.0)*2.61));
            c += vec3f(0.83,0.831,0.77)*(0.041+light*light*1.19)*(0.19+1.59*marble)*(1.0-smoothstep(0.967,1.0,d));
        }
        return c;
    }
    var angle: f32 = atan2(rd.x,rd.z);
    for (var j: i32 = 0; j < 3; j++) {
        var g: f32 = f32(j);
        var u: f32 = angle*(6.7-1.47*g)+g*43.7+0.013*sin(phase()+g);
        var plateau: f32 = smoothstep(0.49,0.654,noise2(vec2f(u,71.67+g)));
        if (j == 2) { plateau = 1.0-smoothstep(0.09,0.241,abs(angle-1.22)); }

        var ridged: f32 = fbm(vec2f(u*17.3,71.7));
        var summit: f32 = 0.004+(0.034+0.046*g)*plateau+0.017*ridged-0.004*g;
        var toe: f32 = 0.009*g-0.002;
        var bluff: f32 = h+toe;
        if (bluff > summit) { continue; }
        var y: f32 = sat(bluff/max(0.001,summit));
        var uv: vec2f = vec2f(21.61*u,31.0*bluff);
        uv.x += 14.76*sq(1.0-y)*(fract(u*1.43)-0.5);
        var gully: f32 = fbm(uv+vec2f(1.71*fbm(uv*0.47)));
        var crease: f32 = noise2(uv*vec2f(6.91,12.01));
        var ridge: f32 = 0.83+0.17*sin(7.1*uv.x+3.61*gully);
        var exposure: f32 = smoothstep(0.41,0.668,gully+0.18*(crease-0.49)+0.329*sq(1.0-y));
        var peak: vec3f = mix(vec3f(0.071,0.126,0.319),vec3f(1.99,1.77,1.52),exposure*ridge);
        peak *= 0.51+0.941*crease;
        if (y > 0.93) { peak += vec3f(0.376,0.311,0.241); }
        c = mix(peak,vec3f(0.53,0.681,0.991),0.419-0.169*g+softness*0.226);
    }
    return c;
}
fn brineCoord(p: vec2f) -> vec2f {
    var theta: f32 = p.y*0.0436332313;
    return vec2f(0.12*p.x+2.74*sin(theta),2.74*cos(theta)+0.041*p.x);
}
fn lake(p: vec3f, rd: vec3f) -> vec3f {
    var q: vec2f = brineCoord(p.xz);
    var salt: f32 = fbm(q*0.57+vec2f(0.91*noise2(3.7*q)));
    var wave: f32 = noise2(q*vec2f(12.67,41.31)+vec2f(0.63*sin(phase()),0.19*cos(phase())));
    var crust: f32 = smoothstep(0.54,0.568,salt+0.046*wave);
    var shore: f32 = smoothstep(0.44,0.561,salt+0.021*wave);
    var reflectDir: vec3f = reflect(rd,normalize(vec3f(0.014*(salt-0.5),1.0,0.023*(wave-0.5))));
    var glitter: vec3f = mesas(reflectDir,1.0);
    var water: vec3f = mix(vec3f(0.004,0.211,0.357),vec3f(0.099,0.797,0.89),uniforms.brine*0.71+shore*0.41);
    water *= 0.63+0.77*wave;
    water = mix(water,glitter,0.17+0.51*pulse(1.0+rd.y));
    var shale: vec3f = mix(vec3f(0.32,0.411,0.671),vec3f(2.37,2.19,1.97),smoothstep(0.531,0.644,salt+wave*0.059));
    var c: vec3f = mix(water,shale*(0.81+0.34*wave),crust);
    c *= 0.43+0.57*smoothstep(2.67,5.37,abs(p.x-3.7));
    return c;
}
fn panorama(eye: vec3f, rd: vec3f) -> vec4f {
    if (rd.y >= -0.021) { return vec4f(mesas(rd,0.0),186.0); }
    var d: f32 = (-3.68-eye.y)/rd.y;
    var p: vec3f = eye+d*rd;
    var sea: vec3f = lake(p,rd);
    sea = mix(sea,vec3f(0.69,0.791,0.991),smoothstep(121.0,245.0,d));
    return vec4f(sea,min(183.0,d));
}

// Intersect a continuous extrusion, then select the next support along its length.
fn beam(eye: vec3f, rd: vec3f, c: vec2f, radius: vec2f, repeatZ: f32, halfSpan: f32) -> vec4f {
    var bar: vec4f = box(eye,rd,vec3f(c,eye.z+91.0),vec3f(radius,96.0));
    if (bar.a >= 186.0 || repeatZ < 0.01) { return bar; }
    var z: f32 = eye.z+rd.z*bar.a;
    var at: f32 = wrap(z,repeatZ);
    if (abs(at) <= halfSpan) { return bar; }
    return box(eye,rd,vec3f(c,z-at+repeatZ*step(0.0,at)),vec3f(radius,halfSpan));
}
fn railbed(eye: vec3f, rd: vec3f, other: vec4f) -> vec4f {
    if (rd.y >= 0.0 && eye.y > 1.185) { return other; }
    var hit: vec4f = other;
    var n: vec3f = vec3f(0.0);
    var surface: i32 = 0;
    for (var k: i32 = 0; k < 26; k++) {
        if (rd.x > 0.0 && k >= 14 && k <= 20) { continue; }
        if (rd.x < 0.0 && (k >= 21 || (k > 0 && k < 13))) { continue; }
        var c: vec2f = vec2f(0.49,-0.19);
        var r: vec2f = vec2f(1.911,0.19);
        var pitch: f32 = 0.0;
        var halfSpan: f32 = 1.0;
        if (k == 1) { c = vec2f(2.01,0.067); r = vec2f(0.063,0.073); }
        if (k == 2) { c = vec2f(2.266,0.029); r = vec2f(0.061,0.036); }
        if (k == 3) { c = vec2f(5.18,0.031); r = vec2f(1.379,0.189); }
        if (k == 4 || k == 5) { c = vec2f(4.161+2.038*f32(k-4),0.269); r = vec2f(0.113,0.094); }
        if (k == 6 || k == 7) { c = vec2f(4.161+2.038*f32(k-6),0.37); r = vec2f(0.161,0.057); }
        if (k == 8) { c = vec2f(5.18,-0.281); r = vec2f(1.46,0.136); pitch = 2.25; halfSpan = 0.197; }
        if (k == 9) { c = vec2f(5.18,-0.577); r = vec2f(1.171,0.171); pitch = 4.5; halfSpan = 0.276; }
        if (k == 10) { c = vec2f(5.18,-2.411); r = vec2f(1.191,1.701); pitch = 4.5; halfSpan = 0.461; }
        if (k == 11) { c = vec2f(4.021,0.039); r = vec2f(0.141,0.217); pitch = 2.25; halfSpan = 0.137; }
        if (k == 12) { c = vec2f(2.127,0.051); r = vec2f(0.241,0.043); pitch = 1.125; halfSpan = 0.076; }
        if (k == 13) { c = vec2f(0.487,-2.1); r = vec2f(1.499,1.83); pitch = 4.5; halfSpan = 0.451; }
        // Co-moving guardrail on the open observation car.
        if (k == 14) { c = vec2f(-0.556,0.411); r = vec2f(0.081,0.449); }
        if (k == 15) { c = vec2f(-0.556,0.922); r = vec2f(0.017,0.236); pitch = 1.41; halfSpan = 0.018; }
        if (k == 16) { c = vec2f(-0.556,0.879); r = vec2f(0.091,0.031); }
        if (k == 17) { c = vec2f(-0.556,1.148); r = vec2f(0.036); }
        if (k == 18) { c = vec2f(-1.391,0.21); r = vec2f(0.793,0.27); }
        if (k == 19) { c = vec2f(-0.557,0.891); r = vec2f(0.061,0.026); pitch = 1.41; halfSpan = 0.081; }
        if (k == 20) { c = vec2f(-0.499,0.783); r = vec2f(0.051,0.066); pitch = 1.41; halfSpan = 0.041; }
        if (k == 21) { c = vec2f(3.903,0.151); r = vec2f(0.116,0.034); }
        if (k == 22) { c = vec2f(3.914,-0.098); r = vec2f(0.127,0.027); }
        if (k == 23) { c = vec2f(4.04,-0.529); r = vec2f(0.141,0.091); pitch = 2.25; halfSpan = 0.141; }
        if (k == 24) { c = vec2f(4.074,-0.706); r = vec2f(0.169,0.071); pitch = 4.5; halfSpan = 0.317; }
        if (k == 25) { c = vec2f(5.18,-0.694); r = vec2f(1.263,0.133); pitch = 4.5; halfSpan = 0.529; }
        if (rd.y < 0.0 && eye.y+rd.y*hit.a > c.y+r.y+0.00001) { continue; }
        var origin: vec3f = eye;
        if (k > 13 && k <= 20) { origin.z = 0.0; }
        var beamHit: vec4f = beam(origin,rd,c,r,pitch,halfSpan);
        if (beamHit.a >= hit.a) { continue; }
        if (k > 13 && k <= 20 && beamHit.a*rd.z > 5.863) { continue; }
        if (k == 17) {
            var rel: vec2f = eye.xy-c;
            var den: f32 = max(0.000001,dot(rd.xy,rd.xy));
            var at: f32 = -dot(rel,rd.xy)/den;
            var q: vec2f = rel+at*rd.xy;
            var det: f32 = r.x*r.x-dot(q,q);
            if (det < 0.0) { continue; }
            beamHit.a = at-sqrt(det/den);
            beamHit = vec4f(normalize(rel+beamHit.a*rd.xy),0.0,beamHit.a);
            if (beamHit.a > hit.a || beamHit.a*rd.z > 5.863) { continue; }
        }
        n = beamHit.xyz;
        surface = k+1;
        hit.a = beamHit.a;
    }
    if (surface == 0) { return other; }
    var p: vec3f = eye+rd*hit.a;
    var solar: f32 = awning(p);
    if (p.x > 3.1 && p.y < 0.51) {
        var s: vec3f = sunRay();
        var caster: vec3f = p+s*((1.671-p.y)/s.y);
        var zDist: f32 = abs(caster.z-eye.z-station()-56.0);
        solar *= smoothstep(-0.039,0.019,max(abs(caster.x-5.18)-1.387,zDist-54.681));
    }
    var z: f32 = wrap(p.z,144.0);
    if (surface >= 15 && surface <= 21) { z = p.z-eye.z; }
    var uv: vec2f = vec2f(p.x+p.y,z);
    if (abs(n.z) > 0.5) { uv = p.xy; }
    var brushed: f32 = noise2(uv*vec2f(191.0,0.37));
    var cone: f32 = hit.a/max(0.15,abs(dot(n,rd)))/uniforms.resolution.y;
    brushed = mix(brushed,0.5,smoothstep(0.001,0.03,cone));
    var sand: f32 = mix(noise2(uv*131.0),0.5,smoothstep(0.002,0.021,cone));
    var pin: f32 = 1.0-smoothstep(0.009,0.021,length(vec2f(stripe(uv.x,0.221),stripe(z,1.125))));
    var steel: vec3f = alloy(n,rd,0.81);
    var color: vec3f = steel*(0.71+0.49*brushed);
    if (surface == 1 || surface == 11 || surface == 14) {
        var joint: f32 = min(stripe(uv.x,0.71),stripe(z,2.25));
        var seam: f32 = smoothstep(0.001,0.013,joint);
        var aging: f32 = fbm(uv*vec2f(3.0,2.41));
        var concreteColor: vec3f = vec3f(1.41,1.31,1.241)*(0.49+0.77*aging+0.31*sand);
        color = concreteColor*(0.199+0.801*seam);
        if (p.x > 1.61 && surface == 1) {
            color = steel*(0.077+0.133*mix(smoothstep(0.002,0.011,stripe(z,0.03125)),0.67,smoothstep(1.9,6.9,hit.a)));
        }
        if (abs(p.x-0.09) < 0.057 && surface == 1) { color *= mix(0.17+0.56*smoothstep(0.004,0.014,stripe(z,0.03125)),0.42,smoothstep(1.3,5.61,hit.a)); }
        color *= 0.47+0.53*sat(n.y);
    } else if (surface == 15 || surface == 17 || surface == 19) {
        color = vec3f(0.419,0.011,0.019)*(0.41+0.271*sand+0.51*n.y)+0.211*steel;
    } else {
        if (surface == 10 || surface == 26 || surface == 9 || surface == 13) { color *= 0.36; }
        if (stripe(z,4.5) < 0.016) { color *= 0.113; }
        if (surface < 15 && n.y < 0.01) { color *= 0.711+0.19*mix(sq(sin(91.0*p.y)),0.5,smoothstep(0.004,0.034,cone)); }
    }
    var fastener: f32 = length(vec2f(p.y-0.031,stripe(z,1.125)));
    if (surface == 4 && fastener < 0.059) {
        color = vec3f(0.048)*(0.69+2.13*step(0.041,fastener));
    }
    if (surface == 11 || surface == 14) {
        var bandZ: f32 = stripe(z,4.5);
        var side: vec2f = vec2f(p.x+bandZ,p.y);
        var run: f32 = fbm(side*vec2f(19.0,1.79));
        color *= 0.981+0.37*noise2(51.0*side)-0.67*smoothstep(0.411,0.741,run);
        color *= 1.0-0.39*exp(-7.3*abs(p.y+0.847));
    }
    if (surface == 4 || surface == 6 || surface == 7 || surface >= 22) {
        color *= 0.721+0.51*mix(noise2(vec2f(78.3*p.y,2.1*z)),0.5,smoothstep(0.003,0.036,cone));
        color *= 1.0-0.36*exp(-247.0*stripe(z,1.125));
        var lamp: f32 = pow(sat(dot(rd,normalize(vec3f(4.09,-1.44,3.2+0.71*sin(phase()))))),97.0);
        color += vec3f(1.371,1.201,1.01)*lamp*sq(brushed);
    }
    if (surface == 18) {
        color += vec3f(0.631,0.564,0.389)*pow(sat(dot(n,normalize(vec3f(0.69,0.721,0.0)))),27.0);
    }
    color *= mix(vec3f(0.103,0.14,0.246),vec3f(1.0),solar);
    color *= 1.0-0.69*pin;
    if (surface >= 4 && surface <= 14) { color *= 0.56+0.44*smoothstep(-0.79,0.32,p.y); }
    return vec4f(color,hit.a);
}

// Superelliptic cross-sections. The lower chine arrives first, then the cab rises
// into a rounded roof. Matching caps let the last coach clear the same loading gauge.
fn hull(q: vec3f) -> f32 {
    var s: f32 = min(q.z,112.0-q.z);
    var shoulder: f32 = smoothstep(-0.21,6.41,s);
    var radius: f32 = sqrt(max(0.00001,1.0-sq(1.0-sat(s*0.341))));
    var width: f32 = (1.099+0.386*shoulder)*radius;
    var height: f32 = (0.449+1.249*shoulder)*radius;
    var y: f32 = q.y-0.941-1.179*shoulder;
    var x: f32 = abs(q.x)/(width+0.004);
    var h: f32 = abs(y)/(height+0.004);
    var d: f32 = (sqrt(sqrt(pulse(x)+pulse(h)))-1.0)*min(width,height);
    return max(-s,d);
}
fn hullNormal(p: vec3f) -> vec3f {
    var k: vec2f = vec2f(0.0031,0.0);
    return normalize(vec3f(hull(p+k.xyy)-hull(p-k.xyy),hull(p+k.yxy)-hull(p-k.yxy),hull(p+k.yyx)-hull(p-k.yyx)));
}
fn reflected(p: vec3f, rd: vec3f, n: vec3f) -> vec3f {
    var r: vec3f = reflect(rd,n);
    var vault: vec4f = arcade(p,r);
    var hue: f32 = smoothstep(-0.03,0.067,r.y);
    var env: vec3f = mix(mix(vec3f(0.297,0.306,0.361),vec3f(0.131,0.461,0.667),uniforms.brine),air(r),hue);
    env += vec3f(0.86,0.77,0.644)*smoothstep(0.11,0.024+0.21,abs(r.y))*step(0.0,-r.y);
    if (vault.a < 126.0) {
        env = mix(vec3f(1.11,0.94,0.81)*(0.641+0.86*sat(dot(vault.xyz,sunRay()))),env,smoothstep(61.0,126.0,vault.a));
    } else if (abs(r.y) < 0.137) {
        env = mix(env,mesas(r,0.11),0.89);
    }
    return env;
}
fn paint(p: vec3f, q: vec3f, rd: vec3f) -> vec3f {
    var n: vec3f = hullNormal(q);
    var lobe: f32 = stripe(q.z-7.0,14.0);
    var panel: f32 = sin(3.14159265*q.z);
    var kink: f32 = exp(-223.0*sq(lobe-5.67))-exp(-174.0*sq(lobe-6.66));
    var trim: f32 = 0.11*exp(-sq((q.y-0.831)*21.71))-0.061*exp(-sq((q.y-0.974)*13.3));
    var bend: f32 = smoothstep(5.91,6.41,min(q.z,112.0-q.z));
    n = normalize(n+vec3f(0.0,trim+0.0009*panel,0.0021*panel+0.029*kink)*bend);
    var z: f32 = min(q.z,112.0-q.z);
    var u: f32 = abs(q.x);
    var high: f32 = q.y;
    var pitch: f32 = wrap(q.z-7.0,14.0);
    var coupling: f32 = 7.0-abs(pitch);
    var seam: f32 = stripe(pitch,2.0);
    var sill: f32 = 1.71+0.041*sin(0.317*pitch);
    var belt: f32 = min(high-sill,2.857-high);
    var lengthwise: f32 = min(z-6.42,coupling-0.91);
    var mask: f32 = min(belt,lengthwise)-0.061*exp(-7.0*min(abs(belt),abs(lengthwise)));
    var glass: f32 = smoothstep(-0.011,0.021,mask);
    var brow: f32 = z-1.99-0.897*sq(u);
    var pane: f32 = min(min(high-1.681-0.277*u,3.881-high),min(brow,5.97-z));
    glass = max(glass,smoothstep(-0.041,0.019,pane));
    var sun: vec3f = sunRay();
    var light: f32 = awning(p);
    var diffuse: f32 = sat(dot(sun,n));
    var r: vec3f = reflect(rd,n);
    var facing: f32 = sat(-dot(n,rd));
    var edge: f32 = 0.023+0.499*pulse(1.0-facing);
    var coat: f32 = 0.169+0.741*uniforms.polish;
    // Integrate the clearcoat grain when its projected wavelength drops below one pixel.
    var footprint: f32 = length(p-camera())/(max(0.13,facing)*uniforms.resolution.y);
    var flake: f32 = noise2(vec2f(z+q.y,q.y+u*0.43)*117.0);
    var fleck: f32 = 0.5+(flake-0.5)*(1.0-smoothstep(0.0021,0.014,footprint));
    var ruby: vec3f = vec3f(0.874,0.004,0.011)*(0.889+0.199*fleck);
    var tinted: vec3f = vec3f(0.001,0.007,0.016);
    if (glass > 0.01) {
        var frame: f32 = min(abs(seam-0.95),min(abs(mask),abs(pane)));
        tinted += vec3f(0.013,0.019,0.037)*smoothstep(0.0,0.411,high-1.71);
        if (z > 6.19) {
            tinted += vec3f(0.063,0.061,0.051)*exp(-6.61*abs(high-2.133))*sq(sin(3.14159265*z));
            var cabin: f32 = z+0.31*rd.z/max(0.047,rd.x);
            var headrest: f32 = length(vec2f(stripe(cabin,1.0),max(0.0,high-2.073)));
            tinted += vec3f(0.083,0.057,0.037)*(1.0-smoothstep(0.111,0.153,headrest));
            if (frame < 0.054) { tinted *= 0.093; }
        } else {
            if (u > 1.04 && z < 4.96 && abs(high-2.86) < 0.031) { tinted *= 0.13; }
        }
    }
    var shell: vec3f = mix(ruby,tinted,glass);
    var jamb: f32 = min(abs(seam-0.953),abs(lengthwise-0.124));
    var visor: f32 = smoothstep(0.061,0.144,mask);
    var mullion: f32 = (1.0-smoothstep(0.011,0.034,jamb))*visor;
    var enamel: f32 = smoothstep(0.009,0.024,min(abs(mask),abs(pane)));
    var studs: f32 = length(vec2f(stripe(q.z,0.214),high-0.714));
    if (studs < 0.021) { shell *= 0.117; }
    shell *= (0.221+0.779*enamel)*(1.0-0.87*mullion);
    var bevel: f32 = min(abs(high-0.791-0.673*smoothstep(0.011,6.11,z)),abs(high-0.813));
    var access: f32 = min(abs(coupling-1.37),abs(coupling-0.29));
    var service: f32 = min(high-0.81,2.979-high);
    if (access < 0.021 && service > 0.0) { shell *= 0.17; }
    if (access < 0.041 && service > 0.0) { shell *= 1.27; }
    if (bevel < 0.019 || abs(coupling-1.531) < 0.014 || abs(pane) < 0.037 || abs(mask) < 0.047) { shell *= 0.21; }
    if (bevel < 0.043 && bevel > 0.019) { shell *= 1.31; }
    var env: vec3f = reflected(p,rd,n);
    var glint: f32 = sat(dot(sun,r));
    var bounce: vec3f = normalize(vec3f(0.393,0.77,0.538));
    var catchlight: f32 = sat(dot(bounce,r));
    var spark: f32 = pow(glint,751.0);
    var c: vec3f = shell*(0.109+0.039*n.y+0.86*diffuse*(0.13+0.87*light));
    c += env*(edge+0.019+glass*0.089)*coat*(1.0-0.81*mullion)*(0.47+0.53*enamel);
    var pinstripe: f32 = abs(high-0.864-0.023*cos(z*2.4));
    if (z > 3.0 && pinstripe < 0.023) { c += vec3f(0.206,0.167,0.129)*light; }
    if (z < 5.7) {
        var joint: f32 = abs(z-0.64-0.431*high*high+0.53*u);
        if (joint < 0.017) { c *= 0.11; }
        var wipe: f32 = abs(z-2.66-0.07*u-0.19*sq(u));
        if (wipe < 0.043 && glass > 0.5) { c *= 0.14; }
        if (wipe < 0.061 && wipe > 0.043 && glass > 0.5) { c += vec3f(0.081)*light; }
    }
    var shoulder: f32 = sat(dot(normalize(vec3f(-0.57,0.28,-0.84)),r));
    c += vec3f(1.61,0.97,0.71)*(3.71*pow(shoulder,617.0)+0.151*pow(shoulder,57.0));
    c += vec3f(1.0,0.921,0.783)*light*(31.0*spark+0.411*pow(glint,47.0));
    c += vec3f(1.01,1.13,1.27)*pow(catchlight,7311.0)*(2.71+27.0*glass);
    c += vec3f(0.209,0.217,0.273)*pow(catchlight,93.0);
    c *= 0.071+0.929*smoothstep(0.49,1.301,high);
    if (coupling < 0.126 && z > 8.0) {
        c *= 0.031+0.21*sq(sin(coupling*169.0));
    }
    if (z < 3.31) {
        var y: f32 = high-0.736-0.281*z;
        var strip: f32 = length(vec2f(y,max(0.0,abs(z-2.161)-0.441)));
        if (strip < 0.074 && u > 0.814) {
            c *= 0.031;
            var dotDist: f32 = length(vec2f(y,stripe(z-0.017,0.214)));
            c += vec3f(3.61,4.91,6.11)*(1.0-smoothstep(0.019,0.043,dotDist));
        }
        c += vec3f(0.211,0.263,0.41)*exp(-9.61*strip)*step(0.81,u);
    }
    return c;
}
// The coach is a constant fourth-power cross-section. Its derivative along the
// ray has one root. Split there and bisect the decreasing half for the first hit.
fn section(a: vec2f) -> f32 { return pulse(a.x)+pulse(a.y); }
fn carriage(eye: vec3f, rd: vec3f, first: f32, last: f32) -> f32 {
    var p: vec2f = (eye.xy-vec2f(0.0,2.12))/vec2f(1.489,1.702);
    var v: vec2f = rd.xy/vec2f(1.489,1.702);
    var weight: vec2f = sign(v)*pow(abs(v),vec2f(0.33333333333));
    var closest: f32 = -dot(weight,p)/max(0.00000001,dot(weight,v));
    var lo: f32 = first;
    var hi: f32 = clamp(closest,first,last);
    if (section(p+v*hi) > 1.0) { return 200.0; }
    for (var j: i32 = 0; j < 15; j++) {
        var mid: f32 = 0.5*(lo+hi);
        if (section(p+v*mid) > 1.0) { lo = mid; }
        else { hi = mid; }
    }
    return hi;
}
fn express(eye: vec3f, rd: vec3f, other: vec4f) -> vec4f {
    var front: f32 = station();
    if (rd.x <= 0.0 || front > 159.0 || front < -113.0) { return other; }
    var origin: vec3f = vec3f(5.18,0.0,eye.z+front);
    var q: vec3f = eye-origin;
    var bounds: vec4f = box(q,rd,vec3f(0.0,2.171,56.0),vec3f(1.497,1.751,56.0));
    var d: f32 = bounds.a;
    var stop: f32 = min(other.a,160.0);
    var car: vec4f = box(q,rd,vec3f(0.0,0.571,56.0),vec3f(1.209,0.211,54.71));
    stop = min(stop,car.a);
    var beginCabin: f32 = (6.41-q.z)/rd.z;
    var endCabin: f32 = (105.59-q.z)/rd.z;
    for (var i: i32 = 0; i < 52; i++) {
        if (d >= stop) { break; }
        if (d >= beginCabin && d < endCabin) {
            var nearHit: f32 = carriage(q,rd,d,min(endCabin,stop));
            if (nearHit < stop) { return vec4f(paint(eye+rd*nearHit,q+rd*nearHit,rd),nearHit); }
            d = endCabin;
            if (d >= stop) { break; }
        }
        var at: vec3f = q+rd*d;
        if (at.z > 112.0) { break; }
        var stepSize: f32 = hull(at);
        if (stepSize < 0.001+0.00014*d) {
            return vec4f(paint(eye+rd*d,at,rd),d);
        }
        var advance: f32 = max(0.00071,0.69*stepSize);
        if (d < beginCabin) { d = min(beginCabin,d+advance); }
        else { d += advance; }
    }
    if (car.a < other.a && car.a < 159.0) {
        var place: vec3f = q+car.a*rd;
        var skirting: vec3f = vec3f(0.023,0.024,0.036)*(0.371+sq(sin(53.71*place.z)));
        if (stripe(place.z,14.0) < 0.341) { skirting *= 0.19; }
        return vec4f(skirting,car.a);
    }
    return other;
}

fn trace(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var rd: vec3f = viewRay(uv);
    var rib: vec4f = arcade(eye,rd);
    var hit: vec4f = railbed(eye,rd,vec4f(0.0,0.0,0.0,rib.a));
    hit = express(eye,rd,hit);
    if (hit.a >= 180.0) { return panorama(eye,rd); }
    if (hit.a == rib.a) { hit = vec4f(concrete(eye+rd*rib.a,rib.xyz,rd),rib.a); }
    var veil: vec3f = vec3f(0.683,0.777,1.097);
    var extinction: f32 = smoothstep(41.0,155.0,hit.a);
    var col: vec3f = mix(hit.rgb,veil,extinction);
    return vec4f(col,hit.a);
}

fn draw(uv: vec2f) -> vec4f {
    // Rotated pair of subpixel rays to integrate sleepers and the moving arch silhouettes.
    var offset: vec2f = vec2f(0.264,-0.213)/uniforms.resolution;
    var a: vec4f = trace(uv+offset);
    if (a.a > 181.0 && a.g < 0.6) { return a; }
    var b: vec4f = trace(uv-offset);
    return vec4f(0.5*(a.rgb+b.rgb),min(a.a,b.a));
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}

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
    scan: f32,
    ion: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var landTex: texture_2d<f32>;
@group(0) @binding(2) var poseTex: texture_2d<f32>;
@group(0) @binding(3) var skyTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x)) * 1597334677u) ^ (u32(i32(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(mix(hashCell(i), hashCell(i + vec2f(1.0, 0.0)), f.x),
               mix(hashCell(i + vec2f(0.0, 1.0)), hashCell(i + vec2f(1.0)), f.x), f.y);
}

fn fbm4(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.5;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 4; i++) {
        v += a * noise2(p);
        p = vec2f(1.63 * p.x - 1.25 * p.y, 1.25 * p.x + 1.63 * p.y) + vec2f(8.31, 3.17);
        a *= 0.5;
    }
    return v;
}

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn turn(p: vec2f, a: f32) -> vec2f { return p * cos(a) + vec2f(-p.y, p.x) * sin(a); }

fn camera() -> vec3f {
    return vec3f(-0.35 + 2.4 * (uniforms.travel - 0.5), 1.05 + 0.48 * (uniforms.altitude - 0.5), -2.05 + 2.2 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    var yz: vec2f = turn(vec2f(film.y, 1.01), -(0.202 - 0.035 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), 0.14 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn stormDir() -> vec3f { return normalize(vec3f(0.42, 0.38, 0.82)); }

fn stormSurges(t: f32) -> vec2f {
    var s1: f32 = pow(sat(0.46 + 0.54 * sin(t - 0.45) + 0.24 * sin(3.0 * t + 0.55)), 2.8);
    var s2: f32 = pow(sat(0.42 + 0.58 * cos(2.0 * t + 1.05)), 3.6);
    return vec2f(s1, s2);
}

fn landAt(p: vec2f) -> vec4f {
    var px: vec2f = clamp(p / 0.125 + vec2f(255.5, 47.5), vec2f(0.0), vec2f(510.999, 510.999));
    var i: vec2i = vec2i(floor(px));
    var f: vec2f = fract(px);
    return mix(mix(textureLoad(landTex, i, 0), textureLoad(landTex, i + vec2i(1, 0), 0), f.x),
               mix(textureLoad(landTex, i + vec2i(0, 1), 0), textureLoad(landTex, i + vec2i(1, 1), 0), f.x), f.y);
}

fn sampleSkyDome(ray: vec3f) -> vec4f {
    var az: f32 = atan2(ray.x, max(0.01, ray.z));
    var el: f32 = asin(clamp(ray.y, -0.99, 0.99));
    var uv: vec2f = vec2f(az / 3.14159265 + 0.5, (el + 0.06) / 1.18);
    var px: vec2f = clamp(uv * vec2f(512.0, 256.0) - vec2f(0.5), vec2f(0.0), vec2f(510.999, 254.999));
    var i: vec2i = vec2i(floor(px));
    var f: vec2f = fract(px);
    return mix(mix(textureLoad(skyTex, i, 0), textureLoad(skyTex, i + vec2i(1, 0), 0), f.x),
               mix(textureLoad(skyTex, i + vec2i(0, 1), 0), textureLoad(skyTex, i + vec2i(1, 1), 0), f.x), f.y);
}

fn boltProfile(s: f32, seed: f32, t: f32) -> f32 {
    var p1: f32 = noise2(vec2f(s * 7.5 + seed, 1.3 + 0.22 * sin(t))) - 0.5;
    var p2: f32 = noise2(vec2f(s * 21.0 + seed * 2.1, 4.7 + 0.35 * cos(t))) - 0.5;
    var p3: f32 = noise2(vec2f(s * 54.0 + seed * 3.7, 9.2 + 0.25 * sin(2.0 * t))) - 0.5;
    return p1 * 0.14 + p2 * 0.048 + p3 * 0.015;
}

fn boltSegment(slope: vec2f, a: vec2f, b: vec2f, seed: f32, width: f32, t: f32) -> f32 {
    var ab: vec2f = b - a;
    var len2: f32 = max(0.0001, dot(ab, ab));
    var u: f32 = dot(slope - a, ab) / len2;
    if (u < -0.04 || u > 1.04) { return 0.0; }
    var uc: f32 = sat(u);
    var perp: vec2f = normalize(vec2f(-ab.y, ab.x));
    var jag: f32 = boltProfile(uc, seed, t) * smoothstep(0.0, 0.08, uc) * (1.0 - 0.32 * uc);
    var pt: vec2f = mix(a, b, uc) + perp * jag;
    var dist: f32 = length(slope - pt);
    var endFade: f32 = smoothstep(-0.04, 0.03, u) * (1.0 - smoothstep(0.94, 1.04, u));
    var core: f32 = exp(-dist / max(0.0007, width));
    var halo: f32 = 0.28 * exp(-dist / max(0.004, width * 8.0));
    return (core + halo) * endFade;
}

fn evalLightning(ray: vec3f, t: f32) -> vec3f {
    if (ray.z <= 0.15 || ray.y < -0.02) { return vec3f(0.0); }
    var slope: vec2f = ray.xy / max(0.24, ray.z + 0.14);
    var surges: vec2f = stormSurges(t);
    var amp1: f32 = (0.20 + 0.80 * uniforms.ion) * (0.34 + 1.75 * surges.x);
    var amp2: f32 = (0.16 + 0.84 * uniforms.ion) * (0.20 + 1.25 * surges.y);

    var mainBolt: f32 = boltSegment(slope, vec2f(0.45, 0.59), vec2f(0.56, 0.04), 3.1, 0.0028, t);
    var forkL: f32 = boltSegment(slope, vec2f(0.43, 0.44), vec2f(0.04, 0.26), 11.4, 0.0018, t) * 0.78;
    var forkL2: f32 = boltSegment(slope, vec2f(0.24, 0.35), vec2f(0.12, 0.17), 53.1, 0.0013, t) * 0.48;
    var forkR: f32 = boltSegment(slope, vec2f(0.49, 0.49), vec2f(0.86, 0.29), 19.7, 0.0016, t) * 0.65;
    var forkLow: f32 = boltSegment(slope, vec2f(0.51, 0.30), vec2f(0.34, 0.13), 27.3, 0.0014, t) * 0.56;
    var b1: f32 = (mainBolt + forkL + forkL2 + forkR + forkLow) * amp1;

    var distBolt: f32 = boltSegment(slope, vec2f(-0.08, 0.21), vec2f(-0.12, 0.02), 41.2, 0.0017, t);
    var b2: f32 = distBolt * amp2 * 0.78;

    var coreCol: vec3f = vec3f(2.8, 4.0, 2.9);
    var plasmaCol: vec3f = vec3f(0.50, 1.32, 0.62);
    var total: f32 = b1 + b2;
    return plasmaCol * total + coreCol * pow(sat(total * 0.65), 2.2) * 1.65;
}

fn evalSkyAndRidges(eye: vec3f, ray: vec3f, t: f32, includeLightning: bool) -> vec3f {
    var dome: vec4f = sampleSkyDome(ray);
    var col: vec3f = dome.rgb;
    if (includeLightning) {
        col += evalLightning(ray, t);
    }
    var slope: vec2f = ray.xy / max(0.18, ray.z);
    var surges: vec2f = stormSurges(t);
    var flash: f32 = (0.30 + 0.70 * uniforms.ion) * (0.42 + 1.35 * surges.x + 0.48 * surges.y);
    var hazeCol: vec3f = vec3f(0.165, 0.210, 0.165) * (0.72 + 0.42 * flash);

    for (var i: i32 = 0; i < 3; i++) {
        var fi: f32 = f32(i);
        var zLayer: f32 = 150.0 - fi * 38.0;
        var wx: f32 = eye.x + slope.x * (zLayer - eye.z);
        var ridge: f32 = (0.042 + 0.112 * fbm4(vec2f(wx * 0.032, 13.7 + fi * 19.3)) - 0.017 * fi);
        var top: f32 = ridge - slope.y;
        if (top > -0.002) {
            var mask: f32 = smoothstep(-0.0015, 0.002, top);
            var crest: f32 = exp(-max(0.0, top) * 38.0);
            var hillDark: vec3f = vec3f(0.015, 0.030, 0.021) * (1.0 - 0.12 * fi);
            var hill: vec3f = mix(hillDark, hazeCol, 0.66 - 0.18 * fi);
            hill += vec3f(0.32, 0.56, 0.30) * crest * (0.20 + 0.42 * flash);
            col = mix(col, hill, mask);
        }
    }
    return col;
}

struct Hit {
    t: f32,
    n: vec3f,
    kind: i32,
    tag: vec3f,
    lp: vec3f,
}

struct BoxRes {
    nearT: f32,
    farT: f32,
    n: vec3f,
}

fn intersectBox(ro: vec3f, rd: vec3f, halfExt: vec3f) -> BoxRes {
    var inv: vec3f = vec3f(1.0) / (rd + vec3f(1e-8));
    var t0: vec3f = (-halfExt - ro) * inv;
    var t1: vec3f = (halfExt - ro) * inv;
    var tMin: vec3f = min(t0, t1);
    var tMax: vec3f = max(t0, t1);
    var nearT: f32 = max(tMin.x, max(tMin.y, tMin.z));
    var farT: f32 = min(tMax.x, min(tMax.y, tMax.z));
    var outN: vec3f = vec3f(0.0, 1.0, 0.0);
    if (nearT == tMin.x) { outN = vec3f(-sign(rd.x), 0.0, 0.0); }
    else if (nearT == tMin.y) { outN = vec3f(0.0, -sign(rd.y), 0.0); }
    else { outN = vec3f(0.0, 0.0, -sign(rd.z)); }
    return BoxRes(nearT, farT, outN);
}

struct CapRes {
    t: f32,
    n: vec3f,
}

fn intersectCapsule(ro: vec3f, rd: vec3f, pa: vec3f, pb: vec3f, ra: f32) -> CapRes {
    var ba: vec3f = pb - pa;
    var oa: vec3f = ro - pa;
    var baba: f32 = dot(ba, ba);
    var bard: f32 = dot(ba, rd);
    var baoa: f32 = dot(ba, oa);
    var rdoa: f32 = dot(rd, oa);
    var oaoa: f32 = dot(oa, oa);
    var a: f32 = baba - bard * bard;
    var b: f32 = baba * rdoa - baoa * bard;
    var c: f32 = baba * oaoa - baoa * baoa - ra * ra * baba;
    var h: f32 = b * b - a * c;
    if (h >= 0.0) {
        var t: f32 = (-b - sqrt(h)) / max(1e-6, a);
        var y: f32 = baoa + t * bard;
        if (y > 0.0 && y < baba && t > 0.05) {
            var p: vec3f = ro + rd * t;
            var n: vec3f = normalize((p - pa - ba * (y / baba)) / ra);
            return CapRes(t, n);
        }
    }
    return CapRes(-1.0, vec3f(0.0, 1.0, 0.0));
}

fn evalBowlMask(lpXY: vec2f, R: f32, d: i32, shell: i32) -> i32 {
    var r: f32 = length(lpXY);
    var rn: f32 = r / R;
    if (rn > 1.0) { return 0; }
    if (rn < 0.17) { return 1; }

    var ang: f32 = atan2(lpXY.y, lpXY.x);
    var uAng: f32 = fract(ang / 6.28318530718);

    var ribArc: f32 = abs(fract(uAng * 24.0) - 0.5) * 6.28318530718 * rn;
    var mainArc: f32 = abs(fract(uAng * 4.0) - 0.5) * 6.28318530718 * rn;
    var ribW: f32 = select(0.023 + 0.008 * rn, 0.019 + 0.007 * rn, shell == 0);
    var isRib: bool = (ribArc < ribW) || (mainArc < 0.038 + 0.008 * rn);

    var ringCell: f32 = abs(fract(rn * 6.0 + 0.08) - 0.5);
    var isRing: bool = (ringCell < 0.050) || (rn > 0.962);

    var isTruss: bool = false;
    if (shell == 1 && rn > 0.20 && rn < 0.96) {
        var d1: f32 = abs(fract(uAng * 24.0 + rn * 5.0) - 0.5) * rn;
        var d2: f32 = abs(fract(uAng * 24.0 - rn * 5.0) - 0.5) * rn;
        isTruss = (min(d1, d2) < 0.020);
    }

    if (isRib || isRing || isTruss) { return 1; }

    if (shell == 0) {
        var sectorId: f32 = floor(uAng * 24.0);
        var ringId: f32 = floor(rn * 6.0);
        var pSeed: f32 = hashCell(vec2f(sectorId + f32(d) * 37.0, ringId + f32(d) * 19.0));
        var tear: f32 = fbm4(lpXY * (2.4 / R) + vec2f(f32(d) * 7.3, 3.1));
        var survive: f32 = pSeed + 0.44 * (tear - 0.5);
        if (survive > 0.67 || (rn < 0.30 && survive > 0.50)) {
            return 2;
        }
        if ((d == 0 || d == 3) && rn > 0.85 && lpXY.y < -0.22 * R && tear > 0.50) {
            return 6;
        }
    }
    return 0;
}

fn intersectDish(eye: vec3f, ray: vec3f, d: i32, t: f32, isRefl: bool, bestIn: Hit) -> Hit {
    var best: Hit = bestIn;
    var row0: vec4f = textureLoad(poseTex, vec2i(0, d * 4 + 0), 0);
    var row1: vec4f = textureLoad(poseTex, vec2i(0, d * 4 + 1), 0);
    var row2: vec4f = textureLoad(poseTex, vec2i(0, d * 4 + 2), 0);
    var row3: vec4f = textureLoad(poseTex, vec2i(0, d * 4 + 3), 0);

    var boundC: vec3f = row3.xyz;
    var boundR: f32 = row3.w;
    var oc: vec3f = eye - boundC;
    var bb: f32 = dot(oc, ray);
    var cc: f32 = dot(oc, oc) - boundR * boundR;
    if (bb > 0.0 && cc > 0.0) { return best; }
    var disc: f32 = bb * bb - cc;
    if (disc < 0.0) { return best; }
    var tNearSphere: f32 = -bb - sqrt(disc);
    if (tNearSphere > best.t) { return best; }

    var hub: vec3f = row0.xyz;
    var R: f32 = row0.w;
    var axis: vec3f = row1.xyz;
    var focal: f32 = row1.w;
    var right: vec3f = row2.xyz;
    var groundY: f32 = row2.w;
    var dishUp: vec3f = cross(axis, right);
    var pivot: vec3f = hub - axis * (0.14 * R);

    var rel: vec3f = eye - hub;
    var lo: vec3f = vec3f(dot(rel, right), dot(rel, dishUp), dot(rel, axis));
    var ld: vec3f = vec3f(dot(ray, right), dot(ray, dishUp), dot(ray, axis));
    var k: f32 = 1.0 / (4.0 * focal);

    var maxShell: i32 = select(2, 1, isRefl);
    for (var shell: i32 = 0; shell < 2; shell++) {
        if (shell >= maxShell) { break; }
        var zOff: f32 = select(-0.088 * R, 0.0, shell == 0);
        var A: f32 = k * (ld.x * ld.x + ld.y * ld.y);
        var B: f32 = 2.0 * k * (lo.x * ld.x + lo.y * ld.y) - ld.z;
        var C: f32 = k * (lo.x * lo.x + lo.y * lo.y) - lo.z + zOff;

        var r0: f32 = -1.0;
        var r1: f32 = -1.0;
        if (A < 1e-6) {
            if (abs(B) > 1e-6) { r0 = -C / B; }
        } else {
            var det: f32 = B * B - 4.0 * A * C;
            if (det >= 0.0) {
                var sqDet: f32 = sqrt(det);
                r0 = (-B - sqDet) / (2.0 * A);
                r1 = (-B + sqDet) / (2.0 * A);
            }
        }

        for (var ri: i32 = 0; ri < 2; ri++) {
            var rt: f32 = select(r1, r0, ri == 0);
            if (rt <= 0.08 || rt >= best.t) { continue; }
            var lp: vec3f = lo + ld * rt;
            var hitKind: i32 = evalBowlMask(lp.xy, R, d, shell);
            if (hitKind > 0) {
                var ln: vec3f = normalize(vec3f(2.0 * k * lp.x, 2.0 * k * lp.y, -1.0));
                if (dot(ln, ld) > 0.0) { ln = -ln; }
                var wn: vec3f = normalize(right * ln.x + dishUp * ln.y + axis * ln.z);
                best.t = rt;
                best.n = wn;
                best.kind = hitKind;
                best.tag = vec3f(lp.x / R, lp.y / R, f32(d) + f32(shell) * 0.5);
                best.lp = lp;
            }
        }
    }

    var rimA: f32 = dot(ld.xy, ld.xy);
    if (rimA > 1e-6) {
        var rimB: f32 = 2.0 * dot(lo.xy, ld.xy);
        var rimC: f32 = dot(lo.xy, lo.xy) - R * R;
        var rimD: f32 = rimB * rimB - 4.0 * rimA * rimC;
        if (rimD >= 0.0) {
            var sqD: f32 = sqrt(rimD);
            var zRimTop: f32 = k * R * R + 0.016 * R;
            var zRimBot: f32 = k * R * R - 0.036 * R;
            for (var ri: i32 = 0; ri < 2; ri++) {
                var rt: f32 = select((-rimB + sqD) / (2.0 * rimA), (-rimB - sqD) / (2.0 * rimA), ri == 0);
                if (rt > 0.08 && rt < best.t) {
                    var lp: vec3f = lo + ld * rt;
                    if (lp.z >= zRimBot && lp.z <= zRimTop) {
                        var ln: vec3f = normalize(vec3f(lp.x, lp.y, 0.0));
                        if (dot(ln, ld) > 0.0) { ln = -ln; }
                        best.t = rt;
                        best.n = normalize(right * ln.x + dishUp * ln.y + axis * ln.z);
                        best.kind = 1;
                        best.tag = vec3f(lp.x / R, lp.z / R, f32(d));
                        best.lp = lp;
                    }
                }
            }
        }
    }

    var feedTip: vec3f = vec3f(0.0, 0.0, focal);
    if (!isRefl || d == 0 || d == 3) {
        var strutR: f32 = 0.019 * R;
        var anchorR: f32 = 0.68 * R;
        var anchorZ: f32 = k * anchorR * anchorR;
        for (var m: i32 = 0; m < 4; m++) {
            var ma: f32 = 0.785398 + f32(m) * 1.5707963;
            var pa: vec3f = vec3f(cos(ma) * anchorR, sin(ma) * anchorR, anchorZ);
            var cap: CapRes = intersectCapsule(lo, ld, pa, feedTip, strutR);
            if (cap.t > 0.08 && cap.t < best.t) {
                best.t = cap.t;
                best.n = normalize(right * cap.n.x + dishUp * cap.n.y + axis * cap.n.z);
                best.kind = 1;
                best.tag = vec3f(f32(m) * 0.25, cap.t * 0.1, f32(d));
                best.lp = lo + ld * cap.t;
            }
        }
    }

    var canRes: CapRes = intersectCapsule(lo, ld, vec3f(0.0, 0.0, focal - 0.075 * R), vec3f(0.0, 0.0, focal + 0.065 * R), 0.052 * R);
    if (canRes.t > 0.08 && canRes.t < best.t) {
        best.t = canRes.t;
        best.n = normalize(right * canRes.n.x + dishUp * canRes.n.y + axis * canRes.n.z);
        best.kind = 1;
        best.tag = vec3f(0.5, 0.5, f32(d));
        best.lp = lo + ld * canRes.t;
    }

    var spireRes: CapRes = intersectCapsule(lo, ld, vec3f(0.0, 0.0, focal + 0.060 * R), vec3f(0.0, 0.0, focal + 0.135 * R), 0.013 * R);
    if (spireRes.t > 0.08 && spireRes.t < best.t) {
        best.t = spireRes.t;
        best.n = normalize(right * spireRes.n.x + dishUp * spireRes.n.y + axis * spireRes.n.z);
        best.kind = 1;
        best.tag = vec3f(0.5, 0.8, f32(d));
        best.lp = lo + ld * spireRes.t;
    }

    var bcLocal: vec3f = vec3f(0.0, 0.0, focal + 0.145 * R);
    var bcRad: f32 = 0.028 * R;
    var boc: vec3f = lo - bcLocal;
    var bcb: f32 = dot(boc, ld);
    var bcc: f32 = dot(boc, boc) - bcRad * bcRad;
    var bcd: f32 = bcb * bcb - bcc;
    if (bcd >= 0.0) {
        var bt: f32 = -bcb - sqrt(bcd);
        if (bt > 0.08 && bt < best.t) {
            var bn: vec3f = normalize(lo + ld * bt - bcLocal);
            best.t = bt;
            best.n = normalize(right * bn.x + dishUp * bn.y + axis * bn.z);
            best.kind = 4;
            best.tag = vec3f(0.0, 0.0, f32(d));
            best.lp = lo + ld * bt;
        }
    }

    var plinthTopY: f32 = pivot.y - 0.42 * R;
    var baseBoxH: f32 = max(1.15, (plinthTopY - groundY) * 0.54);
    var plinthC: vec3f = vec3f(pivot.x, groundY + baseBoxH * 0.5 - 0.85, pivot.z);
    var plinthExt: vec3f = vec3f(0.36 * R, baseBoxH * 0.5 + 0.85, 0.36 * R);
    var boxHit: BoxRes = intersectBox(eye - plinthC, ray, plinthExt);
    if (boxHit.nearT > 0.08 && boxHit.nearT < boxHit.farT && boxHit.nearT < best.t) {
        var hp: vec3f = eye + ray * boxHit.nearT;
        best.t = boxHit.nearT;
        best.n = boxHit.n;
        best.kind = 3;
        best.tag = vec3f((hp.x - plinthC.x + hp.z - plinthC.z) / R, (hp.y - groundY) / max(0.5, baseBoxH), f32(d));
        best.lp = hp - vec3f(pivot.x, groundY, pivot.z);
    }

    var capC: vec3f = vec3f(pivot.x, groundY + baseBoxH + 0.048 * R, pivot.z);
    var capExt: vec3f = vec3f(0.40 * R, 0.048 * R, 0.40 * R);
    var capHit: BoxRes = intersectBox(eye - capC, ray, capExt);
    if (capHit.nearT > 0.08 && capHit.nearT < capHit.farT && capHit.nearT < best.t) {
        var hp: vec3f = eye + ray * capHit.nearT;
        best.t = capHit.nearT;
        best.n = capHit.n;
        best.kind = 3;
        best.tag = vec3f((hp.x - capC.x) / R, 1.0, f32(d));
        best.lp = hp - vec3f(pivot.x, groundY, pivot.z);
    }

    var turA: vec3f = vec3f(pivot.x, groundY + baseBoxH + 0.08 * R, pivot.z);
    var turB: vec3f = vec3f(pivot.x, pivot.y - 0.14 * R, pivot.z);
    var turRes: CapRes = intersectCapsule(eye, ray, turA, turB, 0.21 * R);
    if (turRes.t > 0.08 && turRes.t < best.t) {
        var hp: vec3f = eye + ray * turRes.t;
        best.t = turRes.t;
        best.n = turRes.n;
        best.kind = 1;
        best.tag = vec3f(turRes.n.x, (hp.y - groundY) / max(1.0, plinthTopY - groundY), f32(d));
        best.lp = hp - vec3f(pivot.x, groundY, pivot.z);
    }

    var yokeC: vec3f = pivot - axis * (0.04 * R);
    var yokeExt: vec3f = vec3f(0.14 * R, 0.15 * R, 0.15 * R);
    var yokeHit: BoxRes = intersectBox(eye - yokeC, ray, yokeExt);
    if (yokeHit.nearT > 0.08 && yokeHit.nearT < yokeHit.farT && yokeHit.nearT < best.t) {
        best.t = yokeHit.nearT;
        best.n = yokeHit.n;
        best.kind = 1;
        best.tag = vec3f(0.2, 0.7, f32(d));
        best.lp = lo + ld * yokeHit.nearT;
    }

    if (!isRefl && (d == 0 || d == 3)) {
        var railY: f32 = groundY + baseBoxH + 0.096 * R;
        var railH: f32 = 0.22 * R;
        var railExt: vec3f = vec3f(0.395 * R, railH * 0.5, 0.395 * R);
        var rHit: BoxRes = intersectBox(eye - vec3f(pivot.x, railY + railH * 0.5, pivot.z), ray, railExt);
        if (rHit.nearT > 0.08 && rHit.nearT < rHit.farT && rHit.nearT < best.t) {
            var hp: vec3f = eye + ray * rHit.nearT;
            var ry: f32 = (hp.y - railY) / railH;
            var perim: f32 = select(hp.x - pivot.x, hp.z - pivot.z, abs(rHit.n.x) > 0.5);
            var topBar: bool = (ry > 0.86) || (abs(ry - 0.46) < 0.075);
            var post: bool = abs(fract(perim * 1.55) - 0.5) < 0.08;
            if ((abs(rHit.n.y) < 0.5) && (topBar || post)) {
                best.t = rHit.nearT;
                best.n = rHit.n;
                best.kind = 1;
                best.tag = vec3f(perim, ry, f32(d));
                best.lp = hp - vec3f(pivot.x, groundY, pivot.z);
            }
        }

        if (d == 0) {
            var ladC: vec3f = vec3f(pivot.x + 0.39 * R, groundY + baseBoxH * 0.55, pivot.z - 0.14 * R);
            var ladExt: vec3f = vec3f(0.03 * R, baseBoxH * 0.58, 0.085 * R);
            var lHit: BoxRes = intersectBox(eye - ladC, ray, ladExt);
            if (lHit.nearT > 0.08 && lHit.nearT < lHit.farT && lHit.nearT < best.t) {
                var hp: vec3f = eye + ray * lHit.nearT;
                var lz: f32 = abs(hp.z - ladC.z) / ladExt.z;
                var sideRail: bool = (lz > 0.72);
                var rung: bool = abs(fract(hp.y * 3.2) - 0.5) < 0.14;
                if (sideRail || rung) {
                    best.t = lHit.nearT;
                    best.n = lHit.n;
                    best.kind = 1;
                    best.tag = vec3f(lz, hp.y * 0.3, 0.0);
                    best.lp = hp - vec3f(pivot.x, groundY, pivot.z);
                }
            }
        }

        var planeZ: f32 = pivot.z - 0.08 * R;
        if (abs(ray.z) > 0.05) {
            var ct: f32 = (planeZ - eye.z) / ray.z;
            if (ct > 0.08 && ct < best.t) {
                var cp: vec3f = eye + ray * ct;
                var u: f32 = (cp.x - pivot.x) / R;
                var v: f32 = (cp.y - pivot.y) / R;
                if (u > -0.82 && u < 0.98 && v > -0.92 && v < 0.35) {
                    var minDist: f32 = 10.0;
                    var cableKind: i32 = 5;
                    var rimLow: vec3f = hub + dishUp * (-0.92 * R) + axis * (k * 0.85 * R * R);
                    var rimMidR: vec3f = hub + right * (0.68 * R) + dishUp * (-0.65 * R) + axis * (k * 0.88 * R * R);
                    var rimMidL: vec3f = hub + right * (-0.62 * R) + dishUp * (-0.68 * R) + axis * (k * 0.85 * R * R);
                    var pTur: vec2f = vec2f(0.0, -0.34);
                    var pLow: vec2f = vec2f((rimLow.x - pivot.x) / R, (rimLow.y - pivot.y) / R);
                    var pMidR: vec2f = vec2f((rimMidR.x - pivot.x) / R, (rimMidR.y - pivot.y) / R);
                    var pMidL: vec2f = vec2f((rimMidL.x - pivot.x) / R, (rimMidL.y - pivot.y) / R);

                    for (var cIdx: i32 = 0; cIdx < 3; cIdx++) {
                        var aPt: vec2f = select(select(pTur, pLow, cIdx == 1), pMidL, cIdx == 0);
                        var bPt: vec2f = select(pMidR, pTur, cIdx == 0);
                        var xMin: f32 = min(aPt.x, bPt.x);
                        var xMax: f32 = max(aPt.x, bPt.x);
                        if (u >= xMin && u <= xMax && (xMax - xMin) > 0.06) {
                            var s: f32 = (u - aPt.x) / (bPt.x - aPt.x);
                            var fc: f32 = f32(cIdx);
                            var sway: f32 = 0.038 * sin(t + fc * 1.9 + f32(d)) + 0.018 * cos(2.0 * t - fc * 2.1);
                            var sag: f32 = (0.18 + 0.09 * fc + sway) * 4.0 * s * (1.0 - s);
                            var cy: f32 = mix(aPt.y, bPt.y, s) - sag;
                            var dCab: f32 = abs(v - cy);
                            if (dCab < minDist) { minDist = dCab; cableKind = 5; }
                        }
                    }

                    var xL: f32 = min(pMidL.x, pLow.x);
                    var xR: f32 = max(pMidR.x, pLow.x);
                    if (u > xL && u < xR) {
                        var mCell: f32 = fract(u * 16.0 + f32(d) * 3.1);
                        var mId: f32 = hashCell(vec2f(floor(u * 16.0), f32(d) * 17.0));
                        if (mId > 0.46) {
                            var fracU: f32 = sat((u - xL) / max(0.1, xR - xL));
                            var rimY: f32 = mix(mix(pMidL.y, pLow.y, sat(fracU * 2.0)), pMidR.y, sat(fracU * 2.0 - 1.0));
                            var mLen: f32 = 0.14 + 0.24 * sq(mId);
                            var swayX: f32 = 0.09 * sin(t * 2.0 + mId * 19.0) * sat((rimY - v) / max(0.05, mLen));
                            var dx: f32 = abs(mCell - 0.5 - swayX);
                            if (v < rimY && v > rimY - mLen && dx < 0.11 * (1.0 - 0.65 * (rimY - v) / mLen)) {
                                minDist = 0.0;
                                cableKind = 6;
                            }
                        }
                    }

                    var thick: f32 = select(0.010, 0.008, d == 0);
                    if (minDist < thick) {
                        best.t = ct;
                        best.n = normalize(vec3f(0.0, 0.25, -1.0));
                        best.kind = cableKind;
                        best.tag = vec3f(u, v, f32(d));
                        best.lp = cp - pivot;
                    }
                }
            }
        }
    }

    return best;
}

fn traceDishes(eye: vec3f, ray: vec3f, tMax: f32, t: f32, isRefl: bool) -> Hit {
    var best: Hit = Hit(tMax, vec3f(0.0, 1.0, 0.0), 0, vec3f(0.0), vec3f(0.0));
    for (var d: i32 = 0; d < 6; d++) {
        best = intersectDish(eye, ray, d, t, isRefl, best);
    }
    return best;
}

fn traceTerrain(eye: vec3f, ray: vec3f, tMax: f32) -> f32 {
    var limit: f32 = min(tMax, 68.0);
    var d: f32 = 0.28;
    var last: f32 = 0.0;
    for (var k: i32 = 0; k < 56; k++) {
        d = min(d, limit);
        var p: vec3f = eye + ray * d;
        var h: f32 = p.y - landAt(p.xz).r;
        if (h < 0.0) {
            for (var i: i32 = 0; i < 6; i++) {
                var mid: f32 = 0.5 * (last + d);
                var pm: vec3f = eye + ray * mid;
                if (pm.y > landAt(pm.xz).r) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit) { break; }
        last = d;
        d += max(0.08 + d * 0.052, h * 0.60);
    }
    return tMax;
}

fn shadeDishHit(p: vec3f, ray: vec3f, h: Hit, t: f32) -> vec3f {
    var surges: vec2f = stormSurges(t);
    var flash: f32 = (0.30 + 0.70 * uniforms.ion) * (0.42 + 1.35 * surges.x + 0.48 * surges.y);
    var lDir: vec3f = stormDir();
    var stormLight: vec3f = vec3f(0.74, 1.00, 0.68) * (0.64 + 1.12 * flash);
    var ambSky: vec3f = vec3f(0.24, 0.285, 0.24) * (0.86 + 0.38 * flash);

    if (h.kind == 4) {
        var pulse: f32 = 0.72 + 0.28 * sin(2.0 * t + h.tag.z * 1.9);
        var centerGlow: f32 = 0.55 + 0.45 * sat(abs(dot(h.n, ray)));
        return vec3f(18.0, 0.45, 0.16) * pulse * centerGlow;
    }

    var nDotL: f32 = sat(dot(h.n, lDir));
    var backRim: f32 = sat(dot(-h.n, lDir)) * 0.30;
    var fres: f32 = sq(sq(1.0 - sat(abs(dot(h.n, ray)))));
    var refl: vec3f = reflect(ray, h.n);
    var spec: f32 = pow(sat(dot(refl, lDir)), 40.0);

    var sp: vec3f = h.lp;
    var micro: f32 = fbm4(sp.xy * 4.2 + sp.zy * 3.4);
    var rust: f32 = smoothstep(0.36, 0.74, fbm4(sp.xz * 2.5 + vec2f(sp.y * 3.0, h.tag.z * 5.0)));
    var wet: f32 = 0.35 + 0.65 * noise2(sp.xy * 20.0 + sp.z * 8.0);

    var col: vec3f = vec3f(0.0);
    if (h.kind == 1 || h.kind == 5) {
        var darkSteel: vec3f = vec3f(0.068, 0.078, 0.072);
        var rustIron: vec3f = vec3f(0.245, 0.115, 0.048);
        var base: vec3f = mix(darkSteel, rustIron, 0.56 * rust) * (0.48 + 0.78 * micro);
        var skyHemi: f32 = 0.44 + 0.42 * sat(h.n.y) + 0.24 * sat(-h.n.z);
        col = base * (ambSky * skyHemi + stormLight * (0.12 + 0.86 * nDotL + backRim));
        col += stormLight * (0.28 * fres + 0.88 * spec * wet) * (0.35 + 0.65 * micro);
    } else if (h.kind == 2) {
        var galv: vec3f = vec3f(0.185, 0.205, 0.182);
        var rustPatch: vec3f = vec3f(0.255, 0.118, 0.048);
        var corrug: f32 = 0.80 + 0.20 * sin(h.tag.x * 115.0 + h.tag.y * 115.0);
        var base: vec3f = mix(galv, rustPatch, 0.64 * rust) * corrug * (0.50 + 0.78 * micro);
        var mossEdge: f32 = smoothstep(0.54, 0.82, fbm4(sp.xy * 4.5 + vec2f(3.2))) * sat(-h.tag.y + 0.32);
        base = mix(base, vec3f(0.095, 0.128, 0.042), 0.58 * mossEdge);
        var skyHemi: f32 = 0.46 + 0.42 * sat(h.n.y) + 0.24 * sat(-h.n.z);
        col = base * (ambSky * skyHemi + stormLight * (0.14 + 0.88 * nDotL));
        col += stormLight * (0.22 * fres + 0.56 * spec * wet);
    } else if (h.kind == 3) {
        var bands: f32 = 0.76 + 0.24 * smoothstep(0.04, 0.13, abs(fract(sp.y * 1.45) - 0.5));
        var streak: f32 = smoothstep(0.40, 0.78, fbm4(vec2f(h.tag.x * 10.0, sp.y * 0.75)));
        var concrete: vec3f = vec3f(0.325, 0.338, 0.308) * bands * (0.54 + 0.72 * micro);
        concrete = mix(concrete, vec3f(0.245, 0.105, 0.042), 0.52 * streak * smoothstep(0.28, 1.0, h.tag.y));
        var baseMoss: f32 = (1.0 - smoothstep(0.05, 0.62, h.tag.y)) * smoothstep(0.26, 0.72, micro);
        var topMoss: f32 = smoothstep(0.55, 0.92, h.n.y) * smoothstep(0.22, 0.68, micro);
        var mossCol: vec3f = vec3f(0.115, 0.148, 0.046) * (0.62 + 0.72 * micro);
        var base: vec3f = mix(concrete, mossCol, sat(baseMoss * 0.84 + topMoss * 0.90));
        var groundAO: f32 = 0.38 + 0.62 * smoothstep(0.0, 0.50, h.tag.y);
        var frontFill: f32 = 0.56 * sat(-h.n.z) + 0.24 * sat(h.n.x);
        col = base * groundAO * (ambSky * (0.68 + 0.44 * sat(h.n.y) + frontFill) + stormLight * (0.12 + 0.84 * nDotL));
        col += stormLight * 0.11 * fres * wet;
    } else {
        var moss: vec3f = mix(vec3f(0.068, 0.095, 0.028), vec3f(0.195, 0.228, 0.068), micro);
        col = moss * (ambSky * 0.95 + stormLight * (0.24 + 0.74 * nDotL + 0.32 * fres));
    }

    var di: i32 = i32(floor(h.tag.z + 0.01));
    var r0: vec4f = textureLoad(poseTex, vec2i(0, di * 4 + 0), 0);
    var r1: vec4f = textureLoad(poseTex, vec2i(0, di * 4 + 1), 0);
    var beaconPos: vec3f = r0.xyz + r1.xyz * (r1.w + 0.145 * r0.w);
    var bDist: f32 = length(p - beaconPos);
    var pulse: f32 = 0.72 + 0.28 * sin(2.0 * t + f32(di) * 1.9);
    col += vec3f(0.45, 0.022, 0.008) * pulse * exp(-2.4 * bDist) * (0.25 + 0.75 * sat(dot(h.n, normalize(beaconPos - p))));

    return col;
}

fn shadeGround(p: vec3f, ray: vec3f, t: f32) -> vec3f {
    var e: f32 = 0.13;
    var c: vec4f = landAt(p.xz);
    var hx: f32 = landAt(p.xz + vec2f(e, 0.0)).r - landAt(p.xz - vec2f(e, 0.0)).r;
    var hz: f32 = landAt(p.xz + vec2f(0.0, e)).r - landAt(p.xz - vec2f(0.0, e)).r;
    var n: vec3f = normalize(vec3f(-hx, 2.0 * e, -hz));

    var broad: f32 = fbm4(p.xz * 0.65 + vec2f(5.1, -2.3));
    var detail: f32 = fbm4(p.xz * 5.2 + vec2f(broad * 1.8));
    var micro: f32 = noise2(p.xz * 29.0 + vec2f(detail * 2.2));
    var crack: f32 = abs(noise2(p.xz * 12.5 + vec2f(detail * 1.6)) - 0.5) * 2.0;
    var blade: f32 = noise2(vec2f(p.x * 46.0 + 0.28 * sin(t + p.z * 0.8), p.z * 18.0));

    var bump: vec3f = normalize(vec3f((crack - 0.5) * 0.45 + (detail - 0.5) * 0.25, 1.0, (micro - 0.5) * 0.45));
    n = normalize(mix(n, bump, 0.22 + 0.22 * c.g));

    var surges: vec2f = stormSurges(t);
    var flash: f32 = (0.30 + 0.70 * uniforms.ion) * (0.42 + 1.35 * surges.x + 0.48 * surges.y);
    var lDir: vec3f = stormDir();
    var stormLight: vec3f = vec3f(0.76, 0.96, 0.72) * (0.56 + 1.02 * flash);
    var ambSky: vec3f = vec3f(0.32, 0.35, 0.29) * (0.88 + 0.34 * flash);

    var darkBasalt: vec3f = vec3f(0.115, 0.125, 0.118) * (0.34 + 0.96 * crack) * (0.64 + 0.62 * micro);
    var dampPeat: vec3f = vec3f(0.118, 0.105, 0.058) * (0.48 + 0.86 * detail);
    var mossDeep: vec3f = vec3f(0.145, 0.160, 0.056);
    var mossGold: vec3f = vec3f(0.335, 0.332, 0.118);
    var heather: vec3f = vec3f(0.295, 0.228, 0.095);
    var mossCol: vec3f = mix(mossDeep, mossGold, smoothstep(0.24, 0.76, detail * 0.65 + micro * 0.45));
    mossCol = mix(mossCol, heather, smoothstep(0.56, 0.85, broad) * (0.45 + 0.55 * blade)) * (0.58 + 0.70 * blade);

    var shoreWet: f32 = sat(1.0 - smoothstep(0.0, 0.26, p.y));
    var rockAmt: f32 = sat(c.g * 0.82 + smoothstep(0.52, 0.86, 1.0 - n.y) * 0.72) * (1.0 - 0.42 * smoothstep(0.45, 0.78, detail));
    var base: vec3f = mix(dampPeat, mossCol, sat(c.b * 1.28 + 0.28));
    base = mix(base, darkBasalt, rockAmt);
    base *= (1.0 - 0.28 * shoreWet);

    var ao: f32 = 1.0;
    for (var d: i32 = 0; d < 6; d++) {
        var r0: vec4f = textureLoad(poseTex, vec2i(0, d * 4 + 0), 0);
        var dd: f32 = length(p.xz - r0.xz) / max(1.0, r0.w);
        ao *= mix(0.30, 1.0, smoothstep(0.28, 1.10, dd));
    }

    var nDotL: f32 = sat(dot(n, lDir));
    var frontOvercast: f32 = 0.28 * sat(-n.z);
    var refl: vec3f = reflect(ray, n);
    var spec: f32 = pow(sat(dot(refl, lDir)), 52.0 + 44.0 * rockAmt);
    var fres: f32 = sq(sq(1.0 - sat(dot(n, -ray))));
    var wetness: f32 = sat(0.10 + 0.48 * shoreWet + 0.28 * rockAmt * crack);

    var col: vec3f = base * ao * (ambSky * (0.56 + 0.56 * sat(n.y) + frontOvercast) + stormLight * (0.14 + 0.82 * nDotL));
    col += stormLight * spec * wetness * (0.25 + 0.55 * micro) * 0.48;
    col += sampleSkyDome(refl).rgb * fres * wetness * 0.28;
    return col;
}

fn waterNormal(p: vec2f, t: f32) -> vec3f {
    var flow: vec2f = vec2f(0.45 * cos(2.0 * t), 0.35 * sin(2.0 * t));
    var w1: f32 = fbm4(p * vec2f(2.6, 3.8) + flow);
    var w2: f32 = noise2(p * vec2f(7.5, 11.2) - flow * 1.3 + vec2f(w1 * 1.4));
    var rip: vec2f = vec2f(w1 - 0.5, w2 - 0.5) * vec2f(0.026, 0.038);

    var cell: vec2f = floor(p * 1.35);
    var loc: vec2f = fract(p * 1.35) - vec2f(0.5);
    var id: f32 = hashCell(cell);
    var dropC: vec2f = (vec2f(id, hashCell(cell + vec2f(17.0, 43.0))) - vec2f(0.5)) * 0.55;
    var age: f32 = fract(uniforms.time * 2.0 + id);
    var dv: vec2f = loc - dropC;
    var dist: f32 = length(dv);
    var ring: f32 = sin((dist - age * 0.48) * 52.0) * exp(-abs(dist - age * 0.48) * 28.0) * (1.0 - age) * smoothstep(0.0, 0.08, age);
    rip += normalize(dv + vec2f(1e-4)) * ring * 0.025 * uniforms.motes;

    return normalize(vec3f(rip.x, 1.0, rip.y));
}

fn shadeWater(p: vec3f, ray: vec3f, t: f32) -> vec3f {
    var lData: vec4f = landAt(p.xz);
    var waterDepth: f32 = max(0.0, -lData.r);
    var wn: vec3f = waterNormal(p.xz, t);
    var bounce: vec3f = reflect(ray, wn);
    bounce.y = max(0.008, bounce.y);
    bounce = normalize(bounce);

    var rh: Hit = traceDishes(p + vec3f(0.0, 0.015, 0.0), bounce, 68.0, t, true);
    var skyRefl: vec3f = evalSkyAndRidges(p, bounce, t, true);
    var reflCol: vec3f = skyRefl;
    if (rh.kind > 0) {
        var rp: vec3f = p + bounce * rh.t;
        var dCol: vec3f = shadeDishHit(rp, bounce, rh, t);
        var rFog: f32 = 1.0 - exp(-max(0.0, rh.t - 6.0) * (0.012 + 0.020 * uniforms.veil));
        reflCol = mix(dCol, skyRefl, rFog);
    }

    for (var d: i32 = 0; d < 6; d++) {
        var r0: vec4f = textureLoad(poseTex, vec2i(0, d * 4 + 0), 0);
        var r1: vec4f = textureLoad(poseTex, vec2i(0, d * 4 + 1), 0);
        var bPos: vec3f = r0.xyz + r1.xyz * (r1.w + 0.145 * r0.w);
        var toB: vec3f = normalize(bPos - p);
        var diff: vec2f = vec2f((bounce.x - toB.x) * 6.5, (bounce.y - toB.y) * 1.55);
        var pulse: f32 = 0.72 + 0.28 * sin(2.0 * t + f32(d) * 1.9);
        var atten: f32 = 1.0 / (1.0 + 0.005 * dot(bPos - p, bPos - p));
        reflCol += vec3f(3.6, 0.12, 0.04) * pulse * atten * exp(-dot(diff, diff) * 44.0);
    }

    var nDotV: f32 = sat(dot(wn, -ray));
    var fres: f32 = mix(0.12, 0.95, pow(1.0 - nDotV, 3.2));
    var bogBottom: vec3f = vec3f(0.010, 0.018, 0.010) * (0.65 + 0.35 * exp(-waterDepth * 6.0));
    var col: vec3f = mix(bogBottom, reflCol, fres * smoothstep(0.0, 0.045, waterDepth + 0.018));

    var shore: f32 = 1.0 - smoothstep(0.0, 0.04, waterDepth);
    col = mix(col, vec3f(0.018, 0.032, 0.014), shore * 0.45);
    return col;
}

fn applyAtmosphere(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32) -> vec3f {
    var surges: vec2f = stormSurges(t);
    var flash: f32 = (0.30 + 0.70 * uniforms.ion) * (0.42 + 1.35 * surges.x + 0.48 * surges.y);
    var d: f32 = max(0.0, min(depth, 76.0) - 6.5);

    var lowMist: f32 = exp(-max(0.0, ray.y) * 7.8) * fbm4(vec2f(ray.x * 5.2 + 0.22 * cos(t), ray.y * 8.5 + 0.18 * sin(t)));
    var tau: f32 = d * (0.0075 + 0.022 * uniforms.veil) * (0.72 + 0.68 * lowMist);
    var fogCol: vec3f = mix(vec3f(0.115, 0.148, 0.120), vec3f(0.26, 0.38, 0.26), 0.35 + 0.45 * sat(flash * 0.55));
    var align: f32 = exp(-2.8 * length(ray - stormDir()));
    fogCol += vec3f(0.32, 0.62, 0.30) * align * (0.20 + 0.52 * flash);
    var outCol: vec3f = mix(col, fogCol, 1.0 - exp(-tau));

    for (var i: i32 = 0; i < 6; i++) {
        var r0: vec4f = textureLoad(poseTex, vec2i(0, i * 4 + 0), 0);
        var r1: vec4f = textureLoad(poseTex, vec2i(0, i * 4 + 1), 0);
        var bPos: vec3f = r0.xyz + r1.xyz * (r1.w + 0.145 * r0.w);
        var toB: vec3f = bPos - eye;
        var bDist: f32 = length(toB);
        var bDir: vec3f = toB / max(0.001, bDist);
        var angDist: f32 = length(ray - bDir) * bDist;
        var vis: f32 = smoothstep(bDist - 0.55, bDist - 0.02, depth);
        var pulse: f32 = 0.72 + 0.28 * sin(2.0 * t + f32(i) * 1.9);
        var radScale: f32 = 0.078 * r0.w;
        var halo: f32 = exp(-angDist / max(0.045, radScale * 0.35)) * 1.65 + 0.18 * exp(-angDist / max(0.14, radScale * 1.6));
        outCol += vec3f(3.1, 0.08, 0.025) * pulse * halo * vis * (0.65 + 0.55 * uniforms.veil);
    }

    return outCol;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);

    var waterT: f32 = 180.0;
    if (ray.y < -0.0005 && eye.y > 0.0) {
        waterT = min(64.0, eye.y / (-ray.y));
    }

    var dishHit: Hit = traceDishes(eye, ray, 140.0, t, false);
    var landT: f32 = traceTerrain(eye, ray, dishHit.t);

    var hitWater: bool = false;
    if (waterT < landT && waterT < dishHit.t && waterT < 62.0) {
        var wp: vec3f = eye + ray * waterT;
        if (landAt(wp.xz).r < 0.002) {
            hitWater = true;
        }
    }

    var depth: f32 = 160.0;
    var col: vec3f = vec3f(0.0);
    if (hitWater) {
        depth = waterT;
        col = shadeWater(eye + ray * waterT, ray, t);
    } else if (landT < dishHit.t && landT < 67.8) {
        depth = landT;
        col = shadeGround(eye + ray * landT, ray, t);
    } else if (dishHit.kind > 0) {
        depth = dishHit.t;
        col = shadeDishHit(eye + ray * dishHit.t, ray, dishHit, t);
    } else {
        depth = 160.0;
        col = evalSkyAndRidges(eye, ray, t, true);
    }

    col = applyAtmosphere(eye, ray, col, depth, t);
    return vec4f(max(col, vec3f(0.0)), depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x, 1.0 - uv.y));
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    mist: f32,
    foliage: f32,
    water: f32,
    warmth: f32,
    _pad0: f32,
};
@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;

fn sat(x : f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x : f32) -> f32 { return x * x; }
fn wrapMod(x : f32, m : f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p : vec2f) -> f32 {
    var p3 = fract(vec3f(p.x, p.y, p.x) * 0.1031);
    p3 += vec3f(dot(p3, vec3f(p3.y, p3.z, p3.x) + vec3f(33.33)));
    return fract((p3.x + p3.y) * p3.z);
}

fn noise2(p : vec2f) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2f(1.0, 0.0)), u.x),
        mix(hash21(i + vec2f(0.0, 1.0)), hash21(i + vec2f(1.0, 1.0)), u.x),
        u.y
    );
}

fn noise2Z(p : vec2f, repY : f32) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (vec2f(3.0) - 2.0 * f);
    let y0 = wrapMod(i.y, repY);
    let y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2f(i.x, y0)), hash21(vec2f(i.x + 1.0, y0)), u.x),
        mix(hash21(vec2f(i.x, y1)), hash21(vec2f(i.x + 1.0, y1)), u.x),
        u.y
    );
}

fn fbm3Z(pIn : vec2f, repY : f32) -> f32 {
    var v = 0.0;
    var a = 0.52;
    var q = pIn;
    var r = repY;
    for (var i : i32 = 0; i < 3; i = i + 1) {
        v += a * noise2Z(q, r);
        q = vec2f(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

fn fbm4(pIn : vec2f) -> f32 {
    var p = pIn;
    var s = 0.0;
    var a = 0.5;
    for (var i : i32 = 0; i < 4; i = i + 1) {
        s += a * noise2(p);
        let nx = 0.80 * p.x + 0.60 * p.y;
        let ny = -0.60 * p.x + 0.80 * p.y;
        p = vec2f(nx, ny) * 2.03 + vec2f(13.7, 9.3);
        a *= 0.5;
    }
    return s;
}

fn sdBox(p : vec3f, b : vec3f) -> f32 {
    let q = abs(p) - b;
    return length(max(q, vec3f(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

fn sdSegment(p : vec3f, a : vec3f, b : vec3f, r : f32) -> f32 {
    let pa = p - a;
    let ba = b - a;
    let h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - r;
}

fn creekCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

fn ravineHeight(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let cx = creekCenterX(pzLin);
    let lx = abs(xz.x - cx);
    let bed = -0.22 * (1.0 - smoothstep(1.35, 2.35, lx));
    let bank = smoothstep(2.15, 5.4, lx) * 2.35 + smoothstep(4.8, 10.5, lx) * 3.10;
    let boulder = (noise2Z(vec2f(xz.x * 0.75, pzLin * 0.75), 18.0) - 0.38) * 0.82 * smoothstep(1.3, 2.8, lx);
    let crag = (noise2Z(vec2f(xz.x * 2.5, pzLin * 2.5), 60.0) - 0.5) * 0.34 * smoothstep(1.1, 2.4, lx);

    var stoneBump = 0.0;
    if (lx > 0.55 && lx < 3.55) {
        let sc = vec2f(xz.x - cx, pzLin) / vec2f(0.95, 1.50);
        let ci = floor(sc);
        let cf = fract(sc) - vec2f(0.5);
        let czMod = wrapMod(ci.y, 16.0);
        let sh1 = hash21(vec2f(ci.x * 7.1 + 13.0, czMod * 11.3 + 5.0));
        if (sh1 > 0.38) {
            let sh2 = hash21(vec2f(ci.x * 13.7 + 3.0, czMod * 5.9 + 19.0));
            let sh3 = hash21(vec2f(ci.x * 19.3 + 9.0, czMod * 17.1 + 2.0));
            let off = (vec2f(sh2, sh3) - vec2f(0.5)) * 0.42;
            let d = (cf - off) * vec2f(0.95, 1.50);
            let rad = 0.24 + 0.28 * sh1;
            let r2 = dot(d, d) / (rad * rad);
            if (r2 < 1.0) {
                let dome = sqrt(1.0 - r2);
                let edgeMask = smoothstep(0.55, 1.10, lx) * (1.0 - smoothstep(2.55, 3.55, lx));
                stoneBump = dome * (0.24 + 0.28 * sh3) * edgeMask;
            }
        }
    }
    return bed + bank + boulder + crag + stoneBump;
}

fn evalCanopySky(rd : vec3f, sunDir : vec3f, t : f32) -> vec3f {
    let wAmt = 0.55 + 0.55 * sat(uniforms.warmth);
    let fBoost = 0.55 + 0.85 * sat(uniforms.foliage);
    let sunDot = sat(dot(rd, sunDir));
    let skyCool = vec3f(0.24, 0.40, 0.48);
    let skyWarm = vec3f(0.76, 0.70, 0.54) * wAmt;
    var clearSky = mix(skyCool, skyWarm, pow(sunDot, 1.45));
    clearSky += vec3f(0.58, 0.46, 0.26) * pow(sunDot, 18.0) * wAmt * 0.34;

    if (rd.y > -0.18) {
        let cuv = rd.xz / max(0.20, max(rd.y, -0.02) + 0.24);
        let sway = 0.05 * sin(t + cuv.x * 0.6);
        let bough = fbm4(cuv * 2.6 + vec2f(sway, 0.0));
        let needleA = noise2(cuv * 18.0 + vec2f(bough * 2.4, -bough * 1.8));
        let needleB = noise2(cuv * 40.0 - vec2f(needleA * 1.8, bough * 2.2));
        let feathery = sat(needleA * 0.55 + needleB * 0.45);
        let clearGap = exp(-sq((rd.x + 0.06) * 3.8)) * smoothstep(0.08, 0.46, rd.y) * (1.0 - smoothstep(0.46, 0.72, rd.y) * 0.45);
        let sideMass = smoothstep(0.04, 0.34, abs(rd.x + 0.05) + (bough - 0.5) * 0.30);
        let crispSprays = smoothstep(0.32, 0.60, feathery * 0.62 + bough * 0.52);
        let leafMask = sat((sideMass * 0.96 + crispSprays * 0.84) * (1.0 - clearGap * 0.58));
        let deepRedwood = vec3f(0.010, 0.030, 0.012) * fBoost;
        let litConifer = vec3f(0.105, 0.195, 0.045) * fBoost * wAmt;
        let leafCol = mix(deepRedwood, litConifer, sat(feathery * 0.55 + pow(sunDot, 2.0) * 0.48));
        clearSky = mix(clearSky, leafCol, leafMask * 0.96);
    }
    let lowMist = 1.0 - smoothstep(-0.02, 0.14, rd.y);
    let creekMistCol = mix(vec3f(0.13, 0.18, 0.13), vec3f(0.38, 0.36, 0.26) * wAmt, pow(sunDot, 1.5) * 0.65);
    clearSky = mix(clearSky, creekMistCol, lowMist * 0.88);
    return clearSky;
}

fn mapTrestle(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let brZ = wrapMod(pzLin - 13.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    let cs = 0.91;
    let sn = 0.41;
    let q = vec3f(cs * p.x - sn * brZ, p.y, sn * p.x + cs * brZ);

    let dBound = max(abs(q.z) - 2.1, max(-0.8 - q.y, q.y - 8.4));
    if (dBound > 0.6) { return vec2f(dBound, 1.0); }

    let deckY = 6.35;
    let dStringers = sdBox(vec3f(q.x, q.y - (deckY - 0.16), abs(q.z) - 0.58), vec3f(14.0, 0.22, 0.14));
    let tieX = wrapMod(q.x, 0.48) - 0.24;
    let dTies = sdBox(vec3f(tieX, q.y - (deckY + 0.10), q.z), vec3f(0.11, 0.08, 1.05));
    let dGuard = sdBox(vec3f(q.x, q.y - (deckY + 0.22), abs(q.z) - 0.86), vec3f(14.0, 0.07, 0.07));
    let dRails = sdBox(vec3f(q.x, q.y - (deckY + 0.25), abs(q.z) - 0.54), vec3f(14.0, 0.07, 0.045));

    let bxAbs = abs(q.x);
    let bentDistX = abs(bxAbs - 3.65);
    let outerBentX = abs(bxAbs - 7.85);
    let dBentLocX = min(bentDistX, outerBentX);
    var dTimber = min(dStringers, min(dTies, dGuard));

    let dCap = sdBox(vec3f(q.x, q.y - (deckY - 0.42), q.z), vec3f(14.0, 0.14, 1.08));
    let dGirtHi = sdBox(vec3f(q.x, q.y - 4.35, abs(q.z) - 0.82), vec3f(14.0, 0.11, 0.11));
    let dGirtLo = sdBox(vec3f(q.x, q.y - 2.35, abs(q.z) - 1.02), vec3f(14.0, 0.11, 0.11));
    let inMainSpan = step(bxAbs, 3.45);
    let dGirtSpan = mix(min(dGirtHi, dGirtLo), dGirtHi, inMainSpan);
    dTimber = min(dTimber, min(dCap, dGirtSpan));

    if (dBentLocX < 1.35 && q.y > 0.1 && q.y < deckY) {
        let bCenterX = select(7.85, 3.65, bentDistX < outerBentX);
        let lx = bxAbs - bCenterX;
        let batterZ = 0.62 + 0.55 * sat((deckY - q.y) / deckY);
        let dPostOuter = sdBox(vec3f(abs(lx) - 0.58, q.y - deckY * 0.5, abs(q.z) - batterZ), vec3f(0.11, deckY * 0.5, 0.11));
        let dPostInner = sdBox(vec3f(abs(lx) - 0.58, q.y - deckY * 0.5, abs(q.z) - 0.34), vec3f(0.10, deckY * 0.5, 0.10));
        let pBr = vec3f(abs(lx), q.y, abs(q.z));
        let b1 = sdSegment(pBr, vec3f(0.0, 1.35, batterZ), vec3f(0.58, 0.35, batterZ), 0.085);
        let b2 = sdSegment(pBr, vec3f(0.0, 1.35, batterZ), vec3f(0.58, 2.35, batterZ), 0.085);
        let b3 = sdSegment(pBr, vec3f(0.0, 3.35, batterZ), vec3f(0.58, 2.35, batterZ), 0.085);
        let b4 = sdSegment(pBr, vec3f(0.0, 3.35, batterZ), vec3f(0.58, 4.35, batterZ), 0.085);
        let b5 = sdSegment(pBr, vec3f(0.0, 5.25, batterZ), vec3f(0.58, 4.35, batterZ), 0.085);
        let b6 = sdSegment(pBr, vec3f(0.0, 5.25, batterZ), vec3f(0.58, 6.10, batterZ), 0.085);
        let dXBrace = min(min(min(b1, b2), min(b3, b4)), min(b5, b6));
        dTimber = min(dTimber, min(min(dPostOuter, dPostInner), dXBrace));
    }

    if (bxAbs < 3.65 && q.y > 4.25 && q.y < deckY) {
        let pSpan = vec3f(bxAbs, q.y, abs(q.z));
        let dTruss1 = sdSegment(pSpan, vec3f(0.0, 6.10, 0.78), vec3f(1.85, 4.35, 0.78), 0.11);
        let dTruss2 = sdSegment(pSpan, vec3f(1.85, 6.10, 0.78), vec3f(3.60, 4.35, 0.78), 0.11);
        let dTruss3 = sdSegment(pSpan, vec3f(1.85, 6.10, 0.78), vec3f(1.85, 4.35, 0.78), 0.095);
        dTimber = min(dTimber, min(dTruss1, min(dTruss2, dTruss3)));
    }

    let dPier = sdBox(vec3f(bentDistX, q.y - 0.22, q.z), vec3f(0.85, 0.42, 1.42));

    var best = vec2f(dTimber, 1.0);
    if (dPier < best.x) { best = vec2f(dPier, 2.0); }
    if (dRails < best.x) { best = vec2f(dRails, 3.0); }
    return best;
}

struct HitRes {
    hit : bool,
    t : f32,
    col : vec3f,
};

fn traceTrestle(eye : vec3f, ray : vec3f, tMax : f32, zScroll : f32, sunDir : vec3f) -> HitRes {
    var tm = 0.55;
    var prevTm = tm;
    let wAmt = 0.55 + 0.65 * sat(uniforms.warmth);
    for (var i : i32 = 0; i < 64; i = i + 1) {
        if (tm >= tMax) { break; }
        var p = eye + ray * tm;
        if (p.y > 8.6 && ray.y > 0.0) { break; }
        var res = mapTrestle(p, zScroll);
        let hitEps = 0.008 + 0.0006 * tm;
        if (res.x < hitEps) {
            var lo = prevTm;
            var hi = tm;
            for (var b : i32 = 0; b < 4; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let mRes = mapTrestle(eye + ray * mid, zScroll);
                if (mRes.x < 0.008 + 0.0006 * mid) { hi = mid; } else { lo = mid; }
            }
            tm = hi;
            p = eye + ray * tm;
            res = mapTrestle(p, zScroll);
            let e = 0.014;
            let d0 = res.x;
            let n = normalize(vec3f(
                mapTrestle(p + vec3f(e, 0.0, 0.0), zScroll).x - d0,
                mapTrestle(p + vec3f(0.0, e, 0.0), zScroll).x - d0,
                mapTrestle(p + vec3f(0.0, 0.0, e), zScroll).x - d0
            ) + vec3f(1e-6));
            let pzLin = p.z + zScroll;
            let grain = fbm3Z(vec2f((p.x + p.y) * 5.0, pzLin * 2.0), 48.0);
            let moss = smoothstep(0.32, 0.78, n.y) * smoothstep(0.38, 0.78, noise2Z(vec2f(p.x * 4.0, pzLin * 4.0), 96.0));

            var albedo = vec3f(0.16, 0.17, 0.18);
            if (res.y < 1.5) {
                albedo = mix(vec3f(0.068, 0.056, 0.044), vec3f(0.165, 0.140, 0.108), grain);
                albedo = mix(albedo, vec3f(0.045, 0.095, 0.028) * (0.55 + 0.85 * sat(uniforms.foliage)), moss * 0.52);
            } else if (res.y < 2.5) {
                albedo = mix(vec3f(0.09, 0.092, 0.086), vec3f(0.19, 0.195, 0.182), grain);
                albedo = mix(albedo, vec3f(0.040, 0.105, 0.025), sat(moss * 0.85 + (1.0 - smoothstep(0.0, 0.55, p.y)) * 0.45));
            }

            let ndl = sat(dot(n, sunDir));
            let rim = pow(1.0 - sat(dot(n, -ray)), 3.4) * smoothstep(0.1, 0.85, dot(ray, sunDir) + 0.30);
            let amb = mix(vec3f(0.075, 0.105, 0.072), vec3f(0.22, 0.26, 0.18), sat(n.y * 0.5 + 0.5));
            let sunLit = vec3f(1.55, 1.18, 0.68) * ndl * wAmt * 0.95;
            let col = albedo * (amb + sunLit) + vec3f(0.68, 0.52, 0.26) * rim * wAmt * 0.11;
            return HitRes(true, tm, col);
        }
        prevTm = tm;
        tm += max(0.016, res.x * 0.58);
    }
    return HitRes(false, tMax, vec3f(0.0));
}

fn traceRedwoods(eye : vec3f, ray : vec3f, tMax : f32, zScroll : f32, sunDir : vec3f, isRefl : bool) -> HitRes {
    var outT = tMax;
    var outCol = vec3f(0.0);
    if (ray.z < 0.04) { return HitRes(false, outT, outCol); }

    let wAmt = 0.55 + 0.70 * sat(uniforms.warmth);
    let fBoost = 0.55 + 0.85 * sat(uniforms.foliage);
    let rowStep = 4.0;
    let pzStart = eye.z + zScroll;
    let r0 = floor(pzStart / rowStep);
    let maxRows = select(9, 5, isRefl);
    var hit = false;

    for (var rk : i32 = 0; rk < 9; rk = rk + 1) {
        if (rk >= maxRows) { break; }
        let rIdx = r0 + f32(rk);
        let rowZ = (rIdx + 0.5) * rowStep - zScroll;
        if (rowZ < eye.z - 1.2 || rowZ > eye.z + 34.0) { continue; }
        let approxT = (rowZ - eye.z) / ray.z;
        if (approxT >= outT) { break; }

        let rMod = wrapMod(rIdx, 6.0);
        let rpz = rowZ + zScroll;
        let cx = creekCenterX(rpz);
        let approxP = eye + ray * approxT;
        let side = select(1.0, -1.0, approxP.x - cx < 0.0);

        for (var ci : i32 = 0; ci < 2; ci = ci + 1) {
            if (isRefl && ci > 0) { break; }
            let fc = f32(ci);
            let h1 = hash21(vec2f(rMod * 7.3 + fc * 3.1, side * 19.0 + 5.0));
            let h2 = hash21(vec2f(rMod * 11.7 + fc * 5.9, side * 29.0 + 13.0));
            let h3 = hash21(vec2f(rMod * 17.1 + fc * 9.3, side * 37.0 + 7.0));

            let tx = cx + side * (4.15 + fc * 2.55 + 1.15 * (h1 - 0.5));
            let tz = rowZ + (h2 - 0.5) * 2.1;
            if (tz < eye.z - 0.4) { continue; }

            let brZ = wrapMod(tz + zScroll - 13.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
            if (abs(brZ) < 1.55) { continue; }

            let rad = 0.44 + 0.34 * h3;
            let radBound = select(rad * 1.62, rad, isRefl);
            let oc = eye.xz - vec2f(tx, tz);
            let qa = dot(ray.xz, ray.xz);
            if (qa < 1e-5) { continue; }
            let qb = dot(oc, ray.xz);
            let qc = dot(oc, oc) - radBound * radBound;
            let disc = qb * qb - qa * qc;
            if (disc < 0.0) { continue; }
            let sDisc = sqrt(disc);
            let tNear = max(0.25, (-qb - sDisc) / qa);
            let tFar = min(outT, (-qb + sDisc) / qa);
            if (tNear >= tFar) { continue; }

            var ht = -1.0;
            let leanSlope = (h2 - 0.5) * 0.042;
            let leanZ = (h1 - 0.5) * 0.024;
            if (isRefl) {
                ht = tNear;
            } else {
                var stepT = tNear;
                var prevS = stepT;
                for (var k : i32 = 0; k < 8; k = k + 1) {
                    if (stepT > tFar) { break; }
                    let sp = eye + ray * stepT;
                    let py = max(0.0, sp.y - 0.15);
                    let center = vec2f(tx + leanSlope * py + 0.06 * sin(py * 0.65 + h1 * 8.0), tz + leanZ * py);
                    let rel = sp.xz - center;
                    let angS = atan2(rel.y, rel.x);
                    let flare = 0.56 * exp(-py * 0.85) * (0.64 + 0.36 * cos(angS * 5.0 + h1 * 14.0));
                    let flute = 0.045 * sin(angS * 9.0 + py * 0.5 + h3 * 10.0);
                    let rEff = rad * (1.0 + flare + flute - 0.018 * min(py, 10.0));
                    let dCyl = length(rel) - rEff;
                    if (dCyl <= 0.015) {
                        var lo = prevS;
                        var hi = stepT;
                        for (var b : i32 = 0; b < 3; b = b + 1) {
                            let mid = 0.5 * (lo + hi);
                            let mp = eye + ray * mid;
                            let mpy = max(0.0, mp.y - 0.15);
                            let mc = vec2f(tx + leanSlope * mpy + 0.06 * sin(mpy * 0.65 + h1 * 8.0), tz + leanZ * mpy);
                            let mrel = mp.xz - mc;
                            let mang = atan2(mrel.y, mrel.x);
                            let mfl = 0.56 * exp(-mpy * 0.85) * (0.64 + 0.36 * cos(mang * 5.0 + h1 * 14.0));
                            let mft = 0.045 * sin(mang * 9.0 + mpy * 0.5 + h3 * 10.0);
                            if (length(mrel) - rad * (1.0 + mfl + mft - 0.018 * min(mpy, 10.0)) <= 0.0) { hi = mid; } else { lo = mid; }
                        }
                        ht = hi;
                        break;
                    }
                    prevS = stepT;
                    stepT += max(0.08, dCyl * 0.85);
                }
            }
            if (ht <= 0.25 || ht >= outT) { continue; }

            let hp = eye + ray * ht;
            if (hp.y < -0.5 || hp.y > 28.0) { continue; }

            let hpy = max(0.0, hp.y - 0.15);
            let hCenter = vec2f(tx + leanSlope * hpy + 0.06 * sin(hpy * 0.65 + h1 * 8.0), tz + leanZ * hpy);
            let buttressSlope = 0.48 * rad * exp(-hpy * 0.85);
            let n = normalize(vec3f(hp.x - hCenter.x, buttressSlope, hp.z - hCenter.y));
            let ang = atan2(n.z, n.x);
            let furrow = fbm4(vec2f(ang * 14.0 + h1 * 9.0, hp.y * 0.95));
            let fineBark = noise2(vec2f(ang * 34.0, hp.y * 3.8));
            let ridge = smoothstep(0.24, 0.74, furrow * 0.68 + fineBark * 0.32);
            let nBump = normalize(n + vec3f(-n.z, 0.0, n.x) * (furrow - 0.5) * 0.55);

            let barkDark = vec3f(0.042, 0.022, 0.014);
            let barkCinn = vec3f(0.205, 0.108, 0.062);
            var barkCol = mix(barkDark, barkCinn, ridge);
            let baseMoss = (1.0 - smoothstep(0.4, 2.8, hp.y)) * smoothstep(0.38, 0.76, fineBark);
            barkCol = mix(barkCol, vec3f(0.036, 0.095, 0.022) * fBoost, baseMoss * 0.72);

            let ndl = sat(dot(nBump, sunDir));
            let rim = pow(1.0 - sat(dot(nBump, -ray)), 2.5) * smoothstep(-0.1, 0.9, dot(ray, sunDir) + 0.3);
            let amb = vec3f(0.09, 0.13, 0.08) * (0.45 + 0.55 * smoothstep(0.0, 5.0, hp.y));
            let sunLit = vec3f(1.85, 1.24, 0.62) * ndl * wAmt * (0.45 + 0.55 * smoothstep(1.0, 6.0, hp.y));
            let col = barkCol * (amb + sunLit) + vec3f(0.85, 0.54, 0.24) * rim * wAmt * 0.28;

            outT = ht;
            outCol = col;
            hit = true;
        }
    }
    return HitRes(hit, outT, outCol);
}

fn traceRavine(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32) -> f32 {
    if (ray.y > 0.24) { return maxDist; }
    var tm = 0.35;
    var lastT = tm;
    for (var i : i32 = 0; i < 38; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        let h = ravineHeight(p.xz, zScroll);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 3; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= ravineHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.07, (p.y - h) * 0.65 + 0.032 * tm);
    }
    return maxDist;
}

fn shadeRavine(p : vec3f, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let cx = creekCenterX(pzLin);
    let lx = abs(p.x - cx);
    let fBoost = 0.55 + 0.85 * sat(uniforms.foliage);
    let wAmt = 0.55 + 0.70 * sat(uniforms.warmth);

    let e = 0.05;
    let hL = ravineHeight(p.xz - vec2f(e, 0.0), zScroll);
    let hR = ravineHeight(p.xz + vec2f(e, 0.0), zScroll);
    let hD = ravineHeight(p.xz - vec2f(0.0, e), zScroll);
    let hU = ravineHeight(p.xz + vec2f(0.0, e), zScroll);
    var n = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    let rockTex = fbm3Z(vec2f(p.x * 2.5, pzLin * 2.5), 60.0);
    let cobble = noise2Z(vec2f(p.x * 11.0, pzLin * 11.0), 264.0);
    let fineGrit = noise2Z(vec2f(p.x * 22.0, pzLin * 22.0), 528.0);
    let fernPatch = noise2Z(vec2f(p.x * 4.5, pzLin * 4.5), 108.0);
    let fernPinnae = 0.5 + 0.5 * sin((p.x - cx) * 28.0 + sin(pzLin * (23.0 * TAU / PERIOD_Z)) * 3.2) * cos(pzLin * (34.0 * TAU / PERIOD_Z) + p.x * 5.0);
    let fernMask = smoothstep(1.95, 3.15, lx) * smoothstep(0.24, 0.72, fernPatch * 0.55 + fernPinnae * 0.55);

    n = normalize(n + vec3f((cobble - 0.5) * 0.38, (fineGrit - 0.5) * 0.26, (rockTex - 0.5) * 0.36));

    let boulderPatch = smoothstep(0.46, 0.76, rockTex) * (1.0 - smoothstep(1.8, 4.4, lx));
    let stoneTint = noise2Z(vec2f(p.x * 8.0 + 3.1, pzLin * 8.0), 192.0);
    let gravelA = vec3f(0.038, 0.036, 0.034);
    let gravelB = vec3f(0.145, 0.132, 0.108);
    let gravel = mix(gravelA, gravelB, sat(cobble * 0.50 + fineGrit * 0.28 + stoneTint * 0.22));
    let darkGranite = mix(vec3f(0.020, 0.024, 0.022), vec3f(0.068, 0.072, 0.066), sat(cobble * 0.5 + fineGrit * 0.5));
    let mossyBoulder = mix(darkGranite, vec3f(0.042, 0.102, 0.020) * fBoost, smoothstep(0.32, 0.74, n.y) * smoothstep(0.34, 0.72, rockTex * 0.6 + fineGrit * 0.4));
    let duff = mix(vec3f(0.026, 0.016, 0.010), vec3f(0.068, 0.044, 0.022), rockTex * 0.62 + fineGrit * 0.38);
    var slopeCol = mix(duff, mossyBoulder, sat(smoothstep(0.32, 0.72, rockTex) * 0.75 + boulderPatch * 0.65));
    let fernCol = mix(vec3f(0.022, 0.075, 0.014), vec3f(0.095, 0.195, 0.032), sat(fernPinnae * 0.68 + fineGrit * 0.32)) * fBoost;
    slopeCol = mix(slopeCol, fernCol, fernMask * 0.85 * (1.0 - boulderPatch * 0.65));
    var albedo = mix(gravel, slopeCol, smoothstep(1.55, 2.55, lx));
    albedo = mix(albedo, mossyBoulder, boulderPatch * smoothstep(1.15, 2.15, lx) * 0.78);

    let wetEdge = 1.0 - smoothstep(-0.05, 0.35, p.y);
    albedo *= mix(1.0, 0.52, wetEdge);

    let dapple = smoothstep(0.38, 0.82, noise2Z(vec2f(p.x * 1.25, pzLin * 1.25), 30.0));
    let ndl = sat(dot(n, sunDir));
    let amb = vec3f(0.12, 0.16, 0.11) * (0.45 + 0.55 * sat(n.y));
    let sunLit = vec3f(1.55, 1.18, 0.65) * ndl * (0.35 + 0.85 * dapple) * wAmt;
    return albedo * (amb + sunLit);
}

fn shadeCreekWater(p : vec3f, ray : vec3f, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let wClear = sat(uniforms.water);
    let wAmt = 0.55 + 0.70 * sat(uniforms.warmth);

    let w1 = sin(pzLin * (TAU / 3.0) + t * 2.0 + sin(p.x * 2.4)) * 0.5;
    let w2 = noise2Z(vec2f(p.x * 4.0 + 0.20 * sin(t), pzLin * 6.0), 144.0) - 0.5;
    let w3 = noise2Z(vec2f(p.x * 9.0, pzLin * 12.0), 288.0) - 0.5;
    let wn = normalize(vec3f((w2 * 0.6 + w3 * 0.4) * 0.065, 1.0, (w1 * 0.45 + w2 * 0.55 + w3 * 0.45) * 0.095));

    let bedY = ravineHeight(p.xz, zScroll);
    let depthW = clamp(-bedY, 0.03, 0.45);
    let cobble = noise2Z(vec2f(p.x * 10.0 + wn.x * 0.8, pzLin * 10.0 + wn.z * 0.8), 240.0);
    let bedCol = mix(vec3f(0.032, 0.028, 0.018), vec3f(0.115, 0.098, 0.068), cobble) * vec3f(0.85, 0.92, 0.72);
    let creekFloor = mix(vec3f(0.018, 0.024, 0.016), bedCol, exp(-depthW * mix(5.5, 2.2, wClear)));

    var bounce = reflect(ray, wn);
    bounce.y = max(0.02, bounce.y);
    bounce = normalize(bounce);

    var reflCol = evalCanopySky(bounce, sunDir, t);
    var rT = 26.0;
    let trHit = traceRedwoods(p + vec3f(0.0, 0.02, 0.0), bounce, rT, zScroll, sunDir, true);
    if (trHit.hit) {
        rT = trHit.t;
        reflCol = trHit.col;
    }
    let bHit = traceTrestle(p + vec3f(0.0, 0.02, 0.0), bounce, min(rT, 22.0), zScroll, sunDir);
    if (bHit.hit) {
        reflCol = bHit.col;
    }

    let fres = mix(0.12, 0.86, pow(1.0 - sat(dot(wn, -ray)), 2.8));
    var col = mix(creekFloor, reflCol * 0.82, fres);
    let glint = pow(sat(dot(bounce, sunDir)), 64.0) * 1.15 * wAmt;
    col += vec3f(1.35, 1.05, 0.62) * glint;
    return col;
}

struct FernRes {
    col : vec3f,
    depth : f32,
};

fn overlayBankFerns(eye : vec3f, ray : vec3f, baseCol : vec3f, bestT : f32, zScroll : f32, t : f32, sunDir : vec3f) -> FernRes {
    if (ray.z < 0.10 || ray.y > 0.22) { return FernRes(baseCol, bestT); }
    let fBoost = 0.55 + 0.85 * sat(uniforms.foliage);
    let wAmt = 0.55 + 0.70 * sat(uniforms.warmth);
    let rowStep = 1.0;
    let pzStart = eye.z + zScroll;
    let r0 = floor(pzStart / rowStep) + 1.0;

    var outCol = baseCol;
    var cov = 0.0;
    var firstT = bestT;

    for (var k : i32 = 0; k < 15; k = k + 1) {
        if (cov > 0.94) { break; }
        let rIdx = r0 + f32(k);
        let rowZ = rIdx * rowStep - zScroll;
        let pzLin = rowZ + zScroll;
        let brZ = wrapMod(pzLin - 13.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
        if (abs(brZ) < 2.35) { continue; }

        let stBase = (rowZ - eye.z) / ray.z;
        if (stBase <= 1.0 || stBase >= bestT + 0.35 || stBase > 14.8) { continue; }

        let spBase = eye + ray * stBase;
        let cx = creekCenterX(pzLin);
        let dx = spBase.x - cx;
        let lx = abs(dx);
        if (lx < 1.35 || lx > 5.0) { continue; }

        let approxBankY = -0.12 + smoothstep(2.05, 5.2, lx) * 2.25;
        if (spBase.y < approxBankY - 0.55 || spBase.y > approxBankY + 1.45) { continue; }

        let side = select(1.0, -1.0, dx < 0.0);
        let rMod = wrapMod(rIdx, 24.0);
        let h1 = hash21(vec2f(rMod * 7.3 + 2.1, side * 19.0 + 7.0));
        let h2 = hash21(vec2f(rMod * 11.9 + 5.7, side * 29.0 + 13.0));
        let h3 = hash21(vec2f(rMod * 17.3 + 9.1, side * 37.0 + 23.0));
        if (h1 < 0.14) { continue; }

        let clumpX = cx + side * (2.20 + 1.45 * h2);
        let cY = ravineHeight(vec2f(clumpX, rowZ), zScroll) - 0.08;
        if (abs(spBase.x - clumpX) > 1.45 || spBase.y - cY < -0.15 || spBase.y - cY > 1.30) { continue; }

        var frondHit = 0.0;
        var frondTip = 0.0;
        var frondRib = 0.0;
        var frondVar = 0.0;
        var frondT = stBase;
        let sway = 0.04 * sin(t + rMod * 0.75);
        for (var fi : i32 = 0; fi < 5; fi = fi + 1) {
            let u = (f32(fi) - 2.0) * 0.50;
            let zOff = (f32(fi) - 2.0) * 0.13 + (h3 - 0.5) * 0.10;
            let fZ = rowZ + zOff;
            let st = (fZ - eye.z) / ray.z;
            if (st <= 1.0 || st >= bestT || st > 14.6) { continue; }
            let sp = eye + ray * st;
            let fx = sp.x - clumpX;
            let fy = sp.y - cY;
            if (abs(fx) > 1.30 || fy < -0.10 || fy > 1.25) { continue; }

            let reachX = (u * 0.80 - side * 0.28) * (0.76 + 0.44 * h3) + sway;
            let archH = (0.48 + 0.36 * h1 - 0.10 * abs(u)) * (0.85 + 0.28 * h2);
            let safeReach = select(select(-0.14, 0.14, reachX >= 0.0), reachX, abs(reachX) > 0.14);
            var s = sat(fx / safeReach);
            if (abs(reachX) < 0.14) { s = sat(fy / max(0.24, archH)); }
            let stemX = reachX * s;
            let stemY = archH * (1.86 * s - 1.24 * s * s);
            let rel = vec2f(fx - stemX, fy - stemY);
            let dist = length(rel);

            let sinS = max(0.0, sin(s * PI));
            let tipTaper = 1.0 - 0.52 * s;
            let pinnaPhase = s * 36.0 + f32(fi) * 1.9;
            let leaflet = smoothstep(0.22, 0.74, abs(sin(pinnaPhase)));
            let bladeW = (0.105 + 0.028 * h2) * pow(sinS, 0.72) * tipTaper * (0.24 + 0.76 * leaflet);
            let mBlade = (1.0 - smoothstep(max(0.004, bladeW - 0.015), bladeW + 0.015, dist)) * smoothstep(0.05, 0.16, s);
            let mStem = (1.0 - smoothstep(0.005, 0.016, dist)) * smoothstep(0.0, 0.08, s) * (1.0 - smoothstep(0.86, 0.99, s));
            let m = max(mBlade, mStem);
            if (m > frondHit) {
                frondHit = m;
                frondTip = s;
                frondRib = sat(1.0 - dist / max(0.02, bladeW));
                frondVar = hash21(vec2f(rMod + f32(fi) * 3.7, side * 11.0));
                frondT = st;
            }
        }
        if (frondHit > 0.05) {
            let rowFade = (1.0 - smoothstep(10.5, 14.4, frondT)) * smoothstep(0.0, 0.45, bestT - frondT);
            let alpha = frondHit * rowFade * (1.0 - cov);
            let dapple = smoothstep(0.32, 0.80, noise2Z(vec2f(spBase.x * 1.5, pzLin * 1.5), 36.0));
            let rootAO = smoothstep(0.05, 0.48, frondTip);
            let crownShade = vec3f(0.004, 0.016, 0.004) * fBoost;
            let deepFern = vec3f(0.018, 0.056, 0.010) * fBoost;
            let sunlitTip = vec3f(0.068, 0.135, 0.020) * fBoost * wAmt;
            let backLit = pow(sat(dot(ray, sunDir)), 2.5) * rootAO * (0.35 + 0.65 * dapple);
            var fCol = mix(crownShade, deepFern, sat(rootAO * 0.78 + 0.22 * frondVar));
            fCol = mix(fCol, sunlitTip, sat((0.35 + 0.65 * dapple) * smoothstep(0.28, 0.92, frondTip) * (0.55 + 0.45 * frondRib)));
            fCol *= mix(0.72, 1.06, 1.0 - frondRib * 0.38);
            fCol += vec3f(0.075, 0.115, 0.022) * backLit * fBoost * wAmt * 0.62;
            outCol = mix(outCol, fCol, alpha);
            cov += alpha;
            if (cov > 0.35 && frondT < firstT) { firstT = frondT; }
        }
    }
    return FernRes(outCol, select(bestT, firstT, cov > 0.45));
}

fn applyForestAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let mAmt = sat(uniforms.mist);
    let sb = sat(uniforms.sunbeams);
    let wAmt = 0.55 + 0.70 * sat(uniforms.warmth);

    let fogCol = mix(vec3f(0.14, 0.19, 0.14), vec3f(0.44, 0.40, 0.28) * wAmt, pow(sat(dot(ray, sunDir)), 1.6) * 0.65);
    var outCol = col;
    if (depth < 35.5) {
        let fog = 1.0 - exp(-max(0.0, min(depth, 34.0) - 4.0) * (0.018 + 0.030 * mAmt));
        let farHorizon = smoothstep(22.5, 31.8, depth);
        let skyFade = mix(fogCol, evalCanopySky(ray, sunDir, t), smoothstep(0.02, 0.28, ray.y) * 0.68);
        outCol = mix(col, skyFade, sat(max(fog * 0.78, farHorizon)));
    }

    if (sb > 0.02 && ray.z > 0.12) {
        var shaftAcc = vec3f(0.0);
        let baseSpan = floor((eye.z + zScroll - 13.5) / PERIOD_Z);
        for (var b : i32 = 0; b < 2; b = b + 1) {
            let brCenterZ = (baseSpan + f32(b)) * PERIOD_Z + 13.5 - zScroll;
            if (brCenterZ < eye.z - 2.0 || brCenterZ > eye.z + 29.0) { continue; }
            for (var k : i32 = 0; k < 4; k = k + 1) {
                let sz = brCenterZ - 1.2 + f32(k) * 1.5;
                let st = (sz - eye.z) / ray.z;
                if (st <= 1.5 || st >= depth || st > 28.0) { continue; }
                let rangeFade = smoothstep(2.0, 5.5, st) * (1.0 - smoothstep(21.0, 27.5, st)) * smoothstep(0.0, 0.55, depth - st);
                let sp = eye + ray * st;
                if (sp.y < 0.0 || sp.y > 9.0) { continue; }
                let beamX = -1.15 + (6.5 - sp.y) * 0.38;
                let env = exp(-sq((sp.x - beamX) * 0.42)) * smoothstep(0.0, 1.4, sp.y) * (1.0 - smoothstep(6.8, 9.0, sp.y));
                let rayCoord = (sp.x - beamX) * 2.8 - (6.5 - sp.y) * 0.35 + 0.16 * sin(t + f32(k) * 1.1);
                let gobo = pow(sat(0.5 + 0.5 * sin(rayCoord * 3.4) * cos(rayCoord * 1.6 + f32(k) * 0.7)), 1.7);
                let dust = 0.65 + 0.35 * noise2(vec2f(sp.x * 0.8 + 0.18 * sin(t), sp.y * 0.65 - 0.14 * cos(t)));
                shaftAcc += vec3f(0.92, 0.74, 0.44) * wAmt * env * (0.24 + 0.76 * gobo) * dust * rangeFade * 0.12;
            }
        }
        outCol += shaftAcc * sb * (0.45 + 0.75 * mAmt);
    }
    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.45 + 0.14 * sin(t);
    let altY = 1.45 + (sat(uniforms.altitude) - 0.5) * 0.75 + 0.04 * cos(2.0 * t);
    let eye = vec3f(creekCenterX(zScroll) + swayX, altY, 0.0);
    let lookAt = vec3f(creekCenterX(zScroll + 14.0) + swayX * 0.25, 2.85 + (sat(uniforms.altitude) - 0.5) * 0.35, 16.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.86 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(-0.28, 0.54, 0.79));

    var bestT = 36.0;
    var col = evalCanopySky(ray, sunDir, t);

    var waterT = 40.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    let rT = traceRavine(eye, ray, min(waterT + 0.4, 34.0), zScroll);
    if (rT < 34.0 && rT < bestT) {
        bestT = rT;
        col = shadeRavine(eye + ray * rT, ray, zScroll, sunDir);
    }

    if (waterT < bestT && waterT < 34.0) {
        let wp = eye + ray * waterT;
        if (ravineHeight(wp.xz, zScroll) <= 0.02) {
            bestT = waterT;
            col = shadeCreekWater(wp, ray, zScroll, t, sunDir);
        }
    }

    let rwHit = traceRedwoods(eye, ray, min(bestT, 34.0), zScroll, sunDir, false);
    if (rwHit.hit) {
        bestT = rwHit.t;
        col = rwHit.col;
    }

    let trHit = traceTrestle(eye, ray, min(bestT, 34.0), zScroll, sunDir);
    if (trHit.hit) {
        bestT = trHit.t;
        col = trHit.col;
    }

    let fernRes = overlayBankFerns(eye, ray, col, bestT, zScroll, t, sunDir);
    col = fernRes.col;
    bestT = fernRes.depth;
    col = applyForestAtmosphere(eye, ray, col, bestT, zScroll, t, sunDir);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

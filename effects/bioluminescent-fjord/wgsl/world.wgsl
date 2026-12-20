// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    aurora: f32,
    biolum: f32,
    snow: f32,
    ripples: f32,
    stars: f32,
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
    for (var i = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2f(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

fn fbm4(pIn : vec2f) -> f32 {
    var s = 0.0;
    var a = 0.5;
    var p = pIn;
    for (var i = 0; i < 4; i++) {
        s += a * noise2(p);
        p = vec2f(0.80 * p.x + 0.60 * p.y, -0.60 * p.x + 0.80 * p.y) * 2.03 + vec2f(13.7, 9.3);
        a *= 0.5;
    }
    return s;
}

fn ridge1D(x : f32, seed : f32) -> f32 {
    let n0 = 1.0 - abs(noise2(vec2f(x, seed)) * 2.0 - 1.0);
    let n1 = 1.0 - abs(noise2(vec2f(x * 2.15 + 3.7, seed + 5.1)) * 2.0 - 1.0);
    let n2 = 1.0 - abs(noise2(vec2f(x * 4.6 - 1.9, seed + 11.3)) * 2.0 - 1.0);
    return n0 * 0.58 + n1 * 0.28 + n2 * 0.14;
}

fn farPeakHeight(az : f32) -> f32 {
    let notch = 1.0 - 0.52 * exp(-sq((az + 0.055) * 6.5));
    let crag = ridge1D(az * 7.5 + 2.1, 1.7);
    let spire = 0.045 * exp(-sq((az + 0.015) * 14.0)) + 0.038 * exp(-sq((az - 0.14) * 9.5));
    return (0.065 + 0.115 * crag) * notch + spire;
}

fn midPeakHeight(az : f32) -> f32 {
    let valley = smoothstep(0.015, 0.24, abs(az + 0.025));
    let asym = smoothstep(-0.08, 0.28, az) * 0.085 + (1.0 - smoothstep(-0.34, 0.02, az)) * 0.045;
    let crag = ridge1D(az * 9.2 - 3.4, 7.3);
    let shoulder = 0.068 * exp(-sq((az - 0.15) * 7.5)) + 0.052 * exp(-sq((az - 0.30) * 6.5));
    return 0.018 + (0.045 + 0.105 * crag) * valley + asym + shoulder;
}

fn evalArcticSky(rd : vec3f, t : f32, withPeaks : bool) -> vec3f {
    let auAmt = sat(uniforms.aurora);
    let stAmt = sat(uniforms.stars);
    let snAmt = sat(uniforms.snow);

    let up = sat(rd.y);
    let az = atan2(rd.x, max(rd.z, 0.001));

    let horCol = vec3f(0.024, 0.044, 0.082);
    let zenCol = vec3f(0.006, 0.013, 0.034);
    var sky = mix(horCol, zenCol, smoothstep(0.0, 0.58, up));

    if (rd.y > 0.02 && stAmt > 0.01) {
        let sUV = vec2f(az * 78.0, rd.y * 78.0);
        let sCell = floor(sUV);
        let sF = fract(sUV) - vec2f(0.5);
        let sh = hash21(sCell + vec2f(13.7, 29.3));
        if (sh > 0.86) {
            let j = (vec2f(hash21(sCell + vec2f(2.1)), hash21(sCell + vec2f(7.7))) - vec2f(0.5)) * 0.65;
            let d = sF - j;
            let star = exp(-dot(d, d) * 300.0) * (0.58 + 0.42 * sin(t * 2.0 + sh * 40.0));
            let starCol = mix(vec3f(0.76, 0.88, 1.15), vec3f(1.10, 0.96, 0.80), fract(sh * 17.0));
            sky += starCol * star * stAmt * smoothstep(0.02, 0.14, rd.y) * 1.40;
        }
    }

    if (rd.y > 0.03 && auAmt > 0.01) {
        let pSky = rd.xz / max(0.15, rd.y + 0.06);
        var auAcc = vec3f(0.0);
        for (var k = 0; k < 3; k++) {
            let fk = f32(k);
            let phase = t + fk * 2.094;
            let curl = 0.54 * sin(pSky.x * (1.25 + 0.30 * fk) + phase)
                     + 0.30 * sin(pSky.x * (2.65 + 0.35 * fk) - t + fk * 1.7)
                     + 0.14 * cos(pSky.x * 4.4 + phase * 1.0);
            let ribCenter = (1.65 + fk * 0.88) + curl;
            let signedD = pSky.y - ribCenter;
            let sharpEdge = select(exp(-signedD * (1.65 - 0.18 * fk)), exp(signedD * (7.2 - 1.1 * fk)), signedD < 0.0);
            let rimGlow = exp(-sq(signedD * (4.2 - 0.5 * fk)));
            let rayFine = pow(sat(0.5 + 0.5 * sin(pSky.x * (20.0 + fk * 7.0) + curl * 4.8 + 0.65 * sin(t + fk))), 2.1);
            let rayCluster = noise2(vec2f(pSky.x * 5.2 + 0.25 * sin(t), fk * 7.3 + pSky.y * 0.45));
            let rayProfile = (0.28 + 0.72 * rayFine) * (0.45 + 0.55 * rayCluster);
            let elevMask = smoothstep(0.04, 0.19, rd.y) * (1.0 - smoothstep(0.58, 0.90, rd.y));

            let vGrad = sat((rd.y - (0.12 + 0.05 * fk)) / 0.34);
            let lowerGreen = vec3f(0.18, 1.55, 0.68);
            let midMint = vec3f(0.14, 1.05, 0.82);
            let upperViolet = vec3f(0.68, 0.22, 0.86);
            var ribCol = mix(lowerGreen, midMint, smoothstep(0.0, 0.42, vGrad));
            ribCol = mix(ribCol, upperViolet, smoothstep(0.32, 0.92, vGrad));
            ribCol += vec3f(0.24, 0.68, 0.34) * rimGlow * 0.55;

            auAcc += ribCol * (sharpEdge * 0.78 + rimGlow * 0.42) * rayProfile * elevMask * (0.52 - 0.11 * fk);
        }
        let veil = exp(-sq((az - 0.05) * 1.6)) * smoothstep(0.08, 0.34, rd.y) * (1.0 - smoothstep(0.42, 0.78, rd.y));
        auAcc += mix(vec3f(0.03, 0.20, 0.14), vec3f(0.16, 0.06, 0.22), smoothstep(0.18, 0.48, rd.y)) * veil * 0.28;
        sky += auAcc * auAmt * 1.08;
    }

    if (withPeaks) {
        let p0 = farPeakHeight(az);
        if (rd.y < p0) {
            let dAz0 = (farPeakHeight(az + 0.008) - farPeakHeight(az - 0.008)) * 32.0;
            let relY0 = sat((p0 - rd.y) / max(0.02, p0));
            let couloir0 = fbm4(vec2f(az * 34.0 + relY0 * 3.2, rd.y * 58.0));
            let gully0 = 1.0 - abs(noise2(vec2f(az * 46.0 - relY0 * 4.5, rd.y * 42.0)) * 2.0 - 1.0);
            let litFace0 = sat(0.48 - dAz0 * 0.45 + (couloir0 - 0.5) * 0.55);
            let snowC0 = smoothstep(0.34, 0.68, litFace0 * 0.72 + gully0 * 0.28 + (0.20 - relY0 * 0.18)) * snAmt;
            let rock0 = mix(vec3f(0.018, 0.028, 0.044), vec3f(0.062, 0.078, 0.102), couloir0);
            let snowCol0 = mix(vec3f(0.16, 0.23, 0.31), vec3f(0.44, 0.54, 0.64), litFace0);
            var mCol = mix(rock0, snowCol0, snowC0);
            mCol += vec3f(0.03, 0.15, 0.11) * auAmt * (0.18 + 0.35 * litFace0);
            let baseMist0 = 1.0 - smoothstep(0.0, 0.055, rd.y);
            mCol = mix(mCol, vec3f(0.020, 0.034, 0.054), baseMist0 * 0.78);
            sky = mix(sky, mCol, 1.0 - smoothstep(p0 - 0.003, p0, rd.y));
        }

        let p1 = midPeakHeight(az);
        if (rd.y < p1) {
            let dAz1 = (midPeakHeight(az + 0.007) - midPeakHeight(az - 0.007)) * 30.0;
            let relY1 = sat((p1 - rd.y) / max(0.02, p1));
            let crag1 = fbm4(vec2f(az * 42.0 - relY1 * 2.8, rd.y * 74.0));
            let ledge1 = 1.0 - abs(noise2(vec2f(az * 58.0 + crag1 * 2.0, rd.y * 85.0)) * 2.0 - 1.0);
            let litFace1 = sat(0.42 - dAz1 * 0.42 + (crag1 - 0.48) * 0.62);
            let snowL1 = smoothstep(0.42, 0.72, litFace1 * 0.68 + ledge1 * 0.34 - relY1 * 0.12) * snAmt;
            let rock1 = mix(vec3f(0.010, 0.016, 0.026), vec3f(0.048, 0.060, 0.078), crag1);
            let snowCol1 = mix(vec3f(0.13, 0.19, 0.26), vec3f(0.38, 0.47, 0.56), litFace1);
            var nearM = mix(rock1, snowCol1, snowL1);
            nearM += vec3f(0.02, 0.12, 0.09) * auAmt * (0.15 + 0.30 * litFace1);
            let troughShadow = 1.0 - smoothstep(0.0, 0.038, rd.y);
            nearM = mix(nearM, vec3f(0.010, 0.018, 0.030), troughShadow * 0.85);
            sky = mix(sky, nearM, 1.0 - smoothstep(p1 - 0.0025, p1, rd.y));
        }
    }
    return sky;
}

fn fjordCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

fn evalFjordHeight(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let lx = abs(xz.x - fjordCenterX(pzLin));
    let wallDist = max(0.0, lx - 4.95);
    let talus = smoothstep(0.0, 2.3, wallDist) * 1.10;
    let steepClimb = pow(max(0.0, wallDist - 0.48), 1.18) * 1.68;
    let buttress = (0.78 * sin(pzLin * (TAU / 12.0) + 0.5) + 0.42 * cos(pzLin * (TAU / 6.0) - 0.8)) * smoothstep(0.7, 3.8, wallDist);
    let ledge = 0.44 * sin(wallDist * 2.1 + 0.8 * sin(pzLin * (TAU / 12.0))) * smoothstep(0.4, 3.4, wallDist);
    let crag = (noise2Z(vec2f(xz.x * 0.5, pzLin * 0.5), 12.0) - 0.44) * 2.15 * smoothstep(0.2, 2.2, wallDist);
    let fineCrag = (noise2Z(vec2f(xz.x * 1.5, pzLin * 1.5), 36.0) - 0.5) * 0.52 * smoothstep(0.15, 1.4, wallDist);
    return -0.24 + talus + steepClimb + buttress + ledge + crag + fineCrag;
}

fn traceCliffs(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32, isRefl : bool) -> f32 {
    if (ray.y > 0.68) {
        return maxDist;
    }
    var tm = select(0.75, 0.45, isRefl);
    var lastT = tm;
    let maxS = select(42, 28, isRefl);
    let stepScale = 0.22;
    let stepMin = select(0.08, 0.09, isRefl);
    for (var i = 0; i < 42; i++) {
        if (i >= maxS || tm > maxDist) { break; }
        let p = eye + ray * tm;
        if (tm > 14.0 && p.y > 22.0 && ray.y > 0.14) { break; }
        let pzLin = p.z + zScroll;
        let lx = abs(p.x - fjordCenterX(pzLin));
        let h = evalFjordHeight(p.xz, zScroll);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b = 0; b < 4; b++) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= evalFjordHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        if (lx < 4.55) {
            let toBank = max(0.20, (4.75 - lx) * select(0.65, 0.48, isRefl));
            let hGap = max(0.12, (p.y - h) * select(0.35, 0.28, isRefl));
            tm += max(toBank, hGap) + 0.022 * tm;
        } else {
            tm += max(stepMin, (p.y - h) * stepScale + 0.018 * tm);
        }
    }
    return maxDist;
}

fn shadeCliff(p : vec3f, ray : vec3f, zScroll : f32, t : f32, isRefl : bool) -> vec3f {
    let pzLin = p.z + zScroll;
    let auAmt = sat(uniforms.aurora);
    let snAmt = sat(uniforms.snow);

    let e = select(0.07, 0.15, isRefl);
    let hL = evalFjordHeight(p.xz - vec2f(e, 0.0), zScroll);
    let hR = evalFjordHeight(p.xz + vec2f(e, 0.0), zScroll);
    let hD = evalFjordHeight(p.xz - vec2f(0.0, e), zScroll);
    let hU = evalFjordHeight(p.xz + vec2f(0.0, e), zScroll);
    let nGeom = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));
    var n = nGeom;

    let warp = select(fbm3Z(vec2f(p.y * 0.85 + p.x * 0.30, pzLin * 0.5), 12.0), 0.5, isRefl);
    let strata = select(fbm3Z(vec2f(p.y * 2.8 - p.x * 0.55 + warp * 1.4, pzLin * 1.5), 36.0), noise2Z(vec2f(p.y * 2.4, pzLin * 1.0), 24.0), isRefl);
    let fissure = select(fbm3Z(vec2f(p.y * 1.2 + p.x * 0.9, pzLin * 3.0), 72.0), 0.5, isRefl);
    let grit = select(noise2Z(vec2f(p.y * 9.5 + p.x * 5.0, pzLin * 6.0), 144.0), 0.5, isRefl);
    let microGrit = select(noise2Z(vec2f(p.y * 19.0 - p.x * 7.5, pzLin * 12.0), 288.0), 0.5, isRefl);
    let chipRaw = select(noise2Z(vec2f(p.y * 32.0 + p.x * 18.0 + strata * 2.5, pzLin * 18.0), 432.0), 0.5, isRefl);
    let chipFacet = abs(chipRaw * 2.0 - 1.0);
    let sharpBreak = smoothstep(0.28, 0.72, chipFacet);

    let crackMask = smoothstep(0.18, 0.44, strata) * smoothstep(0.16, 0.42, fissure);
    if (!isRefl) {
        let dStrata = (strata - 0.5) * 0.74;
        let dFiss = (fissure - 0.5) * 0.62;
        let dChip = (chipRaw - 0.5) * 0.52 + (sharpBreak - 0.5) * 0.36;
        let dGrit = (grit - 0.5) * 0.32 + (microGrit - 0.5) * 0.24;
        n = normalize(n + vec3f(dFiss + dChip * 0.75 + dGrit * 0.6, dStrata + dChip * 0.65 + dGrit * 0.5, (warp - 0.5) * 0.38 + dChip * 0.55 + dGrit));
    }

    let rockTone = sat(strata * 0.34 + fissure * 0.20 + grit * 0.16 + microGrit * 0.14 + sharpBreak * 0.16);
    let edgeWear = smoothstep(0.55, 0.84, sharpBreak * 0.55 + strata * 0.45) * smoothstep(0.18, 0.68, abs(n.x));
    let darkBasalt = vec3f(0.007, 0.010, 0.014);
    let slateRock = vec3f(0.072, 0.080, 0.090);
    var granite = mix(darkBasalt, slateRock, rockTone) * (0.34 + 0.66 * crackMask);
    granite += vec3f(0.048, 0.054, 0.064) * edgeWear;

    let snowBreak = smoothstep(0.30, 0.62, chipFacet * 0.52 + microGrit * 0.48);
    let shelfSnow = smoothstep(0.47, 0.58, nGeom.y + (strata - 0.50) * 0.28 + (chipRaw - 0.5) * 0.22) * (0.35 + 0.65 * snowBreak) * snAmt;
    let screeSnow = (1.0 - smoothstep(0.12, 2.7, p.y)) * smoothstep(0.30, 0.48, nGeom.y + (grit - 0.48) * 0.24) * smoothstep(0.38, 0.60, warp * 0.45 + microGrit * 0.30 + chipFacet * 0.25) * snAmt * 0.90;
    let highDust = smoothstep(7.5, 13.5, p.y) * smoothstep(0.34, 0.52, nGeom.y + (strata - 0.48) * 0.25) * snowBreak * snAmt * 0.72;
    let snowMask = sat(max(max(shelfSnow, screeSnow), highDust));
    let snowCol = mix(vec3f(0.32, 0.40, 0.48), vec3f(0.68, 0.75, 0.82), sat(0.35 + 0.65 * sharpBreak));
    var baseCol = mix(granite, snowCol, snowMask);

    let wfZ = wrapMod(pzLin - 9.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    let wfWidth = 0.22 + 0.08 * sin(p.y * 0.9 + warp * 4.5);
    let wfMask = exp(-sq(wfZ / max(0.09, wfWidth))) * smoothstep(0.0, 0.65, p.y) * (1.0 - smoothstep(10.0, 14.0, p.y));
    let wfStream = 0.55 + 0.45 * sin(p.y * 6.2 + t * 2.0 + grit * 6.0);
    let wfCol = vec3f(0.48, 0.58, 0.68) * wfStream + vec3f(0.06, 0.24, 0.18) * auAmt;
    baseCol = mix(baseCol, wfCol, sat(wfMask * 0.88));

    let moonDir = normalize(vec3f(-0.32, 0.76, 0.56));
    let diff = sat(dot(n, moonDir));
    let rim = pow(1.0 - sat(dot(n, -ray)), 3.8) * (0.25 + 0.75 * sat(n.y + 0.35));
    let moonKey = vec3f(0.32, 0.39, 0.49) * diff * (0.48 + 0.52 * crackMask);
    let starAmb = vec3f(0.09, 0.13, 0.21) * (0.22 + 0.78 * sat(n.y * 0.5 + 0.5)) * (0.48 + 0.52 * crackMask);
    let auLight = mix(vec3f(0.04, 0.28, 0.19), vec3f(0.16, 0.10, 0.28), sat(p.y / 14.0)) * (0.20 + 0.80 * sat(n.y * 0.5 + 0.5)) * auAmt;
    let waterBounce = exp(-max(0.0, p.y) * 0.95) * sat(uniforms.biolum);
    let bioBounce = vec3f(0.02, 0.28, 0.44) * waterBounce * 0.26;

    var lit = baseCol * (moonKey + starAmb + auLight + bioBounce);
    lit += vec3f(0.04, 0.08, 0.11) * rim * (0.35 + 0.65 * auAmt) * (1.0 - snowMask * 0.6);
    return lit;
}

fn shadeFjordWater(p : vec3f, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let nearBoost = 1.0 + 0.85 * exp(-p.z * 0.14);
    let ripAmp = (0.014 + 0.036 * sat(uniforms.ripples)) * nearBoost;
    let bioAmt = sat(uniforms.biolum);
    let cx = fjordCenterX(pzLin);

    let w1 = sin(pzLin * (TAU / 4.0) - t * 2.0 + sin(p.x * 1.1)) * 0.45;
    let w2 = noise2Z(vec2f(p.x * 2.0 + 0.22 * cos(t), pzLin * 2.0), 48.0) - 0.5;
    let w3 = noise2Z(vec2f(p.x * 5.2 - 0.28 * sin(t), pzLin * 4.0), 96.0) - 0.5;
    let w4 = noise2Z(vec2f(p.x * 11.0 + 0.18 * sin(t), pzLin * 8.0), 192.0) - 0.5;
    let wn = normalize(vec3f((w2 * 0.42 + w3 * 0.36 + w4 * 0.22) * ripAmp * 0.78, 1.0, (w1 * 0.40 + w2 * 0.52 + w3 * 0.45 + w4 * 0.32) * ripAmp * 1.50));

    var bounce = reflect(ray, wn);
    bounce.y = max(0.012, bounce.y);
    bounce = normalize(bounce);

    let skyRefl = evalArcticSky(bounce, t, true);
    var reflCol = skyRefl;
    let rT = traceCliffs(p + vec3f(0.0, 0.02, 0.0), bounce, 44.0, zScroll, true);
    if (rT < 44.0) {
        let hitP = p + bounce * rT;
        let cliffRefl = shadeCliff(hitP, bounce, zScroll, t, true);
        let hAbove = evalFjordHeight(hitP.xz + bounce.xz * 0.45, zScroll) - (hitP.y + bounce.y * 0.45);
        let crestSoft = smoothstep(-0.35, 1.15, hAbove);
        let distFade = 1.0 - smoothstep(22.0, 41.0, rT);
        let slopeRough = 1.0 - sat((abs(wn.x) + abs(wn.z)) * 3.8);
        let reflConf = sat(crestSoft * distFade * (0.45 + 0.55 * slopeRough));
        reflCol = mix(skyRefl * 0.82, cliffRefl, reflConf);
    }

    let deepAbyss = vec3f(0.004, 0.010, 0.018);
    let fres = mix(0.20, 0.94, pow(1.0 - sat(dot(wn, -ray)), 2.5));
    var col = mix(deepAbyss, reflCol * 0.92, fres);

    if (bioAmt > 0.01) {
        let wakeCurve = cx + 0.72 * sin(pzLin * (TAU / PERIOD_Z) * 2.0 + 0.8) + 0.28 * cos(pzLin * (TAU / 8.0));
        let dWake = abs(p.x - wakeCurve);
        let swirl1 = fbm3Z(vec2f((p.x - wakeCurve) * 2.4 + 0.32 * sin(t), pzLin * 1.5), 36.0);
        let swirl2 = noise2Z(vec2f(p.x * 6.0 + swirl1 * 2.6, pzLin * 4.0), 96.0);
        let filament = pow(1.0 - sat(abs(swirl1 - 0.50) * 4.8), 3.4) * (0.45 + 0.55 * swirl2);
        let wakeEnv = exp(-sq(dWake / (0.44 + 0.025 * p.z))) * exp(-p.z * 0.028);
        let shoreDist = abs(abs(p.x - cx) - 4.75);
        let shoreGlow = exp(-shoreDist * 3.4) * pow(sat(swirl2), 3.2) * exp(-p.z * 0.045) * 0.35;
        let microSpark = smoothstep(0.80, 0.96, noise2Z(vec2f(p.x * 16.0 + 0.25 * cos(t), pzLin * 14.0), 336.0)) * wakeEnv;

        let bioIntensity = (wakeEnv * (0.06 + 1.45 * filament) + shoreGlow + microSpark * 0.95) * bioAmt;
        let bioCol = mix(vec3f(0.02, 0.52, 1.25), vec3f(0.24, 1.55, 2.20), sat(filament + microSpark));
        col += bioCol * bioIntensity * 0.95;
    }

    return col;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let dShift = (sat(uniforms.drift) - 0.5) * 1.6 + 0.14 * sin(t);
    let eye = vec3f(fjordCenterX(zScroll) * 0.35 + dShift, 1.05 + (sat(uniforms.altitude) - 0.5) * 0.65 + 0.04 * cos(2.0 * t), 0.0);
    let lookAt = vec3f(fjordCenterX(zScroll + 16.0) * 0.30 + dShift * 0.25, 2.35 + (sat(uniforms.altitude) - 0.5) * 0.35, 20.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    var waterT = 66.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    let maxT = min(waterT + 0.1, 58.0);
    let cliffT = traceCliffs(eye, ray, maxT, zScroll, false);

    let skyCol = evalArcticSky(ray, t, true);
    var col = skyCol;
    var depth = 66.0;

    if (cliffT < maxT && cliffT < waterT) {
        depth = cliffT;
        var cliffCol = shadeCliff(eye + ray * cliffT, ray, zScroll, t, false);
        let haze = 1.0 - exp(-max(0.0, depth - 10.0) * 0.020);
        let hazeCol = vec3f(0.016, 0.036, 0.060) + vec3f(0.014, 0.060, 0.050) * sat(uniforms.aurora);
        cliffCol = mix(cliffCol, hazeCol, haze * 0.62);
        let farFade = smoothstep(42.0, 57.5, cliffT);
        col = mix(cliffCol, skyCol, farFade);
    } else if (waterT < 58.0) {
        depth = waterT;
        var watCol = shadeFjordWater(eye + ray * waterT, ray, zScroll, t);
        let haze = 1.0 - exp(-max(0.0, depth - 12.0) * 0.022);
        let hazeCol = vec3f(0.014, 0.030, 0.052) + vec3f(0.010, 0.048, 0.042) * sat(uniforms.aurora);
        watCol = mix(watCol, hazeCol, haze * 0.68);
        let farWatFade = smoothstep(46.0, 57.8, waterT);
        col = mix(watCol, skyCol, farWatFade);
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

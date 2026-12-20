// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution : vec2f,
    time : f32,
    travel : f32,
    drift : f32,
    altitude : f32,
    lavender : f32,
    sunlight : f32,
    breeze : f32,
    haze : f32,
    warmth : f32,
    _pad : f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;
const ROW_W : f32 = 0.82;

fn sat(x : f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x : f32) -> f32 { return x * x; }
fn wrapMod(x : f32, m : f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p : vec2f) -> f32 {
    var p3 = fract(vec3f(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, vec3f(p3.y, p3.z, p3.x) + vec3f(33.33));
    return fract((p3.x + p3.y) * p3.z);
}

fn noise2(p : vec2f) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let uu = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2f(1.0, 0.0)), uu.x),
        mix(hash21(i + vec2f(0.0, 1.0)), hash21(i + vec2f(1.0, 1.0)), uu.x),
        uu.y
    );
}

fn noise2Z(p : vec2f, repY : f32) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let uu = f * f * (vec2f(3.0) - 2.0 * f);
    let y0 = wrapMod(i.y, repY);
    let y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2f(i.x, y0)), hash21(vec2f(i.x + 1.0, y0)), uu.x),
        mix(hash21(vec2f(i.x, y1)), hash21(vec2f(i.x + 1.0, y1)), uu.x),
        uu.y
    );
}

fn fbm3Z(p : vec2f, repY : f32) -> f32 {
    var v = 0.0;
    var a = 0.52;
    var q = p;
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
    var s = 0.0;
    var a = 0.5;
    var p = pIn;
    for (var i : i32 = 0; i < 4; i = i + 1) {
        s += a * noise2(p);
        p = vec2f(0.80 * p.x + 0.60 * p.y, -0.60 * p.x + 0.80 * p.y) * 2.03 + vec2f(13.7, 9.3);
        a *= 0.5;
    }
    return s;
}

fn sdBox(p : vec3f, b : vec3f) -> f32 {
    let q = abs(p) - b;
    return length(max(q, vec3f(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

fn rowCurveX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 1.35 * sin(a) + 0.48 * cos(2.0 * a + 0.5);
}

fn hillBaseY(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let a = pzLin * (TAU / PERIOD_Z);
    let swellX = 0.65 * sin(xz.x * 0.14 + 0.45) + 0.42 * cos(xz.x * 0.24 - a);
    let swellZ = 0.55 * sin(a - 0.3) + 0.24 * cos(2.0 * a + 0.6);
    let plateau = 0.38 * smoothstep(-2.0, 6.0, xz.x);
    return swellX + swellZ + plateau;
}

fn lavenderGround(xz : vec2f, zScroll : f32, t : f32) -> vec2f {
    let pzLin = xz.y + zScroll;
    let baseH = hillBaseY(xz, zScroll);
    let uRow = (xz.x - rowCurveX(pzLin)) / ROW_W;
    let rF = fract(uRow) - 0.5;
    let sway = 0.028 * sat(uniforms.breeze) * sin(t + pzLin * (TAU / 4.0) + floor(uRow) * 1.3);
    let dRow = abs(rF - sway);
    let pzFarm = wrapMod(pzLin - 14.0, PERIOD_Z) - 0.5 * PERIOD_Z;
    let dFarm = length(vec2f((xz.x - 6.6) * 0.55, pzFarm * 0.48));
    let farmClear = mix(smoothstep(1.05, 1.85, dFarm), 1.0, smoothstep(24.5, 30.5, xz.y));

    let bushEnv = sqrt(max(0.0, 1.0 - sq(sat(dRow / 0.385)))) * farmClear;
    let farSmooth = smoothstep(14.0, 28.0, max(0.0, xz.y));
    let geomEnv = mix(bushEnv, 0.58 * farmClear, farSmooth);
    let fluff = noise2Z(vec2f(xz.x * 11.0, pzLin * 10.0), 240.0);
    let hedgeH = (0.30 + 0.10 * sat(uniforms.lavender)) * geomEnv * (0.84 + 0.28 * mix(fluff, 0.5, farSmooth));
    return vec2f(baseH + hedgeH, bushEnv);
}

fn sdSegment(p : vec3f, a : vec3f, b : vec3f, ra : f32, rb : f32) -> f32 {
    let pa = p - a;
    let ba = b - a;
    let h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

fn mapFarmstead(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let pzFarm = wrapMod(pzLin - 14.0, PERIOD_Z) - 0.5 * PERIOD_Z;
    let fx = p.x - 6.6;
    if (abs(fx) > 4.4 || abs(pzFarm) > 4.4) {
        return vec2f(max(abs(fx) - 4.0, abs(pzFarm) - 4.0) + 0.4, 1.0);
    }

    let baseY = hillBaseY(vec2f(6.6, pzLin - pzFarm), 0.0);
    let q = vec3f(fx, p.y - baseY, pzFarm);

    let dMain = sdBox(q - vec3f(0.0, 0.66, 0.0), vec3f(1.15, 1.24, 0.72));
    let dWing = sdBox(q - vec3f(-1.32, 0.30, 0.12), vec3f(0.58, 0.84, 0.56));
    let dChim = sdBox(q - vec3f(0.62, 2.28, -0.10), vec3f(0.13, 0.42, 0.13));
    let dWall = min(min(dMain, dWing), dChim);

    let roofY1 = 1.92 + 0.34 * max(0.0, 1.0 - abs(q.z) / 0.86);
    let dRoof1 = max(sdBox(q - vec3f(0.0, 2.02, 0.0), vec3f(1.28, 0.36, 0.90)), q.y - roofY1);
    let dRidge1 = sdBox(q - vec3f(0.0, 2.27, 0.0), vec3f(1.28, 0.045, 0.065));
    let roofY2 = 1.14 + 0.22 * max(0.0, 1.0 - abs(q.z - 0.12) / 0.68);
    let dRoof2 = max(sdBox(q - vec3f(-1.32, 1.22, 0.12), vec3f(0.70, 0.24, 0.70)), q.y - roofY2);
    let dRoof = min(min(dRoof1, dRidge1), dRoof2);

    let erCoarse = (noise2(vec2f(q.x * 3.8 + q.z * 2.7, q.y * 4.4 - q.x * 1.6)) - 0.5) * 0.26
                 + (noise2(vec2f(q.z * 4.2 - q.y * 2.2, q.x * 3.6 + q.y * 2.5)) - 0.5) * 0.18;
    let erFine = (1.0 - abs(noise2(vec2f(q.x * 11.5 - q.z * 8.5, q.y * 12.0 + q.x * 5.0)) * 2.0 - 1.0) - 0.5) * 0.14;
    let foliageChip = max(0.0, erCoarse + erFine + 0.09);

    let hC1 = sat(q.y / 3.45);
    let c1v = vec2f(q.x + 2.08 + 0.05 * sin(q.y * 1.4), q.z + 0.35);
    let c1Ang = atan2(c1v.y, c1v.x);
    let c1Flute = 0.042 * sin(c1Ang * 7.0 + q.y * 4.2) + erFine * 0.42;
    let dCyp1 = max(length(c1v) - (0.29 * sin(hC1 * PI) * (1.0 - 0.34 * hC1) + 0.045 + c1Flute), max(-0.2 - q.y, q.y - 3.45)) * 0.80;

    let hC2 = sat(q.y / 3.72);
    let c2v = vec2f(q.x - 1.55 - 0.04 * cos(q.y * 1.3), q.z - 0.28);
    let c2Ang = atan2(c2v.y, c2v.x);
    let c2Flute = 0.040 * sin(c2Ang * 6.0 - q.y * 4.6) + erFine * 0.40;
    let dCyp2 = max(length(c2v) - (0.27 * sin(hC2 * PI) * (1.0 - 0.34 * hC2) + 0.042 + c2Flute), max(-0.2 - q.y, q.y - 3.72)) * 0.80;

    let trBase = vec3f(2.68, -0.20, 0.14);
    let trFork = vec3f(2.58, 0.94, 0.10);
    let dBark = min(
        sdSegment(q, trBase, trFork, 0.16, 0.115),
        min(
            sdSegment(q, trFork, vec3f(2.08, 1.56, 0.24), 0.095, 0.048),
            min(
                sdSegment(q, trFork, vec3f(3.14, 1.66, -0.02), 0.090, 0.045),
                sdSegment(q, trFork, vec3f(2.56, 1.88, 0.08), 0.082, 0.040)
            )
        )
    );

    let dOakA = length(vec3f((q.x - 2.08) * 1.05, (q.y - 1.72) * 1.32, (q.z - 0.24) * 1.05)) - 0.62 + foliageChip;
    let dOakB = length(vec3f((q.x - 3.12) * 0.96, (q.y - 1.86) * 1.24, (q.z + 0.04) * 0.98)) - 0.68 + foliageChip * 1.08;
    let dOakC = length(vec3f((q.x - 2.56) * 0.92, (q.y - 2.18) * 1.28, (q.z - 0.08) * 0.95)) - 0.64 + foliageChip * 0.95;
    let dOakD = length(vec3f((q.x - 2.78) * 1.12, (q.y - 1.52) * 1.42, (q.z - 0.34) * 1.12)) - 0.46 + foliageChip * 0.85;
    let dShrub = length(vec3f((q.x + 2.15) * 1.15, (q.y - 0.34) * 1.48, (q.z - 0.16) * 1.15)) - 0.38 + foliageChip * 0.65;
    let dOakCrown = min(min(min(dOakA, dOakB), min(dOakC, dOakD)), dShrub) * 0.68;
    let dFoliage = min(min(dCyp1, dCyp2), dOakCrown);

    var best = vec2f(dWall, 1.0);
    if (dRoof < best.x) { best = vec2f(dRoof, 2.0); }
    if (dFoliage < best.x) { best = vec2f(dFoliage, 3.0); }
    if (dBark < best.x) { best = vec2f(dBark, 4.0); }
    return best;
}

fn evalProvenceSky(rd : vec3f, sunDir : vec3f) -> vec3f {
    let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);
    let hzAmt = sat(uniforms.haze);
    let up = sat(rd.y);
    let az = atan2(rd.x, max(rd.z, 0.001));
    let cosTheta = dot(rd, sunDir);
    let sunDot = sat(cosTheta);

    let g = 0.68;
    let hg = (1.0 - g * g) / (4.0 * PI * pow(max(1e-4, 1.0 + g * g - 2.0 * g * cosTheta), 1.5));
    let mieGlow = sat(hg * 0.24) * exp(-up * 4.5);

    let zenCol = vec3f(0.14, 0.22, 0.44);
    let midCol = mix(vec3f(0.36, 0.33, 0.48), vec3f(0.72, 0.49, 0.38) * sunAmt, sat(pow(max(1e-4, sunDot), 1.35) * 0.72 + 0.14));
    let horCol = mix(vec3f(0.50, 0.43, 0.48), vec3f(0.84, 0.57, 0.35) * sunAmt, sat(pow(max(1e-4, sunDot), 1.15) * 0.84 + 0.18));
    var sky = mix(horCol, midCol, smoothstep(0.0, 0.22, up));
    sky = mix(sky, zenCol, smoothstep(0.16, 0.58, up));
    sky += vec3f(0.92, 0.62, 0.34) * (mieGlow * 0.55 + pow(max(1e-4, sunDot), 8.0) * 0.22) * sunAmt;

    if (rd.y > 0.012) {
        let cUV = rd.xz / (rd.y + 0.16);
        let sunStep = sunDir.xz * 0.16;
        let cir = fbm4(cUV * vec2f(0.32, 0.95) + vec2f(3.1, -1.2));
        let cirMask = smoothstep(0.46, 0.80, cir) * smoothstep(0.06, 0.26, up) * (1.0 - smoothstep(0.48, 0.85, up));
        let cirCol = mix(vec3f(0.42, 0.36, 0.48), vec3f(0.92, 0.68, 0.48) * sunAmt, sat(0.25 + 0.75 * sunDot));
        sky = mix(sky, cirCol, cirMask * 0.38);

        let cBase1 = fbm4(cUV * vec2f(0.46, 0.74) + vec2f(1.1, 0.7));
        let cDet1 = fbm4(cUV * vec2f(1.32, 1.64) + vec2f(cBase1 * 1.15, -0.55));
        let dens = smoothstep(0.40, 0.78, cBase1 * 0.58 + cDet1 * 0.42);
        let cBaseSun = fbm4((cUV + sunStep) * vec2f(0.46, 0.74) + vec2f(1.1, 0.7));
        let cDetSun = fbm4((cUV + sunStep) * vec2f(1.32, 1.64) + vec2f(cBaseSun * 1.15, -0.55));
        let sunOccl = smoothstep(0.38, 0.80, cBaseSun * 0.58 + cDetSun * 0.42);
        let directLit = exp(-sunOccl * 2.15);
        let rimGlow = (1.0 - smoothstep(0.18, 0.72, dens)) * (0.35 + 0.65 * pow(max(1e-4, sunDot), 1.8));
        let cloudFade = smoothstep(0.015, 0.10, up) * (1.0 - smoothstep(0.38, 0.74, up));
        let alpha = sat(dens * cloudFade * 0.88);

        let clShadow = vec3f(0.22, 0.20, 0.34);
        let clMid = vec3f(0.58, 0.38, 0.40) * sunAmt;
        let clSunRim = vec3f(0.96, 0.66, 0.42) * sunAmt;
        var clCol = mix(clShadow, clMid, sat(0.24 + 0.76 * directLit));
        clCol = mix(clCol, clSunRim, sat(directLit * (0.42 + 0.58 * sunDot) + rimGlow * 0.65));
        clCol += vec3f(0.88, 0.58, 0.32) * mieGlow * (0.35 + 0.65 * (1.0 - dens)) * sunAmt * 0.55;
        sky = mix(sky, clCol, alpha);
    }

    let farRidge = 0.056 + 0.022 * sin(az * 3.1 + 0.8) + 0.014 * cos(az * 6.4 - 0.9) + 0.014 * fbm4(vec2f(az * 11.0, 2.1));
    if (rd.y < farRidge) {
        let aa1 = 1.0 - smoothstep(farRidge - 0.0024, farRidge, rd.y);
        let ridgeFar = mix(vec3f(0.28, 0.31, 0.46), vec3f(0.74, 0.54, 0.44) * sunAmt, sat(pow(max(1e-4, sunDot), 1.35) * 0.65 + 0.25 * hzAmt));
        sky = mix(sky, ridgeFar, aa1 * 0.84);
    }

    let hedgeCanopy = 0.011 * smoothstep(0.34, 0.82, fbm4(vec2f(az * 34.0 + 1.2, 4.1))) * smoothstep(-0.85, 0.35, -az);
    let nearRidge = 0.036 + 0.026 * sin(az * 3.8 + 0.9) + 0.011 * fbm4(vec2f(az * 22.0, 5.4)) + hedgeCanopy;
    if (rd.y < nearRidge) {
        let aa2 = 1.0 - smoothstep(nearRidge - 0.0020, nearRidge, rd.y);
        let woodTex = fbm4(vec2f(az * 54.0, rd.y * 62.0));
        let isHedge = smoothstep(nearRidge - hedgeCanopy - 0.008, nearRidge - 0.001, rd.y);
        var treeHill = mix(vec3f(0.055, 0.082, 0.036), vec3f(0.21, 0.19, 0.082) * sunAmt, woodTex);
        treeHill = mix(treeHill, vec3f(0.038, 0.064, 0.024) * (0.75 + 0.55 * woodTex), isHedge * 0.68);
        treeHill = mix(treeHill, mix(vec3f(0.34, 0.32, 0.44), vec3f(0.82, 0.62, 0.44) * sunAmt, pow(max(1e-4, sunDot), 1.4)), 0.30 + 0.32 * hzAmt);
        sky = mix(sky, treeHill, aa2);
    }
    return sky;
}

fn traceField(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32, t : f32) -> f32 {
    if (ray.y > 0.18) { return maxDist; }
    var tm = 0.25;
    var lastT = tm;
    for (var i : i32 = 0; i < 96; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        if (p.y > 4.2 && ray.y > 0.0) { return maxDist; }
        let h = lavenderGround(p.xz, zScroll, t).x;
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 5; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= lavenderGround(pm.xz, zScroll, t).x) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.020, (p.y - h) * 0.32 + 0.013 * tm);
    }
    return maxDist;
}

fn shadeField(p : vec3f, eye : vec3f, ray : vec3f, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let lavBoost = 0.55 + 0.72 * sat(uniforms.lavender);
    let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);
    let dist = length(p - eye);
    let distAtten = exp(-dist * 0.11);

    let e = 0.042;
    let gC = lavenderGround(p.xz, zScroll, t);
    let hL = lavenderGround(p.xz - vec2f(e, 0.0), zScroll, t).x;
    let hR = lavenderGround(p.xz + vec2f(e, 0.0), zScroll, t).x;
    let hD = lavenderGround(p.xz - vec2f(0.0, e), zScroll, t).x;
    let hU = lavenderGround(p.xz + vec2f(0.0, e), zScroll, t).x;
    let nBase = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    let bushMask = gC.y;
    let spikeA = noise2Z(vec2f(p.x * 22.0, pzLin * 20.0), 480.0);
    let spikeB = noise2Z(vec2f(p.x * 56.0 + spikeA * 2.2, pzLin * 52.0), 1248.0);
    let micro = mix(0.50, spikeA * 0.52 + spikeB * 0.48, distAtten);
    let crevice = mix(0.72, 0.38 + 0.62 * smoothstep(0.16, 0.76, spikeA * 0.5 + spikeB * 0.5), distAtten);

    let soilDark = vec3f(0.068, 0.044, 0.024);
    let soilWarm = vec3f(0.21, 0.145, 0.082);
    var soilCol = mix(soilDark, soilWarm, sat(spikeA * 0.6 + spikeB * 0.4));
    let clast = smoothstep(0.76, 0.94, noise2Z(vec2f(p.x * 38.0 + spikeA * 2.0, pzLin * 36.0), 864.0)) * distAtten;
    soilCol = mix(soilCol, vec3f(0.42, 0.36, 0.28), clast * 0.56);
    let furrowAO = mix(0.44, 1.0, 1.0 - smoothstep(0.0, 0.26, bushMask));
    soilCol *= furrowAO;

    let stemSage = vec3f(0.045, 0.076, 0.042);
    let deepViolet = vec3f(0.085, 0.044, 0.21) * lavBoost;
    let midLavender = vec3f(0.26, 0.135, 0.44) * lavBoost;
    let warmBloom = vec3f(0.40, 0.22, 0.54) * lavBoost;

    let crownTop = smoothstep(0.22, 0.80, bushMask);
    let baseAO = mix(0.34, 1.0, smoothstep(0.04, 0.44, bushMask));
    var bushCol = mix(stemSage, deepViolet, sat(0.18 + 0.82 * crownTop));
    bushCol = mix(bushCol, midLavender, sat(crownTop * (0.30 + 0.70 * micro)));
    bushCol = mix(bushCol, warmBloom, sat(crownTop * smoothstep(0.54, 0.86, spikeA * 0.55 + spikeB * 0.45) * 0.56));
    bushCol *= crevice * baseAO;

    let albedo = mix(soilCol, bushCol, smoothstep(0.06, 0.28, bushMask));
    let n = normalize(nBase + vec3f((spikeB - 0.5) * 0.46, 0.0, (spikeA - 0.5) * 0.46) * distAtten);

    let ndl = sat(dot(n, sunDir));
    let wrapSun = sat(dot(n, sunDir) * 0.65 + 0.35);
    let grazeSlope = smoothstep(-0.15, 0.55, -nBase.x) * crownTop;
    let warmEdge = crownTop * pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 2.5) * smoothstep(-0.2, 0.8, dot(ray, sunDir));
    let skyAmb = mix(vec3f(0.095, 0.105, 0.205), vec3f(0.22, 0.20, 0.32), sat(n.y * 0.5 + 0.5));
    let sunLit = vec3f(1.36, 0.92, 0.50) * mix(ndl, wrapSun, bushMask * 0.40) * sunAmt;
    return albedo * (skyAmb + sunLit) + vec3f(0.84, 0.48, 0.24) * (warmEdge * 0.16 + grazeSlope * 0.12) * sunAmt;
}

fn shadeFarmstead(p : vec3f, nIn : vec3f, matId : f32, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);
    let tex = fbm3Z(vec2f((p.x + p.y) * 3.5, pzLin * 3.0), 72.0);
    let fine = noise2Z(vec2f(p.x * 16.0 + p.y * 12.0, pzLin * 14.0), 336.0);
    var n = nIn;
    var alb : vec3f;
    var shadowMult = 1.0;

    if (matId < 1.5) {
        let pzFarm = wrapMod(pzLin - 14.0, PERIOD_Z) - 0.5 * PERIOD_Z;
        let baseY = hillBaseY(vec2f(6.6, pzLin - pzFarm), 0.0);
        let ly = p.y - baseY;
        let lx = p.x - 6.6;
        let rowIdx = floor(ly * 7.5);
        let rowPar = wrapMod(rowIdx, 2.0);
        let colF = fract((lx + pzFarm) * 3.8 + 0.5 * rowPar);
        let rowF = fract(ly * 7.5);
        let mortar = (1.0 - smoothstep(0.04, 0.14, min(rowF, 1.0 - rowF))) + 0.65 * (1.0 - smoothstep(0.03, 0.11, min(colF, 1.0 - colF)));
        let stoneId = hash21(vec2f(floor((lx + pzFarm) * 3.8 + 0.5 * rowPar), rowIdx));

        alb = mix(vec3f(0.40, 0.30, 0.19), vec3f(0.74, 0.58, 0.38), sat(tex * 0.50 + stoneId * 0.35 + fine * 0.15));
        alb *= (1.0 - sat(mortar) * 0.24);
        n = normalize(nIn + vec3f((fine - 0.5) * 0.22, (rowF - 0.5) * 0.18, (fine - 0.5) * 0.22));

        let wf = abs(fract(lx * 1.15 + 0.22) - 0.5);
        let winY = ((ly > 0.36 && ly < 0.84) || (ly > 1.16 && ly < 1.58));
        let win = (wf < 0.13) && winY && (abs(lx) < 0.94);
        let shutter = (wf >= 0.13 && wf < 0.21) && winY && (abs(lx) < 1.02);
        let sill = (wf < 0.16) && ((abs(ly - 0.34) < 0.045) || (abs(ly - 1.14) < 0.045)) && (abs(lx) < 0.96);
        if (win) { alb = vec3f(0.068, 0.075, 0.088); }
        else if (shutter) { alb = vec3f(0.16, 0.21, 0.23); }
        else if (sill) { alb = vec3f(0.78, 0.69, 0.54); }

        let eaveMain = (1.0 - smoothstep(0.0, 0.24, 1.92 - ly)) * smoothstep(1.62, 1.94, ly) * (1.0 - smoothstep(1.16, 1.24, abs(lx)));
        let eaveWing = (1.0 - smoothstep(0.0, 0.20, 1.14 - ly)) * smoothstep(0.90, 1.16, ly) * smoothstep(-1.94, -1.86, lx) * (1.0 - smoothstep(-0.76, -0.68, lx));
        let eaveAO = 1.0 - 0.62 * sat(max(eaveMain, eaveWing));
        let groundAO = smoothstep(-0.08, 0.32, ly);
        let dapple = 0.72 + 0.34 * smoothstep(0.28, 0.74, noise2(vec2f(lx * 2.2 - ly * 1.4, pzFarm * 2.0 + 3.1)));
        shadowMult = eaveAO * mix(0.68, 1.0, groundAO) * dapple;
    } else if (matId < 2.5) {
        let tileRib = 0.5 + 0.5 * sin(p.x * 38.0 + tex * 2.0);
        alb = mix(vec3f(0.30, 0.14, 0.078), vec3f(0.60, 0.31, 0.16), sat(tex * 0.52 + tileRib * 0.48));
        n = normalize(nIn + vec3f((tileRib - 0.5) * 0.22, 0.0, (fine - 0.5) * 0.16));
    } else if (matId < 3.5) {
        let leafA = noise2(vec2f(p.x * 12.0 + p.y * 8.0, pzLin * 11.0));
        let leafB = noise2(vec2f(p.x * 26.0 - p.y * 19.0, pzLin * 22.0));
        let deepLeaf = vec3f(0.018, 0.044, 0.014);
        let oliveLeaf = vec3f(0.14, 0.195, 0.068);
        let silverTip = vec3f(0.24, 0.27, 0.13);
        alb = mix(deepLeaf, oliveLeaf, sat(tex * 0.45 + leafA * 0.55));
        alb = mix(alb, silverTip, smoothstep(0.58, 0.88, leafA * 0.5 + leafB * 0.5) * 0.52);
        n = normalize(nIn + vec3f((leafA - 0.5) * 0.48, (leafB - 0.5) * 0.36, (leafA - 0.5) * 0.44));
    } else {
        let fissure = 1.0 - abs(noise2(vec2f(p.x * 22.0 + pzLin * 18.0, p.y * 7.0)) * 2.0 - 1.0);
        alb = mix(vec3f(0.075, 0.056, 0.042), vec3f(0.22, 0.175, 0.13), sat(tex * 0.55 + fissure * 0.45));
        n = normalize(nIn + vec3f((fissure - 0.5) * 0.34, 0.0, (fine - 0.5) * 0.28));
    }
    let ndl = sat(dot(n, sunDir));
    let rimWarm = pow(max(1e-4, 1.0 - sat(dot(n, normalize(vec3f(0.0, 0.1, -1.0))))), 2.2) * smoothstep(-0.2, 0.6, -n.x);
    let amb = mix(vec3f(0.10, 0.11, 0.19), vec3f(0.24, 0.22, 0.30), sat(n.y * 0.5 + 0.5));
    return alb * (amb * mix(0.65, 1.0, shadowMult) + vec3f(1.68, 1.15, 0.58) * ndl * sunAmt * shadowMult) + vec3f(0.58, 0.38, 0.18) * rimWarm * 0.24 * sunAmt;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.65 + 0.12 * sin(t);
    let eyeX = rowCurveX(zScroll) + 0.42 + swayX;
    let eyeY = hillBaseY(vec2f(eyeX, 0.0), zScroll) + 1.52 + (sat(uniforms.altitude) - 0.5) * 0.95 + 0.025 * cos(2.0 * t);
    let eye = vec3f(eyeX, eyeY, 0.0);
    let lookAt = vec3f(rowCurveX(zScroll + 14.0) + 2.15 + swayX * 0.22, eyeY - 0.18 + (sat(uniforms.altitude) - 0.5) * 0.32, 14.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(-0.68, 0.20, 0.70));

    let maxDist = 54.0;
    let skyCol = evalProvenceSky(ray, sunDir);
    var col = skyCol;
    var bestT = maxDist;

    var hitSurface = false;
    let fT = traceField(eye, ray, maxDist, zScroll, t);
    if (fT < maxDist - 0.2) {
        bestT = fT;
        hitSurface = true;
        col = shadeField(eye + ray * fT, eye, ray, zScroll, t, sunDir);
    }

    if (bestT < 9.5 && ray.y < 0.08) {
        let lavBoost = 0.55 + 0.72 * sat(uniforms.lavender);
        let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);
        let seedP = eye + ray * max(0.35, bestT - 0.14);
        let STALK_S = 5.0;
        let baseCell = floor(vec2f(seedP.x * STALK_S, (seedP.z + zScroll) * STALK_S));
        var nearSc = bestT;
        var nearCov = 0.0;
        var nearCol = vec3f(0.0);
        var backCov = 0.0;
        var backCol = vec3f(0.0);

        for (var oz : i32 = -1; oz <= 1; oz = oz + 1) {
            for (var ox : i32 = -1; ox <= 1; ox = ox + 1) {
                let cId = baseCell + vec2f(f32(ox), f32(oz));
                let cKey = vec2f(cId.x, wrapMod(cId.y, 120.0));
                let h1 = hash21(cKey + vec2f(3.1, 7.3));
                let h2 = hash21(cKey + vec2f(19.7, 5.9));
                let sXZ = vec2f((cId.x + 0.16 + 0.68 * h1) / STALK_S, (cId.y + 0.16 + 0.68 * h2) / STALK_S - zScroll);
                let lg = lavenderGround(sXZ, zScroll, t);
                if (lg.y < 0.20) { continue; }
                let pzL = sXZ.y + zScroll;
                let uRow = (sXZ.x - rowCurveX(pzL)) / ROW_W;
                let rF = fract(uRow) - 0.5;
                let swayX2 = 0.026 * sat(uniforms.breeze) * sin(t + pzL * (TAU / 4.0) + floor(uRow) + h1 * 2.0);
                let p0 = vec3f(sXZ.x, lg.x - 0.075, sXZ.y);
                let w0 = eye - p0;

                for (var k : i32 = 0; k < 4; k = k + 1) {
                    let fk = f32(k);
                    let hk1 = hash21(cKey + vec2f(11.3 + fk * 7.7, 29.1 + fk * 3.3));
                    let hk2 = hash21(cKey + vec2f(41.9 + fk * 5.1, 13.7 + fk * 9.7));
                    let ang = (fk * 1.5707963) + h1 * TAU + (hk1 - 0.5) * 0.72;
                    let spread = 0.048 + 0.058 * hk2;
                    let hStalk = 0.135 + 0.105 * hk1;
                    let uSeg = vec3f(rF * 0.24 + cos(ang) * spread + swayX2, hStalk, sin(ang) * spread);

                    let b = dot(ray, uSeg);
                    let c = dot(uSeg, uSeg);
                    let d = dot(ray, w0);
                    let e = dot(uSeg, w0);
                    let denom = max(1e-5, c - b * b);
                    let sc = max(0.0, (b * e - c * d) / denom);
                    if (sc < 0.35 || sc > bestT) { continue; }
                    let tc = sat((e - b * d) / denom);
                    let dVec = (eye + ray * sc) - (p0 + uSeg * tc);
                    let distS = length(dVec);
                    let spikeHead = smoothstep(0.32, 0.54, tc) * (1.0 - smoothstep(0.82, 1.01, tc));
                    let tipTaper = 1.0 - 0.58 * smoothstep(0.80, 1.0, tc);
                    let calyxBead = 0.82 + 0.18 * sin(tc * 42.0 + hk2 * 6.0);
                    let radS = mix(0.0036, 0.0084 * calyxBead, spikeHead) * tipTaper;
                    let aaW = 0.0022 + 0.0011 * sc;
                    let cov = (1.0 - smoothstep(radS - aaW, radS + aaW, distS)) * (1.0 - smoothstep(5.0, 9.2, sc));
                    if (cov > 0.04) {
                        let stemC = vec3f(0.036, 0.062, 0.036);
                        let budDeep = vec3f(0.085, 0.042, 0.21) * lavBoost;
                        let budLit = vec3f(0.28, 0.145, 0.46) * lavBoost;
                        let floretC = mix(budDeep, budLit, sat(0.22 + 0.68 * smoothstep(0.38, 0.94, tc) + 0.16 * hk1));
                        var sCol = mix(stemC, floretC, smoothstep(0.26, 0.46, tc)) * (0.28 + 0.86 * sunAmt);
                        sCol += vec3f(0.58, 0.34, 0.22) * smoothstep(0.58, 0.96, tc) * 0.11 * sunAmt;
                        if (sc < nearSc) {
                            if (nearCov > 0.04) {
                                backCov = nearCov;
                                backCol = nearCol;
                            }
                            nearSc = sc;
                            nearCov = cov;
                            nearCol = sCol;
                        } else if (cov > backCov) {
                            backCov = cov;
                            backCol = sCol;
                        }
                    }
                }
            }
        }
        if (backCov > 0.02) {
            col = mix(col, backCol, sat(backCov * 0.88));
        }
        if (nearCov > 0.02) {
            col = mix(col, nearCol, sat(nearCov * 0.92));
        }
    }

    var tm = 1.0;
    let maxB = min(bestT, 32.5);
    for (var i : i32 = 0; i < 48; i = i + 1) {
        if (tm >= maxB) { break; }
        let p = eye + ray * tm;
        if (p.z > 30.8) { break; }
        if (p.y > 7.5 && ray.y > 0.0) { break; }
        let fb = mapFarmstead(p, zScroll);
        if (fb.x < 0.014 + 0.0012 * tm) {
            let farmVis = smoothstep(2.6, 4.6, p.z) * (1.0 - smoothstep(24.5, 30.5, p.z));
            if (farmVis > 0.01) {
                let e = 0.018;
                let n = normalize(vec3f(
                    mapFarmstead(p + vec3f(e, 0.0, 0.0), zScroll).x - fb.x,
                    mapFarmstead(p + vec3f(0.0, e, 0.0), zScroll).x - fb.x,
                    mapFarmstead(p + vec3f(0.0, 0.0, e), zScroll).x - fb.x
                ) + vec3f(1e-6));
                let farmCol = shadeFarmstead(p, n, fb.y, zScroll, sunDir);
                col = mix(col, farmCol, farmVis);
                bestT = mix(bestT, tm, farmVis);
                hitSurface = true;
            }
            break;
        }
        tm += max(0.04, fb.x * 0.78);
    }

    if (hitSurface) {
        let fog = 1.0 - exp(-max(0.0, bestT - 12.0) * (0.015 + 0.022 * sat(uniforms.haze)));
        let farFade = smoothstep(32.0, maxDist - 2.0, bestT);
        col = mix(col, skyCol, sat(max(fog * 0.62, farFade)));
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution : vec2f,
    time : f32,
    travel : f32,
    drift : f32,
    cascades : f32,
    emerald : f32,
    sunbeams : f32,
    moss : f32,
    mist : f32,
    warmth : f32,
    _pad : f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;
const BAY_Z : f32 = 6.0;

fn sat(x : f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x : f32) -> f32 { return x * x; }
fn wrapMod(x : f32, m : f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p : vec2f) -> f32 {
    var p3 = fract(vec3f(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, vec3f(p3.y, p3.z, p3.x) + vec3f(33.33));
    return fract((p3.x + p3.y) * p3.z);
}

fn hash22(p : vec2f) -> vec2f {
    var p3 = fract(vec3f(p.x, p.y, p.x) * vec3f(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, vec3f(p3.y, p3.z, p3.x) + vec3f(33.33));
    return fract((vec2f(p3.x, p3.x) + vec2f(p3.y, p3.z)) * vec2f(p3.z, p3.y));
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

fn gorgeCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.68 * sin(a) - 0.28 * cos(2.0 * a + 0.5);
}

fn sdSegment(p : vec3f, a : vec3f, b : vec3f, ra : f32, rb : f32) -> f32 {
    let pa = p - a;
    let ba = b - a;
    let h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

fn bedHeight(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let cx = gorgeCenterX(pzLin);
    let ax = abs(xz.x - cx);
    let deepPool = -0.46 + 0.14 * sin(pzLin * (3.0 * TAU / PERIOD_Z));
    let bankRise = smoothstep(1.35, 3.05, ax) * 0.72;
    let pebble = (noise2Z(vec2f(xz.x * 2.4, pzLin * 2.5), 60.0) - 0.5) * 0.14;
    return deepPool + bankRise + pebble;
}

fn evalJungleSky(rd : vec3f, sunDir : vec3f, t : f32) -> vec3f {
    let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);
    let casAmt = sat(uniforms.cascades);
    let up = sat(rd.y);
    let az = atan2(rd.x, max(rd.z, 0.001));
    let sunDot = sat(dot(rd, sunDir));

    let skyWarm = vec3f(0.62, 0.68, 0.48) * sb;
    let skyPale = vec3f(0.36, 0.56, 0.56);
    var sky = mix(skyWarm, skyPale, smoothstep(0.10, 0.62, up));
    sky += vec3f(0.74, 0.68, 0.38) * pow(max(1e-4, sunDot), 10.0) * 0.36 * sb;

    let cliffLine = 0.31 + 0.17 * smoothstep(0.08, 0.52, abs(az + 0.04)) + 0.04 * fbm4(vec2f(az * 14.0, 2.3));
    if (rd.y < cliffLine) {
        let aaC = 1.0 - smoothstep(cliffLine - 0.004, cliffLine, rd.y);
        let cTex = fbm4(vec2f(az * 26.0, rd.y * 30.0));
        let stepShelf = 0.5 + 0.5 * sin(rd.y * 54.0 + cTex * 3.4 + smoothstep(0.02, 0.22, az) * 2.4);
        let ledgeDark = smoothstep(0.18, 0.72, stepShelf);
        let rockDark = vec3f(0.020, 0.030, 0.022);
        let rockWarm = vec3f(0.115, 0.102, 0.074);
        let mossMid = vec3f(0.058, 0.145, 0.034);
        var cliffCol = mix(rockDark, mix(rockWarm, mossMid, smoothstep(0.34, 0.76, cTex)), sat(cTex * 0.45 + ledgeDark * 0.55));

        let flowTex = fbm4(vec2f(az * 84.0, rd.y * 34.0 + 0.45 * sin(t) + 0.26 * cos(2.0 * t)));
        let wfMainHi = exp(-sq((az + 0.045) * 38.0)) * smoothstep(0.10, 0.14, rd.y) * (1.0 - smoothstep(0.25, 0.30, rd.y));
        let wfMainLo = exp(-sq((az + 0.022) * 30.0)) * smoothstep(0.0, 0.025, rd.y) * (1.0 - smoothstep(0.072, 0.102, rd.y));
        let wfRightHi = exp(-sq((az - 0.150) * 34.0)) * smoothstep(0.16, 0.20, rd.y) * (1.0 - smoothstep(0.29, 0.34, rd.y));
        let wfRightFan = exp(-sq((az - 0.120 + rd.y * 0.14) * (20.0 + rd.y * 46.0))) * smoothstep(0.0, 0.025, rd.y) * (1.0 - smoothstep(0.145, 0.185, rd.y));
        let ledgeBreak = 0.48 + 0.52 * ledgeDark;
        let wfRaw = wfMainHi * 0.92 + wfMainLo * 0.88 + wfRightHi * 0.86 + wfRightFan * 0.84 * ledgeBreak;
        let wfMask = sat(wfRaw * (0.42 + 0.58 * flowTex) * (0.35 + 0.78 * casAmt));
        let wfCol = mix(vec3f(0.36, 0.48, 0.48), vec3f(0.76, 0.80, 0.76), sat(flowTex * 0.56 + sb * 0.36));
        cliffCol = mix(cliffCol, wfCol, wfMask * 0.90);

        let splashBase = exp(-sq(max(0.0, rd.y - 0.012) * 20.0)) * exp(-sq((az - 0.05) * 5.2));
        let gorgeMist = (exp(-sq(max(0.0, rd.y) * 22.0)) * 0.32 + splashBase * 0.62) * (0.35 + 0.65 * sat(uniforms.mist));
        let mistCol = mix(vec3f(0.32, 0.46, 0.42), vec3f(0.68, 0.66, 0.52), sat(splashBase * 0.70 + sb * 0.30));
        cliffCol = mix(cliffCol, mistCol * sb, sat(gorgeMist * 0.48));
        sky = mix(sky, cliffCol, aaC);
    }

    let canOpen = 0.34 - 0.18 * exp(-sq((az + 0.06) * 3.4));
    if (rd.y > canOpen) {
        let cUV = rd.xz / (rd.y + 0.14);
        let lfA = fbm4(cUV * 3.2 + vec2f(1.4, -0.8));
        let lfB = fbm4(cUV * 8.4 + vec2f(lfA * 1.6, -lfA * 1.4));
        let leafDens = smoothstep(0.24, 0.68, lfA * 0.54 + lfB * 0.46);
        let frameMask = sat(smoothstep(canOpen, canOpen + 0.18, rd.y) * (0.52 + 0.48 * smoothstep(0.10, 0.48, abs(az + 0.06))));
        let deepLeaf = vec3f(0.022, 0.065, 0.016);
        let brightLeaf = vec3f(0.32, 0.46, 0.095) * sb;
        let canCol = mix(deepLeaf, brightLeaf, sat(lfB * 0.62 + pow(max(1e-4, sunDot), 1.8) * 0.48));
        let chink = smoothstep(0.76, 0.94, 1.0 - (lfA * 0.58 + lfB * 0.42));
        sky = mix(sky, canCol, sat(frameMask * (0.72 + 0.28 * leafDens) * (1.0 - chink * 0.58)));
    }
    return sky;
}

fn mapGorge(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let cx = gorgeCenterX(pzLin);
    let dx = p.x - cx;
    let ax = abs(dx);
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let bMod = wrapMod(floor(pzLin / BAY_Z), 4.0);

    let bY = select(0.35, bedHeight(p.xz, zScroll), p.y < 0.95);
    let dBed = p.y - bY;
    var best = vec2f(dBed, 2.0);

    if (ax < 2.6 && p.y < 1.15) {
        for (var k : i32 = 0; k < 2; k = k + 1) {
            let fk = f32(k);
            let h1 = hash21(vec2f(bMod * 11.3 + fk * 7.1, 5.9));
            let h2 = hash21(vec2f(bMod * 17.7 + fk * 4.3, 19.3));
            let bx = (h1 - 0.5) * 3.1;
            let bzPos = (h2 - 0.5) * 4.2;
            let rad = 0.48 + 0.28 * hash21(vec2f(bMod * 5.1 + fk * 13.7, 9.1));
            let q = vec3f(dx - bx, (p.y + 0.20) * 1.42, bz - bzPos);
            let ang = (h1 + h2) * 3.1;
            let ca = cos(ang); let sa = sin(ang);
            let qr = vec3f(q.x * ca - q.z * sa, q.y, q.x * sa + q.z * ca);
            let cutA = abs(qr.x * 0.72 + qr.y * 0.65) - rad * 0.74;
            let cutB = abs(qr.z * 0.76 - qr.x * 0.42 + qr.y * 0.48) - rad * 0.76;
            let cutC = qr.y - rad * 0.72;
            let cragB = (1.0 - abs(noise2Z(vec2f(p.x * 5.2, pzLin * 5.0), 120.0) * 2.0 - 1.0) - 0.5) * 0.14;
            let dB = (max(length(qr) - rad, max(cutA, max(cutB, cutC))) + cragB) * 0.76;
            if (dB < best.x) { best = vec2f(dB, 2.0); }
        }
    }

    let wallW = 3.22 + 0.52 * smoothstep(0.0, 4.0, p.y) + 0.28 * sin(pzLin * (3.0 * TAU / PERIOD_Z) + select(-0.4, 0.8, dx > 0.0));
    let fallSide = select(-1.0, 1.0, wrapMod(floor(pzLin / BAY_Z), 2.0) < 0.5);
    let spoutMatch = select(0.0, 1.0, dx * fallSide > 0.0);
    let spoutLip = spoutMatch * exp(-sq((bz - 0.12) * 1.35)) * exp(-sq((p.y - 3.72) * 2.1)) * 0.58;
    let wallGap = wallW - spoutLip - ax;
    var dCliff = (wallGap - 0.55) * 0.76;
    if (wallGap < 1.35) {
        let ySt = (p.y + 0.3) * 1.35;
        let tierStep = (floor(ySt) + smoothstep(0.18, 0.82, fract(ySt)) - 0.5) * 0.42;
        let strata = sin(p.y * 5.2 + 0.35 * sin(pzLin * (TAU / 8.0))) * 0.16;
        let angCut = (1.0 - abs(noise2Z(vec2f(p.y * 0.9 + ax * 1.4, pzLin * 1.0), 24.0) * 2.0 - 1.0) - 0.5) * 0.48;
        let blockCrag = (fbm3Z(vec2f((ax - p.y * 0.30) * 0.85, pzLin * 0.75), 18.0) - 0.48) * 0.44;
        dCliff = (wallGap + tierStep * 0.46 + strata + angCut + blockCrag) * 0.74;
    }
    if (dCliff < best.x) { best = vec2f(dCliff, 1.0); }

    let sideSign = select(-1.0, 1.0, dx >= 0.0);
    let crownPhase = pzLin * (TAU / 4.0) + sideSign * 1.45;
    let asymBite = max(0.0, sin(pzLin * (TAU / 6.0) + sideSign * 2.1) - 0.10) * 0.78
                 + max(0.0, cos(pzLin * (TAU / 3.0) - sideSign * 0.9) - 0.22) * 0.44;
    let crownSwayX = 0.68 * sin(crownPhase) + 0.38 * cos(pzLin * (TAU / 2.4) - sideSign * 0.8);
    let crownSwayY = 0.58 * cos(crownPhase * 0.5 + sideSign * 0.9) + 0.34 * sin(pzLin * (TAU / 3.0));
    let cxCrown = wallW + 0.38 + sideSign * 0.22 + crownSwayX * 0.55 + asymBite * 0.62;
    let cyCrown = 4.65 - sideSign * 0.30 + crownSwayY * 0.52 + asymBite * 0.45;
    let cDelta = vec2f(max(0.0, cxCrown - ax), max(0.0, cyCrown - p.y) * 0.80);
    let cRad = 1.62 + 0.46 * sin(pzLin * (TAU / 4.0) - sideSign * 0.7) + 0.26 * cos(pzLin * (TAU / 2.0) + p.y * 0.85) - asymBite * 0.42;
    let dCanBound = length(cDelta) - cRad;
    if (dCanBound < 0.76) {
        let crownCarve = max(0.0, fbm3Z(vec2f((ax - p.y * 0.45) * 1.95, pzLin * 1.5), 36.0) - 0.30) * 0.86;
        let frondCarve = max(0.0, (1.0 - abs(noise2Z(vec2f(ax * 6.2 + p.y * 5.0, pzLin * 6.0), 144.0) * 2.0 - 1.0)) - 0.38) * 0.36;
        let dCanopy = (dCanBound + crownCarve + frondCarve) * 0.68;
        if (dCanopy < best.x) { best = vec2f(dCanopy, 3.0); }
    }
    if (p.y > 1.75 && p.y < 5.15 && abs(ax - (wallW - 0.58)) < 0.82) {
        let vStep = 2.0;
        let vIdx = floor(pzLin / vStep);
        let vMod = wrapMod(vIdx, 12.0);
        let vh = hash21(vec2f(vMod * 7.3 + sideSign * 4.1, 13.7));
        if (vh > 0.36) {
            let vz = wrapMod(pzLin, vStep) - 0.5 * vStep;
            let vineZ = (vh - 0.5) * 1.1 + 0.08 * sin(p.y * 1.7 + vMod * 2.1);
            let vineX = wallW - 0.42 - 0.58 * fract(vh * 5.3) + 0.10 * cos(p.y * 1.4 - vMod * 1.7);
            let vineBot = 2.05 + 1.35 * fract(vh * 8.9);
            var dVine = length(vec2f(ax - vineX, vz - vineZ)) - (0.024 + 0.010 * sin(p.y * 5.5 + vMod));
            dVine = max(dVine, vineBot - p.y);
            if (dVine < best.x) { best = vec2f(dVine, 3.0); }
        }
    }
    return best;
}

fn shadeGorgeRock(p : vec3f, nIn : vec3f, matId : f32, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let ax = abs(p.x - gorgeCenterX(pzLin));
    let mVal = sat(uniforms.moss);
    let mAmt = 0.45 + 0.85 * mVal;
    let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);

    let tex = fbm3Z(vec2f((ax - p.y * 0.5) * 1.8, pzLin * 1.5), 36.0);
    let fine = noise2Z(vec2f(ax * 11.0 + p.y * 8.0, pzLin * 10.0), 240.0);
    let micro = noise2Z(vec2f(ax * 26.0 - p.y * 22.0, pzLin * 24.0), 576.0);

    let warpN = fbm3Z(vec2f(ax * 0.55 + p.y * 0.28, pzLin * 0.5), 12.0);
    let yWarp = p.y + (warpN - 0.5) * 0.90 + 0.26 * sin(pzLin * (TAU / 12.0) + ax * 0.45);
    let bedW = sin(yWarp * 2.45 + 0.95 * sin(yWarp * 0.85) + 0.40 * cos(yWarp * 4.8));
    let bedJoint = 1.0 - smoothstep(0.76, 0.96, abs(bedW)) * (0.45 + 0.55 * fine);
    let vertJoint = smoothstep(0.08, 0.48, 1.0 - abs(noise2Z(vec2f(p.y * 1.4 + ax * 2.2, pzLin * 2.5), 60.0) * 2.0 - 1.0));
    var blockAO = mix(0.46, 1.04, bedJoint * mix(0.62, 1.0, vertJoint));

    let wetBand = 1.0 - smoothstep(-0.15, 0.68, p.y);
    let splashWet = smoothstep(0.42, 0.82, tex) * (1.0 - smoothstep(0.6, 3.6, p.y)) * 0.52;
    let wetTot = sat(max(wetBand, splashWet));

    let ledgeBump = cos(yWarp * 2.45 + 0.95 * sin(yWarp * 0.85)) * 0.24;
    var n = normalize(nIn + vec3f((fine - 0.5) * 0.40 + (micro - 0.5) * 0.20, (tex - 0.5) * 0.24 + ledgeBump, (fine - 0.5) * 0.40));

    let limeDark = vec3f(0.038, 0.036, 0.030);
    let limeWarm = vec3f(0.28, 0.24, 0.175);
    var limestone = mix(limeDark, limeWarm, sat(tex * 0.46 + fine * 0.34 + micro * 0.20));
    limestone *= blockAO;
    limestone = mix(limestone, limestone * 0.48, wetBand);

    let mossUp = smoothstep(0.34, 0.78, n.y + (tex - 0.48) * 0.36 + (1.0 - bedJoint) * 0.20);
    let mossHeight = smoothstep(0.10, 0.42, p.y);
    let mossMask = sat(mossUp * mossHeight * (0.38 + 0.62 * fine) * mVal * 1.15);
    let mossCol = mix(vec3f(0.014, 0.056, 0.010), vec3f(0.12, 0.22, 0.028), sat(fine * 0.54 + micro * 0.46)) * mAmt;

    let fCellZ = wrapMod(pzLin, 1.5) - 0.75;
    let fStemY = fract(p.y * 0.85 + 0.35 * sin(pzLin * (TAU / 6.0))) - 0.5;
    let fArch = fStemY + 0.32 * sq(fCellZ);
    let fLeaf = sin(fCellZ * 26.0 - abs(fArch) * 22.0) * 0.5 + 0.5;
    let fernBlade = exp(-sq(fArch * 4.2)) * smoothstep(0.28, 0.78, fLeaf) * (1.0 - smoothstep(0.32, 0.68, abs(fCellZ)));
    let fernFrond = sat(fernBlade * 0.78 + smoothstep(0.52, 0.86, noise2Z(vec2f(p.y * 16.0 - ax * 8.0, pzLin * 14.0), 336.0)) * 0.42);
    let fernZone = smoothstep(0.85, 2.4, p.y) * smoothstep(0.26, 0.68, tex * 0.50 + fernFrond * 0.50) * mVal;
    let fernCol = mix(vec3f(0.010, 0.044, 0.010), vec3f(0.15, 0.28, 0.036), sat(fernBlade * 0.72 + fine * 0.28));

    var albedo = mix(limestone, mossCol, mossMask * 0.88);
    let isBoulder = select(0.0, 1.0, matId > 1.5 && matId < 2.5);
    let isFrond = select(0.0, 1.0, matId > 2.5);
    if (isFrond > 0.5) {
        let leafA = fbm3Z(vec2f(ax * 5.2 + p.y * 4.0, pzLin * 4.5), 108.0);
        let leafB = noise2Z(vec2f(ax * 19.0 - p.y * 15.0, pzLin * 18.0), 432.0);
        let leafPocket = smoothstep(0.24, 0.76, leafA * 0.56 + leafB * 0.44);
        let frondVoid = vec3f(0.006, 0.020, 0.006);
        let frondMid = vec3f(0.042, 0.115, 0.018);
        let frondTip = vec3f(0.24, 0.38, 0.052) * sb;
        let goldFleckCol = vec3f(0.76, 0.68, 0.16) * sb;
        albedo = mix(frondVoid, frondMid, leafPocket);
        albedo = mix(albedo, frondTip, smoothstep(0.60, 0.88, leafA * 0.42 + leafB * 0.58) * (0.40 + 0.60 * sat(nIn.y * 0.5 + 0.5))) * mAmt;
        let goldFleck = smoothstep(0.76, 0.94, leafB) * smoothstep(0.42, 0.82, leafA);
        albedo = mix(albedo, goldFleckCol, goldFleck * 0.58);
        n = normalize(nIn + vec3f((leafB - 0.5) * 0.62, (leafA - 0.5) * 0.48, (leafB - 0.5) * 0.58));
        blockAO = mix(0.28, 1.0, leafPocket);
    } else if (matId < 1.5) {
        albedo = mix(albedo, fernCol, fernZone * 0.82);
        n = normalize(n + vec3f((fernBlade - 0.35) * 0.32, (fernFrond - 0.5) * 0.28, (fLeaf - 0.5) * 0.28) * fernZone);
        blockAO *= (1.0 - fernZone * 0.22 * (1.0 - fernBlade));
    } else {
        let bCleftA = 1.0 - abs(noise2Z(vec2f(p.x * 7.5 + p.y * 9.0, pzLin * 7.5), 180.0) * 2.0 - 1.0);
        let bCleftB = 1.0 - abs(noise2Z(vec2f(p.x * 16.0 - p.y * 14.0, pzLin * 16.0), 384.0) * 2.0 - 1.0);
        let cleftAO = smoothstep(0.08, 0.44, bCleftA) * mix(0.62, 1.0, smoothstep(0.10, 0.48, bCleftB));
        let grit = noise2Z(vec2f(p.x * 38.0 + p.y * 28.0, pzLin * 36.0), 864.0);
        let fleck = smoothstep(0.78, 0.94, grit);
        albedo = mix(albedo * 0.56, albedo * 1.12, sat(cleftAO * 0.72 + grit * 0.28));
        albedo = mix(albedo, vec3f(0.52, 0.50, 0.42), fleck * 0.62 * (1.0 - mossMask * 0.7));
        n = normalize(n + vec3f((bCleftA - 0.5) * 0.44 + (grit - 0.5) * 0.28, (bCleftB - 0.5) * 0.36, (bCleftA - 0.5) * 0.40));
        blockAO *= mix(0.42, 1.05, cleftAO);
    }

    let dap = fbm3Z(vec2f((ax - p.y * 0.45) * 1.4, pzLin * 1.25), 30.0);
    let sunPatch = smoothstep(0.34, 0.72, dap);
    let ndl = sat(dot(n, sunDir));
    let hVec = normalize(sunDir - ray);
    let specAmt = mix(0.40, 0.12, isBoulder) * (1.0 - isFrond * 0.85) * (1.0 - mossMask * 0.65);
    let wetSpec = pow(max(1e-4, sat(dot(n, hVec))), mix(34.0, 18.0, isBoulder)) * wetTot * specAmt;
    let wetRim = pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.2) * wetTot * smoothstep(0.15, 0.85, n.y * 0.5 + 0.5) * mix(0.16, 0.05, isBoulder) * (1.0 - isFrond);
    let frondSSS = isFrond * pow(max(1e-4, sat(dot(ray, sunDir) * 0.5 + 0.5)), 2.2) * blockAO * 0.14 * sb;
    let amb = mix(vec3f(0.056, 0.092, 0.078), vec3f(0.19, 0.26, 0.18), sat(n.y * 0.5 + 0.5)) * mix(0.55, 1.0, blockAO);
    let sunLit = vec3f(1.38, 1.24, 0.80) * ndl * (0.26 + 0.74 * sunPatch) * sb * mix(0.50, 1.0, blockAO);
    return albedo * (amb + sunLit) + vec3f(0.32, 0.48, 0.08) * frondSSS + vec3f(0.84, 0.92, 0.86) * (wetSpec + wetRim);
}

fn shadeSubmergedRiverbed(xz : vec2f, wDepth : f32, t : f32, sb : f32) -> vec3f {
    let g = xz * 3.0;
    let ip = floor(g);
    let fp = fract(g);
    var d1 = 8.0;
    var d2 = 8.0;
    var bestId = vec2f(0.0);
    var bestVec = vec2f(0.0);
    for (var jy : i32 = -1; jy <= 1; jy = jy + 1) {
        for (var jx : i32 = -1; jx <= 1; jx = jx + 1) {
            let off = vec2f(f32(jx), f32(jy));
            let cell = vec2f(ip.x + off.x, wrapMod(ip.y + off.y, 72.0));
            let r = off + 0.14 + 0.72 * hash22(cell) - fp;
            let dd = dot(r, r);
            if (dd < d1) {
                d2 = d1; d1 = dd; bestId = cell; bestVec = r;
            } else if (dd < d2) {
                d2 = dd;
            }
        }
    }
    let hTone = hash21(bestId + vec2f(17.0, 29.0));
    let hWarm = hash21(bestId + vec2f(43.0, 11.0));
    let stoneRad = 0.38 + 0.22 * hash21(bestId + vec2f(5.0, 61.0));
    let pebTex = noise2Z(vec2f(xz.x * 12.0, xz.y * 12.0), 288.0);
    let rDist = length(bestVec) + (pebTex - 0.5) * 0.07;
    let rGap = sqrt(d2) - sqrt(d1);
    let cobMask = (1.0 - smoothstep(stoneRad - 0.05, stoneRad + 0.03, rDist)) * smoothstep(0.015, 0.072, rGap);
    let domeH = sqrt(max(0.05, 1.0 - sat(sq(rDist / max(0.10, stoneRad)))));
    let cobN = normalize(vec3f(-bestVec.x / max(0.10, stoneRad), domeH * 1.15, -bestVec.y / max(0.10, stoneRad)));
    let lit = 0.36 + 0.68 * sat(dot(cobN, normalize(vec3f(-0.34, 0.80, 0.48))));

    let siltCol = mix(vec3f(0.016, 0.034, 0.024), vec3f(0.052, 0.074, 0.048), pebTex);
    let stoneDark = vec3f(0.028, 0.044, 0.034);
    let stoneWarm = vec3f(0.155, 0.142, 0.095);
    let stonePale = vec3f(0.21, 0.22, 0.17);
    var stoneCol = mix(stoneDark, stoneWarm, hTone);
    stoneCol = mix(stoneCol, stonePale, smoothstep(0.68, 0.94, hWarm) * 0.65) * (0.72 + 0.34 * pebTex) * lit;
    let bed = mix(siltCol, stoneCol, cobMask * 0.92);

    let cA = noise2Z(vec2f(xz.x * 4.5 + 0.22 * sin(t), xz.y * 4.5), 108.0);
    let cB = noise2Z(vec2f(xz.x * 8.2 - 0.18 * cos(t), xz.y * 8.0), 192.0);
    let caust = 0.84 + 0.58 * pow(max(1e-4, 1.0 - abs(cA - cB)), 3.2) * sb;
    return bed * (0.58 + 0.52 * sb) * caust * exp(-wDepth * 0.55);
}

fn shadeJadeWater(p : vec3f, ray : vec3f, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let emAmt = sat(uniforms.emerald);
    let casAmt = sat(uniforms.cascades);
    let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);

    let bY = bedHeight(p.xz, zScroll);
    let wDepth = max(0.0, -bY);
    let rockProx = mapGorge(vec3f(p.x, 0.02, p.z), zScroll).x;

    let bIdxW = floor(pzLin / BAY_Z);
    let bModW = wrapMod(bIdxW, 4.0);
    let h1W = hash21(vec2f(bModW * 11.7, 7.3));
    let sideW = select(-1.0, 1.0, wrapMod(bIdxW, 2.0) < 0.5);
    let wzPlunge = (bIdxW + 0.52) * BAY_Z;
    let fxPlunge = gorgeCenterX(wzPlunge) + sideW * (2.30 + 0.28 * h1W);
    let toPlunge = vec2f(p.x - fxPlunge, pzLin - wzPlunge);
    let dPlunge = length(toPlunge);
    let plungeWave = (sin(dPlunge * 15.0 - t * 4.0) + 0.35 * sin(dPlunge * 30.0 - t * 8.0)) * exp(-dPlunge * 0.68) * casAmt;
    let pDir = toPlunge / max(0.08, dPlunge);
    let boulderWave = (sin(rockProx * 28.0 - t * 3.0) + 0.30 * sin(rockProx * 56.0 - t * 6.0)) * exp(-max(0.0, rockProx) * 3.1);

    let rFlow = sin(p.x * 5.2 + pzLin * (5.0 * TAU / PERIOD_Z) + t * 2.0) * 0.34;
    let rFineA = noise2Z(vec2f(p.x * 6.2 + 0.22 * sin(t), pzLin * 6.5), 156.0) - 0.5;
    let rFineB = noise2Z(vec2f(p.x * 16.5 - 0.18 * cos(t), pzLin * 16.0), 384.0) - 0.5;
    let wn = normalize(vec3f(
        (rFlow * 0.28 + rFineA * 0.62 + rFineB * 0.52) * 0.112 + pDir.x * plungeWave * 0.142 + boulderWave * 0.082,
        1.0,
        (rFlow * 0.35 - rFineA * 0.55 + rFineB * 0.54) * 0.112 + pDir.y * plungeWave * 0.142 + boulderWave * 0.082
    ));

    let refrBed = vec2f(p.x, pzLin) + wn.xz * (0.28 + 0.45 * wDepth);
    var bedCol = vec3f(0.0);
    if (p.z < 10.5) {
        bedCol = shadeSubmergedRiverbed(refrBed, wDepth, t, sb);
    } else {
        let peb = noise2Z(vec2f(p.x * 8.5, pzLin * 8.0), 192.0);
        bedCol = mix(vec3f(0.022, 0.044, 0.030), vec3f(0.095, 0.125, 0.078), peb) * (0.45 + 0.55 * sb);
    }
    let shallowJade = mix(vec3f(0.016, 0.19, 0.14), vec3f(0.040, 0.36, 0.27), emAmt);
    let deepJade = mix(vec3f(0.005, 0.072, 0.076), vec3f(0.016, 0.175, 0.160), emAmt);
    let shallowClear = 1.0 - smoothstep(1.8, 10.2, p.z);
    let absorb = 1.0 - exp(-wDepth * mix(3.8 + 3.2 * emAmt, 0.92 + 0.72 * emAmt, shallowClear));
    var waterBody = mix(bedCol * 1.38, mix(shallowJade, deepJade, smoothstep(0.14, 0.48, wDepth)), sat(absorb));

    let sunGlowPool = exp(-sq((p.x - gorgeCenterX(pzLin) - 0.22) * 0.56)) * smoothstep(4.2, 12.0, p.z) * sb;
    waterBody += vec3f(0.038, 0.22, 0.165) * sunGlowPool * emAmt * 0.52;

    var reflDir = reflect(ray, wn);
    reflDir.y = max(0.02, reflDir.y);
    reflDir = normalize(reflDir);
    var reflCol = evalJungleSky(reflDir, sunDir, t) * 0.62;
    var wSum = 0.0;
    var yAcc = 0.0;
    var zAcc = 0.0;
    var transW = 1.0;
    for (var r : i32 = 0; r < 6; r = r + 1) {
        let rt = 0.55 + f32(r) * (0.68 + 0.28 * f32(r));
        let rp = p + reflDir * rt;
        let rPz = rp.z + zScroll;
        let rAx = abs(rp.x - gorgeCenterX(rPz));
        let rWallW = 3.22 + 0.52 * smoothstep(0.0, 4.0, rp.y);
        let gap = rWallW - rAx;
        let hFade = 1.0 - smoothstep(2.9, 4.4, rp.y);
        let cov = (1.0 - smoothstep(-0.35, 1.05, gap)) * hFade;
        let w = cov * transW;
        wSum += w;
        yAcc += rp.y * w;
        zAcc += rPz * w;
        transW *= (1.0 - cov * 0.52);
    }
    let wallCover = sat(1.0 - transW);
    if (wallCover > 0.005 && wSum > 1e-4) {
        let wallHitY = yAcc / wSum;
        let wallHitZ = zAcc / wSum;
        let rTex = noise2Z(vec2f(wallHitY * 2.4, wallHitZ * 2.0), 48.0);
        let rFern = noise2Z(vec2f(wallHitY * 6.5, wallHitZ * 6.0), 144.0);
        let wallReflCol = mix(vec3f(0.009, 0.030, 0.014), vec3f(0.056, 0.116, 0.036), sat(rTex * 0.65 + rFern * 0.35)) * (0.55 + 0.45 * sb);
        reflCol = mix(reflCol, wallReflCol, wallCover * 0.90);
    }

    let fres = mix(0.08, 0.80, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 3.2));
    var col = mix(waterBody, reflCol, fres);

    let hVec = normalize(sunDir - ray);
    let glint = pow(max(1e-4, sat(dot(wn, hVec))), 72.0) * 0.92 * sb;
    col += vec3f(1.02, 0.96, 0.74) * glint;

    let foamLace = smoothstep(0.46, 0.86, (rFineA + 0.5) * 0.45 + (rFineB + 0.5) * 0.55);
    let plungeFoam = exp(-sq(dPlunge * 1.65)) * foamLace * casAmt;
    let edgeFoam = (1.0 - smoothstep(0.01, 0.16, rockProx)) * foamLace;
    let ringCrest = smoothstep(0.72, 0.96, plungeWave) * exp(-dPlunge * 0.82) * 0.34;
    let foamMask = sat(max(max(plungeFoam * 0.68, edgeFoam * 0.54), ringCrest));
    col = mix(col, vec3f(0.74, 0.84, 0.82), foamMask * 0.52);
    return col;
}

fn compositeWaterfalls(eye : vec3f, ray : vec3f, bgCol : vec3f, depth : f32, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let casAmt = sat(uniforms.cascades);
    let mistAmt = sat(uniforms.mist);
    let sb = sat(uniforms.sunbeams);
    if (ray.z <= 0.10) { return bgCol; }

    var accCol = vec3f(0.0);
    var trans = 1.0;
    let tFrac = fract(uniforms.time);

    if (casAmt > 0.02) {
        let k0 = floor((eye.z + zScroll) / BAY_Z);
        for (var k : i32 = 0; k < 5; k = k + 1) {
            let idx = k0 + f32(k);
            let bMod = wrapMod(idx, 4.0);
            let h1 = hash21(vec2f(bMod * 11.7, 7.3));
            let side = select(-1.0, 1.0, wrapMod(idx, 2.0) < 0.5);
            let wz = (idx + 0.52) * BAY_Z - zScroll;
            let wt = (wz - eye.z) / ray.z;
            if (wt <= 1.6 || wt >= depth + 0.5 || wt > 32.0) { continue; }
            let wp = eye + ray * wt;
            if (wp.y < -0.15 || wp.y > 4.2) { continue; }
            let cx = gorgeCenterX(wz + zScroll);
            let fallX = cx + side * (2.68 + 0.24 * h1);
            let fallW = 0.17 + 0.11 * h1 + (1.0 - sat(wp.y / 3.8)) * 0.18;
            let lx = (wp.x - fallX) / fallW;
            if (abs(lx) > 2.4) { continue; }

            let yFast = wp.y * 2.0 + tFrac * 8.0;
            let yMed = wp.y * 3.5 + tFrac * 14.0;
            let yFine = wp.y * 5.0 + tFrac * 20.0;
            let coreThread = noise2Z(vec2f(lx * 6.5 + bMod * 2.3, yFast), 8.0);
            let thinThread = noise2Z(vec2f(lx * 15.0 + coreThread * 1.2 - bMod * 1.7, yMed), 14.0);
            let microDrops = noise2Z(vec2f(lx * 28.0 + thinThread * 1.5, yFine), 20.0);

            let headCut = 1.0 - smoothstep(3.45, 3.82, wp.y);
            let envW = exp(-sq(lx * 1.55)) * smoothstep(-0.08, 0.24, wp.y) * headCut;
            let ribbons = smoothstep(0.32, 0.78, coreThread * 0.52 + thinThread * 0.48);
            let filaments = pow(max(1e-4, sat(thinThread * 0.55 + microDrops * 0.45)), 2.2) * 1.35;
            let veil = envW * sat(ribbons * 0.72 + filaments * 0.58) * casAmt;

            let splashEnv = exp(-sq(lx * 0.78)) * exp(-sq((wp.y - 0.32) * 1.35));
            let splashPuff = noise2Z(vec2f(wp.x * 2.2 + bMod, wp.y * 2.0 - tFrac * 4.0), 4.0);
            let splash = splashEnv * smoothstep(0.28, 0.78, splashPuff) * (0.35 + 0.65 * mistAmt) * casAmt * 0.48;

            let rangeFade = smoothstep(1.8, 4.2, wt) * (1.0 - smoothstep(22.0, 31.0, wt));
            let depthFade = smoothstep(-0.4, 0.4, depth - wt);
            let aVeil = sat((veil * 0.66 + splash * 0.72) * rangeFade * depthFade);
            if (aVeil > 0.015) {
                let veilCol = mix(vec3f(0.42, 0.54, 0.54), vec3f(0.84, 0.86, 0.82), sat(filaments * 0.62 + sb * 0.32));
                accCol += veilCol * aVeil * trans;
                trans *= (1.0 - aVeil);
            }
        }
    }

    var outCol = bgCol * trans + accCol;

    if (sb > 0.02) {
        var beamAcc = vec3f(0.0);
        let sStep = 4.8;
        let uOrig = (eye.z + zScroll) / sStep;
        let k0 = floor(uOrig);
        let kFrac = fract(uOrig);
        for (var k : i32 = 1; k <= 5; k = k + 1) {
            let idx = k0 + f32(k);
            let bMod = wrapMod(idx, 5.0);
            let sz = idx * sStep - zScroll;
            let st = (sz - eye.z) / ray.z;
            if (st <= 2.2 || st >= depth || st > 28.0) { continue; }
            let sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 4.9) { continue; }
            var stationFade = 1.0;
            if (k == 1) { stationFade = 1.0 - kFrac; } else if (k == 5) { stationFade = kFrac; }
            let cx = gorgeCenterX(sz + zScroll);
            let beamX = cx - 0.95 + (4.6 - sp.y) * 0.56 + 0.28 * sin(bMod * 1.9);
            let dxB = sp.x - beamX;
            let env = exp(-sq(dxB * 0.78)) * smoothstep(0.0, 0.75, sp.y) * (1.0 - smoothstep(3.6, 4.85, sp.y));
            let rayA = smoothstep(0.18, 0.88, 0.5 + 0.5 * sin(dxB * 5.8 + 0.22 * sin(t + bMod * 1.4)));
            let rayB = smoothstep(0.28, 0.92, 0.5 + 0.5 * sin(dxB * 11.4 - 0.18 * cos(t - bMod * 1.1) + 1.3));
            let rays = 0.24 + 0.56 * rayA + 0.42 * rayB;
            let rangeFade = smoothstep(2.4, 6.2, st) * (1.0 - smoothstep(18.5, 27.5, st)) * stationFade;
            beamAcc += vec3f(1.04, 0.95, 0.62) * env * rays * rangeFade * 0.155;
        }
        outCol += beamAcc * sb;
    }

    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.15 + 0.10 * sin(t);
    let eyeX = gorgeCenterX(zScroll) + swayX;
    let eyeY = 1.18 + 0.025 * cos(2.0 * t);
    let eye = vec3f(eyeX, eyeY, 0.0);
    let lookAt = vec3f(gorgeCenterX(zScroll + 12.0) + swayX * 0.22, 1.38, 12.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.86 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(-0.34, 0.72, 0.60));

    let maxDist = 40.0;
    var col = vec3f(0.0);
    var bestT = maxDist;

    var waterT = maxDist;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    var tm = 0.24;
    var prevT = tm;
    var hitRock = false;
    var hp = eye;
    var matId = 1.0;
    let rockMax = 36.0;
    for (var i : i32 = 0; i < 40; i = i + 1) {
        if (tm >= rockMax) { break; }
        let p = eye + ray * tm;
        if (p.y > 6.2 && ray.y > 0.0) { break; }
        let m = mapGorge(p, zScroll);
        let eps = 0.012 + 0.0014 * tm;
        if (m.x < eps) {
            var lo = prevT;
            var hi = tm;
            for (var b : i32 = 0; b < 2; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                if (mapGorge(eye + ray * mid, zScroll).x < 0.012 + 0.0014 * mid) { hi = mid; } else { lo = mid; }
            }
            hp = eye + ray * hi;
            matId = mapGorge(hp, zScroll).y;
            bestT = hi;
            hitRock = true;
            break;
        }
        prevT = tm;
        tm += max(0.036 + 0.015 * tm, m.x * 0.82);
    }

    var hitSurface = false;
    if (waterT < bestT && waterT < maxDist - 0.5) {
        bestT = waterT;
        hitSurface = true;
        col = shadeJadeWater(eye + ray * waterT, ray, zScroll, t, sunDir);
    } else if (hitRock) {
        hitSurface = true;
        let e = 0.020;
        let d0 = mapGorge(hp, zScroll).x;
        let n = normalize(vec3f(
            mapGorge(hp + vec3f(e, 0.0, 0.0), zScroll).x - d0,
            mapGorge(hp + vec3f(0.0, e, 0.0), zScroll).x - d0,
            mapGorge(hp + vec3f(0.0, 0.0, e), zScroll).x - d0
        ) + vec3f(1e-6));
        col = shadeGorgeRock(hp, n, matId, ray, zScroll, sunDir);
    } else {
        col = evalJungleSky(ray, sunDir, t);
    }

    if (hitSurface) {
        let mistAmt = sat(uniforms.mist);
        let fog = 1.0 - exp(-max(0.0, bestT - 6.5) * (0.020 + 0.028 * mistAmt));
        let farFade = smoothstep(22.0, 34.0, bestT);
        let gorgeMist = mix(vec3f(0.16, 0.24, 0.20), vec3f(0.54, 0.62, 0.50), sat(uniforms.sunbeams * 0.65 + 0.25));
        col = mix(col, gorgeMist, sat(fog * 0.56));
        if (farFade > 0.005) {
            let skyCol = evalJungleSky(ray, sunDir, t);
            col = mix(col, skyCol, farFade);
        }
    }

    col = compositeWaterfalls(eye, ray, col, bestT, zScroll, t, sunDir);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

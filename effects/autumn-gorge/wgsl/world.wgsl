// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution : vec2f,
    time : f32,
    travel : f32,
    drift : f32,
    rapids : f32,
    maple : f32,
    mist : f32,
    sunbeams : f32,
    leaves : f32,
    warmth : f32,
    _pad : f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;
const BAY_Z : f32 = 12.0;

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

fn sdSegment(p : vec3f, a : vec3f, b : vec3f, ra : f32, rb : f32) -> f32 {
    let pa = p - a;
    let ba = b - a;
    let h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

fn gorgeCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.35);
}

fn riverBedY(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let cx = gorgeCenterX(pzLin);
    let ax = abs(xz.x - cx);
    let channel = -0.36 + 0.10 * sin(pzLin * (4.0 * TAU / PERIOD_Z));
    let bank = smoothstep(1.55, 3.25, ax) * 0.72;
    let cobble = (noise2Z(vec2f(xz.x * 2.6, pzLin * 2.5), 60.0) - 0.5) * 0.14;
    return channel + bank + cobble;
}

fn evalAutumnSky(rd : vec3f, sunDir : vec3f) -> vec3f {
    let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);
    let mAmt = sat(uniforms.maple);
    let up = sat(rd.y);
    let az = atan2(rd.x, max(rd.z, 0.001));
    let sunDot = sat(dot(rd, sunDir));

    let skyGold = vec3f(0.92, 0.80, 0.56) * sb;
    let skyPale = vec3f(0.56, 0.66, 0.70);
    var sky = mix(skyGold, skyPale, smoothstep(0.08, 0.55, up));
    sky += vec3f(0.84, 0.68, 0.38) * pow(max(1e-4, sunDot), 9.0) * 0.44 * sb;

    let farHills = 0.24 + 0.16 * smoothstep(0.06, 0.48, abs(az)) + 0.04 * fbm4(vec2f(az * 12.0, 2.5));
    if (rd.y < farHills) {
        let aaH = 1.0 - smoothstep(farHills - 0.004, farHills, rd.y);
        let fTex = fbm4(vec2f(az * 24.0, rd.y * 28.0));
        let amberTree = vec3f(0.38, 0.24, 0.06) * sb;
        let crimsonTree = vec3f(0.46, 0.10, 0.045) * (0.45 + 0.75 * mAmt);
        let deepPine = vec3f(0.055, 0.075, 0.032);
        var hillCol = mix(deepPine, amberTree, smoothstep(0.24, 0.65, fTex));
        hillCol = mix(hillCol, crimsonTree, smoothstep(0.55, 0.85, fTex) * 0.72);
        let mistBand = exp(-sq(max(0.0, rd.y) * 14.0)) * (0.45 + 0.55 * sat(uniforms.mist));
        hillCol = mix(hillCol, vec3f(0.76, 0.66, 0.50) * sb, sat(mistBand * 0.70));
        sky = mix(sky, hillCol, aaH);
    }

    let archOpen = 0.28 - 0.16 * exp(-sq(az * 3.6));
    if (rd.y > archOpen) {
        let cUV = rd.xz / (rd.y + 0.15);
        let l1 = fbm4(cUV * 3.6 + vec2f(1.7, -1.1));
        let l2 = fbm4(cUV * 9.5 + vec2f(l1 * 1.5, -l1 * 1.3));
        let leafDens = smoothstep(0.20, 0.64, l1 * 0.54 + l2 * 0.46);
        let archCov = sat(smoothstep(archOpen, archOpen + 0.20, rd.y) * (0.50 + 0.50 * smoothstep(0.08, 0.46, abs(az))));
        let darkBranch = vec3f(0.045, 0.032, 0.022);
        let deepCrimson = vec3f(0.36, 0.036, 0.022);
        let brightVermil = vec3f(0.78, 0.14, 0.038) * (0.45 + 0.75 * mAmt);
        let goldMaple = vec3f(0.86, 0.46, 0.075) * sb;
        var canCol = mix(deepCrimson, brightVermil, smoothstep(0.25, 0.62, l2));
        canCol = mix(canCol, goldMaple, smoothstep(0.58, 0.88, l1 * 0.55 + l2 * 0.45) * (0.55 + 0.45 * pow(max(1e-4, sunDot), 1.6)));
        canCol = mix(darkBranch, canCol, smoothstep(0.16, 0.42, l2));
        let chink = smoothstep(0.76, 0.94, 1.0 - (l1 * 0.56 + l2 * 0.44));
        sky = mix(sky, canCol, sat(archCov * (0.74 + 0.26 * leafDens) * (1.0 - chink * 0.56)));
    }
    return sky;
}

fn mapAutumnGorge(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let cx = gorgeCenterX(pzLin);
    let dx = p.x - cx;
    let ax = abs(dx);
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;

    let bY = select(0.45, riverBedY(p.xz, zScroll), p.y < 1.1);
    var best = vec2f(p.y - bY, 1.0);

    if (ax < 3.1 && p.y < 1.35) {
        let bStep = 6.0;
        let kIdx = floor(pzLin / bStep);
        let kMod = wrapMod(kIdx, 4.0);
        let kz = wrapMod(pzLin, bStep) - 0.5 * bStep;
        for (var k : i32 = 0; k < 2; k = k + 1) {
            let fk = f32(k);
            let h1 = hash21(vec2f(kMod * 11.7 + fk * 7.3, 5.1));
            let h2 = hash21(vec2f(kMod * 17.1 + fk * 3.9, 19.7));
            let bx = (h1 - 0.5) * 3.4;
            let bzPos = (h2 - 0.5) * 3.8;
            let rad = 0.52 + 0.30 * hash21(vec2f(kMod * 5.9 + fk * 13.1, 11.3));
            let q = vec3f(dx - bx, (p.y + 0.16) * 1.42, kz - bzPos);
            let ang = (h1 + h2) * 3.1;
            let ca = cos(ang); let sa = sin(ang);
            let qr = vec3f(q.x * ca - q.z * sa, q.y, q.x * sa + q.z * ca);
            let cutA = abs(qr.x * 0.74 + qr.y * 0.62) - rad * 0.78;
            let cutB = abs(qr.z * 0.76 - qr.x * 0.40 + qr.y * 0.46) - rad * 0.80;
            let bump = (1.0 - abs(noise2Z(vec2f(p.x * 4.2, pzLin * 4.0), 96.0) * 2.0 - 1.0) - 0.5) * 0.14;
            let dB = (max(length(qr) - rad, max(cutA, cutB)) + bump) * 0.76;
            if (dB < best.x) { best = vec2f(dB, 1.0); }
        }
    }

    let wallW = 3.05 + 0.54 * smoothstep(0.0, 3.6, p.y) + 0.34 * sin(pzLin * (2.0 * TAU / PERIOD_Z) + select(-0.9, 0.6, dx > 0.0));
    let wallGap = wallW - ax;
    var dCliff = (wallGap - 0.64) * 0.66;
    if (wallGap < 1.35) {
        let ySt = (p.y + 0.2) * 1.15;
        let rockStep = (floor(ySt) + smoothstep(0.12, 0.88, fract(ySt)) - 0.5) * 0.24;
        let ridgeCrag = (1.0 - abs(noise2Z(vec2f(p.y * 1.15 + p.x * 0.75, pzLin * 1.0), 24.0) * 2.0 - 1.0) - 0.5) * 0.68;
        let ridgeCrag2 = (1.0 - abs(noise2Z(vec2f(p.y * 3.4 - p.x * 2.2, pzLin * 3.0), 72.0) * 2.0 - 1.0) - 0.5) * 0.26;
        let crag = (noise2Z(vec2f(p.y * 0.85 + p.x * 0.55, pzLin * 0.75), 18.0) - 0.5) * 0.62 + ridgeCrag + ridgeCrag2;
        dCliff = (wallGap + crag + rockStep * 0.28) * 0.66;
    }
    if (dCliff < best.x) { best = vec2f(dCliff, 1.0); }

    let dMapleBound = max(0.85 - ax, max(0.75 - p.y, p.y - 5.15));
    if (dMapleBound < 0.38) {
        let tStep = 6.0;
        let tIdx = floor(pzLin / tStep);
        let tMod = wrapMod(tIdx, 4.0);
        let tz = wrapMod(pzLin, tStep) - 0.5 * tStep;
        let side = select(-1.0, 1.0, dx >= 0.0);
        let th1 = hash21(vec2f(tMod * 9.7 + side * 4.1, 7.3));
        let th2 = hash21(vec2f(tMod * 13.3 - side * 6.7, 17.9));
        let treeZ = (th1 - 0.5) * 1.05;
        let baseX = 3.50 + 0.32 * th2;
        let crownY = 3.55 + 0.72 * th1;
        let crownX = 1.72 + 0.56 * th2;

        let pTree = vec3f(ax, p.y, tz);
        let trA = vec3f(baseX + 1.65, 0.80, treeZ);
        let trMid = vec3f(baseX - 0.15, 2.48 + 0.32 * th2, clamp(treeZ + (th2 - 0.5) * 0.30, -1.55, 1.55));
        let zTip1 = clamp(treeZ + (th1 - 0.5) * 0.52, -1.50, 1.50);
        let zTip2 = clamp(treeZ - (th2 - 0.5) * 0.85, -1.50, 1.50);
        let zTip3 = clamp(treeZ + (th2 - 0.5) * 0.85, -1.50, 1.50);
        let trTip = vec3f(crownX - 0.05, crownY + 0.12, zTip1);
        let br2Tip = vec3f(crownX + 0.65, crownY + 0.68, zTip2);
        let br3Tip = vec3f(crownX + 0.30, crownY - 0.18, zTip3);
        let dTrunk = min(sdSegment(pTree, trA, trMid, 0.16, 0.095),
                         min(sdSegment(pTree, trMid, trTip, 0.088, 0.032),
                             min(sdSegment(pTree, trMid, br2Tip, 0.078, 0.028),
                                 sdSegment(pTree, trMid, br3Tip, 0.068, 0.024))));
        if (dTrunk < best.x) { best = vec2f(dTrunk, 5.0); }

        if (p.y > 2.35) {
            let c1 = vec3f(crownX - 0.05, crownY + 0.16, zTip1);
            let c2 = vec3f(crownX + 0.62, crownY + 0.70, zTip2);
            let c3 = vec3f(crownX + 0.32, crownY - 0.12, zTip3);
            let dFan1 = (length((pTree - c1) / vec3f(1.08, 0.38, 1.16)) - 1.0) * 0.42;
            let dFan2 = (length((pTree - c2) / vec3f(1.18, 0.42, 1.24)) - 1.0) * 0.44;
            let dFan3 = (length((pTree - c3) / vec3f(0.92, 0.34, 1.02)) - 1.0) * 0.38;
            let dRaw = min(min(dFan1, dFan2), dFan3);
            var dCrown = (dRaw - 0.32) * 0.48;
            if (dRaw < 0.42) {
                let leafCoarse = (noise2Z(vec2f((ax - p.y * 0.75) * 2.4, pzLin * 2.0), 48.0) - 0.5) * 0.38;
                let leafLace = (1.0 - abs(noise2Z(vec2f((ax + p.y * 1.2) * 7.2, pzLin * 6.0), 144.0) * 2.0 - 1.0) - 0.5) * 0.22;
                let leafCut = leafCoarse + leafLace;
                dCrown = min(min(dFan1 + leafCut, dFan2 + leafCut * 0.92), dFan3 + leafCut * 0.88) * 0.48;
            }
            if (dCrown < best.x) { best = vec2f(dCrown, 4.0); }
        }
    } else if (dMapleBound < best.x) {
        best = vec2f(dMapleBound, 4.0);
    }

    let dBridgeBox = max(abs(bz) - 0.86, max(ax - 3.85, max(0.0 - p.y, p.y - 3.55)));
    if (dBridgeBox < 0.45) {
        let archY = 2.48 - 0.052 * dx * dx;
        let dDeck = sdBox(vec3f(dx, p.y - archY, bz), vec3f(3.65, 0.13, 0.64));
        let dGirder = sdBox(vec3f(dx, p.y - (archY - 0.15), abs(bz) - 0.52), vec3f(3.65, 0.09, 0.08));
        let dRailTop = sdBox(vec3f(dx, p.y - (archY + 0.60), abs(bz) - 0.56), vec3f(3.65, 0.062, 0.060));
        let dRailMid = sdBox(vec3f(dx, p.y - (archY + 0.33), abs(bz) - 0.56), vec3f(3.65, 0.044, 0.046));
        let postCell = abs(fract(dx * 1.65 + 0.5) - 0.5) / 1.65;
        var dBalust = sdBox(vec3f(postCell, p.y - (archY + 0.31), abs(bz) - 0.56), vec3f(0.048, 0.31, 0.048));
        dBalust = max(dBalust, ax - 3.55);
        let dNewel = sdBox(vec3f(abs(dx) - 0.02, p.y - (archY + 0.44), abs(bz) - 0.56), vec3f(0.085, 0.42, 0.085));
        let dBridge = min(min(dDeck, dGirder), min(min(dRailTop, dRailMid), min(dBalust, dNewel))) * 0.68;
        if (dBridge < best.x) { best = vec2f(dBridge, 2.0); }

        let dPier = sdBox(vec3f(ax - 3.15, p.y - 1.05, bz), vec3f(0.45, 1.25, 0.72));
        if (dPier < best.x) { best = vec2f(dPier, 3.0); }
    } else if (dBridgeBox < best.x) {
        best = vec2f(dBridgeBox, 2.0);
    }

    return best;
}

fn riverObstacleDist(p : vec3f, zScroll : f32) -> f32 {
    let pzLin = p.z + zScroll;
    let cx = gorgeCenterX(pzLin);
    let dx = p.x - cx;
    let ax = abs(dx);

    let crag = (noise2Z(vec2f(p.y * 0.85 + p.x * 0.55, pzLin * 0.75), 18.0) * 0.65
              + noise2Z(vec2f(p.y * 2.1 + p.x * 1.4, pzLin * 2.0), 48.0) * 0.35 - 0.5) * 0.86;
    let wallW = 3.05 + 0.52 * smoothstep(0.0, 3.6, p.y) + 0.34 * sin(pzLin * (2.0 * TAU / PERIOD_Z) + select(-0.9, 0.6, dx > 0.0));
    var dObs = ((wallW - ax) + crag) * 0.76;

    if (ax < 3.1) {
        let bStep = 6.0;
        let kIdx = floor(pzLin / bStep);
        let kMod = wrapMod(kIdx, 4.0);
        let kz = wrapMod(pzLin, bStep) - 0.5 * bStep;
        for (var k : i32 = 0; k < 2; k = k + 1) {
            let fk = f32(k);
            let h1 = hash21(vec2f(kMod * 11.7 + fk * 7.3, 5.1));
            let h2 = hash21(vec2f(kMod * 17.1 + fk * 3.9, 19.7));
            let bx = (h1 - 0.5) * 3.4;
            let bzPos = (h2 - 0.5) * 3.8;
            let rad = 0.52 + 0.30 * hash21(vec2f(kMod * 5.9 + fk * 13.1, 11.3));
            let q = vec3f(dx - bx, (p.y + 0.16) * 1.42, kz - bzPos);
            let bump = (noise2Z(vec2f(p.x * 3.0, pzLin * 3.0), 72.0) - 0.5) * 0.14;
            dObs = min(dObs, (length(q) - rad + bump) * 0.78);
        }
    }
    return dObs;
}

fn shadeAutumnSolid(p : vec3f, nIn : vec3f, matId : f32, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let mAmt = sat(uniforms.maple);
    let lfAmt = sat(uniforms.leaves);
    let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);

    let tex = fbm3Z(vec2f((p.x + p.y) * 1.9, pzLin * 1.5), 36.0);
    let fine = noise2Z(vec2f(p.x * 11.0 + p.y * 9.0, pzLin * 10.0), 240.0);
    let faultA = 1.0 - abs(noise2Z(vec2f(p.y * 3.8 + p.x * 2.8, pzLin * 3.5), 84.0) * 2.0 - 1.0);
    let faultB = 1.0 - abs(noise2Z(vec2f(p.y * 9.5 - p.x * 6.5, pzLin * 8.0), 192.0) * 2.0 - 1.0);
    let rockAO = smoothstep(0.08, 0.54, faultA) * mix(0.58, 1.0, smoothstep(0.10, 0.58, faultB));
    var n = normalize(nIn + vec3f((fine - 0.5) * 0.44 + (faultB - 0.5) * 0.50, (tex - 0.5) * 0.30 + (faultA - 0.5) * 0.36, (fine - 0.5) * 0.44));
    var albedo = vec3f(0.2);
    var roughness = 0.86;
    var sssLeaf = 0.0;
    var cavAO = 1.0;

    if (matId < 1.5) {
        let wetBand = 1.0 - smoothstep(-0.12, 0.44, p.y);
        let strata = 0.5 + 0.5 * sin(p.y * 10.0 + tex * 4.0);
        var rock = mix(vec3f(0.038, 0.042, 0.042), vec3f(0.21, 0.20, 0.175), sat(tex * 0.42 + strata * 0.22 + faultA * 0.36));
        rock *= mix(0.50, 1.08, rockAO);
        rock = mix(rock, rock * 0.50, wetBand);
        let mossMask = smoothstep(0.32, 0.80, n.y + (tex - 0.46) * 0.40) * smoothstep(0.06, 0.40, p.y) * (0.42 + 0.58 * fine);
        let mossCol = mix(vec3f(0.026, 0.082, 0.014), vec3f(0.19, 0.29, 0.032), sat(fine * 0.6 + tex * 0.4));
        albedo = mix(rock, mossCol, sat(mossMask * 0.86));
        roughness = mix(mix(0.84, 0.92, mossMask), 0.20, wetBand * (1.0 - mossMask * 0.6));
        cavAO = mix(0.68, 1.0, rockAO);

        if (lfAmt > 0.02) {
            let leafPatch = fbm3Z(vec2f(p.x * 2.8 + 1.4, pzLin * 2.5), 60.0);
            let leafDot = noise2Z(vec2f(p.x * 28.0 + leafPatch * 2.0, pzLin * 28.0), 672.0);
            let leafDot2 = noise2Z(vec2f(p.x * 58.0 - leafPatch * 1.6, pzLin * 56.0), 1344.0);
            let onFlatTop = smoothstep(0.62, 0.88, nIn.y) * smoothstep(0.04, 0.24, p.y) * (1.0 - smoothstep(1.25, 2.2, p.y));
            let leafMask = smoothstep(0.84 - 0.18 * lfAmt, 0.92 - 0.14 * lfAmt, leafDot * 0.42 + leafDot2 * 0.58) * onFlatTop;
            let leafCol = mix(vec3f(0.56, 0.048, 0.022), vec3f(0.88, 0.24, 0.038), leafDot2) * (0.55 + 0.65 * mAmt);
            albedo = mix(albedo, leafCol, sat(leafMask * 0.92));
        }
    } else if (matId < 2.5) {
        let grain = noise2Z(vec2f(p.x * 20.0, p.y * 8.0 + pzLin * 4.0), 96.0);
        let vermDark = vec3f(0.24, 0.044, 0.030);
        let vermMid = vec3f(0.58, 0.125, 0.076);
        albedo = mix(vermDark, vermMid, sat(tex * 0.48 + grain * 0.52));
        albedo *= (0.76 + 0.28 * sat(nIn.y * 0.5 + 0.5));
        n = normalize(nIn + vec3f((grain - 0.5) * 0.16, 0.0, (grain - 0.5) * 0.16));
        roughness = 0.48;
    } else if (matId < 3.5) {
        let courseY = fract(p.y * 4.5);
        let mortar = 1.0 - smoothstep(0.04, 0.14, min(courseY, 1.0 - courseY));
        let stone = mix(vec3f(0.08, 0.08, 0.074), vec3f(0.24, 0.22, 0.19), sat(tex * 0.58 + fine * 0.42)) * (1.0 - mortar * 0.34);
        albedo = mix(stone, vec3f(0.05, 0.13, 0.022), smoothstep(0.45, 0.82, tex) * 0.52);
        cavAO = 1.0 - mortar * 0.30;
    } else if (matId < 4.5) {
        let axM = abs(p.x - gorgeCenterX(pzLin));
        let leafA = fbm3Z(vec2f((axM - p.y) * 2.6, pzLin * 2.5), 60.0);
        let leafB = noise2Z(vec2f((axM - p.y * 1.3) * 9.5, pzLin * 9.0), 216.0);
        let leafC = noise2Z(vec2f(p.y * 18.0 - axM * 14.0, pzLin * 17.0), 408.0);
        let deepCrim = vec3f(0.14, 0.012, 0.010);
        let scarlet = vec3f(0.76, 0.055, 0.022) * (0.60 + 0.65 * mAmt);
        let goldLeaf = vec3f(0.92, 0.44, 0.055) * sb;
        albedo = mix(deepCrim, scarlet, smoothstep(0.16, 0.62, leafA * 0.54 + leafB * 0.46));
        albedo = mix(albedo, goldLeaf, smoothstep(0.60, 0.88, leafB * 0.46 + leafC * 0.54) * 0.62);
        n = normalize(nIn + vec3f((leafC - 0.5) * 0.58, (leafB - 0.5) * 0.46, (leafA - 0.5) * 0.54));
        sssLeaf = (0.35 + 0.65 * leafC) * pow(max(1e-4, sat(dot(ray, sunDir) * 0.5 + 0.5)), 1.8) * sb;
        roughness = 0.72;
    } else {
        let barkRidge = 1.0 - abs(noise2Z(vec2f(p.y * 14.0 + p.x * 8.0, pzLin * 8.0), 192.0) * 2.0 - 1.0);
        albedo = mix(vec3f(0.024, 0.018, 0.014), vec3f(0.095, 0.072, 0.054), sat(tex * 0.45 + barkRidge * 0.55));
        albedo = mix(albedo, vec3f(0.036, 0.084, 0.018), smoothstep(0.46, 0.84, nIn.y + barkRidge * 0.35) * 0.50);
        n = normalize(nIn + vec3f((barkRidge - 0.5) * 0.38, 0.0, (fine - 0.5) * 0.32));
        roughness = 0.90;
    }

    let dap = fbm3Z(vec2f((p.x - p.y * 0.4) * 1.5, pzLin * 1.25), 30.0);
    let sunPatch = smoothstep(0.34, 0.72, dap);
    let ndl = sat(dot(n, sunDir));
    let hVec = normalize(sunDir - ray);
    let specPow = mix(46.0, 8.0, roughness);
    let spec = pow(max(1e-4, sat(dot(n, hVec))), specPow) * sq(1.0 - roughness) * 0.55 * sb;
    let amb = mix(vec3f(0.075, 0.070, 0.066), vec3f(0.24, 0.20, 0.14), sat(n.y * 0.5 + 0.5)) * cavAO;
    let sunLit = vec3f(1.52, 1.20, 0.72) * ndl * (0.28 + 0.72 * sunPatch) * sb * mix(0.65, 1.0, cavAO);
    let leafGlow = vec3f(0.94, 0.20, 0.04) * sssLeaf * 0.46 * (0.58 + 0.62 * mAmt);
    return albedo * (amb + sunLit) + leafGlow + vec3f(0.95, 0.84, 0.62) * spec;
}

fn shadeRapids(p : vec3f, ray : vec3f, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let rapAmt = sat(uniforms.rapids);
    let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);

    let rA = sin(pzLin * (6.0 * TAU / PERIOD_Z) - t * 3.0 + sin(p.x * 2.6) * 1.1) * 0.42;
    let rB = noise2Z(vec2f(p.x * 4.8 + 0.25 * sin(t), pzLin * 5.0 - 0.4 * sin(t)), 120.0) - 0.5;
    let rC = noise2Z(vec2f(p.x * 12.5 - 0.22 * cos(t), pzLin * 12.0), 288.0) - 0.5;
    let amp = 0.06 + 0.10 * rapAmt;
    let wn = normalize(vec3f((rA * 0.25 + rB * 0.62 + rC * 0.38) * amp, 1.0, (rA * 0.42 - rB * 0.55 + rC * 0.42) * amp));

    let rockDist = riverObstacleDist(vec3f(p.x, 0.04, p.z), zScroll);
    let upDist1 = riverObstacleDist(vec3f(p.x, 0.04, p.z + 0.75), zScroll);
    let upDist2 = riverObstacleDist(vec3f(p.x, 0.04, p.z + 1.55), zScroll);
    let rockChurn = 1.0 - smoothstep(0.0, 0.52, rockDist);
    let wakeTrail = sat((1.0 - smoothstep(0.0, 0.46, upDist1)) * 0.72 + (1.0 - smoothstep(0.0, 0.40, upDist2)) * 0.48);

    let deepRiver = vec3f(0.010, 0.050, 0.046);
    let shallowAmber = vec3f(0.068, 0.070, 0.034);
    let waterBody = mix(deepRiver, shallowAmber, sat(rockChurn * 0.55 + (rB + 0.5) * 0.22));

    var reflDir = reflect(ray, wn);
    reflDir.y = max(0.015, reflDir.y);
    let reflSky = evalAutumnSky(normalize(reflDir), sunDir);
    let bankShade = smoothstep(0.10, 0.65, reflDir.y);
    let reflCol = mix(vec3f(0.025, 0.042, 0.022), reflSky * 0.62, bankShade);
    let fres = mix(0.10, 0.78, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 3.2));
    var col = mix(waterBody, reflCol, fres);

    let hVec = normalize(sunDir - ray);
    let glint = pow(max(1e-4, sat(dot(wn, hVec))), 54.0) * 0.76 * sb;
    col += vec3f(1.08, 0.86, 0.50) * glint;

    let laceA = fbm3Z(vec2f(p.x * 3.8 + 0.22 * sin(t), pzLin * 2.5), 60.0);
    let laceB = noise2Z(vec2f(p.x * 13.0 + laceA * 2.4, pzLin * 6.0), 144.0);
    let boulderFoam = rockChurn * smoothstep(0.28, 0.70, laceA * 0.48 + laceB * 0.52) * (0.62 + 0.52 * rapAmt);
    let trailStreak = wakeTrail * smoothstep(0.50, 0.86, laceB * 0.62 + laceA * 0.38) * (0.48 + 0.62 * rapAmt);
    let fineCurrent = smoothstep(0.78 - 0.10 * rapAmt, 0.94 - 0.06 * rapAmt, laceB * 0.66 + laceA * 0.34 + rA * 0.14) * (0.22 + 0.36 * rapAmt);
    let foamMask = sat(max(max(boulderFoam * 1.15, trailStreak * 0.84), fineCurrent * 0.52));
    let foamCol = mix(vec3f(0.54, 0.62, 0.60), vec3f(0.92, 0.90, 0.84), sat(sb * 0.55 + 0.35));
    col = mix(col, foamCol, foamMask * 0.88);
    return col;
}

fn applyAutumnAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32) -> vec3f {
    let mAmt = sat(uniforms.mist);
    let sb = sat(uniforms.sunbeams);
    let lfAmt = sat(uniforms.leaves);
    var outCol = col;
    if (ray.z <= 0.12) { return outCol; }

    if (mAmt > 0.02 || sb > 0.02) {
        var mistAcc = vec3f(0.0);
        let sStep = 6.0;
        let k0 = floor((eye.z + zScroll) / sStep);
        for (var k : i32 = 0; k < 4; k = k + 1) {
            let idx = k0 + f32(k);
            let mMod = wrapMod(idx, 4.0);
            let sz = (idx + 0.5) * sStep - zScroll;
            let st = (sz - eye.z) / ray.z;
            if (st <= 2.2 || st >= depth || st > 28.0) { continue; }
            let sp = eye + ray * st;
            if (sp.y < -0.1 || sp.y > 4.6) { continue; }
            let cx = gorgeCenterX(sz + zScroll);
            let rangeFade = smoothstep(2.4, 6.2, st) * (1.0 - smoothstep(18.0, 27.0, st));

            if (mAmt > 0.02 && sp.y < 2.6) {
                let wisp = fbm4(vec2f((sp.x - cx) * 0.95 + 0.25 * sin(t + mMod), sp.y * 1.35 - 0.20 * cos(t)));
                let mEnv = exp(-sq((sp.x - cx) * 0.42)) * exp(-sq((sp.y - 0.75) * 0.95));
                mistAcc += vec3f(0.86, 0.74, 0.52) * mEnv * smoothstep(0.32, 0.78, wisp) * rangeFade * mAmt * 0.22;
            }
            if (sb > 0.02) {
                let beamX = cx + 0.55 - (4.4 - sp.y) * 0.52 + 0.30 * sin(mMod * 2.1);
                let bEnv = exp(-sq((sp.x - beamX) * 0.92)) * smoothstep(0.0, 0.85, sp.y) * (1.0 - smoothstep(3.2, 4.5, sp.y));
                let rayStripe = 0.45 + 0.55 * sin((sp.x - beamX) * 5.2 + 0.22 * sin(t + mMod * 1.6));
                mistAcc += vec3f(1.04, 0.82, 0.46) * bEnv * rayStripe * rangeFade * sb * 0.14;
            }
        }
        outCol += mistAcc;
    }

    if (lfAmt > 0.02) {
        let lStep = 4.0;
        let k0 = floor((eye.z + zScroll) / lStep);
        for (var k : i32 = 0; k < 4; k = k + 1) {
            let idx = k0 + f32(k);
            let lMod = wrapMod(idx, 6.0);
            let lz = (idx + 0.45) * lStep - zScroll;
            let lt = (lz - eye.z) / ray.z;
            if (lt <= 1.4 || lt >= depth || lt > 16.0) { continue; }
            let lp = eye + ray * lt;
            if (lp.y < 0.15 || lp.y > 3.6) { continue; }
            let cx = gorgeCenterX(lz + zScroll);
            let loc = vec2f(lp.x - cx + 0.32 * sin(t + lMod * 1.4), lp.y + 0.28 * cos(t + lMod)) * 2.0;
            let cell = floor(loc);
            let cf = fract(loc) - vec2f(0.5);
            let lh = hash21(cell + vec2f(lMod * 13.0, 29.0));
            if (lh > 0.90 - 0.09 * lfAmt) {
                let jc = (vec2f(hash21(cell + vec2f(3.7)), hash21(cell + vec2f(8.3))) - vec2f(0.5)) * 0.55;
                let q = cf - jc;
                let a = t + lh * TAU;
                let qr = vec2f(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
                let leafDot = exp(-sq(qr.x * 16.0) - sq(qr.y * 24.0));
                if (leafDot > 0.08) {
                    let rangeFade = smoothstep(1.5, 3.0, lt) * (1.0 - smoothstep(11.0, 15.5, lt));
                    let lCol = mix(vec3f(0.76, 0.12, 0.04), vec3f(0.96, 0.48, 0.08), hash21(cell + vec2f(15.1)));
                    outCol = mix(outCol, lCol, sat(leafDot * rangeFade * 0.92 * lfAmt));
                }
            }
        }
    }
    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.25 + 0.10 * sin(t);
    let eyeX = gorgeCenterX(zScroll) + swayX;
    let eyeY = 1.22 + 0.025 * cos(2.0 * t);
    let eye = vec3f(eyeX, eyeY, 0.0);
    let lookAt = vec3f(gorgeCenterX(zScroll + 12.0) + swayX * 0.22, 1.48, 12.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(0.32, 0.64, 0.70));

    let maxDist = 42.0;
    let skyCol = evalAutumnSky(ray, sunDir);
    var col = skyCol;
    var bestT = maxDist;

    var waterT = maxDist;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    var tm = 0.24;
    var prevT = tm;
    var hitSolid = false;
    var hp = eye;
    var matId = 1.0;
    let solidMax = min(maxDist - 1.0, 38.0);
    for (var i : i32 = 0; i < 48; i = i + 1) {
        if (tm >= solidMax) { break; }
        let p = eye + ray * tm;
        if (p.y > 5.8 && ray.y > 0.0) { break; }
        let m = mapAutumnGorge(p, zScroll);
        let eps = 0.012 + 0.0012 * tm;
        if (m.x < eps) {
            var lo = prevT;
            var hi = tm;
            for (var b : i32 = 0; b < 2; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                if (mapAutumnGorge(eye + ray * mid, zScroll).x < 0.012 + 0.0012 * mid) { hi = mid; } else { lo = mid; }
            }
            hp = eye + ray * hi;
            matId = mapAutumnGorge(hp, zScroll).y;
            bestT = hi;
            hitSolid = true;
            break;
        }
        prevT = tm;
        tm += max(0.030 + 0.011 * tm, m.x * 0.80);
    }

    if (waterT < bestT && waterT < maxDist - 1.0) {
        bestT = waterT;
        col = shadeRapids(eye + ray * waterT, ray, zScroll, t, sunDir);
    } else if (hitSolid) {
        let e = 0.018;
        let d0 = mapAutumnGorge(hp, zScroll).x;
        let n = normalize(vec3f(
            mapAutumnGorge(hp + vec3f(e, 0.0, 0.0), zScroll).x - d0,
            mapAutumnGorge(hp + vec3f(0.0, e, 0.0), zScroll).x - d0,
            mapAutumnGorge(hp + vec3f(0.0, 0.0, e), zScroll).x - d0
        ) + vec3f(1e-6));
        col = shadeAutumnSolid(hp, n, matId, ray, zScroll, sunDir);
    }

    if (bestT < maxDist - 1.2) {
        let mistAmt = sat(uniforms.mist);
        let fog = 1.0 - exp(-max(0.0, bestT - 6.5) * (0.020 + 0.028 * mistAmt));
        let farFade = smoothstep(24.0, 38.0, bestT);
        let hazeCol = mix(vec3f(0.24, 0.22, 0.18), vec3f(0.70, 0.58, 0.42), sat(uniforms.sunbeams * 0.65 + 0.25));
        col = mix(col, hazeCol, sat(fog * 0.58));
        col = mix(col, skyCol, farFade);
    }

    col = applyAutumnAtmosphere(eye, ray, col, bestT, zScroll, t);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution : vec2f,
    time : f32,
    travel : f32,
    drift : f32,
    altitude : f32,
    canopy : f32,
    sunbeams : f32,
    leaves : f32,
    mist : f32,
    warmth : f32,
    _pad : f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;
const BAY_Z : f32 = 3.0;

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

fn sdSegment(p : vec3f, a : vec3f, b : vec3f, ra : f32, rb : f32) -> f32 {
    let pa = p - a;
    let ba = b - a;
    let h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

fn trailCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.82 * sin(a) - 0.30 * cos(2.0 * a + 0.5);
}

fn forestBankBase(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let cx = trailCenterX(pzLin);
    let dx = xz.x - cx;
    let leftBank = smoothstep(0.95, 4.8, -dx) * 0.85;
    let rightBank = smoothstep(1.15, 5.6, dx) * 0.52;
    return leftBank + rightBank;
}

fn forestGroundY(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let cx = trailCenterX(pzLin);
    let dx = xz.x - cx;
    let ax = abs(dx);
    let leftBank = smoothstep(0.95, 4.8, -dx) * 0.85;
    let rightBank = smoothstep(1.15, 5.6, dx) * 0.52;
    let mound = (fbm3Z(vec2f(xz.x * 0.72, pzLin * 0.5), 12.0) - 0.45) * 0.28 * smoothstep(0.85, 2.4, ax);
    let ruts = -0.045 * exp(-sq((ax - 0.42) * 3.8));
    return leftBank + rightBank + mound + ruts;
}

fn evalBirchSky(rd : vec3f, sunDir : vec3f) -> vec3f {
    let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);
    let up = sat(rd.y);
    let az = atan2(rd.x, max(rd.z, 0.001));
    let cosT = dot(rd, sunDir);
    let sunDot = sat(cosT);
    let g = 0.64;
    let hg = (1.0 - g * g) / (4.0 * PI * pow(max(0.08, 1.0 + g * g - 2.0 * g * cosT), 1.5));
    let mie = sat(hg * 0.25) * exp(-up * 3.8);

    let zenBlue = vec3f(0.22, 0.34, 0.48);
    let midGold = vec3f(0.86, 0.74, 0.48) * sb;
    let horMist = vec3f(0.72, 0.62, 0.38) * sb;
    var sky = mix(horMist, midGold, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenBlue, smoothstep(0.22, 0.68, up));
    sky += vec3f(1.10, 0.86, 0.48) * (pow(max(1e-4, sunDot), 7.0) * 0.48 + mie * 0.36) * sb;

    let woodTop = 0.42 + 0.14 * fbm4(vec2f(az * 6.4 + 1.1, 2.5));
    if (rd.y < woodTop) {
        let aa = 1.0 - smoothstep(woodTop - 0.016, woodTop, rd.y);
        let foil = fbm4(vec2f(az * 22.0, rd.y * 26.0));
        let hillShade = fbm4(vec2f(az * 7.5 + 3.2, rd.y * 10.0));
        let sUA = az * 18.0;
        let ciA = floor(sUA);
        let cfA = fract(sUA);
        let hPosA = 0.22 + 0.56 * hash21(vec2f(ciA, 13.7));
        let hVisA = step(0.42, hash21(vec2f(ciA, 29.1)));
        let hWA = 0.045 + 0.045 * hash21(vec2f(ciA, 47.3));
        let trA = (1.0 - smoothstep(hWA * 0.4, hWA, abs(cfA - hPosA))) * hVisA;

        let sUB = az * 31.0 + 4.3;
        let ciB = floor(sUB);
        let cfB = fract(sUB);
        let hPosB = 0.20 + 0.60 * hash21(vec2f(ciB, 61.9));
        let hVisB = step(0.54, hash21(vec2f(ciB, 73.3)));
        let hWB = 0.035 + 0.035 * hash21(vec2f(ciB, 89.7));
        let trB = (1.0 - smoothstep(hWB * 0.4, hWB, abs(cfB - hPosB))) * hVisB;

        let farStem = sat(trA * 0.55 + trB * 0.35) * (1.0 - smoothstep(0.10, 0.30, rd.y));
        let deepWood = vec3f(0.085, 0.068, 0.024);
        let amberCanopy = mix(deepWood, vec3f(0.52, 0.31, 0.072) * sb, sat(foil * 0.65 + hillShade * 0.35));
        var farBirch = mix(amberCanopy, vec3f(0.62, 0.57, 0.48) * sb, farStem * 0.42);
        let mistCol = mix(vec3f(0.28, 0.22, 0.12), vec3f(0.66, 0.50, 0.26) * sb, sat(pow(max(1e-4, sunDot), 1.3) * 0.72 + 0.28));
        farBirch = mix(farBirch, mistCol, sat(0.32 + 0.40 * (1.0 - smoothstep(-0.02, 0.22, rd.y))));
        sky = mix(sky, farBirch, aa * 0.92);
    }
    return sky;
}

fn mapBirchForest(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let cx = trailCenterX(pzLin);
    let dx = p.x - cx;
    let ax = abs(dx);
    let side = select(-1.0, 1.0, dx >= 0.0);

    let gY = select(forestBankBase(p.xz, zScroll) + 0.16, forestGroundY(p.xz, zScroll), p.y < 1.85);
    var best = vec2f(p.y - gY, 1.0);

    if (ax > 0.35 && ax < 7.2 && p.y < 7.5) {
        let bIdx = floor(pzLin / BAY_Z);
        let bMod = wrapMod(bIdx, 8.0);
        let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;

        let h1 = hash21(vec2f(bMod * 11.7 + side * 5.3, 3.1));
        let h2 = hash21(vec2f(bMod * 7.3 - side * 9.1, 17.9));
        let h3 = hash21(vec2f(bMod * 19.1 + side * 3.7, 29.3));

        let tX1 = 1.68 + 0.95 * h1;
        let tZ1 = (h2 - 0.5) * 1.10;
        let baseY1 = forestBankBase(vec2f(cx + side * tX1, p.z - bz + tZ1), zScroll);
        let leanX1 = (h3 - 0.5) * 0.42 - 0.08;
        let swayBend = 0.06 * sin(p.y * 0.85 + bMod * 1.9);
        let rad1 = (0.115 + 0.062 * h3) * mix(1.22, 0.62, sat((p.y - baseY1) / 6.5));
        let flare1 = 0.055 * exp(-max(0.0, p.y - baseY1) * 2.8);
        let q1 = vec2f(ax - (tX1 + leanX1 * sat((p.y - baseY1) / 5.5) + swayBend), bz - tZ1);
        var dT1 = length(q1) - (rad1 + flare1);
        dT1 = max(dT1, baseY1 - 0.35 - p.y);
        if (dT1 < best.x) { best = vec2f(dT1, 2.0); }

        let hBr = hash21(vec2f(bMod * 23.7 + side * 11.3, 41.9));
        if (p.y > baseY1 + 2.35 && hBr > 0.28) {
            let brY = baseY1 + 2.75 + 1.65 * h2;
            let rootX = tX1 + leanX1 * sat((brY - baseY1) / 5.5) + 0.06 * sin(brY * 0.85 + bMod * 1.9);
            let reachDir = select(1.0, -1.0, hBr > 0.82);
            let spanX = 0.85 + 0.95 * h1;
            let s = sat((rootX - ax) * reachDir / max(0.3, spanX));
            let lift = 0.55 + 0.88 * h3;
            let droop = 0.45 + 0.75 * fract(h1 * 3.7 + h2 * 2.3);
            let wobble = 0.055 * s * sin(s * 9.5 + bMod * 3.1 + side * 1.7);
            let archY = brY + lift * (1.65 * s - droop * s * s) + wobble;
            let archZ = clamp(tZ1 + (h3 - 0.5) * 1.25 * s + 0.14 * s * sin(s * PI + h1 * 4.0), -1.38, 1.38);
            let bRad = mix(0.036, 0.018, s);
            var dBr = length(vec2f(p.y - archY, bz - archZ)) - bRad;
            let xLo = min(rootX, rootX - reachDir * spanX);
            let xHi = max(rootX, rootX - reachDir * spanX);
            dBr = max(dBr, max(ax - xHi, xLo - ax));
            dBr *= 0.72;
            if (dBr < best.x) { best = vec2f(dBr, 4.0); }
        }

        let tX2 = 3.55 + 1.75 * h2;
        let tZ2 = (h3 - 0.5) * 1.18;
        let rad2 = (0.095 + 0.052 * h1) * mix(1.18, 0.65, sat(p.y / 6.5));
        let dT2 = length(vec2f(ax - (tX2 + (h1 - 0.5) * 0.35), bz - tZ2)) - rad2;
        if (dT2 < best.x) { best = vec2f(dT2, 2.0); }

        if (h1 > 0.56 && p.y < baseY1 + 0.68) {
            let bq = vec3f(ax - (tX1 + 0.62), (p.y - (baseY1 + 0.12)) * 1.55, bz - (tZ1 + 0.44));
            let bRad = 0.28 + 0.14 * h2;
            let cutA = abs(bq.x * 0.76 + bq.y * 0.60) - bRad * 0.78;
            let cutB = abs(bq.z * 0.74 - bq.x * 0.44 + bq.y * 0.48) - bRad * 0.80;
            let cragB = (noise2Z(vec2f(p.x * 5.2, pzLin * 5.0), 120.0) - 0.5) * 0.11;
            let dBld = (max(length(bq) - bRad, max(cutA, cutB)) + cragB) * 0.78;
            if (dBld < best.x) { best = vec2f(dBld, 3.0); }
        }
    }

    return best;
}

fn shadeBirchForest(p : vec3f, nIn : vec3f, matId : f32, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let cx = trailCenterX(pzLin);
    let ax = abs(p.x - cx);
    let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);
    let lAmt = sat(uniforms.leaves);

    let dap = fbm3Z(vec2f((p.x - p.y * 0.65) * 1.5, (pzLin - p.y * 0.35) * 1.25), 30.0);
    let sunPatch = smoothstep(0.36, 0.70, dap);

    var n = nIn;
    var albedo = vec3f(0.2);

    if (matId < 1.5) {
        let grit = fbm3Z(vec2f(p.x * 2.2 + 0.6 * sin(pzLin * (TAU / 12.0)), pzLin * 2.0), 48.0);
        let patchDrift = fbm3Z(vec2f(p.x * 1.15 - grit * 1.4, pzLin * 1.0 + grit * 1.2), 24.0);
        let fineA = noise2Z(vec2f(p.x * 14.0 + patchDrift * 4.5, pzLin * 14.0 - grit * 4.2), 336.0);
        let fineB = noise2Z(vec2f(p.x * 34.0 - fineA * 3.2, pzLin * 34.0 + grit * 3.5), 816.0);
        let leafDot = noise2Z(vec2f(p.x * 58.0 + fineB * 2.8, pzLin * 58.0 - fineA * 2.6), 1392.0);
        let leafTex = sat(fineA * 0.42 + fineB * 0.36 + leafDot * 0.22);

        let axWarp = abs(p.x - cx + (grit - 0.5) * 0.95 + (patchDrift - 0.5) * 0.55);
        let onTrail = 1.0 - smoothstep(0.55, 1.58, axWarp);
        let fernClump = (1.0 - onTrail * 0.75) * smoothstep(0.36, 0.76, patchDrift * 0.58 + fineA * 0.42);
        let darkEarth = mix(vec3f(0.028, 0.018, 0.010), vec3f(0.068, 0.044, 0.024), fineB);
        let mossGreen = mix(vec3f(0.018, 0.056, 0.010), vec3f(0.095, 0.155, 0.022), sat(grit * 0.55 + fineA * 0.45));
        let russetFern = mix(vec3f(0.18, 0.078, 0.016), vec3f(0.38, 0.17, 0.028), fineB);
        let copperLeaf = mix(vec3f(0.28, 0.11, 0.016), vec3f(0.76, 0.46, 0.068), sat(fineB * 0.55 + leafDot * 0.45));

        albedo = mix(mossGreen, darkEarth, sat(onTrail * (0.42 + 0.58 * grit) + smoothstep(0.62, 0.88, patchDrift) * 0.28));
        albedo = mix(albedo, russetFern, fernClump * 0.62);
        let leafScatter = smoothstep(0.54 - 0.26 * lAmt, 0.80 - 0.20 * lAmt, leafTex + (patchDrift - 0.45) * 0.28 - onTrail * 0.10) * (0.36 + 0.64 * lAmt);
        albedo = mix(albedo, copperLeaf, sat(leafScatter * 0.88));
        let darkTwig = smoothstep(0.78, 0.94, 1.0 - abs(fineB * 2.0 - 1.0)) * smoothstep(0.45, 0.80, grit);
        albedo *= mix(1.0, 0.42, darkTwig * 0.55);
        n = normalize(nIn + vec3f((fineB - 0.5) * 0.42 + (leafDot - 0.5) * 0.22, 0.0, (fineA - 0.5) * 0.38 + (leafDot - 0.5) * 0.22));
    } else if (matId < 2.5) {
        let ringY = p.y * 14.0 + sin(p.x * 5.2 + pzLin * (TAU / 6.0)) * 0.85;
        let horizBand = noise2Z(vec2f(ringY, p.x * 2.4 + pzLin * 1.0), 24.0);
        let fineBark = noise2Z(vec2f(p.x * 11.0, p.y * 34.0 + pzLin * 4.0), 96.0);
        let lentThin = smoothstep(0.58, 0.78, 0.5 + 0.5 * sin(ringY * 3.1 + horizBand * 4.2)) * smoothstep(0.40, 0.76, fineBark);
        let lenticel = sat(smoothstep(0.60, 0.76, horizBand * 0.68 + fineBark * 0.32) + lentThin * 0.85);
        let peelPatch = smoothstep(0.64, 0.82, noise2Z(vec2f(p.y * 5.2, p.x * 3.8 + pzLin * 2.0), 48.0));
        let knots = smoothstep(0.70, 0.86, noise2Z(vec2f(p.x * 4.4 + p.y * 2.4, pzLin * 3.0), 72.0));
        let gY = forestGroundY(p.xz, zScroll);
        let darkBase = 1.0 - smoothstep(0.16, 0.98, p.y - gY);
        let baseMoss = (1.0 - smoothstep(0.05, 0.52, p.y - gY)) * smoothstep(0.35, 0.75, fineBark);

        let whiteBark = mix(vec3f(0.72, 0.70, 0.65), vec3f(0.96, 0.94, 0.88), sat(fineBark * 0.68 + 0.28));
        let peelAmber = vec3f(0.44, 0.24, 0.10);
        let charcoalBark = vec3f(0.014, 0.013, 0.012);
        let fissuredBase = mix(vec3f(0.014, 0.013, 0.012), vec3f(0.11, 0.095, 0.078), fineBark);
        albedo = mix(whiteBark, peelAmber, peelPatch * 0.58);
        albedo = mix(albedo, charcoalBark, sat(lenticel * 0.94 + knots * 0.86));
        albedo = mix(albedo, fissuredBase, darkBase * 0.94);
        albedo = mix(albedo, vec3f(0.045, 0.11, 0.020), baseMoss * 0.58);
        n = normalize(nIn + vec3f((fineBark - 0.5) * 0.34 + (lenticel - 0.5) * 0.26, (horizBand - 0.5) * 0.32 - lentThin * 0.24, (fineBark - 0.5) * 0.34));
    } else if (matId < 3.5) {
        let st = fbm3Z(vec2f(p.x * 4.0, pzLin * 4.0), 96.0);
        let granite = mix(vec3f(0.14, 0.14, 0.13), vec3f(0.28, 0.27, 0.24), st);
        albedo = mix(granite, vec3f(0.075, 0.16, 0.028), smoothstep(0.35, 0.78, nIn.y) * 0.78);
    } else {
        let twigTex = noise2Z(vec2f(p.y * 20.0, pzLin * 6.0), 144.0);
        albedo = mix(vec3f(0.032, 0.020, 0.014), vec3f(0.12, 0.078, 0.048), twigTex);
    }

    let ndl = sat(dot(n, sunDir));
    let amb = mix(vec3f(0.10, 0.095, 0.075), vec3f(0.28, 0.24, 0.15), sat(n.y * 0.5 + 0.5));
    let sunLit = vec3f(1.58, 1.18, 0.62) * ndl * (0.28 + 0.72 * sunPatch) * sb;
    return albedo * (amb + sunLit);
}

fn compositeBirchCanopy(eye : vec3f, ray : vec3f, bgCol : vec3f, depth : f32, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let cAmt = sat(uniforms.canopy);
    let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);
    let lAmt = sat(uniforms.leaves);
    if (ray.z <= 0.10) { return bgCol; }

    var accCol = vec3f(0.0);
    var trans = 1.0;

    if (cAmt > 0.02) {
        let cStep = 2.4;
        let uCan = (eye.z + zScroll) / cStep;
        let k0 = floor(uCan);
        let kFrac = fract(uCan);
        for (var k : i32 = 1; k <= 10; k = k + 1) {
            if (trans < 0.05) { break; }
            let idx = k0 + f32(k);
            let cMod = wrapMod(idx, 10.0);
            let cz = idx * cStep - zScroll;
            let ct = (cz - eye.z) / ray.z;
            if (ct <= 1.6 || ct >= depth || ct > 26.0) { continue; }
            let cp = eye + ray * ct;
            if (cp.y < 2.2 || cp.y > 7.8) { continue; }

            var stationFade = 1.0;
            if (k == 1) { stationFade = 1.0 - kFrac; } else if (k == 10) { stationFade = kFrac; }
            let cx = trailCenterX(cz + zScroll);
            let dx = cp.x - cx;
            let ax = abs(dx);
            let sway = 0.08 * sin(t + cMod * 1.4 + dx * 0.8);
            let archLow = 3.25 - 0.65 * smoothstep(0.6, 3.8, ax);
            let hMask = smoothstep(archLow - 0.4, archLow + 1.1, cp.y);
            if (hMask <= 0.01) { continue; }

            let lfA = fbm4(vec2f((dx + sway) * 1.45 + cMod * 2.7, cp.y * 1.55));
            let lfB = noise2(vec2f((dx + sway) * 6.8 - cMod * 3.1, cp.y * 7.6));
            let lfC = noise2(vec2f(dx * 16.0 + cMod * 5.3, cp.y * 17.0));
            let cluster = sat(lfA * 0.48 + lfB * 0.32 + lfC * 0.20);
            let thresh = 0.65 - 0.25 * cAmt - 0.08 * smoothstep(1.2, 4.2, ax);
            let alpha = smoothstep(thresh, thresh + 0.18, cluster) * hMask * stationFade;
            if (alpha > 0.02) {
                let rangeFade = smoothstep(1.8, 4.2, ct) * (1.0 - smoothstep(18.0, 25.5, ct));
                let aEff = sat(alpha * rangeFade * 0.88);
                let amberDark = vec3f(0.048, 0.024, 0.006);
                let birchGold = vec3f(0.46, 0.25, 0.036) * sb;
                let sunlitYellow = vec3f(0.92, 0.60, 0.11) * sb;
                let backLit = pow(max(1e-4, sat(dot(ray, sunDir))), 1.8) * (0.38 + 0.62 * lfC);
                var lfCol = mix(amberDark, birchGold, sat(smoothstep(0.22, 0.78, lfB * 0.58 + lfC * 0.42)));
                lfCol = mix(lfCol, sunlitYellow, sat(backLit * 0.58 + smoothstep(0.70, 0.94, lfC) * 0.44));
                let fog = 1.0 - exp(-max(0.0, ct - 7.5) * (0.026 + 0.028 * sat(uniforms.mist)));
                let fogCol = mix(vec3f(0.30, 0.22, 0.12), vec3f(0.76, 0.58, 0.30) * sb, pow(max(1e-4, sat(dot(ray, sunDir))), 1.4));
                lfCol = mix(lfCol, fogCol, sat(fog * 0.62));
                accCol += lfCol * aEff * trans;
                trans *= (1.0 - aEff);
            }
        }
    }

    var outCol = accCol + bgCol * trans;

    let sbAmt = sat(uniforms.sunbeams);
    if (sbAmt > 0.02) {
        var beamAcc = vec3f(0.0);
        let bStep = 4.0;
        let uB = (eye.z + zScroll) / bStep;
        let k0 = floor(uB);
        let kFrac = fract(uB);
        for (var k : i32 = 1; k <= 6; k = k + 1) {
            let idx = k0 + f32(k);
            let bMod = wrapMod(idx, 6.0);
            let sz = idx * bStep - zScroll;
            let st = (sz - eye.z) / ray.z;
            if (st <= 2.0 || st >= depth || st > 24.0) { continue; }
            let sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 5.5) { continue; }
            var stationFade = 1.0;
            if (k == 1) { stationFade = 1.0 - kFrac; } else if (k == 6) { stationFade = kFrac; }
            let cx = trailCenterX(sz + zScroll);
            let beamX = cx + 1.85 - (4.5 - sp.y) * 0.72 + 0.35 * sin(bMod * 2.1);
            let dxB = sp.x - beamX;
            let env = exp(-sq(dxB * 0.78)) * smoothstep(0.0, 0.85, sp.y) * (1.0 - smoothstep(3.5, 5.4, sp.y));
            let rayA = smoothstep(0.18, 0.88, 0.5 + 0.5 * sin(dxB * 5.0 + 0.22 * sin(t + bMod * 1.6)));
            let rayB = smoothstep(0.28, 0.92, 0.5 + 0.5 * sin(dxB * 10.6 - 0.18 * cos(t - bMod * 1.1) + 1.1));
            let stripe = 0.26 + 0.54 * rayA + 0.40 * rayB;
            let rangeFade = smoothstep(2.2, 5.4, st) * (1.0 - smoothstep(16.0, 23.5, st)) * stationFade;
            beamAcc += vec3f(1.08, 0.82, 0.40) * env * stripe * rangeFade * 0.165;
        }
        outCol += beamAcc * sbAmt;
    }

    if (lAmt > 0.02) {
        let pStep = 3.0;
        let k0 = floor((eye.z + zScroll) / pStep);
        for (var k : i32 = 0; k < 5; k = k + 1) {
            let idx = k0 + f32(k);
            let pMod = wrapMod(idx, 8.0);
            let pz = (idx + 0.42) * pStep - zScroll;
            let pt = (pz - eye.z) / ray.z;
            if (pt <= 1.2 || pt >= depth || pt > 15.0) { continue; }
            let pp = eye + ray * pt;
            if (pp.y < 0.2 || pp.y > 4.2) { continue; }
            let cx = trailCenterX(pz + zScroll);
            let fallT = fract(uniforms.time + pMod * 0.125);
            let leafLife = sin(fallT * PI);
            let loc = vec2f(pp.x - cx + 0.34 * sin(t + pMod * 1.7), pp.y + 0.70 * fallT) * 2.0;
            let cell = floor(loc);
            let cf = fract(loc) - vec2f(0.5);
            let ph = hash21(cell + vec2f(pMod * 11.0, 19.0));
            if (ph > 0.91 - 0.08 * lAmt) {
                let jc = (vec2f(hash21(cell + vec2f(4.3)), hash21(cell + vec2f(8.9))) - vec2f(0.5)) * 0.52;
                let q = cf - jc;
                let a = t + ph * TAU;
                let ca = cos(a);
                let sa = sin(a);
                let qr = vec2f(q.x * ca - q.y * sa, q.x * sa + q.y * ca);
                let spot = exp(-sq(qr.x * 14.0) - sq(qr.y * 28.0));
                if (spot > 0.08) {
                    let rangeFade = smoothstep(1.3, 2.8, pt) * (1.0 - smoothstep(10.5, 14.5, pt));
                    let lCol = mix(vec3f(0.76, 0.42, 0.08), vec3f(1.04, 0.80, 0.22), sat(ph * 1.4));
                    outCol = mix(outCol, lCol, sat(spot * rangeFade * leafLife * 0.90 * lAmt));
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

    let swayX = (sat(uniforms.drift) - 0.5) * 0.92 + 0.075 * sin(t);
    let cx0 = trailCenterX(zScroll);
    let eyeX = cx0 + swayX;
    let eyeY = forestGroundY(vec2f(eyeX, 0.0), zScroll) + 1.42 + (sat(uniforms.altitude) - 0.5) * 0.65 + 0.025 * cos(2.0 * t);
    let eye = vec3f(eyeX, eyeY, 0.0);
    let lookAt = vec3f(trailCenterX(zScroll + 12.0) + swayX * 0.22, eyeY + 0.14 + (sat(uniforms.altitude) - 0.5) * 0.24, 13.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(0.68, 0.34, 0.65));

    let maxDist = 36.0;
    let skyCol = evalBirchSky(ray, sunDir);
    var col = skyCol;
    var bestT = maxDist;
    var hit = false;
    var hp = eye;
    var matId = 1.0;

    var tm = 0.25;
    for (var i : i32 = 0; i < 58; i = i + 1) {
        if (tm >= maxDist) { break; }
        let p = eye + ray * tm;
        if (p.y > 7.8 && ray.y > 0.0) { break; }
        let resB = mapBirchForest(p, zScroll);
        if (resB.x < 0.008 + 0.0014 * tm) {
            bestT = tm;
            hp = p;
            matId = resB.y;
            hit = true;
            break;
        }
        tm += max(0.018, resB.x * 0.74);
    }

    if (!hit && ray.y < -0.002) {
        var estT = clamp((forestGroundY(eye.xz, zScroll) - eye.y) / ray.y, 1.0, maxDist - 0.5);
        for (var g : i32 = 0; g < 3; g = g + 1) {
            let gp = eye + ray * estT;
            let gh = forestGroundY(gp.xz, zScroll);
            estT = clamp(estT + (gh - gp.y) / min(-0.02, ray.y), 0.5, maxDist - 0.5);
        }
        bestT = estT;
        hp = eye + ray * estT;
        matId = 1.0;
        hit = true;
    }

    if (hit) {
        let e = 0.016;
        let d0 = mapBirchForest(hp, zScroll).x;
        let n = normalize(vec3f(
            mapBirchForest(hp + vec3f(e, 0.0, 0.0), zScroll).x - d0,
            mapBirchForest(hp + vec3f(0.0, e, 0.0), zScroll).x - d0,
            mapBirchForest(hp + vec3f(0.0, 0.0, e), zScroll).x - d0
        ) + vec3f(1e-6));
        col = shadeBirchForest(hp, n, matId, ray, zScroll, sunDir);
        let sb = 0.55 + 0.65 * sat(uniforms.sunbeams);
        let fog = 1.0 - exp(-max(0.0, bestT - 8.5) * (0.020 + 0.026 * sat(uniforms.mist)));
        let farFade = smoothstep(24.5, maxDist - 1.5, bestT);
        let fogCol = mix(vec3f(0.22, 0.17, 0.095), vec3f(0.54, 0.42, 0.23) * sb, sat(pow(max(1e-4, sat(dot(ray, sunDir))), 1.4) * 0.70 + 0.20));
        col = mix(col, mix(fogCol, skyCol * 0.84, farFade), sat(max(fog * 0.58, farFade * 0.88)));
    }

    col = compositeBirchCanopy(eye, ray, col, bestT, zScroll, t, sunDir);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

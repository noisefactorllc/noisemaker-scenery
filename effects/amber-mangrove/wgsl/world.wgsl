// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    canopy: f32,
    ripples: f32,
    mist: f32,
    tannin: f32,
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

fn lagoonCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.82 * sin(a) - 0.30 * cos(2.0 * a + 0.5);
}

fn evalMangroveSky(rd : vec3f, sunDir : vec3f, t : f32) -> vec3f {
    let sb = 0.52 + 0.65 * sat(uniforms.sunbeams);
    let cBoost = 0.55 + 0.85 * sat(uniforms.canopy);
    let sunDot = sat(dot(rd, sunDir));

    let skyCool = vec3f(0.32, 0.40, 0.42);
    let skyGold = vec3f(0.84, 0.72, 0.46) * sb;
    var tunnelGlow = mix(skyCool, skyGold, pow(max(1e-4, sunDot), 1.35));
    tunnelGlow += vec3f(0.68, 0.52, 0.24) * pow(max(1e-4, sunDot), 20.0) * sb * 0.28;

    let cuv = rd.xz / max(0.20, max(rd.y, 0.01) + 0.24);
    let sway = 0.05 * sin(t + cuv.x * 0.7);
    let bough = fbm4(cuv * 2.8 + vec2f(sway, 0.0));
    let leafA = noise2(cuv * 16.0 + vec2f(bough * 2.4, -bough * 1.8));
    let leafB = noise2(cuv * 34.0 - vec2f(leafA * 1.6, bough * 2.2));
    let foliageTex = sat(leafA * 0.56 + leafB * 0.44);

    let archOpening = exp(-sq(rd.x * 4.2)) * smoothstep(-0.02, 0.34, rd.y);
    let sideWall = smoothstep(0.03, 0.30, abs(rd.x) + (bough - 0.5) * 0.30);
    let lacySprays = smoothstep(0.24, 0.56, foliageTex * 0.68 + bough * 0.48);
    let leafMask = sat((sideWall * 0.94 + lacySprays * 0.90) * (1.0 - archOpening * 0.42));

    let deepLeaf = vec3f(0.012, 0.030, 0.010) * cBoost;
    let midLeaf = vec3f(0.068, 0.135, 0.026) * cBoost;
    let backlitGold = vec3f(0.38, 0.42, 0.12) * cBoost * sb;
    var canopyCol = mix(deepLeaf, midLeaf, sat(foliageTex * 0.68 + 0.20));
    canopyCol = mix(canopyCol, backlitGold, sat(pow(max(1e-4, sunDot), 1.6) * (0.30 + 0.70 * foliageTex) + archOpening * 0.36));
    let skyOut = mix(tunnelGlow, canopyCol, leafMask * 0.94);
    let lowMist = 1.0 - smoothstep(0.01, 0.16, rd.y);
    let horFog = mix(vec3f(0.075, 0.088, 0.042), vec3f(0.58, 0.46, 0.24) * (0.50 + 0.54 * sb), pow(max(1e-4, sunDot), 1.45) * 0.72);
    return mix(skyOut, horFog, lowMist * 0.88);
}

fn mapMangrove(p : vec3f, zScroll : f32, isRefl : bool) -> vec2f {
    let pzLin = p.z + zScroll;
    let a = pzLin * (TAU / PERIOD_Z);
    let cx = lagoonCenterX(pzLin);
    let dx = p.x - cx;
    let ax = abs(dx);
    let side = select(-1.0, 1.0, dx >= 0.0);

    let bayStep = 4.0;
    let bIdx = floor(pzLin / bayStep);
    let bMod = wrapMod(bIdx, 6.0);
    let bz = wrapMod(pzLin, bayStep) - 0.5 * bayStep;
    let h1 = hash21(vec2f(bMod * 7.0 + side * 3.0, 11.0));
    let h2 = hash21(vec2f(bMod * 13.0 - side * 5.0, 23.0));

    let bankR = 3.95 + 0.32 * sin(a * 3.0 + side * 1.2) + 0.18 * cos(a * 6.0 - p.y * 1.6);
    let dBank = bankR - ax;

    let leafCarve = (noise2Z(vec2f((ax - p.y * 0.6) * 2.5, pzLin * 2.0), 48.0) - 0.5) * 0.55;
    let clumpWave = 0.42 * sin(a * 5.0 + dx * 1.9) + 0.28 * cos(a * 9.0 - p.y * 2.4)
                  + 0.22 * sin(dx * 3.4 + p.y * 2.1) + leafCarve;
    let tunnelR = 2.95 + 0.26 * sin(a * 3.0 + side * 0.7) + clumpWave * 0.72;
    let vaultDist = length(vec2f(dx * 0.76, (p.y - 1.32) * 0.90));
    let skyGap = 1.24 - length(vec2f(dx * 0.92, (p.y - 4.15) * 0.52)) + 0.52 * clumpWave;
    var dCanopy = max(tunnelR - vaultDist, 2.08 - p.y + 0.42 * clumpWave);
    dCanopy = max(dCanopy, skyGap);

    let pLoc = vec3f(ax, p.y, bz);
    let bendX = 0.24 * sin(p.y * 1.15 + bMod * 1.7);
    let bendZ = 0.18 * cos(p.y * 0.95 - bMod * 2.1);
    let pGnarl = pLoc + vec3f(bendX, 0.0, bendZ);
    let trunkBaseX = 3.22 + 0.34 * (h1 - 0.5);
    let trunkZ = (h2 - 0.5) * 0.92;
    let leanIn = 1.38 + 0.38 * h1;
    let tA = vec3f(trunkBaseX, 1.12, trunkZ);
    let tB = vec3f(trunkBaseX - leanIn, 5.85, trunkZ + 0.32 * (h1 - 0.5));
    let dTrunk = sdSegment(pGnarl, tA, tB, 0.195, 0.112);
    let dStem = sdSegment(pGnarl, vec3f(trunkBaseX + 0.18, -0.72, trunkZ), tA, 0.155, 0.185);
    var dWood = min(dTrunk, dStem);
    if (p.y > 2.2) {
        let boughA = mix(tA, tB, 0.42);
        let boughB = vec3f(0.72 + 0.36 * h2, 4.18 + 0.34 * h1, clamp(trunkZ + 0.62 * (h1 - 0.5), -1.45, 1.45));
        dWood = min(dWood, sdSegment(pGnarl, boughA, boughB, 0.115, 0.055));
    }

    if (ax > 2.45) {
        let dTrunk2 = sdSegment(pGnarl, vec3f(trunkBaseX + 0.65, -0.72, clamp(trunkZ - 0.90, -1.55, 1.55)), vec3f(trunkBaseX + 0.12, 5.85, clamp(trunkZ - 0.68, -1.55, 1.55)), 0.165, 0.095);
        dWood = min(dWood, dTrunk2);
    }

    if (ax > 1.32 && ax < 4.25 && p.y < 2.15 && p.y > -0.60) {
        for (var r : i32 = 0; r < 6; r = r + 1) {
            let fr = f32(r);
            let rh = hash21(vec2f(bMod * 11.0 + fr * 5.3, side * 17.0 + 3.0));
            let zOff = (fr - 2.5) * 0.48 + (rh - 0.5) * 0.24;
            let footZ = clamp(trunkZ + zOff, -1.66, 1.66);
            let topY = 1.12 + 0.64 * rh;
            let topFrac = sat((topY - 1.12) / (5.85 - 1.12));
            let topTrunkX = mix(trunkBaseX, trunkBaseX - leanIn, topFrac) - 0.24 * sin(topY * 1.15 + bMod * 1.7);
            let topTrunkZ = clamp(mix(trunkZ, trunkZ + 0.32 * (h1 - 0.5), topFrac) - 0.18 * cos(topY * 0.95 - bMod * 2.1), -1.60, 1.60);
            let footX = 1.92 + 0.96 * fract(rh * 4.3 + fr * 0.27);
            let u = sat((topY - p.y) / max(0.25, topY + 0.55));
            let uSafe = max(1e-4, u);
            let uCurveX = sqrt(uSafe);
            let uCurveZ = uSafe * (1.32 - 0.32 * uSafe);
            let archX = mix(topTrunkX, footX, uCurveX) + 0.08 * sin(u * PI * 2.0 + fr * 1.4);
            let archZ = clamp(mix(topTrunkZ, footZ, uCurveZ) + 0.05 * cos(u * PI * 2.0 + rh * 5.0), -1.72, 1.72);
            let rRad = mix(0.056, 0.034, u);
            var dRoot = length(vec2f(ax - archX, bz - archZ)) - rRad;
            dRoot = max(dRoot, max(p.y - topY, -0.72 - p.y));
            dWood = min(dWood, dRoot);
        }
    }

    let dFoliage = min(dBank, dCanopy);
    if (dWood < dFoliage) { return vec2f(dWood, 1.0); }
    return vec2f(dFoliage, 2.0);
}

fn shadeMangroveSurface(p : vec3f, n : vec3f, matId : f32, ray : vec3f, zScroll : f32, sunDir : vec3f, isRefl : bool) -> vec3f {
    let pzLin = p.z + zScroll;
    let sb = 0.52 + 0.65 * sat(uniforms.sunbeams);
    let cBoost = 0.55 + 0.85 * sat(uniforms.canopy);
    let tex = select(fbm3Z(vec2f((p.x + p.y) * 3.2, pzLin * 2.0), 48.0), noise2Z(vec2f(p.y * 3.0, pzLin * 2.0), 48.0), isRefl);

    if (matId < 1.5) {
        let grain = noise2Z(vec2f(p.y * 12.0 + p.x * 6.0, pzLin * 5.0), 120.0);
        let ridge = noise2Z(vec2f(p.y * 28.0 + p.x * 22.0, pzLin * 12.0), 288.0);
        let fissure = 0.5 + 0.5 * sin((p.x * 22.0 + pzLin * (TAU * 3.0 / PERIOD_Z)) + grain * 5.2);
        let barkTone = sat(tex * 0.42 + grain * 0.30 + ridge * 0.16 + fissure * 0.18);
        var bark = mix(vec3f(0.030, 0.021, 0.014), vec3f(0.165, 0.118, 0.076), barkTone);
        bark *= (0.76 + 0.24 * smoothstep(0.18, 0.82, fissure));
        let wetLine = 1.0 - smoothstep(0.0, 0.48, p.y);
        bark *= mix(1.0, 0.34, wetLine);
        let lichen = smoothstep(0.64, 0.85, grain) * smoothstep(0.85, 3.0, p.y);
        bark = mix(bark, vec3f(0.11, 0.15, 0.08), lichen * 0.44);

        let nb = normalize(n + vec3f((fissure - 0.5) * 0.34 + (grain - 0.5) * 0.22, (ridge - 0.5) * 0.18, (fissure - 0.5) * 0.30 + (tex - 0.5) * 0.20));
        let ndl = sat(dot(nb, sunDir));
        let rim = pow(max(1e-4, 1.0 - sat(dot(nb, -ray))), 2.8) * smoothstep(-0.1, 0.8, dot(ray, sunDir) + 0.35);
        let amb = mix(vec3f(0.048, 0.072, 0.032), vec3f(0.155, 0.205, 0.088), sat(nb.y * 0.5 + 0.5));
        let sunLit = vec3f(1.48, 1.24, 0.68) * ndl * sb * (0.32 + 0.68 * smoothstep(0.2, 3.6, p.y));
        return bark * (amb + sunLit) + vec3f(0.75, 0.62, 0.28) * rim * sb * 0.22;
    }

    let leafA = select(noise2Z(vec2f((p.x - p.y) * 9.0, pzLin * 6.0), 144.0), tex, isRefl);
    let leafB = select(noise2Z(vec2f((p.x + p.y) * 18.0, pzLin * 12.0), 288.0), 0.5, isRefl);
    let leafCluster = sat(tex * 0.42 + leafA * 0.38 + leafB * 0.20);
    let shadowPocket = smoothstep(0.20, 0.66, leafCluster);

    let deepShadow = vec3f(0.008, 0.022, 0.007) * cBoost;
    let forestLeaf = vec3f(0.056, 0.130, 0.022) * cBoost;
    let sunlitGold = vec3f(0.36, 0.42, 0.10) * cBoost * sb;

    let heightSun = smoothstep(0.6, 4.2, p.y);
    var albedo = mix(deepShadow, forestLeaf, shadowPocket);
    albedo = mix(albedo, sunlitGold, sat(heightSun * smoothstep(0.52, 0.84, leafA * 0.55 + leafB * 0.45) * (0.38 + 0.62 * sat(dot(n, sunDir) * 0.5 + 0.5))));
    let amb = vec3f(0.09, 0.13, 0.055) * (0.38 + 0.62 * heightSun);
    let sunLit = vec3f(1.38, 1.16, 0.62) * (0.20 + 0.80 * sat(dot(n, sunDir))) * heightSun * sb;
    let leafBacklit = pow(max(1e-4, sat(dot(ray, sunDir) * 0.5 + 0.5)), 2.2) * heightSun * smoothstep(0.45, 0.85, leafB) * sb;
    return albedo * (amb + sunLit) + vec3f(0.44, 0.48, 0.12) * leafBacklit * 0.24;
}

struct WorldHit {
    col : vec3f,
    dist : f32,
};

fn traceMangroveWorld(eye : vec3f, ray : vec3f, maxT : f32, zScroll : f32, t : f32, sunDir : vec3f, isRefl : bool) -> WorldHit {
    var hitDist = maxT;
    var tm = select(0.08, 0.14, isRefl);
    let maxSteps = select(44, 18, isRefl);
    var hitSolid = false;
    var hp = eye;
    var matId = 2.0;

    for (var i : i32 = 0; i < 44; i = i + 1) {
        if (i >= maxSteps || tm >= maxT) { break; }
        let p = eye + ray * tm;
        if (p.y > 5.8 && ray.y > 0.0) { break; }
        let res = mapMangrove(p, zScroll, isRefl);
        if (res.x < 0.011 + 0.0014 * tm) {
            hitDist = tm;
            hp = p;
            matId = res.y;
            hitSolid = true;
            break;
        }
        tm += max(0.024, res.x * 0.78);
    }

    var col = evalMangroveSky(ray, sunDir, t);
    if (hitSolid) {
        let e = select(0.018, 0.032, isRefl);
        let d0 = mapMangrove(hp, zScroll, isRefl).x;
        let n = normalize(vec3f(
            mapMangrove(hp + vec3f(e, 0.0, 0.0), zScroll, isRefl).x - d0,
            mapMangrove(hp + vec3f(0.0, e, 0.0), zScroll, isRefl).x - d0,
            mapMangrove(hp + vec3f(0.0, 0.0, e), zScroll, isRefl).x - d0
        ) + vec3f(1e-6));
        col = shadeMangroveSurface(hp, n, matId, ray, zScroll, sunDir, isRefl);
    }
    return WorldHit(col, hitDist);
}

fn shadeLagoonWater(p : vec3f, ray : vec3f, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let ripAmp = 0.014 + 0.042 * sat(uniforms.ripples);
    let tanRich = sat(uniforms.tannin);
    let sb = 0.52 + 0.65 * sat(uniforms.sunbeams);

    let w1 = sin(pzLin * (TAU / 3.0) - t * 2.0 + sin(p.x * 1.8)) * 0.5;
    let w2 = noise2Z(vec2f(p.x * 2.5 + 0.20 * cos(t), pzLin * 5.0), 120.0) - 0.5;
    let w3 = noise2Z(vec2f(p.x * 6.5 - 0.25 * sin(t), pzLin * 10.0), 240.0) - 0.5;
    let wn = normalize(vec3f((w2 * 0.55 + w3 * 0.45) * ripAmp * 0.75, 1.0, (w1 * 0.50 + w2 * 0.60 + w3 * 0.45) * ripAmp * 1.45));

    var bounce = reflect(ray, wn);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);

    let rHit = traceMangroveWorld(p + vec3f(0.0, 0.02, 0.0), bounce, 28.0, zScroll, t, sunDir, true);
    let rFog = 1.0 - exp(-max(0.0, min(rHit.dist, 28.0) - 2.2) * (0.036 + 0.044 * sat(uniforms.mist)));
    let rFar = smoothstep(11.5, 22.0, min(rHit.dist, 28.0)) * (1.0 - smoothstep(0.14, 0.38, bounce.y));
    let rFogCol = mix(vec3f(0.075, 0.088, 0.042), vec3f(0.58, 0.46, 0.24) * (0.50 + 0.54 * sat(uniforms.sunbeams)), pow(max(1e-4, sat(dot(bounce, sunDir))), 1.45) * 0.72);
    let reflCol = mix(rHit.col, rFogCol, sat(max(rFog * 0.78, rFar)));

    let tanninDeep = mix(vec3f(0.010, 0.008, 0.005), vec3f(0.044, 0.024, 0.007), tanRich);
    let fres = mix(0.10, 0.78, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 3.0));
    var col = mix(tanninDeep, reflCol * vec3f(0.74, 0.58, 0.36), fres);

    let leafCell = vec2f(floor(p.x * 2.2), wrapMod(floor(pzLin * 2.0), 48.0));
    let lh = hash21(leafCell + vec2f(31.0, 17.0));
    if (lh > 0.86) {
        let lf = vec2f(fract(p.x * 2.2), fract(pzLin * 2.0)) - vec2f(0.5);
        let j = (vec2f(hash21(leafCell + vec2f(3.0)), hash21(leafCell + vec2f(9.0))) - vec2f(0.5)) * 0.55;
        let ld = lf - j;
        let leafSpot = 1.0 - smoothstep(0.03, 0.065, length(vec2f(ld.x * 1.8, ld.y * 0.9)));
        col = mix(col, vec3f(0.28, 0.21, 0.045) * sb, leafSpot * 0.85);
    }

    let glint = pow(max(1e-4, sat(dot(bounce, sunDir))), 84.0) * 0.78 * sb;
    col += vec3f(1.00, 0.84, 0.46) * glint;
    return col;
}

fn applyLagoonAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let sb = sat(uniforms.sunbeams);
    let mAmt = sat(uniforms.mist);

    let fogCol = mix(vec3f(0.075, 0.088, 0.042), vec3f(0.58, 0.46, 0.24) * (0.50 + 0.54 * sb), pow(max(1e-4, sat(dot(ray, sunDir))), 1.45) * 0.72);
    let dClamped = min(depth, 30.0);
    let fog = 1.0 - exp(-max(0.0, dClamped - 3.5) * (0.026 + 0.036 * mAmt));
    let farHorizon = smoothstep(13.5, 22.0, dClamped) * (1.0 - smoothstep(0.14, 0.36, ray.y));
    var outCol = mix(col, fogCol, sat(max(fog * 0.76 * (1.0 - smoothstep(0.28, 0.56, ray.y) * smoothstep(26.0, 29.8, dClamped)), farHorizon)));

    if (sb > 0.02 && ray.z > 0.12) {
        var shaftAcc = vec3f(0.0);
        let layerStep = 8.0;
        let pz0 = eye.z + zScroll;
        let k0 = floor(pz0 / layerStep);
        for (var k : i32 = 0; k < 3; k = k + 1) {
            let bIdx = k0 + f32(k);
            let sz = (bIdx + 0.55) * layerStep - zScroll;
            let st = (sz - eye.z) / ray.z;
            if (st <= 1.2 || st >= depth || st > 24.0) { continue; }
            let rangeFade = smoothstep(1.8, 5.0, st) * (1.0 - smoothstep(16.5, 22.5, st));
            let sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 5.4) { continue; }
            let cx = lagoonCenterX(sz + zScroll);
            let bMod = wrapMod(bIdx, 3.0);
            let tilt = select(-0.34, 0.36, bMod < 1.5);
            let beamX = cx + (4.5 - sp.y) * tilt;
            let env = exp(-sq((sp.x - beamX) * 0.75)) * smoothstep(0.0, 0.9, sp.y) * (1.0 - smoothstep(4.2, 5.4, sp.y));
            let stripes = 0.50 + 0.50 * sin((sp.x - beamX) * 6.5 + 0.25 * sin(t + bMod * 2.1));
            shaftAcc += vec3f(1.10, 1.02, 0.54) * env * (0.35 + 0.65 * stripes) * rangeFade * 0.155;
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

    let swayX = (sat(uniforms.drift) - 0.5) * 0.80 + 0.075 * sin(t);
    let eyeY = 0.72 + (sat(uniforms.altitude) - 0.5) * 0.42 + 0.024 * cos(2.0 * t);
    let eye = vec3f(lagoonCenterX(zScroll) + swayX, eyeY, 0.0);
    let lookAt = vec3f(lagoonCenterX(zScroll + 12.0) + swayX * 0.25, 1.38 + (sat(uniforms.altitude) - 0.5) * 0.20, 14.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.86 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(0.18, 0.48, 0.86));

    var waterT = 36.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    let wHit = traceMangroveWorld(eye, ray, min(waterT + 0.05, 30.0), zScroll, t, sunDir, false);
    var col = wHit.col;
    var depth = wHit.dist;

    if (waterT < depth && waterT < 30.0) {
        depth = waterT;
        col = shadeLagoonWater(eye + ray * waterT, ray, zScroll, t, sunDir);
    }

    col = applyLagoonAtmosphere(eye, ray, col, depth, zScroll, t, sunDir);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

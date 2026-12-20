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

    let cuv = rd.xz / (sat(rd.y) * 0.72 + 0.34);
    let sway = 0.045 * sin(t + cuv.x * 0.7);
    let bough = fbm4(cuv * 2.4 + vec2f(sway, 0.0));
    let rotUV = vec2f(cuv.x * 0.80 - cuv.y * 0.60, cuv.x * 0.60 + cuv.y * 0.80);
    let leafA = noise2(cuv * 15.0 + vec2f(bough * 2.0, -bough * 1.6));
    let leafB = noise2(rotUV * 31.0 - vec2f(leafA * 1.5, bough * 2.1));
    let leafC = noise2(cuv * 54.0 + vec2f(leafB * 1.8, -leafA * 1.4));
    let foliageTex = sat(leafA * 0.46 + leafB * 0.36 + leafC * 0.18);

    let archOpening = exp(-sq(rd.x * 4.0)) * smoothstep(-0.02, 0.36, rd.y);
    let sideWall = smoothstep(0.03, 0.30, abs(rd.x) + (bough - 0.5) * 0.30);
    let lacySprays = smoothstep(0.28, 0.58, foliageTex * 0.72 + bough * 0.42);
    let leafMask = sat((sideWall * 0.92 + lacySprays * 0.90) * (1.0 - archOpening * 0.48));

    let deepLeaf = vec3f(0.011, 0.028, 0.009) * cBoost;
    let midLeaf = vec3f(0.068, 0.138, 0.024) * cBoost;
    let backlitGold = vec3f(0.42, 0.46, 0.12) * cBoost * sb;
    var canopyCol = mix(deepLeaf, midLeaf, sat(foliageTex * 0.72 + 0.18));
    canopyCol = mix(canopyCol, backlitGold, sat(pow(max(1e-4, sunDot), 1.55) * (0.28 + 0.72 * smoothstep(0.35, 0.82, foliageTex)) + archOpening * 0.38));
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

    let bankWave = 0.24 * sin(a * 4.0 + p.y * 1.4 + side * 2.1) + 0.14 * cos(a * 7.0 - p.y * 2.2);
    let bankR = 3.92 + 0.34 * sin(a * 3.0 + side * 1.2) + 0.20 * cos(a * 6.0 - p.y * 1.4) + bankWave;
    let dBank = (bankR - ax) * 0.96;

    var dCanopy = 1.90 - p.y;
    if (p.y > 1.35) {
        let leafCarve = noise2Z(vec2f(ax * 2.4 + 0.4 * sin(p.y * 2.2), pzLin * 2.0), 48.0) * 0.44;
        let leafPocket = select(noise2Z(vec2f(p.y * 3.1 - 0.5 * cos(ax * 2.6), pzLin * 3.0), 72.0) * 0.28, 0.14, isRefl);
        let inwardCarve = max(0.0, leafCarve + leafPocket - 0.24);
        let skyRim = 0.96 + 0.34 * sin(a * 3.0 + side * 1.45) + 0.22 * sin(a * 5.0 - side * 0.8)
                   + 0.14 * cos(a * 7.0 + p.y * 0.55 + side * 2.1);
        let skyGap = skyRim - ax;
        let clumpWave = 0.28 * sin(a * 5.0 + dx * 1.7) + 0.18 * cos(a * 9.0 - p.y * 2.1);
        let tunnelR = 2.95 + 0.24 * sin(a * 3.0 + side * 0.7) + clumpWave * 0.45;
        let vaultDist = length(vec2f(dx * 0.76, (p.y - 1.32) * 0.90));
        dCanopy = max(tunnelR - vaultDist + inwardCarve * 0.72, 2.06 - p.y + clumpWave * 0.32 + inwardCarve * 0.52);
        dCanopy = max(dCanopy, skyGap + inwardCarve * 0.35);
    }

    let pLoc = vec3f(ax, p.y, bz);
    let bendX = 0.24 * sin(p.y * 1.15 + bMod * 1.7);
    let bendZ = 0.18 * cos(p.y * 0.95 - bMod * 2.1);
    let pGnarl = pLoc + vec3f(bendX, 0.0, bendZ);
    let trunkBaseX = 3.22 + 0.34 * (h1 - 0.5);
    let trunkZ = (h2 - 0.5) * 0.92;
    let leanIn = 1.32 + 0.34 * h1;
    let tA = vec3f(trunkBaseX, 1.12, trunkZ);
    let tB = vec3f(trunkBaseX - leanIn, 5.85, trunkZ + 0.32 * (h1 - 0.5));
    let dTrunk = sdSegment(pGnarl, tA, tB, 0.195, 0.105);
    let dStem = sdSegment(pGnarl, vec3f(trunkBaseX + 0.18, -0.72, trunkZ), tA, 0.155, 0.185);
    var dWood = min(dTrunk, dStem);
    if (p.y > 1.95) {
        let boughA = mix(tA, tB, 0.36);
        let boughMid = vec3f(1.78 + 0.24 * h1, 3.40 + 0.22 * h2, clamp(trunkZ + 0.32 * (h1 - 0.5), -1.45, 1.45));
        let boughB = vec3f(1.22 + 0.24 * h2, 4.38 + 0.26 * h1, clamp(trunkZ + 0.64 * (h1 - 0.5), -1.52, 1.52));
        let boughFork = vec3f(1.38 + 0.26 * h1, 4.92 + 0.22 * h2, clamp(trunkZ - 0.50 * (h2 - 0.45), -1.52, 1.52));
        dWood = min(dWood, sdSegment(pGnarl, boughA, boughMid, 0.114, 0.068));
        dWood = min(dWood, sdSegment(pGnarl, boughMid, boughB, 0.066, 0.016));
        if (!isRefl) {
            dWood = min(dWood, sdSegment(pGnarl, boughMid, boughFork, 0.058, 0.015));
            let upperA = mix(tA, tB, 0.64);
            let upperB = vec3f(1.26 + 0.28 * h1, 5.38 + 0.22 * h2, clamp(trunkZ - 0.36 * (h1 - 0.5), -1.52, 1.52));
            dWood = min(dWood, sdSegment(pGnarl, upperA, upperB, 0.062, 0.016));
            if (p.y > 3.15 && fract(bMod * 0.5 + select(0.75, 0.25, side > 0.0)) > 0.45) {
                let spanA = vec3f(1.52 + 0.22 * h1, 3.65 + 0.35 * h2, clamp(trunkZ + 0.24 * (h2 - 0.5), -1.48, 1.48));
                let spanMid = vec3f(0.52 + 0.28 * h2, 4.55 + 0.32 * h1, clamp(trunkZ - 0.30 * (h1 - 0.5), -1.48, 1.48));
                let spanTip = vec3f(-0.22 + 0.36 * h1, 4.92 + 0.26 * h2, clamp(trunkZ - 0.55 * (h2 - 0.5), -1.52, 1.52));
                dWood = min(dWood, sdSegment(pGnarl, spanA, spanMid, 0.064, 0.036));
                dWood = min(dWood, sdSegment(pGnarl, spanMid, spanTip, 0.035, 0.014));
            }
        }
    }

    if (ax > 2.45) {
        let dTrunk2 = sdSegment(pGnarl, vec3f(trunkBaseX + 0.65, -0.72, clamp(trunkZ - 0.90, -1.55, 1.55)), vec3f(trunkBaseX + 0.12, 5.85, clamp(trunkZ - 0.68, -1.55, 1.55)), 0.165, 0.095);
        dWood = min(dWood, dTrunk2);
    }

    if (ax > 1.24 && ax < 4.25 && p.y < 2.15 && p.y > -0.60) {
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
            let rRad = mix(0.054, 0.032, u);
            var dRoot = length(vec2f(ax - archX, bz - archZ)) - rRad;
            dRoot = max(dRoot, max(p.y - topY, -0.72 - p.y));
            dWood = min(dWood, dRoot);

            if (!isRefl && r < 3 && p.y < 1.18) {
                let splitY = 0.58 + 0.44 * fract(rh * 7.1 + 0.2);
                let uSplit = sat((topY - splitY) / max(0.25, topY + 0.55));
                let sx = mix(topTrunkX, footX, sqrt(max(1e-4, uSplit))) + 0.08 * sin(uSplit * PI * 2.0 + fr * 1.4);
                let sz = clamp(mix(topTrunkZ, footZ, uSplit * (1.32 - 0.32 * uSplit)) + 0.05 * cos(uSplit * PI * 2.0 + rh * 5.0), -1.68, 1.68);
                let subU = sat((splitY - p.y) / max(0.22, splitY + 0.52));
                let subFootX = max(1.56, footX - 0.36 - 0.22 * fract(rh * 5.7));
                let subFootZ = clamp(footZ + (fract(rh * 9.3) - 0.5) * 0.62, -1.72, 1.72);
                let subX = mix(sx, subFootX, sqrt(max(1e-4, subU))) + 0.045 * sin(subU * PI * 2.6 + fr * 2.3);
                let subZ = clamp(mix(sz, subFootZ, subU) + 0.045 * cos(subU * PI * 2.2 - rh * 6.0), -1.74, 1.74);
                var dSub = length(vec2f(ax - subX, bz - subZ)) - mix(0.029, 0.017, subU);
                dSub = max(dSub, max(p.y - splitY, -0.72 - p.y));
                dWood = min(dWood, dSub);
            }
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
        let grain = noise2Z(vec2f(p.y * 9.5 + p.x * 6.5, pzLin * 5.0), 120.0);
        let ridge = noise2Z(vec2f(p.y * 26.0 + p.x * 20.0, pzLin * 12.0), 288.0);
        let flutePh = (p.x * 26.0 + pzLin * (TAU * 5.0 / PERIOD_Z)) + grain * 4.6 + sin(p.y * 3.8) * 0.65;
        let flute = 0.5 + 0.5 * sin(flutePh);
        let fluteSharp = smoothstep(0.16, 0.78, flute);
        let fluteSlope = cos(flutePh);
        let barkTone = sat(tex * 0.38 + grain * 0.28 + ridge * 0.16 + fluteSharp * 0.24);
        var bark = mix(vec3f(0.026, 0.019, 0.012), vec3f(0.185, 0.132, 0.084), barkTone);
        bark *= mix(0.58, 1.08, fluteSharp);
        let wetLine = 1.0 - smoothstep(0.0, 0.52, p.y);
        bark *= mix(1.0, 0.30, wetLine);
        let lichen = smoothstep(0.64, 0.85, grain) * smoothstep(0.85, 3.0, p.y);
        bark = mix(bark, vec3f(0.11, 0.15, 0.08), lichen * 0.44);

        let nb = normalize(n + vec3f(fluteSlope * 0.36 + (grain - 0.5) * 0.22, (ridge - 0.5) * 0.16, fluteSlope * 0.32 + (tex - 0.5) * 0.20));
        let ndl = sat(dot(nb, sunDir));
        let rim = pow(max(1e-4, 1.0 - sat(dot(nb, -ray))), 2.8) * smoothstep(-0.1, 0.8, dot(ray, sunDir) + 0.35);
        let hVec = normalize(sunDir - ray);
        let wetSpec = pow(max(1e-4, sat(dot(nb, hVec))), 34.0) * wetLine * 0.42 * sb;
        let amb = mix(vec3f(0.048, 0.072, 0.032), vec3f(0.155, 0.205, 0.088), sat(nb.y * 0.5 + 0.5)) * mix(0.72, 1.0, fluteSharp);
        let sunLit = vec3f(1.50, 1.24, 0.68) * ndl * sb * (0.32 + 0.68 * smoothstep(0.2, 3.6, p.y));
        return bark * (amb + sunLit) + vec3f(0.78, 0.64, 0.28) * (rim * 0.24 * sb + wetSpec);
    }

    let leafA = select(noise2Z(vec2f(p.x * 8.5 + 1.8 * sin(p.y * 3.4), pzLin * 6.0), 144.0), tex, isRefl);
    let leafB = select(noise2Z(vec2f(p.y * 14.0 - 2.2 * cos(p.x * 4.5), pzLin * 11.0), 264.0), 0.5, isRefl);
    let leafMicro = select(noise2Z(vec2f(p.x * 23.0 + p.y * 9.0, pzLin * 16.0), 384.0), 0.5, isRefl);
    let leafCluster = sat(tex * 0.32 + leafA * 0.34 + leafB * 0.22 + leafMicro * 0.12);
    let shadowPocket = smoothstep(0.22, 0.68, leafCluster);

    let deepShadow = vec3f(0.008, 0.022, 0.007) * cBoost;
    let forestLeaf = vec3f(0.056, 0.132, 0.022) * cBoost;
    let sunlitGold = vec3f(0.38, 0.44, 0.10) * cBoost * sb;

    let heightSun = smoothstep(0.6, 4.2, p.y);
    var albedo = mix(deepShadow, forestLeaf, shadowPocket);
    albedo = mix(albedo, sunlitGold, sat(heightSun * smoothstep(0.50, 0.82, leafA * 0.45 + leafB * 0.35 + leafMicro * 0.20) * (0.38 + 0.62 * sat(dot(n, sunDir) * 0.5 + 0.5))));
    let amb = vec3f(0.09, 0.13, 0.055) * (0.38 + 0.62 * heightSun);
    let sunLit = vec3f(1.38, 1.16, 0.62) * (0.20 + 0.80 * sat(dot(n, sunDir))) * heightSun * sb;
    let leafBacklit = pow(max(1e-4, sat(dot(ray, sunDir) * 0.5 + 0.5)), 2.2) * heightSun * smoothstep(0.45, 0.84, leafB * 0.6 + leafMicro * 0.4) * sb;
    return albedo * (amb + sunLit) + vec3f(0.46, 0.50, 0.12) * leafBacklit * 0.26;
}

struct WorldHit {
    col : vec3f,
    dist : f32,
};

fn traceMangroveWorld(eye : vec3f, ray : vec3f, maxT : f32, zScroll : f32, t : f32, sunDir : vec3f, isRefl : bool) -> WorldHit {
    var hitDist = maxT;
    var tm = select(0.08, 0.14, isRefl);
    let maxSteps = select(38, 16, isRefl);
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

    let ax = abs(p.x - lagoonCenterX(pzLin));
    let rootZone = smoothstep(1.25, 2.45, ax);
    let rootWake = rootZone * sin(ax * 14.0 - t * 2.0 + sin(pzLin * (TAU / 4.0)) * 2.2) * 0.55;
    let rootCap = rootZone * (noise2Z(vec2f(p.x * 16.5 - 0.28 * sin(t), pzLin * 16.0), 384.0) - 0.5) * 0.72;
    let w1 = sin(pzLin * (TAU / 3.0) - t * 2.0 + sin(p.x * 2.2) * 1.35) * 0.52;
    let wCross = sin(p.x * 3.8 + pzLin * (TAU / 4.0) + t) * 0.40;
    let w2 = noise2Z(vec2f(p.x * 2.8 + 0.22 * cos(t), pzLin * 5.0), 120.0) - 0.5;
    let w3 = noise2Z(vec2f(p.x * 7.5 - 0.25 * sin(t), pzLin * 11.0), 264.0) - 0.5;
    let ripBreak = 1.0 + 0.62 * rootZone;
    let wn = normalize(vec3f((wCross * 0.35 + w2 * 0.60 + w3 * 0.55 + rootWake * 0.48 + rootCap * 0.52) * ripAmp * 1.05 * ripBreak, 1.0, (w1 * 0.55 + w2 * 0.68 + w3 * 0.55 + rootWake * 0.38 + rootCap * 0.48) * ripAmp * 1.75 * ripBreak));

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

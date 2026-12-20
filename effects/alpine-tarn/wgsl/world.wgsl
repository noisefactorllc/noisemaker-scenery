// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    alpenglow: f32,
    snow: f32,
    clarity: f32,
    ripples: f32,
    mist: f32,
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

fn hash22(p : vec2f) -> vec2f {
    var p3 = fract(vec3f(p.x, p.y, p.x) * vec3f(0.1031, 0.1030, 0.0973));
    p3 += vec3f(dot(p3, vec3f(p3.y, p3.z, p3.x) + vec3f(33.33)));
    return fract((p3.xx + p3.yz) * p3.zy);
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

fn fbm2Z(p : vec2f, repY : f32) -> f32 {
    var v = 0.62 * noise2Z(p, repY);
    v += 0.38 * noise2Z(vec2f(p.x * 2.0 + 7.13, p.y * 2.0), repY * 2.0);
    return v;
}

fn ridged2Z(p : vec2f, repY : f32) -> f32 {
    let n1 = 1.0 - abs(noise2Z(p, repY) * 2.0 - 1.0);
    let n2 = 1.0 - abs(noise2Z(vec2f(p.x * 2.1 + 5.7, p.y * 2.0), repY * 2.0) * 2.0 - 1.0);
    return n1 * n1 * 0.66 + n2 * n2 * 0.34;
}

fn fbm3(pIn : vec2f) -> f32 {
    var s = 0.0;
    var a = 0.54;
    var p = pIn;
    for (var i : i32 = 0; i < 3; i = i + 1) {
        s += a * noise2(p);
        p = vec2f(p.x * 1.62 - p.y * 1.18, p.x * 1.18 + p.y * 1.62) + vec2f(9.1, 4.7);
        a *= 0.48;
    }
    return s;
}

fn tarnCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.62 * sin(a) - 0.28 * cos(2.0 * a + 0.7);
}

fn tarnHalfWidth(pzLin : f32, side : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    let leftMod = 1.05 * sin(a + 0.6) + 0.62 * cos(2.0 * a - 0.5);
    let rightMod = 1.12 * cos(a - 0.4) + 0.58 * sin(2.0 * a + 0.9);
    let w = 5.45 + select(rightMod, leftMod, side < 0.0) * 1.15;
    return max(2.85, w);
}

fn tarnHeight(xz : vec2f) -> f32 {
    let pzLin = xz.y;
    let cx = tarnCenterX(pzLin);
    let dx = xz.x - cx;
    let side = select(1.0, -1.0, dx < 0.0);
    let hw = tarnHalfWidth(pzLin, side);
    let shoreDist = abs(dx) - hw;

    if (shoreDist < -0.55) {
        let depthFrac = sat((-shoreDist - 0.55) / 3.4);
        let bedUndul = (noise2Z(vec2f(xz.x * 0.55, pzLin * 0.5), 12.0) - 0.5) * 0.09;
        return -(0.11 + 0.56 * smoothstep(0.0, 1.0, depthFrac)) + bedUndul;
    }

    let shelf = smoothstep(-0.55, 0.55, shoreDist);
    let rockNoise = fbm2Z(vec2f(xz.x * 0.65 + side * 3.1, pzLin * 0.5), 12.0);
    let slabStep = (floor(rockNoise * 3.2) + smoothstep(0.18, 0.82, fract(rockNoise * 3.2))) / 3.2;
    let cragFine = ridged2Z(vec2f(xz.x * 1.05 + side * 2.1, pzLin * (12.0 / PERIOD_Z)), 12.0);
    let boulder = smoothstep(0.54, 0.86, ridged2Z(vec2f(xz.x * 0.95 + 1.4, pzLin * 0.75), 18.0)) * 0.22 * (1.0 - smoothstep(1.6, 3.8, shoreDist));
    let promontory = shelf * (0.14 + 0.34 * slabStep + 0.20 * cragFine) + boulder * shelf;

    let wallT = max(0.0, shoreDist - 2.65);
    let crag = ridged2Z(vec2f(xz.x * 0.36 + side * 1.7, pzLin * (6.0 / PERIOD_Z)), 6.0);
    let flankRise = min(1.75, pow(max(1e-4, wallT * 0.12), 1.10) * (0.78 + 0.82 * crag));
    let talus = smoothstep(0.9, 4.4, shoreDist) * 0.24 * cragFine;

    let bedDip = (1.0 - shelf) * (-0.12 + 0.04 * rockNoise);
    return bedDip + promontory + talus + flankRise;
}

fn cirqueRidgeH(u : f32) -> f32 {
    let leftMain = 0.258 * max(0.0, 1.0 - abs(u + 0.44) * 2.25);
    let leftOuter = 0.232 * max(0.0, 1.0 - abs(u + 0.68) * 2.35);
    let leftStep = 0.196 * max(0.0, 1.0 - abs(u + 0.28) * 3.20);
    let leftPeak = max(max(leftMain, leftOuter), leftStep);

    let midCragL = 0.198 * max(0.0, 1.0 - abs(u + 0.088) * select(3.6, 5.2, u + 0.088 < 0.0));
    let midCragR = 0.168 * max(0.0, 1.0 - abs(u + 0.025) * 4.4);
    let saddleFloor = 0.118 * max(0.0, 1.0 - abs(u - 0.045) * 1.90);
    let midPeak = max(max(midCragL, midCragR), saddleFloor);

    let rightShoulder = 0.212 * max(0.0, 1.0 - abs(u - 0.19) * 3.10);
    let rightHorn = 0.264 * max(0.0, 1.0 - abs(u - 0.35) * 2.85);
    let rightSummit = 0.318 * max(0.0, 1.0 - abs(u - 0.56) * 2.10);
    let rightFar = 0.296 * max(0.0, 1.0 - abs(u - 0.82) * 1.95);
    let rightPeak = max(max(rightShoulder, rightHorn), max(rightSummit, rightFar));

    let ridgeMacro = max(max(leftPeak, midPeak), rightPeak) + 0.036 * smoothstep(0.36, 0.96, abs(u));
    let j1 = 1.0 - abs(noise2(vec2f(u * 9.5 + 3.2, 2.4)) * 2.0 - 1.0);
    let j2 = 1.0 - abs(noise2(vec2f(u * 24.0 - 1.7, 6.1)) * 2.0 - 1.0);
    let j3 = 1.0 - abs(noise2(vec2f(u * 54.0 + 5.4, 9.3)) * 2.0 - 1.0);
    return ridgeMacro + (j1 * 0.038 + j2 * 0.019 + j3 * 0.009 - 0.018) * smoothstep(0.02, 0.14, ridgeMacro);
}

fn evalAlpineHorizon(rd : vec3f, sunDir : vec3f, zScroll : f32, t : f32) -> vec3f {
    let glowAmt = sat(uniforms.alpenglow);
    let snowAmt = sat(uniforms.snow);
    let mAmt = sat(uniforms.mist);
    let phase = zScroll * (TAU / PERIOD_Z);

    let yUp = sat(rd.y);
    let skyZenith = vec3f(0.075, 0.175, 0.42);
    let skyMid = vec3f(0.22, 0.35, 0.60);
    let skyLow = mix(vec3f(0.42, 0.45, 0.60), vec3f(0.72, 0.50, 0.52), glowAmt * 0.72);
    var sky = mix(skyMid, skyZenith, pow(max(1e-4, yUp), 0.60));
    sky = mix(skyLow, sky, smoothstep(0.0, 0.34, yUp));

    let az = atan2(rd.x, max(0.08, rd.z));
    let cloudUv = vec2f(az * 2.2 + 0.06 * sin(t), yUp * 7.2);
    let clDens = smoothstep(0.44, 0.80, fbm3(cloudUv));
    let clSun = smoothstep(0.42, 0.82, fbm3(cloudUv + vec2f(-0.22, -0.18)));
    let clLit = exp(-clSun * 1.8);
    let highCloud = clDens * smoothstep(0.05, 0.20, yUp) * (1.0 - smoothstep(0.36, 0.64, yUp));
    let clShade = vec3f(0.32, 0.38, 0.56);
    let clGlow = vec3f(0.92, 0.62, 0.56);
    let highCloudCol = mix(clShade, clGlow, sat(clLit * 0.55 + glowAmt * (0.35 + 0.65 * smoothstep(-0.35, 0.40, -az))));
    sky = mix(sky, highCloudCol, highCloud * 0.34);

    let u = az + 0.03 * sin(phase);
    let ridgeH = cirqueRidgeH(u);

    var col = sky;
    if (rd.y < ridgeH) {
        let hFrac = sat((ridgeH - rd.y) / max(0.06, ridgeH));
        let dRidge = (cirqueRidgeH(u + 0.008) - cirqueRidgeH(u - 0.008)) * 22.0;
        let slopeTilt = clamp(-u * 2.8, -1.0, 1.0);
        let pUv = vec2f(u * 42.0 + slopeTilt * rd.y * 26.0, rd.y * 19.0);
        let ribA = 1.0 - abs(fbm3(pUv + vec2f(3.1, 1.7)) * 2.0 - 1.0);
        let ribSun = 1.0 - abs(fbm3(pUv + vec2f(3.1 - 0.42, 1.7 + 0.14)) * 2.0 - 1.0);
        let ribB = 1.0 - abs(fbm3(vec2f(u * 78.0 - slopeTilt * rd.y * 38.0, rd.y * 34.0) + vec2f(ribA * 1.4, 0.0)) * 2.0 - 1.0);
        let strata = noise2(vec2f(u * 34.0, rd.y * 74.0 + ribA * 1.8));
        let granFine = noise2(vec2f(u * 136.0, rd.y * 112.0));
        let microSlope = (ribB - ribA) * 1.85 + (granFine - 0.5) * 0.45;
        let pn = normalize(vec3f(-dRidge * 0.65 + microSlope, 0.40 + 0.36 * strata, -0.82));

        let ridgeCast = smoothstep(0.004, 0.052, cirqueRidgeH(u - 0.055) - (rd.y + 0.018));
        let ribCast = smoothstep(0.04, 0.34, ribSun - ribA);
        let bowlShadow = sat(1.0 - max(ridgeCast * 0.78, ribCast * 0.72));

        let directSun = sat(dot(pn, sunDir)) * (0.28 + 0.72 * bowlShadow);
        let rightBias = smoothstep(-0.12, 0.36, u + (rd.y - 0.14) * 1.35) * smoothstep(0.09, 0.25, rd.y);
        let ridgeCrest = 1.0 - smoothstep(0.05, 0.52, hFrac);
        let rightWarmth = sat(directSun * 0.68 + rightBias * (0.36 + 0.64 * ridgeCrest) * (0.30 + 0.70 * bowlShadow));

        let slopeHold = smoothstep(0.24, 0.68, pn.y + (strata - 0.48) * 0.42 - ribA * 0.26);
        let chute = pow(max(1e-4, 1.0 - ribA), 2.8) * smoothstep(0.06, 0.22, rd.y) * smoothstep(0.34, 0.76, strata);
        let saddleGlacier = exp(-sq((u + 0.05 + (rd.y - 0.10) * 0.72) * 7.2)) * smoothstep(0.062, 0.125, rd.y) * (1.0 - smoothstep(0.145, 0.185, rd.y));
        let rightShelfY = rd.y - (u - 0.36) * 0.14;
        let rightGlacier = exp(-sq((u - 0.42) * 3.8)) * smoothstep(0.140, 0.195, rightShelfY) * (1.0 - smoothstep(0.215, 0.275, rightShelfY));
        let leftShelfY = rd.y + (u + 0.44) * 0.12;
        let leftGlacier = exp(-sq((u + 0.44) * 4.8)) * smoothstep(0.135, 0.185, leftShelfY) * (1.0 - smoothstep(0.205, 0.255, leftShelfY));
        let cornice = (1.0 - smoothstep(0.03, 0.18, hFrac)) * smoothstep(0.48, 0.84, strata) * smoothstep(0.16, 0.25, rd.y);
        let glacierSheet = sat(saddleGlacier * 0.96 + rightGlacier * 0.94 + leftGlacier * 0.82) * smoothstep(0.20, 0.60, slopeHold + 0.26);
        var snowMask = sat(glacierSheet * (0.52 + 0.52 * snowAmt) + (chute * 0.82 * slopeHold + cornice * 0.44) * snowAmt);
        snowMask *= smoothstep(0.050, 0.105, rd.y);

        let rockDark = vec3f(0.014, 0.020, 0.036);
        let rockMid = vec3f(0.074, 0.084, 0.108);
        let screeCol = vec3f(0.100, 0.112, 0.130);
        var rockAlb = mix(rockDark, rockMid, sat(ribA * 0.46 + ribB * 0.34 + granFine * 0.20));
        let talusMask = (1.0 - smoothstep(0.025, 0.130, rd.y)) * smoothstep(-0.36, 0.36, 0.42 - abs(u));
        rockAlb = mix(rockAlb, screeCol * (0.78 + 0.40 * granFine), talusMask * 0.66);

        let snowCool = vec3f(0.32, 0.44, 0.66);
        let snowWarm = vec3f(0.98, 0.68, 0.45);
        let rockWarm = vec3f(0.98, 0.50, 0.26);

        let coolAmb = vec3f(0.32, 0.44, 0.68) * mix(0.62, 1.0, bowlShadow);
        let litRock = rockAlb * (coolAmb * (0.28 + 0.72 * ribB) + rockWarm * rightWarmth * glowAmt * 1.88);
        var litSnow = mix(snowCool, snowWarm, sat(rightWarmth * glowAmt * 1.42));
        litSnow *= (0.68 + 0.34 * sat(directSun + 0.32));

        var mtnCol = mix(litRock, litSnow, snowMask);
        mtnCol = mix(mtnCol, vec3f(0.15, 0.23, 0.38), 0.22 * (1.0 - smoothstep(0.04, 0.28, rd.y)));

        let spurJitter = 0.026 * (fbm3(vec2f(u * 14.0 + 1.3, 4.1)) - 0.45)
            + 0.012 * (1.0 - abs(noise2(vec2f(u * 38.0 - 2.1, 7.2)) * 2.0 - 1.0));
        let leftSpur = 0.195 * pow(max(1e-4, smoothstep(0.14, 0.84, -u)), 1.25) + spurJitter * smoothstep(0.12, 0.34, -u);
        let rightSpur = 0.225 * pow(max(1e-4, smoothstep(0.12, 0.84, u)), 1.25) + spurJitter * smoothstep(0.10, 0.32, u);
        let spurH = max(leftSpur, rightSpur);
        if (rd.y < spurH) {
            let spurEdge = (1.0 - smoothstep(spurH - 0.0032, spurH + 0.0032, rd.y)) * smoothstep(0.11, 0.24, abs(u));
            let sRib = 1.0 - abs(fbm3(vec2f(u * 54.0, rd.y * 28.0 + 2.3)) * 2.0 - 1.0);
            let sGran = noise2(vec2f(u * 165.0, rd.y * 135.0));
            var spurRock = mix(vec3f(0.016, 0.024, 0.036), vec3f(0.068, 0.078, 0.094), sat(sRib * 0.55 + sGran * 0.45));
            let spurSun = smoothstep(0.14, 0.25, rd.y) * smoothstep(0.35, 0.78, u) * glowAmt;
            spurRock = spurRock * (vec3f(0.28, 0.36, 0.52) + vec3f(0.95, 0.52, 0.26) * spurSun * 1.65);
            let sTalus = (1.0 - smoothstep(0.04, 0.14, rd.y)) * smoothstep(0.24, 0.58, abs(u));
            spurRock = mix(spurRock, vec3f(0.055, 0.064, 0.074) * (0.75 + 0.45 * sGran), sTalus * 0.55);
            let sTreeC = floor(u * 140.0 + 1.9);
            let sTreeF = fract(u * 140.0 + 1.9);
            let sTreeTip = (0.006 + 0.020 * hash21(vec2f(sTreeC, 27.3))) * max(0.0, 1.0 - abs(sTreeF - 0.5) * 2.2);
            let upperTimber = spurH * 0.68 + 0.016 * (fbm3(vec2f(u * 22.0 + 5.1, 2.7)) - 0.42) + sTreeTip;
            let upperWood = (1.0 - smoothstep(upperTimber - 0.0032, upperTimber + 0.0032, rd.y)) * smoothstep(0.020, 0.075, rd.y);
            let woodTex = noise2(vec2f(u * 130.0, rd.y * 145.0));
            let upperSpruce = mix(vec3f(0.008, 0.020, 0.016), vec3f(0.028, 0.050, 0.028), woodTex);
            spurRock = mix(spurRock, upperSpruce, upperWood * 0.86);
            mtnCol = mix(mtnCol, spurRock, spurEdge);
        }

        let centerOpening = smoothstep(0.05, 0.34, abs(u + 0.015));
        let flankTreeBase = 0.010 * centerOpening + 0.082 * pow(max(1e-4, smoothstep(0.20, 0.80, abs(u + 0.015))), 1.45);
        let standDens = 0.44 + 0.56 * fbm3(vec2f(u * 11.0 + 1.9, 3.4));
        let cA = floor(u * 76.0);
        let fA = fract(u * 76.0);
        let pA = 0.24 + 0.52 * hash21(vec2f(cA, 7.1));
        let hA = (0.38 + 0.62 * hash21(vec2f(cA, 19.3))) * max(0.0, 1.0 - abs(fA - pA) * 2.5);
        let cB = floor(u * 128.0 + 3.7);
        let fB = fract(u * 128.0 + 3.7);
        let pB = 0.22 + 0.56 * hash21(vec2f(cB, 31.7));
        let hB = (0.34 + 0.66 * hash21(vec2f(cB, 43.9))) * max(0.0, 1.0 - abs(fB - pB) * 2.4);
        let cC = floor(u * 205.0 + 9.2);
        let fC = fract(u * 205.0 + 9.2);
        let hC = hash21(vec2f(cC, 61.3)) * max(0.0, 1.0 - abs(fC - 0.5) * 2.1);
        let spireProfile = max(hA, max(hB * 0.88, hC * 0.70));
        let spireTip = (0.006 + 0.048 * spireProfile) * standDens * centerOpening;
        let treeH = flankTreeBase + spireTip;
        let treeMask = (1.0 - smoothstep(treeH - 0.0020, treeH + 0.0020, rd.y)) * smoothstep(0.002, 0.012, treeH) * centerOpening;
        let needleTex = noise2(vec2f(u * 145.0, rd.y * 165.0));
        let crownDepth = smoothstep(0.005, max(0.03, treeH), rd.y);
        let spruceCol = mix(vec3f(0.004, 0.010, 0.009), vec3f(0.022, 0.038, 0.022), sat(needleTex * 0.65 + crownDepth * 0.28));
        mtnCol = mix(mtnCol, spruceCol, treeMask);

        let wispA = fbm3(vec2f(u * 4.6 + 0.14 * sin(t) + 0.12 * sin(phase), rd.y * 22.0 + 0.08 * cos(t)));
        let wispB = fbm3(vec2f(u * 10.5 - 0.18 * cos(t) + 0.20 * cos(phase), rd.y * 38.0 + u * 5.5));
        let patchMask = smoothstep(0.38, 0.78, wispA * 0.56 + wispB * 0.44);
        let coveH = 0.005 + 0.015 * wispA + 0.008 * sin(u * 7.5 + phase);
        let shoreWisp = exp(-sq((rd.y - coveH) / (0.011 + 0.010 * wispB))) * patchMask * (0.32 + 0.68 * (1.0 - smoothstep(0.10, 0.48, abs(u + 0.08))));
        let slopeBaseY = 0.022 + 0.115 * pow(max(1e-4, smoothstep(0.24, 0.78, abs(u))), 1.35) + 0.020 * (wispA - 0.5);
        let slopePocket = smoothstep(0.46, 0.80, wispB) * smoothstep(0.26, 0.52, abs(u)) * (0.45 + 0.55 * smoothstep(-0.1, 0.45, u));
        let slopeWisp = exp(-sq((rd.y - slopeBaseY) / (0.014 + 0.012 * wispA))) * slopePocket;
        let mistFactor = sat((shoreWisp * 0.42 + slopeWisp * 0.34) * mAmt);
        let mistTint = mix(vec3f(0.44, 0.53, 0.64), vec3f(0.68, 0.60, 0.64), glowAmt * 0.36);
        mtnCol = mix(mtnCol, mistTint, mistFactor);

        let edgeAA = 1.0 - smoothstep(ridgeH - 0.0022, ridgeH + 0.0022, rd.y);
        col = mix(sky, mtnCol, edgeAA);
    }
    return col;
}

fn traceTarnTerrain(eye : vec3f, ray : vec3f, maxT : f32, zScroll : f32, isRefl : bool) -> f32 {
    var tm = select(0.30, 0.25, isRefl);
    var prevD = 1.0;
    var prevT = tm;
    let maxSteps = select(40, 18, isRefl);

    for (var i : i32 = 0; i < 40; i = i + 1) {
        if (i >= maxSteps || tm >= maxT) { break; }
        let p = eye + ray * tm;
        if (p.y > 3.6 && ray.y > 0.0) { return maxT; }
        let h = tarnHeight(vec2f(p.x, p.z + zScroll));
        let d = p.y - h;
        if (d < 0.015 + 0.002 * tm) {
            var lo = prevT;
            var hi = tm;
            if (prevD > 0.0) {
                for (var r : i32 = 0; r < 3; r = r + 1) {
                    let mid = 0.5 * (lo + hi);
                    let mp = eye + ray * mid;
                    if (mp.y - tarnHeight(vec2f(mp.x, mp.z + zScroll)) < 0.0) { hi = mid; } else { lo = mid; }
                }
            }
            return 0.5 * (lo + hi);
        }
        prevD = d;
        prevT = tm;
        tm += max(0.08 + tm * 0.022, d * select(0.44, 0.58, isRefl) + tm * 0.018);
    }
    return maxT;
}

fn calcTerrainNormal(p : vec3f, zScroll : f32, e : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let hL = tarnHeight(vec2f(p.x - e, pzLin));
    let hR = tarnHeight(vec2f(p.x + e, pzLin));
    let hD = tarnHeight(vec2f(p.x, pzLin - e));
    let hU = tarnHeight(vec2f(p.x, pzLin + e));
    return normalize(vec3f(hL - hR, 2.0 * e, hD - hU));
}

fn shadeTarnTerrain(p : vec3f, ray : vec3f, zScroll : f32, sunDir : vec3f, isRefl : bool) -> vec3f {
    let pzLin = p.z + zScroll;
    let glowAmt = sat(uniforms.alpenglow);
    let snowAmt = sat(uniforms.snow);
    let n = calcTerrainNormal(p, zScroll, select(0.048, 0.14, isRefl));

    let texA = noise2Z(vec2f(p.x * 1.5, pzLin * 1.5), 36.0);
    let texB = select(noise2Z(vec2f(p.x * 5.2 + texA * 1.8, pzLin * 5.0), 120.0), 0.5, isRefl);
    let micro = select(noise2Z(vec2f(p.x * 16.0, pzLin * 16.0), 384.0), 0.5, isRefl);
    let grain = select(noise2Z(vec2f(p.x * 36.0 + p.y * 28.0, pzLin * 34.0), 816.0), 0.5, isRefl);
    let crackA = 1.0 - abs(noise2Z(vec2f(p.x * 3.1 + p.y * 2.4, pzLin * 3.0), 72.0) * 2.0 - 1.0);
    let crackB = select(1.0 - abs(noise2Z(vec2f(p.x * 7.8 - p.y * 6.2, pzLin * 7.5), 180.0) * 2.0 - 1.0), 0.5, isRefl);
    let jointAO = smoothstep(0.08, 0.52, crackA) * mix(0.68, 1.0, smoothstep(0.12, 0.58, crackB));

    let graniteDark = vec3f(0.048, 0.056, 0.068);
    let graniteMid = vec3f(0.18, 0.195, 0.21);
    let quartzFleck = vec3f(0.38, 0.39, 0.40);
    var albedo = mix(graniteDark, graniteMid, sat(texA * 0.40 + texB * 0.36 + micro * 0.24));
    albedo = mix(albedo, quartzFleck, smoothstep(0.68, 0.94, grain) * 0.48);
    albedo *= mix(0.45, 1.06, jointAO);

    if (!isRefl) {
        let lichPatch = smoothstep(0.52, 0.80, texA * 0.55 + texB * 0.45) * smoothstep(0.24, 0.65, n.y) * smoothstep(0.14, 0.42, p.y);
        let lichenCol = mix(vec3f(0.16, 0.22, 0.13), vec3f(0.32, 0.36, 0.21), micro);
        albedo = mix(albedo, lichenCol, lichPatch * 0.42);
    }

    let flatTop = smoothstep(0.54, 0.84, n.y);
    let shoreBench = smoothstep(0.08, 0.34, p.y) * (1.0 - smoothstep(1.25, 2.4, p.y));
    let mossMask = flatTop * shoreBench * smoothstep(0.30, 0.68, texA * 0.60 + texB * 0.40);
    let mossCol = mix(vec3f(0.042, 0.078, 0.024), vec3f(0.135, 0.175, 0.048), sat(texB * 0.6 + micro * 0.4));
    albedo = mix(albedo, mossCol, mossMask * 0.88);

    if (!isRefl && mossMask > 0.22 && p.z < 14.0) {
        let lupPatch = smoothstep(0.56, 0.78, noise2Z(vec2f(p.x * 1.9 + 4.3, pzLin * 1.5), 36.0));
        let lupDots = smoothstep(0.62, 0.86, noise2Z(vec2f(p.x * 15.0, pzLin * 15.0), 360.0));
        let lupCol = mix(vec3f(0.16, 0.13, 0.44), vec3f(0.36, 0.26, 0.68), micro);
        albedo = mix(albedo, lupCol, lupPatch * lupDots * mossMask * 0.86);
    }

    let spruceZone = smoothstep(1.0, 1.9, p.y) * (1.0 - smoothstep(3.6, 5.2, p.y));
    let canopyTex = noise2Z(vec2f(p.x * 3.2, pzLin * 3.0), 72.0);
    let spruceMask = spruceZone * smoothstep(0.28, 0.65, canopyTex + n.y * 0.35);
    let spruceCol = mix(vec3f(0.014, 0.030, 0.020), vec3f(0.048, 0.078, 0.040), texB);
    albedo = mix(albedo, spruceCol, spruceMask * 0.88);

    let highSnow = smoothstep(mix(5.8, 3.2, snowAmt), mix(7.6, 4.8, snowAmt), p.y + texA * 1.4) * smoothstep(0.35, 0.72, n.y);
    albedo = mix(albedo, vec3f(0.68, 0.74, 0.84), highSnow * snowAmt * 0.90);

    let wetBand = 1.0 - smoothstep(0.0, 0.24, p.y);
    albedo *= mix(1.0, 0.44, wetBand);
    let rough = mix(0.88, 0.16, wetBand * 0.92);

    let nb = normalize(n + vec3f((texB - 0.5) * 0.38 + (crackB - 0.5) * 0.28, (crackA - 0.5) * 0.18, (micro - 0.5) * 0.36));
    let ndl = sat(dot(nb, sunDir));
    let highGlow = smoothstep(1.8, 5.8, p.y) * glowAmt;
    let skyAmb = mix(vec3f(0.11, 0.17, 0.28), vec3f(0.26, 0.34, 0.50), sat(nb.y * 0.5 + 0.5)) * mix(0.65, 1.0, jointAO);
    let sunCol = mix(vec3f(0.55, 0.60, 0.72), vec3f(1.42, 0.86, 0.54), sat(0.32 + highGlow * 0.68));
    var col = albedo * (skyAmb * 0.80 + sunCol * ndl * (0.36 + 0.92 * highGlow));

    if (wetBand > 0.04) {
        let refl = reflect(ray, nb);
        let wetSpec = pow(max(1e-4, sat(dot(refl, normalize(vec3f(0.0, 0.55, 0.82))))), mix(36.0, 10.0, rough));
        col += vec3f(0.28, 0.38, 0.52) * wetSpec * wetBand * 0.48;
    }
    return col;
}

fn shadeSubmergedCobbles(xz : vec2f, waterDepth : f32, sunFactor : f32) -> vec3f {
    let gA = xz * 3.25;
    let iA = floor(gA);
    let fA = fract(gA);
    var d1 = 8.0;
    var d2 = 8.0;
    var bestId = vec2f(0.0);
    var bestVec = vec2f(0.0);
    for (var jy : i32 = -1; jy <= 1; jy = jy + 1) {
        for (var jx : i32 = -1; jx <= 1; jx = jx + 1) {
            let off = vec2f(f32(jx), f32(jy));
            let cell = vec2f(iA.x + off.x, wrapMod(iA.y + off.y, 78.0));
            let r = off + vec2f(0.14) + 0.72 * hash22(cell) - fA;
            let dd = dot(r, r);
            if (dd < d1) {
                d2 = d1;
                d1 = dd;
                bestId = cell;
                bestVec = r;
            } else if (dd < d2) {
                d2 = dd;
            }
        }
    }
    let hId = hash21(bestId + vec2f(17.0, 9.0));
    let hTone = hash21(bestId + vec2f(43.0, 29.0));
    let hAng = hash21(bestId + vec2f(71.0, 13.0)) * TAU;
    let ca = cos(hAng);
    let sa = sin(hAng);
    let rv = vec2f(bestVec.x * ca - bestVec.y * sa, (bestVec.x * sa + bestVec.y * ca) * (1.12 + 0.22 * hTone));
    let pebA = noise2Z(vec2f(xz.x * 14.0, xz.y * 14.0), 336.0);
    let pebB = noise2Z(vec2f(xz.x * 32.0, xz.y * 32.0), 768.0);
    let clusterField = noise2Z(vec2f(xz.x * 1.25 + 2.1, xz.y * 1.25), 30.0);
    let rEll = length(rv) + (pebA - 0.5) * 0.075;
    let stoneRad = 0.38 + 0.24 * hash21(bestId + vec2f(5.0, 61.0));
    let rGap = sqrt(d2) - sqrt(d1);
    let cobbleMask = (1.0 - smoothstep(stoneRad - 0.055, stoneRad + 0.025, rEll)) * smoothstep(0.014, 0.068, rGap);

    let gB = xz * 8.5;
    let cellB = vec2f(floor(gB.x), wrapMod(floor(gB.y), 204.0));
    let fB = fract(gB) - (vec2f(0.20) + 0.60 * hash22(cellB + vec2f(11.0, 23.0)));
    let subRad = 0.34 + 0.14 * hash21(cellB + vec2f(3.0, 7.0));
    let subPeb = 1.0 - smoothstep(subRad - 0.06, subRad + 0.03, length(fB));
    let subTone = hash21(cellB);
    let siltBase = mix(vec3f(0.008, 0.014, 0.016), vec3f(0.022, 0.028, 0.026), sat(pebA * 0.6 + pebB * 0.4));
    let smallStone = mix(vec3f(0.026, 0.034, 0.038), vec3f(0.115, 0.118, 0.110), subTone * subTone) * (0.72 + 0.36 * pebB);
    let siltCol = mix(siltBase, smallStone, subPeb * 0.92);

    let domeH = sqrt(max(0.05, 1.0 - sat(sq(rEll / max(0.10, stoneRad)))));
    let cobN = normalize(vec3f(-bestVec.x / max(0.10, stoneRad), domeH * 1.15, -bestVec.y / max(0.10, stoneRad)));
    let cobLit = 0.36 + 0.70 * sat(dot(cobN, normalize(vec3f(-0.45, 0.78, -0.42))));
    let rimDark = smoothstep(0.0, 0.08, stoneRad - rEll) * smoothstep(0.016, 0.105, rGap);

    let stoneSlate = vec3f(0.024, 0.032, 0.038);
    let stoneMid = vec3f(0.082, 0.092, 0.096);
    let stoneGranite = vec3f(0.24, 0.25, 0.235);
    let stoneOchre = vec3f(0.19, 0.15, 0.105);
    var stoneCol = mix(stoneSlate, stoneMid, hTone);
    stoneCol = mix(stoneCol, stoneGranite, smoothstep(0.72, 0.96, hTone) * (0.45 + 0.55 * clusterField));
    stoneCol = mix(stoneCol, stoneOchre, smoothstep(0.68, 0.94, hId) * 0.55);
    stoneCol *= (0.72 + 0.34 * pebB) * cobLit * mix(0.26, 1.04, rimDark);

    let bed = mix(siltCol, stoneCol, cobbleMask * 0.94);

    let caustic = 0.90 + 0.20 * noise2Z(vec2f(xz.x * 5.2, xz.y * 5.0), 120.0);
    return bed * (0.56 + 0.48 * sunFactor) * caustic * exp(-waterDepth * 0.64);
}

fn shadeTarnWater(p : vec3f, ray : vec3f, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let ripAmp = 0.003 + 0.022 * sat(uniforms.ripples);
    let clar = 0.34 + 1.25 * sat(uniforms.clarity);
    let mAmt = sat(uniforms.mist);

    let r1 = noise2Z(vec2f(p.x * 2.2 + 0.12 * cos(t), pzLin * 3.0), 72.0) - 0.5;
    let r2 = noise2Z(vec2f(p.x * 5.8 - 0.16 * sin(t), pzLin * 8.0), 192.0) - 0.5;
    let r3 = sin(pzLin * (TAU / 4.0) - t + p.x * 1.1) * 0.35;
    let farCalm = 1.0 - 0.58 * smoothstep(4.5, 22.0, p.z);
    let wn = normalize(vec3f((r1 * 0.55 + r2 * 0.45) * ripAmp * farCalm, 1.0, (r3 * 0.28 + r1 * 0.50 + r2 * 0.52) * ripAmp * 1.38 * farCalm));

    let bedH = tarnHeight(vec2f(p.x, pzLin));
    let waterDepth = max(0.05, -bedH) + smoothstep(2.6, 7.6, p.z) * 1.65;
    let refrRay = normalize(vec3f(ray.x * 0.75, min(-0.24, ray.y * 0.92), ray.z * 0.75));
    let bedPath = min(2.6, waterDepth / max(0.24, -refrRay.y));
    let bedXZ = vec2f(p.x, pzLin) + refrRay.xz * (bedPath * 0.55);

    let deepTarn = vec3f(0.007, 0.032, 0.048);
    var underCol = deepTarn;
    if (p.z < 10.5 && waterDepth < 1.55) {
        let cobbleCol = shadeSubmergedCobbles(bedXZ, waterDepth, 0.85);
        let trans = exp(-bedPath * vec3f(1.18, 0.52, 0.42) / clar);
        let scatterTeal = vec3f(0.012, 0.064, 0.088) * (vec3f(1.0) - trans);
        underCol = cobbleCol * trans + scatterTeal;
        underCol = mix(underCol, deepTarn, smoothstep(3.6, 8.8, p.z));
    }

    var bounce = reflect(ray, wn);
    bounce.y = max(0.004, bounce.y);
    bounce = normalize(bounce);

    let rMax = 30.0;
    let rDist = traceTarnTerrain(p + vec3f(0.0, 0.03, 0.0), bounce, rMax, zScroll, true);
    var reflCol = vec3f(0.0);
    if (rDist < rMax - 0.5) {
        let rp = p + vec3f(0.0, 0.03, 0.0) + bounce * rDist;
        reflCol = shadeTarnTerrain(rp, bounce, zScroll, sunDir, true);
        let rFog = 1.0 - exp(-max(0.0, rDist - 8.0) * 0.032);
        let hRefl = evalAlpineHorizon(bounce, sunDir, zScroll, t);
        reflCol = mix(reflCol, hRefl, sat(max(rFog * 0.58, smoothstep(13.5, 26.5, rDist))));
    } else {
        reflCol = evalAlpineHorizon(bounce, sunDir, zScroll, t);
    }

    let ndv = sat(dot(wn, -ray));
    let fres = mix(0.035, 0.90, pow(max(1e-4, 1.0 - ndv), 3.3));
    let deepMirror = smoothstep(0.18, 0.72, waterDepth) * smoothstep(2.4, 8.5, p.z);
    let reflMix = sat(mix(fres * 0.65, fres, deepMirror));

    var col = mix(underCol, reflCol * vec3f(0.92, 0.96, 1.02), reflMix);

    let mistP1 = noise2Z(vec2f(p.x * 0.38 + 0.16 * sin(t), pzLin * 0.25), 6.0);
    let mistP2 = noise2Z(vec2f(p.x * 0.92 - 0.12 * cos(t), pzLin * 0.50), 12.0);
    let surfMist = smoothstep(10.0, 34.0, p.z) * smoothstep(0.36, 0.78, mistP1 * 0.62 + mistP2 * 0.38);
    col = mix(col, vec3f(0.36, 0.46, 0.58), surfMist * mAmt * 0.28);
    return col;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.15 + 0.14 * sin(t);
    let eyeY = 1.12 + (sat(uniforms.altitude) - 0.5) * 0.54 + 0.018 * cos(t);
    let eye = vec3f(tarnCenterX(zScroll) + swayX, eyeY, 0.0);
    let lookAt = vec3f(tarnCenterX(zScroll + 12.0) + swayX * 0.35, 1.22 + (sat(uniforms.altitude) - 0.5) * 0.22, 14.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(-0.76, 0.28, -0.58));

    let maxDist = 36.0;
    let gT = traceTarnTerrain(eye, ray, maxDist, zScroll, false);
    var waterT = 1e5;
    if (ray.y < -0.0001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    var col = vec3f(0.0);
    var bestT = maxDist;
    var hitWater = false;
    var hitTerrain = false;
    let terrainValid = (gT < maxDist - 0.01);
    if (ray.y < -0.0001 && (!terrainValid || waterT < gT)) {
        bestT = min(waterT, 180.0);
        hitWater = true;
        col = shadeTarnWater(eye + ray * bestT, ray, zScroll, t, sunDir);
    } else if (terrainValid) {
        bestT = gT;
        hitTerrain = true;
        col = shadeTarnTerrain(eye + ray * gT, ray, zScroll, sunDir, false);
    } else {
        col = evalAlpineHorizon(vec3f(ray.x, max(0.001, ray.y), ray.z), sunDir, zScroll, t);
    }

    if (hitWater) {
        let mAmt = sat(uniforms.mist);
        let hitP = eye + ray * bestT;
        let mistXZ = noise2Z(vec2f(hitP.x * 0.34 + 0.12 * sin(t), (hitP.z + zScroll) * 0.25), 6.0);
        let shoreHaze = smoothstep(26.0, 118.0, bestT) * (0.48 + 0.52 * smoothstep(0.28, 0.78, mistXZ));
        let horizonWisp = smoothstep(75.0, 175.0, bestT) * (0.38 + 0.62 * mAmt);
        let mistCol = mix(vec3f(0.26, 0.35, 0.48), vec3f(0.52, 0.58, 0.68), sat(mAmt * 0.58 + horizonWisp * 0.35));
        col = mix(col, mistCol, sat(shoreHaze * (0.26 + 0.34 * mAmt) + horizonWisp * 0.42));
    } else if (hitTerrain) {
        let mAmt = sat(uniforms.mist);
        let hitP = eye + ray * bestT;
        let mistXZ = noise2Z(vec2f(hitP.x * 0.34 + 0.12 * sin(t), (hitP.z + zScroll) * 0.25), 6.0);
        let mistElev = exp(-max(0.0, hitP.y) * 0.72) * (0.35 + 0.65 * smoothstep(0.30, 0.78, mistXZ));
        let farDissolve = smoothstep(14.5, 29.5, bestT);
        let fog = (1.0 - exp(-max(0.0, bestT - 12.0) * (0.012 + 0.018 * mAmt))) * mistElev;
        let mistCol = mix(vec3f(0.24, 0.32, 0.45), vec3f(0.46, 0.52, 0.62), mAmt * 0.52);
        var targetCol = mistCol;
        if (farDissolve > 0.005) {
            let skyCol = evalAlpineHorizon(vec3f(ray.x, max(0.004, ray.y), ray.z), sunDir, zScroll, t);
            targetCol = mix(mistCol, skyCol, sat(0.28 + 0.72 * farDissolve));
        }
        col = mix(col, targetCol, sat(max(fog * 0.44, farDissolve)));
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

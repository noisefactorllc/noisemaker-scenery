// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution : vec2f,
    time : f32,
    travel : f32,
    drift : f32,
    altitude : f32,
    surf : f32,
    sunlight : f32,
    chalk : f32,
    turf : f32,
    warmth : f32,
    _pad : f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 36.0;
const BAY_Z : f32 = 18.0;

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

fn smin(a : f32, b : f32, k : f32) -> f32 {
    let h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

fn cliffBaseX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 3.85 + 0.92 * sin(a + 0.35) + 0.38 * cos(2.0 * a - 0.5);
}

fn mapChalk(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let a = pzLin * (TAU / PERIOD_Z);
    let cx = cliffBaseX(pzLin);

    let pil1 = abs(fract(pzLin * (4.0 / PERIOD_Z) + 0.14 * sin(a * 2.0)) - 0.5) * 2.0;
    let pil2 = abs(fract(pzLin * (7.0 / PERIOD_Z) + 0.42) - 0.5) * 2.0;
    let buttress = (pil1 - 0.5) * 0.72 + (pil2 - 0.5) * 0.34;
    let bzFiss = wrapMod(pzLin + 4.2, BAY_Z) - 0.5 * BAY_Z;
    let fissure = 1.48 * exp(-sq(bzFiss * 0.68)) * smoothstep(-0.2, 3.2, p.y);
    let crag = (fbm3Z(vec2f(p.y * 0.48 + p.x * 0.22, pzLin * 0.5), 18.0) - 0.5) * 0.86;
    let bedPh = p.y * 3.4 + crag * 1.35 + sin(pzLin * (TAU / 18.0)) * 0.65;
    let strata = 0.044 * (sin(bedPh) + 0.28 * sin(2.0 * bedPh));
    let wallX = cx + buttress + fissure + crag + strata - 0.08 * max(0.0, p.y - 1.2);
    let inland = max(0.0, p.x - cx);
    let crestRoll = 1.85 * (1.0 - exp(-inland * 0.48)) - 0.14 * max(0.0, inland - 4.2);
    let topSlope = 5.35 + crestRoll + 0.52 * sin(a + p.x * 0.18) + 0.28 * cos(2.0 * a - p.x * 0.24) - 0.32 * exp(-sq(bzFiss * 0.58));
    let dMainCliff = max(wallX - p.x, p.y - topSlope);

    let coveW = 1.85 + 0.35 * sin(a * 2.0 + 0.9);
    let coveH = mix(-4.2, 0.52, smoothstep(cx - coveW - 1.2, cx + 0.4, p.x)) + (noise2Z(vec2f(p.x * 2.8, pzLin * 2.5), 90.0) - 0.5) * 0.14;
    let dCove = p.y - coveH;

    let pzBay = pzLin - 9.0;
    let bIdx = floor(pzBay / BAY_Z);
    let bMod = wrapMod(bIdx, 2.0);
    let bz = wrapMod(pzBay, BAY_Z) - 0.5 * BAY_Z;
    var dArch = 20.0;
    if (abs(bz) < 8.4 && p.x > -9.2 && p.x < cx + 3.4 && p.y < 9.2) {
        let shoulderBoost = bMod * (1.0 - smoothstep(cx - 5.2, cx - 1.8, p.x)) * 0.85;
        let browWeather = (fbm3Z(vec2f(p.x * 1.45 - p.y * 0.65 + bMod * 2.1, pzLin * 1.0), 36.0) - 0.5) * 0.48 * smoothstep(2.4, 5.0, p.y);
        let archH = 5.35 + 0.38 * bMod + shoulderBoost - 0.24 * max(0.0, cx - 1.4 - p.x) + 0.32 * sin(p.x * 0.85 + bMod * 2.2) + browWeather * 0.65;
        let legLean = 0.22 * max(0.0, 4.8 - p.y);
        let archCrag = (fbm3Z(vec2f(p.x * 0.85 + p.y * 0.55 + bMod * 3.1, pzLin * 0.5), 18.0) - 0.5) * 0.68 + browWeather * 0.45;
        let spanX = 2.85 + 0.32 * bMod;
        let aq = vec3f(p.x - (cx - 2.75 - 0.22 * bMod) + legLean * 0.34, p.y - (archH * 0.5 - 0.35), bz);
        var dButtress = sdBox(aq, vec3f(spanX, archH * 0.5 + 0.48, 1.22 + 0.28 * (1.0 - sat(p.y / 5.4)))) - 0.32 - crag * 0.52 - archCrag - strata * 0.90;
        let holeUV = vec2f((p.x - (cx - 2.95 - 0.26 * bMod) + crag * 0.18) / (1.12 + 0.14 * bMod), (p.y - 0.64) / (2.22 + 0.24 * bMod));
        let dHole = (length(holeUV) - 1.0) * 1.14;
        dButtress = max(dButtress, -dHole);
        dArch = dButtress;
    }

    let dRock = smin(dMainCliff, dArch, 0.55) * 0.72;
    var best = vec2f(dRock, 1.0);
    if (dCove < best.x) {
        best = vec2f(dCove, 3.0);
    }
    return best;
}

fn evalNormandySky(rd : vec3f, sunDir : vec3f, inRefl : bool) -> vec3f {
    let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);
    let up = sat(rd.y);
    let sunCos = dot(rd, sunDir);
    let sunDot = sat(sunCos);

    let g = 0.62;
    let hg = (1.0 - g * g) / (4.0 * PI * pow(max(0.08, 1.0 + g * g - 2.0 * g * sunCos), 1.5));
    let mieGlow = sat(hg * 0.28) * exp(-up * 4.5);

    let zenBlue = vec3f(0.055, 0.175, 0.39);
    let midBlue = vec3f(0.21, 0.38, 0.56);
    let horGold = mix(vec3f(0.52, 0.58, 0.60), vec3f(0.84, 0.68, 0.46) * sunAmt, sat(pow(max(1e-4, sunDot), 1.25) * 0.85 + 0.18));
    var sky = mix(horGold, midBlue, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenBlue, smoothstep(0.18, 0.66, up));
    sky += vec3f(0.88, 0.70, 0.44) * (pow(max(1e-4, sunDot), 10.0) * 0.20 + mieGlow * 0.28) * sunAmt;

    if (rd.y > 0.012 && !inRefl) {
        let cUV = rd.xz / (rd.y + 0.14);
        let sunStep = normalize(sunDir.xz + vec2f(1e-4)) * 0.28;

        let veilN = fbm4(cUV * vec2f(0.32, 0.48) + vec2f(4.2, -1.5));
        let veil = smoothstep(0.56, 0.86, veilN) * smoothstep(0.04, 0.22, up) * (1.0 - smoothstep(0.42, 0.78, up));
        sky = mix(sky, mix(vec3f(0.54, 0.60, 0.68), vec3f(0.94, 0.80, 0.60) * sunAmt, sat(sunDot * 0.7 + 0.25)), veil * 0.24);

        let c1 = fbm4(cUV * vec2f(0.76, 0.88) + vec2f(2.3, 0.8));
        let c2 = fbm4(cUV * vec2f(2.05, 2.25) + vec2f(c1 * 1.15, -0.7));
        let dens = smoothstep(0.49, 0.74, c1 * 0.56 + c2 * 0.44);

        let c1S = fbm4((cUV + sunStep) * vec2f(0.76, 0.88) + vec2f(2.3, 0.8));
        let c2S = fbm4((cUV + sunStep) * vec2f(2.05, 2.25) + vec2f(c1S * 1.15, -0.7));
        let sunOccl = smoothstep(0.47, 0.76, c1S * 0.56 + c2S * 0.44);
        let directLit = exp(-sunOccl * 2.45);
        let rim = (1.0 - smoothstep(0.14, 0.68, dens)) * (0.35 + 0.65 * pow(max(1e-4, sunDot), 1.5));

        let bandFade = smoothstep(0.015, 0.075, up) * (1.0 - smoothstep(0.34, 0.66, up));
        let alpha = sat(dens * bandFade * 0.92);

        let clShadow = vec3f(0.24, 0.27, 0.37);
        let clMid = vec3f(0.62, 0.58, 0.56) * (0.75 + 0.25 * sunAmt);
        let clLit = vec3f(1.02, 0.86, 0.62) * sunAmt;
        var clCol = mix(clShadow, clMid, sat(0.20 + 0.80 * directLit));
        clCol = mix(clCol, clLit, sat(directLit * (0.48 + 0.52 * sunDot) + rim * 0.62));
        clCol += vec3f(0.95, 0.74, 0.44) * mieGlow * (0.30 + 0.70 * (1.0 - dens)) * sunAmt * 0.48;
        sky = mix(sky, clCol, alpha);
    }

    if (rd.y < 0.004) {
        let seaT = 1.0 - smoothstep(-0.06, 0.004, rd.y);
        let farSea = mix(vec3f(0.09, 0.22, 0.24), vec3f(0.34, 0.42, 0.42) + vec3f(0.34, 0.26, 0.14) * pow(max(1e-4, sunDot), 2.4) * sunAmt, exp(-seaT * 3.2));
        sky = mix(sky, farSea, seaT);
    }
    return sky;
}

fn atlanticWaveH(xz : vec2f, zScroll : f32, t : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let sAmp = 0.42 + 0.72 * sat(uniforms.surf);
    let ph1 = xz.x * 0.95 + pzLin * (2.0 * TAU / PERIOD_Z) - t * 2.0;
    let ph2 = xz.x * 1.65 - pzLin * (3.0 * TAU / PERIOD_Z) - t * 3.0 + 1.1;
    let ph3 = xz.x * 2.75 + pzLin * (5.0 * TAU / PERIOD_Z) - t * 2.0 + 2.3;
    let swell1 = sin(ph1 + 0.34 * sin(ph1));
    let swell2 = sin(ph2 + 0.24 * sin(ph2));
    let swell3 = cos(ph3);
    let chop = (noise2Z(vec2f(xz.x * 2.4 + 0.24 * sin(t), pzLin * 2.0), 72.0) - 0.5) * 0.14;
    return -0.18 + sAmp * (0.145 * swell1 + 0.062 * swell2 + 0.032 * swell3 + chop);
}

fn traceOcean(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32, t : f32) -> f32 {
    if (ray.y > 0.06) { return maxDist; }
    var tm = 0.45;
    var lastT = tm;
    for (var i : i32 = 0; i < 44; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        let h = atlanticWaveH(p.xz, zScroll, t);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 4; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= atlanticWaveH(pm.xz, zScroll, t)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.08, (p.y - h) * 0.58 + 0.045 * tm);
    }
    return maxDist;
}

fn shadeChalk(p : vec3f, nIn : vec3f, matId : f32, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let cBoost = 0.65 + 0.55 * sat(uniforms.chalk);
    let tBoost = 0.50 + 0.80 * sat(uniforms.turf);
    let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);

    let tex = fbm3Z(vec2f(p.y * 1.45 + p.x * 0.85, pzLin * 1.0), 36.0);
    let fine = noise2Z(vec2f(p.y * 9.5 + p.x * 5.2, pzLin * 5.0), 180.0);
    let micro = noise2Z(vec2f(p.y * 24.0 + p.x * 14.0, pzLin * 12.0), 432.0);

    let crisp = fbm3Z(vec2f(p.y * 4.6 + p.x * 3.2, pzLin * 3.0), 108.0);
    var n = normalize(nIn + vec3f((fine - 0.5) * 0.50 + (micro - 0.5) * 0.30 + (crisp - 0.5) * 0.28, (tex - 0.5) * 0.30 + (crisp - 0.5) * 0.24, (fine - 0.5) * 0.50 + (micro - 0.5) * 0.28));
    var albedo : vec3f;
    var roughness = 0.90;
    var cavityAO = 1.0;

    if (matId < 2.5) {
        let warpN = fbm3Z(vec2f(p.x * 0.38 + p.y * 0.22, pzLin * 0.25), 9.0);
        let yWarp = p.y + (warpN - 0.5) * 0.88 + 0.22 * sin(pzLin * (TAU / 18.0) + p.x * 0.28);
        let strataW = sin(yWarp * 2.35 + 0.95 * sin(yWarp * 0.82) + 0.45 * cos(yWarp * 4.7));
        let strataN = fbm3Z(vec2f(yWarp * 2.6, pzLin * 0.5), 18.0);
        let marlSeam = smoothstep(0.72, 0.96, abs(strataW)) * (0.40 + 0.60 * strataN);

        let erodeMask = smoothstep(0.32, 0.78, fbm3Z(vec2f(p.x * 0.9 + p.y * 0.45, pzLin * 0.5), 18.0));
        let noduleN = noise2Z(vec2f(p.x * 6.5 + p.y * 14.0, pzLin * 4.0), 144.0);
        let flintBand = smoothstep(0.82, 0.97, strataW) * erodeMask * smoothstep(0.42, 0.80, noduleN);

        let blockFrac = fbm3Z(vec2f(p.x * 1.85 + p.y * 0.42, pzLin * 1.5), 54.0);
        let vertCrack = abs(blockFrac * 2.0 - 1.0);
        let crackAO = smoothstep(0.08, 0.48, vertCrack);
        let bzFiss = wrapMod(pzLin + 4.2, BAY_Z) - 0.5 * BAY_Z;
        let inFissure = exp(-sq(bzFiss * 0.58));
        cavityAO = mix(0.58, 1.0, crackAO) * (1.0 - flintBand * 0.28 - marlSeam * 0.22) * (1.0 - inFissure * 0.16);

        let ledgeSlope = cos(yWarp * 2.35 + 0.95 * sin(yWarp * 0.82)) * 0.22 + (strataN - 0.5) * 0.18;
        n = normalize(n + vec3f((blockFrac - 0.5) * 0.22, ledgeSlope * (1.0 - abs(nIn.y)), (blockFrac - 0.5) * 0.18));

        let dripStreak = fbm3Z(vec2f(p.x * 2.4 + tex * 0.9, pzLin * 2.0), 72.0);
        let ochreStain = smoothstep(0.32, 0.78, dripStreak) * (0.44 * smoothstep(0.25, 4.8, p.y) + 0.80 * inFissure) * (0.50 + 0.50 * (1.0 - crackAO));
        let screeWash = (1.0 - smoothstep(0.45, 2.25, p.y)) * smoothstep(0.28, 0.74, fine * 0.55 + tex * 0.45);
        let chalkBright = vec3f(0.79, 0.75, 0.66) * cBoost;
        let chalkCream = vec3f(0.50, 0.47, 0.41) * cBoost;
        let chalkOchre = vec3f(0.64, 0.36, 0.13);
        let chalkScree = vec3f(0.44, 0.34, 0.22);
        let flintDark = vec3f(0.15, 0.16, 0.17);

        albedo = mix(chalkCream, chalkBright, sat(0.30 + 0.42 * fine + 0.28 * micro));
        albedo = mix(albedo, chalkScree, screeWash * 0.42);
        albedo = mix(albedo, chalkOchre, sat(ochreStain * 0.66));
        albedo = mix(albedo, flintDark, sat(flintBand * 0.72 + marlSeam * 0.24));
        roughness = mix(0.94, 0.60, flintBand * 0.65);

        let tideDark = 1.0 - smoothstep(-0.15, 0.58, p.y);
        albedo = mix(albedo, vec3f(0.052, 0.068, 0.038), tideDark * 0.84);
        roughness = mix(roughness, 0.16, tideDark * 0.88);

        let grassMask = smoothstep(0.44, 0.76, nIn.y) * smoothstep(3.2, 5.1, p.y);
        let loamEdge = smoothstep(0.30, 0.52, nIn.y) * (1.0 - smoothstep(0.52, 0.76, nIn.y)) * smoothstep(3.1, 5.0, p.y);
        let bladeComb = noise2Z(vec2f(p.x * 12.0 + tex * 3.0, pzLin * 6.0), 216.0);
        let grassCol = mix(vec3f(0.072, 0.14, 0.026), vec3f(0.28, 0.34, 0.062), sat(tex * 0.45 + bladeComb * 0.55)) * tBoost;
        albedo = mix(albedo, vec3f(0.28, 0.21, 0.12), loamEdge * 0.65);
        albedo = mix(albedo, grassCol, grassMask * 0.94);
        roughness = mix(roughness, 0.80, grassMask);
    } else {
        let pebA = noise2Z(vec2f(p.x * 7.5 + tex * 2.2, pzLin * 7.0 - tex * 1.8), 252.0);
        let pebB = noise2Z(vec2f(p.x * 19.0 - pebA * 2.4, pzLin * 18.0 + pebA * 2.0), 648.0);
        let stoneR = smoothstep(0.28, 0.78, pebA * 0.54 + pebB * 0.46);
        let pebCol = mix(vec3f(0.22, 0.21, 0.19), vec3f(0.72, 0.68, 0.59), stoneR);
        albedo = pebCol * (0.76 + 0.30 * micro);
        let moss = smoothstep(0.46, 0.78, tex) * smoothstep(0.08, 0.46, p.y);
        albedo = mix(albedo, vec3f(0.11, 0.19, 0.036) * tBoost, moss * 0.54);
        let wetShingle = 1.0 - smoothstep(-0.04, 0.30, p.y);
        albedo *= mix(1.0, 0.52, wetShingle);
        roughness = mix(0.78, 0.20, wetShingle);
    }

    let rawNdl = dot(n, sunDir);
    let ndl = sat(rawNdl);
    let wrapDiff = sat((rawNdl + 0.18 * roughness) / (1.0 + 0.18 * roughness));
    let skyAmb = mix(vec3f(0.13, 0.20, 0.29), vec3f(0.28, 0.36, 0.46), sat(n.y * 0.5 + 0.5)) * cavityAO;
    let sunLit = vec3f(1.16, 0.90, 0.58) * mix(ndl, wrapDiff, 0.45 * roughness) * sunAmt * (0.65 + 0.35 * cavityAO);
    let chalkBounce = smoothstep(0.0, 2.6, p.y) * sat(-n.y * 0.5 + 0.5) * 0.18;

    let hVec = normalize(sunDir - ray);
    let specPow = mix(56.0, 8.0, roughness);
    let specAmt = (1.0 - roughness) * (1.0 - roughness) * 0.75;
    let spec = pow(max(1e-4, sat(dot(n, hVec))), specPow) * specAmt * sunAmt;
    return albedo * (skyAmb + sunLit + vec3f(0.86, 0.76, 0.56) * chalkBounce) + vec3f(0.92, 0.84, 0.68) * spec;
}

fn shadeAtlantic(p : vec3f, ray : vec3f, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let sAmt = sat(uniforms.surf);
    let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);

    let e = 0.065;
    let hC = atlanticWaveH(p.xz, zScroll, t);
    let hL = atlanticWaveH(p.xz - vec2f(e, 0.0), zScroll, t);
    let hR = atlanticWaveH(p.xz + vec2f(e, 0.0), zScroll, t);
    let hD = atlanticWaveH(p.xz - vec2f(0.0, e), zScroll, t);
    let hU = atlanticWaveH(p.xz + vec2f(0.0, e), zScroll, t);
    var n = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    let ripA = noise2Z(vec2f(p.x * 5.2 + 0.22 * sin(t), pzLin * 5.0), 180.0) - 0.5;
    let ripB = noise2Z(vec2f(p.x * 11.5 - 0.20 * cos(t), pzLin * 11.0), 396.0) - 0.5;
    n = normalize(n + vec3f(ripA * 0.15 + ripB * 0.09, 0.0, ripA * 0.13 - ripB * 0.09));

    let cx = cliffBaseX(pzLin);
    let nearCoast = 1.0 - smoothstep(-3.2, 6.2, cx - p.x);
    let crestH = sat((hC + 0.22) * 2.5);
    let sssWave = pow(max(1e-4, crestH), 1.6) * (0.45 + 0.55 * sat(dot(-ray, sunDir) * 0.5 + 0.5));

    let deepSea = vec3f(0.022, 0.088, 0.115);
    let shallowTurq = vec3f(0.048, 0.23, 0.21);
    let crestEmerald = vec3f(0.11, 0.39, 0.31);
    var bodyCol = mix(deepSea, shallowTurq, sat(nearCoast * 0.76 + 0.20));
    bodyCol = mix(bodyCol, crestEmerald, sat(sssWave * 0.82));

    var reflDir = reflect(ray, n);
    reflDir.y = max(0.012, reflDir.y);
    let reflSky = evalNormandySky(normalize(reflDir), sunDir, true);
    let fres = mix(0.06, 0.84, pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.6));
    var col = mix(bodyCol, reflSky * 0.86, fres);

    let hVec = normalize(sunDir - ray);
    let glint = pow(max(1e-4, sat(dot(n, hVec))), 58.0) * 0.82 * sunAmt;
    col += vec3f(0.92, 0.76, 0.50) * glint * 0.68;

    let rockDist = mapChalk(p, zScroll).x;
    let rockFoam = 1.0 - smoothstep(0.02, 2.05, rockDist);
    let laceA = fbm3Z(vec2f(p.x * 2.4 + 0.18 * sin(t), pzLin * 2.0), 72.0);
    let laceB = noise2Z(vec2f(p.x * 7.2 + laceA * 2.4, pzLin * 6.0 - laceA * 2.0), 216.0);
    let foamWeb = smoothstep(0.38, 0.74, laceA * 0.48 + laceB * 0.52);

    let ph1 = p.x * 0.95 + pzLin * (2.0 * TAU / PERIOD_Z) - t * 2.0;
    let rollerCrest = sin(ph1 + 0.34 * sin(ph1) + (laceA - 0.5) * 1.15);
    let rollerFoam = smoothstep(0.74, 0.97, rollerCrest) * smoothstep(-5.2, 2.2, p.x) * (0.42 + 0.68 * sAmt);
    let shoreFoam = sat(rockFoam * (0.32 + 0.94 * foamWeb) + smoothstep(0.74, 0.98, rockFoam) * 0.84);
    let foamMask = sat(max(shoreFoam, rollerFoam * (0.58 + 0.42 * foamWeb)));

    let foamCol = mix(vec3f(0.58, 0.68, 0.68), vec3f(0.84, 0.82, 0.76) * (0.68 + 0.28 * sunAmt), sat(crestH * 0.55 + 0.45));
    col = mix(col, foamCol, foamMask * 0.92);
    return col;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.65 + 0.14 * sin(t);
    let cx0 = cliffBaseX(zScroll);
    let eyeX = cx0 - 11.15 + swayX;
    let eyeY = 3.05 + (sat(uniforms.altitude) - 0.5) * 1.45 + 0.04 * cos(2.0 * t);
    let eye = vec3f(eyeX, eyeY, 0.0);
    let lookAt = vec3f(cx0 - 2.35 + swayX * 0.22, 2.25 + (sat(uniforms.altitude) - 0.5) * 0.45, 16.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(-0.72, 0.24, 0.65));

    let maxDist = 78.0;
    let skyCol = evalNormandySky(ray, sunDir, false);
    var col = skyCol;
    var bestT = maxDist;

    let seaT = traceOcean(eye, ray, maxDist - 1.0, zScroll, t);
    if (seaT < maxDist - 1.5) {
        bestT = seaT;
        col = shadeAtlantic(eye + ray * seaT, ray, zScroll, t, sunDir);
    }

    var tm = 0.45;
    var prevT = tm;
    let rockMax = min(bestT, 72.0);
    for (var i : i32 = 0; i < 72; i = i + 1) {
        if (tm >= rockMax) { break; }
        let p = eye + ray * tm;
        if (p.y > 12.0 && ray.y > 0.0) { break; }
        let resC = mapChalk(p, zScroll);
        let eps = 0.012 + 0.0008 * tm;
        if (resC.x < eps) {
            var lo = prevT;
            var hi = tm;
            for (var b : i32 = 0; b < 4; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                if (mapChalk(eye + ray * mid, zScroll).x < 0.012 + 0.0008 * mid) { hi = mid; } else { lo = mid; }
            }
            let hp = eye + ray * hi;
            let e = 0.022;
            let h0 = mapChalk(hp, zScroll);
            let n = normalize(vec3f(
                mapChalk(hp + vec3f(e, 0.0, 0.0), zScroll).x - h0.x,
                mapChalk(hp + vec3f(0.0, e, 0.0), zScroll).x - h0.x,
                mapChalk(hp + vec3f(0.0, 0.0, e), zScroll).x - h0.x
            ) + vec3f(1e-6));
            bestT = hi;
            col = shadeChalk(hp, n, h0.y, ray, zScroll, sunDir);
            break;
        }
        prevT = tm;
        tm += max(0.028 + 0.007 * tm, resC.x * 0.64);
    }

    if (bestT < maxDist - 1.0) {
        let fog = 1.0 - exp(-max(0.0, bestT - 14.0) * 0.014);
        let farFade = smoothstep(50.0, maxDist - 2.0, bestT);
        col = mix(col, skyCol, sat(max(fog * 0.54, farFade)));
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

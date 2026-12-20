// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution : vec2f,
    time : f32,
    travel : f32,
    drift : f32,
    altitude : f32,
    steam : f32,
    minerals : f32,
    turquoise : f32,
    sunlight : f32,
    warmth : f32,
    _pad : f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;
const TIER_SCALE : f32 = 3.10;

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

fn macroSlope(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let a = pzLin * (TAU / PERIOD_Z);
    let leftCascade = 0.96 * (1.0 - smoothstep(-6.2, 2.8, xz.x));
    let rightDrop = -0.26 * smoothstep(1.8, 7.2, xz.x);
    let lobe1 = 0.24 * sin(a + xz.x * 0.38) + 0.16 * cos(2.0 * a - xz.x * 0.56);
    let scallop = (fbm3Z(vec2f(xz.x * 0.38, pzLin * 0.375), 9.0) - 0.5) * 0.68;
    let microScallop = (noise2Z(vec2f(xz.x * 1.35 + scallop * 1.4, pzLin * 1.25), 30.0) - 0.5) * 0.16;
    return 0.65 + leftCascade + rightDrop + lobe1 + scallop + microScallop;
}

fn evalTerrace(xz : vec2f, zScroll : f32) -> vec3f {
    let pzLin = xz.y + zScroll;
    let m = macroSlope(xz, zScroll);
    let tiers = m * TIER_SCALE;
    let tid = floor(tiers);
    let f = fract(tiers);

    let stepRise = smoothstep(0.0, 0.20, f);
    let rimLip = exp(-sq((f - 0.22) * 14.0)) * 0.036 + exp(-sq((f - 0.96) * 16.0)) * 0.028;
    let fineFlute = sin(xz.x * 18.0 + pzLin * (24.0 * TAU / PERIOD_Z) + m * 12.0) * 0.011 * (1.0 - smoothstep(0.02, 0.22, f));
    let basinMask = smoothstep(0.22, 0.34, f) * (1.0 - smoothstep(0.88, 0.97, f));
    let microCrust = (noise2Z(vec2f(xz.x * 5.2, pzLin * 5.0), 120.0) - 0.5) * 0.018;

    let waterH = (tid + 0.935) / TIER_SCALE;
    let rockH = (tid + stepRise * 0.95) / TIER_SCALE + rimLip + fineFlute - basinMask * 0.145 + microCrust * (1.0 - basinMask * 0.94);

    let poolZone = (1.0 - smoothstep(1.55, 1.95, waterH)) * smoothstep(-6.8, -2.5, xz.x) * (1.0 - smoothstep(6.8, 11.2, xz.x));
    let effWaterH = mix(rockH - 0.04, waterH, poolZone * smoothstep(0.20, 0.32, f));
    return vec3f(rockH, effWaterH, sat(rimLip * 24.0));
}

fn evalGeyserSky(rd : vec3f, sunDir : vec3f, isRefl : bool) -> vec3f {
    let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);
    let up = sat(rd.y);
    let az = atan2(rd.x, max(rd.z, 0.001));
    let sunDot = sat(dot(rd, sunDir));

    let zenCol = vec3f(0.20, 0.28, 0.44);
    let midCol = vec3f(0.48, 0.42, 0.46);
    let horWarm = vec3f(0.78, 0.60, 0.44) * sunAmt;
    var sky = mix(horWarm, midCol, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenCol, smoothstep(0.18, 0.60, up));
    sky += vec3f(0.54, 0.42, 0.28) * pow(max(1e-4, sunDot), 7.0) * 0.20 * sunAmt;
    sky += vec3f(0.56, 0.46, 0.34) * pow(max(1e-4, sunDot), 28.0) * 0.12 * sunAmt;

    if (rd.y > 0.02) {
        let cUV = rd.xz / (rd.y + 0.18);
        let c1 = fbm4(cUV * vec2f(0.45, 0.75) + vec2f(1.4, 0.6));
        let c2 = fbm4(cUV * vec2f(1.2, 1.6) + vec2f(c1 * 1.1, -0.4));
        let cloud = smoothstep(0.42, 0.78, c1 * 0.6 + c2 * 0.4) * smoothstep(0.02, 0.14, up);
        let clCol = mix(vec3f(0.50, 0.46, 0.50), vec3f(0.84, 0.68, 0.50) * sunAmt, sat(pow(max(1e-4, sunDot), 1.8) * 0.75 + 0.20));
        sky = mix(sky, clCol, cloud * 0.42);
    }

    let passH = 0.105 + 0.055 * sin(az * 2.4 + 0.85) + 0.028 * fbm4(vec2f(az * 7.5 + 2.1, 1.7));
    if (rd.y < passH) {
        let aaFar = 1.0 - smoothstep(passH - 0.0025, passH, rd.y);
        let farCol = mix(vec3f(0.30, 0.32, 0.42), vec3f(0.72, 0.56, 0.44) * sunAmt, sat(pow(max(1e-4, sunDot), 1.4) * 0.72 + 0.24));
        sky = mix(sky, farCol, aaFar * 0.86);
    }

    let leftShoulder = 0.145 * exp(-sq((az + 0.62) * 1.85)) + 0.082 * exp(-sq((az + 0.22) * 3.8)) + max(0.0, -az - 0.38) * 0.08;
    let rightShoulder = 0.185 * exp(-sq((az - 0.52) * 1.75)) + 0.072 * exp(-sq((az - 0.88) * 2.6)) + max(0.0, az - 0.18) * 0.12;
    let ridgeWarp = fbm4(vec2f(az * 12.0, 3.3)) * 0.028;
    let hillTop = 0.042 + max(leftShoulder, rightShoulder) + ridgeWarp;
    let aaW = select(0.0032, 0.048, isRefl);

    if (rd.y < hillTop + aaW) {
        let aaHill = 1.0 - smoothstep(hillTop - aaW, hillTop + select(0.0, aaW, isRefl), rd.y);
        let tex = fbm4(vec2f(az * 28.0, rd.y * 36.0));
        let pineDark = vec3f(0.048, 0.068, 0.044);
        let pineWarm = vec3f(0.18, 0.16, 0.095) * sunAmt;
        var hillCol = mix(pineDark, pineWarm, sat(tex * 0.75 + 0.20) * (0.35 + 0.65 * (1.0 - smoothstep(-0.6, 0.6, az))));
        let valleyHaze = exp(-sq(max(0.0, rd.y) * 12.0)) * (0.52 + 0.48 * exp(-sq(az * 2.0)));
        let hazeCol = mix(vec3f(0.42, 0.40, 0.42), vec3f(0.80, 0.64, 0.48) * sunAmt, sat(pow(max(1e-4, sunDot), 1.3) * 0.68 + 0.30));
        hillCol = mix(hillCol, hazeCol, sat(valleyHaze * 0.74));
        sky = mix(sky, hillCol, aaHill * select(1.0, 0.72, isRefl));
    }

    if (!isRefl) {
        let nearBench = 0.062 * exp(-sq((az + 0.62) * 3.0)) + 0.095 * exp(-sq((az - 0.64) * 2.5)) + 0.036 * exp(-sq((az - 0.22) * 4.6));
        let jagA = noise2(vec2f(az * 46.0 + 1.3, 4.1));
        let jagB = noise2(vec2f(az * 118.0 - 2.7, 9.7));
        let jagC = noise2(vec2f(az * 240.0 + jagA * 3.5, 13.2));
        let nearTop = 0.010 + nearBench + (0.008 + 0.026 * jagA * (0.45 + 0.55 * jagB) + 0.008 * jagC) * smoothstep(0.012, 0.048, nearBench);
        if (rd.y < nearTop && nearBench > 0.008) {
            let aaNear = 1.0 - smoothstep(nearTop - 0.0025, nearTop, rd.y);
            let foli = fbm4(vec2f(az * 54.0, rd.y * 92.0));
            let crownTip = smoothstep(nearTop - 0.028, nearTop, rd.y);
            var nearPine = mix(vec3f(0.022, 0.038, 0.020), vec3f(0.11, 0.125, 0.058) * sunAmt, sat(foli * 0.72 + crownTip * 0.35));
            let lowMist = exp(-sq(max(0.0, rd.y) * 18.0));
            nearPine = mix(nearPine, vec3f(0.58, 0.49, 0.41) * sunAmt, sat(0.18 + 0.54 * lowMist));
            sky = mix(sky, nearPine, aaNear * smoothstep(0.008, 0.024, nearBench));
        }
    }

    return sky;
}

fn traceTerrace(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32) -> f32 {
    if (ray.y > 0.22) { return maxDist; }
    var tm = 0.25;
    var lastT = tm;
    for (var i : i32 = 0; i < 68; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        if (p.y > 4.2 && ray.y > 0.0) { return maxDist; }
        let tf = evalTerrace(p.xz, zScroll);
        let surfH = max(tf.x, tf.y);
        if (p.y <= surfH) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 4; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                let tmF = evalTerrace(pm.xz, zScroll);
                if (pm.y <= max(tmF.x, tmF.y)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.020, (p.y - surfH) * 0.38 + 0.020 * tm);
    }
    return maxDist;
}

fn shadeTerrace(p : vec3f, eye : vec3f, ray : vec3f, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let minAmt = sat(uniforms.minerals);
    let turqAmt = sat(uniforms.turquoise);
    let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);
    let dist = length(p - eye);
    let distAtten = exp(-dist * 0.042);

    let tf = evalTerrace(p.xz, zScroll);
    let rockH = tf.x;
    let waterH = tf.y;
    let rimMask = tf.z;
    let isWater = waterH > rockH + 0.004;

    let e = 0.042;
    let rL = evalTerrace(p.xz - vec2f(e, 0.0), zScroll).x;
    let rR = evalTerrace(p.xz + vec2f(e, 0.0), zScroll).x;
    let rD = evalTerrace(p.xz - vec2f(0.0, e), zScroll).x;
    let rU = evalTerrace(p.xz + vec2f(0.0, e), zScroll).x;
    let nRock = normalize(vec3f(rL - rR, 2.0 * e, rD - rU));

    let mTex = fbm3Z(vec2f(p.x * 1.4, pzLin * 1.25), 30.0);
    let fine = noise2Z(vec2f(p.x * 7.5, pzLin * 7.0), 168.0);
    let micro = noise2Z(vec2f(p.x * 22.0 + mTex * 2.0, pzLin * 20.0), 480.0);
    let streak = noise2Z(vec2f(p.x * 18.0 + mTex * 2.6, pzLin * 6.0), 144.0);
    let dripFlute = 0.5 + 0.5 * sin(p.x * 24.0 + pzLin * (24.0 * TAU / PERIOD_Z) + mTex * 8.0);

    let ivoryDry = vec3f(0.76, 0.72, 0.66);
    let creamWet = vec3f(0.46, 0.40, 0.31);
    let ochreGold = vec3f(0.58, 0.30, 0.075);
    let rustOrange = vec3f(0.46, 0.13, 0.025);
    let darkSinter = vec3f(0.14, 0.125, 0.11);

    let steepWall = 1.0 - smoothstep(0.42, 0.88, nRock.y);
    let mineralBand = smoothstep(0.28, 0.70, mTex * 0.55 + streak * 0.45) * minAmt;
    let rustPocket = smoothstep(0.44, 0.80, (1.0 - mTex) * 0.52 + fine * 0.48) * minAmt;
    let wetDryBand = 0.5 + 0.5 * sin(p.y * 42.0 + mTex * 4.5);
    let crustLip = sat(rimMask * (0.72 + 0.28 * micro) + smoothstep(0.58, 0.90, fine * 0.50 + micro * 0.50) * 0.44);

    var rockAlb = mix(creamWet, ivoryDry, sat(crustLip + (1.0 - steepWall) * wetDryBand * 0.32));
    rockAlb = mix(rockAlb, ochreGold, sat((steepWall * 0.62 + mineralBand * 0.62) * minAmt));
    rockAlb = mix(rockAlb, rustOrange, sat(rustPocket * (0.50 + 0.50 * (1.0 - rimMask)) * (0.65 + 0.35 * wetDryBand) * 0.90));
    rockAlb *= (0.78 + 0.30 * mix(micro, dripFlute * 0.5 + wetDryBand * 0.5, steepWall));
    rockAlb = mix(rockAlb, darkSinter, smoothstep(0.64, 0.94, 1.0 - fine * 0.5 - micro * 0.5) * 0.34);

    if (!isWater) {
        let n = normalize(nRock + vec3f(
            (streak - 0.5) * 0.34 + (dripFlute - 0.5) * 0.18 * steepWall,
            (micro - 0.5) * 0.22 + (wetDryBand - 0.5) * 0.16,
            (fine - 0.5) * 0.32 + (micro - 0.5) * 0.24
        ) * distAtten);
        let ndl = sat(dot(n, sunDir));
        let hVec = normalize(sunDir - ray);
        let wetPatch = smoothstep(0.32, 0.72, wetDryBand * 0.6 + mTex * 0.4);
        let wetSheen = pow(max(1e-4, sat(dot(n, hVec))), 44.0) * (0.10 + 0.42 * wetPatch) * sunAmt;
        let skyAmb = mix(vec3f(0.14, 0.17, 0.24), vec3f(0.32, 0.28, 0.26), sat(n.y * 0.5 + 0.5));
        let sunLit = vec3f(1.42, 1.04, 0.60) * ndl * sunAmt;
        return rockAlb * (skyAmb + sunLit) + vec3f(1.10, 0.84, 0.52) * wetSheen;
    }

    let wDepth = max(0.0, waterH - rockH);
    let windWave = sin(p.x * 9.5 + pzLin * (8.0 * TAU / PERIOD_Z) - t * 2.0 + mTex * 2.4) * 0.42;
    let ripB = noise2Z(vec2f(p.x * 7.5 + 0.28 * sin(t), pzLin * 7.0), 168.0) - 0.5;
    let ripC = noise2Z(vec2f(p.x * 19.0 - 0.22 * cos(t), pzLin * 18.0), 432.0) - 0.5;
    let ripFoot = exp(-dist * 0.095);
    let ripScale = 0.018 + 0.078 * ripFoot;
    let wn = normalize(vec3f((windWave * 0.34 + ripB * 0.65 + ripC * 0.45 * ripFoot) * ripScale, 1.0, (windWave * 0.36 - ripB * 0.62 + ripC * 0.48 * ripFoot) * ripScale));

    let floorLit = mix(rockAlb, vec3f(0.52, 0.30, 0.10), 0.45 * minAmt) * (0.45 + 0.55 * sunAmt);
    let shallowTeal = mix(vec3f(0.10, 0.42, 0.44), vec3f(0.16, 0.60, 0.58), turqAmt);
    let deepTurq = mix(vec3f(0.035, 0.22, 0.30), vec3f(0.055, 0.40, 0.46), turqAmt);
    let depthAbsorb = 1.0 - exp(-wDepth * (13.0 + 10.0 * turqAmt));
    var waterBody = mix(floorLit, mix(shallowTeal, deepTurq, smoothstep(0.015, 0.08, wDepth)), sat(depthAbsorb));
    waterBody += vec3f(0.08, 0.14, 0.14) * smoothstep(0.35, 0.85, windWave * 0.5 + 0.5) * 0.25;

    var reflDir = reflect(ray, wn);
    reflDir.y = max(0.012, reflDir.y);
    let reflSky = evalGeyserSky(normalize(reflDir), sunDir, true);
    let fres = mix(0.12, 0.86, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 3.1));
    var col = mix(waterBody, reflSky * 0.80, fres * 0.84);

    let hVec = normalize(sunDir - ray);
    let glint = pow(max(1e-4, sat(dot(wn, hVec))), 68.0) * 0.34 * sunAmt;
    col += vec3f(0.95, 0.78, 0.52) * glint;
    return col;
}

fn applySteamPlumes(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let stAmt = sat(uniforms.steam);
    let sunAmt = 0.55 + 0.65 * sat(uniforms.sunlight);
    if (stAmt <= 0.02 || ray.z <= 0.12) { return col; }

    var steamAcc = vec3f(0.0);
    var trans = 1.0;
    let sStep = 4.0;
    let k0 = floor((eye.z + zScroll) / sStep);

    for (var k : i32 = 0; k < 7; k = k + 1) {
        let idx = k0 + f32(k);
        let sMod = wrapMod(idx, 6.0);
        let sz = (idx + 0.5) * sStep - zScroll;
        let st = (sz - eye.z) / ray.z;
        if (st <= 2.4 || st >= depth || st > 32.0) { continue; }
        let sp = eye + ray * st;
        if (sp.y < -0.2 || sp.y > 5.8) { continue; }

        let h1 = hash21(vec2f(sMod * 11.3, 5.7));
        let h2 = hash21(vec2f(sMod * 7.9, 19.1));
        let ventX = mix(-2.8, 3.4, h1) + 0.55 * sin(sMod * 2.1);
        let ventBaseY = max(0.2, evalTerrace(vec2f(ventX, sz), zScroll).y);
        let riseY = sp.y - ventBaseY;
        if (riseY < -0.15 || riseY > 4.2) { continue; }

        let uRise = sat(riseY / 3.4);
        let driftX = (sp.x - ventX) - uRise * (0.55 + 0.38 * sin(t + sMod * 1.4));
        let plumeW = 0.52 + uRise * 1.35;
        let env = exp(-sq(driftX / plumeW)) * smoothstep(0.02, 0.35, riseY) * (1.0 - smoothstep(1.5, 3.3, riseY));

        let wispA = fbm4(vec2f(sp.x * 1.15 + 0.25 * sin(t + h2 * TAU), riseY * 1.15 - 0.35 * sin(t + sMod)));
        let wispB = fbm4(vec2f(sp.x * 2.4 - 0.22 * cos(t), riseY * 2.1 - 0.42 * cos(t + h1 * TAU) + wispA * 1.2));
        let dens = env * smoothstep(0.30, 0.74, wispA * 0.52 + wispB * 0.48);
        let rangeFade = smoothstep(2.4, 5.2, st) * (1.0 - smoothstep(22.0, 31.0, st));
        let alpha = sat(dens * rangeFade * stAmt * 0.68);

        if (alpha > 0.01) {
            let backSun = pow(max(1e-4, sat(dot(ray, sunDir))), 1.8);
            let shadeSteam = vec3f(0.36, 0.38, 0.44);
            let litSteam = vec3f(0.96, 0.78, 0.56) * sunAmt;
            let pCol = mix(shadeSteam, litSteam, sat(backSun * 0.65 + wispB * 0.40 + (1.0 - uRise) * 0.18));
            steamAcc += pCol * alpha * trans;
            trans *= (1.0 - alpha);
        }
    }
    return col * trans + steamAcc;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.85 + 0.10 * sin(t);
    let eyeX = 0.45 + swayX;
    let smoothBase = macroSlope(vec2f(eyeX, 0.0), zScroll);
    let eyeY = smoothBase + 1.82 + (sat(uniforms.altitude) - 0.5) * 0.95 + 0.025 * cos(2.0 * t);
    let eye = vec3f(eyeX, eyeY, 0.0);
    let lookAt = vec3f(eyeX * 0.22 + 0.55, eyeY - 0.92 + (sat(uniforms.altitude) - 0.5) * 0.30, 11.5);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(-0.56, 0.24, 0.79));

    let maxDist = 48.0;
    let skyCol = evalGeyserSky(ray, sunDir, false);
    var col = skyCol;
    var bestT = maxDist;

    let hitT = traceTerrace(eye, ray, maxDist, zScroll);
    if (hitT < maxDist - 0.1) {
        bestT = hitT;
        col = shadeTerrace(eye + ray * hitT, eye, ray, zScroll, t, sunDir);
        let fog = 1.0 - exp(-max(0.0, hitT - 9.0) * 0.026);
        let farFade = smoothstep(28.0, maxDist - 1.5, hitT);
        col = mix(col, skyCol, sat(max(fog * 0.58, farFade)));
    }

    col = applySteamPlumes(eye, ray, col, bestT, zScroll, t, sunDir);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    glide: f32,
    altitude: f32,
    sunrise: f32,
    mist: f32,
    ripples: f32,
    foliage: f32,
    clouds: f32,
    shimmer: f32,
    _pad0: f32,
};
@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const STEP_H : f32 = 0.36;

fn sat(x : f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x : f32) -> f32 { return x * x; }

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

fn fbm4(pIn : vec2f) -> f32 {
    var p = pIn;
    var s = 0.0;
    var a = 0.5;
    for (var i : i32 = 0; i < 4; i = i + 1) {
        s += a * noise2(p);
        let nx = 0.80 * p.x + 0.60 * p.y;
        let ny = -0.60 * p.x + 0.80 * p.y;
        p = vec2f(nx, ny) * 2.03 + vec2f(13.7, 9.3);
        a *= 0.5;
    }
    return s;
}

fn sdBox(p : vec3f, b : vec3f) -> f32 {
    let q = abs(p) - b;
    return length(max(q, vec3f(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

fn evalDawnSky(rd : vec3f, sunDir : vec3f, t : f32, withMountains : bool) -> vec3f {
    let sWarm = 0.55 + 0.65 * sat(uniforms.sunrise);
    let cAmt = sat(uniforms.clouds);
    let mAmt = sat(uniforms.mist);

    let elev = sat(rd.y);
    let sunDot = sat(dot(rd, sunDir));
    let az = atan2(rd.x, max(rd.z, 0.001));

    let zenithCol = vec3f(0.11, 0.145, 0.28);
    let midSky = mix(vec3f(0.36, 0.28, 0.39), vec3f(0.76, 0.44, 0.29) * sWarm, pow(sunDot, 1.8));
    let horCol = mix(vec3f(0.54, 0.38, 0.36), vec3f(0.98, 0.56, 0.24) * sWarm, pow(sunDot, 1.3));
    var sky = mix(horCol, midSky, smoothstep(0.02, 0.22, elev));
    sky = mix(sky, zenithCol, smoothstep(0.18, 0.58, elev));

    sky += vec3f(0.82, 0.42, 0.14) * pow(sunDot, 10.0) * 0.32 * sWarm;
    sky += vec3f(1.45, 0.82, 0.30) * pow(sunDot, 95.0) * 0.68 * sWarm;
    let sunDisc = smoothstep(0.99958, 0.99988, dot(rd, sunDir));
    sky += vec3f(3.4, 2.35, 1.25) * sunDisc * sWarm;

    if (rd.y > 0.015 && cAmt > 0.01) {
        let cUV = rd.xz / (rd.y + 0.085);
        let drift = vec2f(0.14 * sin(t), 0.10 * cos(t));
        let c1 = fbm4(cUV * vec2f(0.32, 0.56) + drift + vec2f(1.9, -1.2));
        let c2 = fbm4(cUV * vec2f(0.88, 1.35) - drift * 1.1 + vec2f(c1 * 1.15, -c1 * 0.75));
        let cDense = c1 * 0.58 + c2 * 0.42;
        let cMask = smoothstep(0.32, 0.72, cDense) * smoothstep(0.015, 0.12, rd.y) * cAmt;
        let rimLit = sat(pow(sunDot, 1.9) * (0.40 + 0.95 * smoothstep(0.30, 0.68, c2)) + 0.16 * (1.0 - smoothstep(0.45, 0.78, c1)));
        let cloudBase = mix(vec3f(0.20, 0.18, 0.30), vec3f(0.52, 0.28, 0.28), pow(sunDot, 1.4));
        let cloudLit = vec3f(1.25, 0.66, 0.30) * sWarm;
        let cloudCol = mix(cloudBase, cloudLit, sat(rimLit * 0.92));
        sky = mix(sky, cloudCol, cMask * 0.88);
    }

    if (withMountains) {
        let m0 = 0.128 + 0.042 * sin(az * 3.8 + 0.6) + 0.028 * fbm4(vec2f(az * 7.2 + 2.1, 1.4))
               - 0.044 * exp(-sq((az + 0.04) * 3.2));
        if (rd.y < m0) {
            let col0 = mix(vec3f(0.36, 0.31, 0.45), vec3f(0.78, 0.50, 0.35) * sWarm, pow(sunDot, 2.0) * 0.68);
            sky = mix(sky, col0, (1.0 - smoothstep(m0 - 0.004, m0, rd.y)) * 0.92);
        }

        let m1 = 0.092 + 0.118 * smoothstep(0.06, 0.60, abs(az - 0.02))
               + 0.038 * fbm4(vec2f(az * 6.5 - 1.5, 4.1))
               - 0.042 * exp(-sq((az - 0.08) * 3.8));
        if (rd.y < m1) {
            let ridgeTex1 = fbm4(vec2f(az * 18.0, rd.y * 48.0));
            let cleftMist = exp(-max(0.0, rd.y - 0.028) * 34.0) * exp(-sq((az - 0.08) * 3.2)) * mAmt;
            var col1 = mix(vec3f(0.15, 0.19, 0.31), vec3f(0.24, 0.26, 0.38), ridgeTex1 * 0.55);
            col1 = mix(col1, vec3f(0.62, 0.44, 0.44), sat(0.12 + 0.50 * cleftMist + 0.34 * pow(sunDot, 2.4)));
            sky = mix(sky, col1, 1.0 - smoothstep(m1 - 0.003, m1, rd.y));
        }

        let leftFlank = (1.0 - smoothstep(-0.74, -0.06, az)) * 0.21;
        let rightFlank = smoothstep(0.18, 0.78, az) * 0.17;
        let treeLine2 = 0.007 * (noise2(vec2f(az * 46.0, 2.7)) - 0.5);
        let m2 = 0.056 + leftFlank + rightFlank + 0.032 * fbm4(vec2f(az * 8.5 + 5.3, 2.7))
               - 0.042 * exp(-sq((az - 0.10) * 3.8)) + treeLine2;
        if (rd.y < m2) {
            let slopeFolds = fbm4(vec2f(az * 24.0 + rd.y * 16.0, rd.y * 54.0));
            let ravineShade = smoothstep(0.28, 0.72, sin(az * 18.0 + rd.y * 28.0 + slopeFolds * 3.5) * 0.5 + 0.5);
            let canopyFine = fbm4(vec2f(az * 72.0, rd.y * 150.0));
            let ridgeSun = smoothstep(m2 - 0.018, m2, rd.y) * pow(sunDot, 2.0);
            let shadowFor = vec3f(0.045, 0.065, 0.105);
            let litFor = vec3f(0.125, 0.138, 0.108);
            var forest = mix(shadowFor, litFor, sat(ravineShade * 0.52 + canopyFine * 0.48));
            forest += vec3f(0.50, 0.30, 0.14) * ridgeSun * sWarm * 0.78;
            let valleyDepthHaze = smoothstep(m2, m2 - 0.09, rd.y) * 0.46;
            let depthCol = mix(vec3f(0.18, 0.22, 0.32), vec3f(0.56, 0.44, 0.44), pow(sunDot, 2.0) * 0.55);
            forest = mix(forest, depthCol, valleyDepthHaze);
            let gorgeMist = exp(-sq((rd.y - 0.032) * 34.0)) * smoothstep(0.32, 0.76, fbm4(vec2f(az * 7.5 + 0.20 * sin(t), rd.y * 28.0))) * mAmt;
            let mistCol = mix(vec3f(0.58, 0.55, 0.64), vec3f(0.95, 0.68, 0.50) * sWarm, pow(sunDot, 1.8) * 0.65);
            let col2 = mix(forest, mistCol, sat(gorgeMist * 0.76));
            sky = mix(sky, col2, 1.0 - smoothstep(m2 - 0.003, m2, rd.y));
        }

        let spurL = (1.0 - smoothstep(-0.78, -0.02, az)) * 0.155;
        let spurR = smoothstep(0.20, 0.80, az) * 0.135;
        let treeLine3 = 0.008 * (noise2(vec2f(az * 54.0 + 3.1, 6.4)) - 0.5);
        let m3 = -0.012 + spurL + spurR + 0.022 * fbm4(vec2f(az * 11.0 + 1.2, 6.4)) - 0.024 * exp(-sq((az - 0.12) * 4.5)) + treeLine3;
        if (rd.y < m3) {
            let hillFold = fbm4(vec2f(az * 20.0 - rd.y * 14.0, rd.y * 52.0));
            let ridgeCrest = smoothstep(0.32, 0.78, sin(az * 16.0 - rd.y * 22.0 + hillFold * 3.8) * 0.5 + 0.5);
            let fineTrees = fbm4(vec2f(az * 95.0, rd.y * 210.0));
            var nearFor = mix(vec3f(0.024, 0.044, 0.042), vec3f(0.095, 0.118, 0.064), sat(ridgeCrest * 0.55 + fineTrees * 0.45));
            let leftSlope = (1.0 - smoothstep(-0.55, -0.04, az)) * smoothstep(m3 - 0.12, m3 - 0.015, rd.y);
            let distStep = pow(sat(sin((rd.y * 145.0 + az * 26.0 + hillFold * 4.0) * PI)), 10.0);
            nearFor += vec3f(0.24, 0.19, 0.12) * distStep * leftSlope * sWarm * 0.28;
            let lowHaze = smoothstep(m3, m3 - 0.095, rd.y) * 0.42;
            let hazeT = mix(vec3f(0.22, 0.25, 0.34), vec3f(0.62, 0.48, 0.44), pow(sunDot, 1.8) * 0.52);
            nearFor = mix(nearFor, hazeT, lowHaze);
            let wisp = fbm4(vec2f(az * 8.5 - 0.18 * sin(t), rd.y * 26.0));
            let lowWisp = exp(-sq((rd.y + 0.008) * 26.0)) * smoothstep(0.36, 0.78, wisp) * mAmt;
            let wispCol = mix(vec3f(0.60, 0.56, 0.66), vec3f(0.94, 0.70, 0.52) * sWarm, pow(sunDot, 1.6) * 0.60);
            sky = mix(sky, mix(nearFor, wispCol, sat(lowWisp * 0.74)), 1.0 - smoothstep(m3 - 0.003, m3, rd.y));
        }
    }
    return sky;
}

fn evalHillRaw(xz : vec2f) -> f32 {
    let warpZ = 1.75 * sin(xz.x * 0.16 + 0.5) + 0.90 * cos(xz.x * 0.31 - xz.y * 0.10);
    let warpX = 1.35 * cos(xz.y * 0.14 - 0.4) + 0.65 * sin(xz.y * 0.27 + xz.x * 0.08);
    let q = xz + vec2f(warpX, warpZ);

    let baseSlope = 4.95 - 0.160 * q.y + 0.010 * sq(q.x + 0.8);
    let dSpur = (q - vec2f(6.2, 22.0)) * vec2f(0.118, 0.138);
    let spur = 3.25 * exp(-dot(dSpur, dSpur));
    let leftHill = (1.0 - smoothstep(-24.0, -3.2, q.x)) * (2.55 + 0.055 * max(0.0, q.y - 12.0));
    let backDrop = -9.5 * smoothstep(25.5, 42.0, xz.y);
    let organicEdge = 0.055 * sin(xz.x * 1.15 + xz.y * 0.85) + 0.032 * cos(xz.x * 2.4 - xz.y * 1.9);

    return baseSlope + spur + leftHill + backDrop + organicEdge;
}

fn evalTerrace(xz : vec2f) -> vec4f {
    let raw = evalHillRaw(xz);
    let u = raw / STEP_H;
    let lvl = floor(u);
    let f = fract(u);

    let divCoord = (xz.x * 0.145 + xz.y * 0.075 + 0.28 * sin(xz.y * 0.18 + lvl * 1.7)) + lvl * 0.618;
    let divFrac = abs(fract(divCoord) - 0.5);
    let divRough = 0.008 * sin(xz.x * 4.5 + xz.y * 3.8);
    let divMask = 1.0 - smoothstep(0.014, 0.042 + divRough, divFrac);

    let bundRough = 0.028 * sin(xz.x * 3.4 - xz.y * 2.7) + 0.016 * cos(xz.x * 7.1 + xz.y * 5.8);
    let bundW = 0.185 + 0.024 * sin(xz.x * 0.85 + xz.y * 0.65) + bundRough;
    let waterLevel = (lvl + 1.0) * STEP_H;
    let prevWater = lvl * STEP_H;

    if (f < bundW) {
        let tWall = f / bundW;
        let rise = smoothstep(0.0, 0.54, tWall);
        let tuftBump = 0.024 * sin(xz.x * 6.2 + xz.y * 5.4) * sin(tWall * PI);
        let crown = sin(sat((tWall - 0.42) / 0.58) * PI) * 0.095 + tuftBump;
        let h = mix(prevWater, waterLevel, rise) + crown;
        let slopeMask = 1.0 - smoothstep(0.38, 0.76, tWall);
        return vec4f(h, 0.0, slopeMask, lvl);
    }

    if (divMask > 0.05) {
        let hDiv = waterLevel + 0.082 * divMask;
        return vec4f(hDiv, select(0.0, 1.0, divMask < 0.35), 0.32 * divMask, lvl);
    }

    return vec4f(waterLevel, 1.0, 0.0, lvl);
}

fn mapPavilion(p : vec3f, pavC : vec3f) -> vec2f {
    var q = p - pavC;
    let c = 0.94;
    let s = -0.34;
    q = vec3f(c * q.x - s * q.z, q.y, s * q.x + c * q.z);

    let qp = vec3f(abs(q.x) - 0.88, q.y - 0.76, abs(q.z) - 0.68);
    let dPosts = sdBox(qp, vec3f(0.072, 0.80, 0.072));
    let dDeck = sdBox(q - vec3f(0.0, 0.14, 0.0), vec3f(1.02, 0.16, 0.82));
    let dRail = max(sdBox(q - vec3f(0.0, 0.56, 0.0), vec3f(0.92, 0.042, 0.72)), -sdBox(q - vec3f(0.0, 0.56, 0.0), vec3f(0.80, 0.12, 0.60)));
    let dWood = min(min(dPosts, dDeck), dRail);

    let roofH = 2.26 - abs(q.z) * 0.60;
    let dRoofSlab = max(max(abs(q.x) - 1.34, abs(q.z) - 1.14), max(q.y - roofH, (roofH - 0.14) - q.y));
    let dRidgeBeam = sdBox(q - vec3f(0.0, 2.24, 0.0), vec3f(1.38, 0.07, 0.08));
    let dRoof = min(dRoofSlab, dRidgeBeam);

    return vec2f(min(dWood, dRoof), select(1.0, 2.0, dRoof < dWood));
}

struct FolHit {
    hit : bool,
    t : f32,
    col : vec3f,
};

fn evalFoliageWaterContact(hp : vec3f, reflRay : vec3f, t : f32) -> vec2f {
    if (hp.z > 25.0 || abs(hp.x) > 15.5) { return vec2f(0.0); }
    var contactAO = 0.0;
    var reflMask = 0.0;
    for (var i : i32 = 0; i < 5; i = i + 1) {
        var baseXZ = vec2f(3.6, 23.2);
        var hTree = 1.85;
        var crownR = 1.05;
        if (i == 0) { baseXZ = vec2f(-8.8, 14.5); hTree = 2.65; crownR = 1.45; }
        else if (i == 1) { baseXZ = vec2f(-2.6, 19.6); hTree = 2.85; crownR = 1.65; }
        else if (i == 2) { baseXZ = vec2f(12.6, 18.8); hTree = 4.10; crownR = 2.05; }
        else if (i == 3) { baseXZ = vec2f(9.4, 21.4); hTree = 2.20; crownR = 1.25; }

        let dBase = hp.xz - baseXZ;
        let dist2 = dot(dBase, dBase);
        if (dist2 < crownR * crownR * 4.0) {
            contactAO = max(contactAO, exp(-dist2 / max(0.35, crownR * crownR * 0.85)));
        }

        if (reflRay.z > 0.05 && baseXZ.y > hp.z - 0.2 && abs(hp.x - baseXZ.x) < crownR * 3.2) {
            let rt = (baseXZ.y - hp.z) / reflRay.z;
            if (rt > 0.05 && rt < 11.0) {
                let rp = hp + reflRay * rt;
                let dx = rp.x - baseXZ.x;
                if (abs(dx) < crownR * 1.25) {
                    let dy = rp.y - (hp.y - 0.14);
                    if (dy > -0.15 && dy < hTree * 1.15) {
                        let uH = sat(dy / max(0.5, hTree));
                        let archW = crownR * (0.45 + 0.55 * sin(pow(uH, 0.72) * PI));
                        let rEll = length(vec2f(dx / max(0.25, archW), (dy - hTree * 0.48) / max(0.35, hTree * 0.56)));
                        let leafBreak = noise2(vec2f(dx * 3.5 + f32(i) * 5.0, dy * 3.5 + 0.2 * sin(t)));
                        let m = 1.0 - smoothstep(0.48, 1.12, rEll - (leafBreak - 0.5) * 0.45);
                        reflMask = max(reflMask, m * exp(-rt * 0.12));
                    }
                }
            }
        }
    }
    return vec2f(sat(contactAO), sat(reflMask));
}

fn traceFoliageClusters(eye : vec3f, ray : vec3f, tMax : f32, t : f32, sunDir : vec3f) -> FolHit {
    var outT = tMax;
    var outCol = vec3f(0.0);
    let fBoost = 0.55 + 0.80 * sat(uniforms.foliage);
    let sWarm = 0.55 + 0.65 * sat(uniforms.sunrise);
    var hit = false;

    for (var i : i32 = 0; i < 5; i = i + 1) {
        var baseXZ = vec2f(3.6, 23.2);
        var hTree = 1.85;
        var crownR = 1.05;
        if (i == 0) { baseXZ = vec2f(-8.8, 14.5); hTree = 2.65; crownR = 1.45; }
        else if (i == 1) { baseXZ = vec2f(-2.6, 19.6); hTree = 2.85; crownR = 1.65; }
        else if (i == 2) { baseXZ = vec2f(12.6, 18.8); hTree = 4.10; crownR = 2.05; }
        else if (i == 3) { baseXZ = vec2f(9.4, 21.4); hTree = 2.20; crownR = 1.25; }

        if (ray.z <= 0.05) { continue; }
        let tz = (baseXZ.y - eye.z) / ray.z;
        if (tz <= 4.0 || tz >= outT) { continue; }
        let baseY = evalTerrace(baseXZ).x - 0.14;
        let hp = eye + ray * tz;
        let dx = hp.x - baseXZ.x;
        let dy = hp.y - baseY;
        if (abs(dx) > crownR * 1.50 || dy < -0.15 || dy > hTree * 1.25) { continue; }

        let uH = sat(dy / max(0.5, hTree));
        let sway = 0.055 * sin(t + f32(i) * 1.9) * uH * uH;
        let sx = dx - sway;

        let asym = 0.20 * sin(uH * 5.2 + f32(i) * 2.1);
        let archW = crownR * (0.34 + 0.66 * sin(pow(uH, 0.66) * PI)) * (0.85 + 0.30 * sin(uH * 9.0 + f32(i) * 1.7));
        let normX = (sx - asym * crownR) / max(0.24, archW);
        let normY = (dy - hTree * 0.50) / max(0.35, hTree * 0.54);
        let rEll = length(vec2f(normX, normY));

        let sideSign = select(-1.0, 1.0, sx >= 0.0);
        let leafUV = vec2f(sx * 3.8 - dy * 1.35 * sideSign + f32(i) * 7.1, dy * 3.2 + sx * 1.45 * sideSign);
        let fBig = fbm4(leafUV * 0.78);
        let fFine = noise2(leafUV * 4.2 + vec2f(fBig * 1.5, -fBig * 1.2));
        let trunk = (1.0 - smoothstep(0.05, 0.16, abs(sx - 0.06 * sin(dy * 2.0 + f32(i))))) * (1.0 - smoothstep(0.22, 0.42, uH));
        let stemFan = smoothstep(0.60, 0.90, sin((sx / (0.24 + 0.55 * uH)) * 12.0 + f32(i) * 3.0)) * (1.0 - smoothstep(0.18, 0.58, uH)) * (1.0 - smoothstep(0.20, 0.58, abs(normX)));

        let canopyField = (1.06 - rEll) + (fBig - 0.48) * 0.72 + (fFine - 0.50) * 0.38;
        if (canopyField > 0.20 || stemFan > 0.55 || trunk > 0.5) {
            let sunFace = sat(-sx / max(0.4, crownR) * 0.55 + uH * 0.65 + (fFine - 0.45) * 0.45);
            let shadowCore = smoothstep(0.20, 0.72, canopyField);
            let deepShade = vec3f(0.012, 0.026, 0.012) * fBoost;
            let midFoliage = vec3f(0.042, 0.078, 0.026) * fBoost;
            let sunRimCol = vec3f(0.15, 0.17, 0.06) * fBoost * sWarm;
            var col = mix(deepShade, midFoliage, sat(0.25 + 0.65 * fFine * (1.0 - 0.45 * shadowCore)));
            col = mix(col, sunRimCol, sat(pow(sunFace, 1.8) * 0.62));
            col = mix(col, vec3f(0.028, 0.020, 0.012), trunk * (1.0 - smoothstep(0.20, 0.45, canopyField)));
            col += vec3f(0.36, 0.22, 0.09) * pow(sat(1.0 - shadowCore), 1.6) * pow(sat(dot(ray, sunDir)), 2.2) * sWarm * 0.32;
            outT = tz;
            outCol = col;
            hit = true;
        }
    }
    return FolHit(hit, outT, outCol);
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;

    let gSweep = (sat(uniforms.glide) - 0.5) * 4.2;
    let altShift = (sat(uniforms.altitude) - 0.5) * 2.2;
    let eye = vec3f(
        gSweep + 0.24 * sin(t),
        10.2 + altShift + 0.10 * cos(t),
        -2.2
    );
    let lookAt = vec3f(
        -0.5 + gSweep * 0.35,
        4.4 + altShift * 0.32,
        26.0
    );
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.96 + right * uv.x + up * uv.y);

    let sunElev = 0.165 + 0.055 * (sat(uniforms.sunrise) - 0.5);
    let sunDir = normalize(vec3f(-0.20, sunElev, 0.962));
    let sWarm = 0.55 + 0.65 * sat(uniforms.sunrise);
    let mAmt = sat(uniforms.mist);
    let fBoost = 0.55 + 0.80 * sat(uniforms.foliage);
    let shBoost = 0.35 + 1.05 * sat(uniforms.shimmer);

    var col = evalDawnSky(ray, sunDir, t, true);
    var bestT = 95.0;

    var tm = 4.2;
    var lastT = tm;
    var hitTer = false;
    var hitInfo = vec4f(0.0);
    for (var i : i32 = 0; i < 60; i = i + 1) {
        if (tm > 46.0) { break; }
        let p = eye + ray * tm;
        if (p.z > 35.5 || p.y < 0.08 || (p.y > 12.5 && ray.y > 0.02)) { break; }
        let ter = evalTerrace(p.xz);
        let hDiff = p.y - ter.x;
        if (hDiff <= 0.0) {
            var lo = lastT;
            var hi = tm;
            hitInfo = ter;
            for (var b : i32 = 0; b < 4; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                let tmInfo = evalTerrace(pm.xz);
                if (pm.y - tmInfo.x <= 0.0) { hi = mid; hitInfo = tmInfo; } else { lo = mid; }
            }
            bestT = hi;
            hitTer = true;
            break;
        }
        lastT = tm;
        tm += clamp(hDiff * 0.45, 0.08, 1.35);
    }

    if (hitTer) {
        let hp = eye + ray * bestT;
        let isWater = hitInfo.y;
        let wallSlope = hitInfo.z;

        if (isWater > 0.5) {
            let ripAmp = (0.003 + 0.016 * sat(uniforms.ripples)) * exp(-bestT * 0.025);
            let adv = vec2f(0.18 * cos(t), 0.22 * sin(t));
            let r1 = noise2(hp.xz * 2.2 + adv);
            let r2 = noise2(hp.xz * 6.0 - adv * 1.4);
            let wn = normalize(vec3f((r1 - 0.5) * ripAmp, 1.0, (r2 - 0.5) * ripAmp));

            var reflRay = reflect(ray, wn);
            reflRay.y = max(0.012, reflRay.y);
            reflRay = normalize(reflRay);

            var skyRefl = evalDawnSky(reflRay, sunDir, t, true);
            let folRefl = evalFoliageWaterContact(hp, reflRay, t);
            skyRefl = mix(skyRefl, vec3f(0.020, 0.042, 0.020) * fBoost, folRefl.y * 0.82);

            let shoreFrac = fract(evalHillRaw(hp.xz) / STEP_H);
            let shoreDark = smoothstep(0.185, 0.32, shoreFrac) * (1.0 - smoothstep(0.86, 1.0, shoreFrac));
            let riceTuft = smoothstep(0.62, 0.88, noise2(hp.xz * 14.5)) * (1.0 - smoothstep(0.22, 0.56, shoreFrac)) * (1.0 - smoothstep(9.0, 26.0, bestT));
            var mudWater = mix(vec3f(0.028, 0.036, 0.034), vec3f(0.068, 0.078, 0.072), noise2(hp.xz * 3.2));
            mudWater = mix(mudWater, vec3f(0.042, 0.078, 0.024) * fBoost, riceTuft * 0.72);
            mudWater *= (1.0 - 0.52 * folRefl.x);

            let fres = mix(0.28, 0.94, pow(1.0 - sat(dot(wn, -ray)), 2.3)) * (0.60 + 0.40 * shoreDark) * (1.0 - 0.48 * riceTuft) * (1.0 - 0.62 * folRefl.x);
            col = mix(mudWater, skyRefl * (0.90 + 0.16 * shBoost), fres);

            let spec = pow(sat(dot(reflRay, sunDir)), 48.0) * 0.78 + pow(sat(dot(reflRay, sunDir)), 175.0) * 1.75;
            col += vec3f(1.30, 0.80, 0.36) * spec * sWarm * shBoost * shoreDark * (1.0 - folRefl.y) * (1.0 - 0.7 * folRefl.x);
        } else {
            let eps = 0.06;
            let hL = evalTerrace(hp.xz - vec2f(eps, 0.0)).x;
            let hR = evalTerrace(hp.xz + vec2f(eps, 0.0)).x;
            let hD = evalTerrace(hp.xz - vec2f(0.0, eps)).x;
            let hU = evalTerrace(hp.xz + vec2f(0.0, eps)).x;
            var n = normalize(vec3f(hL - hR, 2.0 * eps, hD - hU));

            let gTex = fbm4(hp.xz * 3.4);
            let tuft = noise2(hp.xz * 18.0);
            let clod = noise2(hp.xz * 9.5 + vec2f(gTex * 1.8, -gTex * 1.4));
            n = normalize(n + vec3f((tuft - 0.5) * 0.34, 0.0, (clod - 0.5) * 0.34));

            let wetMud = mix(vec3f(0.078, 0.060, 0.040), vec3f(0.145, 0.112, 0.074), clod * 0.65 + gTex * 0.35);
            let mossGrass = mix(vec3f(0.048, 0.095, 0.024), vec3f(0.165, 0.215, 0.055), sat(gTex * 0.55 + tuft * 0.55)) * fBoost;
            let dryBlade = vec3f(0.22, 0.18, 0.075) * smoothstep(0.68, 0.90, tuft) * (1.0 - wallSlope * 0.6);
            let earthMix = sat(wallSlope * 0.58 + (1.0 - n.y) * 0.45 + (clod - 0.5) * 0.35);
            var albedo = mix(mossGrass + dryBlade * 0.45, wetMud, earthMix);

            let folAO = evalFoliageWaterContact(hp, vec3f(0.0, 1.0, 0.0), t);
            albedo *= (1.0 - 0.48 * folAO.x);

            let ndlSun = sat(dot(n, sunDir));
            let skyDiff = 0.38 + 0.62 * sat(n.y * 0.5 + 0.5);
            let amb = mix(vec3f(0.18, 0.21, 0.28), vec3f(0.42, 0.32, 0.26), 0.48) * skyDiff;
            let sunLit = vec3f(1.38, 0.88, 0.46) * (ndlSun * 0.95 + 0.22 * sat(n.y)) * sWarm;
            let rim = pow(1.0 - sat(dot(n, -ray)), 2.8) * smoothstep(-0.1, 0.8, dot(ray, sunDir) + 0.35);
            col = albedo * (amb + sunLit) + vec3f(0.56, 0.38, 0.18) * rim * sWarm * 0.28;
        }
    }

    let pavXZ = vec2f(6.0, 22.0);
    let pavBaseY = evalTerrace(pavXZ).x - 0.06;
    let pavC = vec3f(pavXZ.x, pavBaseY, pavXZ.y);
    let ocP = eye - (pavC + vec3f(0.0, 1.10, 0.0));
    let bP = dot(ocP, ray);
    let cP = dot(ocP, ocP) - 2.35 * 2.35;
    let dP = bP * bP - cP;
    if (dP > 0.0) {
        let sqD = sqrt(dP);
        let t0 = max(1.0, -bP - sqD);
        let t1 = min(bestT, -bP + sqD);
        if (t0 < t1) {
            var tp = t0;
            for (var i : i32 = 0; i < 24; i = i + 1) {
                if (tp >= t1) { break; }
                let p = eye + ray * tp;
                let pavR = mapPavilion(p, pavC);
                if (pavR.x < 0.012) {
                    let e = 0.01;
                    let dx = mapPavilion(p + vec3f(e, 0.0, 0.0), pavC).x - pavR.x;
                    let dy = mapPavilion(p + vec3f(0.0, e, 0.0), pavC).x - pavR.x;
                    let dz = mapPavilion(p + vec3f(0.0, 0.0, e), pavC).x - pavR.x;
                    let n = normalize(vec3f(dx, dy, dz) + vec3f(1e-6));
                    let matCol = select(vec3f(0.078, 0.052, 0.032), vec3f(0.044, 0.046, 0.056), pavR.y > 1.5);
                    let ndl = sat(dot(n, sunDir));
                    let fres = pow(1.0 - sat(dot(n, -ray)), 3.0);
                    col = matCol * (vec3f(0.20, 0.20, 0.26) + vec3f(1.15, 0.74, 0.38) * ndl * sWarm)
                        + vec3f(0.68, 0.44, 0.22) * fres * sWarm * 0.26;
                    bestT = tp;
                    break;
                }
                tp += max(0.02, pavR.x * 0.85);
            }
        }
    }

    let folHit = traceFoliageClusters(eye, ray, bestT, t, sunDir);
    if (folHit.hit) {
        bestT = folHit.t;
        col = folHit.col;
    }

    if (mAmt > 0.01) {
        let distFog = (1.0 - exp(-max(0.0, min(bestT, 44.0) - 24.0) * (0.008 + 0.012 * mAmt))) * step(bestT, 55.0);
        let hazeCol = mix(vec3f(0.36, 0.32, 0.42), vec3f(0.76, 0.50, 0.36) * sWarm, pow(sat(dot(ray, sunDir)), 1.8) * 0.62);
        col = mix(col, hazeCol, distFog * 0.36);

        if (ray.z > 0.15) {
            let mz = 28.5;
            let mt = (mz - eye.z) / ray.z;
            if (mt > 8.0 && mt < bestT) {
                let mp = eye + ray * mt;
                let wisp = fbm4(vec2f(mp.x * 0.22 + 0.24 * sin(t), mp.y * 0.72 - 0.12 * cos(t)));
                let vEnv = exp(-sq((mp.y - 3.0) * 1.15)) * smoothstep(0.46, 0.84, wisp);
                let gorgeMask = exp(-sq((mp.x + 2.4) * 0.16));
                let mistAlpha = sat(vEnv * gorgeMask * mAmt * 0.42);
                let mistCol = mix(vec3f(0.58, 0.54, 0.64), vec3f(0.92, 0.68, 0.50) * sWarm, pow(sat(dot(ray, sunDir)), 1.6) * 0.60);
                col = mix(col, mistCol, mistAlpha);
            }
        }
    }

    if (shBoost > 0.36) {
        let mUV = uv * 24.0 + vec2f(0.18 * sin(t), 0.14 * cos(t));
        let mC = floor(mUV);
        let mF = fract(mUV) - vec2f(0.5);
        let mH = hash21(mC + vec2f(19.0, 41.0));
        if (mH > 0.91) {
            let j = (vec2f(hash21(mC + vec2f(3.1)), hash21(mC + vec2f(8.9))) - vec2f(0.5)) * 0.65;
            let mote = exp(-dot(mF - j, mF - j) * 680.0) * (0.5 + 0.5 * sin(2.0 * t + mH * 30.0));
            col += vec3f(1.25, 0.88, 0.48) * mote * sat(uniforms.shimmer) * 0.32;
        }
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    slot0 : vec4f,
    slot1 : vec4f,
    slot2 : vec4f,
};

@group(0) @binding(0) var<uniform> u : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 36.0;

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

fn sdBox(p : vec3f, b : vec3f) -> f32 {
    let q = abs(p) - b;
    return length(max(q, vec3f(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

fn smin(a : f32, b : f32, k : f32) -> f32 {
    let h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

fn channelCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.65 * sin(a) - 0.25 * cos(2.0 * a + 0.5);
}

fn mapBasalt(p : vec3f, zScroll : f32) -> f32 {
    let pzLin = p.z + zScroll;
    let a = pzLin * (TAU / PERIOD_Z);
    let cx = channelCenterX(pzLin);
    let dx = p.x - cx;
    let ax = abs(dx);
    let bSharp = 0.55 + 0.65 * sat(u.slot2.x);

    let sideSign = select(1.0, -1.0, dx < 0.0);
    let sidePhase = select(2.35, 0.45, dx < 0.0);
    let cliffW = 7.45 + 1.95 * sin(a + sidePhase) + 1.20 * cos(2.0 * a - sidePhase * 1.35);
    let ledgeStep = (1.0 - smoothstep(-1.6, 0.75, p.y)) * (1.45 + 0.45 * sin(a * 2.0 + sideSign * 1.4));
    let crag = (noise2Z(vec2f(p.y * 0.62 + p.x * 0.44 + sideSign * 3.1, pzLin * 0.50), 18.0) * 0.68
              + noise2Z(vec2f(p.y * 1.40 + p.x * 0.95, pzLin * 1.25), 45.0) * 0.32 - 0.5) * 1.15;
    let microStep = (noise2Z(vec2f(p.x * 1.65 + p.y * 0.40, pzLin * 1.50), 54.0) - 0.5) * 0.34 * bSharp;
    let cliffTop = 6.6 + 2.4 * sin(a + sidePhase * 0.9 + dx * 0.14) + 1.3 * cos(2.0 * a - dx * 0.22);
    let dCliffSide = (cliffW - ledgeStep - crag - microStep) - ax;
    let dCliff = max(dCliffSide, p.y - cliffTop);

    let bayStep = 18.0;
    let pzBay = pzLin - 9.0;
    let bIdx = floor(pzBay / bayStep);
    let bMod = wrapMod(bIdx, 2.0);
    let bz = wrapMod(pzBay, bayStep) - 0.5 * bayStep;
    let archSide = select(1.0, -1.0, bMod < 0.5);

    var dStacks = 20.0;
    if (abs(bz) < 4.8 && p.y < 8.5) {
        let sxBase = dx - archSide * (4.95 + 0.45 * bMod);
        let cantX = (p.y + 1.4) * (0.14 + 0.08 * bMod) * archSide;
        let sx = sxBase - cantX;
        let spireCrown = 2.05 * exp(-sq((sx + archSide * 0.85) * 1.35)) + 1.15 * exp(-sq((sx - archSide * 0.65) * 1.55));
        let archH = 4.25 + spireCrown;
        let hFrac = sat((p.y + 1.6) / max(1.0, archH + 1.2));
        let finHalfX = mix(2.25, 0.52, pow(max(1e-4, hFrac), 1.10));
        let finHalfZ = mix(1.32, 0.36, pow(max(1e-4, hFrac), 1.05));
        var dFin = sdBox(vec3f(sx, p.y - (archH * 0.5 - 1.6), bz), vec3f(finHalfX, archH * 0.5 + 1.35, finHalfZ)) - 0.16 - crag * 0.46;
        let archShift = sx + archSide * (0.30 - 0.16 * sat((p.y + 1.4) * 0.45));
        let mouthW = 0.96 + 0.24 * (1.0 - smoothstep(-1.4, 0.8, p.y));
        let holeUV = vec2f(archShift / mouthW, (p.y + 0.38) / 1.58);
        let holeRough = (noise2Z(vec2f(sx * 2.8 + p.y * 2.2, pzLin * 2.0), 72.0) - 0.5) * 0.36;
        let dHole = (length(holeUV) - 1.0) * 0.98 + holeRough;
        dFin = max(dFin, -dHole);

        let ox = dx + archSide * (5.35 - 0.35 * bMod) + archSide * (p.y + 1.2) * 0.11;
        let oz = bz - 3.4;
        let pH = 4.1 + 0.85 * bMod;
        let pFrac = sat((p.y + 1.6) / max(1.0, pH + 1.0));
        let pinW = mix(1.12, 0.22, pow(max(1e-4, pFrac), 1.15));
        let pinZ = mix(1.02, 0.24, pow(max(1e-4, pFrac), 1.10));
        let dPin = sdBox(vec3f(ox, p.y - (pH * 0.5 - 1.6), oz), vec3f(pinW, pH * 0.5 + 1.2, pinZ)) - 0.16 - crag * 0.36;
        dStacks = min(dFin, dPin);
    }

    return smin(dCliff, dStacks, 0.38) * 0.78;
}

fn waveHeight(xz : vec2f, zScroll : f32, t : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let sAmp = 0.48 + 0.78 * sat(u.slot1.x);
    let kz1 = TAU / 9.0;
    let kz2 = TAU / 6.0;
    let kz3 = TAU / 3.0;

    let w1 = sin(pzLin * kz1 + xz.x * 0.36 + t * 2.0);
    let w2 = sin(pzLin * kz2 - xz.x * 0.58 + t * 3.0 + 1.1);
    let w3 = sin(pzLin * kz3 + xz.x * 0.95 - t * 4.0 + 2.4);
    let w4 = cos(pzLin * (TAU / 12.0) + xz.x * 0.22 - t + 0.7);
    let ridge1 = 1.0 - abs(w1);
    let ridge2 = 1.0 - abs(w2);
    let chop = (noise2Z(vec2f(xz.x * 1.4 + 0.3 * sin(t), pzLin * 1.5), 54.0) - 0.5) * 0.32;
    return -1.62 + sAmp * (0.28 * (ridge1 * ridge1 - 0.45) + 0.16 * (ridge2 * ridge2 - 0.42) + 0.08 * w3 + 0.12 * w4 + chop);
}

fn evalSquallSky(rd : vec3f, breakDir : vec3f, t : f32) -> vec3f {
    let sqAmt = sat(u.slot1.y);
    let hbAmt = 0.35 + 1.05 * sat(u.slot1.z);
    let up = sat(rd.y);
    let az = atan2(rd.x, max(rd.z, 0.001));

    let zenCol = vec3f(0.052, 0.068, 0.095);
    let midCol = vec3f(0.145, 0.175, 0.215);
    let horCool = vec3f(0.24, 0.27, 0.30);
    var sky = mix(horCool, midCol, smoothstep(0.0, 0.26, up));
    sky = mix(sky, zenCol, smoothstep(0.20, 0.72, up));

    let breakGlow = exp(-sq((az - 0.04) * 2.4)) * exp(-sq(max(0.0, up - 0.025) * 9.5));
    let breakCore = exp(-sq((az - 0.04) * 4.8)) * exp(-sq(max(0.0, up - 0.018) * 16.0));
    sky += vec3f(0.84, 0.62, 0.36) * breakGlow * hbAmt * 0.46;
    sky += vec3f(0.88, 0.70, 0.46) * breakCore * hbAmt * 0.24;

    if (rd.y < 0.004) {
        let seaT = 1.0 - smoothstep(-0.05, 0.004, rd.y);
        let farSea = mix(vec3f(0.07, 0.11, 0.14), vec3f(0.22, 0.24, 0.23) + vec3f(0.32, 0.25, 0.15) * breakGlow * hbAmt, exp(-seaT * 3.0));
        sky = mix(sky, farSea, seaT);
    }

    if (rd.y > 0.005) {
        let cUV = rd.xz / (rd.y + 0.13);
        let driftC = vec2f(0.16 * sin(t), 0.10 * cos(t));
        let c1 = fbm4(cUV * vec2f(0.42, 0.55) + driftC);
        let c2 = fbm4(cUV * vec2f(1.15, 1.45) - driftC * 0.7 + vec2f(c1 * 1.4, -c1 * 1.1));
        let cloudDens = smoothstep(0.26 - 0.12 * sqAmt, 0.74, c1 * 0.58 + c2 * 0.42);
        let gap = breakGlow * 0.58;
        let deckMask = sat(cloudDens - gap) * smoothstep(0.008, 0.09, up);
        let cloudBase = mix(vec3f(0.042, 0.054, 0.075), vec3f(0.18, 0.21, 0.25), smoothstep(0.30, 0.78, c2));
        let underLit = vec3f(0.76, 0.56, 0.34) * breakGlow * hbAmt * (1.0 - smoothstep(0.35, 0.78, c1));
        sky = mix(sky, cloudBase + underLit * 0.65, deckMask * 0.92);

        if (sqAmt > 0.02) {
            let rainX = az * 14.0 + up * 4.5 + 0.18 * sin(t);
            let streaks = fbm4(vec2f(rainX * 1.6, up * 2.2 - 0.15 * cos(t)));
            let rainBand = exp(-sq((az + 0.10) * 3.2)) * smoothstep(0.0, 0.03, up) * (1.0 - smoothstep(0.12, 0.26, up));
            let virga = smoothstep(0.36, 0.76, streaks) * rainBand * sqAmt;
            let virgaCol = mix(vec3f(0.11, 0.14, 0.18), vec3f(0.32, 0.30, 0.27), breakGlow * 0.45);
            sky = mix(sky, virgaCol, virga * 0.58);
        }
    }

    return sky;
}

fn traceOcean(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32, t : f32) -> f32 {
    if (ray.y > 0.06) { return maxDist; }
    var tm = 0.45;
    var lastT = tm;
    for (var i : i32 = 0; i < 44; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        let h = waveHeight(p.xz, zScroll, t);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 4; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= waveHeight(pm.xz, zScroll, t)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.08, (p.y - h) * 0.58 + 0.045 * tm);
    }
    return maxDist;
}

fn shadeBasalt(p : vec3f, nIn : vec3f, ray : vec3f, zScroll : f32, breakDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let bSharp = 0.55 + 0.65 * sat(u.slot2.x);
    let hbAmt = 0.35 + 1.05 * sat(u.slot1.z);
    let spAmt = sat(u.slot1.w);

    var bw = pow(abs(nIn), vec3f(4.0));
    bw /= max(1e-4, bw.x + bw.y + bw.z);
    let gSide = fbm3Z(vec2f(p.y * 1.8, pzLin * 1.5), 54.0);
    let gFront = fbm4(vec2f(p.x * 1.8, p.y * 1.8));
    let gTop = fbm3Z(vec2f(p.x * 1.5, pzLin * 1.5), 54.0);
    let grain = gSide * bw.x + gTop * bw.y + gFront * bw.z;
    let fine = noise2Z(vec2f((p.x + p.y) * 5.0, pzLin * 4.0), 144.0);
    let faceZ = smoothstep(0.45, 0.68, abs(nIn.z));
    let uZ = pzLin * (48.0 / PERIOD_Z);
    let uX = p.x * 1.45;
    let fZ = fract(uZ);
    let fX = fract(uX);
    let mZ = wrapMod(floor(uZ), 48.0);
    let mX = floor(uX);
    let hZ = hash21(vec2f(mZ * 7.3, floor(p.y * 0.45) * 11.1 + 3.7));
    let hX = hash21(vec2f(mX * 7.3 + 5.1, floor(p.y * 0.45) * 11.1 + 3.7));
    let colH = mix(hZ, hX, faceZ);
    let colH2 = mix(hash21(vec2f(mZ * 13.1, 19.7)), hash21(vec2f(mX * 13.1 + 3.1, 19.7)), faceZ);
    let microFacet = noise2Z(vec2f(p.x * 7.5 + p.y * 6.5, pzLin * 7.0), 252.0);
    let vJointZ = 1.0 - smoothstep(0.015, 0.075, min(fZ, 1.0 - fZ));
    let vJointX = 1.0 - smoothstep(0.015, 0.075, min(fX, 1.0 - fX));
    let vJoint = mix(vJointZ, vJointX, faceZ) * smoothstep(0.22, 0.82, microFacet);
    let facetSign = mix(select(1.0, -1.0, fZ < 0.5), select(1.0, -1.0, fX < 0.5), faceZ);
    let colStepFreq = 0.42 + 0.35 * colH;
    let hStepFrac = fract(p.y * colStepFreq + colH2 * 4.7);
    let hCrack = (1.0 - smoothstep(0.010, 0.048, min(hStepFrac, 1.0 - hStepFrac))) * smoothstep(0.38, 0.85, colH);
    let colTone = mix(0.82, 1.20, colH * 0.55 + microFacet * 0.45);
    let localRough = sat(0.34 + 0.44 * grain + 0.28 * fine + 0.22 * microFacet - 0.14 * vJoint);

    let n = normalize(nIn + vec3f(
        (grain - 0.5) * 0.46 + (microFacet - 0.5) * 0.38 + facetSign * 0.16 * bSharp,
        (fine - 0.5) * 0.32 + (microFacet - 0.5) * 0.22 - hCrack * 0.20,
        (grain - 0.5) * 0.42 + (colH2 - 0.5) * 0.28 * bSharp
    ));

    let wetBand = 1.0 - smoothstep(-1.4, 1.15, p.y);
    let dryRock = mix(vec3f(0.052, 0.060, 0.072), vec3f(0.18, 0.188, 0.192), sat(grain * 0.48 + fine * 0.32 + microFacet * 0.20)) * colTone;
    let wetRock = mix(vec3f(0.024, 0.032, 0.042), vec3f(0.084, 0.098, 0.110), sat(grain * 0.45 + fine * 0.35 + microFacet * 0.20)) * colTone;
    var albedo = mix(dryRock, wetRock, wetBand);
    albedo *= (1.0 - sat(vJoint * 0.34 + hCrack * 0.22) * bSharp);

    let cliffMoss = smoothstep(0.45, 0.80, n.y) * smoothstep(2.0, 4.8, p.y) * smoothstep(0.36, 0.74, grain);
    albedo = mix(albedo, vec3f(0.068, 0.092, 0.042), cliffMoss * 0.78);

    let tideFoam = (1.0 - smoothstep(-1.75, -1.15, p.y)) * smoothstep(0.48, 0.82, fine * 0.65 + grain * 0.35) * (0.40 + 0.65 * spAmt);
    albedo = mix(albedo, vec3f(0.54, 0.60, 0.64), tideFoam * 0.52);

    let ndl = sat(dot(n, breakDir));
    let skyDiff = 0.38 + 0.62 * sat(n.y * 0.5 + 0.5);
    let seaBounce = sat(-n.y * 0.5 + 0.5) * (1.0 - smoothstep(-1.5, 4.5, p.y));
    let hVec = normalize(breakDir - ray);
    let specExp = mix(18.0, 58.0, wetBand * (1.0 - localRough * 0.55));
    let wetSpec = pow(max(1e-4, sat(dot(n, hVec))), specExp) * mix(0.03, 0.24, wetBand) * (1.0 - localRough * 0.45) * bSharp;
    let fres = pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.8) * mix(0.05, 0.18, wetBand) * (1.0 - localRough * 0.4);

    let skyAmb = vec3f(0.28, 0.35, 0.44) * skyDiff + vec3f(0.06, 0.16, 0.17) * seaBounce * 0.55;
    let warmBreak = vec3f(0.95, 0.72, 0.44) * ndl * hbAmt * 0.76;
    var col = albedo * (skyAmb + warmBreak);
    col += vec3f(0.62, 0.60, 0.56) * wetSpec * hbAmt;
    col += vec3f(0.26, 0.34, 0.42) * fres;
    return col;
}

fn shadeOcean(p : vec3f, ray : vec3f, zScroll : f32, t : f32, breakDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let hbAmt = 0.35 + 1.05 * sat(u.slot1.z);
    let spAmt = sat(u.slot1.w);

    let e = 0.07;
    let hC = waveHeight(p.xz, zScroll, t);
    let hL = waveHeight(p.xz - vec2f(e, 0.0), zScroll, t);
    let hR = waveHeight(p.xz + vec2f(e, 0.0), zScroll, t);
    let hD = waveHeight(p.xz - vec2f(0.0, e), zScroll, t);
    let hU = waveHeight(p.xz + vec2f(0.0, e), zScroll, t);
    var n = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    let ripA = noise2Z(vec2f(p.x * 5.2 + 0.25 * sin(t), pzLin * 6.0), 216.0) - 0.5;
    let ripB = noise2Z(vec2f(p.x * 11.5 - 0.20 * cos(t), pzLin * 12.0), 432.0) - 0.5;
    n = normalize(n + vec3f(ripA * 0.16 + ripB * 0.08, 0.0, ripA * 0.14 - ripB * 0.09));

    let crestH = sat((hC + 1.68) * 1.75);
    let deepWater = vec3f(0.012, 0.036, 0.052);
    let emeraldSSS = vec3f(0.042, 0.195, 0.178);
    let sss = pow(max(1e-4, crestH), 1.5) * (0.45 + 0.55 * pow(max(1e-4, sat(dot(ray, breakDir))), 1.6));
    let waterBody = mix(deepWater, emeraldSSS, sat(sss * 0.85 + crestH * 0.22));

    var reflDir = reflect(ray, n);
    reflDir.y = max(0.015, reflDir.y);
    let reflSky = evalSquallSky(normalize(reflDir), breakDir, t);
    let fres = mix(0.06, 0.88, pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.4));
    var col = mix(waterBody, reflSky * 0.86, fres);

    let hVec = normalize(breakDir - ray);
    let glint = pow(max(1e-4, sat(dot(n, hVec))), 48.0) * hbAmt * 0.88;
    col += vec3f(1.10, 0.88, 0.56) * glint;

    let rockDist = mapBasalt(p, zScroll);
    let rockFoam = 1.0 - smoothstep(0.04, 1.95, rockDist);
    let laceA = fbm3Z(vec2f(p.x * 2.4 + 0.22 * sin(t), pzLin * 2.5), 90.0);
    let laceB = noise2Z(vec2f(p.x * 7.2 + laceA * 2.8, pzLin * 7.5 - laceA * 2.4), 270.0);
    let cavities = smoothstep(0.30, 0.76, noise2Z(vec2f(p.x * 13.5 - laceB * 2.0, pzLin * 13.0), 468.0));
    let foamWeb = smoothstep(0.38, 0.76, laceA * 0.44 + laceB * 0.56) * (0.28 + 0.72 * cavities);
    let shoreEdge = smoothstep(0.84, 0.99, rockFoam) * (0.35 + 0.65 * cavities);
    let shoreFoam = sat(rockFoam * foamWeb * 1.15 + shoreEdge * 0.68);
    let crestFoam = smoothstep(0.62, 0.94, crestH + (laceB - 0.5) * 0.34) * (0.45 + 0.58 * spAmt) * (0.40 + 0.60 * cavities);
    let driftRibbons = smoothstep(0.68, 0.88, laceA * 0.42 + laceB * 0.58) * 0.30 * (0.45 + 0.68 * spAmt) * cavities;
    let foamMask = sat(max(shoreFoam, max(crestFoam, driftRibbons)));

    let foamCol = mix(vec3f(0.44, 0.54, 0.58), vec3f(0.84, 0.86, 0.85) + vec3f(0.16, 0.11, 0.05) * hbAmt, sat(crestH * 0.55 + 0.45));
    col = mix(col, foamCol, foamMask * 0.88);
    return col;
}

fn applySquallAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32, breakDir : vec3f) -> vec3f {
    let sqAmt = sat(u.slot1.y);
    let spAmt = sat(u.slot1.w);
    let skyCol = evalSquallSky(ray, breakDir, t);
    var outCol = col;

    if (depth < 84.0) {
        let fog = 1.0 - exp(-max(0.0, depth - 8.5) * (0.014 + 0.016 * sqAmt));
        let farFade = smoothstep(56.0, 82.0, depth);
        let slateMist = mix(vec3f(0.095, 0.125, 0.165), vec3f(0.22, 0.26, 0.31), sat(ray.y * 1.8 + 0.32));
        outCol = mix(col, slateMist, sat(fog * 0.64));
        outCol = mix(outCol, skyCol, farFade);
    }

    if (spAmt > 0.02 && ray.z > 0.12) {
        let bayStep = 18.0;
        let baseIdx = floor((eye.z + zScroll - 9.0) / bayStep);
        var sprayAcc = vec3f(0.0);
        for (var b : i32 = 0; b < 4; b = b + 1) {
            let bIdx = baseIdx + f32(b);
            let archZ = bIdx * bayStep + 9.0 - zScroll;
            let st = (archZ - eye.z) / ray.z;
            if (st <= 2.0 || st >= depth || st > 44.0) { continue; }
            let sp = eye + ray * st;
            if (sp.y < -2.2 || sp.y > 2.8) { continue; }
            let cx = channelCenterX(archZ + zScroll);
            let sideDist = min(abs(sp.x - (cx - 4.2)), abs(sp.x - (cx + 4.2)));
            let plumeEnv = exp(-sq(sideDist * 0.62)) * exp(-sq((sp.y + 0.85) * 0.88));
            let puff = fbm4(vec2f(sp.x * 1.1 + 0.25 * sin(t), sp.y * 1.3 - 0.35 * cos(t)));
            let feather = smoothstep(0.0, 1.4, depth - st) * smoothstep(2.0, 6.0, st) * (1.0 - smoothstep(28.0, 42.0, st));
            let dens = plumeEnv * smoothstep(0.32, 0.78, puff) * feather * spAmt;
            sprayAcc += vec3f(0.56, 0.62, 0.66) * dens * 0.40;
        }
        outCol += sprayAcc;
    }

    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(u.slot0.xy, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = u.slot0.z * TAU;
    let zScroll = fract(u.slot0.w) * PERIOD_Z;

    let swayX = (sat(u.slot2.y) - 0.5) * 1.45 + 0.16 * sin(t);
    let bobY = 0.10 * sin(2.0 * t);
    let eye = vec3f(channelCenterX(zScroll) + swayX, 1.85 + bobY, 0.0);
    let lookAt = vec3f(channelCenterX(zScroll + 16.0) + swayX * 0.22, 0.85, 16.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.78 + right * uv.x + up * uv.y);

    let breakDir = normalize(vec3f(0.06, 0.16, 0.985));

    var bestT = 85.0;
    var col = evalSquallSky(ray, breakDir, t);

    let seaT = traceOcean(eye, ray, 84.0, zScroll, t);
    if (seaT < 83.5) {
        bestT = seaT;
        col = shadeOcean(eye + ray * seaT, ray, zScroll, t, breakDir);
    }

    var tm = 0.55;
    var prevT = tm;
    let rockMax = min(bestT, 72.0);
    for (var i : i32 = 0; i < 64; i = i + 1) {
        if (tm >= rockMax) { break; }
        let p = eye + ray * tm;
        if (p.y > 12.0 && ray.y > 0.0) { break; }
        let d = mapBasalt(p, zScroll);
        let eps = 0.012 + 0.0006 * tm;
        if (d < eps) {
            var lo = prevT;
            var hi = tm;
            for (var b : i32 = 0; b < 4; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                if (mapBasalt(eye + ray * mid, zScroll) < 0.012 + 0.0006 * mid) { hi = mid; } else { lo = mid; }
            }
            let hp = eye + ray * hi;
            let e = 0.022;
            let d0 = mapBasalt(hp, zScroll);
            let n = normalize(vec3f(
                mapBasalt(hp + vec3f(e, 0.0, 0.0), zScroll) - d0,
                mapBasalt(hp + vec3f(0.0, e, 0.0), zScroll) - d0,
                mapBasalt(hp + vec3f(0.0, 0.0, e), zScroll) - d0
            ) + vec3f(1e-6));
            bestT = hi;
            col = shadeBasalt(hp, n, ray, zScroll, breakDir);
            break;
        }
        prevT = tm;
        tm += max(0.036 + 0.010 * tm, d * 0.78);
    }

    col = applySquallAtmosphere(eye, ray, col, bestT, zScroll, t, breakDir);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

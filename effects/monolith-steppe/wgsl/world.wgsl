// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunlight: f32,
    clouds: f32,
    wind: f32,
    lichen: f32,
    haze: f32,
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

fn fbm3Z(pIn : vec2f, repY : f32) -> f32 {
    var v = 0.0;
    var a = 0.52;
    var q = pIn;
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

fn steppeHeight(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let a = pzLin * (TAU / PERIOD_Z);
    let ridgeX = 2.0 + 0.55 * sin(a);
    let ridge = 1.05 * exp(-sq((xz.x - ridgeX) * 0.14));
    let roll = 0.22 * sin(a + xz.x * 0.12) + 0.12 * cos(2.0 * a - xz.x * 0.20);
    return ridge + roll;
}

fn evalSteppeSky(rd : vec3f, sunDir : vec3f, t : f32) -> vec3f {
    let sBoost = 0.55 + 0.60 * sat(uniforms.sunlight);
    let cAmt = sat(uniforms.clouds);
    let up = sat(rd.y);
    let sunDot = sat(dot(rd, sunDir));

    let zenCol = vec3f(0.028, 0.072, 0.185);
    let midCol = mix(vec3f(0.11, 0.18, 0.30), vec3f(0.42, 0.28, 0.15) * sBoost, pow(sunDot, 2.0));
    let horCol = mix(vec3f(0.24, 0.25, 0.28), vec3f(0.60, 0.37, 0.16) * sBoost, pow(sunDot, 1.55));
    var sky = mix(horCol, midCol, smoothstep(0.01, 0.22, up));
    sky = mix(sky, zenCol, smoothstep(0.18, 0.65, up));

    sky += vec3f(0.46, 0.25, 0.08) * pow(sunDot, 16.0) * 0.24 * sBoost;
    sky += vec3f(0.95, 0.58, 0.22) * pow(sunDot, 110.0) * 0.45 * sBoost;
    let sunDisc = smoothstep(0.99945, 0.99985, dot(rd, sunDir));
    sky += vec3f(2.10, 1.55, 0.80) * sunDisc * sBoost;

    if (rd.y > 0.01 && cAmt > 0.01) {
        let cUV = rd.xz / (rd.y + 0.115);
        let cDrift = vec2f(0.14 * sin(t), 0.09 * cos(t));
        let warp = fbm4(cUV * vec2f(0.32, 0.40) + cDrift * 0.5 + vec2f(3.1, -1.7));
        let c1 = fbm4(cUV * vec2f(0.54, 0.72) + cDrift + vec2f(warp * 1.5, -warp * 1.2));
        let c2 = fbm4(cUV * vec2f(1.55, 1.95) - cDrift * 0.8 + vec2f(c1 * 1.7, -c1 * 1.3));
        let c3 = noise2(cUV * 4.8 + vec2f(c2 * 2.6, c1 * 2.0));
        let cLit = fbm4(cUV * vec2f(0.54, 0.72) + cDrift + vec2f(warp * 1.5 - 0.18, -warp * 1.2 - 0.08));
        let lobeShade = sat(0.50 + (c1 - cLit) * 3.8 + (c2 - 0.5) * 0.65);
        let bankShape = c1 * 0.50 + c2 * 0.34 + c3 * 0.16;
        let sunClear = exp(-sq((rd.x - sunDir.x) * 3.5)) * (1.0 - smoothstep(0.02, 0.19, rd.y));
        let cMask = smoothstep(0.30, 0.56, bankShape - sunClear * 0.42) * smoothstep(0.01, 0.075, rd.y) * cAmt;
        let billowTop = smoothstep(0.26, 0.76, lobeShade * 0.65 + c2 * 0.25 + c3 * 0.10);
        let thinEdge = 1.0 - smoothstep(0.32, 0.62, c1);
        let edgeRim = sat(pow(sunDot, 2.2) * (0.28 + 0.95 * thinEdge) + pow(sunDot, 3.6) * billowTop * 0.72);
        let stormBelly = vec3f(0.018, 0.028, 0.058);
        let stormMid = vec3f(0.115, 0.135, 0.195);
        let stormCore = mix(stormBelly, stormMid, billowTop);
        let goldEdge = mix(vec3f(0.76, 0.38, 0.14), vec3f(1.08, 0.72, 0.34), thinEdge) * sBoost;
        let cloudCol = mix(stormCore, goldEdge, sat(edgeRim * 0.88));
        sky = mix(sky, cloudCol, cMask * 0.97);
    }

    let az = atan2(rd.x, max(rd.z, 0.001));
    let farRidge = 0.022 + 0.012 * sin(az * 4.5 + 0.8) + 0.007 * noise2(vec2f(az * 14.0, 2.3));
    if (rd.y < farRidge) {
        let hillCol = mix(vec3f(0.09, 0.11, 0.15), vec3f(0.28, 0.20, 0.13) * sBoost, pow(sunDot, 2.0) * 0.65);
        sky = mix(sky, hillCol, 1.0 - smoothstep(farRidge - 0.004, farRidge, rd.y));
    }
    return sky;
}

fn mapMonoliths(p : vec3f, zScroll : f32) -> f32 {
    let pzLin = p.z + zScroll;
    let a = pzLin * (TAU / PERIOD_Z);
    let ridgeX = 2.0 + 0.55 * sin(a);
    let gY = steppeHeight(vec2f(ridgeX, p.z), zScroll);

    let dx = p.x - ridgeX;
    if (abs(dx) > 4.2 || p.y > gY + 6.4) { return max(abs(dx) - 3.6, p.y - (gY + 5.8)); }

    let bayStep = 6.0;
    let pzBay = pzLin - 2.6;
    let bIdx = floor(pzBay / bayStep);
    let bMod = wrapMod(bIdx, 4.0);
    let bz = wrapMod(pzBay, bayStep) - 0.5 * bayStep;

    let erCoarse = fbm3Z(vec2f(p.y * 1.1 + p.x * 0.75, pzLin * 0.75), 18.0) - 0.5;
    let erChip = fbm3Z(vec2f(p.y * 2.8 - p.x * 1.9, pzLin * 2.0), 48.0) - 0.5;
    let rockCrag = 0.24 * erCoarse + 0.11 * erChip;

    if (bMod < 0.5) {
        let py = p.y - gY;
        let footFlare = 0.16 * exp(-max(0.0, py) * 1.8);
        let topRoundL = 0.14 * sq(sat((py - 2.6) / 1.4));
        let topRoundR = 0.16 * sq(sat((py - 2.7) / 1.4));
        let leanL = 0.055 * py + 0.06 * sin(py * 1.3 + 0.4);
        let leanR = -0.045 * py + 0.05 * cos(py * 1.15 - 0.6);

        let qL = vec3f(dx + 1.14 - leanL, py - 1.88, bz - 0.14);
        let qR = vec3f(dx - 1.14 - leanR, py - 1.98, bz + 0.14);
        let wL = max(0.24, 0.46 + footFlare - 0.08 * sat(py / 4.0) - topRoundL);
        let wR = max(0.28, 0.54 + footFlare - 0.09 * sat(py / 4.2) - topRoundR);
        let dLeft = (sdBox(qL, vec3f(wL, 1.88, wL * 0.90)) - 0.18 + rockCrag) * 0.85;
        let dRight = (sdBox(qR, vec3f(wR, 1.94, wR * 0.92)) - 0.20 + rockCrag) * 0.85;

        let archTilt = -dx * 0.08 - 0.04 * sq(dx * 0.5);
        let qTop = vec3f(dx - 0.02, py - 4.14 + archTilt, bz);
        let lintelPinch = 0.07 * sq(sat(abs(dx) / 1.85));
        let dLintel = (sdBox(qTop, vec3f(1.86, 0.40 - lintelPinch, 0.52)) - 0.19 + rockCrag * 0.92) * 0.85;
        return min(min(dLeft, dRight), dLintel);
    }

    let hHash = hash21(vec2f(bMod * 7.3 + 2.0, 19.1));
    let wHash = hash21(vec2f(bMod * 11.7 + 5.0, 31.4));
    let sHash = hash21(vec2f(bMod * 17.3 + 9.0, 43.7));
    let stoneH = 2.55 + 1.35 * hHash;
    let stoneX = (wHash - 0.5) * 1.45;
    let py = p.y - gY;
    let leanM = (sHash - 0.5) * 0.14 * py;
    let footFlare = 0.14 * exp(-max(0.0, py) * 1.9);
    let crownRatio = sat(py / stoneH);
    let crownTaper = 0.12 * sq(crownRatio);
    let qM = vec3f(dx - stoneX - leanM, py - stoneH * 0.48, bz);
    let radX = max(0.28, (0.38 + 0.15 * wHash) + footFlare - crownTaper);
    let radZ = max(0.26, (0.34 + 0.14 * hHash) + footFlare - crownTaper * 0.85);
    let crownErode = rockCrag * (1.0 - 0.55 * sq(crownRatio));
    return (sdBox(qM, vec3f(radX, stoneH * 0.46, radZ)) - 0.18 + crownErode) * 0.85;
}

fn evalMonolithShadow(p : vec3f, sunDir : vec3f, zScroll : f32) -> f32 {
    if (p.z < -2.0 || p.z > 32.0) { return 1.0; }
    let pzLin = p.z + zScroll;
    let ridgeX = 2.0 + 0.55 * sin(pzLin * (TAU / PERIOD_Z));
    if (p.x < ridgeX - 0.5) { return 1.0; }
    let st = (p.x - ridgeX) / max(0.20, -sunDir.x);
    if (st < 0.0 || st > 12.0) { return 1.0; }
    let sp = p + sunDir * st;
    let d = mapMonoliths(sp, zScroll);
    return smoothstep(-0.15, 0.75, d);
}

fn shadeMonolith(p : vec3f, nIn : vec3f, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let sBoost = 0.55 + 0.75 * sat(uniforms.sunlight);
    let lAmt = sat(uniforms.lichen);

    let baySeed = wrapMod(floor((pzLin - 2.6) / 6.0), 4.0);
    let uvSide = vec2f(wrapMod(pzLin, 6.0) * 1.85 + baySeed * 4.3, p.y * 1.85);
    let uvFront = vec2f(p.x * 1.85 + baySeed * 5.7, p.y * 1.85 + 2.1);
    let uvTop = vec2f(p.x * 1.85 + baySeed * 3.1, wrapMod(pzLin, 6.0) * 1.85 + 1.3);
    var bw = abs(nIn);
    bw = pow(bw, vec3f(4.0));
    bw /= max(1e-4, bw.x + bw.y + bw.z);

    let baseGrain = fbm4(uvSide * 1.2) * bw.x + fbm4(uvTop * 1.2) * bw.y + fbm4(uvFront * 1.2) * bw.z;
    let midGrain = fbm4(uvSide * 4.2 + vec2f(baseGrain * 1.4, -baseGrain)) * bw.x
                 + fbm4(uvTop * 4.2 + vec2f(baseGrain, baseGrain * 1.4)) * bw.y
                 + fbm4(uvFront * 4.2 + vec2f(baseGrain * 1.4, -baseGrain)) * bw.z;
    let microGrit = noise2(uvSide * 18.0) * bw.x + noise2(uvTop * 18.0) * bw.y + noise2(uvFront * 18.0) * bw.z;
    let fissure = pow(1.0 - abs(midGrain * 2.0 - 1.0), 4.0);

    let n = normalize(nIn + vec3f((midGrain - 0.5) * 0.42 + (microGrit - 0.5) * 0.22,
                                  (baseGrain - 0.5) * 0.34 - fissure * 0.18,
                                  (midGrain - 0.5) * 0.38 + (microGrit - 0.5) * 0.20));

    let graniteDark = vec3f(0.068, 0.064, 0.060);
    let graniteMid = vec3f(0.205, 0.192, 0.172);
    let granitePale = vec3f(0.355, 0.325, 0.278);
    var rockCol = mix(graniteDark, graniteMid, sat(baseGrain * 0.55 + midGrain * 0.45));
    rockCol = mix(rockCol, granitePale, smoothstep(0.55, 0.88, midGrain * 0.65 + microGrit * 0.35) * 0.58);
    rockCol *= (1.0 - fissure * 0.32) * (0.86 + 0.28 * microGrit);

    let lichenField = fbm4(uvFront * 2.4 + vec2f(baseGrain * 1.8, midGrain)) * bw.z
                    + fbm4(uvSide * 2.4 + vec2f(midGrain, -baseGrain * 1.6)) * (1.0 - bw.z);
    let sageMask = smoothstep(0.50, 0.64, lichenField + (microGrit - 0.5) * 0.16) * lAmt;
    let goldMask = smoothstep(0.58, 0.72, midGrain * 0.62 + lichenField * 0.38) * lAmt;
    rockCol = mix(rockCol, vec3f(0.165, 0.235, 0.135), sageMask * 0.78);
    rockCol = mix(rockCol, vec3f(0.42, 0.28, 0.092), goldMask * 0.68);

    let gY = steppeHeight(p.xz, zScroll);
    let baseAO = smoothstep(-0.05, 0.65, p.y - gY);
    rockCol *= (0.36 + 0.64 * baseAO);

    let ndl = sat(dot(n, sunDir));
    let rim = pow(1.0 - sat(dot(n, -ray)), 3.0) * smoothstep(-0.1, 0.8, dot(ray, sunDir) + 0.35);
    let skyAmb = mix(vec3f(0.055, 0.082, 0.148), vec3f(0.18, 0.19, 0.24), sat(n.y * 0.5 + 0.5));
    let sunLit = vec3f(2.45, 1.38, 0.50) * pow(ndl, 0.85) * sBoost;
    return rockCol * (skyAmb + sunLit) + vec3f(1.15, 0.68, 0.28) * rim * sBoost * 0.32;
}

fn traceSteppe(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32) -> f32 {
    if (ray.y > 0.14) { return maxDist; }
    var tm = 0.35;
    var lastT = tm;
    for (var i : i32 = 0; i < 56; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        let h = steppeHeight(p.xz, zScroll);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 3; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= steppeHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.08, (p.y - h) * 0.65 + 0.048 * tm);
    }
    return maxDist;
}

fn shadeSteppe(p : vec3f, eye : vec3f, ray : vec3f, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let sBoost = 0.55 + 0.75 * sat(uniforms.sunlight);
    let wAmp = 0.35 + 0.85 * sat(uniforms.wind);
    let dist = length(p - eye);
    let distAtten = exp(-dist * 0.048);

    let e = 0.08;
    let hL = steppeHeight(p.xz - vec2f(e, 0.0), zScroll);
    let hR = steppeHeight(p.xz + vec2f(e, 0.0), zScroll);
    let hD = steppeHeight(p.xz - vec2f(0.0, e), zScroll);
    let hU = steppeHeight(p.xz + vec2f(0.0, e), zScroll);
    let n = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    let gust = 0.5 + 0.5 * sin(p.x * 0.55 + pzLin * (TAU / 12.0) - t * 2.0 + 0.75 * sin(pzLin * (TAU / 24.0)));
    let streakA = noise2Z(vec2f(p.x * 1.8 - gust * wAmp * 0.55, pzLin * 4.0), 96.0);
    let streakB = noise2Z(vec2f(p.x * 4.5 - gust * wAmp * 0.85, pzLin * 10.0), 240.0);
    let clump = fbm3Z(vec2f(p.x * 1.2, pzLin * 1.5), 36.0);
    let detail = mix(0.5, streakA * 0.55 + streakB * 0.45, distAtten);

    let shadowTurf = vec3f(0.026, 0.036, 0.014);
    let oliveGrass = vec3f(0.105, 0.108, 0.036);
    let honeyPlume = vec3f(0.46, 0.34, 0.145) * (0.65 + 0.45 * sBoost);
    let plumeMask = smoothstep(0.28, 0.74, detail * 0.72 + clump * 0.28) * (0.45 + 0.55 * gust);

    var albedo = mix(shadowTurf, oliveGrass, sat(clump * 0.58 + detail * 0.42));
    albedo = mix(albedo, honeyPlume, plumeMask * 0.68);

    let sh = evalMonolithShadow(p, sunDir, zScroll);
    let ndl = sat(dot(n, sunDir));
    let backLit = pow(sat(dot(ray, sunDir)), 2.8) * plumeMask * sh;
    let skyAmb = vec3f(0.095, 0.125, 0.185) * (0.45 + 0.55 * sat(n.y));
    let sunLit = vec3f(1.38, 0.82, 0.34) * ndl * sh * sBoost;
    return albedo * (skyAmb + sunLit) + vec3f(0.95, 0.62, 0.26) * backLit * sBoost * 0.64;
}

fn applyForegroundPlumes(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    if (ray.y > 0.08 || ray.z < 0.15) { return col; }
    let sBoost = 0.55 + 0.60 * sat(uniforms.sunlight);
    let wAmp = 0.35 + 0.85 * sat(uniforms.wind);
    var outCol = col;

    let layerStep = 0.6666667;
    let pz0 = eye.z + zScroll;
    let k0 = floor(pz0 / layerStep);
    for (var k : i32 = 17; k >= 0; k = k - 1) {
        let bIdx = k0 + f32(k);
        let bMod = wrapMod(bIdx, 36.0);
        let zJit = (hash21(vec2f(bMod * 5.3, 19.7)) - 0.5) * 0.34;
        let lz = (bIdx + 0.5) * layerStep + zJit - zScroll;
        let lt = (lz - eye.z) / ray.z;
        if (lt <= 0.65 || lt >= depth || lt > 12.6) { continue; }
        let rangeFade = smoothstep(0.75, 1.85, lt) * (1.0 - smoothstep(8.0, 12.2, lt));
        if (rangeFade <= 0.002) { continue; }

        let lp = eye + ray * lt;
        let gY = steppeHeight(lp.xz, zScroll);
        let hAbove = lp.y - gY;
        if (hAbove < -0.04 || hAbove > 0.86) { continue; }

        let ch = 0.5 + 0.5 * sin(lp.x * 1.65 + bMod * 1.9 + 0.7 * cos(lp.x * 0.85 - bMod * 1.1));
        let gustPhase = t * 2.0 + bMod * (TAU / 18.0) + lp.x * 0.42 + ch * 1.6;
        let curvePow = 1.60 + 0.55 * ch;
        let bend = wAmp * (0.58 + 0.42 * sin(gustPhase)) * (0.78 + 0.42 * ch) * pow(sat(hAbove / 0.78), curvePow);
        let sx = lp.x - bend;
        let tuftIdx = floor(sx * 3.1 + bMod * 0.61);
        let tuftF = fract(sx * 3.1 + bMod * 0.61) - 0.5;
        let th = hash21(vec2f(tuftIdx, bMod * 7.0 + 3.0));
        if (th < 0.14) { continue; }
        let stalkH = 0.24 + 0.52 * th;
        if (hAbove > stalkH) { continue; }

        let uH = sat(hAbove / max(0.14, stalkH));
        let tuftDark = smoothstep(0.24, 0.78, noise2Z(vec2f(lp.x * 1.35, (lz + zScroll) * 1.25), 30.0));
        let archEnv = smoothstep(0.0, 0.06, uH) * (1.0 - smoothstep(0.82, 1.0, uH));
        let fanW = mix(0.18, 0.42, uH);
        let inFan = 1.0 - smoothstep(fanW * 0.42, fanW, abs(tuftF));
        let bladeA = smoothstep(0.34, 0.84, 0.5 + 0.5 * sin(sx * 76.0 - hAbove * 28.0 + th * 19.0));
        let bladeB = smoothstep(0.28, 0.80, 0.5 + 0.5 * sin(tuftF * 48.0 + uH * 14.0 - th * 11.0));
        let filaments = max(bladeA, bladeB * 0.82);
        let alpha = inFan * archEnv * filaments * rangeFade * 0.88;
        if (alpha > 0.01) {
            let sh = evalMonolithShadow(lp, sunDir, zScroll);
            let gustLit = smoothstep(0.25, 0.82, 0.5 + 0.5 * sin(gustPhase)) * (0.35 + 0.65 * tuftDark);
            let sunGlint = pow(sat(dot(ray, sunDir)), 3.2) * smoothstep(0.52, 0.96, uH) * sh * gustLit;
            let rootShadow = vec3f(0.010, 0.015, 0.006);
            let umberStalk = vec3f(0.075, 0.064, 0.022) * (0.38 + 0.62 * tuftDark) * (0.45 + 0.55 * sh);
            let midStraw = vec3f(0.185, 0.145, 0.052) * (0.35 + 0.65 * gustLit) * (0.45 + 0.55 * sh);
            let goldTip = vec3f(0.96, 0.66, 0.28) * sBoost * (0.35 + 0.65 * sh);
            var bladeCol = mix(rootShadow, umberStalk, smoothstep(0.0, 0.32, uH));
            bladeCol = mix(bladeCol, midStraw, smoothstep(0.28, 0.72, uH));
            bladeCol = mix(bladeCol, goldTip, sat(sunGlint * 1.15 + smoothstep(0.68, 0.98, uH) * 0.28 * gustLit * sh));
            outCol = mix(outCol, bladeCol, alpha);
        }
    }
    return outCol;
}

fn applySteppeHaze(baseCol : vec3f, dist : f32, ray : vec3f, skyCol : vec3f, sunDir : vec3f, hAmt : f32) -> vec3f {
    if (dist >= 159.0) { return baseCol; }
    let fog = 1.0 - exp(-max(0.0, dist - 12.0) * (0.012 + 0.022 * hAmt));
    let farDissolve = smoothstep(72.0, 152.0, dist);
    let hazeCol = mix(vec3f(0.18, 0.20, 0.26), vec3f(0.54, 0.36, 0.18) * (0.55 + 0.60 * sat(uniforms.sunlight)), pow(sat(dot(ray, sunDir)), 1.6) * 0.76);
    let blendTarget = mix(hazeCol, skyCol, sat(0.35 + 0.65 * farDissolve));
    return mix(baseCol, blendTarget, sat(max(fog * 0.68, farDissolve)));
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.35 + 0.14 * sin(t);
    let eyeZ = 0.0;
    let baseG = steppeHeight(vec2f(-1.6 + swayX, eyeZ), zScroll);
    let eye = vec3f(-1.6 + swayX, baseG + 1.30 + (sat(uniforms.altitude) - 0.5) * 0.72 + 0.03 * cos(2.0 * t), eyeZ);
    let lookAt = vec3f(0.42 + swayX * 0.25, baseG + 2.48 + (sat(uniforms.altitude) - 0.5) * 0.30, 14.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.78 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(-0.34, 0.155, 0.927));
    let hAmt = sat(uniforms.haze);

    var bestT = 160.0;
    let skyCol = evalSteppeSky(ray, sunDir, t);
    var col = skyCol;

    let gT = traceSteppe(eye, ray, bestT, zScroll);
    if (gT < bestT) {
        bestT = gT;
        col = shadeSteppe(eye + ray * gT, eye, ray, zScroll, t, sunDir);
    }
    col = applySteppeHaze(col, bestT, ray, skyCol, sunDir, hAmt);

    var tm = 0.65;
    var prevT = tm;
    let monoMax = min(bestT, 62.0);
    var fgDepth = bestT;
    for (var i : i32 = 0; i < 104; i = i + 1) {
        if (tm >= monoMax) { break; }
        let p = eye + ray * tm;
        let d = mapMonoliths(p, zScroll);
        let hitEps = 0.012 + 0.0005 * tm;
        if (d < hitEps) {
            var lo = prevT;
            var hi = tm;
            for (var b : i32 = 0; b < 5; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                if (mapMonoliths(eye + ray * mid, zScroll) < 0.012 + 0.0005 * mid) { hi = mid; } else { lo = mid; }
            }
            let hp = eye + ray * hi;
            let d0 = mapMonoliths(hp, zScroll);
            let e = 0.018;
            let n = normalize(vec3f(
                mapMonoliths(hp + vec3f(e, 0.0, 0.0), zScroll) - d0,
                mapMonoliths(hp + vec3f(0.0, e, 0.0), zScroll) - d0,
                mapMonoliths(hp + vec3f(0.0, 0.0, e), zScroll) - d0
            ) + vec3f(1e-6));
            let mFade = 1.0 - smoothstep(48.0, 60.5, hi);
            if (mFade > 0.01) {
                var mCol = shadeMonolith(hp, n, ray, zScroll, sunDir);
                mCol = applySteppeHaze(mCol, hi, ray, skyCol, sunDir, hAmt);
                col = mix(col, mCol, mFade);
                fgDepth = min(fgDepth, hi);
            }
            break;
        }
        prevT = tm;
        let stepFloor = min(0.016 + 0.0006 * tm, hitEps * 1.1);
        tm += max(stepFloor, d * 0.72);
    }

    col = applyForegroundPlumes(eye, ray, col, fgDepth, zScroll, t, sunDir);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    aurora: f32,
    lichen: f32,
    foliage: f32,
    ripples: f32,
    stars: f32,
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

fn fbm3(pIn : vec2f) -> f32 {
    var p = pIn;
    var s = 0.0;
    var a = 0.52;
    for (var i : i32 = 0; i < 3; i = i + 1) {
        s += a * noise2(p);
        let nx = 0.80 * p.x + 0.60 * p.y;
        let ny = -0.60 * p.x + 0.80 * p.y;
        p = vec2f(nx, ny) * 2.03 + vec2f(13.7, 9.3);
        a *= 0.48;
    }
    return s;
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

fn streamCenterA(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return -1.45 + 2.35 * sin(a) + 0.68 * cos(2.0 * a + 0.6);
}

fn streamCenterB(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 2.95 + 1.45 * cos(a + 0.6) - 0.42 * sin(2.0 * a - 0.3);
}

fn tundraHeight(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let cA = streamCenterA(pzLin);
    let cB = streamCenterB(pzLin);
    let edgeWarp = (noise2Z(vec2f(xz.x * 1.4, pzLin * 1.5), 36.0) - 0.5) * 0.66
                 + (noise2Z(vec2f(xz.x * 3.8 + 4.1, pzLin * 3.5), 84.0) - 0.5) * 0.28;
    let dA = abs(xz.x - cA) + edgeWarp;
    let dB = abs(xz.x - cB) + edgeWarp * 0.85;

    let wA = 0.96 + 0.34 * sin(pzLin * (TAU / PERIOD_Z) * 2.0 + 0.8);
    let wB = 0.74 + 0.28 * cos(pzLin * (TAU / PERIOD_Z) * 2.0 - 0.5);

    let chanA = 1.0 - smoothstep(wA * 0.45, wA * 1.95, dA);
    let chanB = 1.0 - smoothstep(wB * 0.42, wB * 1.88, dB);
    let channelCut = sat(chanA + chanB * 1.12);

    let hummock = noise2Z(vec2f(xz.x * 0.75, pzLin * 0.75), 18.0) * 0.68
                + noise2Z(vec2f(xz.x * 1.65 + 7.1, pzLin * 1.5), 36.0) * 0.32;
    let cushion = pow(max(1e-4, noise2Z(vec2f(xz.x * 2.5 + hummock * 1.1, pzLin * 2.5), 60.0)), 1.35);
    let rosette = noise2Z(vec2f(xz.x * 6.5, pzLin * 6.0), 144.0);
    let bankRagged = smoothstep(0.08, 0.52, 1.0 - channelCut) * (1.0 - smoothstep(0.52, 0.92, 1.0 - channelCut));
    let swell = 0.28 * sin(xz.x * 0.16 + 0.6) * smoothstep(4.0, 18.0, abs(xz.x));

    let landH = 0.04 + 0.28 * hummock + 0.22 * cushion + 0.075 * rosette * (0.45 + 0.85 * bankRagged) + max(0.0, swell);
    return mix(landH, -0.16, smoothstep(0.08, 0.92, channelCut));
}

fn evalTundraSky(rd : vec3f, t : f32, includePeaks : bool) -> vec3f {
    let aBoost = sat(uniforms.aurora);
    let stBoost = sat(uniforms.stars);
    let up = sat(rd.y);
    let az = atan2(rd.x, max(rd.z, 0.001));

    let glowAz = exp(-sq((az + 0.36) * 1.55));
    let notchAz = exp(-sq((az + 0.14) * 3.2));
    let zenCol = vec3f(0.024, 0.044, 0.092);
    let midCol = mix(vec3f(0.068, 0.088, 0.145), vec3f(0.18, 0.14, 0.18), glowAz * 0.55);
    let horWarm = mix(vec3f(0.14, 0.16, 0.22), vec3f(0.76, 0.46, 0.28), sat(glowAz * 0.85 + notchAz * 0.45));
    var sky = mix(horWarm, midCol, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenCol, smoothstep(0.18, 0.62, up));
    sky += vec3f(0.55, 0.30, 0.14) * notchAz * exp(-up * 11.0) * 0.55;

    if (stBoost > 0.01 && rd.y > 0.04) {
        let elev = asin(up);
        let sph = vec2f(az * max(0.24, cos(elev)), elev);
        let sUV1 = sph * 72.0;
        let sC1 = floor(sUV1);
        let sF1 = fract(sUV1) - vec2f(0.5);
        let sh1 = hash21(sC1 + vec2f(17.0, 41.0));
        if (sh1 > 0.86) {
            let j1 = (vec2f(hash21(sC1 + vec2f(3.1)), hash21(sC1 + vec2f(9.7))) - vec2f(0.5)) * 0.66;
            let sd1 = sF1 - j1;
            let starDot1 = exp(-dot(sd1, sd1) * 340.0);
            let twink1 = 0.68 + 0.32 * sin(2.0 * t + sh1 * 42.0);
            sky += vec3f(0.76, 0.88, 1.0) * starDot1 * twink1 * stBoost * smoothstep(0.05, 0.24, rd.y) * 1.15;
        }
        let sUV2 = sph * 30.0 + vec2f(5.1, -2.7);
        let sC2 = floor(sUV2);
        let sF2 = fract(sUV2) - vec2f(0.5);
        let sh2 = hash21(sC2 + vec2f(61.0, 19.0));
        if (sh2 > 0.925) {
            let j2 = (vec2f(hash21(sC2 + vec2f(4.3)), hash21(sC2 + vec2f(8.1))) - vec2f(0.5)) * 0.60;
            let sd2 = sF2 - j2;
            let starDot2 = exp(-dot(sd2, sd2) * 260.0);
            let twink2 = 0.74 + 0.26 * cos(t + sh2 * 35.0);
            sky += vec3f(0.92, 0.94, 1.0) * starDot2 * twink2 * stBoost * smoothstep(0.07, 0.28, rd.y) * 1.45;
        }
    }

    if (aBoost > 0.01 && rd.y > 0.04) {
        let aUV = rd.xz / (rd.y + 0.20);
        var aurAcc = vec3f(0.0);
        for (var k : i32 = 0; k < 2; k = k + 1) {
            let fk = f32(k);
            let warpA = fbm3(vec2f(aUV.x * 0.72 + 0.18 * sin(t + fk * 1.7), aUV.y * 0.62 + fk * 2.4));
            let warpB = noise2(vec2f(aUV.x * 1.85 - 0.14 * cos(t) + warpA * 1.9, aUV.y * 1.25 + fk * 3.7));
            let twist = (warpA - 0.5) * 2.5 + (warpB - 0.5) * 1.15;
            let phaseT = select(-t, t, k == 0);
            let baseElev = 0.22 + fk * 0.125 + 0.085 * sin(aUV.x * 1.15 + twist + phaseT);
            let upDist = rd.y - baseElev;
            let curtainEnv = smoothstep(-0.025, 0.018, upDist) * exp(-max(0.0, upDist) * (6.6 - fk * 1.4));
            let rayCoord = aUV.x * 3.8 + twist * 2.6 + upDist * 3.2;
            let veilA = fbm3(vec2f(rayCoord * 1.45 + 0.22 * sin(t + fk), upDist * 2.4 + fk * 4.3));
            let veilB = noise2(vec2f(rayCoord * 3.8 - 0.18 * cos(t) + veilA * 1.4, upDist * 1.8 - fk * 2.7));
            let striations = smoothstep(0.28, 0.82, veilA * 0.58 + veilB * 0.42);
            let brightKnot = smoothstep(0.50, 0.88, warpB);
            let arcMask = exp(-sq((az - 0.05 - fk * 0.22) * 0.98)) * smoothstep(0.05, 0.16, rd.y);
            var aurCol = mix(vec3f(0.12, 0.92, 0.48), vec3f(0.22, 0.58, 0.84), sat(upDist * 6.5));
            aurCol = mix(aurCol, vec3f(0.46, 0.24, 0.68), smoothstep(0.11, 0.24, upDist) * 0.42);
            aurAcc += aurCol * curtainEnv * (0.28 + 0.95 * striations) * (0.68 + 0.55 * brightKnot) * arcMask * (0.64 - fk * 0.14);
        }
        sky += aurAcc * aBoost * 0.95;
    }

    if (!includePeaks) { return sky; }

    let valleyNotch = 1.0 - 0.80 * exp(-sq((az + 0.14) * 3.0));
    let leftMtn = 0.13 * exp(-abs(az + 0.62) * 3.6) + 0.10 * exp(-abs(az + 0.38) * 5.2);
    let rightHero = 0.185 * exp(-abs(az - 0.24) * 4.4) + 0.16 * exp(-abs(az - 0.62) * 3.4);
    let farPass = 0.072 * exp(-abs(az + 0.06) * 6.5);
    let crag = 0.032 * abs(fbm4(vec2f(az * 10.5 + 1.2, 3.4)) - 0.48) + 0.014 * abs(fbm4(vec2f(az * 26.0 - 0.7, 7.1)) - 0.50);
    let mtnH = max(farPass, (0.018 + leftMtn + rightHero + crag) * (0.26 + 0.74 * valleyNotch));

    let flankH = max(0.0, (abs(az + 0.10) - 0.52)) * 0.12 + 0.008 * sin(az * 9.0);
    let ridgeTop = max(mtnH, flankH);

    if (rd.y < ridgeTop) {
        let edgeAA = 1.0 - smoothstep(ridgeTop - 0.0025, ridgeTop, rd.y);
        let hFrac = sat(rd.y / max(0.05, ridgeTop));
        let warp = fbm4(vec2f(az * 12.0, rd.y * 16.0));
        let hL = fbm4(vec2f((az - 0.009) * 24.0 + warp * 1.5, rd.y * 30.0 - warp));
        let hR = fbm4(vec2f((az + 0.009) * 24.0 + warp * 1.5, rd.y * 30.0 - warp));
        let cragFine = fbm4(vec2f(az * 56.0 + warp * 2.1, rd.y * 64.0));
        let slopeSun = smoothstep(-0.09, 0.11, (hL - hR) + (cragFine - 0.5) * 0.14);
        let gully = smoothstep(0.56, 0.82, 1.0 - abs(hR - hL) * 4.2) * smoothstep(0.46, 0.78, cragFine);
        let snowCap = smoothstep(0.42, 0.86, hFrac + (cragFine - 0.5) * 0.25);
        let snowMask = sat(gully * smoothstep(0.22, 0.72, hFrac) * 0.70 + snowCap * 0.45);

        let basaltDark = vec3f(0.022, 0.028, 0.044);
        let basaltLit = vec3f(0.095, 0.092, 0.116);
        let snowTint = mix(vec3f(0.24, 0.31, 0.44), vec3f(0.56, 0.42, 0.35), glowAz * 0.55);
        var mtnCol = mix(basaltDark, basaltLit, sat(slopeSun * 0.78 + cragFine * 0.22));
        mtnCol = mix(mtnCol, snowTint, snowMask * 0.72);

        let valleyMist = exp(-sq(max(0.0, rd.y) * 24.0)) * (0.50 + 0.50 * notchAz);
        let mistCol = mix(vec3f(0.11, 0.13, 0.19), vec3f(0.42, 0.28, 0.22), glowAz * 0.65);
        mtnCol = mix(mtnCol, mistCol, sat(valleyMist * 0.72));
        sky = mix(sky, mtnCol, edgeAA);
    }

    return sky;
}

fn traceTundra(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32) -> f32 {
    if (ray.y > 0.12) { return maxDist; }
    var tm = 0.25;
    var lastT = tm;
    for (var i : i32 = 0; i < 56; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        let h = tundraHeight(p.xz, zScroll);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 4; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= tundraHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.045, (p.y - h) * 0.62 + 0.042 * tm);
    }
    return maxDist;
}

fn shadeTundraGround(p : vec3f, eye : vec3f, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let lAmt = sat(uniforms.lichen);
    let fAmt = sat(uniforms.foliage);
    let aBoost = sat(uniforms.aurora);
    let dist = length(p - eye);
    let distAtten = exp(-dist * 0.045);

    let e = 0.055;
    let hL = tundraHeight(p.xz - vec2f(e, 0.0), zScroll);
    let hR = tundraHeight(p.xz + vec2f(e, 0.0), zScroll);
    let hD = tundraHeight(p.xz - vec2f(0.0, e), zScroll);
    let hU = tundraHeight(p.xz + vec2f(0.0, e), zScroll);
    let nBase = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    let zoneA = fbm3Z(vec2f(p.x * 0.95, pzLin * 0.75), 18.0);
    let zoneB = fbm3Z(vec2f(p.x * 2.15 + 3.4, pzLin * 2.0), 48.0);
    let tuftA = noise2Z(vec2f(p.x * 9.5, pzLin * 9.0), 216.0);
    let tuftB = noise2Z(vec2f(p.x * 24.0 + tuftA * 1.6, pzLin * 24.0), 576.0);
    let tuftC = noise2Z(vec2f(p.x * 52.0 - tuftB * 1.8, pzLin * 52.0), 1248.0);
    let micro = mix(0.5, tuftA * 0.45 + tuftB * 0.35 + tuftC * 0.20, distAtten);

    let dryHummock = smoothstep(0.05, 0.26, p.y);
    let rosetteShape = smoothstep(0.42, 0.78, tuftB * 0.62 + tuftC * 0.38);
    let lichenPatch = smoothstep(0.42 - 0.16 * lAmt, 0.68 - 0.12 * lAmt, zoneB * 0.62 + tuftA * 0.38) * dryHummock * lAmt;
    let crimsonPatch = smoothstep(0.40 - 0.14 * fAmt, 0.66 - 0.10 * fAmt, (1.0 - zoneA) * 0.58 + zoneB * 0.42) * dryHummock * fAmt;
    let heatherPatch = smoothstep(0.30, 0.64, zoneA * 0.55 + tuftA * 0.45) * fAmt;
    let gravelShore = (1.0 - smoothstep(0.0, 0.08, p.y)) * smoothstep(-0.02, 0.02, p.y);
    let wetBank = 1.0 - smoothstep(0.0, 0.14, p.y);

    let darkPeat = vec3f(0.018, 0.015, 0.013);
    let oliveMoss = vec3f(0.048, 0.078, 0.024);
    let rustHeather = vec3f(0.32, 0.095, 0.024);
    let crimsonBerry = mix(vec3f(0.38, 0.028, 0.028), vec3f(0.68, 0.085, 0.055), smoothstep(0.45, 0.85, tuftC));
    let paleLichen = mix(vec3f(0.38, 0.45, 0.36), vec3f(0.76, 0.82, 0.68), rosetteShape);
    let wetGravel = mix(vec3f(0.075, 0.082, 0.088), vec3f(0.18, 0.175, 0.165), tuftC);

    var albedo = mix(darkPeat, oliveMoss, sat(micro * 0.78 + 0.22));
    albedo = mix(albedo, rustHeather, heatherPatch * (0.45 + 0.55 * micro) * 0.88);
    albedo = mix(albedo, crimsonBerry, crimsonPatch * (0.42 + 0.58 * rosetteShape) * 0.95);
    albedo = mix(albedo, paleLichen, lichenPatch * (0.35 + 0.65 * rosetteShape) * 0.94);
    albedo = mix(albedo, wetGravel, gravelShore * 0.72);
    albedo *= mix(1.0, 0.52, wetBank * (1.0 - gravelShore * 0.65));

    let n = normalize(nBase + vec3f((tuftB - 0.5) * 0.58 + (tuftC - 0.5) * 0.32, 0.0, (tuftA - 0.5) * 0.54 + (tuftC - 0.5) * 0.30) * distAtten);
    let warmSkyDir = normalize(vec3f(-0.36, 0.24, 0.90));
    let aurDir = normalize(vec3f(0.22, 0.68, 0.70));

    let warmNdl = sat(dot(n, warmSkyDir));
    let aurNdl = sat(dot(n, aurDir));
    let hVec = normalize(warmSkyDir - ray);
    let dewCatch = pow(max(1e-4, sat(dot(n, hVec))), 36.0) * (0.35 + 0.65 * tuftC) * distAtten;
    let rim = pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 2.8) * dryHummock;

    let skyAmb = mix(vec3f(0.08, 0.11, 0.18), vec3f(0.22, 0.24, 0.32), sat(n.y * 0.5 + 0.5));
    let warmFill = vec3f(0.92, 0.54, 0.34) * warmNdl * 0.84;
    let aurFill = vec3f(0.14, 0.56, 0.36) * aurNdl * aBoost * 0.48;
    return albedo * (skyAmb + warmFill + aurFill) + vec3f(0.86, 0.62, 0.44) * (rim * 0.18 + dewCatch * 0.38);
}

fn shadeMeltwater(p : vec3f, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let ripAmp = 0.008 + 0.036 * sat(uniforms.ripples);

    let w1 = sin(pzLin * (TAU / 4.0) - t * 2.0 + p.x * 2.2) * 0.5;
    let w2 = noise2Z(vec2f(p.x * 3.5 + 0.18 * sin(t), pzLin * 5.0), 120.0) - 0.5;
    let w3 = noise2Z(vec2f(p.x * 9.0 - 0.22 * cos(t), pzLin * 11.0), 264.0) - 0.5;
    let wn = normalize(vec3f((w2 * 0.55 + w3 * 0.45) * ripAmp * 0.8, 1.0, (w1 * 0.45 + w2 * 0.55 + w3 * 0.45) * ripAmp * 1.4));

    var reflRay = reflect(ray, wn);
    reflRay.y = max(0.005, reflRay.y);
    reflRay = normalize(reflRay);

    let skyRefl = evalTundraSky(reflRay, t, true);

    let bankDist = min(abs(p.x - streamCenterA(pzLin)), abs(p.x - streamCenterB(pzLin)));
    let bankShade = smoothstep(0.18, 0.72, bankDist);
    let reflCol = mix(vec3f(0.025, 0.022, 0.020), skyRefl, 0.42 + 0.58 * bankShade);

    let waterDeep = vec3f(0.012, 0.018, 0.024);
    let fres = mix(0.24, 0.92, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 2.8));
    return mix(waterDeep, reflCol, fres);
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.65 + 0.14 * sin(t);
    let baseH = max(0.15, tundraHeight(vec2f(0.35 + swayX, 0.0), zScroll));
    let eye = vec3f(0.35 + swayX, baseH + 0.95 + (sat(uniforms.altitude) - 0.5) * 0.75 + 0.025 * cos(2.0 * t), 0.0);
    let lookAt = vec3f(0.15 + swayX * 0.28, baseH + 1.05 + (sat(uniforms.altitude) - 0.5) * 0.25, 14.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.82 + right * uv.x + up * uv.y);

    let maxDist = 155.0;
    var col = vec3f(0.0);
    var bestT = maxDist;

    let gT = traceTundra(eye, ray, maxDist, zScroll);
    var waterT = maxDist;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    if (waterT < gT && waterT < maxDist) {
        bestT = waterT;
        col = shadeMeltwater(eye + ray * waterT, ray, zScroll, t);
    } else if (gT < maxDist) {
        bestT = gT;
        col = shadeTundraGround(eye + ray * gT, eye, ray, zScroll, t);
    } else {
        col = evalTundraSky(ray, t, true);
    }

    if (bestT < maxDist - 0.5) {
        let az = atan2(ray.x, max(ray.z, 0.001));
        let glowAz = exp(-sq((az + 0.32) * 1.8));
        let fog = 1.0 - exp(-max(0.0, bestT - 10.0) * 0.018);
        let farDissolve = smoothstep(68.0, 148.0, bestT);
        let mistCol = mix(vec3f(0.10, 0.13, 0.19), vec3f(0.42, 0.30, 0.24), glowAz * 0.58);
        var targetCol = mistCol;
        if (farDissolve > 0.005) {
            let skyCol = evalTundraSky(ray, t, true);
            targetCol = mix(mistCol, skyCol, sat(0.28 + 0.72 * farDissolve));
        }
        col = mix(col, targetCol, sat(max(fog * 0.65, farDissolve)));
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

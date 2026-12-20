// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    sway: f32,
    altitude: f32,
    sunbeam: f32,
    bounce: f32,
    strata: f32,
    dust: f32,
    shadows: f32,
    _pad0: f32,
};
@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;

fn sat(x : f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x : f32) -> f32 { return x * x; }
fn wrapMod(x : f32, m : f32) -> f32 { return x - m * floor(x / m); }

fn smin(a : f32, b : f32, k : f32) -> f32 {
    let h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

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
    for (var i = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2f(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

fn slotCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 1.48 * sin(a) + 0.52 * cos(2.0 * a + 0.7);
}

fn floorHeight(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let cx = slotCenterX(pzLin);
    let lx = abs(xz.x - cx);
    let a = pzLin * (TAU / PERIOD_Z);
    let dune = 0.050 * sin(a * 3.0 + xz.x * 1.4) + 0.028 * cos(a * 5.0 - xz.x * 2.2);
    let wallSlope = 0.14 * sq(max(0.0, lx - 0.90));
    return dune + wallSlope;
}

fn mapSlot(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let a = pzLin * (TAU / PERIOD_Z);
    let cx = slotCenterX(pzLin);

    let leanWave = 0.56 * sin(p.y * 0.48 + a + 0.5) + 0.25 * cos(p.y * 0.92 - a * 2.0);
    let sx = p.x - (cx + leanWave);

    let leftWave = 0.54 * sin(p.y * 0.72 + a * 2.0 + 0.4) + 0.28 * cos(p.y * 1.48 - a * 3.0) + 0.13 * sin(p.y * 2.8 + a * 2.0);
    let rightWave = 0.56 * cos(p.y * 0.68 - a * 2.0 + 1.1) + 0.26 * sin(p.y * 1.56 + a * 3.0) + 0.13 * cos(p.y * 2.6 - a * 2.0);

    let undercut = 0.13 * sin(p.y * 3.8 + a * 2.0 + 0.75 * sin(p.y * 1.4)) * smoothstep(0.6, 3.8, p.y) * (1.0 - smoothstep(6.2, 8.8, p.y));
    let baseHalfW = mix(1.62, 1.04, smoothstep(1.2, 6.2, p.y))
                  + (0.78 + 0.36 * sin(a + 0.4)) * smoothstep(6.0, 9.2, p.y)
                  + 0.34 * sin(p.y * 0.55 + 0.4) * smoothstep(0.4, 3.0, p.y);
    let wLeft = max(0.58, baseHalfW + (leftWave + undercut) * smoothstep(0.0, 1.8, p.y));
    let wRight = max(0.58, baseHalfW + (rightWave - undercut) * smoothstep(0.0, 1.8, p.y));

    let dWallL = sx + wLeft;
    let dWallR = wRight - sx;
    let dWalls = min(dWallL, dWallR) * 0.72;

    let dFloor = p.y - floorHeight(p.xz, zScroll);
    let dSmooth = smin(dFloor, dWalls, 0.20);
    let matId = select(2.0, 1.0, dFloor < dWalls);
    return vec2f(dSmooth, matId);
}

fn evalCanyonSlitSky(rd : vec3f, sBoost : f32, bBoost : f32) -> vec3f {
    let az = atan2(rd.x, max(rd.z, 0.001));
    let bendStrata = 0.5 + 0.5 * sin(rd.y * 34.0 + sin(az * 11.0) * 1.8) * (0.65 + 0.35 * sin(rd.y * 72.0 - az * 6.0));
    let shadowDark = vec3f(0.032, 0.009, 0.008);
    let shadowWarm = vec3f(0.145, 0.038, 0.015) * (0.60 + 0.45 * bBoost);
    let canyonShadow = mix(shadowDark, shadowWarm, sat(bendStrata * 0.48 + smoothstep(-0.06, 0.34, rd.y) * 0.56));
    let warmRim = vec3f(1.25, 0.72, 0.36) * (0.65 + 0.55 * sBoost);
    let brightSlit = vec3f(2.25, 1.95, 1.48) * (0.65 + 0.55 * sBoost);
    var sky = mix(canyonShadow, warmRim, smoothstep(0.38, 0.54, rd.y));
    sky = mix(sky, brightSlit, smoothstep(0.50, 0.74, rd.y));
    return sky;
}

fn shadeSlotSurface(p : vec3f, nIn : vec3f, matId : f32, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let sBoost = sat(uniforms.sunbeam);
    let bBoost = 0.45 + 0.95 * sat(uniforms.bounce);
    let stAmp = 0.45 + 0.85 * sat(uniforms.strata);
    let shDeep = 0.50 + 0.85 * sat(uniforms.shadows);

    let beamZMod = wrapMod(pzLin - 10.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    let beamPz = p.z - beamZMod;
    let beamCenterX = slotCenterX(beamPz + zScroll) + 0.32 - (9.2 - p.y) * 0.10;
    let beamDistXZ = length(vec2f(p.x - beamCenterX, beamZMod));
    let floorSpot = exp(-sq(beamDistXZ * 1.25)) * (1.0 - smoothstep(0.22, 1.5, p.y)) * sBoost;

    if (matId < 1.5) {
        let ripPhase = pzLin * (20.0 * TAU / PERIOD_Z) + sin(p.x * 2.6) * 1.3;
        let sandRip = sin(ripPhase) * 0.5 + 0.5;
        let dimple = fbm3Z(vec2f(p.x * 4.5, pzLin * 4.0), 96.0);
        let fineGrain = noise2Z(vec2f(p.x * 26.0, pzLin * 22.0), 528.0);
        let n = normalize(nIn + vec3f((dimple - 0.5) * 0.24 + (fineGrain - 0.5) * 0.14, 0.0, (sandRip - 0.5) * 0.20 + (fineGrain - 0.5) * 0.12));

        let sandDark = vec3f(0.24, 0.135, 0.088);
        let sandWarm = vec3f(0.54, 0.34, 0.22);
        let sandBase = mix(sandDark, sandWarm, sat(sandRip * 0.32 + dimple * 0.44 + fineGrain * 0.24));
        let shadowGrad = sat(0.40 + 0.60 * exp(-abs(beamZMod) * 0.16));
        let canyonBounce = mix(vec3f(0.11, 0.068, 0.095) * shDeep, vec3f(0.68, 0.34, 0.18) * bBoost, shadowGrad);
        let spotLight = vec3f(3.1, 2.35, 1.45) * floorSpot * 1.65;
        let wallBounce = exp(-abs(beamZMod) * 0.24) * 0.42 * bBoost;
        return sandBase * (canyonBounce + vec3f(0.75, 0.38, 0.18) * wallBounce + spotLight);
    }

    let a = pzLin * (TAU / PERIOD_Z);
    let macroWarp = 0.46 * sin(a * 2.0 + p.x * 0.75) + 0.22 * cos(a * 3.0 - p.y * 0.48)
                  + 0.42 * fbm3Z(vec2f(p.y * 1.15, pzLin * 1.0), 24.0);
    let bedY = p.y * 2.25 + macroWarp * 1.55;

    let fbmLayer = fbm3Z(vec2f(bedY * 1.35, pzLin * 0.5), 12.0);
    let fineBed = fbm3Z(vec2f(bedY * 4.8 + p.x * 0.4, pzLin * 1.5), 36.0);
    let rockGrain = noise2Z(vec2f(p.y * 12.0 + p.x * 5.0, pzLin * 8.0), 192.0);
    let microGrit = noise2Z(vec2f(p.y * 26.0 - p.x * 8.0, pzLin * 16.0), 384.0);

    let ironSeam = pow(1.0 - abs(fract(bedY * 1.45 + fbmLayer * 0.65) * 2.0 - 1.0), 5.0);
    let beddingFissure = pow(sat(1.0 - abs(sin(bedY * 9.5 + fineBed * 2.8))), 6.0) * smoothstep(0.35, 0.82, rockGrain);
    let fineLines = 0.5 + 0.5 * sin(bedY * 11.5 + fineBed * 3.2);
    let bandVal = sat(fbmLayer * 0.52 + fineBed * 0.34 + fineLines * 0.14);

    let n = normalize(nIn + vec3f((rockGrain - 0.5) * 0.16, (fineBed - 0.5) * 0.30 * stAmp + (fineLines - 0.5) * 0.14 * stAmp - beddingFissure * 0.14, (microGrit - 0.5) * 0.14));

    let deepUmber = vec3f(0.14, 0.068, 0.058);
    let roseTerracotta = vec3f(0.42, 0.185, 0.118);
    let burntSienna = vec3f(0.64, 0.31, 0.165);
    let paleSandstone = vec3f(0.78, 0.54, 0.36);

    var rockAlbedo = mix(deepUmber, roseTerracotta, smoothstep(0.18, 0.56, bandVal));
    rockAlbedo = mix(rockAlbedo, burntSienna, smoothstep(0.46, 0.78, bandVal) * stAmp);
    rockAlbedo = mix(rockAlbedo, paleSandstone, smoothstep(0.74, 0.94, fineBed * 0.65 + fineLines * 0.35) * 0.42 * stAmp);
    rockAlbedo *= (1.0 - ironSeam * 0.38 * stAmp - beddingFissure * 0.24) * (0.76 + 0.36 * rockGrain * 0.6 + 0.16 * microGrit);

    let hFrac = sat(p.y / 9.2);
    let upFace = sat(n.y * 0.58 + 0.42);
    let sideBounce = sat(abs(n.x) * 0.75 + 0.25);
    let slitLight = pow(hFrac, 1.45) * (0.35 + 0.65 * upFace) * (0.55 + 0.75 * sBoost);
    let midRadiosity = exp(-sq((hFrac - 0.50) * 2.2)) * sideBounce * (0.38 + 0.62 * upFace) * bBoost;
    let spotBounce = exp(-length(p - vec3f(beamCenterX, 0.18, beamPz)) * 0.36) * (0.30 + 0.70 * sat(-n.y * 0.55 + 0.45)) * sBoost;

    let alcoveShadow = sat((1.0 - upFace) * 0.76 + (1.0 - hFrac) * 0.46);
    let violetShadow = vec3f(0.072, 0.052, 0.125) * (0.48 + 0.85 * alcoveShadow) * shDeep;
    let warmRadiosity = vec3f(0.95, 0.38, 0.16) * midRadiosity * 0.88
                      + vec3f(2.10, 1.18, 0.58) * slitLight * 1.10
                      + vec3f(1.85, 0.82, 0.28) * spotBounce * 1.05;

    let fres = pow(1.0 - sat(dot(n, -ray)), 3.2) * (0.20 + 0.80 * hFrac);
    return rockAlbedo * (violetShadow + warmRadiosity) + vec3f(0.72, 0.38, 0.20) * fres * bBoost * 0.12;
}

fn applySlotAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32, uv : vec2f) -> vec3f {
    let sBoost = sat(uniforms.sunbeam);
    let dAmt = sat(uniforms.dust);
    let bBoost = 0.45 + 0.95 * sat(uniforms.bounce);

    var outCol = col;
    if (depth < 39.5) {
        let fog = 1.0 - exp(-max(0.0, depth - 5.0) * 0.032);
        let farFade = smoothstep(26.5, 38.8, depth);
        let fogCol = mix(vec3f(0.032, 0.009, 0.008), vec3f(0.165, 0.046, 0.018) * bBoost, sat(ray.y * 0.75 + 0.35));
        outCol = mix(col, fogCol, sat(max(fog * 0.56, farFade)));
    }

    if (sBoost > 0.02 && ray.z > 0.08) {
        let baseIdx = floor((eye.z + zScroll - 10.5) / PERIOD_Z);
        var shaftAcc = vec3f(0.0);
        for (var b = 0; b < 2; b++) {
            let beamCenterZ = (baseIdx + f32(b)) * PERIOD_Z + 10.5 - zScroll;
            if (beamCenterZ < eye.z - 0.5 || beamCenterZ > eye.z + 25.5) { continue; }
            for (var k = 0; k < 4; k++) {
                let sz = beamCenterZ - 0.54 + f32(k) * 0.36;
                let st = (sz - eye.z) / ray.z;
                if (st <= 1.2 || st >= depth || st > 24.5) { continue; }
                let rangeFade = smoothstep(1.8, 4.5, st) * (1.0 - smoothstep(18.0, 24.0, st));
                let sp = eye + ray * st;
                if (sp.y < 0.0 || sp.y > 9.8) { continue; }
                let cx = slotCenterX(sz + zScroll);
                let beamX = cx + 0.32 - (9.2 - sp.y) * 0.10;
                let coneR = mix(0.48, 0.98, sat((9.2 - sp.y) / 9.2));
                let env = exp(-sq((sp.x - beamX) / max(0.24, coneR)));
                let streak = 0.55 + 0.45 * sin((sp.x - beamX) * 8.5 + sp.y * 0.6 + 0.35 * sin(t + f32(k)));
                let swirl = 0.62 + 0.38 * noise2(vec2f(sp.x * 2.2 + 0.25 * sin(t), sp.y * 1.4 - 0.28 * cos(t)));
                let hFade = smoothstep(0.0, 0.75, sp.y) * (1.0 - smoothstep(8.2, 9.8, sp.y)) * smoothstep(0.0, 0.54, depth - st);
                let beamCol = mix(vec3f(1.55, 0.94, 0.46), vec3f(2.15, 1.80, 1.28), sat(sp.y / 8.5));
                shaftAcc += beamCol * env * streak * swirl * hFade * rangeFade * 0.14;
            }
        }
        outCol += shaftAcc * sBoost * (0.45 + 0.75 * dAmt);
    }

    if (dAmt > 0.02) {
        let mUV = uv * 24.0 + vec2f(0.14 * sin(t), 0.18 * cos(t));
        let mC = floor(mUV);
        let mF = fract(mUV) - vec2f(0.5);
        let mH = hash21(mC + vec2f(13.0, 37.0));
        if (mH > 0.88) {
            let j = (vec2f(hash21(mC + vec2f(2.7)), hash21(mC + vec2f(8.3))) - vec2f(0.5)) * 0.65;
            let md = mF - j;
            let mote = exp(-dot(md, md) * 560.0) * (0.45 + 0.55 * sin(2.0 * t + mH * 30.0));
            outCol += vec3f(1.45, 0.96, 0.48) * mote * dAmt * (0.45 + 0.55 * sBoost) * 0.34;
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

    let swayX = (sat(uniforms.sway) - 0.5) * 0.58 + 0.055 * sin(t);
    let altY = 1.62 + (sat(uniforms.altitude) - 0.5) * 0.82 + 0.03 * cos(2.0 * t);
    let eye = vec3f(slotCenterX(zScroll) + swayX, altY, 0.0);
    let lookAt = vec3f(slotCenterX(zScroll + 9.0) + swayX * 0.25, 2.58 + (sat(uniforms.altitude) - 0.5) * 0.35, 11.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.82 + right * uv.x + up * uv.y);

    var tm = 0.24;
    var prevT = tm;
    var bestT = 40.0;
    var hit = false;
    var hp = eye;
    var matId = 2.0;

    for (var i = 0; i < 112; i++) {
        if (tm >= 40.0) { break; }
        let p = eye + ray * tm;
        if (p.y > 9.8 && ray.y > 0.0) { break; }
        let resS = mapSlot(p, zScroll);
        let hitEps = 0.002 + 0.0004 * tm;
        if (resS.x < hitEps) {
            var lo = prevT;
            var hi = tm;
            for (var b = 0; b < 6; b++) {
                let mid = 0.5 * (lo + hi);
                let mRes = mapSlot(eye + ray * mid, zScroll);
                if (mRes.x < 0.002 + 0.0004 * mid) { hi = mid; } else { lo = mid; }
            }
            bestT = hi;
            hp = eye + ray * hi;
            matId = mapSlot(hp, zScroll).y;
            hit = true;
            break;
        }
        prevT = tm;
        tm += max(0.055 + 0.028 * tm, resS.x * 0.78);
    }

    var col = evalCanyonSlitSky(ray, sat(uniforms.sunbeam), 0.45 + 0.95 * sat(uniforms.bounce));
    if (hit) {
        let e = 0.015;
        let d0 = mapSlot(hp, zScroll).x;
        let n = normalize(vec3f(
            mapSlot(hp + vec3f(e, 0.0, 0.0), zScroll).x - d0,
            mapSlot(hp + vec3f(0.0, e, 0.0), zScroll).x - d0,
            mapSlot(hp + vec3f(0.0, 0.0, e), zScroll).x - d0
        ) + vec3f(1e-6));
        col = shadeSlotSurface(hp, n, matId, ray, zScroll, t);
    }

    col = applySlotAtmosphere(eye, ray, col, bestT, zScroll, t, uv);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    stroll: f32,
    altitude: f32,
    lanterns: f32,
    cobalt: f32,
    wetness: f32,
    twilight: f32,
    foliage: f32,
    _pad0: f32,
};
@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;
const BAY_Z : f32 = 6.0;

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
    for (var i = 0; i < 3; i++) {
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

fn alleyCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.62 * sin(a) - 0.20 * cos(2.0 * a + 0.45);
}

fn alleyWallX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 1.94 + 0.08 * sin(2.0 * a + 0.3) - 0.05 * cos(4.0 * a);
}

fn alleyWallH(pzLin : f32, side : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 6.45 + 0.48 * sin(2.0 * a + side * 1.1) + 0.28 * cos(4.0 * a - side * 0.7);
}

fn evalMedinaSky(rd : vec3f, t : f32) -> vec3f {
    let tw = 0.52 + 0.72 * sat(uniforms.twilight);
    let up = sat(rd.y);
    let horCol = vec3f(0.085, 0.175, 0.39) * tw;
    let zenCol = vec3f(0.020, 0.058, 0.17) * tw;
    var sky = mix(horCol, zenCol, smoothstep(0.0, 0.64, up));
    if (rd.y > 0.01) {
        let cUV = rd.xz / (rd.y + 0.22);
        let c1 = noise2(cUV * 1.5 + vec2f(0.12 * sin(t), 0.14 * cos(t)));
        let c2 = noise2(cUV * 3.8 - vec2f(0.10 * cos(t), 0.08 * sin(t)));
        let mask = smoothstep(0.30, 0.76, c1 * 0.62 + c2 * 0.38);
        sky = mix(sky, vec3f(0.18, 0.31, 0.56) * tw, mask * 0.50);
    }
    let az = atan2(rd.x, max(rd.z, 0.001));
    let endH = 0.145 + 0.038 * smoothstep(0.03, 0.14, abs(az - 0.02)) + 0.014 * sin(az * 22.0);
    let kasbahMask = 1.0 - smoothstep(endH - 0.012, endH + 0.006, rd.y);
    let mistTone = mix(vec3f(0.042, 0.088, 0.205) * tw, vec3f(0.22, 0.14, 0.08) * sat(uniforms.lanterns), 0.22);
    let kasbahCol = mix(mistTone, vec3f(0.075, 0.145, 0.31) * tw, smoothstep(0.0, endH, rd.y) * 0.45);
    sky = mix(sky, kasbahCol, kasbahMask);
    return sky;
}

fn evalStarLanternLights(p : vec3f, n : vec3f, zScroll : f32, t : f32) -> vec3f {
    let lBoost = 0.35 + 1.15 * sat(uniforms.lanterns);
    let pzLin = p.z + zScroll;
    let k0 = floor(pzLin / BAY_Z);
    var acc = vec3f(0.0);

    for (var k = -1; k <= 1; k++) {
        let idx = k0 + f32(k);
        let lz = (idx + 0.5) * BAY_Z - zScroll;
        let idMod = wrapMod(idx, 4.0);
        let sideOff = select(0.34, -0.34, wrapMod(idMod, 2.0) < 0.5);
        let lx = alleyCenterX(lz + zScroll) + sideOff;
        let ly = 3.22 + 0.18 * sin(idMod * 1.9);
        let toL = vec3f(lx, ly, lz) - p;
        let d2 = dot(toL, toL);
        let lDir = toL / max(0.08, sqrt(d2));
        let diff = 0.14 + 0.86 * sat(dot(n, lDir));
        let fAng = atan2(lDir.y, lDir.z);
        let fAz = atan2(lDir.x, lDir.z);
        let filigree = 0.56 + 0.44 * smoothstep(-0.30, 0.58, sin(fAng * 18.0) * cos(fAz * 18.0));
        let flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 2.1);
        let dFade = 1.0 - smoothstep(5.6, 8.6, abs(lz - p.z));
        let localPool = 1.0 / (0.42 + 0.44 * d2);
        acc += vec3f(2.45, 1.44, 0.48) * lBoost * flick * filigree * diff * dFade * localPool;
    }
    return acc;
}

fn mapMedina(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let cx = alleyCenterX(pzLin);
    let dx = p.x - cx;
    let ax = abs(dx);
    let side = select(-1.0, 1.0, dx >= 0.0);

    let bayIdx = floor(pzLin / BAY_Z);
    let bMod = wrapMod(bayIdx, 4.0);
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let wallX = alleyWallX(pzLin);
    let wallH = alleyWallH(pzLin, side);
    let plasterWave = 0.024 * sin(p.y * 2.6 + pzLin * (4.0 * TAU / PERIOD_Z))
                    + 0.014 * cos(p.y * 5.2 - pzLin * (8.0 * TAU / PERIOD_Z));
    var dWall = max(wallX + plasterWave - ax, p.y - wallH);

    let dBelt = sdBox(vec3f(ax - (wallX - 0.04), p.y - 2.98, 0.0), vec3f(0.09, 0.065, 10.0));
    let dBasePlinth = max((wallX - 0.05) - ax, p.y - 0.24);
    dWall = min(dWall, min(dBelt, dBasePlinth));

    let doorZ = bz - side * 0.35;
    let archCenterY = 1.78;
    let archP = vec2f(doorZ, p.y - archCenterY);
    let inHorseshoe = select(length(archP) - 0.64, abs(doorZ) - 0.56, p.y < archCenterY);
    let dDoorCut = max(max(inHorseshoe, -p.y - 0.1), ax - (wallX + 0.36));
    dWall = max(dWall, -dDoorCut);

    var dFrame = max(max(abs(doorZ) - 0.88, max(p.y - 2.68, -p.y)), (wallX - 0.10) - ax);
    dFrame = max(dFrame, -dDoorCut);
    dWall = min(dWall, dFrame);

    let dDoor = max(max(inHorseshoe - 0.05, -p.y - 0.1), (wallX + 0.28) - ax);

    let winZ1 = bz + side * 0.82;
    let winZ2 = bz - side * 1.18;
    let sideOffB = select(0.0, 1.0, side > 0.0);
    let winH = select(0.44, 0.56, wrapMod(bMod + sideOffB, 2.0) < 0.5);
    let winY1 = 3.92 + 0.18 * sin(bMod * 1.7 + side);
    let winY2 = 4.48 - 0.14 * cos(bMod * 2.1 - side);
    let dWinCut1 = max(max(abs(winZ1) - 0.36, abs(p.y - winY1) - winH), ax - (wallX + 0.28));
    let dWinCut2 = max(max(abs(winZ2) - 0.28, abs(p.y - winY2) - 0.42), ax - (wallX + 0.26));
    let dWinCut = min(dWinCut1, dWinCut2);
    dWall = max(dWall, -dWinCut);

    let dSill1 = sdBox(vec3f(ax - (wallX - 0.06), p.y - (winY1 - winH - 0.04), winZ1), vec3f(0.12, 0.055, 0.44));
    let dSill2 = sdBox(vec3f(ax - (wallX - 0.05), p.y - (winY2 - 0.46), winZ2), vec3f(0.10, 0.048, 0.34));
    dWall = min(dWall, min(dSill1, dSill2));

    let dWinBack1 = max(max(abs(winZ1) - 0.38, abs(p.y - winY1) - (winH + 0.02)), (wallX + 0.23) - ax);
    let dWinBack2 = max(max(abs(winZ2) - 0.30, abs(p.y - winY2) - 0.44), (wallX + 0.21) - ax);
    let dWinBack = min(dWinBack1, dWinBack2);

    let barrelRib = 0.024 * abs(sin(pzLin * (48.0 * TAU / PERIOD_Z)));
    let dHood = sdBox(vec3f(ax - (wallX - 0.06), p.y - (2.76 + barrelRib), doorZ), vec3f(0.32, 0.09, 0.96));
    let dRoofEave = sdBox(vec3f(ax - (wallX + 0.08), p.y - (wallH + 0.06 + barrelRib), 0.0), vec3f(0.38, 0.11, 10.0));
    let dWinHood = sdBox(vec3f(ax - (wallX - 0.04), p.y - (winY1 + winH + 0.08 + barrelRib * 0.7), winZ1), vec3f(0.22, 0.065, 0.46));

    let potZ = doorZ + 1.08;
    let pq = vec3f(ax - (wallX - 0.28), p.y - 0.26, potZ);
    let potBulge = 0.175 + 0.075 * sin(sat(p.y / 0.52) * PI * 0.82);
    let dPot = max(length(pq.xz) - potBulge, abs(pq.y) - 0.26);
    let dTerra = min(min(min(dHood, dRoofEave), dWinHood), dPot);

    let lZ = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let wireArc = 4.24 - 0.15 * (1.0 - sq(dx / 2.0));
    let dWire = max(length(vec2f(p.y - wireArc, lZ)) - 0.015, ax - (wallX + 0.12));
    let dBracketArm = sdBox(vec3f(ax - (wallX - 0.22), p.y - 4.22, lZ), vec3f(0.28, 0.025, 0.022));
    let dBracketBrace = max(abs((ax - (wallX - 0.36)) + (p.y - 3.92) * 0.85) - 0.022, max(abs(lZ) - 0.020, max(3.75 - p.y, max(p.y - 4.24, (wallX - 0.42) - ax))));
    let dConduit = length(vec2f(ax - (wallX - 0.03), p.y - 3.06)) - 0.016;
    let dIron = min(min(dWinBack, dWire), min(min(dBracketArm, dBracketBrace), dConduit));

    var best = vec2f(dWall, 1.0);
    if (dDoor < best.x) { best = vec2f(dDoor, 2.0); }
    if (dIron < best.x) { best = vec2f(dIron, 4.0); }
    if (dTerra < best.x) { best = vec2f(dTerra, 3.0); }
    return best;
}

struct HitRes {
    hit: bool,
    t: f32,
    col: vec3f,
};

fn traceStarLanterns(eye : vec3f, ray : vec3f, tMax : f32, zScroll : f32, t : f32) -> HitRes {
    var out = HitRes(false, tMax, vec3f(0.0));
    if (ray.z < 0.04) { return out; }

    let lBoost = 0.35 + 1.15 * sat(uniforms.lanterns);
    let pzStart = eye.z + zScroll;
    let k0 = floor(pzStart / BAY_Z);

    for (var k = 0; k < 6; k++) {
        let idx = k0 + f32(k);
        let lz = (idx + 0.5) * BAY_Z - zScroll;
        if (lz < eye.z + 0.8 || lz > 34.0) { continue; }
        let idMod = wrapMod(idx, 4.0);
        let sideOff = select(0.34, -0.34, wrapMod(idMod, 2.0) < 0.5);
        let swayX = 0.04 * sin(t + idMod * 1.57);
        let c = vec3f(alleyCenterX(lz + zScroll) + sideOff + swayX, 3.22 + 0.18 * sin(idMod * 1.9), lz);

        let oc = eye - c;
        let qb = dot(oc, ray);
        let qc = dot(oc, oc) - 0.45 * 0.45;
        let disc = qb * qb - qc;
        if (disc < 0.0) { continue; }
        let sqD = sqrt(disc);
        let tNear = max(0.35, -qb - sqD);
        let tFar = min(out.t, -qb + sqD);
        if (tNear >= tFar) { continue; }

        var tm = tNear;
        for (var st = 0; st < 22; st++) {
            if (tm > tFar) { break; }
            let p = eye + ray * tm;
            var q = p - c;
            let rot = t * 0.5 + idMod * 1.1;
            let cr = cos(rot);
            let sr = sin(rot);
            q = vec3f(q.x * cr - q.z * sr, q.y, q.x * sr + q.z * cr);

            let r = length(q);
            let aq = abs(q) / max(0.001, r);
            let axisSpikes = pow(max(aq.x, max(aq.y, aq.z)), 8.5);
            let diagSpikes = pow(sat((aq.x + aq.y + aq.z) * 0.57735), 9.5);
            let starR = 0.11 + 0.30 * max(axisSpikes, diagSpikes);
            let dStar = (r - starR) * 0.44;
            let dChain = max(length(q.xz) - 0.012, max(-q.y, q.y - 1.02));
            let d = min(dStar, dChain);
            if (d < 0.006) {
                out.t = tm;
                out.hit = true;
                if (dChain < dStar) {
                    out.col = vec3f(0.020, 0.016, 0.012);
                } else {
                    let ribA = min(min(abs(aq.x - aq.y), abs(aq.y - aq.z)), abs(aq.x - aq.z));
                    let ribB = min(aq.x, min(aq.y, aq.z));
                    let bronzeFrame = 1.0 - smoothstep(0.055, 0.105, min(ribA, ribB * 1.15));
                    let lace = 0.5 + 0.5 * sin(atan2(q.z, q.x) * 26.0) * cos(q.y * 62.0);
                    let glassHole = smoothstep(0.30, 0.76, lace) * (1.0 - bronzeFrame * 0.96);
                    let coreGlow = exp(-r * 7.5);
                    let flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 2.1);
                    let darkBrass = vec3f(0.042, 0.022, 0.008);
                    let warmGlass = mix(vec3f(1.55, 0.78, 0.16), vec3f(2.55, 1.85, 0.82), sat(coreGlow * 1.1 + glassHole * 0.30)) * lBoost * flick;
                    out.col = mix(darkBrass, warmGlass, sat(0.10 + 0.85 * glassHole + coreGlow * 0.48) * (1.0 - bronzeFrame * 0.82));
                }
                break;
            }
            tm += max(0.009, d);
        }
    }
    return out;
}

fn tracePottedFerns(eye : vec3f, ray : vec3f, tMax : f32, zScroll : f32, t : f32) -> HitRes {
    var out = HitRes(false, tMax, vec3f(0.0));
    if (ray.z < 0.05) { return out; }

    let fBoost = 0.55 + 0.85 * sat(uniforms.foliage);
    let pzStart = eye.z + zScroll;
    let k0 = floor(pzStart / BAY_Z);

    for (var k = 0; k < 5; k++) {
        let idx = k0 + f32(k);
        let bMod = wrapMod(idx, 4.0);
        for (var s = 0; s < 2; s++) {
            let side = select(1.0, -1.0, s == 0);
            let fzBase = (idx + 0.5) * BAY_Z + side * 0.35 - 1.08 - zScroll;
            if (fzBase < eye.z + 0.5 || fzBase > 25.0) { continue; }
            for (var l = 0; l < 2; l++) {
                let fl = f32(l);
                let fz = fzBase + (fl - 0.5) * 0.14;
                let ft = (fz - eye.z) / ray.z;
                if (ft <= 0.4 || ft >= out.t) { continue; }

                let lpz = fz + zScroll;
                let wallX = alleyWallX(lpz);
                let fx = alleyCenterX(lpz) + side * (wallX - 0.28);
                let hp = eye + ray * ft;
                let q = vec2f(hp.x - fx, hp.y - (0.50 + 0.04 * fl));
                let droopY = q.y + 0.35 * q.x * q.x;
                let qd = vec2f(q.x, droopY);
                let r = length(qd);
                if (r > 0.52 || q.y < -0.10) { continue; }

                let ang = atan2(qd.y + 0.14, qd.x);
                let sway = 0.042 * sin(t + bMod * 1.9 + side + fl * 1.4);
                let fan = smoothstep(-0.14, 0.34, qd.y + 0.14);
                let f1 = pow(sat(0.5 + 0.5 * cos((ang + sway + fl * 0.45) * 18.0)), 1.65);
                let f2 = pow(sat(0.5 + 0.5 * sin((ang - sway * 0.8 + fl * 0.7) * 11.0 + 1.1)), 1.75);
                let radLim = (0.14 + 0.34 * max(f1, f2 * 0.88)) * fan;
                if (r < radLim) {
                    let uR = sat(r / max(0.05, radLim));
                    let pinna = 0.62 + 0.38 * sin(uR * 28.0 + ang * 18.0);
                    let leafCol = mix(vec3f(0.008, 0.032, 0.008), vec3f(0.088, 0.185, 0.034), uR * pinna) * fBoost * (0.82 + 0.24 * fl);
                    let lit = vec3f(0.14, 0.24, 0.42) * sat(uniforms.twilight) + evalStarLanternLights(hp, vec3f(-side * 0.5, 0.85, 0.0), zScroll, t) * 0.62;
                    out.t = ft;
                    out.col = leafCol * lit;
                    out.hit = true;
                }
            }
        }
    }
    return out;
}

fn shadeMedinaWall(p : vec3f, n : vec3f, matId : f32, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let tw = 0.52 + 0.72 * sat(uniforms.twilight);
    let cob = 0.55 + 0.65 * sat(uniforms.cobalt);

    let plasterMacro = fbm3Z(vec2f(p.y * 1.8, pzLin * 1.5), 36.0);
    let plasterFine = noise2Z(vec2f(p.y * 7.5 + p.x * 3.0, pzLin * 6.0), 144.0);
    let grit = noise2Z(vec2f(p.y * 18.0, pzLin * 12.0), 288.0);
    let flakeEdge = abs(plasterMacro - 0.54);

    let bumpN = normalize(n + vec3f(0.0, (plasterFine - 0.5) * 0.24 + (grit - 0.5) * 0.15, (plasterMacro - 0.5) * 0.22 + (grit - 0.5) * 0.14));

    var albedo = vec3f(0.15);
    var emissive = vec3f(0.0);
    if (matId < 1.5) {
        let dadoEdge = 1.68 + (plasterMacro - 0.5) * 0.74 + (plasterFine - 0.5) * 0.24;
        let dado = 1.0 - smoothstep(dadoEdge - 0.22, dadoEdge + 0.35, p.y);
        let peel = smoothstep(0.55, 0.74, plasterMacro * 0.68 + plasterFine * 0.32);
        let chipLine = 1.0 - smoothstep(0.015, 0.055, flakeEdge);

        let deepCobalt = vec3f(0.052, 0.140, 0.42) * cob;
        let powderPeriwinkle = vec3f(0.24, 0.35, 0.58) * cob;
        let paleLimestone = vec3f(0.36, 0.40, 0.45);
        var wall = mix(powderPeriwinkle, deepCobalt, dado * 0.88);
        wall = mix(wall, paleLimestone, peel * 0.58);
        wall *= (0.76 + 0.34 * grit) * (1.0 - chipLine * 0.24);
        let dampBase = 1.0 - smoothstep(0.0, 0.52, p.y);
        wall *= mix(1.0, 0.58, dampBase * 0.78);
        albedo = wall;
    } else if (matId < 2.5) {
        let plank = 1.0 - smoothstep(0.018, 0.065, abs(fract(pzLin * (92.0 / PERIOD_Z)) - 0.5));
        let rail = 1.0 - smoothstep(0.04, 0.10, abs(fract(p.y * 1.15) - 0.5));
        let woodGrain = noise2Z(vec2f(p.y * 2.5, pzLin * 16.0), 384.0);
        let darkCedar = vec3f(0.032, 0.016, 0.008);
        let warmWalnut = vec3f(0.118, 0.064, 0.028);
        albedo = mix(darkCedar, warmWalnut, sat(woodGrain * 0.65 + plasterFine * 0.35)) * (1.0 - 0.48 * plank) * (0.82 + 0.25 * rail);
    } else if (matId < 3.5) {
        let rib = 0.5 + 0.5 * sin(pzLin * (48.0 * TAU / PERIOD_Z));
        let clayDark = vec3f(0.105, 0.042, 0.022);
        let clayWarm = vec3f(0.24, 0.100, 0.050);
        albedo = mix(clayDark, clayWarm, sat(plasterMacro * 0.55 + rib * 0.30 + grit * 0.15));
        albedo *= mix(0.55, 1.0, smoothstep(0.0, 0.16, p.y));
    } else {
        let grZ = abs(fract(pzLin * 5.0) - 0.5);
        let grY = abs(fract(p.y * 5.0) - 0.5);
        let bar = sat(step(grZ, 0.11) + step(grY, 0.11));
        let wx = alleyWallX(pzLin);
        let isWin = smoothstep(wx + 0.14, wx + 0.22, abs(p.x - alleyCenterX(pzLin)));
        let bayMod = wrapMod(floor(pzLin / BAY_Z), 4.0);
        let sideSeed = select(1.0, 7.0, p.x > alleyCenterX(pzLin));
        let roomLit = step(0.45, hash21(vec2f(bayMod * 3.0 + sideSeed, floor(p.y * 0.5))));
        albedo = mix(vec3f(0.010, 0.018, 0.036), vec3f(0.022, 0.024, 0.028), bar);
        emissive = vec3f(0.82, 0.46, 0.16) * isWin * (1.0 - bar) * roomLit * sat(uniforms.lanterns) * 0.65;
    }

    let wallX = alleyWallX(pzLin);
    let recessAO = 1.0 - smoothstep(wallX + 0.04, wallX + 0.34, abs(p.x - alleyCenterX(pzLin))) * 0.48;
    let eaveAO = 1.0 - 0.32 * exp(-abs(p.y - 2.66) * 8.0);
    let skyAmb = mix(vec3f(0.052, 0.115, 0.26), vec3f(0.19, 0.33, 0.60), sat(bumpN.y * 0.5 + 0.5)) * tw;
    let lLit = evalStarLanternLights(p, bumpN, zScroll, t);
    return albedo * recessAO * eaveAO * (skyAmb + lLit) + emissive;
}

fn shadeCobbles(p : vec3f, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let wet = sat(uniforms.wetness);
    let tw = 0.52 + 0.72 * sat(uniforms.twilight);

    let cx = alleyCenterX(pzLin);
    let relX = p.x - cx;
    let row = floor(pzLin * 3.0);
    let rowMod = wrapMod(row, 72.0);
    let rowOff = hash21(vec2f(rowMod, 19.7)) * 0.85;
    let warpU = (noise2Z(vec2f(relX * 2.5, pzLin * 2.0), 48.0) - 0.5) * 0.22;
    let chipN = noise2Z(vec2f(p.x * 18.0, pzLin * 16.0), 384.0);
    let cUV = vec2f(relX * 3.2 + rowOff + warpU, pzLin * 3.0 + (chipN - 0.5) * 0.08);
    let cF = fract(cUV) - vec2f(0.5);
    let cId = vec2f(floor(cUV.x), wrapMod(floor(cUV.y), 72.0));
    let ch = hash21(cId + vec2f(11.3, 27.9));
    let ch2 = hash21(cId + vec2f(43.1, 7.3));

    let edgeDist = max(abs(cF.x) + (chipN - 0.5) * 0.07, abs(cF.y) + (chipN - 0.5) * 0.07);
    let roundCorner = length(max(abs(cF) - vec2f(0.28), vec2f(0.0)));
    let joint = sat(smoothstep(0.36, 0.47, edgeDist) + smoothstep(0.08, 0.16, roundCorner));
    let stoneTex = fbm3Z(vec2f(p.x * 5.0, pzLin * 4.0), 96.0);
    let grit = noise2Z(vec2f(p.x * 16.0, pzLin * 12.0), 288.0);

    let stoneCool = vec3f(0.032, 0.036, 0.044);
    let stoneWarm = vec3f(0.118, 0.112, 0.116);
    var cobCol = mix(stoneCool, stoneWarm, sat(0.18 + 0.52 * ch + 0.24 * (stoneTex - 0.5) + 0.12 * ch2)) * (0.78 + 0.38 * grit);
    cobCol = mix(cobCol, vec3f(0.010, 0.013, 0.018), joint * 0.90);

    let lx = abs(relX);
    let wallX = alleyWallX(pzLin);
    cobCol = mix(cobCol, vec3f(0.055, 0.135, 0.34) * sat(uniforms.cobalt), smoothstep(1.30, 1.92, lx) * 0.54);
    let wallAO = 1.0 - smoothstep(wallX - 0.45, wallX, lx) * 0.46;

    let side = select(-1.0, 1.0, relX >= 0.0);
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let potZ = (bz - side * 0.35) + 1.08;
    let potDist = length(vec2f(lx - (wallX - 0.28), potZ));
    let potAO = 1.0 - 0.65 * exp(-sq(potDist * 3.2));

    let n = normalize(vec3f(cF.x * 0.24 + (stoneTex - 0.5) * 0.14 + (chipN - 0.5) * 0.08, 1.0, cF.y * 0.24 + (ch - 0.5) * 0.14));
    let skyAmb = vec3f(0.12, 0.22, 0.43) * tw;
    let lLit = evalStarLanternLights(p, n, zScroll, t) * 0.94;
    var col = cobCol * wallAO * potAO * (skyAmb + lLit);

    let centerWear = 1.0 - smoothstep(0.25, 1.35, lx);
    let puddle = sat(wet * (0.36 + 0.64 * smoothstep(0.24, 0.72, stoneTex + centerWear * 0.22)) * (1.0 - joint * 0.74));
    if (puddle > 0.05) {
        var bounce = reflect(ray, n);
        bounce.y = max(0.02, bounce.y);
        bounce = normalize(bounce);
        var rCol = evalMedinaSky(bounce, t) * 0.55;
        var lSpec = 0.0;
        let k0 = floor(pzLin / BAY_Z);
        for (var k = 0; k <= 3; k++) {
            let idx = k0 + f32(k);
            let lz = (idx + 0.5) * BAY_Z - zScroll;
            let dz = lz - p.z;
            if (dz <= 0.2 || dz > 22.0) { continue; }
            let sFade = smoothstep(0.2, 2.0, dz) * (1.0 - smoothstep(15.0, 21.5, dz));
            let idMod = wrapMod(idx, 4.0);
            let sideOff = select(0.34, -0.34, wrapMod(idMod, 2.0) < 0.5);
            let toL = normalize(vec3f(alleyCenterX(lz + zScroll) + sideOff, 3.22, lz) - p);
            lSpec += pow(sat(dot(bounce, toL)), 34.0) * sFade / (1.0 + 0.025 * sq(dz));
        }
        rCol += vec3f(3.2, 1.95, 0.65) * lSpec * (0.35 + 1.15 * sat(uniforms.lanterns)) * 0.96;
        let fres = mix(0.14, 0.84, pow(1.0 - sat(dot(n, -ray)), 2.8)) * puddle;
        col = mix(col, rCol, fres);
    }
    return col;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.stroll) - 0.5) * 0.78 + 0.055 * sin(t);
    let eye = vec3f(alleyCenterX(zScroll) + swayX, 1.50 + (sat(uniforms.altitude) - 0.5) * 0.52 + 0.022 * sin(2.0 * t), 0.0);
    let lookAt = vec3f(alleyCenterX(zScroll + 13.0) + swayX * 0.22, 1.92 + (sat(uniforms.altitude) - 0.5) * 0.25, 13.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.86 + right * uv.x + up * uv.y);

    var floorT = 40.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        floorT = -eye.y / ray.y;
    }

    let maxT = min(floorT + 0.05, 38.0);
    var bestT = maxT;
    var hitWall = false;
    var hp = eye;
    var matId = 1.0;

    var tm = 0.22;
    for (var i = 0; i < 84; i++) {
        if (tm >= maxT) { break; }
        let p = eye + ray * tm;
        if (p.y > 7.8 && ray.y > 0.0) { break; }
        let resM = mapMedina(p, zScroll);
        let hitEps = 0.007 + 0.0018 * tm;
        if (resM.x < hitEps) {
            bestT = tm;
            hp = p;
            matId = resM.y;
            hitWall = true;
            break;
        }
        tm += max(0.022 + 0.004 * tm, resM.x * 0.68);
    }

    let skyCol = evalMedinaSky(ray, t);
    var col = skyCol;
    var depth = 40.0;
    if (hitWall) {
        depth = bestT;
        let e = 0.014;
        let d0 = mapMedina(hp, zScroll).x;
        let n = normalize(vec3f(
            mapMedina(hp + vec3f(e, 0.0, 0.0), zScroll).x - d0,
            mapMedina(hp + vec3f(0.0, e, 0.0), zScroll).x - d0,
            mapMedina(hp + vec3f(0.0, 0.0, e), zScroll).x - d0
        ) + vec3f(1e-6));
        col = shadeMedinaWall(hp, n, matId, ray, zScroll, t);
    } else if (floorT < 38.0) {
        depth = floorT;
        col = shadeCobbles(eye + ray * floorT, ray, zScroll, t);
    }

    let fh = tracePottedFerns(eye, ray, depth, zScroll, t);
    if (fh.hit) {
        depth = fh.t;
        col = fh.col;
    }

    let lh = traceStarLanterns(eye, ray, depth, zScroll, t);
    if (lh.hit) {
        depth = lh.t;
        col = lh.col;
    }

    if (depth < 37.5) {
        let fog = 1.0 - exp(-max(0.0, depth - 5.5) * 0.032);
        let farHorizon = smoothstep(23.0, 35.0, depth);
        let fogCol = mix(vec3f(0.042, 0.088, 0.205) * (0.52 + 0.72 * sat(uniforms.twilight)), vec3f(0.22, 0.14, 0.08) * sat(uniforms.lanterns), 0.22);
        let farCol = mix(fogCol, skyCol, smoothstep(28.0, 35.5, depth));
        col = mix(col, farCol, sat(max(fog * 0.76, farHorizon)));
    }

    if (ray.z > 0.12) {
        let lBoost = 0.35 + 1.15 * sat(uniforms.lanterns);
        let k0 = floor((eye.z + zScroll) / BAY_Z);
        for (var k = 0; k < 6; k++) {
            let idx = k0 + f32(k);
            let lz = (idx + 0.5) * BAY_Z - zScroll;
            let dz = lz - eye.z;
            if (dz <= 0.6 || dz > 30.0) { continue; }
            let hFade = smoothstep(0.6, 2.2, dz) * (1.0 - smoothstep(22.0, 29.5, dz));
            let idMod = wrapMod(idx, 4.0);
            let sideOff = select(0.34, -0.34, wrapMod(idMod, 2.0) < 0.5);
            let toL = vec3f(alleyCenterX(lz + zScroll) + sideOff, 3.22 + 0.18 * sin(idMod * 1.9), lz) - eye;
            let lDist = length(toL);
            if (lDist > depth + 0.45) { continue; }
            let angDist = length(ray - toL / max(0.01, lDist)) * lDist;
            let vis = smoothstep(lDist - 0.55, lDist + 0.15, depth);
            let halo = exp(-angDist * 4.2) * 0.24 + exp(-angDist * 1.3) * 0.06;
            col += vec3f(2.4, 1.45, 0.45) * lBoost * halo * vis * hFade / (1.0 + 0.025 * lDist * lDist);
        }
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    sway: f32,
    altitude: f32,
    lanterns: f32,
    sunbeams: f32,
    brass: f32,
    incense: f32,
    glaze: f32,
    _pad0: f32,
};
@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;
const BAY_Z : f32 = 4.0;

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

fn evalSoukLights(p : vec3f, n : vec3f, zScroll : f32, t : f32) -> vec3f {
    let lBoost = 0.35 + 1.15 * sat(uniforms.lanterns);
    let pzLin = p.z + zScroll;
    let lStep = 4.0;
    let k0 = floor(pzLin / lStep);
    var acc = vec3f(0.0);
    let sideSign = select(-1.0, 1.0, p.x >= 0.0);

    for (var k : i32 = -1; k <= 1; k = k + 1) {
        let idx = k0 + f32(k);
        let lz = (idx + 0.5) * lStep - zScroll;
        let idMod = wrapMod(idx, 6.0);
        let flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 1.7);
        let dFade = 1.0 - smoothstep(4.2, 5.8, abs(lz - p.z));

        let toC = vec3f(0.0, 3.60, lz) - p;
        let d2 = dot(toC, toC);
        let diff = 0.22 + 0.78 * sat(dot(n, toC / max(0.08, sqrt(d2))));
        acc += vec3f(2.35, 1.44, 0.48) * lBoost * flick * diff * dFade / (1.55 + 0.55 * d2);

        let toS = vec3f(sideSign * 3.55, 2.20, lz) - p;
        let sd2 = dot(toS, toS);
        let sDiff = 0.20 + 0.80 * sat(dot(n, toS / max(0.08, sqrt(sd2))));
        acc += vec3f(1.85, 0.96, 0.30) * lBoost * sDiff * dFade / (2.0 + 0.50 * sd2);
    }
    return acc;
}

fn evalSkylightRoof(p : vec3f, zScroll : f32) -> vec3f {
    let sb = 0.45 + 0.85 * sat(uniforms.sunbeams);
    let pzLin = p.z + zScroll;
    let ax = abs(p.x);
    let beamZ = abs(wrapMod(pzLin, 0.80) - 0.40);
    let crossBeam = 1.0 - smoothstep(0.055, 0.085, beamZ);
    let sideTimber = smoothstep(0.95, 1.24, ax);
    let slatSide = 1.0 - smoothstep(0.02, 0.05, abs(fract(pzLin * 6.0) - 0.5));

    let lat1 = abs(fract((p.x + pzLin) * 3.0) - 0.5);
    let lat2 = abs(fract((p.x - pzLin) * 3.0) - 0.5);
    let grill = max(1.0 - smoothstep(0.06, 0.17, lat1), 1.0 - smoothstep(0.06, 0.17, lat2));

    let woodMask = sat(max(max(crossBeam, sideTimber), grill * 0.88));
    let plank = noise2Z(vec2f(p.x * 6.0, pzLin * 2.0), 48.0);
    let cedar = mix(vec3f(0.028, 0.016, 0.009), vec3f(0.088, 0.052, 0.028), plank) * (1.0 - sideTimber * slatSide * 0.35);
    let brightSky = vec3f(1.18, 1.05, 0.82) * sb;
    return mix(brightSky, cedar, woodMask);
}

fn mapSouk(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let ax = abs(p.x);
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;

    let dOuterWall = 4.38 - ax;
    let dPierWall = 2.74 - ax;

    let archBaseY = 2.58;
    let archW = 1.38;
    let dy = max(0.0, p.y - archBaseY);
    let archHalfW = archW * sqrt(max(0.0, 1.0 - sq(dy / 1.56))) - 0.12 * sq(sat(dy / 1.56));
    let inArch = max(abs(bz) - max(0.02, archHalfW), p.y - 4.18);
    let dArcade = max(dPierWall, -inArch);
    let dPlinth = max(2.60 - ax, max(abs(bz) - 2.0, max(p.y - 0.50, 1.40 - abs(bz))));
    let dCornice = max(2.64 - ax, max(abs(p.y - 2.56) - 0.06, 1.36 - abs(bz)));
    let dPlaster = min(min(min(dOuterWall, dArcade), dPlinth), dCornice);

    let dRoof = 5.38 - p.y;
    let dShutter = max(4.22 - ax, max(0.30 - p.y, p.y - 4.05));
    let shelfStep = 0.72;
    let shelfIdx = floor((p.y - 0.36) / shelfStep);
    let shelfTop = (shelfIdx + 1.0) * shelfStep;
    let shelfSlab = abs(p.y - (shelfTop - 0.03)) - 0.03;
    let dShelves = max(max(3.48 - ax, ax - 4.20), max(shelfSlab, max(0.64 - p.y, p.y - 2.94)));
    let dWood = min(min(dRoof, dShutter), dShelves);

    var dBrass = 1e4;
    if (ax > 2.30 && ax < 4.22 && p.y > 0.0 && p.y < 3.45) {
        if (abs(bz) > 1.12 && ax < 3.10) {
            let tz = abs(bz) - 1.58;
            let trayRow = floor((p.y - 0.72) / 0.56);
            let ty = (p.y - 0.72) - (trayRow + 0.5) * 0.56;
            if (trayRow >= 0.0 && trayRow <= 2.0) {
                let bId = wrapMod(floor(pzLin / BAY_Z), 6.0);
                let hR = hash21(vec2f(bId * 3.0 + trayRow, 13.7));
                let radTray = 0.17 + 0.06 * hR;
                let r2d = length(vec2f(tz + (hR - 0.5) * 0.10, ty));
                let uR = sat(r2d / max(0.05, radTray));
                let profileX = 2.69 - 0.036 * (1.0 - sq(uR)) - 0.024 * exp(-sq((uR - 0.88) * 9.0));
                let dDisc = max(abs(ax - profileX) - 0.020, r2d - radTray);
                dBrass = min(dBrass, dDisc);
            }
            let lr2d = length(vec2f(tz, p.y - 0.34));
            let luR = sat(lr2d / 0.32);
            let leanX = 2.52 + 0.055 * (p.y - 0.34) - 0.040 * (1.0 - sq(luR)) - 0.022 * exp(-sq((luR - 0.90) * 9.0));
            let dLean = max(abs(ax - leanX) - 0.024, lr2d - 0.32);
            dBrass = min(dBrass, dLean);
        }
        if (ax > 3.35 && abs(bz) < 1.18 && p.y > 0.70 && p.y < 3.42) {
            let uCellZ = floor(pzLin * 2.0);
            let uz = fract(pzLin * 2.0) - 0.5;
            let uShelf = floor((p.y - 0.72) / shelfStep);
            let uBaseY = 0.72 + uShelf * shelfStep;
            let uy = p.y - uBaseY;
            if (uShelf >= 0.0 && uShelf <= 3.0 && uy >= 0.0 && uy < 0.62) {
                let uHash = hash21(vec2f(wrapMod(uCellZ, 48.0), uShelf * 7.1 + 19.0));
                let urnH = 0.30 + 0.22 * uHash;
                let uFrac = sat(uy / urnH);
                let belly = sin(uFrac * PI) * (0.095 + 0.045 * uHash);
                let neck = exp(-sq((uFrac - 0.78) * 5.0)) * 0.032 + smoothstep(0.84, 1.0, uFrac) * 0.042;
                let urnR = max(0.032, 0.038 + belly - neck * 0.4 + smoothstep(0.88, 1.0, uFrac) * 0.028);
                let uAx = 3.74 + (uHash - 0.5) * 0.22;
                let dUrn = max(length(vec2f(ax - uAx, uz * 0.48)) - urnR, max(-uy, uy - urnH));
                dBrass = min(dBrass, dUrn);
            }
        }
    }

    var best = vec2f(dPlaster, 1.0);
    if (dWood < best.x) { best = vec2f(dWood, 2.0); }
    if (dBrass < best.x) { best = vec2f(dBrass, 3.0); }
    return best;
}

struct LanternHit {
    hit : bool,
    t : f32,
    col : vec3f,
};

fn traceSoukLanterns(eye : vec3f, ray : vec3f, tMax : f32, zScroll : f32, t : f32) -> LanternHit {
    var outT = tMax;
    var outCol = vec3f(0.0);
    if (ray.z < 0.05) { return LanternHit(false, outT, outCol); }

    let lBoost = 0.40 + 1.20 * sat(uniforms.lanterns);
    let bPolish = 0.50 + 0.85 * sat(uniforms.brass);
    let lStep = 2.0;
    let pzStart = eye.z + zScroll;
    let k0 = floor(pzStart / lStep);
    var hit = false;

    for (var k : i32 = 0; k < 14; k = k + 1) {
        let idx = k0 + f32(k);
        let lz = (idx + 0.5) * lStep - zScroll;
        let dz = lz - eye.z;
        if (dz < 0.9 || dz > 28.0) { continue; }
        let approxT = dz / ray.z;
        if (approxT >= outT) { break; }

        let idMod = wrapMod(idx, 12.0);
        let isEven = step(0.5, fract(idMod * 0.5 + 0.25));

        for (var s : i32 = -1; s <= 1; s = s + 1) {
            if (s == 0 && isEven < 0.5) { continue; }
            let fs = f32(s);
            let h1 = hash21(vec2f(idMod * 5.3 + fs * 7.1, 17.3));
            let swayX = 0.028 * sin(t + idMod * 1.1 + fs * 1.7);
            let lx = fs * (1.16 + 0.62 * isEven) + swayX;
            let ly = select(3.85 + 0.34 * (h1 - 0.5) + 0.18 * isEven, 3.55 + 0.16 * sin(idMod * 1.3), s == 0);
            let c = vec3f(lx, ly, lz);

            let ocChain = eye.xz - c.xz;
            let qaC = dot(ray.xz, ray.xz);
            if (qaC > 1e-5) {
                let tC = -dot(ocChain, ray.xz) / qaC;
                if (tC > 0.8 && tC < outT) {
                    let hc = eye + ray * tC;
                    if (hc.y > ly + 0.18 && hc.y < 5.38 && length(hc.xz - c.xz) < 0.015) {
                        outT = tC;
                        outCol = vec3f(0.028, 0.020, 0.014);
                        hit = true;
                    }
                }
            }

            let isStar = (s != 0 && isEven > 0.5);
            let scale = select(select(vec3f(0.22, 0.23, 0.22), vec3f(0.27, 0.27, 0.27), isStar), vec3f(0.19, 0.32, 0.19), s == 0);
            let oc = (eye - c) / scale;
            let rdS = ray / scale;
            let qa = dot(rdS, rdS);
            let tMid = -dot(oc, rdS) / qa;
            if (tMid <= 0.4) { continue; }
            let perp = oc + rdS * tMid;
            let r2Perp = dot(perp, perp);
            if (r2Perp >= 1.0) { continue; }
            let ht = tMid - sqrt(1.0 - r2Perp) / sqrt(qa);
            if (ht <= 0.8 || ht >= outT) { continue; }

            let hp = eye + ray * ht;
            let loc = (hp - c) / scale;
            let n = normalize(loc / scale);

            if (isStar) {
                let r2 = length(loc.xy);
                let uxy = loc.xy / max(r2, 1e-4);
                let c2 = uxy.x * uxy.x - uxy.y * uxy.y;
                let s2 = 2.0 * uxy.x * uxy.y;
                let c4 = c2 * c2 - s2 * s2;
                let spike = 0.42 + 0.58 * pow(abs(c4), 2.2);
                if (r2 > spike) { continue; }
            }

            let rxz = length(loc.xz);
            let uxz = select(vec2f(1.0, 0.0), loc.xz / rxz, rxz > 1e-4);
            let c1 = uxz.x;
            let s1 = uxz.y;
            let c3 = c1 * (4.0 * c1 * c1 - 3.0);
            let s3 = s1 * (3.0 - 4.0 * s1 * s1);
            let c6 = c3 * c3 - s3 * s3;
            let s6 = 2.0 * s3 * c3;
            let s12 = 2.0 * s6 * c6;

            let flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 1.9 + fs * 1.3);
            let core = pow(sat(dot(n, -ray)), 0.85);
            let p1 = s12 * sin(loc.y * 16.0);
            let p2 = c6 * cos(loc.y * 9.0) - s6 * sin(loc.y * 9.0);
            let holes = smoothstep(0.46, 0.80, abs(p1) * 0.62 + abs(p2) * 0.44);
            let cap = smoothstep(0.56, 0.72, abs(loc.y));
            let eqBand = 1.0 - smoothstep(0.05, 0.14, abs(loc.y));
            let metalMask = sat(max(cap, eqBand * 0.85));
            let warmGlow = mix(vec3f(1.15, 0.48, 0.08), vec3f(1.85, 1.20, 0.42), core) * lBoost * flick;
            let darkBronze = mix(vec3f(0.032, 0.020, 0.008), vec3f(0.18, 0.115, 0.036), sat(core * 0.65 + 0.20)) * bPolish;
            let rimMetal = vec3f(0.32, 0.20, 0.06) * pow(1.0 - core, 2.2) * bPolish;
            var lCol = mix(darkBronze + rimMetal, warmGlow, holes * (1.0 - metalMask));
            if (s == 0 && abs(loc.y) < 0.56) {
                let rib = smoothstep(0.45, 0.78, abs(c3));
                let frameBand = max(rib, 1.0 - smoothstep(0.04, 0.10, abs(abs(loc.y) - 0.28)));
                lCol = mix(warmGlow * 0.88, darkBronze * 0.75 + rimMetal, frameBand);
            }

            outT = ht;
            outCol = lCol;
            hit = true;
        }
    }
    return LanternHit(hit, outT, outCol);
}

fn shadeSoukSurface(p : vec3f, n : vec3f, matId : f32, ray : vec3f, zScroll : f32, t : f32, isRefl : bool) -> vec3f {
    let pzLin = p.z + zScroll;
    let sb = 0.45 + 0.85 * sat(uniforms.sunbeams);
    let bPolish = 0.50 + 0.85 * sat(uniforms.brass);

    if (matId > 1.5 && matId < 2.5 && p.y > 5.15) {
        return evalSkylightRoof(p, zScroll);
    }

    let tex = select(fbm3Z(vec2f((p.x + p.y) * 2.5, pzLin * 2.5), 60.0), noise2Z(vec2f(p.y * 2.0, pzLin * 2.0), 48.0), isRefl);
    let fine = select(noise2Z(vec2f(p.y * 12.0 + p.x * 8.0, pzLin * 10.0), 240.0), 0.5, isRefl);
    let grit = select(noise2Z(vec2f(p.y * 24.0, pzLin * 16.0), 384.0), 0.5, isRefl);

    var albedo = vec3f(0.15);
    var specAmt = 0.06;
    if (matId < 1.5) {
        let terraDark = vec3f(0.14, 0.062, 0.044);
        let terraWarm = vec3f(0.32, 0.148, 0.098);
        var terra = mix(terraDark, terraWarm, sat(tex * 0.65 + fine * 0.35));
        let peel = smoothstep(0.62, 0.80, tex);
        terra = mix(terra, vec3f(0.28, 0.21, 0.15), peel * 0.52);
        let alcoveAO = 1.0 - smoothstep(2.78, 3.85, abs(p.x)) * 0.72;
        albedo = terra * alcoveAO * (0.82 + 0.32 * grit);
    } else if (matId < 2.5) {
        let slat = 0.5 + 0.5 * sin(p.y * 42.0);
        albedo = mix(vec3f(0.014, 0.008, 0.005), vec3f(0.048, 0.028, 0.015), slat * 0.55 + tex * 0.45);
    } else {
        let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
        let bId = wrapMod(floor(pzLin / BAY_Z), 6.0);
        let tz = abs(bz) - 1.58;
        let trayRow = floor((p.y - 0.72) / 0.56);
        var ty = (p.y - 0.72) - (trayRow + 0.5) * 0.56;
        if (p.y < 0.72) { ty = p.y - 0.34; }
        let patSeed = hash21(vec2f(bId * 3.0 + max(0.0, trayRow), floor(abs(p.x) * 2.0) + 13.7));
        let rT = length(vec2f(tz, ty));
        let ut = select(vec2f(1.0, 0.0), vec2f(tz, ty) / rT, rT > 1e-4);
        let tc3 = ut.x * (4.0 * ut.x * ut.x - 3.0);
        let ts3 = ut.y * (3.0 - 4.0 * ut.y * ut.y);
        let tc6 = tc3 * tc3 - ts3 * ts3;
        let ts6 = 2.0 * ts3 * tc3;
        let tc12 = tc6 * tc6 - ts6 * ts6;
        let ts12 = 2.0 * ts6 * tc6;
        let chased = 0.5 + 0.5 * sin(rT * 42.0 + ts12 * 1.2) * tc12;
        let rimBevel = smoothstep(0.14, 0.24, rT);
        let darkPatina = mix(vec3f(0.075, 0.045, 0.016), vec3f(0.125, 0.052, 0.022), patSeed);
        let burnishedGold = mix(vec3f(0.48, 0.33, 0.095), vec3f(0.52, 0.24, 0.088), smoothstep(0.45, 0.85, patSeed));
        albedo = mix(darkPatina, burnishedGold, sat(0.20 + 0.38 * chased + 0.22 * fine + 0.24 * rimBevel)) * bPolish;
        specAmt = (0.95 + 0.35 * rimBevel) * bPolish;
    }

    let slatPat = smoothstep(0.32, 0.72, sin(pzLin * (20.0 * TAU / PERIOD_Z) + p.y * 3.2) * cos(pzLin * (15.0 * TAU / PERIOD_Z) - p.y * 1.8));
    let leftSun = (1.0 - smoothstep(-3.0, -2.4, p.x)) * smoothstep(0.6, 3.8, p.y) * sat(dot(n, normalize(vec3f(0.72, 0.62, -0.32)))) * slatPat;
    let directSun = vec3f(2.25, 1.62, 0.88) * leftSun * sb * 0.95;

    let amb = vec3f(0.11, 0.075, 0.052) * (0.42 + 0.58 * sat(n.y * 0.5 + 0.5));
    let lLit = evalSoukLights(p, n, zScroll, t);
    var col = albedo * (amb + lLit + directSun);

    if (!isRefl && specAmt > 0.1) {
        let refl = reflect(ray, n);
        let sp1 = pow(sat(dot(refl, normalize(vec3f(0.18, 0.88, -0.42)))), 30.0) * specAmt;
        let sp2 = pow(sat(dot(refl, normalize(vec3f(-0.32, 0.65, -0.68)))), 18.0) * specAmt * 0.72;
        let skySheen = pow(sat(refl.y), 3.0) * specAmt * 0.28;
        col += vec3f(1.65, 1.15, 0.42) * (sp1 + sp2) * (0.45 + 0.65 * sat(uniforms.lanterns)) + vec3f(0.95, 0.84, 0.62) * skySheen * sb;
    }
    return col;
}

struct WorldHit {
    col : vec3f,
    dist : f32,
};

fn traceSoukWorld(eye : vec3f, ray : vec3f, maxT : f32, zScroll : f32, t : f32, isRefl : bool) -> WorldHit {
    var hitDist = maxT;
    var tm = select(0.28, 0.16, isRefl);
    let maxSteps = select(52, 24, isRefl);
    var hitSolid = false;
    var hp = eye;
    var matId = 1.0;

    for (var i : i32 = 0; i < 52; i = i + 1) {
        if (i >= maxSteps || tm >= maxT) { break; }
        let p = eye + ray * tm;
        let res = mapSouk(p, zScroll);
        if (res.x < 0.012 + 0.0012 * tm) {
            hitDist = tm;
            hp = p;
            matId = res.y;
            hitSolid = true;
            break;
        }
        tm += max(0.028, res.x * 0.78);
    }

    var col = vec3f(0.055, 0.038, 0.028);
    if (hitSolid) {
        let e = select(0.016, 0.028, isRefl);
        let d0 = mapSouk(hp, zScroll).x;
        let n = normalize(vec3f(
            mapSouk(hp + vec3f(e, 0.0, 0.0), zScroll).x - d0,
            mapSouk(hp + vec3f(0.0, e, 0.0), zScroll).x - d0,
            mapSouk(hp + vec3f(0.0, 0.0, e), zScroll).x - d0
        ) + vec3f(1e-6));
        col = shadeSoukSurface(hp, n, matId, ray, zScroll, t, isRefl);
    }

    let lHit = traceSoukLanterns(eye, ray, hitDist, zScroll, t);
    if (lHit.hit) {
        hitDist = lHit.t;
        col = lHit.col;
    }
    return WorldHit(col, hitDist);
}

fn shadeZelligeFloor(p : vec3f, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let glz = sat(uniforms.glaze);
    let sb = 0.45 + 0.85 * sat(uniforms.sunbeams);
    let lBoost = 0.40 + 1.20 * sat(uniforms.lanterns);

    let tileUV = vec2f(p.x * 4.0, pzLin * 4.0);
    let tCell = vec2f(floor(tileUV.x), wrapMod(floor(tileUV.y), 96.0));
    let tFrac = fract(tileUV);
    let hTile = hash21(tCell + vec2f(11.3, 29.7));
    let hTilt = hash21(tCell + vec2f(37.1, 7.3));
    let grout = (1.0 - smoothstep(0.025, 0.085, min(tFrac.x, 1.0 - tFrac.x))) + (1.0 - smoothstep(0.025, 0.085, min(tFrac.y, 1.0 - tFrac.y)));

    let tealTile = mix(vec3f(0.036, 0.125, 0.132), vec3f(0.105, 0.255, 0.232), hTile);
    let ochreTile = mix(vec3f(0.22, 0.155, 0.095), vec3f(0.30, 0.215, 0.125), hTilt);
    let isOchre = smoothstep(0.72, 0.80, hash21(tCell + vec2f(53.0, 19.0)));
    var tileCol = mix(tealTile, ochreTile, isOchre);
    tileCol = mix(tileCol, vec3f(0.038, 0.032, 0.026), sat(grout * 0.82));

    let wn = normalize(vec3f((hTile - 0.5) * 0.11 * glz, 1.0, (hTilt - 0.5) * 0.11 * glz));
    let amb = vec3f(0.13, 0.10, 0.080);
    let lLit = evalSoukLights(p, wn, zScroll, t);

    let slatSpot = smoothstep(0.30, 0.78, sin(pzLin * (12.0 * TAU / PERIOD_Z) + p.x * 1.4)) * exp(-sq((p.x + 0.65) * 0.85));
    let sunPatch = vec3f(2.05, 1.52, 0.85) * slatSpot * sb * 0.68;
    let col = tileCol * (amb + lLit + sunPatch);

    var bounce = reflect(ray, wn);
    bounce.y = max(0.02, bounce.y);
    bounce = normalize(bounce);

    let rHit = traceSoukWorld(p + vec3f(0.0, 0.02, 0.0), bounce, 24.0, zScroll, t, true);
    var reflCol = rHit.col;

    let k0 = floor(pzLin / 4.0);
    var glint = vec3f(0.0);
    for (var k : i32 = 0; k <= 3; k = k + 1) {
        let idx = k0 + f32(k);
        let lz = (idx + 0.5) * 4.0 - zScroll;
        let dz = lz - p.z;
        if (dz <= 0.3 || dz > 15.5) { continue; }
        let gFade = smoothstep(0.3, 1.8, dz) * (1.0 - smoothstep(10.5, 15.0, dz));
        let toL = normalize(vec3f(0.0, 3.55, lz) - p);
        let g = pow(sat(dot(bounce, toL)), 42.0) * gFade / (1.0 + 0.045 * sq(dz));
        glint += vec3f(3.0, 1.88, 0.58) * g;
    }
    reflCol = reflCol * 0.52 + glint * lBoost * 0.68;

    let fres = mix(0.10, 0.68, pow(1.0 - sat(dot(wn, -ray)), 2.8)) * (0.35 + 0.65 * glz) * (1.0 - sat(grout * 0.75));
    return mix(col, reflCol, fres);
}

fn applySoukAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32) -> vec3f {
    let sb = sat(uniforms.sunbeams);
    let inc = sat(uniforms.incense);

    let fog = 1.0 - exp(-max(0.0, min(depth, 30.0) - 4.5) * (0.024 + 0.040 * inc));
    let farHorizon = smoothstep(21.5, 28.5, depth);
    let hazeCol = mix(vec3f(0.13, 0.082, 0.048), vec3f(0.35, 0.22, 0.11), 0.45 + 0.45 * sb);
    var outCol = mix(col, hazeCol, sat(max(fog * 0.76, farHorizon)));

    if (sb > 0.02 && ray.z > 0.12) {
        var shaftAcc = vec3f(0.0);
        let bStep = 4.0;
        let k0 = floor((eye.z + zScroll) / bStep);
        for (var k : i32 = 0; k < 6; k = k + 1) {
            let idx = k0 + f32(k);
            let sz = (idx + 0.45) * bStep - zScroll;
            let st = (sz - eye.z) / ray.z;
            if (st <= 1.2 || st >= depth || st > 23.0) { continue; }
            let rangeFade = smoothstep(1.4, 4.2, st) * (1.0 - smoothstep(16.5, 22.5, st));
            let sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 5.35) { continue; }
            let beamX = 0.25 - (5.35 - sp.y) * 0.46;
            let env = exp(-sq((sp.x - beamX) * 0.92)) * smoothstep(0.0, 0.85, sp.y) * (1.0 - smoothstep(4.5, 5.35, sp.y));
            let slatCoord = (sp.x - beamX) * 3.8 + (5.35 - sp.y) * 0.35;
            let stripes = 0.35 + 0.65 * pow(sat(0.5 + 0.5 * sin(slatCoord * 2.8) * cos(slatCoord * 1.3 + wrapMod(idx, 6.0))), 1.5);
            let wisp = 0.65 + 0.35 * noise2(vec2f(sp.x * 1.1 + 0.28 * sin(t), sp.y * 0.85 - 0.22 * cos(t)));
            shaftAcc += vec3f(1.55, 1.12, 0.56) * env * stripes * wisp * rangeFade * 0.145;
        }
        outCol += shaftAcc * sb * (0.45 + 0.75 * inc);
    }
    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.sway) - 0.5) * 1.25 + 0.10 * sin(t);
    let bobY = 0.025 * sin(2.0 * t);
    let eye = vec3f(swayX, 1.62 + (sat(uniforms.altitude) - 0.5) * 0.65 + bobY, 0.0);
    let lookAt = vec3f(swayX * 0.25, 2.08 + (sat(uniforms.altitude) - 0.5) * 0.25, 18.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    var floorT = 36.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        floorT = -eye.y / ray.y;
    }

    let wHit = traceSoukWorld(eye, ray, min(floorT + 0.05, 32.0), zScroll, t, false);
    var col = wHit.col;
    var depth = wHit.dist;

    if (floorT < depth && floorT < 32.0) {
        depth = floorT;
        col = shadeZelligeFloor(eye + ray * floorT, ray, zScroll, t);
    }

    col = applySoukAtmosphere(eye, ray, col, depth, zScroll, t);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

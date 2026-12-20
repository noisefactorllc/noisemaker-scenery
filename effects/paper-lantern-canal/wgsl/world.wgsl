// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    sway: f32,
    altitude: f32,
    lanterns: f32,
    twilight: f32,
    ripples: f32,
    mist: f32,
    windows: f32,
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

fn evalBlueHourSky(rd : vec3f, t : f32) -> vec3f {
    let tw = 0.55 + 0.75 * sat(uniforms.twilight);
    let up = sat(rd.y);
    let horCol = vec3f(0.16, 0.32, 0.62) * tw;
    let midCol = vec3f(0.065, 0.165, 0.42) * tw;
    let zenCol = vec3f(0.020, 0.052, 0.165) * tw;
    var sky = mix(horCol, midCol, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenCol, smoothstep(0.20, 0.70, up));

    if (rd.y > 0.01) {
        let cUV = rd.xz / (rd.y + 0.20);
        let drift = vec2f(0.10 * sin(t), 0.14 * cos(t));
        let c1 = fbm4(cUV * vec2f(0.45, 0.55) + drift);
        let c2 = fbm4(cUV * vec2f(1.15, 1.35) - drift * 0.8 + vec2f(c1 * 1.1, -c1 * 0.8));
        let mask = smoothstep(0.30, 0.76, c1 * 0.62 + c2 * 0.38) * smoothstep(0.01, 0.14, rd.y);
        let cloudCol = mix(vec3f(0.04, 0.09, 0.24), vec3f(0.18, 0.32, 0.58), c2) * tw;
        sky = mix(sky, cloudCol, mask * 0.62);
    }
    let corridorGlow = exp(-sq(rd.x * 5.2)) * exp(-max(0.0, rd.y) * 11.0);
    sky += vec3f(0.22, 0.10, 0.05) * corridorGlow * (0.35 + 0.65 * sat(uniforms.lanterns));
    return sky;
}

fn evalLanternLights(p : vec3f, n : vec3f, zScroll : f32, t : f32) -> vec3f {
    let lBoost = 0.35 + 1.05 * sat(uniforms.lanterns);
    let pzLin = p.z + zScroll;
    let lStep = 3.0;
    let k0 = floor(pzLin / lStep);
    var acc = vec3f(0.0);

    for (var k : i32 = -1; k <= 1; k = k + 1) {
        let idx = k0 + f32(k);
        let lz = (idx + 0.5) * lStep - zScroll;
        let idMod = wrapMod(idx, 8.0);
        for (var s : i32 = 0; s < 2; s = s + 1) {
            let side = select(1.0, -1.0, s == 0);
            let lp = vec3f(side * 3.45, 3.45, lz);
            let toL = lp - p;
            let d2 = dot(toL, toL);
            let lDir = toL / max(0.08, sqrt(d2));
            let diff = 0.20 + 0.80 * sat(dot(n, lDir));
            let flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 1.9 + side * 1.3);
            let lCol = mix(vec3f(2.35, 0.24, 0.05), vec3f(2.05, 0.62, 0.12), fract(idMod * 0.37 + f32(s) * 0.5));
            let distFade = 1.0 - smoothstep(3.0, 4.4, abs(lz - p.z));
            acc += lCol * lBoost * flick * diff * distFade / (1.35 + 0.62 * d2);
        }
    }

    let bMod = wrapMod(pzLin - 16.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    let toBridgeL = vec3f(0.0, 1.1, p.z - bMod) - p;
    let bd2 = dot(toBridgeL, toBridgeL);
    let bDiff = 0.25 + 0.75 * sat(dot(n, toBridgeL / max(0.1, sqrt(bd2))));
    acc += vec3f(1.85, 1.05, 0.38) * lBoost * bDiff / (2.4 + 0.38 * bd2);
    return acc;
}

fn mapCanal(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let ax = abs(p.x);
    let side = select(-1.0, 1.0, p.x >= 0.0);
    let bayIdx = floor(pzLin / BAY_Z);
    let bMod = wrapMod(bayIdx, 4.0);
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let bayHash = hash21(vec2f(bMod + side * 5.0, 13.0));

    let brZ = wrapMod(pzLin - 16.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    let inBridgeZone = 1.0 - smoothstep(2.4, 3.6, abs(brZ));

    let stepMask = (1.0 - smoothstep(1.05, 1.38, abs(bz))) * (1.0 - smoothstep(0.05, 0.25, abs(bMod - 1.0)));
    let stepX = 4.25 + 0.42 * stepMask * sat(p.y / 1.35);
    let dQuay = max(stepX - ax, p.y - 1.68);

    let wallX = 4.02 + 0.16 * (bayHash - 0.5) + 0.18 * inBridgeZone;
    let dFacade = min(max(wallX - ax, max(1.25 - p.y, p.y - 4.50)), max(4.95 - ax, max(-0.4 - p.y, p.y - 4.50)));
    let postZ = wrapMod(pzLin, 2.0) - 1.0;
    let dPosts = sdBox(vec3f(ax - 3.85, p.y - 2.35, postZ), vec3f(0.09, 2.40, 0.09));
    let dRail = max(abs(ax - 3.85) - 0.07, abs(p.y - 2.02) - 0.36);
    let dTimber = min(dFacade, min(dPosts, dRail));

    let eaveSlope = 4.35 + (ax - 3.35) * 0.44 + 0.14 * sq(max(0.0, 3.75 - ax));
    let dLowerEave = max(3.32 - ax, max(p.y - eaveSlope, (eaveSlope - 0.22) - p.y));

    let upperX = 4.55 + 0.38 * bayHash;
    let gablePeak = 6.65 + 1.35 * bayHash - abs(bz) * 0.42;
    let dPlaster = max(upperX - ax, max(4.35 - p.y, p.y - gablePeak));
    let upEaveH = gablePeak + 0.18 + 0.32 * sq(sat((abs(bz) - 1.5) / 1.5));
    let dUpperTile = max(upperX - 0.45 - ax, max(p.y - upEaveH, (upEaveH - 0.24) - p.y));

    let archCenterY = 0.05;
    let archInnerR = 3.55;
    let rBridge = length(vec2f(p.x, max(0.0, p.y - archCenterY)));
    let roadH = 4.32 - 0.085 * p.x * p.x;
    let paraWall = select(0.0, 0.56, abs(brZ) > 1.08);
    let dBridgeBody = max(abs(brZ) - 1.38, max(p.y - (roadH + paraWall), -p.y - 0.4));
    let dArchTunnel = archInnerR - length(vec2f(p.x, p.y - archCenterY));
    var dBridge = max(dBridgeBody, dArchTunnel);
    let dArchRing = max(abs(brZ) - 1.48, max(abs(rBridge - 3.78) - 0.26, 0.0 - p.y));
    dBridge = min(dBridge, dArchRing);

    let dStone = min(dQuay, dBridge);
    let dTile = min(dLowerEave, dUpperTile);

    var best = vec2f(dStone, 1.0);
    if (dTimber < best.x) { best = vec2f(dTimber, 2.0); }
    if (dPlaster < best.x) { best = vec2f(dPlaster, 3.0); }
    if (dTile < best.x) { best = vec2f(dTile, 4.0); }
    return best;
}

fn mapBoatProw(pLocal : vec3f) -> f32 {
    let u = sat((pLocal.z - 0.6) / 2.05);
    let halfW = mix(1.08, 0.62, u);
    let deckY = -1.02 + 0.14 * u * u;
    let dDeck = sdBox(pLocal - vec3f(0.0, deckY - 0.12, 1.62), vec3f(halfW, 0.10, 1.06));
    let dRail = sdBox(vec3f(abs(pLocal.x) - (halfW - 0.07), pLocal.y - (deckY + 0.06), pLocal.z - 1.62), vec3f(0.065, 0.10, 1.05));
    let dCross = sdBox(pLocal - vec3f(0.0, deckY + 0.04, 2.58), vec3f(halfW + 0.02, 0.08, 0.08));
    return min(dDeck, min(dRail, dCross));
}

struct LanternHit {
    hit : bool,
    t : f32,
    col : vec3f,
};

fn traceLanterns(eye : vec3f, ray : vec3f, tMax : f32, zScroll : f32, t : f32) -> LanternHit {
    var outT = tMax;
    var outCol = vec3f(0.0);
    if (ray.z < 0.04) { return LanternHit(false, outT, outCol); }

    let lBoost = 0.35 + 1.15 * sat(uniforms.lanterns);
    let pzStart = eye.z + zScroll;
    let lStep = 1.50;
    let k0 = floor(pzStart / lStep);
    var hit = false;

    for (var k : i32 = 0; k < 24; k = k + 1) {
        let idx = k0 + f32(k);
        let lz = (idx + 0.5) * lStep - zScroll;
        if (lz < eye.z + 0.45 || lz > 34.5) { continue; }
        let approxT = (lz - eye.z) / ray.z;
        if (approxT >= outT) { break; }

        let idMod = wrapMod(idx, 16.0);
        let pzLin = lz + zScroll;
        let brZ = wrapMod(pzLin - 16.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
        if (abs(brZ) < 1.65) { continue; }

        for (var s : i32 = 0; s < 2; s = s + 1) {
            let side = select(1.0, -1.0, s == 0);
            let swayX = 0.035 * sin(t + idMod * 1.3 + side * 1.1);
            let tiers = select(1, 3, wrapMod(idMod + f32(s) * 2.0, 4.0) < 0.5);
            for (var tr : i32 = 0; tr < 3; tr = tr + 1) {
                if (tr >= tiers) { break; }
                let lx = side * select(3.92, 3.52, tr == 0) + swayX;
                let ly = select(4.35 + f32(tr) * 0.54, 3.55 - 0.08 * sin(idMod * 0.9), tr == 0);
                let c = vec3f(lx, ly, lz);

                let scale = select(vec3f(0.135, 0.120, 0.135), vec3f(0.175, 0.145, 0.175), tr == 0);
                let oc = (eye - c) / scale;
                let rdS = ray / scale;
                let qa = dot(rdS, rdS);
                let qb = dot(oc, rdS);
                let qc = dot(oc, oc) - 1.0;
                let disc = qb * qb - qa * qc;
                if (disc < 0.0) { continue; }
                let ht = (-qb - sqrt(disc)) / qa;
                if (ht <= 0.4 || ht >= outT) { continue; }

                let hp = eye + ray * ht;
                let loc = (hp - c) / scale;
                let n = normalize(loc / scale);
                let ribAng = atan2(loc.z, loc.x);
                let ribs = 0.74 + 0.26 * smoothstep(-0.2, 0.7, cos(ribAng * 12.0));
                let cap = step(0.80, abs(loc.y));
                let core = pow(sat(dot(n, -ray)), 0.75);
                let flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 1.9 + f32(tr) * 1.4);

                let isGold = step(0.86, hash21(vec2f(idMod + f32(tr) * 7.0, side * 11.0)));
                let crimson = mix(vec3f(2.45, 0.045, 0.015), vec3f(4.15, 0.34, 0.035), core * 0.72);
                let golden = mix(vec3f(2.65, 0.68, 0.06), vec3f(4.0, 1.65, 0.28), core * 0.78);
                var silk = mix(crimson, golden, isGold) * ribs * lBoost * flick;
                silk = mix(silk, vec3f(0.04, 0.018, 0.008), cap);

                outT = ht;
                outCol = silk;
                hit = true;
            }
        }
    }
    return LanternHit(hit, outT, outCol);
}

fn shadeCanalSurface(p : vec3f, n : vec3f, matId : f32, ray : vec3f, zScroll : f32, t : f32, isRefl : bool) -> vec3f {
    let pzLin = p.z + zScroll;
    let tw = 0.55 + 0.75 * sat(uniforms.twilight);
    let wGlow = sat(uniforms.windows);
    let tex = select(fbm3Z(vec2f((p.x + p.y) * 2.0, pzLin * 2.0), 48.0), noise2Z(vec2f(p.y * 2.0, pzLin * 2.0), 48.0), isRefl);

    var albedo = vec3f(0.12);
    var emissive = vec3f(0.0);

    if (matId < 1.5) {
        let courseY = fract(p.y * 3.2);
        let rowId = floor(p.y * 3.2);
        let blockZ = fract((pzLin + p.x) * 1.5 + rowId * 0.5);
        let mortar = (1.0 - smoothstep(0.02, 0.07, min(courseY, 1.0 - courseY))) + (1.0 - smoothstep(0.02, 0.06, min(blockZ, 1.0 - blockZ)));
        var stone = mix(vec3f(0.085, 0.082, 0.080), vec3f(0.195, 0.185, 0.172), sat(tex * 0.7 + 0.2));
        stone *= (1.0 - 0.55 * sat(mortar));
        let damp = 1.0 - smoothstep(0.0, 0.75, p.y);
        stone = mix(stone, vec3f(0.018, 0.026, 0.022), damp * 0.78);
        let underEaveAO = 1.0 - 0.78 * smoothstep(1.20, 1.68, p.y) * smoothstep(3.85, 4.20, abs(p.x));
        albedo = stone * 0.65 * underEaveAO;
    } else if (matId < 2.5) {
        let plank = noise2Z(vec2f(p.y * 12.0, pzLin * 3.0), 72.0);
        albedo = mix(vec3f(0.024, 0.016, 0.011), vec3f(0.062, 0.042, 0.028), plank);
        let bz = wrapMod(pzLin, BAY_Z);
        let winZ = abs(fract(bz * 0.5) - 0.5);
        let inWin = step(2.45, p.y) * step(p.y, 3.60) * step(winZ, 0.28) * step(3.92, abs(p.x));
        if (inWin > 0.5) {
            let mZ = abs(fract(pzLin * 4.5) - 0.5);
            let mY = abs(fract(p.y * 4.5) - 0.5);
            let mullion = step(mZ, 0.10) + step(mY, 0.10);
            let roomLit = step(0.62, hash21(vec2f(wrapMod(floor(pzLin / 3.0), 8.0), sign(p.x) * 7.0)));
            if (mullion < 0.5 && roomLit > 0.5) {
                emissive = vec3f(0.85, 0.44, 0.14) * wGlow * (0.65 + 0.35 * tex);
            }
        }
    } else if (matId < 3.5) {
        let stain = noise2Z(vec2f(p.y * 1.5, pzLin * 2.0), 48.0);
        albedo = mix(vec3f(0.11, 0.125, 0.155), vec3f(0.28, 0.30, 0.34), sat(tex * 0.55 + stain * 0.45));
    } else {
        let tileRib = 0.5 + 0.5 * sin(pzLin * (TAU * 54.0 / PERIOD_Z));
        albedo = mix(vec3f(0.025, 0.030, 0.038), vec3f(0.078, 0.088, 0.105), tileRib * 0.72 + tex * 0.28);
    }

    let skyAmb = mix(vec3f(0.06, 0.12, 0.24), vec3f(0.20, 0.34, 0.56), sat(n.y * 0.5 + 0.5)) * tw;
    let lLit = evalLanternLights(p, n, zScroll, t);
    return albedo * (skyAmb + lLit) + emissive;
}

struct WorldHit {
    col : vec3f,
    dist : f32,
};

fn traceCanalWorld(eye : vec3f, ray : vec3f, maxT : f32, zScroll : f32, t : f32, isRefl : bool) -> WorldHit {
    var hitDist = maxT;
    var tm = select(0.30, 0.18, isRefl);
    let maxSteps = select(52, 26, isRefl);
    var hitSolid = false;
    var hp = eye;
    var matId = 1.0;

    for (var i : i32 = 0; i < 52; i = i + 1) {
        if (i >= maxSteps || tm >= maxT) { break; }
        let p = eye + ray * tm;
        if (p.y > 8.6 && ray.y > 0.0) { break; }
        let res = mapCanal(p, zScroll);
        if (res.x < 0.015) {
            hitDist = tm;
            hp = p;
            matId = res.y;
            hitSolid = true;
            break;
        }
        tm += max(0.032, res.x * 0.84);
    }

    var col = evalBlueHourSky(ray, t);
    if (hitSolid) {
        let e = select(0.018, 0.03, isRefl);
        let d0 = mapCanal(hp, zScroll).x;
        let n = normalize(vec3f(
            mapCanal(hp + vec3f(e, 0.0, 0.0), zScroll).x - d0,
            mapCanal(hp + vec3f(0.0, e, 0.0), zScroll).x - d0,
            mapCanal(hp + vec3f(0.0, 0.0, e), zScroll).x - d0
        ) + vec3f(1e-6));
        col = shadeCanalSurface(hp, n, matId, ray, zScroll, t, isRefl);
    }

    let lHit = traceLanterns(eye, ray, hitDist, zScroll, t);
    if (lHit.hit) {
        hitDist = lHit.t;
        col = lHit.col;
    }
    return WorldHit(col, hitDist);
}

fn shadeCanalWater(p : vec3f, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let ripAmp = 0.020 + 0.055 * sat(uniforms.ripples);
    let lBoost = 0.35 + 1.15 * sat(uniforms.lanterns);

    let w1 = sin(pzLin * (TAU / 3.0) - t * 2.0 + sin(p.x * 1.4)) * 0.5;
    let w2 = noise2Z(vec2f(p.x * 2.2 + 0.25 * cos(t), pzLin * 4.0), 96.0) - 0.5;
    let w3 = noise2Z(vec2f(p.x * 5.5 - 0.30 * sin(t), pzLin * 8.0), 192.0) - 0.5;
    let wn = normalize(vec3f((w2 * 0.55 + w3 * 0.45) * ripAmp * 0.85, 1.0, (w1 * 0.45 + w2 * 0.65 + w3 * 0.55) * ripAmp * 1.45));

    var bounce = reflect(ray, wn);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);

    let reflHit = traceCanalWorld(p + vec3f(0.0, 0.02, 0.0), bounce, 36.0, zScroll, t, true);
    var reflCol = reflHit.col;

    var glintCol = vec3f(0.0);
    let k0 = floor(pzLin / 3.0);
    for (var k : i32 = 0; k <= 4; k = k + 1) {
        let idx = k0 + f32(k);
        let lz = (idx + 0.5) * 3.0 - zScroll;
        let dz = lz - p.z;
        if (dz <= 0.2 || dz > 14.5) { continue; }
        let gFade = smoothstep(0.2, 1.6, dz) * (1.0 - smoothstep(10.0, 14.2, dz));
        let idMod = wrapMod(idx, 8.0);
        for (var s : i32 = 0; s < 2; s = s + 1) {
            let side = select(1.0, -1.0, s == 0);
            let toL = normalize(vec3f(side * 3.52, 3.55, lz) - p);
            let g = pow(sat(dot(bounce, toL)), 76.0) * gFade / (1.0 + 0.032 * sq(dz));
            let lc = mix(vec3f(3.4, 0.14, 0.025), vec3f(3.2, 0.92, 0.14), fract(idMod * 0.37 + f32(s) * 0.5));
            glintCol += lc * g;
        }
    }
    reflCol = reflCol * 0.58 + glintCol * lBoost * 0.62;

    let deepWater = vec3f(0.004, 0.012, 0.024) * (0.55 + 0.60 * sat(uniforms.twilight));
    let fres = mix(0.14, 0.78, pow(1.0 - sat(dot(wn, -ray)), 3.0));
    return mix(deepWater, reflCol, fres);
}

fn applyCanalAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32) -> vec3f {
    let mAmt = sat(uniforms.mist);
    let lBoost = 0.35 + 1.15 * sat(uniforms.lanterns);
    let tw = 0.55 + 0.75 * sat(uniforms.twilight);

    let fog = 1.0 - exp(-max(0.0, min(depth, 48.0) - 6.0) * (0.014 + 0.028 * mAmt));
    let farHorizon = smoothstep(25.5, 33.0, depth);
    let fogCol = mix(vec3f(0.045, 0.095, 0.205) * tw, vec3f(0.20, 0.11, 0.08) * lBoost, exp(-sq(ray.x * 2.8)) * 0.30);
    var outCol = mix(col, fogCol, sat(max(fog * 0.78, farHorizon)));

    if (ray.z > 0.12) {
        let k0 = floor((eye.z + zScroll) / 3.0);
        for (var k : i32 = 0; k < 9; k = k + 1) {
            let idx = k0 + f32(k);
            let lz = (idx + 0.5) * 3.0 - zScroll;
            let dz = lz - eye.z;
            if (dz <= 0.6 || dz > 24.0) { continue; }
            let brZ = wrapMod(lz + zScroll - 16.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
            if (abs(brZ) < 1.65) { continue; }
            let hFade = smoothstep(0.6, 2.0, dz) * (1.0 - smoothstep(17.5, 23.5, dz));
            for (var s : i32 = 0; s < 2; s = s + 1) {
                let side = select(1.0, -1.0, s == 0);
                let toL = vec3f(side * 3.52, 3.55, lz) - eye;
                let lDist = length(toL);
                if (lDist > depth + 0.4) { continue; }
                let angDist = length(ray - toL / max(0.01, lDist)) * lDist;
                let vis = smoothstep(lDist - 0.55, lDist + 0.15, depth);
                let halo = exp(-angDist * 3.8) * 0.26 + exp(-angDist * 1.3) * 0.06;
                outCol += vec3f(2.95, 0.34, 0.07) * lBoost * halo * vis * hFade * (0.45 + 0.65 * mAmt) / (1.0 + 0.025 * lDist * lDist);
            }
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

    let swayX = (sat(uniforms.sway) - 0.5) * 1.35 + 0.10 * sin(t);
    let bobY = 0.035 * sin(2.0 * t);
    let eye = vec3f(swayX, 1.38 + (sat(uniforms.altitude) - 0.5) * 0.45 + bobY, 0.0);
    let lookAt = vec3f(swayX * 0.30, 1.72 + (sat(uniforms.altitude) - 0.5) * 0.22, 18.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.88 + right * uv.x + up * uv.y);

    var waterT = 56.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    let wHit = traceCanalWorld(eye, ray, min(waterT + 0.05, 52.0), zScroll, t, false);
    var col = wHit.col;
    var depth = wHit.dist;

    if (waterT < wHit.dist && waterT < 52.0) {
        depth = waterT;
        col = shadeCanalWater(eye + ray * waterT, ray, zScroll, t);
    }

    col = applyCanalAtmosphere(eye, ray, col, depth, zScroll, t);

    if (uv.y < -0.14 && abs(uv.x) < 0.65) {
        var bt = 0.65;
        for (var i : i32 = 0; i < 20; i = i + 1) {
            if (bt > 2.95 || bt >= depth) { break; }
            let bp = ray * bt;
            let roll = 0.022 * sin(t + 0.5);
            let bLoc = vec3f(bp.x * cos(roll) - bp.y * sin(roll), bp.x * sin(roll) + bp.y * cos(roll) - bobY * 0.6, bp.z);
            let db = mapBoatProw(bLoc);
            if (db < 0.008) {
                let e = 0.006;
                let bn = normalize(vec3f(
                    mapBoatProw(bLoc + vec3f(e, 0.0, 0.0)) - db,
                    mapBoatProw(bLoc + vec3f(0.0, e, 0.0)) - db,
                    mapBoatProw(bLoc + vec3f(0.0, 0.0, e)) - db
                ) + vec3f(1e-6));
                let grain = fbm4(vec2f(bLoc.x * 16.0, bLoc.z * 3.8));
                let plankSeam = 1.0 - smoothstep(0.02, 0.08, abs(fract(bLoc.x * 4.5) - 0.5));
                let cedar = mix(vec3f(0.032, 0.020, 0.012), vec3f(0.095, 0.062, 0.038), grain) * (1.0 - 0.55 * plankSeam);
                let skyA = mix(vec3f(0.06, 0.12, 0.24), vec3f(0.22, 0.36, 0.58), sat(bn.y * 0.5 + 0.5)) * (0.55 + 0.75 * sat(uniforms.twilight));
                let lLit = evalLanternLights(eye + bp, bn, zScroll, t) * 0.75;
                let wetSheen = pow(sat(dot(reflect(ray, bn), vec3f(0.0, 1.0, 0.0))), 16.0) * 0.18;
                col = cedar * (skyA + lLit) + vec3f(0.32, 0.42, 0.58) * wetSheen;
                break;
            }
            bt += max(0.018, db * 0.86);
        }
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

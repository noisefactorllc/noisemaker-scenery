// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    uplights: f32,
    ripples: f32,
    mist: f32,
    patina: f32,
    warmth: f32,
    _pad0: f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const BAY : f32 = 4.0;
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

fn sdBox(p : vec3f, b : vec3f) -> f32 {
    let q = abs(p) - b;
    return length(max(q, vec3f(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

fn mapCistern(p : vec3f, zScroll : f32, isRefl : bool) -> vec2f {
    let pzLin = p.z + zScroll;
    let colX = wrapMod(p.x, BAY) - 0.5 * BAY;
    let colZ = wrapMod(pzLin + 0.5 * BAY, BAY) - 0.5 * BAY;
    let vX = wrapMod(p.x + 0.5 * BAY, BAY) - 0.5 * BAY;
    let vZ = wrapMod(pzLin, BAY) - 0.5 * BAY;

    let vY = max(0.0, p.y - 4.24);
    let dVaultX = 2.00 - length(vec2f(vX, vY));
    let dVaultZ = 2.00 - length(vec2f(vZ, vY));
    var dVault = max(dVaultX, dVaultZ);
    let dRibX = max(1.88 - length(vec2f(vX, vY)), abs(colZ) - 0.16);
    let dRibZ = max(1.88 - length(vec2f(vZ, vY)), abs(colX) - 0.16);
    dVault = min(dVault, min(dRibX, dRibZ));
    let dOuterWall = 13.8 - abs(p.x);
    let dBrick = min(dVault, dOuterWall);

    let rXZ = length(vec2f(colX, colZ));
    let shaftH = sat((p.y - 0.32) / 3.25);
    let shaftR = mix(0.290, 0.246, shaftH);
    var flutes = 0.0;
    if (!isRefl && rXZ < 0.45 && p.y > 0.34 && p.y < 3.48) {
        let ang = atan2(colZ, colX);
        flutes = 0.022 * (0.5 + 0.5 * cos(ang * 20.0));
    }
    let dShaft = max(rXZ - (shaftR - flutes), max(0.28 - p.y, p.y - 3.52));
    let dPlinth = sdBox(vec3f(colX, p.y - 0.08, colZ), vec3f(0.42, 0.16, 0.42)) - 0.015;
    let dTorus = length(vec2f(rXZ - 0.305, (p.y - 0.27) * 1.45)) - 0.055;
    let capFrac = sat((p.y - 3.46) / 0.56);
    let acanthus = select(0.028 * sin(atan2(colZ, colX) * 10.0) * sin(capFrac * PI), 0.0, isRefl);
    let capR = mix(0.248, 0.412, pow(max(1e-4, capFrac), 0.78)) + acanthus;
    let dCapBell = max(rXZ - capR, max(3.46 - p.y, p.y - 4.02));
    let dImpost = sdBox(vec3f(colX, p.y - 4.15, colZ), vec3f(0.47, 0.15, 0.47)) - 0.012;
    let dCol = min(min(dShaft, min(dPlinth, dTorus)), min(dCapBell, dImpost));

    let dRodX = length(vec2f(colZ, p.y - 4.06)) - 0.024;
    let dRodZ = length(vec2f(colX, p.y - 4.06)) - 0.024;
    let dIron = min(dRodX, dRodZ);

    var best = vec2f(dBrick, 2.0);
    if (dCol < best.x) { best = vec2f(dCol, 1.0); }
    if (!isRefl && dIron < best.x) { best = vec2f(dIron, 3.0); }
    return best;
}

fn shadeCistern(p : vec3f, nIn : vec3f, matId : f32, ray : vec3f, zScroll : f32, isRefl : bool) -> vec3f {
    let pzLin = p.z + zScroll;
    let upBoost = 0.38 + 1.05 * sat(uniforms.uplights);
    let patAmt = sat(uniforms.patina);

    let colX = wrapMod(p.x, BAY) - 0.5 * BAY;
    let colZ = wrapMod(pzLin + 0.5 * BAY, BAY) - 0.5 * BAY;
    let vX = wrapMod(p.x + 0.5 * BAY, BAY) - 0.5 * BAY;
    let vZ = wrapMod(pzLin, BAY) - 0.5 * BAY;

    var n = nIn;
    var albedo = vec3f(0.25);

    if (matId < 1.5) {
        let vein = select(fbm3Z(vec2f(p.y * 2.2 + colX * 4.5, pzLin * 1.5), 36.0), 0.5, isRefl);
        let grit = select(noise2Z(vec2f(p.y * 16.0 + colX * 14.0, pzLin * 10.0), 240.0), 0.5, isRefl);
        let marbleWarm = vec3f(0.48, 0.44, 0.38);
        let marbleCool = vec3f(0.24, 0.24, 0.25);
        albedo = mix(marbleCool, marbleWarm, sat(0.45 + 0.42 * vein + 0.16 * grit - 0.28 * patAmt * (1.0 - vein)));
        let wetBase = 1.0 - smoothstep(0.02, 0.72, p.y);
        albedo *= mix(1.0, 0.44, wetBase);
        if (!isRefl) {
            n = normalize(nIn + vec3f((grit - 0.5) * 0.20, (vein - 0.5) * 0.14, (grit - 0.5) * 0.20));
        }
    } else if (matId < 2.5) {
        let uBrick = select(p.y * 7.5 + vX * 5.2, p.y * 7.5 + vZ * 5.2, abs(vX) > abs(vZ));
        let vBrick = select(vZ * 4.0 + p.x * 2.5, vX * 4.0 + pzLin * 2.5, abs(vX) > abs(vZ));
        let row = floor(uBrick);
        let shift = 0.5 * wrapMod(row, 2.0);
        let bx = fract(vBrick + shift);
        let by = fract(uBrick);
        let mortar = (1.0 - smoothstep(0.03, 0.10, min(bx, 1.0 - bx))) + (1.0 - smoothstep(0.05, 0.14, min(by, 1.0 - by)));
        let bHash = hash21(vec2f(row, wrapMod(floor(vBrick + shift), 60.0)));
        let damp = select(fbm3Z(vec2f((p.x + p.y) * 1.4, pzLin * 0.75), 18.0), 0.5, isRefl);
        let brickRed = vec3f(0.32, 0.15, 0.088);
        let brickOchre = vec3f(0.42, 0.26, 0.15);
        let brickDark = vec3f(0.12, 0.075, 0.055);
        albedo = mix(brickDark, mix(brickRed, brickOchre, bHash), sat(0.45 + 0.55 * damp));
        albedo = mix(albedo, vec3f(0.14, 0.12, 0.10), sat(mortar * 0.52));
        let efflo = smoothstep(0.62, 0.88, damp) * patAmt * 0.35;
        albedo = mix(albedo, vec3f(0.36, 0.33, 0.28), efflo);
        let groinCrease = 1.0 - smoothstep(0.02, 0.34, abs(abs(vX) - abs(vZ)));
        let wallFade = smoothstep(7.5, 13.8, abs(p.x));
        albedo *= mix(1.0, 0.56, groinCrease * smoothstep(4.2, 5.2, p.y)) * mix(1.0, 0.45, wallFade);
        if (!isRefl) {
            n = normalize(nIn + vec3f((bHash - 0.5) * 0.16, -sat(mortar) * 0.14, (damp - 0.5) * 0.16));
        }
    } else {
        albedo = vec3f(0.055, 0.052, 0.050);
    }

    let aisleFade = 1.0 - smoothstep(4.5, 12.5, abs(p.x));
    let sideSign = select(1.0, -1.0, p.x >= 0.0);
    let lampXZ = vec2f(sideSign * 0.48, -0.44);
    let toLamp = vec3f(lampXZ.x - colX, 0.24 - p.y, lampXZ.y - colZ);
    let d2 = dot(toLamp, toLamp);
    let invD = 1.0 / max(0.18, sqrt(d2));
    let lDir = toLamp * invD;
    let upCone = smoothstep(-0.18, 0.72, -lDir.y);
    let ndl = sat(dot(n, lDir));
    let wrapDiff = sat(dot(n, lDir) * 0.65 + 0.35);
    let diff = 0.08 + 0.86 * ndl + 0.14 * wrapDiff;
    let atten = 1.0 / (0.38 + 0.44 * d2);

    let rXZ = length(vec2f(colX, colZ));
    let capNeckAO = 1.0 - 0.48 * exp(-sq((p.y - 4.02) * 5.2)) * (1.0 - smoothstep(0.28, 0.68, rXZ));
    let baseJointAO = 1.0 - 0.36 * exp(-sq((p.y - 0.24) * 6.5)) * (1.0 - smoothstep(0.28, 0.56, rXZ));
    let springerAO = 1.0 - 0.42 * exp(-sq((p.y - 4.30) * 3.8)) * smoothstep(1.35, 2.0, max(abs(vX), abs(vZ)));
    let ao = capNeckAO * baseJointAO * springerAO;

    let colProximity = exp(-sq(length(vec2f(colX - lampXZ.x, colZ - lampXZ.y)) * 1.65)) * exp(-max(0.0, p.y - 0.16) * 0.85) * (0.25 + 0.75 * ndl);
    let lampCol = vec3f(2.15, 1.08, 0.32) * upBoost * (0.26 + 0.74 * aisleFade);
    let directLit = lampCol * (diff * atten * (0.28 + 0.72 * upCone) + colProximity * 0.34);

    let vaultBounce = smoothstep(2.0, 6.2, p.y) * (0.26 + 0.74 * sat(-n.y * 0.5 + 0.5)) * (0.24 + 0.76 * aisleFade);
    let amb = mix(vec3f(0.016, 0.019, 0.028), vec3f(0.13, 0.072, 0.036) * upBoost, vaultBounce) * ao;
    let hVec = normalize(lDir - ray);
    let spec = pow(max(1e-4, sat(dot(n, hVec))), 36.0) * atten * upBoost * select(0.14, 0.32, matId < 1.5);

    return albedo * (amb + directLit * ao) + vec3f(1.15, 0.68, 0.28) * spec;
}

struct WorldHit {
    col : vec3f,
    dist : f32,
};

fn traceCisternWorld(eye : vec3f, ray : vec3f, maxT : f32, zScroll : f32, isRefl : bool) -> WorldHit {
    var hitDist = maxT;
    var tm = select(0.22, 0.14, isRefl);
    let maxSteps = select(74, 36, isRefl);
    var hit = false;
    var hp = eye;
    var matId = 2.0;

    for (var i : i32 = 0; i < 74; i = i + 1) {
        if (i >= maxSteps || tm >= maxT) { break; }
        let p = eye + ray * tm;
        let res = mapCistern(p, zScroll, isRefl);
        if (res.x < 0.008 + 0.0014 * tm) {
            hitDist = tm;
            hp = p;
            matId = res.y;
            hit = true;
            break;
        }
        tm += max(0.018, res.x * 0.78);
    }

    let bgDeep = vec3f(0.032, 0.024, 0.018) * (0.55 + 0.45 * sat(uniforms.uplights));
    if (!hit) { return WorldHit(bgDeep, hitDist); }

    let e = select(0.014, 0.024, isRefl);
    let d0 = mapCistern(hp, zScroll, isRefl).x;
    let n = normalize(vec3f(
        mapCistern(hp + vec3f(e, 0.0, 0.0), zScroll, isRefl).x - d0,
        mapCistern(hp + vec3f(0.0, e, 0.0), zScroll, isRefl).x - d0,
        mapCistern(hp + vec3f(0.0, 0.0, e), zScroll, isRefl).x - d0
    ) + vec3f(1e-6));
    let col = shadeCistern(hp, n, matId, ray, zScroll, isRefl);

    let fog = 1.0 - exp(-max(0.0, hitDist - 6.0) * (0.042 + 0.028 * sat(uniforms.mist)));
    let farFade = smoothstep(select(26.0, 20.0, isRefl), select(36.0, 30.0, isRefl), hitDist);
    let fogCol = mix(vec3f(0.045, 0.032, 0.022), vec3f(0.14, 0.095, 0.055), sat(uniforms.uplights) * 0.65);
    return WorldHit(mix(col, fogCol, sat(max(fog * 0.78, farFade))), hitDist);
}

fn shadeCisternWater(p : vec3f, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let pzLin = p.z + zScroll;
    let rAmp = 0.010 + 0.038 * sat(uniforms.ripples);
    let upBoost = 0.38 + 1.05 * sat(uniforms.uplights);

    let colX = wrapMod(p.x, BAY) - 0.5 * BAY;
    let colZ = wrapMod(pzLin + 0.5 * BAY, BAY) - 0.5 * BAY;
    let rCol = length(vec2f(colX, colZ));

    let ring = sin(rCol * 16.0 - t * 2.0) * exp(-rCol * 1.05) * 0.72;
    let wA = noise2Z(vec2f(p.x * 2.6 + 0.18 * sin(t), pzLin * 2.5), 60.0) - 0.5;
    let wB = noise2Z(vec2f(p.x * 7.2 - 0.22 * cos(t), pzLin * 7.5), 180.0) - 0.5;
    let wC = noise2Z(vec2f(p.x * 16.0 + 0.14 * sin(2.0 * t), pzLin * 15.0), 360.0) - 0.5;
    let ringGrad = vec2f(colX, colZ) / max(0.08, rCol) * ring;
    let wn = normalize(vec3f((ringGrad.x * 0.42 + wA * 0.52 + wB * 0.42 + wC * 0.26) * rAmp, 1.0, (ringGrad.y * 0.42 + wA * 0.48 - wB * 0.42 + wC * 0.26) * rAmp));

    var bounce = reflect(ray, wn);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);

    let rHit = traceCisternWorld(p + vec3f(0.0, 0.02, 0.0), bounce, 30.0, zScroll, true);
    let reflCol = rHit.col;

    let deepWater = vec3f(0.008, 0.007, 0.006);
    let fres = mix(0.28, 0.92, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 2.8));
    var col = mix(deepWater, reflCol * vec3f(0.92, 0.86, 0.78), fres);

    let plinthGlow = exp(-sq(max(0.0, rCol - 0.42) * 1.65)) * (1.0 - smoothstep(4.5, 11.5, abs(p.x)));
    col += vec3f(0.45, 0.22, 0.065) * plinthGlow * upBoost * 0.52;
    return col;
}

fn applyCisternAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32) -> vec3f {
    let mAmt = sat(uniforms.mist);
    let upBoost = sat(uniforms.uplights);
    var outCol = col;

    if (mAmt > 0.02 && ray.z > 0.12) {
        var mistAcc = vec3f(0.0);
        let mStep = 4.0;
        let k0 = floor((eye.z + zScroll) / mStep);
        for (var k : i32 = 0; k < 6; k = k + 1) {
            let idx = k0 + f32(k);
            let mMod = wrapMod(idx, 6.0);
            let mz = (idx + 0.5) * mStep - zScroll;
            let mt = (mz - eye.z) / ray.z;
            if (mt <= 1.8 || mt >= depth || mt > 26.0) { continue; }
            let mp = eye + ray * mt;
            if (mp.y < 0.0 || mp.y > 2.2) { continue; }
            let band = exp(-sq((mp.y - 0.48) * 1.85)) * exp(-sq(mp.x * 0.12));
            let wisp = noise2(vec2f(mp.x * 0.55 + 0.24 * sin(t + mMod), mp.y * 1.6 + mMod * 2.3))
                     * noise2(vec2f(mp.x * 1.3 - 0.18 * cos(t), mp.y * 2.8 + mMod * 4.1));
            let rangeFade = smoothstep(2.2, 6.0, mt) * (1.0 - smoothstep(18.0, 25.5, mt));
            mistAcc += vec3f(0.36, 0.28, 0.20) * band * smoothstep(0.16, 0.58, wisp) * rangeFade * 0.26;
        }
        outCol += mistAcc * mAmt * (0.45 + 0.55 * upBoost);
    }

    if (upBoost > 0.02 && ray.z > 0.15) {
        var glowAcc = vec3f(0.0);
        let k0 = floor((eye.z + zScroll) / BAY);
        for (var k : i32 = 0; k < 6; k = k + 1) {
            let idx = k0 + f32(k);
            let lz = idx * BAY - zScroll;
            if (lz <= 1.2 || lz > 24.0) { continue; }
            for (var s : i32 = 0; s < 2; s = s + 1) {
                let sx = select(1.62, -1.62, s == 0);
                let lp = vec3f(sx, 0.22, lz);
                let toP = lp - eye;
                let proj = dot(toP, ray);
                if (proj <= 0.8 || proj >= depth + 0.22) { continue; }
                let dPerp = length(toP - ray * proj);
                let rangeFade = smoothstep(1.2, 3.2, proj) * (1.0 - smoothstep(17.0, 24.0, proj));
                let core = exp(-dPerp * dPerp * 165.0) * 0.62 + exp(-dPerp * dPerp * 18.0) * 0.11;
                glowAcc += vec3f(1.45, 0.80, 0.28) * core * rangeFade * upBoost;
            }
        }
        outCol += glowAcc;
    }
    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 1.15 + 0.085 * sin(t);
    let altY = 1.68 + (sat(uniforms.altitude) - 0.5) * 0.85 + 0.03 * cos(2.0 * t);
    let eye = vec3f(swayX, altY, 0.0);
    let lookAt = vec3f(swayX * 0.22, 1.98 + (sat(uniforms.altitude) - 0.5) * 0.28, 12.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.76 + right * uv.x + up * uv.y);

    var waterT = 40.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    let maxDist = 36.0;
    let wHit = traceCisternWorld(eye, ray, min(waterT + 0.05, maxDist), zScroll, false);
    var col = wHit.col;
    var depth = wHit.dist;

    if (waterT < depth && waterT < maxDist) {
        depth = waterT;
        col = shadeCisternWater(eye + ray * waterT, ray, zScroll, t);
        let wFog = 1.0 - exp(-max(0.0, waterT - 6.0) * (0.042 + 0.028 * sat(uniforms.mist)));
        let farFade = smoothstep(26.0, maxDist, waterT);
        let fogCol = mix(vec3f(0.045, 0.032, 0.022), vec3f(0.14, 0.095, 0.055), sat(uniforms.uplights) * 0.65);
        col = mix(col, fogCol, sat(max(wFog * 0.78, farFade)));
    }

    col = applyCisternAtmosphere(eye, ray, col, depth, zScroll, t);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    drift: f32,
    altitude: f32,
    sunbeam: f32,
    clarity: f32,
    caustics: f32,
    ripples: f32,
    foliage: f32,
    mist: f32,
    _pad0: f32,
};
@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;

fn sat(x : f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x : f32) -> f32 { return x * x; }

fn smin(a : f32, b : f32, k : f32) -> f32 {
    let h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

fn smax(a : f32, b : f32, k : f32) -> f32 {
    return -smin(-a, -b, k);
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

fn evalCausticWeb(p : vec2f, t : f32) -> f32 {
    let a1 = vec2f(0.45 * cos(t), 0.45 * sin(t));
    let a2 = vec2f(-0.38 * sin(t), 0.42 * cos(t));
    let n1 = noise2(p * 1.95 + a1);
    let n2 = noise2(p * 2.65 + a2 + vec2f(n1 * 1.45, -n1 * 1.15));
    let ridge1 = pow(1.0 - sat(abs(n1 - 0.5) * 2.2), 4.2);
    let ridge2 = pow(1.0 - sat(abs(n2 - 0.5) * 2.2), 4.8);
    return sat(ridge1 * 0.62 + ridge2 * 0.88);
}

fn evalJungleSkylight(rd : vec3f, t : f32) -> vec3f {
    let fBoost = 0.55 + 0.85 * sat(uniforms.foliage);
    let sBoost = 0.55 + 0.85 * sat(uniforms.sunbeam);
    let skyUV = rd.xz / max(0.22, rd.y);
    let sway = 0.065 * sin(t + skyUV.x * 0.9);

    let sunRad = length(skyUV - vec2f(0.04, 0.24));
    let skyCol = mix(vec3f(0.76, 0.96, 1.02), vec3f(2.45, 2.55, 2.30), exp(-sunRad * 1.55)) * sBoost;

    let bough1 = exp(-sq((skyUV.x - 0.34 + 0.14 * sin(skyUV.y * 3.5)) * 11.0));
    let bough2 = exp(-sq((skyUV.x + 0.38 - 0.12 * cos(skyUV.y * 3.2)) * 12.0));
    let leafMacro = fbm4(skyUV * 2.9 + vec2f(sway, 0.0));
    let leafFine = fbm4(skyUV * 9.5 - vec2f(sway * 1.5, leafMacro * 1.3));
    let leafStip = noise2(skyUV * 26.0 + vec2f(leafFine * 2.2, -leafMacro * 1.8));
    let canopyEdge = smoothstep(0.16, 0.72, sunRad + (leafMacro - 0.48) * 0.68);
    let foliageMask = sat(canopyEdge * smoothstep(0.22, 0.70, leafFine * 0.70 + leafStip * 0.42) + (bough1 + bough2) * 0.75 * smoothstep(0.18, 0.55, sunRad));

    let darkTrunk = vec3f(0.020, 0.046, 0.014) * fBoost;
    let midCanopy = vec3f(0.085, 0.22, 0.045) * fBoost;
    let backlitLime = vec3f(0.42, 0.68, 0.15) * fBoost * sBoost;
    var leafCol = mix(darkTrunk, midCanopy, sat(leafStip * 0.7 + 0.25));
    leafCol = mix(leafCol, backlitLime, sat(pow(1.0 - sat(sunRad * 1.15), 1.5) * (0.45 + 0.55 * leafFine)));
    leafCol = mix(leafCol, vec3f(0.025, 0.022, 0.016), sat((bough1 + bough2) * 0.85));

    return mix(skyCol, leafCol, sat(foliageMask * 0.94));
}

fn mapCenote(p : vec3f) -> f32 {
    let q = p - vec3f(0.0, 2.0, 1.3);
    let ang = atan2(q.z, q.x);

    let ribMacro = 0.65 * sin(ang * 3.0 + 0.4) + 0.42 * cos(ang * 5.0 - 0.8 + p.y * 0.25)
                 + 0.26 * sin(ang * 9.0 + p.y * 0.55);
    let ledgeStep = 0.24 * sin(p.y * 1.9 + 1.1 * sin(ang * 4.0))
                  + 0.14 * cos(p.y * 4.7 + 1.4 * cos(ang * 6.0 - p.y * 0.4))
                  + 0.08 * sin(p.x * 2.1 + p.z * 1.8) * cos(p.y * 3.2 - p.x * 1.3);

    let domeR = 11.4 + ribMacro + ledgeStep;
    let domeH = 6.75 + 0.42 * sin(ang * 3.0 - 0.6) + 0.22 * cos(ang * 7.0 + 0.5);
    let el = vec3f(q.x / domeR, max(0.0, q.y) / domeH, q.z / (domeR * 0.95));
    let rWall = length(vec2f(q.x / domeR, q.z / (domeR * 0.95)));
    let dShell = select((1.0 - rWall) * 6.2, (1.0 - length(el)) * 6.2, q.y >= 0.0);

    let holeP = p.xz - vec2f(0.05, 1.85);
    let hAng = atan2(holeP.y, holeP.x);
    let holeR = 3.95 + 0.68 * sin(hAng * 3.0 + 0.6) + 0.44 * cos(hAng * 5.0 - 1.1) + 0.22 * sin(hAng * 8.0 + 0.3);
    let funnelR = holeR + 0.28 * sat((p.y - 4.6) / 2.6) - 0.16 * sin(p.y * 2.8 + hAng * 4.0);
    let dHole = smax(length(holeP) - funnelR, 4.35 - p.y, 0.55);
    var dCavern = smax(dShell, -dHole, 0.72);

    let rimDist = length(holeP) - holeR;
    if (p.y > 4.6 && rimDist > 0.92 && rimDist < 3.4) {
        let rimBand = smoothstep(0.92, 1.78, rimDist) * (1.0 - smoothstep(2.05, 3.3, rimDist));
        let fang1 = max(0.0, sin(hAng * 14.0 + 0.6) * cos(rimDist * 3.0 + 0.4) - 0.24);
        let fang2 = max(0.0, sin(hAng * 23.0 - 1.2) * sin(rimDist * 4.8 - 0.8) - 0.32);
        let stalDrop = (fang1 * 0.95 + fang2 * 0.52) * rimBand * smoothstep(4.7, 6.2, p.y);
        dCavern -= stalDrop * 0.34;
    }

    let wallProx = smoothstep(5.5, 9.5, length(q.xz));
    if (wallProx > 0.05 && p.y > 0.2 && p.y < 5.8) {
        let drape = max(0.0, sin(ang * 16.0 + 0.3 * sin(p.y * 1.6)) * cos(ang * 7.0 - 0.9) - 0.28);
        dCavern -= drape * 0.46 * wallProx * smoothstep(0.2, 2.2, p.y) * (1.0 - smoothstep(4.6, 5.8, p.y));
    }

    if (p.x < -1.5 && p.y < 1.8 && p.z < 0.4) {
        let rockCrag = 0.11 * sin(p.x * 4.4 + p.z * 3.6) + 0.065 * cos(p.x * 9.2 - p.z * 7.8)
                     + 0.042 * (abs(sin(p.x * 6.5 - p.z * 5.2 + p.y * 4.0)) - 0.5)
                     + 0.038 * sin(p.y * 9.5 + p.x * 3.0);
        let b1 = abs(p - vec3f(-5.95, 0.18, -3.25)) - vec3f(2.35, 0.44, 2.15);
        let dShelf1 = length(max(b1, vec3f(0.0))) + min(max(b1.x, max(b1.y, b1.z)), 0.0) - 0.10 + rockCrag;
        let b2 = abs(p - vec3f(-3.92, -0.02, -1.68)) - vec3f(1.18, 0.22, 1.08);
        let dShelf2 = length(max(b2, vec3f(0.0))) + min(max(b2.x, max(b2.y, b2.z)), 0.0) - 0.08 + rockCrag * 0.85;
        let b3 = abs(p - vec3f(-4.72, 0.52, -2.52)) - vec3f(0.84, 0.24, 0.76);
        let dShelf3 = length(max(b3, vec3f(0.0))) + min(max(b3.x, max(b3.y, b3.z)), 0.0) - 0.08 + rockCrag * 0.90;
        let b4 = abs(p - vec3f(-3.18, 0.10, -2.55)) - vec3f(0.56, 0.16, 0.52);
        let dShelf4 = length(max(b4, vec3f(0.0))) + min(max(b4.x, max(b4.y, b4.z)), 0.0) - 0.06 + rockCrag * 0.75;
        let dBank = smin(smin(dShelf1, dShelf2, 0.14), smin(dShelf3, dShelf4, 0.12), 0.16);
        dCavern = smin(dCavern, dBank, 0.28);
    }

    return dCavern;
}

struct RootHit {
    hit : bool,
    t : f32,
    col : vec3f,
};

fn traceLianaRoots(eye : vec3f, ray : vec3f, tMax : f32, t : f32) -> RootHit {
    var outT = tMax;
    var outCol = vec3f(0.0);
    let fBoost = 0.55 + 0.85 * sat(uniforms.foliage);
    let sBoost = 0.55 + 0.85 * sat(uniforms.sunbeam);
    var hit = false;

    for (var i : i32 = 0; i < 16; i = i + 1) {
        let fi = f32(i);
        let h1 = hash21(vec2f(fi * 7.3 + 2.1, 13.7));
        let h2 = hash21(vec2f(fi * 11.9 + 5.4, 29.3));
        let h3 = hash21(vec2f(fi * 17.1 + 9.2, 41.9));

        var rootXZ = vec2f(3.02 + (h1 - 0.5) * 0.65, 0.18 + (h2 - 0.5) * 0.85);
        var bottomY = select(1.15 + 1.65 * h3, -0.02, i < 14);
        var rimDirX = 1.0;
        if (i < 5) {
            rootXZ = vec2f(-2.62 + (h1 - 0.5) * 0.82, 0.45 + (h2 - 0.5) * 1.15);
            bottomY = select(1.15 + 2.15 * h3, 0.06, i < 2);
            rimDirX = -1.0;
        } else if (i < 11) {
            rootXZ = vec2f(1.92 + (h1 - 0.5) * 0.75, 1.38 + (h2 - 0.5) * 1.05);
            bottomY = select(0.90 + 1.85 * h3, -0.02, i < 9);
            rimDirX = 1.0;
        }

        let a = dot(ray.xz, ray.xz);
        if (a < 1e-5) { continue; }
        var tHit = -dot(eye.xz - rootXZ, ray.xz) / a;
        if (tHit <= 0.7 || tHit >= outT) { continue; }

        let hp0 = eye + ray * tHit;
        let uRim0 = max(0.0, (hp0.y - 3.9) / 2.9);
        let rimArch0 = uRim0 * uRim0 * (1.85 + 0.65 * h3);
        let sway0 = 0.055 * sin(t + fi * 1.45) * sat((7.0 - hp0.y) / 6.4);
        var cPos = rootXZ + vec2f(
            sway0 + rimDirX * rimArch0 + 0.11 * sin(hp0.y * 0.62 + fi * 2.1) + 0.042 * cos(hp0.y * 1.45 - fi * 1.3),
            0.08 * cos(hp0.y * 0.58 - fi * 1.7) + rimArch0 * 0.20 * (h2 - 0.4)
        );
        tHit = -dot(eye.xz - cPos, ray.xz) / a;
        if (tHit <= 0.7 || tHit >= outT) { continue; }

        let hp = eye + ray * tHit;
        if (hp.y < bottomY || hp.y > 14.5) { continue; }
        let uRim = max(0.0, (hp.y - 3.9) / 2.9);
        let rimArch = uRim * uRim * (1.85 + 0.65 * h3);
        let sway = 0.055 * sin(t + fi * 1.45) * sat((7.0 - hp.y) / 6.4);
        cPos = rootXZ + vec2f(
            sway + rimDirX * rimArch + 0.11 * sin(hp.y * 0.62 + fi * 2.1) + 0.042 * cos(hp.y * 1.45 - fi * 1.3),
            0.08 * cos(hp.y * 0.58 - fi * 1.7) + rimArch * 0.20 * (h2 - 0.4)
        );

        let dVec = hp.xz - cPos;
        let dRoot = length(dVec);
        let thick = (0.017 + 0.023 * h2) * (0.68 + 0.68 * sat((hp.y - 0.6) / 6.4));

        let frondZone = smoothstep(3.2, 5.2, hp.y) * (1.0 - smoothstep(7.8, 9.6, hp.y));
        let fSide = select(-1.0, 1.0, h1 > 0.5);
        let lat = (dVec.x * fSide + dVec.y * 0.35 * fSide);
        let droopCoord = hp.y + 1.65 * max(0.0, lat) * max(0.0, lat);
        let frondBand = fract(droopCoord * 1.35 + h3 * 5.0);
        let frondPresence = step(0.45, hash21(vec2f(floor(droopCoord * 1.35 + h3 * 5.0), fi * 9.0 + 3.0))) * frondZone;
        let frondLen = (0.14 + 0.18 * h3) * smoothstep(0.05, 0.35, frondBand) * (1.0 - smoothstep(0.42, 0.92, frondBand));
        let pinnae = 0.55 + 0.45 * sin(lat * 68.0 - hp.y * 22.0);
        let inFrond = frondPresence * step(0.0, lat) * step(lat, frondLen * pinnae) * step(abs(dVec.y), 0.065);

        let hitStalk = (dRoot < thick);
        let hitLeaf = (inFrond > 0.5);
        if (hitStalk || hitLeaf) {
            let barkGrain = noise2(vec2f(fi * 5.0, hp.y * 12.0));
            var col = vec3f(0.0);
            if (hitStalk) {
                let rim = smoothstep(0.35, 1.0, dRoot / max(0.004, thick));
                let bark = mix(vec3f(0.020, 0.015, 0.010), vec3f(0.084, 0.062, 0.036), barkGrain * 0.65 + 0.35 * sat(hp.y / 7.2));
                let beamTouch = exp(-length(hp.xz - vec2f(0.05, 1.45)) * 0.32);
                let rimLit = mix(vec3f(0.14, 0.32, 0.24), vec3f(0.56, 0.60, 0.26), sat(hp.y / 6.5)) * rim * (0.35 + 0.65 * beamTouch) * sBoost;
                col = bark + rimLit * 0.52;
            } else {
                let tipFade = sat(lat / max(0.04, frondLen));
                let darkFern = vec3f(0.022, 0.072, 0.014) * fBoost;
                let backlitFern = vec3f(0.18, 0.38, 0.065) * fBoost * sBoost;
                col = mix(darkFern, backlitFern, sat(0.28 + 0.58 * tipFade + 0.24 * pinnae));
            }
            outT = tHit;
            outCol = col;
            hit = true;
        }
    }
    return RootHit(hit, outT, outCol);
}

fn shadeKarst(p : vec3f, nIn : vec3f, ray : vec3f, t : f32, isRefl : bool) -> vec3f {
    let sBoost = 0.55 + 0.85 * sat(uniforms.sunbeam);
    let fBoost = 0.55 + 0.85 * sat(uniforms.foliage);
    let cBoost = 0.45 + 0.90 * sat(uniforms.caustics);

    let ang = atan2(p.z - 1.3, p.x);
    let wallUV = vec2f(ang * 5.8, p.y * 1.85);
    let topUV = p.xz * 0.72;
    let roofMix = smoothstep(0.30, 0.78, abs(nIn.y));

    var macroStrat = 0.5;
    var vertFissure = 0.5;
    var fineGrain = 0.5;
    var microPore = 0.5;
    var shoreGrit = 0.5;
    var shoreCrack = 0.5;
    let isShore = (1.0 - smoothstep(0.0, 2.4, p.y)) * (1.0 - smoothstep(-3.4, -1.5, p.x));
    if (isRefl) {
        macroStrat = noise2(vec2f(ang * 4.5, p.y * 3.2));
    } else {
        macroStrat = fbm4(vec2f(ang * 5.0, p.y * 3.4));
        vertFissure = fbm4(vec2f(ang * 14.0, p.y * 1.1));
        fineGrain = noise2(mix(wallUV * 12.0, topUV * 16.0, roofMix));
        microPore = noise2(mix(wallUV * 32.0, topUV * 42.0, roofMix));
        shoreGrit = noise2(p.xz * 22.0 + vec2f(p.y * 14.0, fineGrain * 2.4));
        shoreCrack = smoothstep(0.16, 0.42, abs(noise2(p.xz * 5.8 + vec2f(p.y * 3.2)) - 0.5) * 2.0);
    }
    let crevice = smoothstep(0.20, 0.72, macroStrat * 0.45 + vertFissure * 0.55) * mix(1.0, 0.35 + 0.65 * shoreCrack, isShore);

    var n = nIn;
    if (!isRefl) {
        let bump = vec3f(
            (vertFissure - 0.5) * 0.30 + (fineGrain - 0.5) * 0.18 + (shoreGrit - 0.5) * 0.34 * isShore,
            (macroStrat - 0.5) * 0.28 + (microPore - 0.5) * 0.16 + (shoreCrack - 0.5) * 0.24 * isShore,
            (fineGrain - 0.5) * 0.26 - (vertFissure - 0.5) * 0.18 + (microPore - 0.5) * 0.30 * isShore
        );
        n = normalize(nIn + bump);
    }

    let darkCrevice = vec3f(0.026, 0.022, 0.015);
    let warmKarst = mix(vec3f(0.155, 0.124, 0.082), vec3f(0.335, 0.278, 0.195), sat(fineGrain * 0.45 + macroStrat * 0.25 + microPore * 0.18 + shoreGrit * 0.22 * isShore));
    var rockCol = mix(darkCrevice, warmKarst, sat(0.22 + 0.78 * crevice));

    let mossPatch = smoothstep(0.28, 0.76, n.y) * smoothstep(0.32, 0.72, vertFissure * 0.52 + fineGrain * 0.30 + shoreGrit * 0.28 * isShore);
    let fernRim = smoothstep(3.9, 5.6, p.y) * (1.0 - smoothstep(3.4, 5.6, length(p.xz - vec2f(0.05, 1.85)))) * smoothstep(0.38, 0.76, fineGrain * 0.6 + vertFissure * 0.4);
    rockCol = mix(rockCol, vec3f(0.036, 0.098, 0.022) * fBoost, sat(mossPatch * (0.68 + 0.22 * isShore)));
    rockCol = mix(rockCol, vec3f(0.068, 0.195, 0.032) * fBoost, sat(fernRim * 0.85));

    let wetLine = 1.0 - smoothstep(0.0, 0.82, p.y);
    rockCol *= mix(1.0, 0.44, wetLine);

    let toSky = vec3f(0.05, 7.6, 1.85) - p;
    let skyDist = length(toSky);
    let skyDir = toSky / max(0.1, skyDist);
    let ndlSky = sat(dot(n, skyDir));
    let rimSun = smoothstep(0.2, 1.0, sat(dot(n, normalize(vec3f(0.22, 0.92, -0.32)))));
    let openFactor = 1.0 / (1.0 + 0.042 * skyDist * skyDist);
    let shoreSun = exp(-length(p.xz - vec2f(-3.2, -1.6)) * 0.48) * smoothstep(-0.2, 0.7, n.y) * (1.0 - smoothstep(0.0, 1.6, p.y));
    let directSky = vec3f(1.85, 1.98, 1.72) * (ndlSky * openFactor * 2.25 + shoreSun * 1.45 * rimSun) * sBoost;

    let poolBounceDist = length(p.xz - vec2f(-0.6, 0.8));
    let upCaust = select(evalCausticWeb(p.xz * 0.38 + vec2f(p.y * 0.16), t), 0.35, isRefl);
    let bounceAtten = (0.35 + 0.65 * sat(-n.y * 0.5 + 0.5)) / (1.0 + 0.055 * poolBounceDist * poolBounceDist + 0.06 * p.y * p.y);
    let waterBounce = vec3f(0.075, 0.42, 0.40) * (0.42 + 0.75 * upCaust * cBoost) * bounceAtten * sBoost;

    let ao = 0.24 + 0.76 * crevice;
    var col = rockCol * ao * (vec3f(0.032, 0.048, 0.046) + directSky + waterBounce);

    if (!isRefl) {
        let refl = reflect(ray, n);
        let wetSpec = pow(sat(dot(refl, skyDir)), 24.0) * (0.08 + 0.34 * wetLine + 0.14 * mossPatch) * openFactor;
        col += vec3f(0.45, 0.78, 0.74) * wetSpec * sBoost;
    }
    return col;
}

struct CaveHit {
    col : vec3f,
    dist : f32,
};

fn traceCavern(eye : vec3f, ray : vec3f, maxT : f32, t : f32, isRefl : bool) -> CaveHit {
    var hitDist = maxT;
    var tm = select(0.25, 0.18, isRefl);
    let maxSteps = select(44, 18, isRefl);
    var hitRock = false;
    var hp = eye;

    for (var i : i32 = 0; i < 44; i = i + 1) {
        if (i >= maxSteps || tm >= maxT) { break; }
        let p = eye + ray * tm;
        if (p.y > 7.9 && ray.y > 0.0) { break; }
        let d = mapCenote(p);
        if (d < 0.022) {
            hitDist = tm;
            hp = p;
            hitRock = true;
            break;
        }
        tm += max(0.042, d * 0.80);
    }

    if (!hitRock && tm < maxT) {
        let pEnd = eye + ray * tm;
        if (pEnd.y < 5.6 || length(pEnd.xz - vec2f(0.05, 1.85)) > 5.2) {
            hitRock = true;
            hitDist = tm;
            hp = pEnd;
        }
    }

    var col = evalJungleSkylight(ray, t);
    if (hitRock) {
        let e = select(0.028, 0.05, isRefl);
        let d0 = mapCenote(hp);
        let n = normalize(vec3f(
            mapCenote(hp + vec3f(e, 0.0, 0.0)) - d0,
            mapCenote(hp + vec3f(0.0, e, 0.0)) - d0,
            mapCenote(hp + vec3f(0.0, 0.0, e)) - d0
        ) + vec3f(1e-6));
        col = shadeKarst(hp, n, ray, t, isRefl);
    }

    if (!isRefl) {
        let rHit = traceLianaRoots(eye, ray, hitDist, t);
        if (rHit.hit) {
            hitDist = rHit.t;
            col = rHit.col;
        }
    }
    return CaveHit(col, hitDist);
}

fn shadeCenotePool(p : vec3f, ray : vec3f, t : f32) -> vec3f {
    let sBoost = 0.55 + 0.85 * sat(uniforms.sunbeam);
    let cBoost = sat(uniforms.caustics);
    let clar = sat(uniforms.clarity);
    let ripAmp = 0.008 + 0.030 * sat(uniforms.ripples);

    let adv1 = vec2f(0.24 * cos(t), 0.20 * sin(t));
    let adv2 = vec2f(-0.19 * sin(t), 0.26 * cos(t));
    let w1 = noise2(p.xz * 2.1 + adv1);
    let w2 = noise2(p.xz * 4.8 + adv2);
    let dCenter = length(p.xz - vec2f(-0.6, 0.6));
    let dripRing = sin(dCenter * 8.0 - t * 2.0) * exp(-dCenter * 0.55) * 0.016 * sat(uniforms.ripples);
    let wn = normalize(vec3f((w1 - 0.5) * ripAmp + dripRing, 1.0, (w2 - 0.5) * ripAmp + dripRing));

    let refractDir = normalize(vec3f(ray.x * 0.75, min(-0.22, ray.y * 0.90), ray.z * 0.75));
    let shallowShelf = 1.0 - smoothstep(-3.5, 1.5, p.x + 0.75 * sin(p.z * 0.68));
    let shelfMacro = fbm4(p.xz * 0.62);
    var bedDepth = mix(4.9, 0.48, shallowShelf) - 0.45 * shelfMacro;
    bedDepth = clamp(bedDepth, 0.34, 5.4);
    let subT = bedDepth / max(0.22, -refractDir.y);
    let bedXZ = p.xz + refractDir.xz * subT;

    let bedStep = fbm4(bedXZ * 1.15);
    let bedCrack = noise2(bedXZ * 4.6 + vec2f(bedStep * 1.8, -bedStep * 1.4));
    let bedGrit = noise2(bedXZ * 14.5 + vec2f(bedCrack * 1.2, -bedStep * 1.5));
    let slabTop = smoothstep(0.34, 0.68, bedStep + (bedCrack - 0.5) * 0.22);
    let dropCrevice = smoothstep(0.14, 0.42, abs(bedStep - 0.48) * 3.2 + bedCrack * 0.35);
    let darkAbyssRock = vec3f(0.018, 0.036, 0.032);
    let sunlitLimestone = vec3f(0.28, 0.33, 0.23) * (0.72 + 0.44 * bedGrit);
    let mossyBoulder = vec3f(0.065, 0.125, 0.058);
    var bedRock = mix(darkAbyssRock, sunlitLimestone, slabTop * dropCrevice);
    bedRock = mix(bedRock, mossyBoulder, smoothstep(0.52, 0.84, bedCrack) * slabTop * 0.55);

    let beamPool = exp(-sq(length((p.xz - vec2f(-1.20, -0.35)) * vec2f(0.33, 0.35))));
    let shadowDapple = smoothstep(0.26, 0.74, noise2(bedXZ * 0.85 + vec2f(0.15 * sin(t), -0.12 * cos(t))));
    let sunZone = beamPool * (0.28 + 0.72 * shadowDapple) * (0.35 + 0.65 * slabTop);
    let causticNet = evalCausticWeb(bedXZ * 0.84, t) * (0.14 + 1.18 * sunZone) * dropCrevice * cBoost;
    let bedLit = bedRock * (vec3f(0.035, 0.14, 0.17) + vec3f(0.85, 1.32, 1.12) * sunZone * sBoost)
               + vec3f(0.42, 1.32, 1.18) * causticNet * (0.45 + 0.72 * clar) * sBoost;

    let absorb = mix(vec3f(0.58, 0.14, 0.11), vec3f(0.32, 0.062, 0.052), clar);
    let trans = exp(-absorb * subT * 1.02);
    let deepTeal = mix(vec3f(0.004, 0.036, 0.056), vec3f(0.012, 0.122, 0.152), beamPool * 0.70 + 0.12) * (0.55 + 0.55 * sBoost);
    let underwater = mix(deepTeal, bedLit, trans);

    var bounce = reflect(ray, wn);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);
    let reflHit = traceCavern(p + vec3f(0.0, 0.02, 0.0), bounce, 34.0, t, true);

    let fres = mix(0.06, 0.86, pow(1.0 - sat(dot(wn, -ray)), 3.2));
    var col = mix(underwater, reflHit.col * 0.82, fres);

    let sunDir = normalize(vec3f(0.22, 0.92, -0.32));
    let rippleCrest = smoothstep(0.62, 0.92, w1 * 0.55 + w2 * 0.45);
    let glint = pow(sat(dot(bounce, sunDir)), 72.0) * (0.35 + 1.15 * beamPool) * sBoost * (1.10 + 0.75 * rippleCrest);
    let sheen = pow(sat(dot(bounce, sunDir)), 18.0) * rippleCrest * beamPool * 0.18 * sat(uniforms.ripples) * sBoost;
    col += vec3f(0.92, 1.0, 0.96) * (glint + sheen);
    return col;
}

fn applySunbeams(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, t : f32) -> vec3f {
    let sBoost = sat(uniforms.sunbeam);
    let mBoost = 0.35 + 0.95 * sat(uniforms.mist);

    let fog = 1.0 - exp(-max(0.0, min(depth, 28.0) - 6.0) * (0.010 + 0.016 * sat(uniforms.mist)));
    let fogCol = vec3f(0.022, 0.068, 0.074) * (0.50 + 0.50 * sBoost);
    var outCol = mix(col, fogCol, fog * 0.42);

    if (sBoost > 0.02 && ray.z > 0.10) {
        var shaftAcc = vec3f(0.0);
        for (var k : i32 = 0; k < 5; k = k + 1) {
            let sz = -0.5 + f32(k) * 1.35;
            let st = (sz - eye.z) / ray.z;
            if (st <= 1.0 || st >= depth) { continue; }
            let sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 7.6) { continue; }
            let beamCenter = vec2f(0.28 - (7.4 - sp.y) * 0.20, 1.80 - (7.4 - sp.y) * 0.18);
            let dBeam = length(sp.xz - beamCenter);
            let coneR = mix(1.95, 3.15, sat((7.4 - sp.y) / 7.4));
            let env = exp(-sq(dBeam / max(0.45, coneR * 0.62)));
            let rayCoord = (sp.x - beamCenter.x) * 2.45 + (7.4 - sp.y) * 0.12 + 0.18 * sin(t + f32(k) * 0.85);
            let gobo = pow(sat(0.5 + 0.5 * sin(rayCoord * 3.2) * cos(rayCoord * 1.55 + f32(k) * 0.7)), 1.75);
            let wisp = 0.68 + 0.32 * noise2(vec2f(sp.x * 0.65 + 0.22 * sin(t), sp.y * 0.50 - 0.16 * cos(t)));
            let heightFade = smoothstep(0.0, 1.1, sp.y) * (1.0 - smoothstep(6.7, 7.6, sp.y));
            let shaftCol = mix(vec3f(0.18, 0.82, 0.74), vec3f(0.86, 1.05, 0.88), sat(sp.y / 6.8));
            shaftAcc += shaftCol * env * (0.22 + 0.78 * gobo) * wisp * heightFade * 0.115;
        }
        outCol += shaftAcc * sBoost * mBoost;
    }
    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;

    let dSweep = (sat(uniforms.drift) - 0.5) * 3.4;
    let altShift = (sat(uniforms.altitude) - 0.5) * 1.1;
    let eye = vec3f(
        dSweep + 0.18 * sin(t),
        1.48 + altShift + 0.05 * cos(t),
        -7.6
    );
    let lookAt = vec3f(
        -0.12 + dSweep * 0.25,
        2.35 + altShift * 0.30,
        2.5
    );
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.82 + right * uv.x + up * uv.y);

    var poolT = 40.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        poolT = -eye.y / ray.y;
    }

    let caveHit = traceCavern(eye, ray, min(poolT + 0.05, 36.0), t, false);
    var col = caveHit.col;
    var depth = caveHit.dist;

    if (poolT < caveHit.dist && poolT < 36.0) {
        depth = poolT;
        col = shadeCenotePool(eye + ray * poolT, ray, t);
    }

    col = applySunbeams(eye, ray, col, depth, t);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

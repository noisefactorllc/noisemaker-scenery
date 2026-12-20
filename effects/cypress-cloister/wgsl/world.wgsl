// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunlight: f32,
    sunAngle: f32,
    cypress: f32,
    patina: f32,
    warmth: f32,
    _pad0: f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const BAY_Z : f32 = 4.2;
const PERIOD_Z : f32 = 25.2;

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

fn sdSeg(p : vec3f, a : vec3f, b : vec3f, ra : f32, rb : f32) -> f32 {
    let pa = p - a;
    let ba = b - a;
    let h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

fn evalTuscanSky(rd : vec3f, sunDir : vec3f) -> vec3f {
    let sBoost = 0.55 + 0.60 * sat(uniforms.sunlight);
    let up = sat(rd.y);
    let sunDot = sat(dot(rd, sunDir));
    let az = atan2(rd.x, max(rd.z, 0.001));

    let zenCol = vec3f(0.22, 0.42, 0.68);
    let midCol = vec3f(0.52, 0.64, 0.78);
    let horCol = vec3f(0.92, 0.80, 0.58) * sBoost;
    var sky = mix(horCol, midCol, smoothstep(0.02, 0.28, up));
    sky = mix(sky, zenCol, smoothstep(0.24, 0.76, up));
    sky += vec3f(0.88, 0.72, 0.42) * pow(max(1e-4, sunDot), 10.0) * 0.36 * sBoost;

    let hillBase = 0.115 + 0.055 * sin(az * 3.2 - 0.6) + 0.024 * cos(az * 7.5 + 0.8);
    let azW = az + 0.028 * (fbm4(vec2f(az * 9.0, 1.7)) - 0.5);
    let cypSpires = 0.036 * pow(max(0.0, noise2(vec2f(azW * 42.0, 3.1)) - 0.48) * 1.92, 1.8) * sat(uniforms.cypress);
    let ridgeH = hillBase + cypSpires;
    if (rd.y < ridgeH) {
        let hillTex = fbm4(vec2f(az * 24.0, rd.y * 32.0));
        var hillCol = mix(vec3f(0.18, 0.25, 0.16), vec3f(0.48, 0.43, 0.30), sat(hillTex * 0.6 + 0.35));
        hillCol = mix(hillCol, vec3f(0.76, 0.68, 0.52) * sBoost, 0.48);
        sky = mix(sky, hillCol, 1.0 - smoothstep(ridgeH - 0.004, ridgeH, rd.y));
    }

    if (rd.y < 0.092) {
        let wallMix = (1.0 - smoothstep(0.084, 0.092, rd.y)) * smoothstep(0.06, 0.28, az);
        var roofCol = select(vec3f(0.46, 0.38, 0.28), vec3f(0.36, 0.18, 0.11), rd.y > 0.068);
        roofCol = mix(roofCol, vec3f(0.70, 0.62, 0.48) * sBoost, 0.38);
        sky = mix(sky, roofCol, wallMix * 0.82);
    }
    return sky;
}

fn mapCloister(p : vec3f, zScroll : f32, forShadow : bool) -> vec2f {
    let pzLin = p.z + zScroll;
    let bIdx = floor(pzLin / BAY_Z);
    let bMod = wrapMod(bIdx, 6.0);
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let pierZ = abs(abs(bz) - 0.5 * BAY_Z);

    let floorY = select(-0.06, 0.0, p.x < 2.45);
    let dFloor = p.y - floorY;
    var best = vec2f(dFloor, select(4.0, 1.0, p.x < 2.45));

    if (p.x < 2.85) {
        var dWallL = p.x + 2.20;
        let isDoorBay = step(0.5, wrapMod(bMod, 2.0));
        let dDoorCut = sdBox(vec3f(p.x + 2.22, p.y - 1.18, bz), vec3f(0.30, 1.18, 0.58));
        let dWinCut = max(
            sdBox(vec3f(p.x + 2.22, p.y - 1.65, bz), vec3f(0.28, 0.62, 0.44)),
            length(vec2f(bz, max(0.0, p.y - 2.02))) - 0.44
        );
        let dOpeningCut = select(dWinCut, dDoorCut, isDoorBay > 0.5);
        dWallL = max(dWallL, -dOpeningCut);
        let dRecessBack = max(p.x + 2.46, dOpeningCut - 0.04);

        let dCorbel = sdBox(vec3f(p.x + 2.06, p.y - 3.05, pierZ), vec3f(0.18, 0.24, 0.18));
        let dPilaster = sdBox(vec3f(p.x + 2.15, p.y - 1.50, pierZ), vec3f(0.07, 1.55, 0.16));
        let dLeft = min(dWallL, min(dCorbel, dPilaster));

        var dTrim = sdBox(vec3f(p.x + 2.12, p.y - 1.00, bz), vec3f(0.16, 0.06, 0.54));
        if (isDoorBay > 0.5) {
            let dLintel = sdBox(vec3f(p.x + 2.16, p.y - 2.42, bz), vec3f(0.12, 0.10, 0.72));
            let dJamb = sdBox(vec3f(p.x + 2.18, p.y - 1.18, abs(bz) - 0.62), vec3f(0.10, 1.22, 0.08));
            dTrim = min(dLintel, dJamb);
        }

        let dVaultLong = 2.24 - length(vec2f(p.x, max(0.0, p.y - 3.05)));
        let dVaultCross = 2.24 - length(vec2f(bz, max(0.0, p.y - 3.05)));
        var dVault = max(dVaultLong, dVaultCross);
        dVault = max(dVault, max(-2.30 - p.x, p.x - 2.38));
        let dPlaster = min(dLeft, dVault);
        if (dPlaster < best.x) { best = vec2f(dPlaster, 2.0); }
        if (!forShadow && dRecessBack < best.x) { best = vec2f(dRecessBack, 8.0); }

        let dParapet = sdBox(vec3f(p.x - 2.15, p.y - 0.44, bz), vec3f(0.24, 0.45, BAY_Z * 0.52));
        let dCoping = sdBox(vec3f(p.x - 2.15, p.y - 0.92, bz), vec3f(0.30, 0.06, BAY_Z * 0.52));

        let colH = p.y - 0.98;
        let colR = mix(0.205, 0.168, sat(colH / 2.05));
        let dShaft = max(length(vec2f(p.x - 2.15, pierZ)) - colR, max(-colH, colH - 1.98));
        let dBase = sdBox(vec3f(p.x - 2.15, p.y - 1.04, pierZ), vec3f(0.25, 0.08, 0.25));
        let capBell = max(length(vec2f(p.x - 2.15, pierZ)) - mix(0.17, 0.27, sat((p.y - 2.86) / 0.26)), abs(p.y - 2.99) - 0.13);
        let capAbacus = sdBox(vec3f(p.x - 2.15, p.y - 3.16, pierZ), vec3f(0.30, 0.06, 0.30));

        let dSpandrelBox = sdBox(vec3f(p.x - 2.15, p.y - 4.35, bz), vec3f(0.24, 1.25, BAY_Z * 0.52));
        let archCut = length(vec2f(bz, max(0.0, p.y - 3.22))) - 1.80;
        let dArcade = max(dSpandrelBox, -archCut);

        let dStone = min(min(dTrim, min(dParapet, dCoping)), min(min(dShaft, dBase), min(min(capBell, capAbacus), dArcade)));
        if (dStone < best.x) { best = vec2f(dStone, 3.0); }
    }

    if (!forShadow && p.x > 2.55 && p.x < 18.0) {
        let hBump = 0.035 * sin(p.x * 9.0 + pzLin * 6.0) * cos(p.y * 8.0 - pzLin * 5.0);
        let dHedge1 = sdBox(vec3f(p.x - 3.85, p.y - 0.32, bz), vec3f(0.30, 0.32, 1.65)) - 0.05 + hBump;
        let dHedge2 = sdBox(vec3f(p.x - 7.80, p.y - 0.38, bz), vec3f(0.36, 0.38, 1.80)) - 0.05 + hBump;
        let dHedge = min(dHedge1, dHedge2);
        if (dHedge < best.x) { best = vec2f(dHedge, 4.0); }

        if (wrapMod(bMod, 2.0) < 0.5) {
            let qP = vec3f(p.x - 4.85, p.y - 0.34, bz - 0.45);
            let potR = mix(0.22, 0.34, sat((qP.y + 0.34) / 0.68));
            let dPot = max(length(qP.xz) - potR, abs(qP.y) - 0.34);
            if (dPot < best.x) { best = vec2f(dPot, 7.0); }
        }

        let cBoost = sat(uniforms.cypress);
        if (cBoost > 0.05) {
            let h1 = hash21(vec2f(bMod * 7.1 + 3.0, 17.3));
            let h2 = hash21(vec2f(bMod * 11.3 + 5.0, 29.7));
            let h3 = hash21(vec2f(bMod * 17.9 + 9.0, 41.1));

            let cypX = 6.4 + 4.2 * h1;
            let cypZ = (h2 - 0.5) * 2.5;
            let cypH = (5.6 + 2.8 * h3) * (0.55 + 0.45 * cBoost);
            let qC = vec3f(p.x - cypX - 0.14 * sin(p.y * 0.5 + h1 * 5.0), p.y - 0.45, bz - cypZ);
            let uC = sat(qC.y / max(1.0, cypH));
            let cAng = atan2(qC.z, qC.x);
            let cypRad = (0.56 * sin(uC * PI * 0.86 + 0.16) * (1.0 - 0.78 * sq(uC))) * (0.72 + 0.28 * cBoost);
            let tuft = 0.048 * sin(cAng * 7.0 + qC.y * 3.8 + h2 * 5.0) + 0.032 * cos(cAng * 13.0 - qC.y * 9.5);
            let dCyp = max(length(qC.xz) - (cypRad + tuft * (1.0 - 0.5 * uC)), max(-qC.y, qC.y - cypH)) * 0.72;
            if (dCyp < best.x) { best = vec2f(dCyp, 5.0); }

            if (h3 > 0.22) {
                let oliX = 4.35 + 1.95 * h2;
                let oliZ = (0.5 - h1) * 2.2;
                let pO = vec3f(p.x - oliX, p.y, bz - oliZ);
                let dBnd = length(pO - vec3f(0.0, 2.0, 0.0)) - 2.35;
                if (dBnd < best.x) {
                    let forkPt = vec3f(0.08 * (h1 - 0.5), 1.38, 0.08 * (h2 - 0.5));
                    let dTr = sdSeg(pO, vec3f(0.0, -0.1, 0.0), forkPt, 0.145, 0.105);
                    let dBr1 = sdSeg(pO, forkPt, vec3f(-0.62, 2.22, 0.44), 0.085, 0.042);
                    let dBr2 = sdSeg(pO, forkPt, vec3f(0.58, 2.15, -0.48), 0.082, 0.040);
                    let dBr3 = sdSeg(pO, forkPt, vec3f(0.08, 2.48, 0.16), 0.078, 0.038);
                    let dWoodO = min(min(dTr, dBr1), min(dBr2, dBr3));

                    let leafJit = 0.048 * sin(pO.x * 11.0 + pO.z * 9.0) * cos(pO.y * 12.0 - pO.x * 7.0);
                    let dC1 = length((pO - vec3f(-0.68, 2.46, 0.48)) * vec3f(0.85, 1.25, 0.85)) - (0.58 + 0.14 * h1);
                    let dC2 = length((pO - vec3f(0.64, 2.38, -0.52)) * vec3f(0.88, 1.22, 0.88)) - (0.56 + 0.14 * h2);
                    let dC3 = length((pO - vec3f(0.06, 2.78, 0.12)) * vec3f(0.95, 1.30, 0.95)) - (0.54 + 0.12 * h3);
                    let dC4 = length((pO - vec3f(-0.22, 2.16, -0.46)) * vec3f(0.92, 1.25, 0.92)) - (0.48 + 0.10 * h1);
                    let dC5 = length((pO - vec3f(0.32, 2.62, 0.46)) * vec3f(0.90, 1.28, 0.90)) - (0.46 + 0.12 * h2);
                    let dCrown = (min(min(dC1, dC2), min(dC3, min(dC4, dC5))) + leafJit) * 0.72;
                    let dOlive = min(dWoodO, dCrown);
                    if (dOlive < best.x) {
                        best = vec2f(dOlive, select(6.0, 8.0, dWoodO < dCrown));
                    }
                }
            }
        }
    }

    return best;
}

fn evalCloisterShadow(p : vec3f, sunDir : vec3f, zScroll : f32) -> f32 {
    var sh = 1.0;
    var st = 0.08;
    for (var i : i32 = 0; i < 24; i = i + 1) {
        let sp = p + sunDir * st;
        if (sp.x > 2.75 || sp.y > 5.4) { break; }
        let d = mapCloister(sp, zScroll, true).x;
        if (d < 0.005) { return 0.0; }
        sh = min(sh, smoothstep(0.0, 0.065 + 0.014 * st, d));
        st += max(0.045, d * 0.62);
    }
    return sh;
}

fn shadeCloister(p : vec3f, nIn : vec3f, matId : f32, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let sBoost = 0.55 + 0.70 * sat(uniforms.sunlight);
    let patAmt = sat(uniforms.patina);
    let warmAmt = 0.55 + 0.70 * sat(uniforms.warmth);

    var sh = 1.0;
    if (matId < 3.5 && p.x < 2.45) {
        sh = evalCloisterShadow(p + nIn * 0.03, sunDir, zScroll);
    }

    var n = nIn;
    var albedo = vec3f(0.5);
    var spec = 0.0;

    if (matId < 1.5) {
        let tUV = vec2f(p.x * 2.8, pzLin * (68.0 / PERIOD_Z));
        let cell = floor(tUV);
        let f = fract(tUV);
        let parity = wrapMod(cell.x + cell.y, 2.0);
        let bUV = select(vec2f(f.y * 2.0, f.x), vec2f(f.x * 2.0, f.y), parity < 0.5);
        let bf = fract(bUV);
        let edgeDist = min(min(bf.x, 1.0 - bf.x), min(bf.y, 1.0 - bf.y));
        let grout = 1.0 - smoothstep(0.018, 0.070, edgeDist);
        let bevel = smoothstep(0.05, 0.14, edgeDist) * (1.0 - smoothstep(0.14, 0.24, edgeDist));
        let bId = vec2f(cell.x * 2.0 + floor(bUV.x), wrapMod(cell.y, 68.0));
        let bh = hash21(bId + vec2f(11.0, 29.0));
        let wear = fbm3Z(vec2f(p.x * 1.4, pzLin * (18.0 / PERIOD_Z)), 18.0);
        let fine = noise2Z(vec2f(p.x * 14.0, pzLin * (252.0 / PERIOD_Z)), 252.0);

        let tileWarm = vec3f(0.48, 0.25, 0.15);
        let tilePale = vec3f(0.58, 0.37, 0.25);
        let tileDark = vec3f(0.28, 0.14, 0.088);
        albedo = mix(tileDark, tileWarm, sat(bh * 0.62 + wear * 0.38));
        albedo = mix(albedo, tilePale, smoothstep(0.46, 0.86, wear) * 0.48 * patAmt);
        albedo = mix(albedo, vec3f(0.11, 0.085, 0.068), grout * 0.64);
        n = normalize(nIn + vec3f((fine - 0.5) * 0.16 + (bevel - grout) * 0.18, 0.0, (bh - 0.5) * 0.12 + (bevel - grout) * 0.14));
        let hVec = normalize(sunDir - ray);
        spec = (pow(max(1e-4, sat(dot(n, hVec))), 42.0) * 0.42 + pow(max(1e-4, sat(dot(n, hVec))), 12.0) * 0.16) * sh * (1.0 - grout) * (0.65 + 0.55 * wear);
    } else if (matId < 2.5) {
        let blotch = fbm3Z(vec2f((p.x + p.y) * 1.1, pzLin * (12.0 / PERIOD_Z)), 12.0);
        let trowel = fbm3Z(vec2f(p.y * 4.5 + p.x * 3.8, pzLin * (54.0 / PERIOD_Z)), 54.0);
        let grain = noise2Z(vec2f(p.y * 10.0 + p.x * 8.0, pzLin * (150.0 / PERIOD_Z)), 150.0);
        let plasterLight = vec3f(0.52, 0.43, 0.31);
        let plasterAged = vec3f(0.28, 0.21, 0.145);
        albedo = mix(plasterLight, plasterAged, sat((blotch * 0.55 + trowel * 0.28 + grain * 0.17) * (0.42 + 0.58 * patAmt)));
        let vaultAO = mix(0.76, 1.0, 1.0 - smoothstep(2.4, 5.1, p.y));
        albedo *= vaultAO;
        n = normalize(nIn + vec3f((trowel - 0.5) * 0.22 + (grain - 0.5) * 0.12, (blotch - 0.5) * 0.18, (trowel - 0.5) * 0.20));
    } else if (matId < 3.5) {
        let courseY = fract(p.y * 2.4);
        let courseJoint = (1.0 - smoothstep(0.015, 0.055, min(courseY, 1.0 - courseY))) * (1.0 - smoothstep(0.85, 2.9, p.y));
        let pore = fbm3Z(vec2f(p.y * 3.2 + p.x * 2.0, pzLin * (50.0 / PERIOD_Z)), 50.0);
        let fine = noise2Z(vec2f(p.y * 16.0, pzLin * (300.0 / PERIOD_Z)), 300.0);
        let travPale = vec3f(0.56, 0.49, 0.38);
        let travWeath = vec3f(0.32, 0.27, 0.20);
        albedo = mix(travWeath, travPale, sat(0.45 + 0.45 * pore + 0.15 * fine - 0.35 * patAmt * (1.0 - pore)));
        albedo *= (1.0 - courseJoint * 0.35);
        n = normalize(nIn + vec3f((fine - 0.5) * 0.20, (pore - 0.5) * 0.18, (fine - 0.5) * 0.18));
    } else if (matId < 4.5) {
        let gTex = fbm3Z(vec2f(p.x * 3.5, pzLin * (60.0 / PERIOD_Z)), 60.0);
        let leaf = noise2Z(vec2f(p.x * 16.0, pzLin * (300.0 / PERIOD_Z)), 300.0);
        let isHedge = p.y > 0.04;
        albedo = select(
            mix(vec3f(0.09, 0.16, 0.042), vec3f(0.28, 0.34, 0.10), sat(gTex * 0.6 + leaf * 0.4)),
            mix(vec3f(0.032, 0.088, 0.028), vec3f(0.11, 0.20, 0.052), sat(gTex * 0.5 + leaf * 0.5)),
            isHedge
        );
    } else if (matId < 5.5) {
        let cMacro = fbm3Z(vec2f(p.y * 4.0 + p.x * 4.0, pzLin * (80.0 / PERIOD_Z)), 80.0);
        let cTex = noise2Z(vec2f(p.y * 18.0 + p.x * 14.0, pzLin * (360.0 / PERIOD_Z)), 360.0);
        albedo = mix(vec3f(0.015, 0.046, 0.019), vec3f(0.088, 0.155, 0.048), sat(cMacro * 0.45 + cTex * 0.55));
        n = normalize(nIn + vec3f((cTex - 0.5) * 0.38, (cMacro - 0.5) * 0.32, (cTex - 0.5) * 0.38));
    } else if (matId < 6.5) {
        let oMacro = fbm3Z(vec2f(p.y * 4.0 + p.x * 3.5, pzLin * (90.0 / PERIOD_Z)), 90.0);
        let oLeaf = noise2Z(vec2f(p.y * 26.0 + p.x * 22.0, pzLin * (500.0 / PERIOD_Z)), 500.0);
        let oTex = sat(oMacro * 0.42 + oLeaf * 0.58);
        albedo = mix(vec3f(0.062, 0.105, 0.052), vec3f(0.36, 0.42, 0.25), oTex);
        n = normalize(nIn + vec3f((oLeaf - 0.5) * 0.48, (oMacro - 0.5) * 0.40, (oLeaf - 0.5) * 0.48));
    } else if (matId < 7.5) {
        let potTex = noise2Z(vec2f(p.y * 10.0, pzLin * (200.0 / PERIOD_Z)), 200.0);
        albedo = mix(vec3f(0.42, 0.18, 0.10), vec3f(0.56, 0.28, 0.16), potTex);
    } else {
        let wGrain = noise2Z(vec2f(p.y * 20.0 + p.x * 12.0, pzLin * (240.0 / PERIOD_Z)), 240.0);
        let plank = 1.0 - smoothstep(0.02, 0.07, abs(fract(pzLin * (60.0 / PERIOD_Z)) - 0.5));
        albedo = mix(vec3f(0.055, 0.038, 0.026), vec3f(0.145, 0.105, 0.072), wGrain) * (1.0 - plank * 0.25);
        n = normalize(nIn + vec3f(0.0, (wGrain - 0.5) * 0.16, (wGrain - 0.5) * 0.20));
    }

    let ndl = sat(dot(n, sunDir));
    let inCorridor = 1.0 - smoothstep(-1.8, 3.0, p.x);
    let floorBounce = (0.35 + 0.65 * sat(-n.y * 0.55 + 0.45)) * (1.0 - smoothstep(0.2, 5.4, p.y)) * inCorridor;
    let skyAmb = mix(vec3f(0.12, 0.13, 0.16), vec3f(0.26, 0.27, 0.30), sat(n.y * 0.5 + 0.5));
    let warmBounce = vec3f(0.76, 0.46, 0.22) * floorBounce * 0.78 * warmAmt * sBoost;
    let sunCol = vec3f(1.50, 1.12, 0.68) * warmAmt * sBoost;

    return albedo * (skyAmb + warmBounce + sunCol * ndl * sh) + vec3f(1.10, 0.84, 0.50) * spec * sBoost;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 0.85 + 0.055 * sin(t);
    let altY = 1.68 + (sat(uniforms.altitude) - 0.5) * 0.62 + 0.025 * cos(2.0 * t);
    let eye = vec3f(-0.35 + swayX, altY, 0.0);
    let lookAt = vec3f(0.55 + swayX * 0.25, 1.92 + (sat(uniforms.altitude) - 0.5) * 0.28, 12.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    let sAng = mix(0.28, 0.68, sat(uniforms.sunAngle));
    let sunDir = normalize(vec3f(0.84, sAng, 0.32));

    let maxDist = 48.0;
    var col = evalTuscanSky(ray, sunDir);
    var bestT = maxDist;
    var hit = false;
    var hp = eye;
    var matId = 2.0;

    var tm = 0.22;
    for (var i : i32 = 0; i < 84; i = i + 1) {
        if (tm >= maxDist) { break; }
        let p = eye + ray * tm;
        if (p.y > 8.6 && ray.y > 0.0) { break; }
        let resC = mapCloister(p, zScroll, false);
        if (resC.x < 0.008 + 0.0012 * tm) {
            bestT = tm;
            hp = p;
            matId = resC.y;
            hit = true;
            break;
        }
        tm += max(0.018, resC.x * 0.78);
    }

    if (hit) {
        let e = 0.014;
        let d0 = mapCloister(hp, zScroll, false).x;
        let n = normalize(vec3f(
            mapCloister(hp + vec3f(e, 0.0, 0.0), zScroll, false).x - d0,
            mapCloister(hp + vec3f(0.0, e, 0.0), zScroll, false).x - d0,
            mapCloister(hp + vec3f(0.0, 0.0, e), zScroll, false).x - d0
        ) + vec3f(1e-6));
        col = shadeCloister(hp, n, matId, ray, zScroll, sunDir);

        let fog = 1.0 - exp(-max(0.0, bestT - 7.5) * 0.036);
        let farFade = smoothstep(30.0, 46.5, bestT);
        let hallEndCol = vec3f(0.072, 0.058, 0.046) * (0.65 + 0.45 * sat(uniforms.warmth));
        let yardHaze = vec3f(0.72, 0.65, 0.50) * (0.55 + 0.55 * sat(uniforms.sunlight));
        let hazeCol = mix(hallEndCol, yardHaze, smoothstep(2.15, 2.75, hp.x));
        col = mix(col, hazeCol, sat(max(fog * 0.62, farFade)));
    } else {
        let pEnd = eye + ray * maxDist;
        let inHallEnd = (1.0 - smoothstep(1.95, 2.45, pEnd.x)) * (1.0 - smoothstep(5.1, 5.9, pEnd.y)) * smoothstep(0.15, 0.65, ray.z);
        let hallEndCol = vec3f(0.072, 0.058, 0.046) * (0.65 + 0.45 * sat(uniforms.warmth));
        col = mix(col, hallEndCol, sat(inHallEnd));
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

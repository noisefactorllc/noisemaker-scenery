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
const PERIOD_Z : f32 = 24.0;
const BAY_Z : f32 = 3.0;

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
    let u2 = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2f(1.0, 0.0)), u2.x),
        mix(hash21(i + vec2f(0.0, 1.0)), hash21(i + vec2f(1.0, 1.0)), u2.x),
        u2.y
    );
}

fn noise2Z(p : vec2f, repY : f32) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u2 = f * f * (vec2f(3.0) - 2.0 * f);
    let y0 = wrapMod(i.y, repY);
    let y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2f(i.x, y0)), hash21(vec2f(i.x + 1.0, y0)), u2.x),
        mix(hash21(vec2f(i.x, y1)), hash21(vec2f(i.x + 1.0, y1)), u2.x),
        u2.y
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

fn sdBox(p : vec3f, b : vec3f) -> f32 {
    let q = abs(p) - b;
    return length(max(q, vec3f(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

fn sdSegment(p : vec3f, a : vec3f, b : vec3f, ra : f32, rb : f32) -> f32 {
    let pa = p - a;
    let ba = b - a;
    let h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

fn pathCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.78 * sin(a) - 0.26 * cos(2.0 * a + 0.45);
}

fn evalGardenSky(rd : vec3f, sunDir : vec3f) -> vec3f {
    let sb = 0.55 + 0.65 * sat(u.slot1.y);
    let up = sat(rd.y);
    let sunDot = sat(dot(rd, sunDir));
    let az = atan2(rd.x, max(rd.z, 0.001));

    let skyPale = vec3f(0.42, 0.56, 0.64);
    let skyGold = vec3f(0.88, 0.80, 0.54) * sb;
    var sky = mix(skyGold, skyPale, smoothstep(0.06, 0.55, up));
    sky += vec3f(0.68, 0.58, 0.34) * pow(max(1e-4, sunDot), 10.0) * 0.38 * sb;

    let treeLineFar = 0.36 + 0.14 * fbm4(vec2f(az * 5.8 + 1.1, 2.4)) + 0.04 * fbm4(vec2f(az * 19.0, 5.1));
    if (rd.y < treeLineFar) {
        let leafA = fbm4(vec2f(az * 28.0, rd.y * 32.0));
        let leafB = fbm4(vec2f(az * 68.0 + leafA * 1.8, rd.y * 74.0));
        let canTex = sat(leafA * 0.58 + leafB * 0.42);
        let deepTree = vec3f(0.036, 0.075, 0.022);
        let midTree = vec3f(0.14, 0.24, 0.055);
        let sunlitTree = vec3f(0.46, 0.54, 0.19) * sb;
        var treeCol = mix(deepTree, midTree, smoothstep(0.24, 0.65, canTex));
        treeCol = mix(treeCol, sunlitTree, sat(smoothstep(0.55, 0.88, canTex) * (0.45 + 0.55 * pow(max(1e-4, sunDot), 1.6))));
        treeCol = mix(treeCol, vec3f(0.62, 0.60, 0.38) * sb, (1.0 - smoothstep(0.0, 0.22, max(0.0, rd.y))) * 0.48);
        sky = mix(sky, treeCol, 1.0 - smoothstep(treeLineFar - 0.008, treeLineFar, rd.y));
    }

    if (rd.y > 0.18) {
        let cUV = rd.xz / (rd.y + 0.12);
        let cLeafA = fbm4(cUV * 3.4 + vec2f(2.1, -1.7));
        let cLeafB = fbm4(cUV * 8.2 + vec2f(cLeafA * 1.6, -cLeafA * 1.3));
        let canCov = smoothstep(0.18, 0.46, rd.y);
        let leafDens = smoothstep(0.16, 0.58, cLeafA * 0.56 + cLeafB * 0.44);
        let deepLeaf = vec3f(0.022, 0.062, 0.015);
        let midLeaf = vec3f(0.11, 0.21, 0.042);
        let wispLilac = vec3f(0.32, 0.20, 0.48);
        var overCol = mix(deepLeaf, midLeaf, sat(cLeafB * 0.72 + 0.18));
        overCol = mix(overCol, wispLilac, smoothstep(0.56, 0.86, cLeafA) * 0.55 * sat(u.slot1.x));
        let chink = smoothstep(0.84, 0.96, 1.0 - (cLeafA * 0.6 + cLeafB * 0.4));
        sky = mix(sky, overCol, sat(canCov * (0.78 + 0.22 * leafDens) * (1.0 - chink * 0.52)));
    }
    return sky;
}

fn gardenGroundY(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let cx = pathCenterX(pzLin);
    let ax = abs(xz.x - cx);
    let bankRise = smoothstep(1.32, 2.65, ax) * 0.22 + smoothstep(2.65, 5.6, ax) * 0.34;
    let hummock = (noise2Z(vec2f(xz.x * 1.4, pzLin * 1.0), 24.0) - 0.45) * 0.085 * smoothstep(1.25, 2.4, ax);
    return bankRise + hummock;
}

fn mapPergola(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let cx = pathCenterX(pzLin);
    let dx = p.x - cx;
    let ax = abs(dx);
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let pierZ = abs(abs(bz) - 0.5 * BAY_Z);

    let gY = gardenGroundY(p.xz, zScroll);
    let dGround = p.y - gY;
    var best = vec2f(dGround, 1.0);

    let curbBump = 0.015 * sin(pzLin * (40.0 * TAU / PERIOD_Z));
    let dCurb = sdBox(vec3f(ax - 1.26, p.y - 0.10, bz), vec3f(0.11, 0.12 + curbBump, BAY_Z * 0.52)) - 0.025;
    if (dCurb < best.x) { best = vec2f(dCurb, 2.0); }

    if (ax < 3.6 && p.y < 3.65) {
        let postX = 2.18;
        let dPost = max(length(vec2f(ax - postX, pierZ)) - 0.115, max(-0.2 - p.y, p.y - 3.16));

        let pSym = vec3f(ax, p.y, pierZ);
        let dBrace = sdSegment(pSym, vec3f(postX, 2.02, 0.0), vec3f(1.12, 3.04, 0.0), 0.072, 0.068);

        let dCrossBeam = sdBox(vec3f(ax - 1.20, p.y - 3.08, pierZ), vec3f(1.22, 0.095, 0.085));
        let dTopLongOut = sdBox(vec3f(ax - postX, p.y - 3.16, bz), vec3f(0.085, 0.085, BAY_Z * 0.52));
        let dTopLongMid = sdBox(vec3f(ax - 1.08, p.y - 3.22, bz), vec3f(0.055, 0.060, BAY_Z * 0.52));
        let dTopLongCtr = sdBox(vec3f(ax, p.y - 3.22, bz), vec3f(0.055, 0.060, BAY_Z * 0.52));
        let dRoofRafter = min(min(dTopLongOut, dTopLongMid), dTopLongCtr);

        let dRailLo = max(length(vec2f(ax - (postX + 0.05), p.y - 0.88)) - 0.055, -1.0);
        let dRailHi = max(length(vec2f(ax - (postX + 0.05), p.y - 1.82)) - 0.055, -1.0);

        let postAng = p.y * 4.4 + select(2.1, 0.0, dx > 0.0);
        let postCoil = vec2f(ax - postX - 0.145 * cos(postAng), pierZ - 0.145 * sin(postAng));
        let dPostVine = max(length(postCoil) - (0.042 + 0.010 * sin(p.y * 9.0)), max(-0.15 - p.y, p.y - 3.22));
        let railAng = pzLin * (12.0 * TAU / PERIOD_Z);
        let dRailVineHi = length(vec2f(ax - (postX + 0.05 + 0.085 * cos(railAng)), p.y - (1.82 + 0.085 * sin(railAng)))) - 0.036;
        let dRailVineLo = length(vec2f(ax - (postX + 0.05 + 0.080 * cos(railAng * 1.5 + 1.2)), p.y - (0.88 + 0.080 * sin(railAng * 1.5 + 1.2)))) - 0.034;
        let dVine = min(dPostVine, min(dRailVineHi, dRailVineLo));

        let dWood = min(min(dPost, dBrace), min(min(dCrossBeam, dRoofRafter), min(dRailLo, dRailHi)));
        if (dWood < best.x) { best = vec2f(dWood, 3.0); }
        if (dVine < best.x) { best = vec2f(dVine, 4.0); }
    }
    return best;
}

fn shadePergola(p : vec3f, nIn : vec3f, matId : f32, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let cx = pathCenterX(pzLin);
    let dx = p.x - cx;
    let ax = abs(dx);
    let mossVal = sat(u.slot1.w);
    let mBoost = 0.45 + 0.85 * mossVal;
    let pBoost = sat(u.slot2.x);
    let sb = 0.55 + 0.65 * sat(u.slot1.y);

    let dap = fbm3Z(vec2f((p.x - p.y * 0.55) * 1.9, (pzLin - p.y * 0.35) * 1.25), 30.0);
    let sunPatch = smoothstep(0.38, 0.72, dap) * (0.45 + 0.55 * smoothstep(0.2, 2.2, ax));

    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let pierZ = abs(abs(bz) - 0.5 * BAY_Z);
    let postAO = 1.0 - 0.62 * exp(-sq(length(vec2f(ax - 2.18, pierZ)) * 2.4)) * (1.0 - smoothstep(0.0, 0.72, p.y));
    let curbAO = 1.0 - 0.44 * exp(-sq((ax - 1.26) * 4.8)) * (1.0 - smoothstep(0.0, 0.34, p.y));
    let ao = min(postAO, curbAO);

    var n = nIn;
    var albedo = vec3f(0.2);

    if (matId < 1.5) {
        let grit = fbm3Z(vec2f(p.x * 4.5, pzLin * 3.0), 72.0);
        let fine = noise2Z(vec2f(p.x * 22.0, pzLin * 20.0), 480.0);

        let warpX = (grit - 0.5) * 0.24 + (fine - 0.5) * 0.06;
        let warpZ = (noise2Z(vec2f(p.x * 3.2 + 4.1, pzLin * 2.5), 60.0) - 0.5) * 0.22;
        let rowScale = 24.0 / PERIOD_Z;
        let rCoord = (pzLin + warpZ) * rowScale;
        let rIdx = floor(rCoord);
        let rMod = wrapMod(rIdx, 24.0);
        let rFrac = fract(rCoord) - 0.5;
        let colOff = wrapMod(rIdx, 2.0) * 0.48 + (hash21(vec2f(rMod * 5.3, 13.7)) - 0.5) * 0.18;
        let cCoord = (dx + warpX) * 1.18 + colOff;
        let cIdx = floor(cCoord);
        let cFrac = fract(cCoord) - 0.5;
        let slabHash = hash21(vec2f(cIdx * 17.3 + 2.1, rMod * 11.9 + 7.4));
        let slabW = 0.42 + 0.05 * hash21(vec2f(cIdx * 9.1, rMod * 19.3));
        let slabL = 0.41 + 0.05 * hash21(vec2f(cIdx * 13.7, rMod * 4.7));
        let cornerCut = (abs(cFrac) + abs(rFrac)) * 0.72;
        let slabSDF = max(max(abs(cFrac) - slabW, abs(rFrac) - slabL), cornerCut - 0.62) + (fine - 0.5) * 0.035;
        let inPath = 1.0 - smoothstep(0.96, 1.15, ax + (grit - 0.5) * 0.12);
        let onStone = (1.0 - smoothstep(-0.045, 0.015, slabSDF)) * inPath;
        let jointDark = smoothstep(-0.06, 0.02, slabSDF) * inPath;

        let stoneBase = mix(vec3f(0.15, 0.145, 0.135), vec3f(0.32, 0.30, 0.265), sat(slabHash * 0.45 + grit * 0.35 + fine * 0.20));
        let stoneCol = stoneBase * (1.0 - jointDark * 0.34);
        let dirtCol = mix(vec3f(0.068, 0.062, 0.048), vec3f(0.14, 0.12, 0.095), sat(grit * 0.5 + fine * 0.5));
        let mossCol = mix(vec3f(0.028, 0.088, 0.016), vec3f(0.155, 0.25, 0.036), sat(grit * 0.6 + fine * 0.4)) * mBoost;

        let mossMask = sat(smoothstep(1.16, 1.52, ax) + (1.0 - onStone) * smoothstep(0.38, 0.76, grit) * 0.72 * mossVal);
        albedo = mix(dirtCol, stoneCol, onStone);
        albedo = mix(albedo, mossCol, mossMask);

        if (pBoost > 0.02) {
            let driftPatch = fbm3Z(vec2f(p.x * 2.8 + 1.7, pzLin * 2.0), 48.0);
            let curbBand = exp(-sq((ax - 0.96) * 2.8)) * 0.85 + exp(-sq((ax - 1.68) * 1.9)) * 0.45;
            let cluster = sat(curbBand * (0.45 + 0.75 * driftPatch) * pBoost);
            let petFineA = noise2Z(vec2f(p.x * 26.0 + driftPatch * 2.2, pzLin * 24.0), 576.0);
            let petFineB = noise2Z(vec2f(p.x * 52.0 - driftPatch * 1.8, pzLin * 48.0), 1152.0);
            let petMask = smoothstep(0.74 - 0.42 * cluster, 0.86 - 0.34 * cluster, petFineA * 0.55 + petFineB * 0.45);
            let petCol = mix(vec3f(0.42, 0.28, 0.58), vec3f(0.80, 0.68, 0.86), petFineB);
            albedo = mix(albedo, petCol, sat(petMask * (0.35 + 0.65 * cluster) * 0.92));
        }
        n = normalize(nIn + vec3f((fine - 0.5) * 0.24 + (slabHash - 0.5) * 0.10 * onStone, 0.0, (grit - 0.5) * 0.22));
    } else if (matId < 2.5) {
        let jZ = fract(pzLin * (48.0 / PERIOD_Z));
        let joint = 1.0 - smoothstep(0.02, 0.08, min(jZ, 1.0 - jZ));
        let sTex = fbm3Z(vec2f(p.y * 6.0 + p.x * 4.0, pzLin * 4.0), 96.0);
        let stone = mix(vec3f(0.14, 0.135, 0.12), vec3f(0.28, 0.26, 0.22), sTex);
        let topMoss = smoothstep(0.45, 0.85, nIn.y) * smoothstep(0.38, 0.72, sTex) * mossVal;
        albedo = mix(stone, vec3f(0.08, 0.17, 0.028) * mBoost, topMoss * 0.78);
        albedo *= (1.0 - joint * 0.45);
        n = normalize(nIn + vec3f((sTex - 0.5) * 0.24, 0.0, (sTex - 0.5) * 0.20));
    } else if (matId < 3.5) {
        let bark = fbm3Z(vec2f(p.y * 5.0 + p.x * 3.0, pzLin * 2.5), 60.0);
        let grain = noise2Z(vec2f(p.y * 24.0 + p.x * 16.0, pzLin * 10.0), 240.0);
        let cedarDark = vec3f(0.052, 0.042, 0.028);
        let cedarMid = vec3f(0.165, 0.132, 0.084);
        albedo = mix(cedarDark, cedarMid, sat(bark * 0.55 + grain * 0.45));
        let postMoss = smoothstep(0.42, 0.76, bark) * (1.0 - smoothstep(0.1, 2.2, p.y)) * mossVal;
        albedo = mix(albedo, vec3f(0.075, 0.145, 0.028) * mBoost, postMoss * 0.65);
        n = normalize(nIn + vec3f((grain - 0.5) * 0.26, (bark - 0.5) * 0.18, (grain - 0.5) * 0.24));
    } else {
        let vBark = fbm3Z(vec2f(p.y * 8.0 + p.x * 6.0, pzLin * 4.5), 108.0);
        let vineDark = vec3f(0.042, 0.038, 0.026);
        let vinePale = vec3f(0.135, 0.118, 0.088);
        albedo = mix(vineDark, vinePale, vBark);
        let vineMoss = smoothstep(0.45, 0.78, vBark) * mossVal;
        albedo = mix(albedo, vec3f(0.055, 0.135, 0.026) * mBoost, vineMoss * 0.58);
        n = normalize(nIn + vec3f((vBark - 0.5) * 0.30, (vBark - 0.5) * 0.22, (vBark - 0.5) * 0.28));
    }

    let ndl = sat(dot(n, sunDir));
    let amb = mix(vec3f(0.08, 0.09, 0.10), vec3f(0.22, 0.21, 0.24), sat(n.y * 0.5 + 0.5)) * ao;
    let sunLit = vec3f(1.42, 1.24, 0.82) * ndl * (0.28 + 0.72 * sunPatch) * sb * (0.45 + 0.55 * ao);
    return albedo * (amb + sunLit);
}

fn applyGardenFog(col : vec3f, depth : f32, ray : vec3f, sunDir : vec3f, skyCol : vec3f) -> vec3f {
    let sb = 0.55 + 0.65 * sat(u.slot1.y);
    let fog = 1.0 - exp(-max(0.0, depth - 5.0) * 0.064);
    let farFade = smoothstep(16.0, 34.0, depth);
    let fogCol = mix(vec3f(0.16, 0.22, 0.12), vec3f(0.64, 0.60, 0.40) * sb, sat(pow(max(1e-4, sat(dot(ray, sunDir))), 1.5) * 0.65 + 0.22));
    let fogTarget = mix(fogCol, skyCol, smoothstep(18.0, 35.0, depth));
    return mix(col, fogTarget, sat(max(fog * 0.74, farFade)));
}

fn compositeWisteria(eye : vec3f, ray : vec3f, bgCol : vec3f, skyCol : vec3f, depth : f32, zScroll : f32, t : f32, sunDir : vec3f) -> vec3f {
    let blVal = sat(u.slot1.x);
    let blAmt = 0.35 + 0.90 * blVal;
    let brAmt = 0.025 + 0.115 * sat(u.slot1.z);
    let sb = 0.55 + 0.65 * sat(u.slot1.y);
    if (ray.z <= 0.08) { return bgCol; }

    var accCol = vec3f(0.0);
    var trans = 1.0;
    let cStep = 2.0;
    let k0 = floor((eye.z + zScroll) / cStep);

    for (var k : i32 = 0; k < 11; k = k + 1) {
        if (trans < 0.04) { break; }
        let idx = k0 + f32(k);
        let cMod = wrapMod(idx, 12.0);
        let zJit = (hash21(vec2f(cMod * 7.3, 11.7)) - 0.5) * 0.72;
        let cz = (idx + 0.5) * cStep + zJit - zScroll;
        let ct = (cz - eye.z) / ray.z;
        if (ct <= 2.15 || ct >= depth - 0.04 || ct > 22.0) { continue; }
        let cp = eye + ray * ct;
        if (cp.y < 0.05 || cp.y > 4.45) { continue; }
        let cx = pathCenterX(cz + zScroll);
        let dx = cp.x - cx;
        let ax = abs(dx);
        if (ax > 2.85) { continue; }

        let onSideRail = ax >= 2.28;
        let topY = select(3.06, 1.86, onSideRail);
        let hangFrom = topY - cp.y;
        if (hangFrom < -1.15) { continue; }

        let roofEdgeFade = 1.0 - smoothstep(1.66, 1.96, ax);
        let sideEdgeFade = 1.0 - smoothstep(2.55, 2.85, ax);
        let sideBandMask = smoothstep(2.30, 2.46, ax) * sideEdgeFade;
        let horizFade = select(roofEdgeFade, sideBandMask, onSideRail);

        var alpha = 0.0;
        var wCol = vec3f(0.0);

        let rootClumpH = 0.24 + 0.20 * noise2(vec2f(dx * 2.8 + cMod * 2.1, cMod * 5.7)) + 0.10 * sin(dx * 4.2 + cMod * 1.9);
        let inRoofCanopy = (!onSideRail && hangFrom < (0.44 + rootClumpH) && hangFrom > -1.15);
        let inSideLeaf = (onSideRail && cp.y > 0.45 && cp.y < 2.20);
        if (inRoofCanopy || inSideLeaf) {
            let lfA = noise2(vec2f(dx * 6.5 + cMod * 3.1, cp.y * 7.5));
            let lfB = noise2(vec2f(dx * 15.0 - cMod * 2.3 + lfA * 1.4, cp.y * 16.0));
            let vertBand = select(
                (1.0 - smoothstep(rootClumpH * 0.35, 0.44 + rootClumpH, hangFrom)) * smoothstep(-1.15, -0.05, hangFrom) * roofEdgeFade,
                (exp(-sq((cp.y - 1.80) * 2.8)) + exp(-sq((cp.y - 0.88) * 3.0)) * 0.85) * sideBandMask,
                onSideRail
            );
            let lfMask = smoothstep(0.24, 0.64, lfA * 0.56 + lfB * 0.44) * sat(vertBand);
            if (lfMask > 0.04) {
                let leafLit = sat(lfB * 0.52 + 0.34 * smoothstep(-1.5, 2.0, dx));
                wCol = mix(vec3f(0.024, 0.068, 0.016), vec3f(0.20, 0.32, 0.058) * sb, leafLit);
                alpha = sat(lfMask * 0.90);
            }
        }

        let racW = 0.28;
        let baseCellX = floor((dx + 0.16 * sin(cMod * 2.7)) / racW);
        let sideDrop = smoothstep(0.24, 1.90, ax);
        let racTop = select(rootClumpH * 0.34, 0.0, onSideRail);

        if (hangFrom >= racTop) {
            var bestRacA = 0.0;
            var bestRacCol = vec3f(0.0);
            let floretA = noise2(vec2f(dx * 24.0 + cMod * 5.3, cp.y * 28.0));
            let floretB = noise2(vec2f(dx * 54.0 - cMod * 3.7, cp.y * 58.0));
            for (var dc : i32 = -1; dc <= 1; dc = dc + 1) {
                let cellX = baseCellX + f32(dc);
                let h1 = hash21(vec2f(cellX * 9.7 + 1.3, cMod * 13.1 + 5.9));
                let bunchWave = 0.5 + 0.5 * sin(cellX * 1.15 + cMod * 2.3) * cos(cellX * 0.48 - cMod * 1.4);
                let gapCut = mix(0.46, 0.08, sat(bunchWave * 0.78 + 0.25 * blVal));
                if (h1 <= gapCut) { continue; }
                let h2 = hash21(vec2f(cellX * 5.3 + 17.1, cMod * 7.9 + 2.3));
                let h3 = hash21(vec2f(cellX * 15.7 + 4.1, cMod * 19.3 + 8.1));
                let lenRand = pow(max(1e-4, h1), 1.35);
                var maxLen = (0.42 + 1.48 * lenRand + 0.68 * sideDrop + 0.38 * bunchWave) * blAmt;
                if (onSideRail) { maxLen = (0.68 + 1.18 * lenRand) * blAmt; }
                if (hangFrom > maxLen) { continue; }

                let centerX = (cellX + 0.5 + (h2 - 0.5) * 0.68) * racW - 0.16 * sin(cMod * 2.7);
                let uFrac = sat(hangFrom / max(0.25, maxLen));
                let lean = (h3 - 0.5) * 0.18 * sq(uFrac);
                let sway = lean + sin(t + cMod * 1.35 + h2 * TAU) * brAmt * sq(uFrac) + cos(2.0 * t + h1 * TAU) * brAmt * 0.35 * uFrac;
                let lx = dx - (centerX + sway);
                if (abs(lx) > 0.24) { continue; }

                let budWaveX = 0.014 * sin(hangFrom * 12.0 + h3 * TAU);
                let scalloped = 0.90 + 0.16 * sin(hangFrom * 32.0 + h2 * TAU) + 0.08 * cos(hangFrom * 56.0 + h3 * 6.0);
                let floretBead = smoothstep(0.26, 0.76, noise2(vec2f(lx * 38.0 + h2 * 7.0, hangFrom * 44.0 + cMod * 3.1)));
                let floretTex = sat(floretA * 0.40 + floretB * 0.34 + floretBead * 0.26);
                let taper = pow(max(1e-4, 1.0 - uFrac), 0.78);
                let halfW = (0.118 + 0.042 * h3) * (0.18 + 0.82 * taper) * scalloped;
                let dMain = abs(lx - budWaveX) / max(0.024, halfW);
                let subLen = maxLen * (0.62 + 0.22 * h2);
                let subU = sat(hangFrom / max(0.22, subLen));
                let subShift = select(-0.068, 0.068, h3 > 0.5) * (1.0 - 0.38 * subU);
                let subHalfW = halfW * 0.74 * (0.25 + 0.75 * (1.0 - subU));
                let dSub = select(3.0, abs(lx - subShift) / max(0.020, subHalfW), hangFrom <= subLen);
                let envD = min(dMain, dSub);
                let edgeBumps = (0.48 - floretBead) * 0.28 + (0.50 - floretTex) * 0.22;
                let racAlpha = (1.0 - smoothstep(0.68, 1.06, envD + edgeBumps))
                             * smoothstep(racTop, racTop + 0.07, hangFrom)
                             * (1.0 - smoothstep(maxLen - 0.14 - 0.06 * floretBead, maxLen, hangFrom))
                             * horizFade;

                if (racAlpha > bestRacA) {
                    let sideSun = smoothstep(-0.65, 0.75, (lx / max(0.045, halfW)) * 0.72 + 0.28 * (dx / 2.2));
                    let backLit = smoothstep(0.16, 0.94, uFrac) * (0.35 + 0.65 * floretTex) * sb;
                    let indigoShade = vec3f(0.11, 0.068, 0.24);
                    let violetMid = vec3f(0.40, 0.24, 0.60);
                    let lilacTip = vec3f(0.84, 0.66, 0.88);
                    var fCol = mix(indigoShade, violetMid, sat(floretTex * 0.50 + sideSun * 0.50));
                    fCol = mix(fCol, lilacTip, sat(backLit * 0.54 + smoothstep(0.54, 0.88, floretTex) * 0.46));
                    fCol += vec3f(0.46, 0.35, 0.22) * sb * smoothstep(0.32, 0.92, sideSun) * (0.42 + 0.58 * uFrac) * 0.48;
                    bestRacA = racAlpha;
                    bestRacCol = fCol;
                }
            }
            if (bestRacA >= alpha && bestRacA > 0.03) {
                wCol = bestRacCol;
                alpha = bestRacA;
            }
        }

        if (alpha > 0.02) {
            let rangeFade = smoothstep(2.15, 3.4, ct) * (1.0 - smoothstep(16.5, 22.0, ct));
            let aEff = sat(alpha * rangeFade);
            let fogged = applyGardenFog(wCol, ct, ray, sunDir, skyCol);
            accCol += fogged * aEff * trans;
            trans *= (1.0 - aEff);
        }
    }
    return accCol + bgCol * trans;
}

fn applyGardenAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32) -> vec3f {
    let sb = sat(u.slot1.y);
    let pAmt = sat(u.slot2.x);
    let br = sat(u.slot1.z);
    var outCol = col;

    if (sb > 0.02 && ray.z > 0.12) {
        var beamAcc = vec3f(0.0);
        let bStep = 4.0;
        let k0 = floor((eye.z + zScroll) / bStep);
        for (var k : i32 = 0; k < 5; k = k + 1) {
            let idx = k0 + f32(k);
            let bMod = wrapMod(idx, 6.0);
            let sz = (idx + 0.55) * bStep - zScroll;
            let st = (sz - eye.z) / ray.z;
            if (st <= 1.8 || st >= depth || st > 21.0) { continue; }
            let sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 3.25) { continue; }
            let cx = pathCenterX(sz + zScroll);
            let beamX = cx + 1.35 - (3.15 - sp.y) * 0.72 + 0.30 * sin(bMod * 2.1);
            let env = exp(-sq((sp.x - beamX) * 1.15)) * smoothstep(0.0, 0.75, sp.y) * (1.0 - smoothstep(2.45, 3.25, sp.y));
            let stripe = 0.45 + 0.55 * sin((sp.x - beamX) * 5.8 + 0.22 * sin(t + bMod * 1.7));
            let rangeFade = smoothstep(2.0, 4.8, st) * (1.0 - smoothstep(14.0, 20.5, st));
            beamAcc += vec3f(1.05, 0.88, 0.48) * env * stripe * rangeFade * 0.16;
        }
        outCol += beamAcc * sb;
    }

    if (pAmt > 0.02 && ray.z > 0.15) {
        let pStep = 3.0;
        let k0 = floor((eye.z + zScroll) / pStep);
        for (var k : i32 = 0; k < 5; k = k + 1) {
            let idx = k0 + f32(k);
            let pMod = wrapMod(idx, 8.0);
            let pz = (idx + 0.45) * pStep - zScroll;
            let pt = (pz - eye.z) / ray.z;
            if (pt <= 1.2 || pt >= depth || pt > 15.0) { continue; }
            let pp = eye + ray * pt;
            if (pp.y < 0.15 || pp.y > 3.05) { continue; }
            let cx = pathCenterX(pz + zScroll);
            let loc = vec2f(pp.x - cx + (0.28 + 0.35 * br) * sin(t + pMod * 1.5), pp.y + 0.25 * cos(t + pMod)) * 2.2;
            let cell = floor(loc);
            let cf = fract(loc) - vec2f(0.5);
            let ph = hash21(cell + vec2f(pMod * 11.0, 23.0));
            if (ph > 0.90 - 0.10 * pAmt) {
                let jc = (vec2f(hash21(cell + vec2f(4.3)), hash21(cell + vec2f(8.9))) - vec2f(0.5)) * 0.55;
                let q = cf - jc;
                let a = t + ph * TAU;
                let ca = cos(a);
                let sa = sin(a);
                let qr = vec2f(q.x * ca - q.y * sa, q.x * sa + q.y * ca);
                let pet = exp(-sq(qr.x * 16.0) - sq(qr.y * 32.0));
                if (pet > 0.08) {
                    let rangeFade = smoothstep(1.3, 2.8, pt) * (1.0 - smoothstep(10.5, 14.5, pt));
                    let petCol = mix(vec3f(0.68, 0.52, 0.82), vec3f(0.96, 0.84, 0.94), sat(sb * 0.6 + 0.3));
                    outCol = mix(outCol, petCol, sat(pet * rangeFade * 0.92 * pAmt));
                }
            }
        }
    }
    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(u.slot0.xy, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = u.slot0.z * TAU;
    let zScroll = fract(u.slot0.w) * PERIOD_Z;

    let swayX = (sat(u.slot2.y) - 0.5) * 0.72 + 0.055 * sin(t);
    let eyeY = 1.48 + 0.032 * cos(2.0 * t);
    let eye = vec3f(pathCenterX(zScroll) + swayX, eyeY, 0.0);
    let lookAt = vec3f(pathCenterX(zScroll + 10.0) + swayX * 0.20, 1.54, 11.5);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.82 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(0.68, 0.54, 0.49));

    let maxDist = 38.0;
    let skyCol = evalGardenSky(ray, sunDir);
    var col = skyCol;
    var bestT = maxDist;
    var hit = false;
    var hp = eye;
    var matId = 1.0;

    var tm = 0.24;
    for (var i : i32 = 0; i < 84; i = i + 1) {
        if (tm >= maxDist) { break; }
        let p = eye + ray * tm;
        if (p.y > 4.2 && ray.y > 0.0) { break; }
        let resP = mapPergola(p, zScroll);
        if (resP.x < 0.008 + 0.0014 * tm) {
            bestT = tm;
            hp = p;
            matId = resP.y;
            hit = true;
            break;
        }
        tm += max(0.018, resP.x * 0.62);
    }

    if (!hit && ray.y < -0.002) {
        let gPlaneT = (0.52 - eye.y) / ray.y;
        if (gPlaneT > 0.5 && gPlaneT < maxDist) {
            var gt = gPlaneT;
            for (var r : i32 = 0; r < 3; r = r + 1) {
                let gp = eye + ray * gt;
                let gh = gardenGroundY(gp.xz, zScroll);
                gt += (gh - gp.y) / min(-0.02, ray.y);
            }
            if (gt > 0.5 && gt < maxDist) {
                bestT = gt;
                hp = eye + ray * gt;
                matId = 1.0;
                hit = true;
            }
        }
    }

    if (hit) {
        let e = 0.015;
        let d0 = mapPergola(hp, zScroll).x;
        let n = normalize(vec3f(
            mapPergola(hp + vec3f(e, 0.0, 0.0), zScroll).x - d0,
            mapPergola(hp + vec3f(0.0, e, 0.0), zScroll).x - d0,
            mapPergola(hp + vec3f(0.0, 0.0, e), zScroll).x - d0
        ) + vec3f(1e-6));
        col = shadePergola(hp, n, matId, ray, zScroll, sunDir);
        col = applyGardenFog(col, bestT, ray, sunDir, skyCol);
    }

    col = compositeWisteria(eye, ray, col, skyCol, bestT, zScroll, t, sunDir);
    col = applyGardenAtmosphere(eye, ray, col, bestT, zScroll, t);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

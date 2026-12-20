// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    alpenglow: f32,
    lamps: f32,
    mist: f32,
    pines: f32,
    dusk: f32,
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

fn viaductX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 2.65 + 1.35 * sin(a) - 0.35 * cos(2.0 * a + 0.5);
}

fn gorgeHeight(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let vx = viaductX(pzLin);
    let riverX = vx - 0.65;
    let dx = xz.x - riverX;
    let ax = abs(dx);
    let floorDip = -3.4 + 0.25 * noise2Z(vec2f(xz.x * 0.5, pzLin * 0.5), 12.0);
    let leftSlope = smoothstep(2.4, 15.0, max(0.0, -dx)) * 12.5;
    let rightSlope = smoothstep(2.8, 9.8, max(0.0, dx)) * 14.5 + smoothstep(5.5, 13.0, max(0.0, dx)) * 6.5;
    let crag = (fbm3Z(vec2f(xz.x * 0.35, pzLin * 0.25), 6.0) - 0.45) * 3.2 * smoothstep(2.2, 6.5, ax);
    let ledges = 0.55 * sin(xz.x * 1.4 + pzLin * (2.0 * TAU / PERIOD_Z)) * smoothstep(3.5, 7.0, dx);
    return floorDip + leftSlope + rightSlope + crag + ledges;
}

fn evalAlpenglowSky(rd : vec3f, t : f32) -> vec3f {
    let ag = 0.45 + 0.85 * sat(uniforms.alpenglow);
    let dsk = sat(uniforms.dusk);
    let up = sat(rd.y);

    let zenCol = mix(vec3f(0.085, 0.125, 0.24), vec3f(0.042, 0.058, 0.145), dsk);
    let midCol = mix(vec3f(0.32, 0.27, 0.38), vec3f(0.24, 0.18, 0.32), dsk);
    let horCol = mix(vec3f(0.74, 0.48, 0.38), vec3f(0.68, 0.36, 0.34), dsk) * (0.68 + 0.38 * ag);
    var sky = mix(horCol, midCol, smoothstep(0.02, 0.26, up));
    sky = mix(sky, zenCol, smoothstep(0.22, 0.72, up));

    if (rd.y > 0.02) {
        let cuv = rd.xz / (rd.y + 0.14);
        let cDrift = vec2f(0.14 * sin(t), 0.09 * cos(t));
        let c1 = fbm4(cuv * vec2f(0.42, 0.55) + cDrift + vec2f(0.8, 1.3));
        let c2 = fbm4(cuv * vec2f(1.05, 1.25) - cDrift * 0.7 + vec2f(c1 * 1.2, -c1));
        let cMask = smoothstep(0.38, 0.74, c1 * 0.62 + c2 * 0.38) * smoothstep(0.03, 0.16, rd.y) * (1.0 - smoothstep(0.45, 0.82, rd.y));
        let cloudBase = vec3f(0.18, 0.17, 0.26);
        let cloudRose = vec3f(0.95, 0.50, 0.38) * ag;
        let cloudCol = mix(cloudBase, cloudRose, smoothstep(0.28, 0.72, c2) * 0.85);
        sky = mix(sky, cloudCol, cMask * 0.72);
    }

    let az = atan2(rd.x, max(rd.z, 0.001));
    let peakA = 0.22 * exp(-abs(az + 0.36) * 4.4) + 0.20 * exp(-abs(az - 0.06) * 6.2) + 0.16 * exp(-abs(az + 0.12) * 7.8);
    let spireNoise = 0.032 * abs(fbm4(vec2f(az * 11.0 + 1.3, 2.7)) - 0.48)
                   + 0.014 * abs(fbm4(vec2f(az * 28.0 - 0.8, 5.1)) - 0.50);
    let ridgeFar = 0.045 + peakA + spireNoise * smoothstep(0.02, 0.14, peakA);
    if (rd.y < ridgeFar) {
        let hFrac = sat((rd.y - 0.04) / max(0.04, ridgeFar - 0.04));
        let warp = fbm4(vec2f(az * 14.0, rd.y * 18.0));
        let hL = fbm4(vec2f((az - 0.008) * 26.0 + warp * 1.4, rd.y * 34.0 - warp));
        let hR = fbm4(vec2f((az + 0.008) * 26.0 + warp * 1.4, rd.y * 34.0 - warp));
        let fineCrag = fbm4(vec2f(az * 64.0 + warp * 2.2, rd.y * 72.0));
        let slopeSun = smoothstep(-0.08, 0.12, (hR - hL) + (fineCrag - 0.48) * 0.14);
        let gully = smoothstep(0.60, 0.80, 1.0 - abs(hR - hL) * 4.5) * smoothstep(0.56, 0.80, fineCrag);
        let snowStreak = sat(gully * smoothstep(0.32, 0.82, hFrac) * 0.72);

        let rockShade = vec3f(0.070, 0.082, 0.125);
        let rockMid = vec3f(0.24, 0.21, 0.23);
        var rockCol = mix(rockShade, rockMid, slopeSun * 0.82);
        rockCol = mix(rockCol, vec3f(0.56, 0.58, 0.66), snowStreak * 0.56);
        let glowLight = vec3f(1.25, 0.44, 0.22) * ag * smoothstep(0.50, 0.98, hFrac) * (0.18 + 0.82 * slopeSun);
        var mCol = rockCol + rockCol * glowLight * 1.38 + vec3f(0.38, 0.14, 0.08) * glowLight * 0.44;
        let valleyHaze = vec3f(0.16, 0.19, 0.27);
        mCol = mix(valleyHaze, mCol, smoothstep(0.02, 0.14, rd.y));
        sky = mix(sky, mCol, 1.0 - smoothstep(ridgeFar - 0.002, ridgeFar, rd.y));
    }

    let azW1 = az + 0.042 * (fbm4(vec2f(az * 7.5 + 1.1, 2.3)) - 0.5);
    let clusA = fbm4(vec2f(azW1 * 18.0, 3.7));
    let strayA = pow(max(0.0, noise2(vec2f(azW1 * 43.0 + clusA * 2.6, 5.9)) - 0.46) * 1.85, 1.75);
    let crownA = (fbm4(vec2f(azW1 * 62.0, 8.1)) - 0.35) * 0.015 + strayA * 0.022 + (noise2(vec2f(az * 135.0, 1.4)) - 0.5) * 0.005;
    let ridgeMidBack = 0.072 + 0.102 * exp(-sq((az + 0.58) * 2.4)) + 0.108 * exp(-sq((az - 0.44) * 2.6)) + max(-0.004, crownA) * (0.45 + 0.55 * clusA);
    if (rd.y < ridgeMidBack) {
        let foliage = fbm4(vec2f(az * 95.0, rd.y * 85.0));
        let pineFar = mix(vec3f(0.024, 0.048, 0.052), vec3f(0.060, 0.088, 0.084), foliage) * (0.65 + 0.50 * sat(uniforms.pines));
        let mistBase = vec3f(0.18, 0.22, 0.30);
        let midColA = mix(mistBase, pineFar, smoothstep(-0.01, 0.11, rd.y));
        sky = mix(sky, midColA, 1.0 - smoothstep(ridgeMidBack - 0.0022, ridgeMidBack, rd.y));
    }
    let azW2 = az - 0.036 * (fbm4(vec2f(az * 6.2 + 4.8, 7.1)) - 0.5);
    let clusB = fbm4(vec2f(azW2 * 14.0 + 2.9, 9.4));
    let strayB = pow(max(0.0, noise2(vec2f(azW2 * 31.0 - clusB * 2.2, 11.3)) - 0.44) * 1.78, 1.65);
    let crownB = (fbm4(vec2f(azW2 * 48.0, 14.2)) - 0.34) * 0.018 + strayB * 0.028 + (noise2(vec2f(az * 110.0, 6.7)) - 0.5) * 0.006;
    let ridgeMidFore = 0.042 + 0.098 * exp(-sq((az + 0.68) * 2.8)) + 0.086 * exp(-sq((az - 0.56) * 3.0)) + max(-0.005, crownB) * (0.40 + 0.60 * clusB);
    if (rd.y < ridgeMidFore) {
        let foliage = fbm4(vec2f(az * 120.0, rd.y * 95.0));
        let pineNear = mix(vec3f(0.012, 0.028, 0.024), vec3f(0.034, 0.058, 0.040), foliage) * (0.65 + 0.55 * sat(uniforms.pines));
        let mistBase = vec3f(0.13, 0.16, 0.23);
        let midColB = mix(mistBase, pineNear, smoothstep(-0.02, 0.075, rd.y));
        sky = mix(sky, midColB, 1.0 - smoothstep(ridgeMidFore - 0.0020, ridgeMidFore, rd.y));
    }
    return sky;
}

fn mapViaduct(p : vec3f, zScroll : f32) -> vec2f {
    let pzLin = p.z + zScroll;
    let vx = viaductX(pzLin);
    let lx = p.x - vx;

    let dBound = max(abs(lx) - 3.4, max(-20.0 - p.y, p.y - 12.6));
    if (dBound > 0.55) { return vec2f(dBound, 1.0); }

    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let deckY = 9.45;
    let drop = max(0.0, deckY - p.y);
    let pierHalfW = 0.88 + 0.065 * min(drop, 22.0);

    let dBody = max(abs(lx) - pierHalfW, p.y - deckY);

    let archSpringY = 6.75;
    let archR = 2.28;
    var archCut = 0.0;
    if (p.y < archSpringY) {
        let taperOpening = archR - 0.028 * min(archSpringY - p.y, 20.0);
        archCut = abs(bz) - max(1.42, taperOpening);
    } else {
        archCut = length(vec2f(bz, p.y - archSpringY)) - archR;
    }
    let dArches = max(dBody, -archCut);

    let dCornice = sdBox(vec3f(lx, p.y - (deckY - 0.06), bz), vec3f(1.14, 0.16, BAY_Z * 0.52));
    let dParapet = sdBox(vec3f(abs(lx) - 0.98, p.y - (deckY + 0.24), bz), vec3f(0.10, 0.22, BAY_Z * 0.52));
    let dStone = min(min(dArches, dCornice), dParapet);

    let dRails = sdBox(vec3f(abs(lx) - 0.42, p.y - (deckY + 0.10), bz), vec3f(0.05, 0.08, BAY_Z * 0.52));
    let dHandrail = sdBox(vec3f(abs(lx) - 0.98, p.y - (deckY + 0.66), bz), vec3f(0.035, 0.035, BAY_Z * 0.52));
    let balZ = wrapMod(pzLin, 0.75) - 0.375;
    let dBalusters = sdBox(vec3f(abs(lx) - 0.98, p.y - (deckY + 0.48), balZ), vec3f(0.025, 0.21, 0.025));
    let pierZ = abs(abs(bz) - 0.5 * BAY_Z);
    let dMast = sdBox(vec3f(lx + 0.98, p.y - (deckY + 1.45), pierZ), vec3f(0.055, 1.45, 0.055));
    let dArm = sdBox(vec3f(lx + 0.35, p.y - (deckY + 2.55), pierZ), vec3f(0.68, 0.04, 0.04));
    let dSteel = min(min(dRails, min(dHandrail, dBalusters)), min(dMast, dArm));

    var best = vec2f(dStone, 1.0);
    if (dSteel < best.x) { best = vec2f(dSteel, 2.0); }
    return best;
}

fn shadeViaduct(p : vec3f, nIn : vec3f, matId : f32, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let vx = viaductX(pzLin);
    let lx = p.x - vx;
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let ag = 0.45 + 0.85 * sat(uniforms.alpenglow);
    let lBoost = 0.35 + 1.25 * sat(uniforms.lamps);

    if (matId > 1.5) {
        let ironCol = vec3f(0.065, 0.070, 0.078);
        let ndl = sat(dot(nIn, sunDir));
        return ironCol * (vec3f(0.28, 0.32, 0.42) + vec3f(1.1, 0.62, 0.44) * ndl * ag);
    }

    let archSpringY = 6.75;
    let archR = 2.28;
    let rArch = length(vec2f(bz, p.y - archSpringY));
    let inVoussoir = step(archSpringY - 0.08, p.y) * step(archR - 0.06, rArch) * step(rArch, archR + 0.42) * step(0.45, abs(nIn.x));

    let rowY = floor(p.y * 3.6);
    let shift = 0.5 * wrapMod(rowY, 2.0);
    let stoneZ = fract(pzLin * (36.0 / PERIOD_Z) + shift);
    let stoneY = fract(p.y * 3.6);
    let ashlarMortar = (1.0 - smoothstep(0.02, 0.07, min(stoneZ, 1.0 - stoneZ))) + (1.0 - smoothstep(0.02, 0.07, min(stoneY, 1.0 - stoneY)));
    let ashlarHash = hash21(vec2f(rowY, wrapMod(floor(pzLin * (36.0 / PERIOD_Z) + shift), 36.0)));

    let vAng = atan2(p.y - archSpringY, bz);
    let vIdx = floor(vAng * (15.0 / PI));
    let vF = fract(vAng * (15.0 / PI));
    let vRing = fract((rArch - archR) / 0.42);
    let vMortar = (1.0 - smoothstep(0.03, 0.09, min(vF, 1.0 - vF))) + (1.0 - smoothstep(0.03, 0.09, min(vRing, 1.0 - vRing)));
    let vHash = hash21(vec2f(vIdx + 17.0, 41.3));

    let mortar = mix(ashlarMortar, vMortar, inVoussoir);
    let blockHash = mix(ashlarHash, vHash, inVoussoir);
    let grit = fbm3Z(vec2f(p.y * 2.4, pzLin * 2.0), 48.0);
    let streak = fbm3Z(vec2f(p.y * 0.65, pzLin * 5.0), 120.0);
    let fine = noise2Z(vec2f(p.y * 16.0 + lx * 8.0, pzLin * 12.0), 288.0);

    let n = normalize(nIn + vec3f((fine - 0.5) * 0.24, (grit - 0.5) * 0.20 - mortar * 0.12, (blockHash - 0.5) * 0.18));

    let stoneCool = vec3f(0.140, 0.150, 0.165);
    let stoneBuff = vec3f(0.295, 0.276, 0.248);
    let stoneWarm = vec3f(0.245, 0.212, 0.188);
    var albedo = mix(stoneCool, stoneBuff, sat(blockHash * 0.56 + grit * 0.30 + fine * 0.14));
    albedo = mix(albedo, stoneWarm, smoothstep(0.42, 0.78, streak) * 0.45);
    albedo = mix(albedo, vec3f(0.32, 0.30, 0.275), inVoussoir * 0.34);
    albedo = mix(albedo, vec3f(0.068, 0.072, 0.078), sat(mortar * 0.48));
    let rainStain = smoothstep(0.54, 0.84, streak) * (1.0 - smoothstep(5.0, 9.6, p.y));
    albedo *= (1.0 - rainStain * 0.26);
    let mossStain = smoothstep(0.45, 0.80, grit) * (1.0 - smoothstep(-2.0, 4.8, p.y));
    albedo = mix(albedo, vec3f(0.052, 0.082, 0.048), mossStain * 0.48);

    let archIntrados = smoothstep(0.15, 0.85, sat(-n.y));
    let baseDamp = 1.0 - smoothstep(-1.5, 3.8, p.y);
    albedo *= (1.0 - archIntrados * 0.42) * (1.0 - baseDamp * 0.32);

    let lampZ = abs(bz);
    let toLamp = vec3f(vx - 1.02, 10.18, p.z - bz) - p;
    let d2L = dot(toLamp, toLamp);
    let lampDiff = 0.25 + 0.75 * sat(dot(n, toLamp / max(0.08, sqrt(d2L))));
    let lampLit = vec3f(2.45, 1.25, 0.36) * lBoost * lampDiff / (0.85 + 0.62 * d2L) * (1.0 - smoothstep(0.0, 3.5, lampZ));

    let ndl = sat(dot(n, sunDir));
    let duskAmb = mix(vec3f(0.10, 0.13, 0.20), vec3f(0.24, 0.23, 0.30), sat(n.y * 0.5 + 0.5));
    let rosySun = vec3f(1.15, 0.56, 0.40) * ndl * ag * smoothstep(1.5, 9.5, p.y);
    return albedo * (duskAmb + rosySun + lampLit);
}

fn traceGorge(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32) -> f32 {
    if (ray.y > 0.36) { return maxDist; }
    var tm = 0.45;
    var lastT = tm;
    for (var i : i32 = 0; i < 48; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        let h = gorgeHeight(p.xz, zScroll);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 3; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= gorgeHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.12, (p.y - h) * 0.45 + 0.032 * tm);
    }
    return maxDist;
}

fn shadeGorge(p : vec3f, ray : vec3f, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let ag = 0.45 + 0.85 * sat(uniforms.alpenglow);
    let pAmt = 0.55 + 0.85 * sat(uniforms.pines);

    let e = 0.10;
    let hL = gorgeHeight(p.xz - vec2f(e, 0.0), zScroll);
    let hR = gorgeHeight(p.xz + vec2f(e, 0.0), zScroll);
    let hD = gorgeHeight(p.xz - vec2f(0.0, e), zScroll);
    let hU = gorgeHeight(p.xz + vec2f(0.0, e), zScroll);
    var n = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    let rockF = fbm3Z(vec2f((p.x + p.y) * 0.75, pzLin * 0.5), 12.0);
    let cragG = noise2Z(vec2f(p.y * 3.5 + p.x * 2.5, pzLin * 2.0), 48.0);
    let pineTex = noise2Z(vec2f(p.x * 5.0, pzLin * 5.0), 120.0);
    let pineNeedle = noise2Z(vec2f(p.x * 16.0, pzLin * 16.0), 384.0);

    let steep = 1.0 - smoothstep(0.32, 0.76, n.y);
    let limestone = mix(vec3f(0.095, 0.098, 0.108), vec3f(0.30, 0.285, 0.255), sat(rockF * 0.62 + cragG * 0.38));
    let spruceCol = mix(vec3f(0.015, 0.042, 0.022), vec3f(0.058, 0.115, 0.042), sat(pineTex * 0.55 + pineNeedle * 0.45)) * pAmt;
    var albedo = mix(spruceCol, limestone, sat(steep * 0.92 + smoothstep(0.62, 0.84, rockF) * 0.25));

    let vx = viaductX(pzLin);
    let bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    let pierDZ = abs(abs(bz) - 0.5 * BAY_Z);
    let pierDist = length(vec2f(max(0.0, abs(p.x - vx) - 1.58), max(0.0, pierDZ - 1.32)));
    let pierAO = mix(0.32, 1.0, smoothstep(0.0, 1.45, pierDist));
    albedo *= pierAO;

    let riverMask = (1.0 - smoothstep(1.3, 2.6, abs(p.x - (vx - 0.65)))) * (1.0 - smoothstep(-2.85, -1.95, p.y));
    if (riverMask > 0.01) {
        let rWarp = fbm3Z(vec2f(p.x * 0.85, pzLin * 0.375), 9.0);
        let flowA = fbm3Z(vec2f(p.x * 2.2 + rWarp * 1.9, pzLin * 0.625), 15.0);
        let flowB = noise2Z(vec2f(p.x * 5.8 - rWarp * 2.3, pzLin * 1.75), 42.0);
        let eddy = smoothstep(0.28, 0.78, flowA * 0.62 + flowB * 0.38);
        let foamStreak = smoothstep(0.64, 0.88, flowA * 0.48 + flowB * 0.52);
        let pierFoam = (1.0 - smoothstep(0.04, 0.62, pierDist)) * smoothstep(0.32, 0.72, flowB);
        let shoreDamp = smoothstep(0.0, 0.32, riverMask);
        let deepWater = vec3f(0.032, 0.068, 0.095) * mix(0.45, 1.0, pierAO);
        let midCurrent = vec3f(0.11, 0.18, 0.23) * mix(0.58, 1.0, pierAO);
        let foamCol = vec3f(0.44, 0.48, 0.54);
        var riverCol = mix(deepWater, midCurrent, eddy);
        riverCol = mix(riverCol, foamCol, sat(foamStreak * 0.48 + pierFoam * 0.72));
        albedo = mix(albedo * mix(1.0, 0.68, shoreDamp), riverCol, riverMask * 0.94);
    }

    n = normalize(n + vec3f((cragG - 0.5) * 0.32, (pineNeedle - 0.5) * 0.20, (rockF - 0.5) * 0.28));
    let ndl = sat(dot(n, sunDir));
    let amb = mix(vec3f(0.075, 0.105, 0.165), vec3f(0.20, 0.20, 0.26), sat(n.y * 0.5 + 0.5));
    let sunLit = vec3f(1.10, 0.55, 0.38) * ndl * ag * smoothstep(-1.0, 9.5, p.y);
    return albedo * (amb + sunLit);
}

fn applyAlpineFog(col : vec3f, depth : f32, ray : vec3f, mAmt : f32, ag : f32) -> vec3f {
    if (depth >= 58.0) { return col; }
    let fog = 1.0 - exp(-max(0.0, depth - 9.0) * (0.015 + 0.022 * mAmt));
    let farFade = smoothstep(38.0, 56.0, depth);
    let fogCol = mix(vec3f(0.14, 0.17, 0.26), vec3f(0.46, 0.34, 0.38) * (0.65 + 0.35 * ag), sat(ray.y * 1.4 + 0.30));
    return mix(col, fogCol, sat(max(fog * 0.72, farFade)));
}

fn gorgeLeftBaseY(tx : f32, pzLin : f32) -> f32 {
    let vx = viaductX(pzLin);
    let dx = tx - (vx - 0.65);
    return -3.4 + smoothstep(2.4, 15.0, max(0.0, -dx)) * 12.5;
}

fn compositeSlopeSpruces(eye : vec3f, ray : vec3f, bgCol : vec3f, depth : f32, zScroll : f32, sunDir : vec3f) -> vec3f {
    let pAmt = 0.55 + 0.85 * sat(uniforms.pines);
    let mAmt = sat(uniforms.mist);
    let ag = 0.45 + 0.85 * sat(uniforms.alpenglow);
    if (ray.z <= 0.10) { return bgCol; }

    var accCol = vec3f(0.0);
    var trans = 1.0;
    let sStep = 3.0;
    let k0 = floor((eye.z + zScroll) / sStep);
    for (var k : i32 = 0; k < 8; k = k + 1) {
        if (trans < 0.04) { break; }
        let idx = k0 + f32(k);
        let sMod = wrapMod(idx, 8.0);
        let zJit = (hash21(vec2f(sMod * 5.7, 13.1)) - 0.5) * 1.25;
        let sz = (idx + 0.5) * sStep + zJit - zScroll;
        let st = (sz - eye.z) / ray.z;
        if (st <= 2.4 || st >= depth || st > 30.0) { continue; }
        let sp = eye + ray * st;
        if (sp.y > 16.5 || sp.y < -4.2) { continue; }
        let vx = viaductX(sz + zScroll);
        if (sp.x > vx - 2.35 || sp.x < vx - 15.5) { continue; }

        let cellW = 1.65;
        let cellX = floor((sp.x + 0.65 * sin(sMod * 2.1)) / cellW);
        let h1 = hash21(vec2f(cellX * 7.3 + 2.1, sMod * 11.7 + 4.3));
        if (h1 < 0.22) { continue; }
        let h2 = hash21(vec2f(cellX * 13.1 + 5.7, sMod * 3.9 + 19.1));
        let h3 = hash21(vec2f(cellX * 3.7 + 17.3, sMod * 17.1 + 8.9));

        let treeX = (cellX + 0.5 + (h2 - 0.5) * 0.62) * cellW - 0.65 * sin(sMod * 2.1);
        if (treeX > vx - 2.85) { continue; }
        let lx = sp.x - treeX;
        let treeH = 3.25 + 2.85 * h3;
        let halfBase = (0.68 + 0.40 * h1) * (0.72 + 0.28 * h3);
        if (abs(lx) > halfBase * 1.28) { continue; }

        let groundY = gorgeLeftBaseY(treeX, sz + zScroll) - 0.95;
        let ly = sp.y - groundY;
        if (ly < 0.0 || ly > treeH) { continue; }

        let u = sat(ly / treeH);
        let tierPhase = ly * (2.4 + 1.1 * h2) + h1 * 6.0;
        let boughTier = 0.64 + 0.42 * fract(tierPhase) * (1.0 - 0.30 * u);
        let needleJit = (noise2(vec2f(sp.x * 8.5 + sMod * 3.1, sp.y * 7.5)) - 0.5) * 0.32;
        let crownHalf = halfBase * pow(max(0.0, 1.0 - u), 0.76) * boughTier + needleJit * (1.0 - u * 0.7);
        let edge = (1.0 - smoothstep(crownHalf - 0.14, crownHalf + 0.03, abs(lx))) * smoothstep(0.0, 0.14, u);
        let trunk = (1.0 - smoothstep(0.06, 0.11, abs(lx))) * (1.0 - smoothstep(0.18, 0.36, u));
        var alpha = sat(max(edge, trunk));
        if (alpha < 0.02) { continue; }

        let rangeFade = smoothstep(2.6, 5.2, st) * (1.0 - smoothstep(22.0, 29.5, st));
        alpha *= rangeFade;

        let needleTex = noise2(vec2f(sp.x * 14.0 + sMod * 5.0, sp.y * 12.0));
        let sideSun = smoothstep(-0.6, 0.75, -lx / max(0.12, crownHalf) * 0.7 + u * 0.55);
        let deepPine = vec3f(0.009, 0.025, 0.017) * pAmt;
        let litPine = vec3f(0.042, 0.088, 0.040) * pAmt;
        var sCol = mix(deepPine, litPine, sat(needleTex * 0.55 + sideSun * 0.45));
        sCol *= mix(0.55, 1.15, smoothstep(0.05, 0.78, u));
        sCol += vec3f(0.20, 0.095, 0.062) * ag * smoothstep(0.45, 0.98, u) * sideSun * 0.45;
        if (trunk > edge) {
            sCol = vec3f(0.036, 0.028, 0.022);
        }
        sCol = applyAlpineFog(sCol, st, ray, mAmt, ag);
        accCol += sCol * alpha * trans;
        trans *= (1.0 - alpha);
    }
    return accCol + bgCol * trans;
}

fn applyAlpineAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, zScroll : f32, t : f32) -> vec3f {
    let mAmt = sat(uniforms.mist);
    let lBoost = sat(uniforms.lamps);
    let ag = 0.45 + 0.85 * sat(uniforms.alpenglow);

    var outCol = col;

    if (mAmt > 0.02 && ray.z > 0.12) {
        var mistAcc = vec3f(0.0);
        let mStep = 6.0;
        let k0 = floor((eye.z + zScroll) / mStep);
        for (var k : i32 = 0; k < 6; k = k + 1) {
            let idx = k0 + f32(k);
            let mz = (idx + 0.5) * mStep - zScroll;
            let mt = (mz - eye.z) / ray.z;
            if (mt <= 2.5 || mt >= depth || mt > 40.0) { continue; }
            let rangeFade = smoothstep(3.0, 8.5, mt) * (1.0 - smoothstep(28.0, 39.0, mt));
            let mp = eye + ray * mt;
            if (mp.y < -3.0 || mp.y > 7.2) { continue; }
            let vx = viaductX(mz + zScroll);
            let band = exp(-sq((mp.y - 2.2) * 0.36)) * exp(-sq((mp.x - (vx - 0.5)) * 0.16));
            let wisp = fbm4(vec2f(mp.x * 0.24 + 0.28 * sin(t), mp.y * 0.38 - 0.18 * cos(t) + wrapMod(idx, 4.0) * 1.9));
            mistAcc += vec3f(0.42, 0.46, 0.56) * band * smoothstep(0.32, 0.78, wisp) * rangeFade * 0.18;
        }
        outCol += mistAcc * mAmt;
    }

    if (lBoost > 0.02 && ray.z > 0.12) {
        var glowAcc = vec3f(0.0);
        let k0 = floor((eye.z + zScroll) / BAY_Z);
        for (var k : i32 = 0; k < 7; k = k + 1) {
            let idx = k0 + f32(k);
            let lz = (idx + 0.5) * BAY_Z - zScroll;
            let lt = (lz - eye.z) / ray.z;
            if (lt <= 1.2 || lt >= depth + 0.4 || lt > 42.0) { continue; }
            let vx = viaductX(lz + zScroll);
            let lp = vec3f(vx - 1.02, 10.18, lz);
            let toP = lp - eye;
            let proj = dot(toP, ray);
            if (proj <= 0.5 || proj >= depth + 0.25) { continue; }
            let dPerp = length(toP - ray * proj);
            let rangeFade = smoothstep(1.5, 4.0, proj) * (1.0 - smoothstep(30.0, 41.0, proj));
            let core = exp(-dPerp * dPerp * 110.0) * 2.2 + exp(-dPerp * dPerp * 12.0) * 0.38;
            let idMod = wrapMod(idx, 4.0);
            let lCol = select(vec3f(2.35, 1.38, 0.42), vec3f(2.15, 0.42, 0.16), idMod < 0.5);
            glowAcc += lCol * core * rangeFade * lBoost;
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

    let swayX = (sat(uniforms.drift) - 0.5) * 1.85 + 0.18 * sin(t);
    let altY = 8.15 + (sat(uniforms.altitude) - 0.5) * 2.40 + 0.06 * cos(2.0 * t);
    let eye = vec3f(viaductX(zScroll) - 7.1 + swayX, altY, 0.0);
    let lookAt = vec3f(viaductX(zScroll + 16.0) - 1.55 + swayX * 0.20, 7.15 + (sat(uniforms.altitude) - 0.5) * 0.85, 18.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    let sunDir = normalize(vec3f(-0.62, 0.34, 0.71));

    var bestT = 60.0;
    var col = evalAlpenglowSky(ray, t);

    let gT = traceGorge(eye, ray, 58.0, zScroll);
    if (gT < 58.0) {
        bestT = gT;
        col = shadeGorge(eye + ray * gT, ray, zScroll, sunDir);
    }

    var tm = 0.65;
    let viaMax = min(bestT, 54.0);
    for (var i : i32 = 0; i < 64; i = i + 1) {
        if (tm >= viaMax) { break; }
        let p = eye + ray * tm;
        let resV = mapViaduct(p, zScroll);
        if (resV.x < 0.012 + 0.0014 * tm) {
            let e = 0.018;
            let d0 = resV.x;
            let n = normalize(vec3f(
                mapViaduct(p + vec3f(e, 0.0, 0.0), zScroll).x - d0,
                mapViaduct(p + vec3f(0.0, e, 0.0), zScroll).x - d0,
                mapViaduct(p + vec3f(0.0, 0.0, e), zScroll).x - d0
            ) + vec3f(1e-6));
            bestT = tm;
            col = shadeViaduct(p, n, resV.y, ray, zScroll, sunDir);
            break;
        }
        tm += max(0.025, resV.x * 0.72);
    }

    let ag = 0.45 + 0.85 * sat(uniforms.alpenglow);
    col = applyAlpineFog(col, bestT, ray, sat(uniforms.mist), ag);
    col = compositeSlopeSpruces(eye, ray, col, bestT, zScroll, sunDir);
    col = applyAlpineAtmosphere(eye, ray, col, bestT, zScroll, t);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

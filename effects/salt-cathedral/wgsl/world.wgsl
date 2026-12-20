// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    uplight: f32,
    brine: f32,
    mist: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const BAY_Z: f32 = 5.0;
const PERIOD_Z: f32 = 15.0;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x)) * 1597334677u) ^ (u32(i32(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(mix(hashCell(i), hashCell(i + vec2f(1.0, 0.0)), f.x),
               mix(hashCell(i + vec2f(0.0, 1.0)), hashCell(i + vec2f(1.0)), f.x), f.y);
}

fn fbm4(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.5;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 4; i++) {
        v += a * noise2(p);
        p = vec2f(1.63 * p.x - 1.25 * p.y, 1.25 * p.x + 1.63 * p.y) + vec2f(8.31, 3.17);
        a *= 0.5;
    }
    return v;
}

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn turn(p: vec2f, a: f32) -> vec2f { return p * cos(a) + vec2f(-p.y, p.x) * sin(a); }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn camera(t: f32) -> vec3f {
    var bob: f32 = 0.025 * sin(2.0 * t);
    return vec3f(0.55 * (uniforms.travel - 0.5), 1.85 + 0.38 * (uniforms.altitude - 0.5) + bob, 1.8 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f, t: f32) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    var yz: vec2f = turn(vec2f(film.y, 0.96), -(0.06 - 0.03 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.06 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn evalCathedralLights(p: vec3f, n: vec3f, zScroll: f32, t: f32) -> vec3f {
    var uBoost: f32 = 0.38 + 1.05 * uniforms.uplight;
    var pz: f32 = p.z + zScroll;
    var b0: f32 = floor(pz / BAY_Z);
    var acc: vec3f = vec3f(0.0);
    for (var k: i32 = -1; k <= 1; k++) {
        var b: f32 = b0 + f32(k);
        var lz: f32 = (b + 0.14) * BAY_Z - zScroll;
        var bMod: f32 = wrapMod(b, 3.0);
        var isCyan: bool = (i32(bMod) == 1);
        var lCol: vec3f = select(vec3f(2.85, 1.52, 0.58), vec3f(0.28, 1.48, 2.15), isCyan);
        var pulse: f32 = 0.95 + 0.05 * sin(2.0 * t + bMod * 2.1);
        for (var s: i32 = 0; s < 2; s++) {
            var sx: f32 = select(2.72, -2.72, s == 0);
            var lPos: vec3f = vec3f(sx, 0.48, lz);
            var toL: vec3f = lPos - p;
            var d2: f32 = dot(toL, toL);
            var lDir: vec3f = toL / max(0.06, sqrt(d2));
            var upCone: f32 = 0.16 + 0.84 * smoothstep(-0.20, 0.72, -lDir.y);
            var diff: f32 = 0.10 + 0.90 * sat(dot(n, lDir));
            var atten: f32 = 1.0 / (0.65 + 0.24 * d2);
            acc += lCol * uBoost * pulse * upCone * diff * atten;
        }
    }
    var altarTo: vec3f = vec3f(0.0, 2.75, 36.2) - p;
    var ad2: f32 = dot(altarTo, altarTo);
    var altarDiff: f32 = 0.20 + 0.80 * sat(dot(n, altarTo / max(0.1, sqrt(ad2))));
    acc += vec3f(2.45, 1.65, 0.78) * uBoost * altarDiff / (1.0 + 0.015 * ad2);
    return acc;
}

fn evalCathedralSdf(p: vec3f, zScroll: f32) -> vec2f {
    var pz: f32 = p.z + zScroll;
    var bz: f32 = wrapMod(pz, BAY_Z);
    var pzMod: f32 = wrapMod(pz, PERIOD_Z);
    var ax: f32 = abs(p.x);

    var az: f32 = pzMod * (6.2831853 / PERIOD_Z);
    var rough: f32 = (sin(az * 3.0 + p.y * 1.45) * cos(p.x * 1.15 - p.y * 0.85) + 0.45 * sin(az * 6.0 - p.x * 2.2)) * 0.075;

    var naveRoof: f32 = 7.05 - 0.34 * pow(ax, 1.38) + rough * 0.8;
    var aisleRoof: f32 = 5.05 - 0.22 * sq(max(0.0, ax - 4.9)) + rough * 1.3;
    var vaultY: f32 = mix(naveRoof, aisleRoof, smoothstep(3.0, 4.1, ax));
    var dCeiling: f32 = vaultY - p.y;
    var dOuterWall: f32 = (6.75 + rough * 1.6) - ax;

    var dRibZ: f32 = min(bz, BAY_Z - bz);
    var diag1: f32 = abs(ax * 0.72 - abs(bz - 0.5 * BAY_Z));
    var ribTrans: f32 = (1.0 - smoothstep(0.14, 0.36, dRibZ)) * 0.36;
    var ribDiag: f32 = (1.0 - smoothstep(0.10, 0.28, diag1)) * 0.22 * (1.0 - smoothstep(2.6, 3.6, ax));
    dCeiling -= max(ribTrans, ribDiag) * smoothstep(3.2, 4.8, p.y);

    var stalD: f32 = 10.0;
    if (ax < 1.25 && p.y > 4.4 && dRibZ > 0.75) {
        var scP: vec2f = vec2f(p.x * 4.5, pzMod * 4.5);
        var sCell: vec2f = floor(scP);
        var sF: vec2f = fract(scP) - vec2f(0.5);
        var sHash: f32 = hashCell(sCell + vec2f(17.0, 31.0));
        if (sHash > 0.78) {
            var hangLen: f32 = (0.35 + 1.25 * sq((sHash - 0.78) / 0.22)) * (1.0 - smoothstep(0.25, 1.15, ax));
            var tipY: f32 = vaultY - hangLen;
            var u: f32 = sat((p.y - tipY) / max(0.12, hangLen));
            var rCone: f32 = (0.008 + 0.052 * u * u);
            var rXZ: f32 = length(sF) / 4.5;
            stalD = max(rXZ - rCone, tipY - p.y);
        }
    }

    var pierZ: f32 = min(bz, BAY_Z - bz);
    var plinthPad: f32 = (1.0 - smoothstep(0.60, 0.85, p.y)) * 0.16 + (1.0 - smoothstep(0.0, 0.22, abs(p.y - 3.65))) * 0.15;
    var pierHalf: f32 = 0.58 + plinthPad;
    var pierBox: vec2f = vec2f(abs(ax - 3.45) - pierHalf, pierZ - pierHalf);
    var dPier: f32 = length(max(pierBox, vec2f(0.0))) + min(max(pierBox.x, pierBox.y), 0.0) - 0.04 + rough * 0.22;

    var archCenterZ: f32 = 0.5 * BAY_Z;
    var archR: f32 = 2.04;
    var dArchCut: f32 = length(vec2f(bz - archCenterZ, max(0.0, p.y - 3.72))) - archR;
    var dArcadeWall: f32 = max(abs(ax - 3.45) - 0.54, max(3.68 - p.y, -dArchCut)) + rough * 0.20;
    var dPiersAll: f32 = min(dPier, dArcadeWall);

    var step1: f32 = smoothstep(2.08, 2.24, ax) * 0.20;
    var step2: f32 = smoothstep(2.48, 2.66, ax) * 0.24;
    var floorY: f32 = 0.00 + step1 + step2 + rough * 0.05;
    var bowZ: f32 = 0.5 * BAY_Z - 0.42 * cos(sat(ax / 2.2) * 3.14159);
    var damDist: f32 = abs(bz - bowZ);
    var isDam: f32 = (1.0 - smoothstep(0.07, 0.24, damDist)) * (1.0 - smoothstep(2.00, 2.30, ax));
    var damY: f32 = 0.19 + 0.03 * sin(p.x * 9.0 + az * 3.0);
    var dFloor: f32 = p.y - max(floorY, mix(-0.4, damY, isDam));

    var archApse: f32 = length(vec2f(p.x, max(0.0, p.y - 2.6)));
    var apseDepth: f32 = 36.2 + 2.4 * (1.0 - smoothstep(0.0, 2.8, archApse));
    var altarArch: f32 = length(vec2f(p.x * 1.15, max(0.0, p.y - 2.25) * 0.85));
    var nicheRecess: f32 = (1.0 - smoothstep(1.35, 1.75, altarArch)) * smoothstep(0.45, 0.85, p.y) * 1.15;
    var dApse: f32 = (apseDepth + nicheRecess) - p.z + rough * 0.25;
    var altarQ: vec3f = abs(p - vec3f(0.0, 0.72, 37.8)) - vec3f(0.75, 0.58, 0.45);
    var dAltar: f32 = length(max(altarQ, vec3f(0.0))) + min(max(altarQ.x, max(altarQ.y, altarQ.z)), 0.0);
    dApse = min(dApse, dAltar);

    var dEnv: f32 = min(min(dCeiling, dOuterWall), min(dFloor, dApse));
    var dAll: f32 = min(min(dEnv, dPiersAll), stalD);

    var matId: f32 = 1.0;
    if (stalD <= dAll + 0.006) { matId = 3.0; }
    else if (isDam > 0.35 && dFloor <= dAll + 0.025) { matId = 2.0; }
    return vec2f(dAll, matId);
}

fn calcSaltNormal(p: vec3f, zScroll: f32) -> vec3f {
    var e: f32 = 0.008;
    var k1: vec3f = vec3f(1.0, -1.0, -1.0);
    var k2: vec3f = vec3f(-1.0, -1.0, 1.0);
    var k3: vec3f = vec3f(-1.0, 1.0, -1.0);
    var k4: vec3f = vec3f(1.0, 1.0, 1.0);
    var n: vec3f = k1 * evalCathedralSdf(p + k1 * e, zScroll).x
                 + k2 * evalCathedralSdf(p + k2 * e, zScroll).x
                 + k3 * evalCathedralSdf(p + k3 * e, zScroll).x
                 + k4 * evalCathedralSdf(p + k4 * e, zScroll).x;
    return normalize(n + vec3f(1e-6));
}

fn traceCathedral(eye: vec3f, ray: vec3f, maxDist: f32, zScroll: f32, isRefl: bool) -> vec2f {
    var t: f32 = select(0.24, 0.16, isRefl);
    var lastT: f32 = t;
    var limit: f32 = min(maxDist, 40.0);
    var maxSteps: i32 = select(58, 26, isRefl);
    var outMat: f32 = 1.0;
    for (var k: i32 = 0; k < 58; k++) {
        if (k >= maxSteps || t > limit) { break; }
        var p: vec3f = eye + ray * t;
        var res: vec2f = evalCathedralSdf(p, zScroll);
        if (res.x < 0.010) {
            var lo: f32 = lastT;
            var hi: f32 = t;
            var m: f32 = res.y;
            for (var b: i32 = 0; b < 2; b++) {
                var mid: f32 = 0.5 * (lo + hi);
                var mr: vec2f = evalCathedralSdf(eye + ray * mid, zScroll);
                if (mr.x < 0.005) { hi = mid; m = mr.y; } else { lo = mid; }
            }
            return vec2f(hi, m);
        }
        lastT = t;
        t += max(0.045, res.x * 0.90);
    }
    return vec2f(limit, outMat);
}

fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2f(i.x, y0)), hashCell(vec2f(i.x + 1.0, y0)), f.x),
        mix(hashCell(vec2f(i.x, y1)), hashCell(vec2f(i.x + 1.0, y1)), f.x),
        f.y
    );
}

fn fbm3Z(pIn: vec2f, repY: f32) -> f32 {
    var p: vec2f = pIn;
    var v: f32 = 0.0;
    var a: f32 = 0.5;
    var r: f32 = repY;
    for (var i: i32 = 0; i < 3; i++) {
        v += a * noise2Z(p, r);
        p = vec2f(p.x * 2.03 + 7.13, p.y * 2.0 + 0.37 * r);
        r *= 2.0;
        a *= 0.5;
    }
    return v / 0.875;
}

fn shadeHalite(p: vec3f, ray: vec3f, matId: f32, zScroll: f32, t: f32, isRefl: bool) -> vec3f {
    var n: vec3f = select(calcSaltNormal(p, zScroll), normalize(vec3f(-sign(p.x) * 0.5, -0.6, -0.5)), isRefl);
    var isApse: bool = (p.z > 35.4);
    var pzLin: f32 = select(p.z + zScroll, 0.0, isApse);
    var az: f32 = pzLin * (6.28318530718 / PERIOD_Z);

    var tw: vec3f = abs(n);
    tw = tw * tw;
    tw /= max(0.0001, tw.x + tw.y + tw.z);

    var chiseled: f32 = 0.0;
    var chipF: f32 = 0.0;
    var crystalFace: f32 = 0.0;
    var crystalGlint: f32 = 0.0;
    if (isRefl) {
        if (tw.x > 0.01) { chiseled += noise2Z(vec2f(p.y * 2.2, pzLin * 2.0), 30.0) * tw.x; }
        if (tw.y > 0.01) { chiseled += noise2Z(vec2f(p.x * 2.2, pzLin * 2.0), 30.0) * tw.y; }
        if (tw.z > 0.01) { chiseled += noise2Z(vec2f(p.x * 2.2, p.y * 2.2), 1024.0) * tw.z; }
        chipF = chiseled;
        crystalFace = chiseled;
        crystalGlint = chiseled;
    } else {
        if (tw.x > 0.01) {
            var chX: f32 = fbm3Z(vec2f(p.y * 2.2, pzLin * 2.0), 30.0);
            var cpX: f32 = fbm3Z(vec2f(p.y * 5.2 + chX * 0.9, pzLin * 5.0), 75.0);
            chiseled += chX * tw.x;
            chipF += cpX * tw.x;
            crystalFace += noise2Z(vec2f(p.y * 16.0 + cpX * 1.4, pzLin * 16.0), 240.0) * tw.x;
            crystalGlint += noise2Z(vec2f(p.y * 32.0, pzLin * 32.0), 480.0) * tw.x;
        }
        if (tw.y > 0.01) {
            var chY: f32 = fbm3Z(vec2f(p.x * 2.2, pzLin * 2.0), 30.0);
            var cpY: f32 = fbm3Z(vec2f(p.x * 5.2 + chY * 0.9, pzLin * 5.0), 75.0);
            chiseled += chY * tw.y;
            chipF += cpY * tw.y;
            crystalFace += noise2Z(vec2f(p.x * 16.0 + cpY * 1.4, pzLin * 16.0), 240.0) * tw.y;
            crystalGlint += noise2Z(vec2f(p.x * 32.0, pzLin * 32.0), 480.0) * tw.y;
        }
        if (tw.z > 0.01) {
            var chZ: f32 = fbm3Z(vec2f(p.x * 2.2, p.y * 2.2), 1024.0);
            var cpZ: f32 = fbm3Z(vec2f(p.x * 5.2 + chZ * 0.9, p.y * 5.2), 1024.0);
            chiseled += chZ * tw.z;
            chipF += cpZ * tw.z;
            crystalFace += noise2Z(vec2f(p.x * 16.0 + cpZ * 1.4, p.y * 16.0), 1024.0) * tw.z;
            crystalGlint += noise2Z(vec2f(p.x * 32.0, p.y * 32.0), 1024.0) * tw.z;
        }
    }

    var bandPhase: f32 = p.y * 2.5 + 0.35 * sin(az) + (chiseled - 0.5) * 2.2;
    var bands: f32 = 0.30 + 0.40 * (0.5 + 0.5 * sin(bandPhase * 3.14159));
    var crease: f32 = 1.0 - smoothstep(0.0, 0.22, abs(chipF - 0.50));
    var sharpVein: f32 = pow(1.0 - sat(abs(chiseled - 0.52) * 2.6), 3.0);
    var roseVein: f32 = smoothstep(0.58, 0.90, 0.5 + 0.5 * cos(bandPhase * 4.2 + chiseled * 2.4)) * (0.45 + 0.55 * chipF);

    if (!isRefl) {
        var bump: vec3f = normalize(vec3f(
            (chipF - 0.5) * 0.54 + (crystalFace - 0.5) * 0.28,
            (chiseled - 0.5) * 0.44 - crease * 0.24,
            (crystalFace - 0.5) * 0.46
        ));
        n = normalize(mix(n, bump, 0.28));
    }

    var deepSlate: vec3f = vec3f(0.085, 0.095, 0.110);
    var silverSalt: vec3f = vec3f(0.32, 0.33, 0.34);
    var roseQuartz: vec3f = vec3f(0.40, 0.27, 0.25);
    var brightHalite: vec3f = vec3f(0.76, 0.76, 0.74);

    var base: vec3f = mix(deepSlate, silverSalt, mix(bands, 0.34 + 0.46 * chiseled, tw.y));
    base = mix(base, roseQuartz, roseVein * 0.30 * (1.0 - tw.y * 0.65));
    base = mix(base, brightHalite, sat(sharpVein * 0.55 + smoothstep(0.68, 0.92, chipF) * 0.36));
    base *= (0.68 + 0.48 * chiseled) * (1.0 - 0.42 * crease);

    if (isApse) {
        var archDist: f32 = abs(length(vec2f(p.x * 1.15, max(0.0, p.y - 2.25) * 0.85)) - 1.55);
        var archTrim: f32 = 1.0 - smoothstep(0.05, 0.24, archDist);
        var ribs: f32 = 1.0 - smoothstep(0.04, 0.14, abs(fract(p.x * 1.25 + 0.5) - 0.5));
        base = mix(base, vec3f(0.62, 0.52, 0.36), archTrim * 0.68);
        base *= (0.82 + 0.26 * ribs);
    }

    if (matId > 1.5) {
        base = mix(vec3f(0.48, 0.48, 0.44), vec3f(0.88, 0.85, 0.78), 0.35 + 0.65 * chipF);
    }

    var saltCrust: f32 = (1.0 - smoothstep(0.10, 0.46, p.y)) * smoothstep(0.30, 0.74, chipF);
    base = mix(base, vec3f(0.82, 0.80, 0.76), saltCrust * 0.72);

    var lights: vec3f = evalCathedralLights(p, n, zScroll, t);
    var graze: f32 = pow(1.0 - sat(dot(n, -ray)), 2.6);
    var lowZone: f32 = 1.0 - smoothstep(0.15, 2.35, p.y);
    var rimCatch: f32 = (0.35 + 0.65 * smoothstep(0.48, 0.86, chipF)) * (0.35 + 0.65 * graze);
    var hotWash: vec3f = lights * (0.32 * graze + 0.58 * lowZone * rimCatch);

    var facetSpec: f32 = pow(sat(crystalFace), 9.0) * (0.28 + 0.72 * graze) * 0.42;
    var glintSpec: f32 = pow(sat(crystalGlint), 14.0) * smoothstep(0.50, 0.86, chipF) * 1.15;

    var brineProx: f32 = exp(-0.24 * max(0.0, p.y)) * (1.0 - smoothstep(1.8, 5.2, abs(p.x)));
    var brineBounce: vec3f = vec3f(0.06, 0.46, 0.40) * (0.45 + 0.65 * uniforms.brine) * brineProx * (0.45 + 0.55 * sat(-n.y));
    var amb: vec3f = vec3f(0.048, 0.058, 0.072) * (0.5 + 0.5 * sat(n.y * 0.5 + 0.5));

    var aisleAO: f32 = 0.28 + 0.72 * smoothstep(0.0, 2.8, 6.4 - abs(p.x));
    return base * aisleAO * (amb + brineBounce + lights) + (hotWash + lights * (facetSpec + glintSpec)) * aisleAO;
}

fn shadeBrine(p: vec3f, ray: vec3f, t: f32, zScroll: f32) -> vec3f {
    var pzLin: f32 = p.z + zScroll;
    var bAmp: f32 = 0.45 + 0.82 * uniforms.brine;

    var adv: vec2f = vec2f(0.16 * cos(t), 0.20 * sin(t));
    var r1: f32 = fbm3Z(vec2f(p.x * 3.0, pzLin * 3.0) + adv, 45.0);
    var r2: f32 = noise2Z(vec2f(p.x * 10.0, pzLin * 10.0) - adv * 1.4, 150.0);
    var n: vec3f = normalize(vec3f((r1 - 0.5) * 0.018, 1.0, (r2 - 0.5) * 0.022));

    var refr: vec3f = refract(ray, n, 0.75);
    var bedDepth: f32 = 0.38 + 0.20 * (1.0 - smoothstep(0.0, 2.1, abs(p.x)));
    var bedP: vec3f = p + refr * (bedDepth / max(0.20, -refr.y));
    var bedPz: f32 = bedP.z + zScroll;
    var saltFloor: f32 = fbm3Z(vec2f(bedP.x * 3.0, bedPz * 3.0), 45.0);
    var caustic: f32 = pow(sat(noise2Z(vec2f(bedP.x * 8.0 + 0.22 * sin(t), bedPz * 8.0 + 0.22 * cos(t)), 120.0)), 3.0);
    var poolGlow: vec3f = mix(vec3f(0.012, 0.16, 0.14), vec3f(0.18, 0.62, 0.52), saltFloor * 0.68 + caustic * 0.42) * bAmp;
    var lightsFloor: vec3f = evalCathedralLights(p, vec3f(0.0, 1.0, 0.0), zScroll, t);
    var waterBody: vec3f = poolGlow * (0.58 + 0.42 * length(lightsFloor) * 0.32);

    var bounce: vec3f = reflect(ray, n);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);
    var rh: vec2f = traceCathedral(p + vec3f(0.0, 0.02, 0.0), bounce, 38.0, zScroll, true);
    var reflCol: vec3f = shadeHalite(p + bounce * rh.x, bounce, rh.y, zScroll, t, true);
    var rFog: f32 = 1.0 - exp(-max(0.0, rh.x - 4.0) * (0.016 + 0.022 * uniforms.mist));
    reflCol = mix(reflCol, vec3f(0.10, 0.14, 0.16), rFog);

    var nDotV: f32 = sat(dot(n, -ray));
    var fres: f32 = mix(0.16, 0.92, pow(1.0 - nDotV, 2.6));
    return mix(waterBody, reflCol, fres);
}

fn applyAtmosphere(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, zScroll: f32) -> vec3f {
    var d: f32 = max(0.0, min(depth, 40.0) - 4.0);
    var tau: f32 = d * (0.010 + 0.022 * uniforms.mist);
    var fogCol: vec3f = mix(vec3f(0.075, 0.10, 0.12), vec3f(0.32, 0.22, 0.12) * (0.45 + 0.55 * uniforms.uplight), 0.46);
    var outCol: vec3f = mix(col, fogCol, 1.0 - exp(-tau));

    if (ray.z > 0.15) {
        var uBoost: f32 = 0.38 + 1.05 * uniforms.uplight;
        var startBay: f32 = floor((eye.z + zScroll) / BAY_Z);
        for (var k: i32 = 0; k < 5; k++) {
            var b: f32 = startBay + f32(k);
            var lz: f32 = (b + 0.14) * BAY_Z - zScroll;
            if (lz <= eye.z + 0.5 || lz > 35.5) { continue; }
            var bMod: f32 = wrapMod(b, 3.0);
            var isCyan: bool = (i32(bMod) == 1);
            var lCol: vec3f = select(vec3f(2.85, 1.52, 0.58), vec3f(0.28, 1.48, 2.15), isCyan);
            var pulse: f32 = 0.95 + 0.05 * sin(2.0 * t + bMod * 2.1);
            for (var s: i32 = 0; s < 2; s++) {
                var sx: f32 = select(2.72, -2.72, s == 0);
                var lPos: vec3f = vec3f(sx, 0.48, lz);
                var toL: vec3f = lPos - eye;
                var lDist: f32 = length(toL);
                if (lDist > depth + 0.35) { continue; }
                var lDir: vec3f = toL / max(0.01, lDist);
                var angDist: f32 = length(ray - lDir) * lDist;
                var vis: f32 = smoothstep(lDist - 0.5, lDist + 0.05, depth);
                var halo: f32 = exp(-angDist * 7.5) * 0.65 + exp(-angDist * 2.0) * 0.12;
                outCol += lCol * uBoost * pulse * halo * vis / (1.0 + 0.016 * lDist * lDist) * (0.45 + 0.65 * uniforms.mist);
            }
            var mt: f32 = (lz + 2.5 - eye.z) / max(0.15, ray.z);
            if (mt > 3.5 && mt < depth && (lz + 2.5) < 35.5) {
                var mp: vec2f = eye.xy + ray.xy * mt;
                var band: f32 = exp(-sq((mp.y - 2.05) * 1.4)) * (1.0 - smoothstep(2.6, 5.2, abs(mp.x)));
                var mTex: f32 = fbm4(vec2f(mp.x * 0.72 + 0.24 * cos(t), bMod * 3.1 + 0.24 * sin(t)));
                outCol += vec3f(0.46, 0.48, 0.50) * band * mTex * uniforms.mist * 0.24 * exp(-0.04 * mt);
            }
        }
    }
    return outCol;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.time) * PERIOD_Z;
    var eye: vec3f = camera(t);
    var ray: vec3f = viewRay(uv, t);

    var brineT: f32 = 120.0;
    if (ray.y < -0.001 && eye.y > 0.14) {
        var bt: f32 = (eye.y - 0.14) / (-ray.y);
        var bp: vec3f = eye + ray * bt;
        if (bt < 36.2 && abs(bp.x) <= 2.18) {
            brineT = bt;
        }
    }

    var ch: vec2f = traceCathedral(eye, ray, min(brineT + 0.05, 40.0), zScroll, false);
    var depth: f32 = ch.x;
    var col: vec3f = vec3f(0.0);
    if (brineT < ch.x && brineT < 36.2) {
        depth = brineT;
        col = shadeBrine(eye + ray * brineT, ray, t, zScroll);
    } else {
        col = shadeHalite(eye + ray * ch.x, ray, ch.y, zScroll, t, false);
    }

    col = applyAtmosphere(eye, ray, col, depth, t, zScroll);
    return vec4f(max(col, vec3f(0.0)), depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x, 1.0 - uv.y));
}

// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    rain: f32,
    lanterns: f32,
    humidity: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const BAY_Z: f32 = 3.2;
const PERIOD_Z: f32 = 9.6;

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
    var stepBob: f32 = 0.028 * sin(4.0 * t);
    return vec3f(0.48 * (uniforms.travel - 0.5), 1.48 + 0.34 * (uniforms.altitude - 0.5) + stepBob, 1.6 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f, t: f32) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    var yz: vec2f = turn(vec2f(film.y, 0.94), -(0.065 - 0.03 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.06 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn evalLanternLight(p: vec3f, n: vec3f, zScroll: f32, t: f32) -> vec3f {
    var lBoost: f32 = 0.32 + 0.96 * uniforms.lanterns;
    var pz: f32 = p.z + zScroll;
    var bay0: f32 = floor(pz / BAY_Z);
    var acc: vec3f = vec3f(0.0);
    for (var k: i32 = -1; k <= 1; k++) {
        var b: f32 = bay0 + f32(k);
        var lz: f32 = (b + 0.5) * BAY_Z - zScroll;
        var bMod: f32 = wrapMod(b, 3.0);
        var flicker: f32 = 0.94 + 0.06 * sin(3.0 * t + bMod * 2.1);
        for (var s: i32 = 0; s < 2; s++) {
            var sx: f32 = select(2.68, -2.68, s == 0);
            var lPos: vec3f = vec3f(sx, 3.16, lz);
            var toL: vec3f = lPos - p;
            var d2: f32 = dot(toL, toL);
            var lDir: vec3f = toL / max(0.05, sqrt(d2));
            var diff: f32 = 0.22 + 0.78 * sat(dot(n, lDir));
            var atten: f32 = 1.0 / (1.0 + 0.24 * d2);
            acc += vec3f(2.45, 1.28, 0.36) * lBoost * flicker * diff * atten;
        }
    }
    return acc;
}

fn shadeGlassAndMullions(p: vec3f, ray: vec3f, n: vec3f, arcPos: f32, pz: f32, t: f32, zScroll: f32) -> vec3f {
    var bayZ: f32 = wrapMod(pz, BAY_Z);
    var bayMod: f32 = wrapMod(floor(pz / BAY_Z), 3.0);
    var dMainRib: f32 = min(bayZ, BAY_Z - bayZ);
    var subBar: f32 = abs(fract(bayZ / (BAY_Z * 0.25)) - 0.5) * (BAY_Z * 0.25);
    var purlin: f32 = abs(fract(arcPos / 0.56) - 0.5) * 0.56;
    var mainPurlin: f32 = abs(fract(arcPos / 2.24) - 0.5) * 2.24;

    var isVault: bool = (p.y > 4.18);
    var trussBand: f32 = abs(dMainRib - 0.13);
    var trussRing: f32 = length(vec2f(dMainRib - 0.065, abs(fract(arcPos * 2.4) - 0.5) / 2.4));
    var isTrussWeb: bool = isVault && (dMainRib < 0.155) && ((trussBand < 0.022) || (abs(trussRing - 0.052) < 0.016));
    var isMainIron: bool = (dMainRib < 0.068) || isTrussWeb || (mainPurlin < 0.046) || (abs(p.y - 4.08) < 0.12) || (abs(p.y - 1.95) < 0.036);
    var isSubIron: bool = (subBar < 0.020) || (purlin < 0.015);

    if (isMainIron || isSubIron) {
        var ironGrain: f32 = noise2(vec2f(arcPos * 14.0, wrapMod(pz, PERIOD_Z) * 14.0));
        var ironBase: vec3f = mix(vec3f(0.014, 0.028, 0.034), vec3f(0.036, 0.056, 0.058), ironGrain);
        var skyFill: vec3f = vec3f(0.16, 0.30, 0.46) * (0.38 + 0.62 * smoothstep(2.0, 8.5, p.y));
        var lLit: vec3f = evalLanternLight(p, n, zScroll, t);
        var rivet: f32 = select(0.0, exp(-180.0 * sq(abs(fract(arcPos * 4.5) - 0.5))) * 0.22, isMainIron);
        return ironBase * (skyFill + lLit * 0.72) + vec3f(0.08, 0.14, 0.18) * rivet;
    }

    var elev: f32 = sat((p.y - 0.4) / 8.8);
    var skyLow: vec3f = vec3f(0.24, 0.46, 0.68);
    var skyMid: vec3f = vec3f(0.12, 0.27, 0.46);
    var skyZenith: vec3f = vec3f(0.045, 0.115, 0.24);
    var cloudMix: vec3f = mix(mix(skyLow, skyMid, smoothstep(0.0, 0.52, elev)), skyZenith, smoothstep(0.42, 1.0, elev));
    var cl: f32 = fbm4(vec2f(arcPos * 0.34 + 0.16 * cos(t), wrapMod(pz, PERIOD_Z) * 0.20 + 0.14 * sin(t)));
    var outside: vec3f = cloudMix * (0.76 + 0.48 * cl);

    var sideShift: f32 = select(-3.7, 5.1, p.x > 0.0);
    var treeLine: f32 = 2.85 + 1.15 * fbm4(vec2f(wrapMod(pz, PERIOD_Z) * 0.44 + sideShift, 1.7));
    if (p.y < treeLine) {
        var tMask: f32 = smoothstep(0.0, 0.55, treeLine - p.y);
        var canopy: f32 = noise2(vec2f(wrapMod(pz, PERIOD_Z) * 3.8, p.y * 3.2));
        var woods: vec3f = vec3f(0.032, 0.082, 0.125) * (0.68 + 0.55 * canopy);
        outside = mix(outside, woods, tMask * 0.78);
    }

    var rAmp: f32 = 0.25 + 0.85 * uniforms.rain;
    var gUV: vec2f = vec2f(wrapMod(pz, PERIOD_Z) * 9.5, arcPos * 4.8);
    var sideTag: f32 = select(0.0, 3.0, p.x > 0.0);
    var colId: f32 = hashCell(vec2f(floor(gUV.x), bayMod * 7.0 + sideTag));
    var dropY: f32 = fract(gUV.y * 0.55 + fract(uniforms.time) * 2.0 + colId * 7.0);
    var dropX: f32 = fract(gUV.x) - 0.5 - 0.14 * sin(gUV.y * 4.2 + colId * 19.0);
    var head: f32 = exp(-sq(dropX * 14.0) - sq((dropY - 0.16) * 20.0));
    var trail: f32 = exp(-sq(dropX * 20.0)) * smoothstep(0.14, 0.22, dropY) * (1.0 - smoothstep(0.22, 0.88, dropY)) * 0.36;
    var microBead: f32 = smoothstep(0.68, 0.92, noise2(gUV * vec2f(6.5, 5.5) + vec2f(0.0, 0.25 * sin(t))));
    var wetGlass: f32 = sat((head + trail + microBead * 0.28) * rAmp);

    var fogPane: f32 = (1.0 - smoothstep(0.015, 0.18, min(subBar, purlin))) * (0.22 + 0.48 * uniforms.humidity);
    var lLit: vec3f = evalLanternLight(p, n, zScroll, t);
    var warmRefl: vec3f = lLit * (0.025 + 0.11 * wetGlass + 0.08 * fogPane) * (1.0 - smoothstep(3.8, 5.8, p.y));
    var rainGlint: vec3f = (vec3f(0.45, 0.72, 0.96) * 0.28 + lLit * 0.22) * (head * 0.85 + trail * 0.30) * rAmp;

    var col: vec3f = mix(outside, outside * 0.82 + vec3f(0.07, 0.15, 0.23), fogPane * 0.45);
    col += warmRefl + rainGlint;
    return col;
}

fn shadeEndWall(p: vec3f, ray: vec3f, t: f32, zScroll: f32) -> vec3f {
    var ax: f32 = abs(p.x);
    var rArch: f32 = length(vec2f(p.x, max(0.0, p.y - 4.10)));
    var inVault: bool = (p.y < 4.10 && ax < 5.05) || (p.y >= 4.10 && rArch < 5.05);
    if (!inVault) { return vec3f(0.02, 0.04, 0.06); }

    var vMull: f32 = abs(fract(p.x / 0.84) - 0.5) * 0.84;
    var hMull: f32 = abs(fract(p.y / 0.72) - 0.5) * 0.72;
    var mainFrame: bool = (abs(p.y - 4.08) < 0.11) || (abs(p.y - 2.45) < 0.07) || (abs(ax - 1.65) < 0.07) || (abs(rArch - 4.95) < 0.09);
    var subFrame: bool = (vMull < 0.025) || (hMull < 0.022);
    var doorFrame: bool = (ax < 1.05 && p.y < 2.45) && ((ax < 0.04) || (abs(ax - 1.0) < 0.05) || (abs(p.y - 0.85) < 0.04));

    if (mainFrame || subFrame || doorFrame) {
        return vec3f(0.028, 0.055, 0.074);
    }
    var elev: f32 = sat(p.y / 8.8);
    var skyEnd: vec3f = mix(vec3f(0.30, 0.50, 0.66), vec3f(0.11, 0.24, 0.42), pow(elev, 0.75));
    var trees: f32 = 3.8 + 1.2 * fbm4(vec2f(p.x * 0.45, 2.3));
    if (p.y < trees) {
        var tm: f32 = smoothstep(0.0, 0.8, trees - p.y);
        skyEnd = mix(skyEnd, vec3f(0.075, 0.155, 0.21) * (0.75 + 0.45 * noise2(p.xy * 1.4)), tm * 0.65);
    }
    return skyEnd;
}

struct HitGeom {
    hit: bool,
    t: f32,
    n: vec3f,
    p: vec3f,
}

fn traceGalleryIron(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32) -> HitGeom {
    var res: HitGeom;
    res.hit = false;
    res.t = tMax;
    res.n = vec3f(0.0, 1.0, 0.0);
    res.p = vec3f(0.0);

    for (var s: i32 = 0; s < 2; s++) {
        var sx: f32 = select(3.55, -3.55, s == 0);
        if (abs(ray.x) > 0.01) {
            var rt: f32 = (sx - eye.x) / ray.x;
            if (rt > 0.25 && rt < res.t) {
                var hp: vec3f = eye + ray * rt;
                if (hp.z > 0.0 && hp.z < 41.5 && hp.y >= 3.12 && hp.y <= 5.00) {
                    var pz: f32 = hp.z + zScroll;
                    var bz: f32 = wrapMod(pz, BAY_Z);
                    var dRib: f32 = min(bz, BAY_Z - bz);
                    var topRail: bool = (abs(hp.y - 4.94) < 0.045) || (abs(hp.y - 4.10) < 0.082);
                    var picket: bool = (hp.y > 4.10 && hp.y < 4.94) && (abs(fract(pz * 5.2) - 0.5) < 0.10);
                    var post: bool = (hp.y > 4.02 && hp.y < 5.00) && (dRib < 0.072);
                    var spandrelY: f32 = 4.04 - 0.86 * exp(-3.4 * dRib);
                    var bracket: bool = (hp.y < 4.04 && hp.y > spandrelY) && (dRib < 0.68) && (abs(hp.y - spandrelY) < 0.075 || dRib < 0.068);
                    if (topRail || picket || post || bracket) {
                        res.t = rt;
                        res.n = vec3f(-sign(sx), 0.0, 0.0);
                        res.p = hp;
                        res.hit = true;
                    }
                }
            }
        }
    }

    if (abs(ray.y) > 0.01) {
        var rt: f32 = (4.05 - eye.y) / ray.y;
        if (rt > 0.25 && rt < res.t) {
            var hp: vec3f = eye + ray * rt;
            if (hp.z > 0.0 && hp.z < 41.5 && abs(hp.x) >= 3.52 && abs(hp.x) <= 5.05) {
                var pz: f32 = hp.z + zScroll;
                var bz: f32 = wrapMod(pz, BAY_Z);
                var dRib: f32 = min(bz, BAY_Z - bz);
                var beam: bool = (dRib < 0.085) || (abs(abs(hp.x) - 3.58) < 0.08) || (abs(abs(hp.x) - 4.30) < 0.05);
                var grate: bool = (abs(fract(hp.x * 7.5) - 0.5) < 0.19) || (abs(fract(pz * 7.5) - 0.5) < 0.19);
                if (beam || grate) {
                    res.t = rt;
                    res.n = vec3f(0.0, select(1.0, -1.0, ray.y > 0.0), 0.0);
                    res.p = hp;
                    res.hit = true;
                }
            }
        }
    }
    return res;
}

fn tracePlanters(eye: vec3f, ray: vec3f, tMax: f32) -> HitGeom {
    var res: HitGeom;
    res.hit = false;
    res.t = tMax;
    res.n = vec3f(0.0, 1.0, 0.0);
    res.p = vec3f(0.0);

    for (var s: i32 = 0; s < 2; s++) {
        var sx: f32 = select(1.62, -1.62, s == 0);
        if (abs(ray.x) > 0.005) {
            var rt: f32 = (sx - eye.x) / ray.x;
            if (rt > 0.15 && rt < res.t) {
                var hp: vec3f = eye + ray * rt;
                if (hp.z > 0.0 && hp.z < 41.5 && hp.y >= 0.0 && hp.y <= 0.72) {
                    res.t = rt;
                    res.n = vec3f(-sign(sx), 0.0, 0.0);
                    res.p = hp;
                    res.hit = true;
                }
            }
        }
    }
    if (ray.y < -0.005 && eye.y > 0.72) {
        var rt: f32 = (0.72 - eye.y) / ray.y;
        if (rt > 0.15 && rt < res.t) {
            var hp: vec3f = eye + ray * rt;
            if (hp.z > 0.0 && hp.z < 41.5 && abs(hp.x) >= 1.62 && abs(hp.x) <= 5.05) {
                res.t = rt;
                res.n = vec3f(0.0, 1.0, 0.0);
                res.p = hp;
                res.hit = true;
            }
        }
    }
    return res;
}

fn evalPinnateFrond(p: vec2f, len: f32, width: f32, droop: f32, freq: f32) -> vec2f {
    if (p.x < 0.0 || p.x > len) { return vec2f(0.0); }
    var u: f32 = p.x / max(0.05, len);
    var cy: f32 = -droop * u * u * len;
    var dy: f32 = p.y - cy;
    var env: f32 = width * sin(pow(u, 0.65) * 3.14159265);
    if (abs(dy) > env) { return vec2f(0.0); }
    var normY: f32 = abs(dy) / max(0.003, env);
    var leafletWave: f32 = 0.5 + 0.5 * sin((u * freq - normY * 3.2) * 6.2831853);
    var leafletEdge: f32 = smoothstep(0.15, 0.55, normY) * 0.52;
    if (normY > 0.16 && leafletWave < leafletEdge) { return vec2f(0.0); }
    var rib: f32 = exp(-sq(normY * 9.0));
    var shade: f32 = (0.28 + 0.52 * u) * (0.55 + 0.45 * leafletWave) + 0.22 * rib;
    return vec2f(1.0, shade);
}

fn evalBroadLeaf(p: vec2f, len: f32, width: f32, droop: f32) -> vec2f {
    if (p.x < 0.0 || p.x > len) { return vec2f(0.0); }
    var u: f32 = p.x / max(0.05, len);
    var cy: f32 = -droop * u * u * len;
    var dy: f32 = p.y - cy;
    var env: f32 = width * sin(pow(u, 0.72) * 3.14159265);
    if (abs(dy) > env) { return vec2f(0.0); }
    var normY: f32 = abs(dy) / max(0.003, env);
    var rib: f32 = exp(-sq(normY * 10.0));
    var vein: f32 = 0.5 + 0.5 * sin(u * 48.0 - normY * 9.0);
    return vec2f(1.0, (0.30 + 0.48 * (1.0 - normY)) * (0.82 + 0.18 * vein) + 0.26 * rib);
}

fn evalMonsteraAsym(uv: vec2f, rad: f32, seed: f32) -> vec3f {
    var p: vec2f = uv / max(0.05, rad);
    if (abs(p.x) > 1.15 || p.y < -0.95 || p.y > 1.28) { return vec3f(0.0); }
    var sideS: f32 = select(1.0, -1.0, p.x < 0.0);
    var asym: f32 = 1.0 + 0.09 * sideS * sin(seed * 19.0 + p.y * 2.1);
    var tipTaper: f32 = 1.0 - 0.52 * sq(sat((p.y - 0.15) / 1.10));
    var baseNotch: f32 = 0.24 * exp(-sq(p.x * 4.5)) * (1.0 - smoothstep(-0.75, -0.15, p.y));
    var rEll: f32 = length(vec2f(p.x / (0.74 * asym * max(0.26, tipTaper)), (p.y - 0.14) / 1.04));
    var wobble: f32 = 0.045 * sin(p.y * 7.5 + seed * 13.0) + 0.03 * cos(p.x * 9.0 - seed * 7.0);
    var edgeDist: f32 = (1.0 - baseNotch + wobble) - rEll;
    if (edgeDist < 0.0) { return vec3f(0.0); }

    var ax: f32 = abs(p.x);
    var sOff: f32 = select(0.14 + 0.10 * fract(seed * 5.3), 0.0, sideS < 0.0);
    for (var si: i32 = 0; si < 3; si++) {
        var fs: f32 = f32(si);
        var ySplit: f32 = -0.34 + 0.36 * fs + sOff + 0.08 * sin(seed * 23.0 + fs * 4.1 + sideS * 2.7);
        var curveY: f32 = ySplit + 0.32 * sq(ax) + 0.18 * ax;
        var splitStart: f32 = 0.24 + 0.12 * fract(seed * 7.1 + fs * 0.41 + sideS * 0.29);
        var splitW: f32 = (0.042 + 0.030 * fract(seed * 11.3 + fs * 0.63)) * smoothstep(splitStart, splitStart + 0.26, ax);
        if (ax > splitStart && abs(p.y - curveY) < splitW) {
            return vec3f(0.0);
        }
    }

    var midrib: f32 = exp(-sq(ax * 10.5)) * (1.0 - smoothstep(-0.55, 1.12, p.y));
    var latPhase: f32 = (p.y - 0.34 * sq(ax) - 0.18 * ax) * (11.5 + 3.0 * fract(seed * 4.7));
    var latVein: f32 = pow(0.5 + 0.5 * cos(latPhase + 0.4 * sin(ax * 6.0 + seed * 9.0)), 4.0) * smoothstep(0.06, 0.30, ax) * (1.0 - smoothstep(0.25, 0.98, rEll));
    var relief: f32 = 0.22 + 0.28 * (1.0 - rEll) + 0.42 * midrib + 0.34 * latVein;
    var edgeWet: f32 = 1.0 - smoothstep(0.0, 0.16, edgeDist);
    return vec3f(1.0, sat(relief), edgeWet);
}

struct HitLF {
    kind: i32,
    t: f32,
    n: vec3f,
    col: vec3f,
}

fn traceLanternsAndFoliage(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32, t: f32, isRefl: bool) -> HitLF {
    var res: HitLF;
    res.kind = 0;
    res.t = tMax;
    res.n = vec3f(0.0, 0.0, -1.0);
    res.col = vec3f(0.0);

    if (ray.z <= 0.05) { return res; }
    var pzEye: f32 = eye.z + zScroll;
    var startBay: f32 = floor(pzEye / BAY_Z);
    var maxBays: i32 = select(12, 7, isRefl);

    for (var k: i32 = 0; k < 12; k++) {
        if (k >= maxBays) { break; }
        var b: f32 = startBay + f32(k);
        var bMod: f32 = wrapMod(b, 3.0);

        var lz: f32 = (b + 0.5) * BAY_Z - zScroll;
        var lt: f32 = (lz - eye.z) / ray.z;
        if (lt > 0.35 && lt < res.t && lz < 40.5) {
            var lp: vec3f = eye + ray * lt;
            var side: f32 = select(1.0, -1.0, lp.x < 0.0);
            var sx: f32 = side * 2.68;
            var dx: f32 = lp.x - sx;
            var dy: f32 = lp.y - 3.16;

            var armY: f32 = 3.86 - 0.18 * sq(sat((abs(lp.x) - 2.68) / 0.87));
            var onArm: bool = (abs(lp.x) >= 2.66 && abs(lp.x) <= 3.56 && abs(lp.y - armY) < 0.022);
            var onChain: bool = (abs(dx) < 0.015 && lp.y > 3.44 && lp.y < 3.88);
            var onFinial: bool = (abs(dx) < 0.025 && ((dy > 0.24 && dy < 0.34) || (dy < -0.24 && dy > -0.31)));
            if (onArm || onChain || onFinial) {
                res.t = lt;
                res.n = vec3f(0.0, 0.0, -1.0);
                res.col = vec3f(0.020, 0.028, 0.030);
                res.kind = 2;
            }
            var taper: f32 = mix(0.115, 0.215, sat((dy + 0.23) / 0.46));
            if (abs(dy) < 0.245 && abs(dx) < taper) {
                var isCap: bool = (dy > 0.175) || (dy < -0.205) || (abs(abs(dx) - taper) < 0.020) || (abs(abs(dx) - taper * 0.42) < 0.012);
                if (isCap) {
                    res.t = lt;
                    res.n = vec3f(0.0, 0.0, -1.0);
                    res.col = vec3f(0.018, 0.026, 0.026);
                    res.kind = 2;
                } else {
                    var lBoost: f32 = 0.42 + 0.96 * uniforms.lanterns;
                    var flicker: f32 = 0.94 + 0.06 * sin(3.0 * t + bMod * 2.1);
                    var core: f32 = exp(-dot(vec2f(dx * 6.5, (dy + 0.02) * 5.2), vec2f(dx * 6.5, (dy + 0.02) * 5.2)));
                    res.t = lt;
                    res.n = vec3f(0.0, 0.0, -1.0);
                    res.col = mix(vec3f(2.35, 1.28, 0.32), vec3f(4.5, 3.25, 1.55), core) * lBoost * flicker;
                    res.kind = 1;
                }
            }
        }

        if (isRefl) { continue; }

        if (k < 5 && abs(ray.x) > 0.05 && ray.y > -0.46 && ray.y < 0.36) {
            var mSide: f32 = select(1.0, -1.0, ray.x < 0.0);
            for (var mi: i32 = 0; mi < 4; mi++) {
                var fm: f32 = f32(mi);
                var ms1: f32 = hashCell(vec2f(bMod * 5.0 + fm * 3.0, mSide * 17.0 + 11.0));
                var ms2: f32 = hashCell(vec2f(bMod * 7.0 + fm * 11.0, mSide * 29.0 + 3.0));
                var swayM: f32 = 0.042 * sin(t + bMod * 2.1 + fm * 1.6 + mSide * 1.3);

                var mz: f32 = (b + 0.10 + 0.23 * fm + 0.08 * (ms1 - 0.5)) * BAY_Z - zScroll;
                if (mz < eye.z + 0.35 || mz > 20.0) { continue; }
                var leafC: vec3f = vec3f(
                    mSide * (1.84 + 0.78 * ms1 + 0.24 * sin(fm * 2.3 + bMod)) + swayM,
                    0.90 + 0.34 * ms2 + 0.09 * fm,
                    mz
                );

                var baseN: vec3f = normalize(vec3f(
                    -mSide * (0.28 + 0.52 * sin(fm * 2.1 + ms2 * 4.0)),
                    0.46 + 0.40 * ms1,
                    -0.52 - 0.34 * cos(fm * 1.7 + ms1 * 3.5)
                ));
                var right: vec3f = normalize(cross(vec3f(0.0, 1.0, 0.0), baseN));
                var fwd: vec3f = normalize(cross(baseN, right));

                var denom: f32 = dot(ray, baseN);
                if (abs(denom) > 0.24) {
                    var ltM: f32 = dot(leafC - eye, baseN) / denom;
                    if (ltM > 0.38 && ltM < res.t) {
                        var hp: vec3f = eye + ray * ltM;
                        var rel: vec3f = hp - leafC;
                        var rad: f32 = 0.22 + 0.14 * ms2;
                        var lu: f32 = dot(rel, right);
                        var lv: f32 = dot(rel, fwd);
                        var droop: f32 = 0.14 + 0.08 * ms1;
                        var sag: f32 = -droop * sq(max(0.0, lv + 0.20 * rad));
                        ltM += clamp(sag / denom, -0.04, 0.04);
                        if (ltM > 0.38 && ltM < res.t) {
                            hp = eye + ray * ltM;
                            rel = hp - leafC;
                            lu = dot(rel, right);
                            lv = dot(rel, fwd);
                            var mHit: vec3f = evalMonsteraAsym(vec2f(lu, lv), rad, ms1 * 13.0 + fm);
                            if (mHit.x > 0.5) {
                                var curvedN: vec3f = normalize(baseN + fwd * (1.8 * droop * max(0.0, lv + 0.20 * rad)) - right * (0.44 * lu / max(0.1, rad)));
                                if (dot(curvedN, ray) > 0.0) { curvedN = -curvedN; }
                                var mottle: f32 = 0.78 + 0.42 * fbm4(vec2f(lu, lv) * 14.0 + vec2f(ms2 * 11.0));
                                var lLit: vec3f = evalLanternLight(hp, curvedN, zScroll, t) * 0.72;
                                var lBack: vec3f = evalLanternLight(hp, -curvedN, zScroll, t) * 0.62;
                                var skyTop: vec3f = vec3f(0.24, 0.54, 0.78) * (0.42 + 0.58 * sat(curvedN.y));
                                var refl: vec3f = reflect(ray, curvedN);
                                var fres: f32 = pow(1.0 - sat(dot(curvedN, -ray)), 2.8);
                                var broadSpec: f32 = (pow(sat(refl.y), 5.5) * 0.65 + fres * 0.42) * (0.48 + 0.52 * uniforms.rain);
                                var crispSpec: f32 = pow(sat(refl.y), 22.0) * (0.65 + 0.55 * mHit.y) * (0.45 + 0.55 * uniforms.rain);
                                var veinPop: f32 = smoothstep(0.32, 0.88, mHit.y);
                                var leafCol: vec3f = mix(vec3f(0.010, 0.054, 0.022), vec3f(0.088, 0.225, 0.068), veinPop) * mottle;
                                var sss: f32 = (0.35 + 0.65 * (1.0 - veinPop)) * (0.45 + 0.55 * sat(-dot(curvedN, ray)));
                                var transmit: vec3f = vec3f(0.036, 0.195, 0.044) * (lBack + skyTop * 0.55) * sss;
                                var depthAO: f32 = 0.60 + 0.40 * smoothstep(0.72, 1.48, hp.y);
                                res.t = ltM;
                                res.n = curvedN;
                                res.col = (leafCol * (skyTop + lLit + vec3f(0.04, 0.14, 0.05)) + transmit) * depthAO
                                    + vec3f(0.30, 0.58, 0.80) * (broadSpec * 0.36 + crispSpec * 0.42)
                                    + lLit * (broadSpec * 0.28 + crispSpec * 0.32);
                                res.kind = 3;
                            }
                        }
                    }
                }

                var pBase: vec3f = vec3f(leafC.x + mSide * 0.24, 0.70, mz - 0.16);
                var pTip: vec3f = leafC - fwd * (0.22 * (0.30 + 0.12 * ms2));
                var seg: vec3f = pTip - pBase;
                var toBase: vec3f = pBase - eye;
                var perp: vec3f = seg - ray * dot(ray, seg);
                var uP: f32 = sat(-dot(perp, toBase) / max(1e-5, dot(perp, perp)));
                var closest: vec3f = toBase + seg * uP;
                var tStem: f32 = dot(closest, ray);
                if (tStem > 0.38 && tStem < res.t) {
                    var dVec: vec3f = closest - ray * tStem;
                    var stemR: f32 = 0.011 - 0.003 * uP;
                    if (dot(dVec, dVec) < stemR * stemR) {
                        var sp: vec3f = eye + ray * tStem;
                        var sn: vec3f = normalize(dVec);
                        var lLitS: vec3f = evalLanternLight(sp, sn, zScroll, t) * 0.75;
                        var skyS: vec3f = vec3f(0.24, 0.52, 0.72) * (0.45 + 0.55 * sat(sn.y));
                        var rimS: f32 = pow(1.0 - sat(dot(sn, -ray)), 2.5);
                        res.t = tStem;
                        res.n = sn;
                        res.col = vec3f(0.036, 0.145, 0.044) * (skyS + lLitS) * (0.65 + 0.35 * uP) + vec3f(0.24, 0.50, 0.66) * rimS * 0.16;
                        res.kind = 3;
                    }
                }
            }
        }

        var maxSub: i32 = select(1, 3, k < 7);
        for (var sub: i32 = 0; sub < 3; sub++) {
            if (sub >= maxSub) { break; }
            var fz: f32 = (b + 0.14 + 0.33 * f32(sub)) * BAY_Z - zScroll;
            var ft: f32 = (fz - eye.z) / ray.z;
            if (ft <= 0.42 || ft >= res.t || fz > 34.5) { continue; }
            var fp: vec3f = eye + ray * ft;
            if (abs(fp.x) < 1.24 || abs(fp.x) > 5.02 || fp.y < 0.48 || fp.y > 3.75) { continue; }

            var side: f32 = select(1.0, -1.0, fp.x < 0.0);
            var seed: f32 = hashCell(vec2f(bMod + f32(sub) * 5.0, side * 13.0 + 7.0));
            var seed2: f32 = hashCell(vec2f(bMod * 3.0 + 11.0, side * 19.0 + f32(sub) * 7.0));
            var sway: f32 = 0.045 * sin(t + bMod * 2.1 + side * 1.4 + f32(sub)) + 0.018 * cos(2.0 * t - seed * 9.0);

            if (sub == 0 && (i32(bMod) != 1 || side > 0.0)) {
                var fc: vec2f = vec2f(side * (3.55 + 0.16 * (seed - 0.5)), 2.94 + 0.14 * (seed2 - 0.5));
                var q: vec2f = fp.xy - fc;
                if (length(q) < 0.88) {
                    var hitFern: bool = false;
                    var fHi: f32 = 0.4;
                    var isBasket: bool = (abs(q.x) < 0.23 && q.y > -0.22 && q.y < 0.0 && length(vec2f(q.x, q.y * 1.35)) < 0.23);
                    if (isBasket) { hitFern = true; }
                    if (!hitFern) {
                        for (var fi: i32 = 0; fi < 14; fi++) {
                            var ff: f32 = f32(fi);
                            var a: f32 = -0.30 + (ff / 13.0) * 3.74;
                            var rq: vec2f = turn(q - vec2f(sway * sat(-q.y + 0.1), 0.0), -a);
                            var fr: vec2f = evalPinnateFrond(rq, 0.52 + 0.28 * fract(seed * 7.0 + ff * 0.37), 0.092, 0.52, 16.0);
                            if (fr.x > 0.5) { hitFern = true; fHi = fr.y; break; }
                        }
                    }
                    if (hitFern) {
                        var mottle: f32 = 0.68 + 0.52 * noise2(fp.xy * 18.0 + vec2f(seed * 9.0));
                        var fn_v: vec3f = normalize(vec3f(-side * 0.35 + q.x * 0.5, 0.36 + q.y * 0.4, -0.80));
                        var lLit: vec3f = evalLanternLight(fp, fn_v, zScroll, t) * 0.32;
                        var skyTop: vec3f = vec3f(0.14, 0.30, 0.48) * (0.35 + 0.65 * sat(fn_v.y));
                        var baseCol: vec3f = select(mix(vec3f(0.008, 0.036, 0.016), vec3f(0.038, 0.105, 0.036), sat(fHi * 0.85)) * mottle, vec3f(0.022, 0.016, 0.011), isBasket);
                        res.t = ft;
                        res.n = fn_v;
                        res.col = baseCol * (skyTop + lLit) + vec3f(0.12, 0.24, 0.34) * select(0.04 * fHi, 0.0, isBasket);
                        res.kind = 3;
                        continue;
                    }
                }
            }

            var hitLeaf: f32 = 0.0;
            var leafHi: f32 = 0.5;
            var depthAO: f32 = 1.0;
            var leafHue: vec3f = vec3f(0.010, 0.048, 0.022);
            var localQ: vec2f = vec2f(0.0);

            if (sub == 0) {
                var trunkBase: vec2f = vec2f(side * (3.18 + 0.52 * (seed - 0.5)), 0.70);
                var crown: vec2f = trunkBase + vec2f(-side * (0.26 + 0.20 * seed2), 1.02 + 0.56 * seed);
                var q: vec2f = fp.xy - crown;
                q.x -= sway * sat((fp.y - 0.72) * 0.65);

                var trunkX: f32 = mix(trunkBase.x, crown.x, sat((fp.y - 0.70) / max(0.2, crown.y - 0.70)));
                if (fp.y >= 0.68 && fp.y <= crown.y + 0.06 && abs(fp.x - trunkX) < 0.088) {
                    hitLeaf = 1.0;
                    var bark: f32 = fbm4(vec2f((fp.x - trunkX) * 24.0, fp.y * 12.0));
                    leafHue = vec3f(0.036, 0.024, 0.016) * (0.55 + 0.85 * bark);
                    leafHi = 0.30;
                    depthAO = 0.72;
                    localQ = vec2f(fp.x - trunkX, 0.0);
                }

                if (hitLeaf < 0.5 && length(q) < 1.55) {
                    for (var fi: i32 = 0; fi < 14; fi++) {
                        var ff: f32 = f32(fi);
                        var ang: f32 = -0.18 + (ff / 13.0) * 3.50 + 0.16 * (seed - 0.5);
                        var rq: vec2f = turn(q, -ang);
                        var fLen: f32 = (0.85 + 0.48 * fract(seed2 * 5.0 + ff * 0.41)) * (0.82 + 0.26 * sin(max(0.0, ang)));
                        var fr: vec2f = evalPinnateFrond(rq, fLen, 0.115, 0.34, 22.0);
                        if (fr.x > 0.5) {
                            hitLeaf = 1.0;
                            leafHi = fr.y;
                            depthAO = 0.45 + 0.55 * smoothstep(0.12, 0.85, length(q));
                            leafHue = mix(vec3f(0.008, 0.038, 0.018), vec3f(0.042, 0.108, 0.038), sat(leafHi * 0.85));
                            localQ = q * 0.55;
                            break;
                        }
                    }
                }
            }
            if (hitLeaf < 0.5 && fp.y > 0.68 && fp.y < 1.85 && abs(fp.x) > 1.56 && abs(fp.x) < 4.45) {
                for (var bi: i32 = 0; bi < 4; bi++) {
                    var fb: f32 = f32(bi);
                    var spreadX: f32 = 1.90 + 0.54 * fb + 0.24 * (fract(seed * 7.0 + fb * 0.37) - 0.5);
                    var bOrigin: vec2f = vec2f(side * spreadX, 0.76);
                    var bq: vec2f = fp.xy - bOrigin;
                    bq.x -= sway * 0.35;
                    var ang: f32 = select(2.80, 0.34, side < 0.0) - side * (0.38 * fb - 0.16 + 0.20 * (seed2 - 0.5));
                    var rq: vec2f = turn(bq, -ang);
                    var fr: vec2f = evalBroadLeaf(rq, 0.80 + 0.28 * fract(seed2 * 5.1 + fb * 0.33), 0.13, 0.28);
                    if (bi < 3) {
                        fr = evalPinnateFrond(rq, 0.66 + 0.28 * fract(seed * 4.3 + fb * 0.29), 0.13, 0.32, 18.0);
                    }
                    if (fr.x > 0.5) {
                        hitLeaf = 1.0;
                        leafHi = fr.y;
                        depthAO = 0.46 + 0.54 * smoothstep(0.62, 1.38, fp.y);
                        leafHue = mix(vec3f(0.006, 0.036, 0.018), vec3f(0.036, 0.105, 0.040), sat(leafHi * 0.85));
                        localQ = bq * 0.6;
                        break;
                    }
                }
            }

            if (hitLeaf > 0.5) {
                var leafMottle: f32 = 0.74 + 0.52 * fbm4(fp.xy * 12.0 + vec2f(seed * 13.0));
                var dew: f32 = smoothstep(0.76, 0.96, noise2(fp.xy * 36.0 + vec2f(0.0, 0.2 * sin(t))));
                var fn_v: vec3f = normalize(vec3f(-side * 0.32 + localQ.x * 0.55, 0.44 + 0.34 * leafHi, -0.74));
                var lLit: vec3f = evalLanternLight(fp, fn_v, zScroll, t) * 0.68;
                var skyTop: vec3f = vec3f(0.24, 0.52, 0.74) * (0.40 + 0.60 * sat(fn_v.y));
                var refl: vec3f = reflect(ray, fn_v);
                var broadWet: f32 = pow(sat(refl.y), 6.0) * 0.52 * (0.42 + 0.58 * uniforms.rain);
                var wetSheen: f32 = (pow(sat(refl.y), 14.0) * 0.78 + dew * 0.18) * (0.40 + 0.60 * uniforms.rain);
                var warmRim: f32 = sq(sq(1.0 - sat(abs(dot(fn_v, ray))))) * 0.48;
                var lushHue: vec3f = leafHue * mix(1.0, 1.85, smoothstep(0.28, 0.82, leafHi));
                res.t = ft;
                res.n = fn_v;
                res.col = lushHue * leafMottle * depthAO * (skyTop + lLit + vec3f(0.03, 0.12, 0.04)) * 1.28 + vec3f(0.28, 0.56, 0.78) * (broadWet * 0.34 + wetSheen * 0.36) + lLit * (0.26 * wetSheen + warmRim * 0.38);
                res.kind = 3;
            }
        }
    }
    return res;
}

fn traceConservatory(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32, t: f32, isRefl: bool) -> vec4f {
    var bestT: f32 = tMax;
    var hitType: i32 = 0;
    var hitP: vec3f = vec3f(0.0);
    var hitN: vec3f = vec3f(0.0, 1.0, 0.0);
    var hitArc: f32 = 0.0;

    if (ray.z > 0.02) {
        var et: f32 = (41.5 - eye.z) / ray.z;
        if (et > 0.2 && et < bestT) {
            bestT = et;
            hitType = 5;
            hitP = eye + ray * et;
            hitN = vec3f(0.0, 0.0, -1.0);
        }
    }

    if (abs(ray.x) > 0.005) {
        var sx: f32 = select(-5.05, 5.05, ray.x > 0.0);
        var wt: f32 = (sx - eye.x) / ray.x;
        if (wt > 0.1 && wt < bestT) {
            var wp: vec3f = eye + ray * wt;
            if (wp.y >= 0.0 && wp.y <= 4.10 && wp.z > 0.0 && wp.z <= 41.5) {
                bestT = wt;
                hitType = 1;
                hitP = wp;
                hitN = vec3f(-sign(sx), 0.0, 0.0);
                hitArc = wp.y;
            }
        }
    }

    var co: vec2f = vec2f(eye.x, eye.y - 4.10);
    var cd: vec2f = vec2f(ray.x, ray.y);
    var cA: f32 = dot(cd, cd);
    if (cA > 1e-5) {
        var cB: f32 = 2.0 * dot(co, cd);
        var cC: f32 = dot(co, co) - 5.05 * 5.05;
        var disc: f32 = cB * cB - 4.0 * cA * cC;
        if (disc >= 0.0) {
            var ct: f32 = (-cB + sqrt(disc)) / (2.0 * cA);
            if (ct > 0.1 && ct < bestT) {
                var cp: vec3f = eye + ray * ct;
                if (cp.y >= 4.08 && cp.z > 0.0 && cp.z <= 41.5) {
                    bestT = ct;
                    hitType = 1;
                    hitP = cp;
                    hitN = normalize(vec3f(-cp.x, -(cp.y - 4.10), 0.0));
                    var ang: f32 = atan2(cp.y - 4.10, abs(cp.x));
                    hitArc = 4.10 + ang * 5.05;
                }
            }
        }
    }

    var gHit: HitGeom = traceGalleryIron(eye, ray, bestT, zScroll);
    if (gHit.hit) {
        bestT = gHit.t;
        hitType = 2;
        hitP = gHit.p;
        hitN = gHit.n;
    }

    var pHit: HitGeom = tracePlanters(eye, ray, bestT);
    if (pHit.hit) {
        bestT = pHit.t;
        hitType = 3;
        hitP = pHit.p;
        hitN = pHit.n;
    }

    var lfHit: HitLF = traceLanternsAndFoliage(eye, ray, bestT, zScroll, t, isRefl);
    if (lfHit.kind > 0) {
        bestT = lfHit.t;
        hitType = 4;
        hitP = eye + ray * lfHit.t;
        hitN = lfHit.n;
    }

    if (hitType == 4) { return vec4f(lfHit.col, bestT); }
    if (hitType == 5) { return vec4f(shadeEndWall(hitP, ray, t, zScroll), bestT); }
    if (hitType == 3) {
        var pz: f32 = wrapMod(hitP.z + zScroll, PERIOD_Z);
        if (hitN.y > 0.5) {
            var gUV: vec2f = vec2f(hitP.x * 3.8, pz * 3.8);
            var mossN: f32 = fbm4(gUV);
            var cell: vec2f = floor(gUV * 1.8);
            var cf: vec2f = fract(gUV * 1.8) - vec2f(0.5);
            var rCell: f32 = length(cf);
            var angC: f32 = atan2(cf.y, cf.x) + hashCell(cell) * 6.28318;
            var frondStar: f32 = (1.0 - smoothstep(0.08, 0.46, rCell)) * (0.55 + 0.45 * cos(angC * 7.0 + rCell * 12.0));
            var groundCol: vec3f = mix(vec3f(0.012, 0.036, 0.016), vec3f(0.044, 0.135, 0.038), sat(mossN * 0.65 + frondStar * 0.72));
            var groundN: vec3f = normalize(vec3f((mossN - 0.5) * 0.45, 1.0, (frondStar - 0.5) * 0.45));
            var wetG: f32 = pow(sat(reflect(ray, groundN).y), 8.0) * (0.35 + 0.65 * uniforms.rain) * (0.35 + 0.65 * frondStar);
            var gLit: vec3f = vec3f(0.22, 0.46, 0.66) + evalLanternLight(hitP, groundN, zScroll, t) * 0.85;
            return vec4f(groundCol * gLit + vec3f(0.24, 0.50, 0.70) * wetG * 0.24, bestT);
        }
        if (hitP.y > 0.55 || abs(fract(pz / 1.6) - 0.5) < 0.028) {
            var iron: vec3f = vec3f(0.022, 0.032, 0.036) * (0.75 + 0.50 * noise2(vec2f(pz * 18.0, hitP.y * 18.0)));
            return vec4f(iron * (vec3f(0.16, 0.30, 0.44) + evalLanternLight(hitP, hitN, zScroll, t) * 0.85), bestT);
        }
        var bUV: vec2f = vec2f(pz * 4.2, hitP.y * 11.5);
        bUV.x += 0.5 * floor(bUV.y);
        var bf: vec2f = abs(fract(bUV) - vec2f(0.5));
        var mortar: f32 = smoothstep(0.41, 0.48, max(bf.x, bf.y));
        var bId: f32 = hashCell(floor(bUV));
        var brick: vec3f = mix(vec3f(0.14, 0.058, 0.036), vec3f(0.24, 0.110, 0.066), bId) * (0.72 + 0.48 * noise2(bUV * 5.0));
        brick = mix(brick, vec3f(0.052, 0.048, 0.044), mortar * 0.78);
        return vec4f(brick * (vec3f(0.14, 0.26, 0.38) + evalLanternLight(hitP, hitN, zScroll, t) * 0.86), bestT);
    }
    if (hitType == 2) {
        var pz: f32 = wrapMod(hitP.z + zScroll, PERIOD_Z);
        var g: f32 = noise2(vec2f(pz * 12.0, hitP.y * 12.0));
        var iron: vec3f = mix(vec3f(0.010, 0.020, 0.024), vec3f(0.024, 0.038, 0.040), g);
        return vec4f(iron * (vec3f(0.12, 0.24, 0.38) + evalLanternLight(hitP, hitN, zScroll, t) * 0.34), bestT);
    }
    if (hitType == 1) {
        return vec4f(shadeGlassAndMullions(hitP, ray, hitN, hitArc, hitP.z + zScroll, t, zScroll), bestT);
    }
    return vec4f(vec3f(0.10, 0.20, 0.30), bestT);
}

fn shadeFloor(p: vec3f, ray: vec3f, t: f32, zScroll: f32) -> vec3f {
    var pz: f32 = wrapMod(p.z + zScroll, PERIOD_Z);
    var ax: f32 = abs(p.x);
    var isSlate: bool = (ax < 0.86);

    var albedo: vec3f = vec3f(0.0);
    var joint: f32 = 0.0;
    var tileRough: f32 = 0.5;
    if (isSlate) {
        var sUV: vec2f = vec2f(p.x * 1.45, pz * 1.15);
        sUV.x += 0.35 * floor(sUV.y);
        var sf: vec2f = abs(fract(sUV) - vec2f(0.5));
        joint = smoothstep(0.455, 0.495, max(sf.x, sf.y));
        var sId: f32 = hashCell(floor(sUV));
        var micro: f32 = fbm4(vec2f(p.x * 9.0, pz * 9.0));
        albedo = mix(vec3f(0.032, 0.044, 0.058), vec3f(0.072, 0.090, 0.108), sId * 0.65 + micro * 0.35);
        albedo *= (1.0 - 0.60 * joint);
        tileRough = 0.22 + 0.52 * micro;
    } else {
        var rUV: vec2f = vec2f(p.x + pz, p.x - pz) * 3.4;
        var idx: vec2f = floor(rUV);
        var f: vec2f = fract(rUV);
        var diag: bool = (wrapMod(idx.x + idx.y, 2.0) < 0.5);
        var bLoc: vec2f = select(vec2f(fract(f.x * 2.0), f.y), vec2f(f.x, fract(f.y * 2.0)), diag);
        var bf: vec2f = abs(bLoc - vec2f(0.5));
        joint = smoothstep(0.41, 0.485, max(bf.x, bf.y));
        var bId: f32 = hashCell(idx + vec2f(select(17.0, 0.0, diag), floor(select(f.x, f.y, diag) * 2.0) * 5.0));
        var micro: f32 = noise2(vec2f(p.x * 18.0, pz * 18.0));
        albedo = mix(vec3f(0.145, 0.062, 0.036), vec3f(0.265, 0.128, 0.068), bId) * (0.74 + 0.46 * micro);
        albedo = mix(albedo, vec3f(0.038, 0.034, 0.030), joint * 0.82);
        tileRough = 0.32 + 0.46 * micro;
    }

    var puddleField: f32 = fbm4(vec2f(p.x * 1.25, pz * 0.72) + vec2f(3.1, -1.7));
    var puddle: f32 = smoothstep(0.28, 0.64, puddleField + 0.20 * uniforms.rain - 0.14 * joint);
    var ripAdv: vec2f = vec2f(0.28 * cos(t), 0.34 * sin(t));
    var r1: f32 = noise2(vec2f(p.x * 7.5, pz * 9.5) + ripAdv);
    var r2: f32 = noise2(vec2f(p.x * 16.0, pz * 22.0) - ripAdv * 1.4);
    var normScale: f32 = mix(0.068 * tileRough, 0.014, puddle);
    var n: vec3f = normalize(vec3f((r1 - 0.5) * normScale, 1.0, (r2 - 0.5) * normScale));

    var bounce: vec3f = reflect(ray, n);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);
    var reflHit: vec4f = traceConservatory(p + vec3f(0.0, 0.015, 0.0), bounce, 42.0, zScroll, t, true);
    var rFog: f32 = 1.0 - exp(-max(0.0, reflHit.w - 4.0) * (0.016 + 0.022 * uniforms.humidity));
    var reflCol: vec3f = mix(reflHit.rgb, vec3f(0.14, 0.26, 0.38), rFog);

    var lLit: vec3f = evalLanternLight(p, n, zScroll, t);
    var skyAmb: vec3f = vec3f(0.14, 0.28, 0.44);
    var edgeWarm: f32 = smoothstep(0.55, 1.45, ax);
    var diffCol: vec3f = albedo * (skyAmb + lLit * mix(0.28, 0.62, edgeWarm));

    var nDotV: f32 = sat(dot(n, -ray));
    var fres: f32 = mix(0.20, 0.94, pow(1.0 - nDotV, 2.4));
    var reflAmt: f32 = sat(fres * mix(0.36, 0.95, puddle) * (0.76 + 0.24 * uniforms.rain));
    var col: vec3f = mix(diffCol, reflCol, reflAmt);

    var lBoost: f32 = 0.34 + 0.92 * uniforms.lanterns;
    var pzRaw: f32 = p.z + zScroll;
    var bay0: f32 = floor(pzRaw / BAY_Z);
    for (var k: i32 = 0; k <= 3; k++) {
        var lz: f32 = (bay0 + f32(k) + 0.5) * BAY_Z - zScroll;
        for (var s: i32 = 0; s < 2; s++) {
            var sx: f32 = select(2.68, -2.68, s == 0);
            var deltaL: vec3f = vec3f(sx, 3.16, lz) - p;
            var d2: f32 = dot(deltaL, deltaL);
            var toL: vec3f = deltaL / max(0.05, sqrt(d2));
            var spec: f32 = pow(sat(dot(bounce, toL)), mix(42.0, 180.0, puddle));
            var broad: f32 = pow(sat(dot(bounce, toL)), 18.0) * 0.12 * edgeWarm;
            col += vec3f(3.0, 1.50, 0.38) * lBoost * (spec + broad) * (0.45 + 0.55 * puddle) / (1.0 + 0.055 * d2);
        }
    }
    return col;
}

fn applyAtmosphere(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, zScroll: f32) -> vec3f {
    var d: f32 = max(0.0, min(depth, 44.0) - 3.0);
    var tau: f32 = d * (0.009 + 0.022 * uniforms.humidity);
    var mistCool: vec3f = vec3f(0.095, 0.205, 0.315);
    var mistWarm: vec3f = vec3f(0.28, 0.20, 0.12) * (0.45 + 0.65 * uniforms.lanterns);
    var warmMix: f32 = (1.0 - smoothstep(0.0, 0.38, abs(ray.y - 0.04))) * (0.40 + 0.60 * smoothstep(8.0, 34.0, depth));
    var fogCol: vec3f = mix(mistCool, mistWarm, warmMix * 0.50);
    var outCol: vec3f = mix(col, fogCol, 1.0 - exp(-tau));

    if (ray.z > 0.15) {
        var lBoost: f32 = 0.38 + 0.96 * uniforms.lanterns;
        var startBay: f32 = floor((eye.z + zScroll) / BAY_Z);
        for (var k: i32 = 0; k < 9; k++) {
            var b: f32 = startBay + f32(k);
            var lz: f32 = (b + 0.5) * BAY_Z - zScroll;
            if (lz <= eye.z + 0.5 || lz > 40.5) { continue; }
            var bMod: f32 = wrapMod(b, 3.0);
            var flicker: f32 = 0.94 + 0.06 * sin(3.0 * t + bMod * 2.1);
            for (var s: i32 = 0; s < 2; s++) {
                var sx: f32 = select(2.68, -2.68, s == 0);
                var lPos: vec3f = vec3f(sx, 3.16, lz);
                var toL: vec3f = lPos - eye;
                var lDist: f32 = length(toL);
                if (lDist > depth + 0.35) { continue; }
                var lDir: vec3f = toL / max(0.01, lDist);
                var angDist: f32 = length(ray - lDir) * lDist;
                var vis: f32 = smoothstep(lDist - 0.45, lDist + 0.05, depth);
                var halo: f32 = exp(-angDist * 4.2) * 0.55 + exp(-angDist * 1.35) * 0.16;
                var atten: f32 = 1.0 / (1.0 + 0.011 * lDist * lDist);
                outCol += vec3f(1.95, 1.04, 0.30) * lBoost * flicker * halo * atten * vis * (0.45 + 0.72 * uniforms.humidity);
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

    var floorT: f32 = 120.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        var ft: f32 = eye.y / (-ray.y);
        var fp: vec3f = eye + ray * ft;
        if (ft < 42.5 && abs(fp.x) <= 1.65) {
            floorT = ft;
        }
    }

    var archHit: vec4f = traceConservatory(eye, ray, min(floorT + 0.05, 46.0), zScroll, t, false);
    var depth: f32 = archHit.w;
    var col: vec3f = archHit.rgb;
    if (floorT < archHit.w && floorT < 42.5) {
        depth = floorT;
        col = shadeFloor(eye + ray * floorT, ray, t, zScroll);
    }

    col = applyAtmosphere(eye, ray, col, depth, t, zScroll);
    return vec4f(max(col, vec3f(0.0)), depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x, 1.0 - uv.y));
}

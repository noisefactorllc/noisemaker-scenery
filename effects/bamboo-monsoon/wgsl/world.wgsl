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
    mist: f32,
    wind: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const PI: f32 = 3.14159265359;
const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;
const BAY_Z: f32 = 6.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn turn(p: vec2f, a: f32) -> vec2f { return p * cos(a) + vec2f(-p.y, p.x) * sin(a); }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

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
    var a: f32 = hashCell(i);
    var b: f32 = hashCell(i + vec2f(1.0, 0.0));
    var c: f32 = hashCell(i + vec2f(0.0, 1.0));
    var d: f32 = hashCell(i + vec2f(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    var a: f32 = hashCell(vec2f(i.x, y0));
    var b: f32 = hashCell(vec2f(i.x + 1.0, y0));
    var c: f32 = hashCell(vec2f(i.x, y1));
    var d: f32 = hashCell(vec2f(i.x + 1.0, y1));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

fn fbm3Z(p: vec2f, repY: f32) -> f32 {
    var v: f32 = 0.0;
    var a: f32 = 0.52;
    var q: vec2f = p;
    var r: f32 = repY;
    for (var k: i32 = 0; k < 3; k = k + 1) {
        v += a * noise2Z(q, r);
        q = vec2f(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

fn fbm4(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.50;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 4; i = i + 1) {
        v += a * noise2(p);
        p = vec2f(1.62 * p.x - 1.22 * p.y, 1.22 * p.x + 1.62 * p.y) + vec2f(7.13, 4.29);
        a *= 0.50;
    }
    return v;
}

fn flagstoneVoronoiZ(p: vec2f, repY: f32) -> vec3f {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var d1: f32 = 8.0;
    var d2: f32 = 8.0;
    var id: f32 = 0.0;
    for (var dy: i32 = -1; dy <= 1; dy = dy + 1) {
        for (var dx: i32 = -1; dx <= 1; dx = dx + 1) {
            var g: vec2f = vec2f(f32(dx), f32(dy));
            var cell: vec2f = vec2f(i.x + g.x, wrapMod(i.y + g.y, repY));
            var o: vec2f = vec2f(hashCell(cell), hashCell(cell + vec2f(19.0, 47.0)));
            var r: vec2f = g + vec2f(0.14) + 0.72 * o - f;
            var dd: f32 = dot(r, r);
            if (dd < d1) {
                d2 = d1;
                d1 = dd;
                id = hashCell(cell + vec2f(53.0, 11.0));
            } else if (dd < d2) {
                d2 = dd;
            }
        }
    }
    var edge: f32 = sqrt(d2) - sqrt(d1);
    return vec3f(edge, id, sqrt(d1));
}

fn pathCenterX(pzLin: f32) -> f32 {
    var a: f32 = pzLin * (TAU / PERIOD_Z);
    return 0.68 * sin(a) - 0.24 * cos(2.0 * a + 0.4);
}

fn groundHeight(xz: vec2f, zScroll: f32) -> f32 {
    var pzLin: f32 = xz.y + zScroll;
    var lx: f32 = abs(xz.x - pathCenterX(pzLin));
    var ditch: f32 = -0.045 * smoothstep(1.14, 1.30, lx) * (1.0 - smoothstep(1.52, 1.72, lx));
    var bank: f32 = smoothstep(1.58, 3.45, lx) * 1.18 + smoothstep(3.2, 7.6, lx) * 1.15;
    var bump: f32 = (noise2Z(vec2f(xz.x * 1.5, pzLin * 1.5), 36.0) - 0.5) * 0.28 * smoothstep(1.52, 2.35, lx);
    return ditch + bank + bump;
}

fn camera(t: f32) -> vec3f {
    var stepBob: f32 = 0.022 * sin(4.0 * t);
    return vec3f(0.42 * (uniforms.travel - 0.5), 1.34 + 0.34 * (uniforms.altitude - 0.5) + stepBob, 1.8 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f, t: f32) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    var yz: vec2f = turn(vec2f(film.y, 0.96), -(0.032 - 0.03 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.06 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn evalMonsoonSky(ray: vec3f, t: f32) -> vec3f {
    var up: f32 = sat(ray.y * 0.85 + 0.20);
    var mistHorizon: vec3f = vec3f(0.22, 0.34, 0.25);
    var silverZenith: vec3f = vec3f(0.76, 0.88, 0.80);
    var sky: vec3f = mix(mistHorizon, silverZenith, pow(up, 0.65));
    var cleftGlow: f32 = exp(-sq((ray.x + 0.02) * 3.4)) * smoothstep(-0.04, 0.42, ray.y);
    sky += vec3f(0.36, 0.44, 0.38) * cleftGlow;

    if (ray.y > -0.22) {
        var cuv: vec2f = ray.xz / max(0.18, max(ray.y, -0.04) + 0.22);
        var sway: f32 = (0.09 + 0.20 * uniforms.wind) * sin(t + cuv.y * 0.35);
        var sideSign: f32 = select(-1.0, 1.0, ray.x >= 0.0);
        var leafP: vec2f = vec2f(cuv.x * 3.0 + cuv.y * 1.15 * sideSign + sway, cuv.y * 2.1 - cuv.x * 1.75 * sideSign);
        var c1: f32 = noise2(leafP * 0.85) * 0.65 + noise2(leafP * 1.9 + vec2f(3.7, 1.9)) * 0.35;
        var c2: f32 = noise2(leafP * 5.2 + vec2f(c1 * 1.8, -c1 * 1.4));
        var archGap: f32 = smoothstep(0.05, 0.36, abs(ray.x + 0.015) + 0.28 * (c1 - 0.5));
        var fineLeaf: f32 = smoothstep(0.24, 0.70, c2 * 0.65 + c1 * 0.55);
        var sideWall: f32 = smoothstep(0.10, 0.34, abs(ray.x)) * (1.0 - smoothstep(0.02, 0.28, ray.y));
        var leafDensity: f32 = sat(archGap * 0.96 + fineLeaf * 0.58 * smoothstep(0.03, 0.28, abs(ray.x)) + sideWall * 0.92);
        var leafDark: vec3f = vec3f(0.022, 0.072, 0.024);
        var leafLit: vec3f = vec3f(0.20, 0.38, 0.14);
        var leafCanopy: vec3f = mix(leafDark, leafLit, sat(c2 * 0.62 + 0.38 * (1.0 - archGap)));
        var mistyUnder: vec3f = mix(vec3f(0.07, 0.14, 0.08), vec3f(0.18, 0.28, 0.18), c2);
        leafCanopy = mix(leafCanopy, mistyUnder, sideWall * 0.55);
        sky = mix(sky, leafCanopy, leafDensity * 0.96);
    }
    return sky;
}

fn evalToroLights(p: vec3f, n: vec3f, zScroll: f32, t: f32) -> vec3f {
    var lBoost: f32 = 0.35 + 1.05 * uniforms.lanterns;
    var pz: f32 = p.z + zScroll;
    var b0: f32 = floor(pz / BAY_Z);
    var acc: vec3f = vec3f(0.0);
    for (var k: i32 = -1; k <= 1; k = k + 1) {
        var b: f32 = b0 + f32(k);
        var bMod: f32 = wrapMod(b, 4.0);
        for (var s: i32 = 0; s < 2; s = s + 1) {
            var side: f32 = select(1.0, -1.0, s == 0);
            var lz: f32 = (b + select(0.94, 0.58, s == 0)) * BAY_Z - zScroll;
            var lpz: f32 = lz + zScroll;
            var lx: f32 = pathCenterX(lpz) + side * 1.56;
            var ly: f32 = 1.08;
            var toL: vec3f = vec3f(lx, ly, lz) - p;
            var d2: f32 = dot(toL, toL);
            if (d2 > 42.0) { continue; }
            var lDir: vec3f = toL / max(0.05, sqrt(d2));
            var flicker: f32 = 0.92 + 0.08 * sin(3.0 * t + bMod * 2.3 + side * 1.7);
            var diff: f32 = 0.18 + 0.82 * sat(dot(n, lDir));
            var atten: f32 = 1.0 / (0.45 + 0.62 * d2);
            acc += vec3f(2.45, 1.24, 0.34) * lBoost * flicker * diff * atten;
        }
    }
    return acc;
}

fn mapToro(q: vec3f) -> vec2f {
    var rXZ: f32 = length(q.xz);
    var baseB: vec2f = abs(q.xz) - vec2f(0.32 - 0.10 * sat(q.y / 0.28));
    var dBase: f32 = max(max(baseB.x, baseB.y), max(-q.y, q.y - 0.28));
    var dShaft: f32 = max(rXZ - (0.148 - 0.018 * sin(q.y * 8.0)), max(0.22 - q.y, q.y - 0.88));
    var uPlat: f32 = sat((q.y - 0.84) / 0.18);
    var dPlat: f32 = max(rXZ - (0.18 + 0.15 * uPlat), max(0.84 - q.y, q.y - 1.02));
    var bBox: vec2f = abs(q.xz) - vec2f(0.195);
    var dBoxOuter: f32 = max(max(bBox.x, bBox.y), max(1.00 - q.y, q.y - 1.32));
    var inWindow: bool = (q.y > 1.04 && q.y < 1.28) && (min(abs(q.x), abs(q.z)) < 0.11);
    var dFireboxStone: f32 = select(dBoxOuter, max(dBoxOuter, 0.11 - min(abs(q.x), abs(q.z))), inWindow);
    var dFlame: f32 = length((q - vec3f(0.0, 1.15, 0.0)) * vec3f(1.15, 0.85, 1.15)) - 0.115;
    var uRoof: f32 = sat((q.y - 1.30) / 0.34);
    var roofR: f32 = 0.47 * (1.0 - 0.70 * pow(uRoof, 0.68)) + 0.05 * sq(1.0 - uRoof);
    var dRoof: f32 = max(rXZ - roofR, max(1.30 - q.y, q.y - 1.64));
    var dJewel: f32 = length((q - vec3f(0.0, 1.73, 0.0)) * vec3f(1.1, 0.82, 1.1)) - 0.105;

    var dStone: f32 = min(min(dBase, dShaft), min(min(dPlat, dFireboxStone), min(dRoof, dJewel)));
    if (dFlame < dStone) { return vec2f(dFlame, 2.0); }
    return vec2f(dStone, 1.0);
}

struct HitObj {
    hit: bool,
    t: f32,
    n: vec3f,
    col: vec3f,
}

fn traceToros(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32, t: f32) -> HitObj {
    var out: HitObj = HitObj(false, tMax, vec3f(0.0, 1.0, 0.0), vec3f(0.0));
    if (ray.z < 0.05) { return out; }

    var pzStart: f32 = eye.z + zScroll;
    var b0: f32 = floor(pzStart / BAY_Z);
    var bestQ: vec3f = vec3f(0.0);
    var bestP: vec3f = vec3f(0.0);
    var bestBMod: f32 = 0.0;
    var bestSide: f32 = 1.0;
    var bestIsFlame: bool = false;

    for (var k: i32 = 0; k < 4; k = k + 1) {
        var b: f32 = b0 + f32(k);
        var bMod: f32 = wrapMod(b, 4.0);
        for (var s: i32 = 0; s < 2; s = s + 1) {
            var side: f32 = select(1.0, -1.0, s == 0);
            var lz: f32 = (b + select(0.94, 0.58, s == 0)) * BAY_Z - zScroll;
            if (lz < eye.z + 0.35 || lz > eye.z + 22.5) { continue; }
            var lpz: f32 = lz + zScroll;
            var lx: f32 = pathCenterX(lpz) + side * 1.56;
            var ly: f32 = -0.08;
            var cPos: vec3f = vec3f(lx, ly + 0.92, lz);

            var oc: vec3f = eye - cPos;
            var bDot: f32 = dot(oc, ray);
            var cDot: f32 = dot(oc, oc) - 1.15;
            var disc: f32 = bDot * bDot - cDot;
            if (disc < 0.0) { continue; }
            var sqD: f32 = sqrt(disc);
            var tNear: f32 = max(0.18, -bDot - sqD);
            var tFar: f32 = min(out.t, -bDot + sqD);
            if (tNear >= tFar) { continue; }

            var tm: f32 = tNear;
            for (var step: i32 = 0; step < 11; step = step + 1) {
                if (tm > tFar) { break; }
                var p: vec3f = eye + ray * tm;
                var q: vec3f = p - vec3f(lx, ly, lz);
                var res: vec2f = mapToro(q);
                if (res.x < 0.008) {
                    out.t = tm;
                    out.hit = true;
                    bestIsFlame = (res.y > 1.5);
                    bestQ = q;
                    bestP = p;
                    bestBMod = bMod;
                    bestSide = side;
                    break;
                }
                tm += max(0.020, res.x * 0.88);
            }
        }
    }
    if (out.hit) {
        if (bestIsFlame) {
            var lBoost: f32 = 0.35 + 1.05 * uniforms.lanterns;
            var flick: f32 = 0.92 + 0.08 * sin(3.0 * t + bestBMod * 2.3 + bestSide * 1.7);
            out.n = normalize(bestQ - vec3f(0.0, 1.15, 0.0));
            out.col = vec3f(4.3, 2.45, 0.72) * lBoost * flick;
        } else {
            var e: f32 = 0.006;
            var k1: vec3f = vec3f(1.0, -1.0, -1.0);
            var k2: vec3f = vec3f(-1.0, -1.0, 1.0);
            var k3: vec3f = vec3f(-1.0, 1.0, -1.0);
            var k4: vec3f = vec3f(1.0, 1.0, 1.0);
            var n: vec3f = normalize(
                k1 * mapToro(bestQ + k1 * e).x + k2 * mapToro(bestQ + k2 * e).x +
                k3 * mapToro(bestQ + k3 * e).x + k4 * mapToro(bestQ + k4 * e).x
            );
            var gran: f32 = fbm4(vec2f(atan2(bestQ.z, bestQ.x) * 4.5, bestQ.y * 9.5) + vec2f(bestBMod * 5.0));
            var pit: f32 = noise2(vec2f(atan2(bestQ.z, bestQ.x) * 18.0, bestQ.y * 28.0));
            var moss: f32 = smoothstep(0.24, 0.72, n.y) * smoothstep(0.22, 0.62, gran) * smoothstep(0.08, 1.35, bestQ.y);
            var stoneCol: vec3f = mix(vec3f(0.056, 0.062, 0.056), vec3f(0.155, 0.165, 0.148), gran) * (0.76 + 0.44 * pit);
            stoneCol = mix(stoneCol, vec3f(0.036, 0.125, 0.024), moss * 0.94);
            var inBox: f32 = 1.0 - smoothstep(0.14, 0.32, length(bestQ - vec3f(0.0, 1.15, 0.0)));
            var lLit: vec3f = evalToroLights(bestP, n, zScroll, t) * 0.62 + vec3f(2.4, 1.25, 0.35) * inBox * (0.35 + 1.05 * uniforms.lanterns);
            var skyAmb: vec3f = vec3f(0.32, 0.44, 0.35) * (0.42 + 0.58 * sat(n.y * 0.5 + 0.5));
            var refl: vec3f = reflect(ray, n);
            var wetSpec: f32 = pow(sat(refl.y), 14.0) * (0.12 + 0.22 * uniforms.rain);
            out.n = n;
            out.col = stoneCol * (skyAmb + lLit) + vec3f(0.45, 0.56, 0.50) * wetSpec;
        }
    }
    return out;
}

fn traceBambooForest(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32, t: f32, isRefl: bool) -> HitObj {
    var out: HitObj = HitObj(false, tMax, vec3f(0.0, 0.0, -1.0), vec3f(0.0));
    if (ray.z < 0.04) { return out; }

    var pzStart: f32 = eye.z + zScroll;
    var rowStep: f32 = 2.0;
    var r0: f32 = floor(pzStart / rowStep);
    var maxRows: i32 = select(10, 4, isRefl);
    var wAmp: f32 = 0.04 + 0.14 * uniforms.wind;
    var bestHp: vec3f = vec3f(0.0);
    var bestBaseP: vec3f = vec3f(0.0);
    var bestAxis: vec3f = vec3f(0.0, 1.0, 0.0);
    var bestH1: f32 = 0.0;
    var bestH3: f32 = 0.0;
    var bestFc: f32 = 0.0;

    for (var rk: i32 = 0; rk < 10; rk = rk + 1) {
        if (rk >= maxRows) { break; }
        var rIdx: f32 = r0 + f32(rk);
        var rowZ: f32 = (rIdx + 0.5) * rowStep - zScroll;
        if (rowZ < eye.z - 0.8 || rowZ > eye.z + 20.8) { continue; }
        var rMod: f32 = wrapMod(rIdx, 12.0);
        var rpz: f32 = rowZ + zScroll;
        var cx: f32 = pathCenterX(rpz);

        var approxT: f32 = (rowZ - eye.z) / ray.z;
        if (approxT >= out.t) { break; }
        var approxP: vec3f = eye + ray * approxT;
        if (abs(approxP.x - cx) + abs(ray.x) * 0.72 < 1.56) { continue; }
        var side: f32 = select(1.0, -1.0, approxP.x - cx < 0.0);

        var maxCulms: i32 = select(3, 2, isRefl);
        for (var ci: i32 = 0; ci < 3; ci = ci + 1) {
            if (ci >= maxCulms) { break; }
            var fc: f32 = f32(ci);
            var h1: f32 = hashCell(vec2f(rMod * 7.0 + fc * 3.0, side * 19.0 + 11.0));
            var h2: f32 = hashCell(vec2f(rMod * 11.0 + fc * 5.0, side * 29.0 + 3.0));
            var h3: f32 = hashCell(vec2f(rMod * 13.0 + fc * 9.0, side * 37.0 + 7.0));

            var bx: f32 = cx + side * (2.15 + fc * 1.02 + 0.62 * (h1 - 0.5));
            var bz: f32 = rowZ + (h2 - 0.5) * 1.05;
            if (bz < eye.z - 0.25) { continue; }

            var leanX: f32 = (h3 - 0.5) * 0.080 - side * (0.022 + 0.024 * h1) + wAmp * 0.16 * sin(t + rMod * 1.15 + fc * 1.7);
            var leanZ: f32 = (h1 - 0.5) * 0.050;
            var axis: vec3f = normalize(vec3f(leanX, 1.0, leanZ));
            var baseP: vec3f = vec3f(bx, 0.0, bz);
            var rad: f32 = 0.052 + 0.038 * h2;

            var oc: vec3f = eye - baseP;
            var dPerp: vec3f = ray - axis * dot(ray, axis);
            var oPerp: vec3f = oc - axis * dot(oc, axis);
            var qa: f32 = dot(dPerp, dPerp);
            if (qa < 1e-6) { continue; }
            var qb: f32 = dot(oPerp, dPerp);
            var qc: f32 = dot(oPerp, oPerp) - rad * rad;
            var disc: f32 = qb * qb - qa * qc;
            if (disc < 0.0) { continue; }
            var ht: f32 = (-qb - sqrt(disc)) / qa;
            if (ht <= 0.18 || ht >= out.t) { continue; }

            var hp: vec3f = eye + ray * ht;
            if (hp.y < -0.1 || hp.y > 11.5) { continue; }

            out.t = ht;
            bestHp = hp;
            bestBaseP = baseP;
            bestAxis = axis;
            bestH1 = h1;
            bestH3 = h3;
            bestFc = fc;
            out.hit = true;
        }
    }
    if (out.hit) {
        var rel: vec3f = bestHp - bestBaseP;
        var hAlong: f32 = dot(rel, bestAxis);
        var n: vec3f = normalize(rel - bestAxis * hAlong);

        var nodeSpacing: f32 = 0.42 + 0.12 * bestH3;
        var nodePos: f32 = fract(hAlong / nodeSpacing + bestH1);
        var dNode: f32 = min(nodePos, 1.0 - nodePos);
        var ringRidge: f32 = exp(-sq(dNode * 28.0));
        var ringWhite: f32 = exp(-sq((dNode - 0.045) * 32.0));
        var ang: f32 = atan2(n.z, n.x);
        var fibers: f32 = noise2(vec2f(ang * 9.0 + bestH1 * 13.0, hAlong * 1.8));
        var wetMoss: f32 = (1.0 - smoothstep(0.2, 1.9, bestHp.y)) * smoothstep(0.40, 0.78, noise2(vec2f(ang * 4.0, hAlong * 3.5)));

        var culmDark: vec3f = vec3f(0.036, 0.090, 0.026);
        var culmMid: vec3f = vec3f(0.112, 0.215, 0.062);
        var culmCol: vec3f = mix(culmDark, culmMid, sat(0.24 + 0.56 * bestH3 + 0.28 * (fibers - 0.5) + 0.22 * nodePos));
        culmCol = mix(culmCol, vec3f(0.022, 0.044, 0.016), ringRidge * 0.74);
        culmCol = mix(culmCol, vec3f(0.28, 0.36, 0.22), ringWhite * 0.55);
        culmCol = mix(culmCol, vec3f(0.044, 0.135, 0.028), wetMoss * 0.72);

        var skyAmb: vec3f = vec3f(0.36, 0.50, 0.39) * (0.40 + 0.60 * sat(n.y * 0.5 + 0.5)) * (0.48 + 0.52 * smoothstep(0.0, 4.2, bestHp.y));
        var lLit: vec3f = evalToroLights(bestHp, n, zScroll, t) * 0.82;
        var refl: vec3f = reflect(ray, n);
        var spec: f32 = pow(sat(refl.y * 0.8 + 0.2), 14.0) * (0.16 + 0.30 * uniforms.rain) * (0.45 + 0.55 * smoothstep(0.0, 2.5, bestHp.y));
        var groveAO: f32 = 0.34 + 0.66 * exp(-bestFc * 0.42);

        out.n = n;
        out.col = culmCol * groveAO * (skyAmb + lLit) + vec3f(0.56, 0.72, 0.60) * spec * groveAO;
    }
    return out;
}

fn traceGround(eye: vec3f, ray: vec3f, maxDist: f32, zScroll: f32) -> f32 {
    if (ray.y > 0.16) { return maxDist; }
    var t: f32 = 0.25;
    var lastT: f32 = t;
    for (var i: i32 = 0; i < 20; i = i + 1) {
        if (t > maxDist) { break; }
        var p: vec3f = eye + ray * t;
        var h: f32 = groundHeight(p.xz, zScroll);
        if (p.y <= h) {
            var lo: f32 = lastT;
            var hi: f32 = t;
            var mid: f32 = 0.5 * (lo + hi);
            var mp: vec3f = eye + ray * mid;
            if (mp.y <= groundHeight(mp.xz, zScroll)) { hi = mid; }
            return hi;
        }
        lastT = t;
        t += max(0.09, (p.y - h) * 0.78 + 0.040 * t);
    }
    return maxDist;
}

fn shadeGround(p: vec3f, ray: vec3f, zScroll: f32, t: f32) -> vec3f {
    var pzLin: f32 = p.z + zScroll;
    var cx: f32 = pathCenterX(pzLin);
    var lx: f32 = abs(p.x - cx);
    var e: f32 = 0.04;
    var hL: f32 = groundHeight(p.xz - vec2f(e, 0.0), zScroll);
    var hR: f32 = groundHeight(p.xz + vec2f(e, 0.0), zScroll);
    var hD: f32 = groundHeight(p.xz - vec2f(0.0, e), zScroll);
    var hU: f32 = groundHeight(p.xz + vec2f(0.0, e), zScroll);
    var n: vec3f = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    var onPath: f32 = 1.0 - smoothstep(1.00, 1.18, lx);
    var mossCurb: f32 = smoothstep(0.92, 1.06, lx) * (1.0 - smoothstep(1.10, 1.22, lx));
    var inDitch: f32 = smoothstep(1.10, 1.26, lx) * (1.0 - smoothstep(1.54, 1.74, lx));

    var vor: vec3f = vec3f(0.5, 0.5, 0.5);
    if (lx < 1.32) {
        vor = flagstoneVoronoiZ(vec2f((p.x - cx) * 1.5, pzLin * 1.5), 36.0);
    }
    var joint: f32 = 1.0 - smoothstep(0.022, 0.078, vor.x);
    var stoneTex: f32 = fbm3Z(vec2f(p.x * 4.0 + vor.y * 5.0, pzLin * 4.0), 96.0);
    var mossBank: f32 = fbm3Z(vec2f(p.x * 2.0, pzLin * 2.0), 48.0);
    var fernPatch: f32 = noise2Z(vec2f(p.x * 10.0, pzLin * 10.0), 240.0);
    var fernBlade: f32 = sin((p.x - cx) * 18.0 + sin(pzLin * (11.0 * TAU / PERIOD_Z)) * 2.5) * 0.5 + 0.5;
    var fernMask: f32 = smoothstep(1.56, 2.25, lx) * smoothstep(0.36, 0.78, mossBank) * smoothstep(0.32, 0.80, fernPatch * 0.65 + fernBlade * 0.45);

    var slateCol: vec3f = mix(vec3f(0.044, 0.052, 0.058), vec3f(0.118, 0.132, 0.140), sat(0.22 + 0.48 * vor.y + 0.34 * (stoneTex - 0.5)));
    slateCol = mix(slateCol, vec3f(0.022, 0.078, 0.018), sat(joint * 0.82 + mossCurb * 0.90));

    var bankCol: vec3f = mix(vec3f(0.032, 0.052, 0.020), vec3f(0.084, 0.175, 0.038), sat(mossBank * 0.78 + fernPatch * 0.28));
    bankCol = mix(bankCol, vec3f(0.135, 0.285, 0.058), fernMask * 0.88);
    var bankStone: f32 = smoothstep(0.68, 0.86, noise2Z(vec2f(p.x * 3.5, pzLin * 3.5), 84.0)) * smoothstep(1.52, 2.15, lx);
    bankCol = mix(bankCol, vec3f(0.068, 0.074, 0.064), bankStone * 0.52 * (1.0 - fernMask));
    var leafLitter: f32 = smoothstep(0.66, 0.88, noise2Z(vec2f(p.x * 12.0, pzLin * 12.0), 288.0));
    bankCol = mix(bankCol, vec3f(0.13, 0.088, 0.036), leafLitter * 0.45 * (1.0 - fernMask) * smoothstep(1.62, 2.35, lx));

    var baseCol: vec3f = mix(bankCol, slateCol, onPath);
    baseCol = mix(baseCol, vec3f(0.006, 0.011, 0.008), inDitch * 0.94);

    var puddle: f32 = sat(inDitch * 0.68 + onPath * (1.0 - mossCurb) * (0.45 + 0.45 * uniforms.rain) * smoothstep(0.20, 0.72, stoneTex));
    var rCoord: vec2f = vec2f(p.x * 3.0, pzLin * 3.0);
    var rCell: vec2f = vec2f(floor(rCoord.x), wrapMod(floor(rCoord.y), 72.0));
    var rId: f32 = hashCell(rCell);
    var rOff: vec2f = fract(rCoord) - vec2f(0.5);
    var rDist: f32 = length(rOff);
    var rPhase: f32 = fract(uniforms.time * 2.0 + rId);
    var dropRing: f32 = sin((rDist - rPhase * 0.45) * 42.0) * exp(-abs(rDist - rPhase * 0.45) * 18.0) * (1.0 - rPhase) * uniforms.rain * puddle;

    var surfN: vec3f = mix(n, vec3f(0.0, 1.0, 0.0), sat(inDitch * 0.94 + onPath * 0.45));
    var wetN: vec3f = normalize(surfN + vec3f(
        (stoneTex - 0.5) * mix(0.12, 0.22, inDitch) * (1.0 - puddle * 0.55) + dropRing * 0.12,
        0.0,
        (mossBank - 0.5) * mix(0.12, 0.22, inDitch) * (1.0 - puddle * 0.55) + dropRing * 0.12
    ));
    var skyAmb: vec3f = vec3f(0.34, 0.46, 0.38) * (0.45 + 0.55 * sat(wetN.y));
    var lLit: vec3f = evalToroLights(p, wetN, zScroll, t) * mix(0.82, 0.34, inDitch);
    var col: vec3f = baseCol * (skyAmb + lLit);

    if (puddle > 0.05) {
        var bounce: vec3f = reflect(ray, wetN);
        bounce.y = max(0.02, bounce.y);
        bounce = normalize(bounce);
        var rT: f32 = 16.0;
        var rCol: vec3f = evalMonsoonSky(bounce, t) * mix(0.76, 0.22, inDitch);
        if (p.z < 9.0) {
            var bh: HitObj = traceBambooForest(p + vec3f(0.0, 0.02, 0.0), bounce, rT, zScroll, t, true);
            if (bh.hit) {
                rT = bh.t;
                rCol = bh.col;
            }
        }
        var lSpec: f32 = 0.0;
        var b0: f32 = floor(pzLin / BAY_Z);
        for (var k: i32 = 0; k <= 2; k = k + 1) {
            var b: f32 = b0 + f32(k);
            for (var s: i32 = 0; s < 2; s = s + 1) {
                var side: f32 = select(1.0, -1.0, s == 0);
                var lz: f32 = (b + select(0.94, 0.58, s == 0)) * BAY_Z - zScroll;
                var lxL: f32 = pathCenterX(lz + zScroll) + side * 1.56;
                var toL: vec3f = normalize(vec3f(lxL, 1.15, lz) - p);
                lSpec += pow(sat(dot(bounce, toL)), 48.0) * (0.40 + 0.85 * uniforms.lanterns) / (1.0 + 0.06 * sq(lz - p.z));
            }
        }
        rCol += vec3f(2.45, 1.30, 0.36) * lSpec * mix(1.08, 0.42, inDitch);
        var fres: f32 = mix(0.12, mix(0.76, 0.42, inDitch), pow(1.0 - sat(dot(wetN, -ray)), 3.0)) * puddle;
        col = mix(col, rCol, fres);
    }
    return col;
}

fn applyBambooCanopyAndMist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, zScroll: f32, t: f32) -> vec3f {
    var wAmp: f32 = 0.06 + 0.18 * uniforms.wind;

    var fogCol: vec3f = mix(vec3f(0.15, 0.25, 0.18), vec3f(0.48, 0.64, 0.54), sat(ray.y * 0.65 + 0.35));
    var outCol: vec3f = col;
    if (depth < 35.0) {
        var d: f32 = max(0.0, min(depth, 24.0) - 2.6);
        var tau: f32 = d * (0.032 + 0.044 * uniforms.mist);
        var farHorizon: f32 = smoothstep(14.5, 20.5, depth);
        var skyDissolve: vec3f = mix(fogCol, evalMonsoonSky(ray, t), smoothstep(-0.02, 0.26, ray.y) * 0.65);
        outCol = mix(col, skyDissolve, sat(max(1.0 - exp(-tau), farHorizon)));
    } else {
        var lowVeil: f32 = (1.0 - smoothstep(-0.04, 0.28, ray.y)) * (0.35 + 0.45 * uniforms.mist);
        outCol = mix(col, fogCol, sat(lowVeil));
    }

    if (ray.z > 0.14 && ray.y > -0.08) {
        var layerStep: f32 = 8.0;
        var pz0: f32 = eye.z + zScroll;
        var k0: f32 = floor(pz0 / layerStep);
        for (var k: i32 = 2; k >= 0; k = k - 1) {
            var bIdx: f32 = k0 + f32(k);
            var lz: f32 = (bIdx + 0.45) * layerStep - zScroll;
            var lt: f32 = (lz - eye.z) / ray.z;
            if (lt <= 0.7 || lt >= depth || lt > 20.5) { continue; }
            var nearFade: f32 = smoothstep(0.9, 3.2, lt);
            var farFade: f32 = 1.0 - smoothstep(13.5, 19.5, lt);
            var rangeFade: f32 = nearFade * farFade;
            if (rangeFade <= 0.002) { continue; }

            var lp: vec3f = eye + ray * lt;
            var lpz: f32 = lz + zScroll;
            var cx: f32 = pathCenterX(lpz);
            var dx: f32 = lp.x - cx;
            var bMod: f32 = wrapMod(bIdx, 3.0);
            var sideSign: f32 = select(-1.0, 1.0, dx >= 0.0);

            var archFloor: f32 = 2.85 - 0.78 * abs(dx) + 0.36 * sin(bMod * 2.1 + sideSign * 1.2);
            if (lp.y < archFloor - 0.5) { continue; }

            var sway: f32 = wAmp * sin(t + bMod * 2.094 + lp.y * 0.45);
            var sp: vec2f = vec2f(dx + sway, lp.y);
            var warpX: f32 = (noise2(sp * 0.72 + vec2f(bMod * 5.3, 1.7)) - 0.5) * 0.95;
            var warpY: f32 = (noise2(sp * 0.72 + vec2f(9.1, bMod * 3.7)) - 0.5) * 0.75;
            var wsp: vec2f = sp + vec2f(warpX, warpY);

            var g: vec2f = wsp * vec2f(1.85, 2.25);
            var ci: vec2f = floor(g);
            var cf: vec2f = fract(g) - vec2f(0.5);
            var hA: f32 = hashCell(ci + vec2f(bMod * 17.0, sideSign * 9.0));
            var hB: f32 = hashCell(ci + vec2f(bMod * 31.0 + 7.0, sideSign * 13.0));
            var hC: f32 = hashCell(ci + vec2f(bMod * 43.0 + 3.0, sideSign * 21.0));

            var jitter: vec2f = (vec2f(hA, hB) - vec2f(0.5)) * 0.36;
            var lc: vec2f = cf - jitter;
            var leafAng: f32 = sideSign * (0.45 + 0.75 * hC) + (hA - 0.5) * 0.65;
            var lr: vec2f = turn(lc, leafAng);
            var curveY: f32 = lr.y + 0.42 * lr.x * lr.x;
            var bLen: f32 = 0.24 + 0.16 * hB;
            var uB: f32 = sat(abs(lr.x) / bLen);
            var halfW: f32 = 0.062 * (1.0 - uB * uB) * smoothstep(0.0, 0.28, 1.0 - uB) * step(abs(lr.x), bLen);
            var leaf1: f32 = (1.0 - smoothstep(halfW * 0.45, max(0.008, halfW), abs(curveY))) * step(0.008, halfW) * step(0.22, hC);

            var leaf2: f32 = 0.0;
            if (lt < 11.5) {
                var g2: vec2f = (wsp + vec2f(0.37, 0.29)) * vec2f(2.15, 2.55);
                var ci2: vec2f = floor(g2);
                var cf2: vec2f = fract(g2) - vec2f(0.5);
                var hA2: f32 = hashCell(ci2 + vec2f(bMod * 23.0 + 5.0, sideSign * 17.0));
                var hB2: f32 = hashCell(ci2 + vec2f(bMod * 37.0 + 11.0, sideSign * 29.0));
                var lr2: vec2f = turn(cf2 - (vec2f(hA2, hB2) - vec2f(0.5)) * 0.34, sideSign * (0.30 + 0.85 * hA2) + (hB2 - 0.5) * 0.70);
                var bLen2: f32 = 0.22 + 0.15 * hA2;
                var uB2: f32 = sat(abs(lr2.x) / bLen2);
                var halfW2: f32 = 0.056 * (1.0 - uB2 * uB2) * smoothstep(0.0, 0.28, 1.0 - uB2) * step(abs(lr2.x), bLen2);
                leaf2 = (1.0 - smoothstep(halfW2 * 0.45, max(0.008, halfW2), abs(lr2.y + 0.38 * lr2.x * lr2.x))) * step(0.008, halfW2) * step(0.28, hB2) * (1.0 - smoothstep(8.5, 11.5, lt));
            }

            var macroCluster: f32 = noise2(sp * 0.80 + vec2f(bMod * 5.3, sideSign * 2.7));
            var cleftClear: f32 = smoothstep(0.32, 1.45, abs(dx) + max(0.0, lp.y - 4.4) * 0.65);
            var edge: f32 = smoothstep(archFloor - 0.35, archFloor + 1.05, lp.y + (macroCluster - 0.5) * 1.45) * cleftClear;
            var leafMask: f32 = max(leaf1, leaf2 * 0.82);
            var alpha: f32 = sat(edge * leafMask * 0.90 * rangeFade);
            if (alpha > 0.005) {
                var dMist: f32 = 1.0 - exp(-max(0.0, lt - 3.5) * (0.028 + 0.036 * uniforms.mist));
                var mistCol: vec3f = mix(vec3f(0.15, 0.25, 0.18), vec3f(0.46, 0.62, 0.52), sat(ray.y * 0.65 + 0.35));
                var veinLit: f32 = sat(0.35 * hA + 0.35 * smoothstep(2.0, 6.0, lp.y) + 0.30 * (1.0 - uB));
                var leafCol: vec3f = mix(vec3f(0.018, 0.088, 0.020), vec3f(0.20, 0.42, 0.10), veinLit);
                if (leaf1 < 0.35) { leafCol *= 0.68; }
                leafCol = mix(leafCol, mistCol, dMist * 0.72);
                outCol = mix(outCol, leafCol, alpha);
            }
        }
    }

    if (ray.z > 0.12) {
        var lBoost: f32 = 0.35 + 1.05 * uniforms.lanterns;
        var b0: f32 = floor((eye.z + zScroll) / BAY_Z);
        for (var k: i32 = 0; k < 4; k = k + 1) {
            var b: f32 = b0 + f32(k);
            var bMod: f32 = wrapMod(b, 4.0);
            for (var s: i32 = 0; s < 2; s = s + 1) {
                var side: f32 = select(1.0, -1.0, s == 0);
                var lz: f32 = (b + select(0.94, 0.58, s == 0)) * BAY_Z - zScroll;
                var dz: f32 = lz - eye.z;
                if (dz <= 0.6 || dz > 22.5) { continue; }
                var lx: f32 = pathCenterX(lz + zScroll) + side * 1.56;
                var ly: f32 = 1.08;
                var toL: vec3f = vec3f(lx, ly, lz) - eye;
                var lDist: f32 = length(toL);
                if (lDist > depth + 0.45) { continue; }
                var lDir: vec3f = toL / max(0.01, lDist);
                var angDist: f32 = length(ray - lDir) * lDist;
                var vis: f32 = smoothstep(lDist - 0.65, lDist + 0.10, depth);
                var rangeFade: f32 = smoothstep(0.8, 2.2, dz) * (1.0 - smoothstep(15.5, 21.5, dz));
                var flick: f32 = 0.92 + 0.08 * sin(3.0 * t + bMod * 2.3 + side * 1.7);
                var halo: f32 = exp(-angDist * 5.8) * 0.52 + exp(-angDist * 1.6) * 0.14;
                outCol += vec3f(2.85, 1.55, 0.46) * lBoost * flick * halo * vis * rangeFade * (0.45 + 0.65 * uniforms.mist) / (1.0 + 0.015 * lDist * lDist);
            }
        }
    }
    return outCol;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = TAU * fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.time) * PERIOD_Z;
    var eye: vec3f = camera(t);
    var ray: vec3f = viewRay(uv, t);

    var bestT: f32 = 36.0;
    var hitKind: i32 = 0;
    var col: vec3f = vec3f(0.0);

    var gT: f32 = traceGround(eye, ray, bestT, zScroll);
    if (gT < bestT) {
        bestT = gT;
        hitKind = 1;
    }

    var th: HitObj = traceToros(eye, ray, bestT, zScroll, t);
    if (th.hit) {
        bestT = th.t;
        col = th.col;
        hitKind = 3;
    }

    var bh: HitObj = traceBambooForest(eye, ray, bestT, zScroll, t, false);
    if (bh.hit) {
        bestT = bh.t;
        col = bh.col;
        hitKind = 2;
    }

    if (hitKind == 1) {
        col = shadeGround(eye + ray * bestT, ray, zScroll, t);
    } else if (hitKind == 0) {
        col = evalMonsoonSky(ray, t);
    }

    col = applyBambooCanopyAndMist(eye, ray, col, bestT, zScroll, t);
    return vec4f(max(col, vec3f(0.0)), bestT);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x, 1.0 - uv.y));
}

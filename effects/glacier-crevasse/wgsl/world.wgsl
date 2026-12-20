// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    subsurface: f32,
    glaze: f32,
    spindrift: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const PI: f32 = 3.14159265359;
const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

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

fn fbm4(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.50;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 4; i++) {
        v += a * noise2(p);
        p = vec2f(1.62 * p.x - 1.22 * p.y, 1.22 * p.x + 1.62 * p.y) + vec2f(7.13, 4.29);
        a *= 0.50;
    }
    return v;
}

fn scallopField(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var minD: f32 = 4.0;
    for (var dy: i32 = -1; dy <= 1; dy++) {
        for (var dx: i32 = -1; dx <= 1; dx++) {
            var g: vec2f = vec2f(f32(dx), f32(dy));
            var o: vec2f = vec2f(hashCell(i + g), hashCell(i + g + vec2f(17.0, 41.0)));
            var r: vec2f = g + 0.18 + 0.64 * o - f;
            minD = min(minD, dot(r, r));
        }
    }
    return sqrt(minD);
}

fn caveCenterX(pz: f32) -> f32 {
    var a: f32 = pz * (TAU / PERIOD_Z);
    return 0.58 * sin(a) + 0.24 * cos(2.0 * a + 0.5);
}

fn camera(t: f32) -> vec3f {
    var bob: f32 = 0.03 * sin(2.0 * t + 0.3);
    return vec3f(0.55 * (uniforms.travel - 0.5), 1.25 + 0.38 * (uniforms.altitude - 0.5) + bob, 1.8 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f, t: f32) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    var yz: vec2f = turn(vec2f(film.y, 0.92), 0.05 + 0.03 * (uniforms.altitude - 0.5));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.07 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn evalPolarSky(ray: vec3f, t: f32) -> vec3f {
    var up: f32 = sat(ray.y * 0.72 + 0.28);
    var horizon: vec3f = vec3f(0.84, 0.94, 1.06);
    var zenith: vec3f = vec3f(0.20, 0.44, 0.78);
    var sky: vec3f = mix(horizon, zenith, pow(up, 0.80));
    var suv: vec2f = ray.xz / max(0.20, ray.y + 0.32);
    var wisp: f32 = fbm4(suv * 1.35 + vec2f(0.18 * sin(t), 0.20 * cos(t)));
    sky = mix(sky, vec3f(0.98, 1.00, 1.06), smoothstep(0.44, 0.82, wisp) * 0.48);
    var sunDir: vec3f = normalize(vec3f(0.22, 0.74, 0.62));
    var sunGlow: f32 = pow(sat(dot(ray, sunDir)), 10.0) * 0.40 + pow(sat(dot(ray, sunDir)), 52.0) * 0.55;
    sky += vec3f(0.96, 0.99, 1.06) * sunGlow;
    return sky;
}

fn mapGlacier(p: vec3f, zScroll: f32) -> f32 {
    var pz: f32 = wrapMod(p.z + zScroll, PERIOD_Z);
    var a: f32 = pz * (TAU / PERIOD_Z);
    var cx: f32 = caveCenterX(pz);
    var lx: f32 = p.x - cx;

    var bridgeWave: f32 = 0.5 + 0.5 * cos(2.0 * a - 4.35);
    var isBridge: f32 = smoothstep(0.60, 0.96, bridgeWave);

    var baseW: f32 = 3.25 - 0.65 * isBridge + 0.36 * sin(a + 0.7);
    var cleftTilt: f32 = (0.48 + 0.24 * sin(a)) * smoothstep(1.2, 5.4, p.y);
    var wallOverhang: f32 = baseW * (1.0 - 0.30 * smoothstep(1.4, 5.2, p.y) - 0.14 * isBridge * smoothstep(0.6, 2.8, p.y));
    var cleftOpen: f32 = smoothstep(3.6, 5.8, p.y) * 1.65 * (1.0 - isBridge);
    var dWalls: f32 = (wallOverhang + cleftOpen) - abs(lx - cleftTilt);

    var zLoc: f32 = wrapMod(pz - 16.6, 12.0) - 6.0;
    var archCenter: f32 = 2.85 + 0.20 * sin(a) - 0.13 * lx * lx;
    var qBridge: vec2f = abs(vec2f(zLoc, p.y - (archCenter + 0.52))) - vec2f(1.18, 0.42);
    var dBridge: f32 = length(max(qBridge, vec2f(0.0))) + min(max(qBridge.x, qBridge.y), 0.0) - 0.34;

    var kWeld: f32 = 0.65;
    var hWeld: f32 = clamp(0.5 + 0.5 * (dBridge - dWalls) / kWeld, 0.0, 1.0);
    var dCave: f32 = mix(dBridge, dWalls, hWeld) - kWeld * hWeld * (1.0 - hWeld);

    var crestSoft: f32 = 1.0 - 0.62 * isBridge * smoothstep(2.2, 4.2, p.y);
    var flute1: f32 = sin(a * 3.0 + p.y * 1.10 + lx * 0.52) * 0.24 * crestSoft;
    var flute2: f32 = cos(a * 5.0 - p.y * 1.75 + abs(lx) * 0.68) * 0.12 * crestSoft;
    var flute3: f32 = sin(a * 9.0 + p.y * 3.1 + lx * 1.4) * 0.040 * crestSoft;
    dCave -= (flute1 + flute2 + flute3);

    return dCave;
}

fn calcIceNormal(p: vec3f, zScroll: f32) -> vec3f {
    var e: f32 = 0.015;
    var k1: vec3f = vec3f(1.0, -1.0, -1.0);
    var k2: vec3f = vec3f(-1.0, -1.0, 1.0);
    var k3: vec3f = vec3f(-1.0, 1.0, -1.0);
    var k4: vec3f = vec3f(1.0, 1.0, 1.0);
    return normalize(
        k1 * mapGlacier(p + k1 * e, zScroll) +
        k2 * mapGlacier(p + k2 * e, zScroll) +
        k3 * mapGlacier(p + k3 * e, zScroll) +
        k4 * mapGlacier(p + k4 * e, zScroll)
    );
}

struct IcHit {
    hit: bool,
    t: f32,
    n: vec3f,
    p: vec3f,
}

fn traceIcicles(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32) -> IcHit {
    var res: IcHit;
    res.hit = false;
    res.t = tMax;
    res.n = vec3f(0.0, 0.0, -1.0);
    res.p = vec3f(0.0);
    if (ray.z < 0.08) { return res; }
    var pzStart: f32 = max(0.0, eye.z) + zScroll;
    var stepZ: f32 = 3.0;
    var b0: f32 = floor(pzStart / stepZ);
    for (var k: i32 = 0; k < 8; k++) {
        var b: f32 = b0 + f32(k);
        var iz: f32 = (b + 0.45) * stepZ - zScroll;
        var it: f32 = (iz - eye.z) / ray.z;
        if (it <= 0.7 || it >= res.t || iz > 26.0) { continue; }
        var ip: vec3f = eye + ray * it;
        if (ip.y < 1.35 || ip.y > 4.6) { continue; }
        var pz: f32 = wrapMod(iz + zScroll, PERIOD_Z);
        var cx: f32 = caveCenterX(pz);
        var lx: f32 = ip.x - cx;
        if (abs(lx) > 2.25) { continue; }

        var bMod: f32 = wrapMod(b, PERIOD_Z / stepZ);
        var cellX: f32 = floor(lx * 7.5);
        var id: f32 = hashCell(vec2f(cellX + 19.0, bMod * 11.0 + 7.0));
        if (id < 0.48) { continue; }
        var fracX: f32 = fract(lx * 7.5) - 0.5;
        var cellWorldX: f32 = cx + (cellX + 0.5) / 7.5;

        if (mapGlacier(vec3f(cellWorldX, ip.y, iz), zScroll) <= 0.02) { continue; }
        var roofY: f32 = -1.0;
        for (var py: i32 = 1; py <= 8; py++) {
            var yProbe: f32 = ip.y + f32(py) * 0.16;
            if (mapGlacier(vec3f(cellWorldX, yProbe, iz), zScroll) <= 0.01) {
                roofY = yProbe - 0.05;
                break;
            }
        }
        if (roofY < 0.0 || roofY > 4.05) { continue; }
        if (mapGlacier(vec3f(cellWorldX, roofY + 0.16, iz), zScroll) > -0.02) { continue; }

        var len: f32 = 0.24 + 0.88 * sq((id - 0.48) / 0.52);
        var dy: f32 = (roofY + 0.06) - ip.y;
        if (dy > 0.0 && dy < len) {
            var u: f32 = dy / len;
            var halfW: f32 = (0.13 + 0.18 * exp(-u * 8.5)) * pow(1.0 - u, 1.38) + 0.014 * sin(u * 20.0) * (1.0 - u);
            if (abs(fracX) < halfW) {
                var nx: f32 = clamp(fracX / max(0.012, halfW), -1.0, 1.0);
                res.t = it;
                res.p = ip;
                res.n = normalize(vec3f(nx, -0.16, -sqrt(max(0.06, 1.0 - nx * nx))));
                res.hit = true;
            }
        }
    }
    return res;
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

fn shadeIce(p: vec3f, n_in: vec3f, ray: vec3f, zScroll: f32, t: f32, isIcicle: bool) -> vec3f {
    var n: vec3f = n_in;
    var pzLin: f32 = p.z + zScroll;
    var pz: f32 = wrapMod(pzLin, PERIOD_Z);
    var a: f32 = pz * (TAU / PERIOD_Z);
    var subBoost: f32 = 0.35 + 1.05 * uniforms.subsurface;
    var sunDir: vec3f = normalize(vec3f(0.22, 0.74, 0.62));

    if (isIcicle) {
        var refl: vec3f = reflect(ray, n);
        var edgeRim: f32 = pow(1.0 - sat(dot(n, -ray)), 2.0);
        var skyR: vec3f = evalPolarSky(refl, t);
        var spec: f32 = pow(sat(dot(refl, sunDir)), 48.0) * 1.95;
        var core: vec3f = mix(vec3f(0.30, 0.68, 0.90), vec3f(0.90, 0.98, 1.05), edgeRim) * (0.68 + 0.42 * subBoost);
        return mix(core, skyR * 1.15, edgeRim * 0.65) + vec3f(0.96, 0.99, 1.08) * spec;
    }

    var pitUV: vec2f = vec2f(p.y * 1.35 + 0.22 * p.x, pzLin * 1.25);
    var pit1: f32 = noise2Z(pitUV * 2.0, 60.0);
    var pit2: f32 = noise2Z(pitUV * 4.0 + vec2f(pit1 * 1.1), 120.0);
    var pit3: f32 = noise2Z(pitUV * 8.0 - vec2f(pit2 * 0.8), 240.0);
    var scallop: f32 = pow(sat(1.0 - abs(pit1 - 0.5) * 2.0), 1.8) * 0.65 + pit2 * 0.35;
    var ridge: f32 = smoothstep(0.46, 0.92, scallop);
    var strata: f32 = noise2Z(vec2f(p.y * 2.4 + 0.40 * sin(a * 2.0), pzLin * 0.50), 12.0) * 0.62
                    + noise2Z(vec2f(p.y * 5.2 + p.x * 0.35, pzLin * 1.00), 24.0) * 0.38;
    var crackBase: f32 = noise2Z(vec2f(p.y * 4.2 + p.x * 1.4, pzLin * 3.0 + strata * 0.9), 72.0);
    var hairline: f32 = pow(1.0 - sat(abs(crackBase - 0.5) * 2.4), 14.0);
    var veins: f32 = noise2Z(vec2f(p.y * 7.5 + strata * 1.8, pzLin * 4.5), 108.0);

    var pitDx: f32 = noise2Z(pitUV * 2.0 + vec2f(0.08, 0.0), 60.0) - pit1;
    var pitDz: f32 = noise2Z(pitUV * 2.0 + vec2f(0.0, 0.08), 60.0) - pit1;
    var scBump: vec3f = normalize(vec3f(-pitDx * 4.4 + (pit3 - 0.5) * 0.45, (pit2 - 0.5) * 0.65, -pitDz * 4.4));
    n = normalize(mix(n, scBump, 0.28));

    var bridgeWave: f32 = 0.5 + 0.5 * cos(2.0 * a - 4.35);
    var isBridge: f32 = smoothstep(0.60, 0.96, bridgeWave);
    var cx: f32 = caveCenterX(pz);
    var archThin: f32 = isBridge * smoothstep(1.2, 2.8, p.y) * (1.0 - smoothstep(0.8, 2.9, abs(p.x - cx)));
    var skyProx: f32 = smoothstep(1.4, 5.2, p.y);

    var abyssBlue: vec3f = vec3f(0.006, 0.026, 0.075);
    var deepSapphire: vec3f = vec3f(0.018, 0.135, 0.290);
    var electricCyan: vec3f = vec3f(0.055, 0.78, 0.96);
    var frostVein: vec3f = vec3f(0.58, 0.84, 0.96);

    var baseIce: vec3f = mix(abyssBlue, deepSapphire, sat(0.18 + 0.52 * strata + 0.34 * ridge));
    baseIce = mix(baseIce, frostVein, sat(smoothstep(0.70, 0.95, veins) * 0.20 + ridge * 0.16 + hairline * 0.20));

    var snowMask: f32 = smoothstep(0.60, 0.88, n.y) * smoothstep(3.3, 5.0, p.y) * (1.0 - 0.85 * archThin) * (0.68 + 0.32 * veins);
    var darkFoot: f32 = 0.36 + 0.64 * smoothstep(0.0, 0.55, p.y);

    var sss: f32 = (0.14 + 0.52 * skyProx + 1.55 * archThin) * (0.45 + 0.55 * sat(-dot(n, ray))) * subBoost;
    var sssCol: vec3f = mix(vec3f(0.02, 0.28, 0.56), electricCyan, sat(archThin * 0.92 + ridge * 0.38)) * sss;

    var skyDiff: f32 = 0.14 + 0.86 * sat(n.y * 0.55 + 0.45);
    var sunDiff: f32 = sat(dot(n, sunDir));
    var refl: vec3f = reflect(ray, n);
    var fres: f32 = mix(0.06, 0.90, pow(1.0 - sat(dot(n, -ray)), 3.2));
    var reflSky: vec3f = evalPolarSky(refl, t) * (0.28 + 0.72 * sat(refl.y * 0.5 + 0.5));
    var spec: f32 = pow(sat(dot(refl, sunDir)), 46.0) * 0.85 + pow(sat(dot(refl, sunDir)), 150.0) * 1.45;

    var col: vec3f = baseIce * darkFoot * (vec3f(0.36, 0.66, 0.92) * skyDiff + vec3f(0.92, 0.96, 1.02) * sunDiff * 0.65) + sssCol;
    col = mix(col, reflSky * (0.68 + 0.46 * uniforms.glaze), fres * (0.36 + 0.38 * uniforms.glaze));
    col += vec3f(0.86, 0.96, 1.05) * spec * (0.42 + 0.58 * uniforms.glaze);

    var snowCol: vec3f = vec3f(0.76, 0.88, 0.98) * (0.42 + 0.58 * skyDiff + 0.42 * sunDiff);
    col = mix(col, snowCol, snowMask * 0.90);
    return col;
}

fn traceCavern(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32, t: f32, isRefl: bool) -> vec4f {
    var dist: f32 = 0.08;
    var maxSteps: i32 = select(72, 36, isRefl);
    var hit: bool = false;
    var endP: vec3f = eye;
    for (var i: i32 = 0; i < 72; i++) {
        if (i >= maxSteps || dist > tMax) { break; }
        var p: vec3f = eye + ray * dist;
        endP = p;
        if (p.y < -0.05 && !isRefl) { break; }
        if (p.y > 5.8 && ray.y > 0.04) { dist = tMax; break; }
        var d: f32 = mapGlacier(p, zScroll);
        if (d < 0.012 + 0.0012 * dist) {
            hit = true;
            break;
        }
        dist += max(0.04, d * 0.78);
    }
    var bestT: f32 = select(tMax, dist, hit);
    if (!isRefl) {
        var ih: IcHit = traceIcicles(eye, ray, bestT, zScroll);
        if (ih.hit) {
            return vec4f(shadeIce(ih.p, ih.n, ray, zScroll, t, true), ih.t);
        }
    }
    if (hit) {
        var p: vec3f = eye + ray * dist;
        var n: vec3f = calcIceNormal(p, zScroll);
        return vec4f(shadeIce(p, n, ray, zScroll, t, false), dist);
    }
    if (endP.y > 4.6 && ray.y > 0.03) {
        return vec4f(evalPolarSky(ray, t), tMax);
    }
    var subBoost: f32 = 0.35 + 1.05 * uniforms.subsurface;
    return vec4f(mix(vec3f(0.025, 0.14, 0.28), vec3f(0.28, 0.62, 0.84), sat(ray.y * 1.6 + 0.32)) * (0.68 + 0.32 * subBoost), tMax);
}

fn shadeFloor(p: vec3f, ray: vec3f, zScroll: f32, t: f32) -> vec3f {
    var pz: f32 = wrapMod(p.z + zScroll, PERIOD_Z);
    var cx: f32 = caveCenterX(pz);
    var edgeDist: f32 = abs(p.x - cx);
    var gBoost: f32 = 0.35 + 0.85 * uniforms.glaze;

    var pzLin: f32 = p.z + zScroll;
    var frostN: f32 = noise2Z(vec2f(p.x * 1.25, pzLin * 1.0), 24.0) * 0.65
                    + noise2Z(vec2f(p.x * 2.6, pzLin * 2.0), 48.0) * 0.35;
    var microIce: f32 = noise2Z(vec2f(p.x * 6.5 + frostN * 1.4, pzLin * 6.0), 144.0) * 0.62
                      + noise2Z(vec2f(p.x * 13.0, pzLin * 12.0), 288.0) * 0.38;
    var frostShelf: f32 = smoothstep(1.45, 2.75, edgeDist + (frostN - 0.5) * 1.35) * smoothstep(0.30, 0.74, frostN);

    var adv: vec2f = vec2f(0.22 * cos(t), 0.26 * sin(t));
    var w1: f32 = noise2Z(vec2f(p.x * 2.4, pzLin * 2.0) + adv, 48.0) * 0.65
                + noise2Z(vec2f(p.x * 5.0, pzLin * 4.0) - adv * 0.8, 96.0) * 0.35;
    var w2: f32 = noise2Z(vec2f(p.x * 9.5, pzLin * 8.0) - adv * 1.4, 192.0);
    var ripAmp: f32 = (1.0 - frostShelf * 0.75) * (0.014 + 0.020 * (1.0 - uniforms.glaze));
    var n: vec3f = normalize(vec3f((w1 - 0.5) * ripAmp + (w2 - 0.5) * ripAmp * 0.5, 1.0, (w2 - 0.5) * ripAmp));

    var bounce: vec3f = reflect(ray, n);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);
    var reflHit: vec4f = traceCavern(p + vec3f(0.0, 0.02, 0.0), bounce, 38.0, zScroll, t, true);
    var rFog: f32 = 1.0 - exp(-max(0.0, reflHit.w - 6.0) * (0.012 + 0.018 * uniforms.spindrift));
    var reflCol: vec3f = mix(reflHit.rgb, vec3f(0.45, 0.74, 0.92), rFog * 0.55);

    var wetIce: vec3f = mix(vec3f(0.009, 0.042, 0.095), vec3f(0.032, 0.165, 0.285), microIce * 0.65);
    var snowShelf: vec3f = vec3f(0.38, 0.60, 0.78) * (0.65 + 0.35 * microIce);
    var body: vec3f = mix(wetIce, snowShelf, frostShelf * 0.75);

    var nDotV: f32 = sat(dot(n, -ray));
    var fres: f32 = mix(0.24, 0.94, pow(1.0 - nDotV, 2.4)) * mix(1.0, 0.22, frostShelf) * sat(0.55 + 0.55 * uniforms.glaze);
    var col: vec3f = mix(body, reflCol * (0.80 + 0.28 * gBoost), fres);

    var sunDir: vec3f = normalize(vec3f(0.22, 0.74, 0.62));
    var glint: f32 = pow(sat(dot(bounce, sunDir)), 72.0) * (1.0 - frostShelf * 0.85) * gBoost;
    col += vec3f(0.95, 0.98, 1.05) * glint * 0.65;
    return col;
}

fn applyAtmosphere(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, zScroll: f32, t: f32) -> vec3f {
    var subBoost: f32 = 0.35 + 1.05 * uniforms.subsurface;
    var d: f32 = max(0.0, min(depth, 46.0) - 4.5);
    var tau: f32 = d * (0.009 + 0.018 * uniforms.spindrift);
    var mistCol: vec3f = mix(vec3f(0.14, 0.38, 0.62), vec3f(0.62, 0.86, 0.98), sat(ray.y * 0.6 + 0.45)) * (0.70 + 0.30 * subBoost);
    var outCol: vec3f = mix(col, mistCol, 1.0 - exp(-tau));

    if (ray.z > 0.12) {
        var acc: f32 = 0.0;
        for (var k: i32 = 0; k < 4; k++) {
            var sz: f32 = 4.5 + f32(k) * 6.0;
            var st: f32 = (sz - eye.z) / max(0.12, ray.z);
            if (st > 1.0 && st < depth) {
                var sp: vec3f = eye + ray * st;
                var cx: f32 = caveCenterX(wrapMod(sp.z + zScroll, PERIOD_Z));
                var shaft: f32 = exp(-sq((sp.x - cx - 0.15 * sp.y) * 0.55)) * smoothstep(0.0, 1.2, sp.y) * (1.0 - smoothstep(3.4, 5.2, sp.y));
                var wisp: f32 = fbm4(vec2f(sp.x * 0.9 + 0.45 * sin(t + f32(k)), sp.y * 0.8 - 0.35 * cos(t)));
                acc += shaft * wisp * exp(-0.05 * st) * 0.12;
            }
        }
        outCol += vec3f(0.42, 0.84, 1.02) * acc * (0.35 + 0.85 * uniforms.spindrift) * (0.65 + 0.45 * subBoost);
    }
    return outCol;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = TAU * fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.time) * PERIOD_Z;
    var eye: vec3f = camera(t);
    var ray: vec3f = viewRay(uv, t);

    var floorT: f32 = 60.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        var ft: f32 = eye.y / (-ray.y);
        if (ft < 46.0) { floorT = ft; }
    }

    var caveHit: vec4f = traceCavern(eye, ray, min(floorT + 0.05, 46.0), zScroll, t, false);
    var depth: f32 = caveHit.w;
    var col: vec3f = caveHit.rgb;
    if (floorT < caveHit.w && floorT < 46.0) {
        depth = floorT;
        col = shadeFloor(eye + ray * floorT, ray, zScroll, t);
    }

    col = applyAtmosphere(eye, ray, col, depth, zScroll, t);
    return vec4f(max(col, vec3f(0.0)), depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x, 1.0 - uv.y));
}

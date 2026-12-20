// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunlight: f32,
    ripples: f32,
    mist: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const BAY_Z: f32 = 5.4;
const PERIOD_Z: f32 = 16.2;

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
    var heave: f32 = 0.045 * sin(2.0 * t + 0.4);
    return vec3f(0.85 * (uniforms.travel - 0.5), 1.55 + 0.42 * (uniforms.altitude - 0.5) + heave, 2.2 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f, t: f32) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    film = turn(film, 0.010 * cos(t + 0.2));
    var yz: vec2f = turn(vec2f(film.y, 1.02), -(0.045 - 0.03 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.07 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn sunDirVec() -> vec3f {
    return normalize(vec3f(-0.62, 0.22 + 0.08 * uniforms.sunlight, 0.74));
}

fn evalSky(ray: vec3f, t: f32) -> vec3f {
    var sBoost: f32 = 0.52 + 0.68 * uniforms.sunlight;
    var sDir: vec3f = sunDirVec();
    var elev: f32 = sat(ray.y);
    var horizon: vec3f = vec3f(1.18, 0.84, 0.48) * sBoost;
    var midSky: vec3f = vec3f(0.68, 0.56, 0.44) * (0.65 + 0.35 * sBoost);
    var zenith: vec3f = vec3f(0.24, 0.34, 0.48) * (0.72 + 0.28 * sBoost);
    var sky: vec3f = mix(mix(horizon, midSky, smoothstep(0.0, 0.26, elev)), zenith, smoothstep(0.18, 0.78, elev));

    if (ray.y > 0.01) {
        var cUV: vec2f = ray.xz / (ray.y + 0.16) * 0.45 + vec2f(0.20 * cos(t), 0.16 * sin(t));
        var c1: f32 = fbm4(cUV);
        var c2: f32 = fbm4(cUV * 2.3 + vec2f(c1 * 0.8));
        var cloud: f32 = smoothstep(0.36, 0.78, c1 * 0.65 + c2 * 0.45) * smoothstep(0.02, 0.22, ray.y);
        var cloudCol: vec3f = mix(vec3f(0.75, 0.58, 0.44), vec3f(1.38, 0.98, 0.54) * sBoost, sat(dot(ray, sDir) * 0.5 + 0.5));
        sky = mix(sky, cloudCol, cloud * 0.55);
    }

    var sunDot: f32 = sat(dot(ray, sDir));
    sky += vec3f(1.65, 1.05, 0.44) * sBoost * (pow(sunDot, 7.0) * 0.42 + pow(sunDot, 42.0) * 0.75);

    var treeTop: f32 = 0.13 + 0.055 * fbm4(vec2f(ray.x * 4.2 + ray.z * 1.4, 2.3));
    if (ray.y < treeTop && ray.y > -0.06) {
        var foliage: f32 = fbm4(vec2f(ray.x * 26.0, ray.y * 28.0));
        var mask: f32 = smoothstep(0.0, 0.025, treeTop - ray.y);
        var sunLit: f32 = smoothstep(-0.3, 0.5, ray.x) * 0.5 + 0.5;
        var grove: vec3f = mix(vec3f(0.048, 0.074, 0.032), vec3f(0.24, 0.26, 0.095) * sBoost, foliage * sunLit);
        sky = mix(sky, grove, mask * 0.88);
    }
    return sky;
}

fn isSideArchOpening(pz: f32, y: f32) -> bool {
    if (y > 8.15 || y < 0.0) { return true; }
    var bz: f32 = wrapMod(pz, BAY_Z);
    var dx1: f32 = bz - 0.5 * BAY_Z;
    if (y < 4.30) {
        if (abs(dx1) < 1.88 && y < 2.35) { return true; }
        if (y >= 2.35 && length(vec2f(dx1, y - 2.35)) < 1.88) { return true; }
    }
    if (y > 5.48 && y < 7.12) {
        var ubz: f32 = wrapMod(pz, BAY_Z * 0.5);
        var dx2: f32 = ubz - 0.25 * BAY_Z;
        if (abs(dx2) < 0.86 && y < 6.20) { return true; }
        if (y >= 6.20 && length(vec2f(dx2, y - 6.20)) < 0.86) { return true; }
    }
    return false;
}

fn isCrossBridgeOpening(x: f32, y: f32) -> bool {
    if (y > 6.80 || y < 0.0) { return true; }
    if (y < 4.55) {
        if (abs(x) < 3.15 && y < 1.35) { return true; }
        if (y >= 1.35 && length(vec2f(x, y - 1.35)) < 3.15) { return true; }
    }
    if (y > 5.05 && y < 6.35) {
        for (var a: i32 = -1; a <= 1; a++) {
            var cx: f32 = f32(a) * 2.25;
            var dx: f32 = x - cx;
            if (abs(dx) < 0.78 && y < 5.55) { return true; }
            if (y >= 5.55 && length(vec2f(dx, y - 5.55)) < 0.78) { return true; }
        }
    }
    return false;
}

fn shadeTravertine(p: vec3f, nIn: vec3f, ray: vec3f, zScroll: f32, t: f32, isCross: bool, isIntrados: bool) -> vec3f {
    var n: vec3f = nIn;
    var pz: f32 = wrapMod(p.z + zScroll, PERIOD_Z);
    var sBoost: f32 = 0.52 + 0.68 * uniforms.sunlight;
    var sDir: vec3f = sunDirVec();

    var uCoord: f32 = select(pz, p.x, isCross);
    if (!isCross && abs(n.z) > 0.65) { uCoord = abs(p.x); }
    var surfUV: vec2f = vec2f(uCoord, p.y);
    if (isIntrados) {
        if (p.y < 4.8) {
            var bz: f32 = wrapMod(pz, BAY_Z);
            var ang: f32 = atan2(p.y - 2.35, bz - 0.5 * BAY_Z);
            surfUV = vec2f(abs(p.x), ang * 1.88);
        } else {
            var ubz: f32 = wrapMod(pz, BAY_Z * 0.5);
            var ang: f32 = atan2(p.y - 6.20, ubz - 0.25 * BAY_Z);
            surfUV = vec2f(abs(p.x), ang * 0.86);
        }
    } else if (abs(n.y) > 0.65) {
        surfUV = vec2f(uCoord, abs(p.x));
    }

    var blockUV: vec2f = select(vec2f(surfUV.x * 1.15, surfUV.y * 2.65), vec2f(surfUV.x * 1.45, surfUV.y * 2.25), isIntrados);
    blockUV.x += 0.5 * floor(blockUV.y);
    var bf: vec2f = abs(fract(blockUV) - vec2f(0.5));
    var mortar: f32 = smoothstep(0.43, 0.492, max(bf.x, bf.y));
    var bId: f32 = hashCell(floor(blockUV));

    if (!isCross && !isIntrados && abs(n.x) > 0.65) {
        var bz: f32 = wrapMod(pz, BAY_Z);
        var d1: f32 = length(vec2f(bz - 0.5 * BAY_Z, p.y - 2.35));
        if (p.y >= 2.30 && d1 >= 1.88 && d1 < 2.32) {
            var ang: f32 = atan2(p.y - 2.35, bz - 0.5 * BAY_Z);
            var vRad: f32 = abs(fract((d1 - 1.88) / 0.44) - 0.5);
            var vAng: f32 = abs(fract(ang * 7.5) - 0.5);
            mortar = max(mortar * 0.4, smoothstep(0.42, 0.49, max(vRad, vAng)));
            bId = hashCell(vec2f(floor(ang * 7.5), 11.0));
        }
        var ubz: f32 = wrapMod(pz, BAY_Z * 0.5);
        var d2: f32 = length(vec2f(ubz - 0.25 * BAY_Z, p.y - 6.20));
        if (p.y >= 6.16 && d2 >= 0.86 && d2 < 1.18) {
            var ang2: f32 = atan2(p.y - 6.20, ubz - 0.25 * BAY_Z);
            var vRad2: f32 = abs(fract((d2 - 0.86) / 0.32) - 0.5);
            var vAng2: f32 = abs(fract(ang2 * 6.0) - 0.5);
            mortar = max(mortar * 0.4, smoothstep(0.42, 0.49, max(vRad2, vAng2)));
            bId = hashCell(vec2f(floor(ang2 * 6.0), 23.0));
        }
    }

    var broad: f32 = fbm4(surfUV * vec2f(0.72, 0.85));
    var grain: f32 = fbm4(surfUV * vec2f(4.8, 5.2) + vec2f(broad * 0.8));
    var pits: f32 = noise2(surfUV * vec2f(22.0, 24.0));

    var bump: vec3f = normalize(vec3f((grain - 0.5) * 0.22, (pits - 0.5) * 0.20, (grain - 0.5) * 0.22));
    n = normalize(mix(n, bump, 0.16));

    var stoneLight: vec3f = vec3f(0.58, 0.48, 0.34);
    var stoneDark: vec3f = vec3f(0.24, 0.20, 0.145);
    var base: vec3f = mix(stoneDark, stoneLight, sat(0.28 + 0.42 * bId + 0.34 * (grain - 0.5))) * (0.64 + 0.62 * broad);
    base = mix(base, vec3f(0.085, 0.074, 0.056), mortar * 0.78);
    base *= (0.84 + 0.30 * pits);

    var cAO: f32 = max(exp(-sq((p.y - 1.92) * 10.0)), max(exp(-sq((p.y - 5.20) * 9.0)), exp(-sq((p.y - 7.90) * 10.0))));
    base *= (1.0 - 0.26 * cAO);

    var erosion: f32 = fbm4(vec2f(uCoord * 2.1, p.y * 4.2));
    var waterWet: f32 = 1.0 - smoothstep(0.04, 0.82, p.y + 0.22 * (erosion - 0.5));
    var moss: f32 = (1.0 - smoothstep(0.0, 0.68, p.y + 0.24 * (grain - 0.5))) * smoothstep(0.24, 0.66, grain + 0.2 * erosion);
    base = mix(base, vec3f(0.032, 0.068, 0.024), moss * 0.86);
    var waterAO: f32 = 0.40 + 0.60 * smoothstep(0.0, 0.28, p.y);
    base *= (1.0 - 0.40 * waterWet) * waterAO;

    if (!isIntrados && p.y > 1.6) {
        var bz: f32 = select(wrapMod(pz, BAY_Z), wrapMod(p.x + 10.0, 2.25), isCross);
        var nearPier: f32 = select(1.0 - smoothstep(0.2, 1.65, abs(bz - 0.25)), smoothstep(0.5, 1.1, abs(bz - 1.125)), isCross);
        var vineWave: f32 = fbm4(vec2f(uCoord * 2.2 + 0.04 * sin(t + uCoord), p.y * 0.48));
        var vineTop: f32 = select(8.15, 6.8, isCross);
        var hangReach: f32 = 2.15 + 3.45 * vineWave * (0.45 + 0.55 * nearPier);
        var midDrape: f32 = 0.85 + 1.85 * vineWave * nearPier;
        var reachMask: f32 = max(
            smoothstep(0.0, 0.42, hangReach - (vineTop - p.y)),
            smoothstep(0.0, 0.35, midDrape - (5.48 - p.y)) * step(p.y, 5.50)
        );
        var vineMask: f32 = reachMask * smoothstep(0.36, 0.62, fbm4(vec2f(uCoord * 6.8, p.y * 2.4)));
        if (vineMask > 0.05) {
            var leafTex: f32 = noise2(vec2f(uCoord * 26.0, p.y * 24.0));
            var ivy: vec3f = mix(vec3f(0.018, 0.054, 0.015), vec3f(0.115, 0.205, 0.048), leafTex);
            base = mix(base, ivy, vineMask * 0.94);
        }
    }

    var nDotL: f32 = sat(dot(n, sDir));
    var wrapL: f32 = sat(dot(n, sDir) * 0.5 + 0.5);
    var archShadow: f32 = select(1.0, 0.28 + 0.72 * smoothstep(-0.2, 0.6, dot(n, sDir)), isIntrados);
    var sunCol: vec3f = vec3f(2.25, 1.46, 0.68) * sBoost * (nDotL * 0.94 + wrapL * 0.10) * archShadow;
    var skyAmb: vec3f = vec3f(0.28, 0.33, 0.40) * (0.48 + 0.52 * sat(n.y * 0.5 + 0.5));
    var waterProx: f32 = exp(-0.18 * max(0.0, p.y));
    var bounceDir: f32 = sat(-n.y) * 0.85 + (1.0 - abs(n.y)) * 0.48;
    var waterBounce: vec3f = vec3f(0.42, 0.36, 0.18) * (0.55 + 0.45 * sBoost) * waterProx * bounceDir;

    var col: vec3f = base * (skyAmb + waterBounce + sunCol);
    var refl: vec3f = reflect(ray, n);
    var spec: f32 = pow(sat(dot(refl, sDir)), mix(18.0, 48.0, waterWet)) * (0.08 + 0.38 * waterWet);
    col += vec3f(1.85, 1.25, 0.62) * sBoost * spec;
    return col;
}

struct HitGeom {
    hit: bool,
    t: f32,
    n: vec3f,
    p: vec3f,
}

fn hitArchIntrados(eye: vec3f, ray: vec3f, xMin: f32, xMax: f32, cz: f32, cy: f32, R: f32, tMax: f32) -> HitGeom {
    var res: HitGeom;
    res.hit = false;
    res.t = tMax;
    res.n = vec3f(0.0, 1.0, 0.0);
    res.p = vec3f(0.0);

    var ro: vec2f = vec2f(eye.z - cz, eye.y - cy);
    var rd: vec2f = vec2f(ray.z, ray.y);
    var a: f32 = dot(rd, rd);
    if (a < 1e-6) { return res; }
    var b: f32 = 2.0 * dot(ro, rd);
    var c: f32 = dot(ro, ro) - R * R;
    var disc: f32 = b * b - 4.0 * a * c;
    if (disc < 0.0) { return res; }
    var sqD: f32 = sqrt(disc);
    for (var k: i32 = 0; k < 2; k++) {
        var rt: f32 = select((-b - sqD) / (2.0 * a), (-b + sqD) / (2.0 * a), k == 0);
        if (rt > 0.12 && rt < tMax) {
            var hp: vec3f = eye + ray * rt;
            if (hp.x >= xMin && hp.x <= xMax && hp.y >= cy) {
                var n: vec3f = normalize(vec3f(0.0, -(hp.y - cy), -(hp.z - cz)));
                if (dot(n, ray) < 0.0) {
                    res.hit = true;
                    res.t = rt;
                    res.n = n;
                    res.p = hp;
                    return res;
                }
            }
        }
    }
    return res;
}

fn traceAqueduct(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32, t: f32, isRefl: bool) -> vec4f {
    var bestT: f32 = tMax;
    var hitKind: i32 = 0;
    var hitP: vec3f = vec3f(0.0);
    var hitN: vec3f = vec3f(0.0, 1.0, 0.0);

    for (var s: i32 = 0; s < 2; s++) {
        var side: f32 = select(1.0, -1.0, s == 0);
        var xIn: f32 = side * 3.45;
        var xOut: f32 = side * 5.15;
        var xLo: f32 = min(xIn, xOut);
        var xHi: f32 = max(xIn, xOut);

        if (abs(ray.x) > 0.004) {
            for (var f: i32 = 0; f < 2; f++) {
                var xf: f32 = select(xOut, xIn, f == 0);
                var rt: f32 = (xf - eye.x) / ray.x;
                if (rt > 0.15 && rt < bestT) {
                    var hp: vec3f = eye + ray * rt;
                    if (hp.z > 0.0 && hp.z < 46.0 && hp.y >= -0.50 && hp.y <= 8.15) {
                        if (!isSideArchOpening(hp.z + zScroll, hp.y)) {
                            bestT = rt;
                            hitKind = 1;
                            hitP = hp;
                            hitN = vec3f(select(side, -side, f == 0), 0.0, 0.0);
                        }
                    }
                }
            }
        }

        for (var cIdx: i32 = 0; cIdx < 3; cIdx++) {
            var yLo: f32 = select(select(7.94, 5.24, cIdx == 1), 1.96, cIdx == 0);
            var yHi: f32 = select(select(8.18, 5.50, cIdx == 1), 2.20, cIdx == 0);
            var xProj: f32 = side * select(3.26, 3.29, cIdx == 0);
            var xMinC: f32 = min(xProj, xIn);
            var xMaxC: f32 = max(xProj, xIn);
            if (abs(ray.x) > 0.004) {
                var rt: f32 = (xProj - eye.x) / ray.x;
                if (rt > 0.15 && rt < bestT) {
                    var hp: vec3f = eye + ray * rt;
                    if (hp.z > 0.0 && hp.z < 46.0 && hp.y >= yLo && hp.y <= yHi) {
                        var onPier: bool = (cIdx != 0) || !isSideArchOpening(hp.z + zScroll, 1.5);
                        if (onPier) {
                            bestT = rt;
                            hitKind = 1;
                            hitP = hp;
                            hitN = vec3f(-side, 0.0, 0.0);
                        }
                    }
                }
            }
            if (abs(ray.y) > 0.004) {
                var yf: f32 = select(yLo, yHi, ray.y < 0.0);
                var rt: f32 = (yf - eye.y) / ray.y;
                if (rt > 0.15 && rt < bestT) {
                    var hp: vec3f = eye + ray * rt;
                    if (hp.z > 0.0 && hp.z < 46.0 && hp.x >= xMinC && hp.x <= xMaxC) {
                        var onPier: bool = (cIdx != 0) || !isSideArchOpening(hp.z + zScroll, 1.5);
                        if (onPier) {
                            bestT = rt;
                            hitKind = 1;
                            hitP = hp;
                            hitN = vec3f(0.0, select(-1.0, 1.0, ray.y < 0.0), 0.0);
                        }
                    }
                }
            }
        }

        if (ray.y < -0.004 && eye.y > 8.18) {
            var rt: f32 = (8.18 - eye.y) / ray.y;
            if (rt > 0.15 && rt < bestT) {
                var hp: vec3f = eye + ray * rt;
                if (hp.z > 0.0 && hp.z < 46.0 && hp.x >= xLo && hp.x <= xHi) {
                    bestT = rt;
                    hitKind = 1;
                    hitP = hp;
                    hitN = vec3f(0.0, 1.0, 0.0);
                }
            }
        }

        if (ray.z > 0.04) {
            var pzStart: f32 = max(0.0, eye.z) + zScroll;
            var b0: f32 = floor(pzStart / BAY_Z);
            var maxB: i32 = select(8, 5, isRefl);
            for (var k: i32 = 0; k < 8; k++) {
                if (k >= maxB) { break; }
                var b: f32 = b0 + f32(k);
                var bayOriginZ: f32 = b * BAY_Z - zScroll;
                if (bayOriginZ > 45.0) { break; }

                for (var j: i32 = 0; j < 2; j++) {
                    var jz: f32 = bayOriginZ + select(4.58, 0.82, j == 0);
                    var jt: f32 = (jz - eye.z) / ray.z;
                    if (jt > 0.15 && jt < bestT && jz > 0.0 && jz < 46.0) {
                        var jp: vec3f = eye + ray * jt;
                        if (jp.x >= xLo && jp.x <= xHi && jp.y >= -0.50 && jp.y <= 2.38) {
                            bestT = jt;
                            hitKind = 1;
                            hitP = jp;
                            hitN = vec3f(0.0, 0.0, select(-1.0, 1.0, j == 0));
                        }
                    }
                }

                var ih: HitGeom = hitArchIntrados(eye, ray, xLo, xHi, bayOriginZ + 2.70, 2.35, 1.88, bestT);
                if (ih.hit) {
                    bestT = ih.t;
                    hitKind = 2;
                    hitP = ih.p;
                    hitN = ih.n;
                }

                for (var u: i32 = 0; u < 2; u++) {
                    var uCz: f32 = bayOriginZ + 1.35 + 2.70 * f32(u);
                    var uh: HitGeom = hitArchIntrados(eye, ray, xLo, xHi, uCz, 6.20, 0.86, bestT);
                    if (uh.hit) {
                        bestT = uh.t;
                        hitKind = 2;
                        hitP = uh.p;
                        hitN = uh.n;
                    }
                    if (!isRefl) {
                        for (var uj: i32 = 0; uj < 2; uj++) {
                            var uJz: f32 = uCz + select(0.86, -0.86, uj == 0);
                            var uJt: f32 = (uJz - eye.z) / ray.z;
                            if (uJt > 0.15 && uJt < bestT && uJz > 0.0 && uJz < 46.0) {
                                var uJp: vec3f = eye + ray * uJt;
                                if (uJp.x >= xLo && uJp.x <= xHi && uJp.y >= 5.48 && uJp.y <= 6.22) {
                                    bestT = uJt;
                                    hitKind = 1;
                                    hitP = uJp;
                                    hitN = vec3f(0.0, 0.0, select(-1.0, 1.0, uj == 0));
                                }
                            }
                        }
                    }
                }
                if (!isRefl) {

                    var bMod: f32 = wrapMod(b, 3.0);
                    var sIdx: f32 = select(1.0, 0.0, side < 0.0);
                    var tSeed: f32 = hashCell(vec2f(bMod + sIdx * 7.0, 19.0 + sIdx * 13.0));
                    var treeZ: f32 = bayOriginZ + 0.55 + 3.8 * tSeed;
                    var tt: f32 = (treeZ - eye.z) / ray.z;
                    if (tt > 1.0 && tt < bestT && treeZ > 1.0 && treeZ < 44.0) {
                        var tp: vec3f = eye + ray * tt;
                        var tx: f32 = side * (4.55 + 0.42 * (tSeed - 0.5));
                        var dx: f32 = tp.x - tx;
                        var dy: f32 = tp.y - 8.10;
                        var sway: f32 = 0.04 * sin(t + bMod * 2.1 + sIdx * 1.9) * sat(dy * 0.4);
                        if (dy > 0.0 && dy < 4.8 && abs(dx - sway) < 1.35) {
                            var isCypress: bool = (fract(tSeed * 3.7 + sIdx * 0.43) > 0.38);
                            var inTree: bool = false;
                            if (isCypress) {
                                var hNorm: f32 = dy / (3.6 + 1.1 * tSeed);
                                var w: f32 = (0.36 + 0.14 * tSeed) * sin(pow(sat(hNorm), 0.65) * 3.14159265) * (0.82 + 0.32 * noise2(vec2f(dy * 5.0, bMod * 7.0 + sIdx * 11.0)));
                                inTree = (hNorm < 1.0 && abs(dx - sway) < w);
                            } else {
                                var trunk: bool = (dy < 1.95 && abs(dx - sway * 0.35 - 0.08 * sin(dy * 2.2 + sIdx)) < (0.14 - 0.03 * dy));
                                var pc: vec2f = vec2f(dx - sway, dy - (2.15 + 0.38 * tSeed));
                                var c1: f32 = length(vec2f(pc.x * 0.88, (pc.y - 0.18) * 1.25));
                                var c2: f32 = length(vec2f((pc.x - 0.48) * 1.10, (pc.y + 0.06) * 1.35));
                                var c3: f32 = length(vec2f((pc.x + 0.46) * 1.05, (pc.y + 0.08) * 1.30));
                                var puff: f32 = min(c1, min(c2, c3));
                                var leafEdge: f32 = 0.72 + 0.24 * fbm4(vec2f(dx * 5.5 + sIdx * 5.0, dy * 5.5));
                                var crown: bool = (puff < leafEdge);
                                inTree = trunk || crown;
                            }
                            if (inTree) {
                                bestT = tt;
                                hitKind = 4;
                                hitP = tp;
                                hitN = normalize(vec3f(-side * 0.45 + dx * 0.4, 0.35, -0.78));
                            }
                        }
                    }
                }
            }
        }
    }

    if (ray.z > 0.05) {
        for (var br: i32 = 0; br < 2; br++) {
            var bz: f32 = select(62.0, 44.0, br == 0);
            var bt: f32 = (bz - eye.z) / ray.z;
            if (bt > 1.0 && bt < bestT) {
                var bp: vec3f = eye + ray * bt;
                if (abs(bp.x) <= 5.5 && bp.y >= -0.50 && bp.y <= 6.80) {
                    if (!isCrossBridgeOpening(bp.x, bp.y)) {
                        bestT = bt;
                        hitKind = 3;
                        hitP = bp;
                        hitN = vec3f(0.0, 0.0, -1.0);
                    }
                }
            }
        }
    }

    if (hitKind == 1 || hitKind == 2 || hitKind == 3) {
        return vec4f(shadeTravertine(hitP, hitN, ray, zScroll, t, hitKind == 3, hitKind == 2), bestT);
    }
    if (hitKind == 4) {
        var sBoost: f32 = 0.52 + 0.68 * uniforms.sunlight;
        var sDir: vec3f = sunDirVec();
        var fTex: f32 = fbm4(vec2f(hitP.x * 8.0, hitP.y * 8.0));
        var sunHit: f32 = sat(dot(hitN, sDir) * 0.7 + 0.3);
        var pine: vec3f = mix(vec3f(0.024, 0.048, 0.018), vec3f(0.115, 0.165, 0.046), fTex);
        return vec4f(pine * (vec3f(0.32, 0.36, 0.42) + vec3f(1.85, 1.25, 0.55) * sBoost * sunHit), bestT);
    }
    return vec4f(evalSky(ray, t), bestT);
}

fn shadeWater(p: vec3f, ray: vec3f, t: f32, zScroll: f32) -> vec3f {
    var pz: f32 = wrapMod(p.z + zScroll, PERIOD_Z);
    var rAmp: f32 = 0.42 + 0.80 * uniforms.ripples;
    var sBoost: f32 = 0.52 + 0.68 * uniforms.sunlight;
    var sDir: vec3f = sunDirVec();

    var adv: vec2f = vec2f(0.28 * cos(t), 0.34 * sin(t));
    var w1: f32 = fbm4(vec2f(p.x * 2.2, pz * 3.8) + adv);
    var w2: f32 = noise2(vec2f(p.x * 9.5, pz * 14.5) - adv * 1.5 + vec2f(w1 * 1.6));
    var w3: f32 = sin(p.z * 2.1 + p.x * 0.5 + 2.0 * t) * 0.25 + cos(p.z * 3.4 - p.x * 1.2 + 3.0 * t) * 0.15;

    var ringC: vec2f = vec2f(-0.55, 3.8);
    var rd: f32 = length(vec2f(p.x - ringC.x, wrapMod(p.z, 9.0) - ringC.y));
    var ringWave: f32 = sin(rd * 26.0 - 2.0 * t) * exp(-rd * 2.4) * smoothstep(0.02, 0.25, rd);

    var nx: f32 = ((w1 - 0.5) * 0.085 + (w2 - 0.5) * 0.055 + ringWave * 0.06) * rAmp;
    var nz: f32 = ((w2 - 0.5) * 0.110 + w3 * 0.045 + ringWave * 0.06) * rAmp;
    var n: vec3f = normalize(vec3f(nx, 1.0, nz));

    var refr: vec3f = refract(ray, n, 0.75);
    var bedDepth: f32 = 0.72 + 0.28 * (1.0 - smoothstep(0.0, 3.2, abs(p.x)));
    var bedP: vec3f = p + refr * (bedDepth / max(0.15, -refr.y));
    var bedPz: f32 = wrapMod(bedP.z + zScroll, PERIOD_Z);
    var slabUV: vec2f = vec2f(bedP.x * 1.35, bedPz * 1.35);
    slabUV.x += 0.4 * floor(slabUV.y);
    var sf: vec2f = abs(fract(slabUV) - vec2f(0.5));
    var sJoint: f32 = smoothstep(0.42, 0.49, max(sf.x, sf.y));
    var sId: f32 = hashCell(floor(slabUV));
    var bedStone: vec3f = mix(vec3f(0.06, 0.075, 0.040), vec3f(0.22, 0.20, 0.115), sId) * (1.0 - 0.65 * sJoint);
    var waterClarity: f32 = exp(-0.14 * length(p.xz));
    var waterBody: vec3f = mix(vec3f(0.024, 0.052, 0.032), bedStone * (0.45 + 0.55 * sBoost), waterClarity * 0.72);

    var bounce: vec3f = reflect(ray, n);
    bounce.y = max(0.014, bounce.y);
    bounce = normalize(bounce);
    var reflHit: vec4f = traceAqueduct(p + vec3f(0.0, 0.015, 0.0), bounce, 65.0, zScroll, t, true);
    var rFog: f32 = 1.0 - exp(-max(0.0, reflHit.w - 6.0) * (0.010 + 0.018 * uniforms.mist));
    var reflCol: vec3f = mix(reflHit.rgb, vec3f(0.75, 0.58, 0.36) * sBoost, rFog * 0.72);

    var glint: f32 = pow(sat(dot(bounce, sDir)), 48.0) * 0.45 + pow(sat(dot(bounce, sDir)), 220.0) * 1.15;
    reflCol += vec3f(1.85, 1.32, 0.62) * sBoost * glint;

    var nDotV: f32 = sat(dot(n, -ray));
    var fres: f32 = mix(0.14, 0.90, pow(1.0 - nDotV, 3.0));
    return mix(waterBody, reflCol, fres);
}

fn applyAtmosphere(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, zScroll: f32) -> vec3f {
    var sBoost: f32 = 0.52 + 0.68 * uniforms.sunlight;
    var sDir: vec3f = sunDirVec();
    var d: f32 = max(0.0, min(depth, 68.0) - 6.0);
    var tau: f32 = d * (0.0048 + 0.0105 * uniforms.mist);
    var sunAlign: f32 = sat(dot(ray, sDir));
    var fogCool: vec3f = vec3f(0.28, 0.31, 0.35);
    var fogGold: vec3f = vec3f(0.92, 0.68, 0.38) * sBoost;
    var fogCol: vec3f = mix(fogCool, fogGold, 0.40 + 0.60 * pow(sunAlign, 2.0));
    var outCol: vec3f = mix(col, fogCol, 1.0 - exp(-tau));

    if (ray.z > 0.15) {
        var beamAcc: f32 = 0.0;
        var mistAcc: f32 = 0.0;
        var startBay: f32 = floor((eye.z + zScroll) / BAY_Z);
        for (var k: i32 = 0; k < 5; k++) {
            var b: f32 = startBay + f32(k);
            var bz: f32 = (b + 0.5) * BAY_Z - zScroll;
            var bt: f32 = (bz - eye.z) / max(0.12, ray.z);
            if (bt > 1.2 && bt < depth && bz < 36.0) {
                var bp: vec2f = eye.xy + ray.xy * bt;
                var diag: f32 = (bp.x + 3.2) * 0.34 + (bp.y - 2.6) * 0.94;
                var shaft: f32 = exp(-sq((diag - 0.15) * 2.4)) + 0.55 * exp(-sq((diag + 0.55) * 3.2));
                var xMask: f32 = smoothstep(-3.6, -2.2, bp.x) * (1.0 - smoothstep(0.4, 2.8, bp.x));
                var yMask: f32 = smoothstep(0.0, 0.55, bp.y) * (1.0 - smoothstep(2.6, 4.2, bp.y));
                var shimmer: f32 = 0.78 + 0.22 * noise2(vec2f(bp.x * 1.6 + 0.25 * cos(t), bp.y * 1.8 - 0.20 * sin(t)));
                beamAcc += shaft * xMask * yMask * shimmer * exp(-0.055 * bt) * 0.19;

                var lowM: f32 = exp(-sq((bp.y - 0.32) * 2.5)) * smoothstep(-3.6, -1.2, bp.x) * (1.0 - smoothstep(1.0, 3.4, bp.x));
                var mTex: f32 = fbm4(vec2f(bp.x * 0.9 + 0.30 * sin(t), wrapMod(bz + zScroll, PERIOD_Z) * 0.4 + 0.25 * cos(t)));
                mistAcc += lowM * mTex * exp(-0.050 * bt) * 0.16;
            }
        }
        outCol += vec3f(1.28, 0.92, 0.44) * sBoost * beamAcc * (0.35 + 0.65 * uniforms.mist);
        outCol += vec3f(0.88, 0.74, 0.48) * sBoost * mistAcc * (0.30 + 0.70 * uniforms.mist);
    }

    return outCol;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.time) * PERIOD_Z;
    var eye: vec3f = camera(t);
    var ray: vec3f = viewRay(uv, t);

    var waterT: f32 = 120.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        var wt: f32 = eye.y / (-ray.y);
        if (wt < 66.0) { waterT = wt; }
    }

    var archHit: vec4f = traceAqueduct(eye, ray, min(waterT + 0.05, 68.0), zScroll, t, false);
    var depth: f32 = archHit.w;
    var col: vec3f = archHit.rgb;
    if (waterT < archHit.w && waterT < 66.0) {
        depth = waterT;
        col = shadeWater(eye + ray * waterT, ray, t, zScroll);
    }

    col = applyAtmosphere(eye, ray, col, depth, t, zScroll);
    return vec4f(max(col, vec3f(0.0)), depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x, 1.0 - uv.y));
}

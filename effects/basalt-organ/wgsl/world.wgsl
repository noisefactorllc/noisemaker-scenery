// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    swell: f32,
    sunlight: f32,
    mist: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var skyTex: texture_2d<f32>;

const HEX_S: f32 = 0.72;
const HEX_RY: f32 = 1.24707658;
const PERIOD_Z: f32 = 7.48245949;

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
fn wrapMod2(p: vec2f, m: vec2f) -> vec2f { return p - m * floor(p / m); }

fn camera(t: f32) -> vec3f {
    var bob: f32 = 0.09 * uniforms.swell * sin(2.0 * t + 0.5);
    return vec3f(1.05 * (uniforms.travel - 0.5), 1.08 + 0.42 * (uniforms.altitude - 0.5) + bob, 2.2 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f, t: f32) -> vec3f {
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    film = turn(film, 0.018 * uniforms.swell * cos(t + 0.3));
    var yz: vec2f = turn(vec2f(film.y, 1.04), -(0.075 - 0.03 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.09 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn sampleSky(ray: vec3f) -> vec4f {
    var az: f32 = atan2(ray.x, max(0.01, ray.z));
    var el: f32 = asin(clamp(ray.y, -0.99, 0.99));
    var uv: vec2f = vec2f(az / 2.4 + 0.5, (el + 0.10) / 1.15);
    var px: vec2f = clamp(uv * vec2f(512.0, 256.0) - vec2f(0.5), vec2f(0.0), vec2f(510.999, 254.999));
    var i: vec2i = vec2i(floor(px));
    var f: vec2f = fract(px);
    return mix(mix(textureLoad(skyTex, i, 0), textureLoad(skyTex, i + vec2i(1, 0), 0), f.x),
               mix(textureLoad(skyTex, i + vec2i(0, 1), 0), textureLoad(skyTex, i + vec2i(1, 1), 0), f.x), f.y);
}

fn hexDist(q: vec2f) -> f32 {
    var a: vec2f = abs(q);
    return max(a.x, a.x * 0.5 + a.y * 0.8660254);
}

fn hexTile(p: vec2f) -> vec4f {
    var r: vec2f = vec2f(HEX_S, HEX_RY);
    var h: vec2f = r * 0.5;
    var a: vec2f = wrapMod2(p, r) - h;
    var b: vec2f = wrapMod2(p - h, r) - h;
    var gv: vec2f = select(b, a, dot(a, a) < dot(b, b));
    return vec4f(gv, p - gv);
}

fn cavernCenterX(z: f32) -> f32 {
    return 0.22 * sin(z * 0.085);
}

fn cavernChannelW(z: f32) -> f32 {
    return mix(2.50, 1.78, smoothstep(1.0, 31.5, z));
}

fn archHeightAt(ax: f32, z: f32) -> f32 {
    var span: f32 = mix(5.25, 2.08, smoothstep(1.0, 32.0, z));
    var crown: f32 = mix(5.65, 3.85, smoothstep(1.0, 32.0, z));
    var normX: f32 = sat(ax / max(0.5, span));
    var gothic: f32 = sqrt(max(0.0, 1.0 - normX * normX));
    var arch: f32 = 0.72 + (crown - 0.72) * pow(gothic, 0.82);
    arch += 0.36 * (1.0 - normX) * smoothstep(18.0, 33.4, z);
    return arch;
}

fn evalCavernSdf(p: vec3f, zScroll: f32) -> vec2f {
    var mouthEnd: f32 = 33.6;
    var pGrid: vec2f = vec2f(p.x, p.z + zScroll);
    var hx: vec4f = hexTile(pGrid);
    var gv: vec2f = hx.xy;
    var centerX: f32 = hx.z;
    var centerZ: f32 = hx.w - zScroll;

    var ix: f32 = floor(hx.z / (0.5 * HEX_S) + 0.5);
    var iz: f32 = wrapMod(floor(hx.w / (0.5 * HEX_RY) + 0.5), 12.0);
    var cid: f32 = hashCell(vec2f(ix, iz));
    var cid2: f32 = hashCell(vec2f(ix + 31.0, iz + 17.0));

    var cx: f32 = centerX - cavernCenterX(centerZ);
    var ax: f32 = abs(cx);
    var chanW: f32 = cavernChannelW(centerZ);

    var px: f32 = abs(p.x - cavernCenterX(p.z));
    var pChanW: f32 = cavernChannelW(p.z);
    var pArch: f32 = archHeightAt(px, p.z);
    var shellWall: f32 = (pChanW + 1.88) - px;
    var roofPad: f32 = mix(0.32, 0.02, smoothstep(26.0, 32.5, p.z));
    var shellRoof: f32 = (pArch + roofPad) - p.y;
    var shellSdf: f32 = max(min(shellWall, shellRoof), p.z - mouthEnd);

    var hd: f32 = hexDist(gv);
    var dBorder: f32 = 0.5 * HEX_S - hd;

    var colEndZ: f32 = mouthEnd - 0.10 - cid * 0.28;
    if (centerZ > mouthEnd) {
        return vec2f(shellSdf, dBorder);
    }

    var dWall: f32 = ax - chanW;
    var fixedTier: f32 = floor(max(0.0, (abs(centerX) - 2.10) / 0.36) + cid * 1.15);
    var shelfTop: f32 = 0.24 + fixedTier * 0.44 + (cid2 - 0.5) * 0.16;
    var wallRise: f32 = smoothstep(1.28, 1.98, dWall);
    var shoreRise: f32 = smoothstep(-0.24, 0.32, dWall);
    var colTop: f32 = mix(-1.45, mix(shelfTop, 7.6, wallRise), shoreRise);

    var archProfile: f32 = archHeightAt(ax, centerZ);
    var mouthTuck: f32 = 1.0 - smoothstep(26.5, 32.2, centerZ);
    var hangJitter: f32 = ((cid - 0.5) * 0.72 + (cid2 - 0.5) * 0.24) * mouthTuck;
    var ceilBot: f32 = max(0.85, archProfile - 0.02 + hangJitter);

    var cleaveY: f32 = abs(fract(p.y * 0.88 + cid2 * 4.0) - 0.5);
    var groove: f32 = (1.0 - smoothstep(0.012, 0.046, cleaveY)) * 0.011;
    var dHex: f32 = hd - (0.464 * HEX_S - groove);

    var dLo: vec2f = vec2f(dHex, p.y - colTop);
    var sLo: f32 = min(max(dLo.x, dLo.y), 0.0) + length(max(dLo, vec2f(0.0))) - 0.012;

    var dHi: vec2f = vec2f(dHex, ceilBot - p.y);
    var sHi: f32 = min(max(dHi.x, dHi.y), 0.0) + length(max(dHi, vec2f(0.0))) - 0.012;

    var prismSdf: f32 = max(min(sLo, sHi), p.z - colEndZ);
    return vec2f(min(prismSdf, shellSdf), dBorder);
}

fn traceCavern(eye: vec3f, ray: vec3f, maxDist: f32, zScroll: f32, isRefl: bool) -> f32 {
    var t: f32 = select(0.22, 0.16, isRefl);
    var lastT: f32 = t;
    var limit: f32 = min(maxDist, 37.5);
    var maxSteps: i32 = select(90, 28, isRefl);
    var xzLen: f32 = max(0.18, length(ray.xz));

    for (var k: i32 = 0; k < 90; k++) {
        if (k >= maxSteps || t > limit) { break; }
        var p: vec3f = eye + ray * t;
        if (p.z > 34.4 || p.y < -0.45) { return maxDist; }

        var px: f32 = abs(p.x - cavernCenterX(p.z));
        var chanW: f32 = cavernChannelW(p.z);
        var pArch: f32 = archHeightAt(px + 0.44, p.z);
        var airX: f32 = (chanW - 0.46) - px;
        var airY: f32 = (pArch - 0.68) - p.y;
        var dAir: f32 = min(airX, airY);
        if (dAir > 0.14 && p.z < 32.8) {
            lastT = t;
            t += min(max(0.18, dAir * 0.82), max(0.16, 33.0 - p.z));
            continue;
        }

        var res: vec2f = evalCavernSdf(p, zScroll);
        if (res.x < 0.008) {
            var lo: f32 = lastT;
            var hi: f32 = t;
            for (var b: i32 = 0; b < 3; b++) {
                var mid: f32 = 0.5 * (lo + hi);
                if (evalCavernSdf(eye + ray * mid, zScroll).x < 0.004) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = t;
        var cellStep: f32 = max(0.080, (res.y + 0.028) / xzLen);
        t += min(max(0.036, res.x * 0.90), cellStep);
    }

    var pEnd: vec3f = eye + ray * min(t, limit);
    if (pEnd.z < 33.6 && pEnd.y > -0.2) {
        var pxE: f32 = abs(pEnd.x - cavernCenterX(pEnd.z));
        if (pxE > cavernChannelW(pEnd.z) - 0.1 || pEnd.y > archHeightAt(pxE, pEnd.z) - 0.65) {
            return min(t, limit);
        }
    }
    return maxDist;
}

fn calcBasaltNormal(p: vec3f, zScroll: f32) -> vec3f {
    var e: f32 = 0.005;
    var k1: vec3f = vec3f(1.0, -1.0, -1.0);
    var k2: vec3f = vec3f(-1.0, -1.0, 1.0);
    var k3: vec3f = vec3f(-1.0, 1.0, -1.0);
    var k4: vec3f = vec3f(1.0, 1.0, 1.0);
    var n: vec3f = k1 * evalCavernSdf(p + k1 * e, zScroll).x
                 + k2 * evalCavernSdf(p + k2 * e, zScroll).x
                 + k3 * evalCavernSdf(p + k3 * e, zScroll).x
                 + k4 * evalCavernSdf(p + k4 * e, zScroll).x;
    return normalize(n + vec3f(1e-6));
}

fn shadeBasalt(p: vec3f, ray: vec3f, t: f32, zScroll: f32, isRefl: bool) -> vec3f {
    var pGrid: vec2f = vec2f(p.x, p.z + zScroll);
    var hx: vec4f = hexTile(pGrid);
    var gv: vec2f = hx.xy;
    var ix: f32 = floor(hx.z / (0.5 * HEX_S) + 0.5);
    var iz: f32 = wrapMod(floor(hx.w / (0.5 * HEX_RY) + 0.5), 12.0);
    var cid: f32 = hashCell(vec2f(ix, iz));
    var cid2: f32 = hashCell(vec2f(ix + 31.0, iz + 17.0));
    var cid3: f32 = hashCell(vec2f(ix - 19.0, iz + 53.0));
    var hd: f32 = hexDist(gv);
    var dHex: f32 = hd - 0.464 * HEX_S;

    var n: vec3f = select(calcBasaltNormal(p, zScroll), normalize(vec3f(-sign(p.x) * 0.65, -0.55, -0.5)), isRefl);

    var flatCap: f32 = smoothstep(0.62, 0.94, abs(n.y));
    var sideU: f32 = mix(gv.x * 1.65, gv.y * 1.65, smoothstep(0.62, 0.86, abs(n.x)));
    var sideUV: vec2f = vec2f(sideU + cid * 13.0, p.y + cid3 * 7.0);
    var capUV: vec2f = gv * 2.2 + vec2f(cid * 19.0, cid2 * 23.0);
    var rockUV: vec2f = mix(sideUV, capUV, flatCap);

    var broad: f32 = select(fbm4(rockUV * 2.2), 0.5, isRefl);
    var grain: f32 = select(fbm4(rockUV * 7.5 + vec2f(broad * 0.9)), noise2(rockUV * 6.0), isRefl);
    var micro: f32 = noise2(rockUV * 24.0 + vec2f(cid2 * 11.0, cid * 17.0));
    var flute: f32 = noise2(vec2f(sideU * 14.0 + cid * 9.0, p.y * 2.1 + cid3 * 5.0));

    if (!isRefl) {
        var bump: vec3f = normalize(vec3f((grain - 0.5) * 0.24 + (micro - 0.5) * 0.14, (flute - 0.5) * 0.20, (micro - 0.5) * 0.18 + (grain - 0.5) * 0.14));
        n = normalize(mix(n, bump, 0.22));
    }

    var slateDark: vec3f = vec3f(0.048, 0.064, 0.078);
    var slateLight: vec3f = vec3f(0.225, 0.252, 0.272);
    var microPit: f32 = 0.72 + 0.28 * smoothstep(0.18, 0.46, micro);
    var base: vec3f = mix(slateDark, slateLight, sat(0.24 + 0.44 * cid2 + 0.38 * (grain - 0.5))) * (0.50 + 0.94 * broad) * microPit;
    base *= (0.76 + 0.48 * flute * (1.0 - flatCap));

    base = mix(base, vec3f(0.235, 0.222, 0.198) * (0.74 + 0.48 * micro), flatCap * 0.36 * smoothstep(0.30, 2.0, p.y));

    var tideWet: f32 = 1.0 - smoothstep(0.12, 1.05, p.y + 0.12 * (broad - 0.5));
    var kelpBand: f32 = (1.0 - smoothstep(0.05, 0.46, p.y)) * smoothstep(0.30, 0.72, grain);
    base = mix(base, vec3f(0.135, 0.068, 0.064), kelpBand * 0.44);
    base *= (1.0 - 0.28 * tideWet);

    var av: vec2f = abs(gv);
    var vertRidge: f32 = min(abs(av.x - (av.x * 0.5 + av.y * 0.8660254)), av.x);
    var sideBevel: f32 = 1.0 - smoothstep(0.006, 0.036, vertRidge);
    var capRim: f32 = smoothstep(0.0, 0.044, 0.348 - hd);
    var capBevel: f32 = 1.0 - smoothstep(0.004, 0.030, abs(dHex - 0.004));
    var crevice: f32 = mix(0.84 + 0.16 * smoothstep(0.0, 0.026, vertRidge), 0.36 + 0.64 * capRim, flatCap);
    var bevelEdge: f32 = mix(sideBevel, capBevel, flatCap) * (0.55 + 0.45 * micro);
    var cleaveY: f32 = abs(fract(p.y * 0.88 + cid2 * 4.0 + (broad - 0.5) * 0.09) - 0.5);
    var jointAO: f32 = 0.56 + 0.44 * smoothstep(0.012, 0.064, cleaveY);
    var ao: f32 = crevice * jointAO * (0.54 + 0.46 * smoothstep(0.0, 2.5, 4.6 - abs(p.x)));

    var sunBoost: f32 = 0.56 + 0.64 * uniforms.sunlight;
    var mouthPos: vec3f = vec3f(cavernCenterX(33.6) - 0.35, 2.2, 34.4);
    var toMouth: vec3f = mouthPos - p;
    var mouthDist: f32 = length(toMouth);
    var lDir: vec3f = toMouth / max(0.01, mouthDist);
    var mouthAtten: f32 = exp(-0.056 * mouthDist) + 0.16 / (1.0 + 0.0035 * mouthDist * mouthDist);
    var innerVis: f32 = 1.0 - smoothstep(1.8, 5.4, abs(p.x - cavernCenterX(p.z)));
    var nDotL: f32 = sat(dot(n, lDir));
    var wrapL: f32 = sat(dot(n, lDir) * 0.58 + 0.42);
    var goldLight: vec3f = vec3f(2.35, 1.62, 0.88) * sunBoost * mouthAtten * (0.35 + 0.65 * innerVis);

    var waterProx: f32 = exp(-0.20 * max(0.0, p.y));
    var ceilBounce: f32 = sat(-n.y) * 0.84 + (1.0 - abs(n.y)) * 0.42;
    var waterLight: vec3f = vec3f(0.13, 0.44, 0.42) * (0.52 + 0.48 * sunBoost) * (0.36 + 0.64 * waterProx) * ceilBounce * (0.50 + 0.50 * innerVis);

    var skyFillDir: vec3f = normalize(vec3f(-sign(p.x) * 0.36, 0.52, -0.78));
    var frontRelief: f32 = 0.44 + 0.92 * sat(dot(n, skyFillDir));
    var ambCool: vec3f = vec3f(0.28, 0.36, 0.44) * (0.58 + 0.42 * sat(n.y * 0.5 + 0.5)) * frontRelief;
    var frontFill: f32 = 0.44 * sat(-n.z) * (0.45 + 0.55 * innerVis) + 0.24 * sat(abs(n.x));

    var refl: vec3f = reflect(ray, n);
    var stoneRough: f32 = (0.42 + 0.58 * grain) * (0.62 + 0.38 * micro);
    var wet: f32 = sat(0.14 + 0.72 * tideWet + 0.16 * smoothstep(0.55, 0.88, micro));
    var spec: f32 = pow(sat(dot(refl, lDir)), mix(24.0, 56.0, wet)) * stoneRough;
    var fres: f32 = sq(sq(1.0 - sat(dot(n, -ray)))) * stoneRough;

    var col: vec3f = base * ao * (ambCool * (1.0 + frontFill) + waterLight + goldLight * (0.14 + 0.86 * nDotL + 0.16 * wrapL));
    col += goldLight * (spec * (0.18 + 0.46 * wet) + fres * (0.16 + 0.30 * wet) + bevelEdge * 0.24 * (0.32 + 0.68 * wrapL)) * (0.45 + 0.55 * ao);
    col += vec3f(0.18, 0.29, 0.36) * bevelEdge * 0.22 * (0.5 + 0.5 * ao);
    col += vec3f(0.11, 0.38, 0.36) * fres * tideWet * 0.28;

    var sprayRim: f32 = (1.0 - smoothstep(0.02, 0.20, p.y)) * smoothstep(0.58, 0.88, grain * 0.6 + micro * 0.4);
    col += vec3f(0.52, 0.68, 0.66) * sprayRim * (0.24 + 0.38 * uniforms.swell) * (0.42 + 0.58 * mouthAtten);

    return col;
}

fn waveHeight(p: vec2f, t: f32) -> f32 {
    var sAmp: f32 = 0.46 + 0.72 * uniforms.swell;
    var w1: f32 = sin(p.y * 0.96 + p.x * 0.28 + 2.0 * t) * 0.080;
    var w2: f32 = sin(p.y * 1.65 - p.x * 0.70 + 3.0 * t + 1.2) * 0.044;
    var w3: f32 = sin(p.y * 2.85 + p.x * 1.45 + 4.0 * t + 2.5) * 0.020;
    var w4: f32 = cos(p.y * 0.58 - p.x * 0.95 + t + 0.7) * 0.036;
    return (w1 + w2 + w3 + w4) * sAmp;
}

fn waterNormal(p: vec2f, t: f32) -> vec3f {
    var sAmp: f32 = 0.46 + 0.72 * uniforms.swell;
    var dHx: f32 = (cos(p.y * 0.96 + p.x * 0.28 + 2.0 * t) * 0.080 * 0.28
                  - cos(p.y * 1.65 - p.x * 0.70 + 3.0 * t + 1.2) * 0.044 * 0.70
                  + cos(p.y * 2.85 + p.x * 1.45 + 4.0 * t + 2.5) * 0.020 * 1.45
                  + sin(p.y * 0.58 - p.x * 0.95 + t + 0.7) * 0.036 * 0.95) * sAmp;
    var dHz: f32 = (cos(p.y * 0.96 + p.x * 0.28 + 2.0 * t) * 0.080 * 0.96
                  + cos(p.y * 1.65 - p.x * 0.70 + 3.0 * t + 1.2) * 0.044 * 1.65
                  + cos(p.y * 2.85 + p.x * 1.45 + 4.0 * t + 2.5) * 0.020 * 2.85
                  - sin(p.y * 0.58 - p.x * 0.95 + t + 0.7) * 0.036 * 0.58) * sAmp;

    var adv: vec2f = vec2f(0.32 * sin(t), 0.44 * cos(t));
    var c1: f32 = fbm4(p * vec2f(2.8, 4.5) + adv);
    var c2: f32 = noise2(p * vec2f(10.5, 17.5) - adv * 1.4 + vec2f(c1 * 1.5));
    var c3: f32 = noise2(p * vec2f(24.0, 34.0) + adv * 2.1) * (1.0 - smoothstep(4.0, 15.0, p.y));
    var ripX: f32 = (c1 - 0.5) * 0.16 + (c2 - 0.5) * 0.13 + (c3 - 0.5) * 0.09;
    var ripZ: f32 = (c2 - 0.5) * 0.26 + (c1 - 0.5) * 0.14 + (c3 - 0.5) * 0.11;

    return normalize(vec3f(-(dHx * 1.45 + ripX * (0.65 + 0.55 * uniforms.swell)), 1.0, -(dHz * 1.55 + ripZ * (0.65 + 0.55 * uniforms.swell))));
}

fn shadeWater(p: vec3f, ray: vec3f, t: f32, zScroll: f32) -> vec3f {
    var wh: f32 = waveHeight(p.xz, t);
    var wn: vec3f = waterNormal(p.xz, t);
    var bounce: vec3f = reflect(ray, wn);
    bounce.y = max(0.014, bounce.y);
    bounce = normalize(bounce);

    var reflT: f32 = traceCavern(p + vec3f(0.0, 0.02, 0.0), bounce, 37.5, zScroll, true);
    var skyRefl: vec3f = sampleSky(bounce).rgb;
    var reflCol: vec3f = skyRefl;
    if (reflT < 35.5) {
        var rp: vec3f = p + bounce * reflT;
        var cCol: vec3f = shadeBasalt(rp, bounce, t, zScroll, true);
        var rFog: f32 = 1.0 - exp(-max(0.0, reflT - 3.0) * (0.016 + 0.022 * uniforms.mist));
        reflCol = mix(cCol, vec3f(0.28, 0.34, 0.32) * (0.50 + 0.50 * uniforms.sunlight), rFog);
    }

    var sunBoost: f32 = 0.56 + 0.64 * uniforms.sunlight;
    var sunDir: vec3f = normalize(vec3f(-0.04, 0.14, 0.99));
    var glint: f32 = pow(sat(dot(bounce, sunDir)), 64.0) * 0.58 + pow(sat(dot(bounce, sunDir)), 240.0) * 1.25;
    var archMask: f32 = (1.0 - smoothstep(1.0, 3.2, abs(p.x - cavernCenterX(p.z))));
    reflCol += vec3f(1.55, 1.12, 0.62) * sunBoost * glint * archMask;

    var nDotV: f32 = sat(dot(wn, -ray));
    var fres: f32 = mix(0.06, 0.78, pow(1.0 - nDotV, 3.4));
    var crest: f32 = smoothstep(-0.03, 0.10, wh + wn.z * 0.14);
    var mouthDepth: f32 = exp(-0.034 * max(0.0, 33.0 - p.z));
    var deepSea: vec3f = vec3f(0.006, 0.042, 0.048);
    var emeraldBody: vec3f = vec3f(0.024, 0.175, 0.155) * (0.58 + 0.52 * sunBoost);
    var sssGlow: vec3f = vec3f(0.052, 0.35, 0.26) * sunBoost * crest * (0.42 + 0.58 * archMask) * (0.45 + 0.55 * mouthDepth);
    var waterBody: vec3f = mix(deepSea, emeraldBody, 0.32 + 0.68 * mouthDepth * archMask) + sssGlow;

    var col: vec3f = mix(waterBody, reflCol, fres);

    var cx: f32 = abs(p.x - cavernCenterX(p.z));
    var chanW: f32 = cavernChannelW(p.z);
    var shoreDist: f32 = chanW - cx;
    var foamAdv: vec2f = vec2f(0.35 * sin(t), 0.42 * cos(t));
    var fNoise: f32 = fbm4(p.xz * vec2f(4.6, 4.2) + foamAdv);
    var fFine: f32 = noise2(p.xz * vec2f(15.0, 13.0) - foamAdv * 1.6 + vec2f(fNoise * 2.2));
    var shoreZone: f32 = 1.0 - smoothstep(-0.08, 0.46, shoreDist + (fNoise - 0.5) * 0.34);
    var lace: f32 = smoothstep(0.58, 0.86, fNoise * 0.52 + fFine * 0.58 + shoreZone * 0.22);
    var foamMask: f32 = sat(shoreZone * lace * 0.78 + smoothstep(0.80, 0.96, fNoise * 0.52 + fFine * 0.48 + crest * 0.28) * 0.24 * uniforms.swell);
    var foamCol: vec3f = mix(vec3f(0.28, 0.44, 0.44), vec3f(0.92, 0.84, 0.68) * (0.65 + 0.35 * sunBoost), 0.30 + 0.45 * archMask);
    col = mix(col, foamCol, foamMask * 0.72);

    return col;
}

fn applyAtmosphere(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32) -> vec3f {
    var sunBoost: f32 = 0.56 + 0.64 * uniforms.sunlight;
    var d: f32 = max(0.0, min(depth, 42.0) - 3.0);
    var tau: f32 = d * (0.007 + 0.019 * uniforms.mist);

    var sunDir: vec3f = normalize(vec3f(-0.04, 0.11, 0.99));
    var sunAlign: f32 = sat(dot(ray, sunDir));
    var mistCool: vec3f = vec3f(0.09, 0.15, 0.17);
    var mistGold: vec3f = vec3f(0.95, 0.72, 0.42) * sunBoost;
    var fogCol: vec3f = mix(mistCool, mistGold, pow(sunAlign, 2.4) * (0.40 + 0.60 * smoothstep(8.0, 32.0, depth)));
    var outCol: vec3f = mix(col, fogCol, 1.0 - exp(-tau));

    if (ray.z > 0.25) {
        var beamAcc: f32 = 0.0;
        for (var s: i32 = 0; s < 3; s++) {
            var fs: f32 = f32(s);
            var zPlane: f32 = 17.5 + fs * 4.6;
            var bt: f32 = (zPlane - eye.z) / max(0.14, ray.z);
            if (bt > 1.5 && bt < depth) {
                var bp: vec2f = eye.xy + ray.xy * bt;
                var diag: f32 = (bp.x - 1.25) * 0.72 + (bp.y - 2.35) * 0.69;
                var shaft: f32 = exp(-sq((diag + 0.48 - fs * 0.22) * 5.2))
                               + 0.78 * exp(-sq((diag - 0.02 - fs * 0.18) * 6.4))
                               + 0.58 * exp(-sq((diag - 0.52 - fs * 0.14) * 7.2));
                var yMask: f32 = smoothstep(0.05, 0.75, bp.y) * (1.0 - smoothstep(2.5, 3.8, bp.y));
                var xMask: f32 = smoothstep(-0.6, 0.40, bp.x) * (1.0 - smoothstep(1.85, 2.9, bp.x));
                var shimmer: f32 = 0.76 + 0.24 * noise2(vec2f(bp.x * 2.2 + 0.25 * cos(t), bp.y * 2.2 - 0.20 * sin(t)));
                beamAcc += shaft * yMask * xMask * shimmer * (0.30 + 0.10 * fs);
            }
        }
        outCol += vec3f(1.25, 0.86, 0.40) * sunBoost * beamAcc * (0.28 + 0.54 * uniforms.mist);
    }

    return outCol;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.time) * PERIOD_Z;
    var eye: vec3f = camera(t);
    var ray: vec3f = viewRay(uv, t);

    var waterT: f32 = 120.0;
    if (ray.y < -0.001 && eye.y > 0.05) {
        var wt: f32 = eye.y / (-ray.y);
        if (wt < 40.0) {
            for (var w: i32 = 0; w < 2; w++) {
                var wp: vec3f = eye + ray * wt;
                var dh: f32 = wp.y - waveHeight(wp.xz, t);
                wt = max(0.1, wt + dh / max(0.08, -ray.y));
            }
            waterT = wt;
        }
    }

    var caveT: f32 = traceCavern(eye, ray, min(waterT + 0.15, 38.0), zScroll, false);

    var depth: f32 = 80.0;
    var col: vec3f = vec3f(0.0);
    if (caveT < waterT && caveT < 36.5) {
        depth = caveT;
        col = shadeBasalt(eye + ray * caveT, ray, t, zScroll, false);
    } else if (waterT < 38.0) {
        depth = waterT;
        col = shadeWater(eye + ray * waterT, ray, t, zScroll);
    } else {
        depth = 80.0;
        col = sampleSky(ray).rgb;
    }

    col = applyAtmosphere(eye, ray, col, depth, t);
    return vec4f(max(col, vec3f(0.0)), depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x, 1.0 - uv.y));
}

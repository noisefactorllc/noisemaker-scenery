// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    milkyway: f32,
    stars: f32,
    airglow: f32,
    ripples: f32,
    moonlight: f32,
    _pad0: f32,
};

@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 32.0;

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

fn heroCrestX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 2.35 * sin(a) + 0.78 * cos(2.0 * a + 0.55);
}

fn knifeProfile(d : f32, wLeft : f32, wRight : f32) -> f32 {
    let s = select(d / wRight, -d / wLeft, d < 0.0);
    let sSmooth = sqrt(s * s + 0.0036) - 0.06;
    return exp(-sSmooth * sSmooth * 0.45 - sSmooth * 0.62);
}

fn duneHeight(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let a = pzLin * (TAU / PERIOD_Z);

    let cx = heroCrestX(pzLin);
    let crestAmp = 2.65 + 0.52 * sin(a + 0.9) + 0.26 * cos(2.0 * a - 0.4);
    let hHero = crestAmp * knifeProfile(xz.x - cx, 5.4, 2.35);

    let leftCrest = -9.5 + 2.6 * cos(a + 0.4) + 1.1 * sin(2.0 * a - 0.7);
    let hLeft = (2.10 + 0.45 * cos(a - 0.5)) * knifeProfile(xz.x - leftCrest, 4.8, 2.5);

    let rightCrest = 10.2 + 2.8 * sin(a - 0.8) - 0.95 * cos(2.0 * a + 0.3);
    let hRight = (2.25 + 0.48 * sin(a + 1.4)) * knifeProfile(xz.x - rightCrest, 5.0, 2.4);

    let outerWave = abs(sin(xz.x * 0.14 + 0.85 * sin(a) + 0.45 * cos(xz.x * 0.06 - a)));
    let outerMask = smoothstep(7.5, 19.0, abs(xz.x - cx));
    let hOuter = (1.0 - pow(max(1e-4, outerWave), 0.68)) * 1.95 * outerMask;

    let baseUndul = 0.24 * sin(a + xz.x * 0.11) + 0.12 * cos(2.0 * a - xz.x * 0.18);
    return max(max(hHero, max(hLeft, hRight)), hOuter) + baseUndul;
}

fn evalStarlightSky(rd : vec3f, t : f32) -> vec3f {
    let mwBoost = sat(uniforms.milkyway);
    let stBoost = sat(uniforms.stars);
    let agBoost = sat(uniforms.airglow);
    let up = sat(rd.y);
    let az = atan2(rd.x, max(rd.z, 0.001));

    let zenCol = vec3f(0.008, 0.015, 0.032);
    let midCol = vec3f(0.018, 0.031, 0.056);
    let glowLeft = vec3f(0.052, 0.082, 0.068);
    let glowRight = vec3f(0.098, 0.074, 0.044);
    let horAirglow = mix(glowLeft, glowRight, smoothstep(-0.42, 0.46, az)) * (0.38 + 0.68 * agBoost);

    var sky = mix(horAirglow, midCol, smoothstep(0.0, 0.20, up));
    sky = mix(sky, zenCol, smoothstep(0.16, 0.66, up));

    let sPos = vec2f(az, up);
    let gCenter = vec2f(0.06, 0.26);
    let rel = sPos - gCenter;
    let ang = 0.74;
    let ca = cos(ang);
    let sa = sin(ang);
    let g = vec2f(rel.x * ca - rel.y * sa, rel.x * sa + rel.y * ca);

    if (mwBoost > 0.01 && rd.y > -0.01) {
        let bandEnv = exp(-sq(g.y * 3.4)) * smoothstep(0.004, 0.09, up);
        let innerEnv = exp(-sq(g.y * 6.8)) * smoothstep(0.008, 0.10, up);
        let coreEnv = exp(-sq(g.y * 8.4) - sq((g.x - 0.10) * 2.5)) * smoothstep(0.01, 0.11, up);

        let w1 = fbm4(g * vec2f(2.8, 4.6) + vec2f(1.4, -0.7));
        let w2 = fbm4(g * vec2f(6.4, 9.8) + vec2f(w1 * 1.4, -w1 * 1.1));
        let w3 = fbm4(g * vec2f(14.0, 19.5) + vec2f(w2 * 1.2, w1 * 0.9));
        let riftW = fbm4(g * vec2f(4.8, 8.6) + vec2f(-2.1, 1.4) + vec2f(w1 * 0.85, -w2 * 0.45));
        let riftFine = fbm4(g * vec2f(12.5, 18.0) + vec2f(riftW * 1.3, -w1 * 0.9));

        let softCloud = 0.42 + 0.58 * (w1 * 0.45 + w2 * 0.35 + w3 * 0.20);
        let coreCloud = 0.36 + 0.64 * (w2 * 0.52 + w3 * 0.48);

        let riftCenter = (riftW - 0.5) * 0.14;
        let riftMain = exp(-sq((g.y - riftCenter) * 16.5)) * smoothstep(0.24, 0.64, riftW * 0.58 + riftFine * 0.42);
        let riftBranch = exp(-sq((g.y + 0.082 - (riftFine - 0.5) * 0.085) * 22.0)) * smoothstep(0.36, 0.74, riftFine) * 0.68;
        let riftFilament = exp(-sq((g.y - 0.068 + (w3 - 0.5) * 0.07) * 26.0)) * smoothstep(0.46, 0.80, w3) * 0.52;
        let dustAbsorb = sat(riftMain * 0.90 + riftBranch * 0.72 + riftFilament);
        let dustMask = 1.0 - dustAbsorb;

        let outerSapphire = vec3f(0.085, 0.145, 0.295) * bandEnv * softCloud;
        let milkyHaze = vec3f(0.24, 0.27, 0.38) * innerEnv * (0.45 + 0.55 * w2);
        let warmBulge = vec3f(0.78, 0.50, 0.28) * coreEnv * coreCloud;
        let amberEdge = vec3f(0.42, 0.23, 0.12) * innerEnv * dustAbsorb * smoothstep(0.32, 0.72, w2) * 0.55;
        let roseNebula = vec3f(0.48, 0.24, 0.54) * exp(-sq((g.x + 0.10) * 4.2) - sq((g.y + 0.02) * 9.5)) * (0.40 + 0.60 * w3);

        let mwCol = (outerSapphire * 0.72 + milkyHaze * 0.62 + warmBulge * 0.96 + roseNebula * 0.46) * dustMask + amberEdge;
        sky += mwCol * mwBoost * 0.92;
    }

    if (stBoost > 0.01 && rd.y > 0.01) {
        let hFade = smoothstep(0.01, 0.08, up);
        let galCore = exp(-sq(g.y * 5.2)) * mwBoost;
        let elev = asin(up);
        let cosEl = max(0.22, cos(elev));
        let sph = vec2f(az * cosEl, elev);

        let stUVM = sph * 210.0 + vec2f(4.7, -2.3);
        let cM = floor(stUVM);
        let fM = fract(stUVM) - vec2f(0.5);
        let hM = hash21(cM + vec2f(91.0, 23.0));
        if (hM > 0.84 - galCore * 0.38) {
            let jM = (vec2f(hash21(cM + vec2f(1.9)), hash21(cM + vec2f(7.3))) - vec2f(0.5)) * 0.70;
            let ddM = fM - jM;
            let dM = exp(-dot(ddM, ddM) * 480.0);
            let bM = 0.28 + 0.72 * hash21(cM + vec2f(31.0, 67.0));
            let sColM = mix(vec3f(0.76, 0.86, 1.0), vec3f(1.0, 0.90, 0.76), hash21(cM + vec2f(13.0, 41.0)));
            sky += sColM * dM * bM * stBoost * hFade * (0.38 + 0.85 * galCore);
        }

        let stUV0 = sph * 124.0 + vec2f(3.1, -1.9);
        let c0 = floor(stUV0);
        let f0 = fract(stUV0) - vec2f(0.5);
        let h0 = hash21(c0 + vec2f(37.0, 73.0));
        if (h0 > 0.87 - galCore * 0.26) {
            let j0 = (vec2f(hash21(c0 + vec2f(2.3)), hash21(c0 + vec2f(6.7))) - vec2f(0.5)) * 0.70;
            let dd0 = f0 - j0;
            let d0 = exp(-dot(dd0, dd0) * 450.0);
            let b0 = 0.38 + 0.62 * hash21(c0 + vec2f(17.0, 41.0));
            let sCol0 = mix(vec3f(0.72, 0.84, 1.0), vec3f(1.0, 0.88, 0.72), hash21(c0 + vec2f(5.0, 29.0)));
            sky += sCol0 * d0 * b0 * stBoost * hFade * (0.55 + 0.85 * galCore);
        }

        let stUV1 = sph * 62.0;
        let c1 = floor(stUV1);
        let f1 = fract(stUV1) - vec2f(0.5);
        let h1 = hash21(c1 + vec2f(11.0, 29.0));
        if (h1 > 0.89 - galCore * 0.14) {
            let j1 = (vec2f(hash21(c1 + vec2f(3.7)), hash21(c1 + vec2f(9.1))) - vec2f(0.5)) * 0.66;
            let dd1 = f1 - j1;
            let d1 = exp(-dot(dd1, dd1) * 420.0);
            let tw1 = 0.72 + 0.28 * sin(2.0 * t + h1 * 55.0);
            let tintH = hash21(c1 + vec2f(51.0, 17.0));
            let sCol1 = mix(vec3f(0.72, 0.84, 1.0), vec3f(1.0, 0.86, 0.68), tintH);
            sky += sCol1 * d1 * tw1 * stBoost * hFade * 0.92;
        }

        let stUV2 = sph * 28.0 + vec2f(7.3, -3.1);
        let c2 = floor(stUV2);
        let f2 = fract(stUV2) - vec2f(0.5);
        let h2 = hash21(c2 + vec2f(71.0, 13.0));
        if (h2 > 0.946) {
            let j2 = (vec2f(hash21(c2 + vec2f(5.2)), hash21(c2 + vec2f(8.6))) - vec2f(0.5)) * 0.60;
            let dd2 = f2 - j2;
            let d2 = exp(-dot(dd2, dd2) * 340.0);
            let tw2 = 0.76 + 0.24 * cos(t + h2 * 40.0);
            let tintH2 = hash21(c2 + vec2f(19.0, 83.0));
            let sCol2 = mix(vec3f(0.78, 0.88, 1.0), vec3f(1.0, 0.78, 0.52), tintH2);
            sky += sCol2 * d2 * tw2 * stBoost * smoothstep(0.02, 0.11, up) * 1.25;
        }
    }

    return sky;
}

fn traceDunes(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32) -> f32 {
    if (ray.y > 0.24) { return maxDist; }
    var tm = 0.24;
    var lastT = tm;
    for (var i : i32 = 0; i < 144; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        if (p.y > 4.2 && ray.y > 0.0) { return maxDist; }
        let h = duneHeight(p.xz, zScroll);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 6; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= duneHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        let clearance = p.y - h;
        tm += max(0.025, clearance * 0.44 + 0.0065 * tm);
    }
    if (ray.y < 0.008) {
        return min(maxDist - 0.1, max(tm, (0.2 - eye.y) / min(-0.004, ray.y)));
    }
    return maxDist;
}

fn evalDuneShadow(p : vec3f, moonDir : vec3f, zScroll : f32) -> f32 {
    var sh = 1.0;
    var st = 0.55;
    for (var i : i32 = 0; i < 6; i = i + 1) {
        let sp = p + moonDir * st;
        let h = duneHeight(sp.xz, zScroll);
        let diff = sp.y - h;
        sh = min(sh, smoothstep(-0.08, 0.35 + 0.05 * st, diff));
        st += 0.85 + 0.35 * f32(i);
    }
    return sh;
}

fn shadeDuneSand(p : vec3f, eye : vec3f, ray : vec3f, zScroll : f32, moonDir : vec3f) -> vec3f {
    let pzLin = p.z + zScroll;
    let ripAmt = sat(uniforms.ripples);
    let mBoost = 0.45 + 0.85 * sat(uniforms.moonlight);
    let mwBoost = sat(uniforms.milkyway);
    let dist = length(p - eye);
    let distAtten = exp(-dist * 0.038);

    let e = 0.045;
    let hL = duneHeight(p.xz - vec2f(e, 0.0), zScroll);
    let hR = duneHeight(p.xz + vec2f(e, 0.0), zScroll);
    let hD = duneHeight(p.xz - vec2f(0.0, e), zScroll);
    let hU = duneHeight(p.xz + vec2f(0.0, e), zScroll);
    let nBase = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    let cx = heroCrestX(pzLin);
    let slopeDot = dot(nBase, moonDir);
    let windward = smoothstep(0.04, 0.34, slopeDot);
    let slipFace = 1.0 - smoothstep(-0.32, -0.02, nBase.x);
    let ripMod = 0.62 + 0.52 * noise2Z(vec2f(p.x * 0.85, pzLin * 0.625), 20.0);
    let ripWarp = noise2Z(vec2f(p.x * 1.45, pzLin * 1.125), 36.0) * 3.8 + noise2Z(vec2f(p.x * 3.8, pzLin * 2.75), 88.0) * 1.1;
    let slopeShear = nBase.x * 5.2;
    let ph1 = p.x * 23.5 + pzLin * (92.0 * TAU / PERIOD_Z) + ripWarp + slopeShear;
    let ph2 = p.x * 41.0 + pzLin * (152.0 * TAU / PERIOD_Z) - ripWarp * 0.7;
    let ripWave = sin(ph1) + 0.34 * sin(2.0 * ph1 + 0.45) + 0.24 * sin(ph2);
    let ripDeriv = cos(ph1) + 0.68 * cos(2.0 * ph1 + 0.45) + 0.42 * cos(ph2);
    let fineGrain = noise2Z(vec2f(p.x * 46.0, pzLin * 40.0), 1280.0);
    let microGrain = hash21(floor(vec2f(p.x * 165.0 + sin(pzLin * (6.0 * TAU / PERIOD_Z)) * 11.0, wrapMod(pzLin, PERIOD_Z) * 165.0 + cos(p.x * 4.3) * 9.0)));

    let ripMask = windward * ripAmt * ripMod * distAtten;
    let fineFade = exp(-dist * 0.085);
    let n = normalize(nBase + vec3f(
        ripDeriv * 0.16 * ripMask + (fineGrain - 0.5) * 0.08 * fineFade,
        0.0,
        ripDeriv * 0.24 * ripMask + (microGrain - 0.5) * 0.05 * fineFade
    ));

    let troughAO = 1.0 - sat((-ripWave) * 0.18 * ripMask);
    let sandCool = vec3f(0.30, 0.29, 0.35);
    let sandWarm = vec3f(0.41, 0.31, 0.25);
    var sandBase = mix(sandCool, sandWarm, smoothstep(-3.0, 12.0, p.x - cx) * 0.65);
    sandBase *= troughAO * (0.92 + 0.12 * (fineGrain - 0.5) * fineFade);

    let sh = evalDuneShadow(p, moonDir, zScroll);
    let ndl = sat(dot(n, moonDir));
    let ripSelfSh = smoothstep(-0.35, 0.55, ripWave + 0.35);
    let effLight = ndl * sh * mix(1.0, 0.72 + 0.34 * ripSelfSh, ripMask * 0.75);
    let hVec = normalize(moonDir - ray);
    let crestSpec = pow(sat(dot(n, hVec)), 28.0) * sh * 0.18;
    let sparkle = pow(max(1e-4, microGrain), 30.0) * smoothstep(0.18, 0.58, ndl) * sh * fineFade * 0.24;

    let inShadow = 1.0 - sat(effLight * 2.2);
    let deepShadowBlue = vec3f(0.014, 0.028, 0.068);
    let skyBounce = mix(deepShadowBlue, vec3f(0.056, 0.074, 0.122), sat(n.y * 0.5 + 0.5));
    let shadowTint = mix(skyBounce, deepShadowBlue * 0.85, slipFace * 0.45 * inShadow);
    let mwFill = vec3f(0.048, 0.042, 0.040) * mwBoost * sat(n.y * 0.6 + 0.4) * (0.55 + 0.45 * (1.0 - inShadow));
    let moonLit = vec3f(0.96, 0.97, 1.08) * effLight * mBoost * 0.94;
    return sandBase * (shadowTint + mwFill + moonLit) + vec3f(0.86, 0.90, 1.0) * (crestSpec + sparkle) * mBoost;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.drift) - 0.5) * 2.2 + 0.20 * sin(t);
    let spineX = heroCrestX(zScroll + 2.5);
    let baseH = duneHeight(vec2f(spineX - 1.2 + swayX, 0.0), zScroll);
    let eye = vec3f(spineX - 1.2 + swayX, baseH + 1.48 + (sat(uniforms.altitude) - 0.5) * 1.15 + 0.04 * cos(2.0 * t), 0.0);
    let lookAt = vec3f(heroCrestX(zScroll + 14.0) + swayX * 0.25, baseH + 2.45 + (sat(uniforms.altitude) - 0.5) * 0.35, 16.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.78 + right * uv.x + up * uv.y);

    let moonDir = normalize(vec3f(-0.76, 0.32, 0.56));

    let maxDist = 116.0;
    let skyCol = evalStarlightSky(ray, t);
    var col = skyCol;
    var bestT = maxDist;

    let dT = traceDunes(eye, ray, maxDist, zScroll);
    if (dT < maxDist) {
        bestT = dT;
        col = shadeDuneSand(eye + ray * dT, eye, ray, zScroll, moonDir);
    }

    if (bestT < maxDist) {
        let fog = 1.0 - exp(-max(0.0, bestT - 16.0) * 0.015);
        let farDissolve = smoothstep(54.0, 110.0, bestT);
        let targetCol = mix(vec3f(0.032, 0.044, 0.052), skyCol, sat(0.45 + 0.55 * farDissolve));
        col = mix(col, targetCol, sat(max(fog * 0.58, farDissolve)));
    }

    return vec4f(max(col, vec3f(0.0)), 1.0);
}

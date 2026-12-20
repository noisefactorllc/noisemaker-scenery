// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    surge: f32,
    altitude: f32,
    sunrays: f32,
    kelpGlow: f32,
    clarity: f32,
    school: f32,
    plankton: f32,
    _pad0: f32,
};
@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const PERIOD_Z : f32 = 24.0;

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

fn evalCaustics(xz : vec2f, t : f32) -> f32 {
    let a1 = vec2f(0.42 * cos(t), 0.36 * sin(t));
    let a2 = vec2f(-0.34 * sin(t), 0.44 * cos(t));
    let n1 = noise2Z(vec2f(xz.x * 0.75 + a1.x, xz.y * 0.75 + a1.y), 18.0);
    let n2 = noise2Z(vec2f(xz.x * 1.25 + a2.x, xz.y * 1.25 + a2.y), 30.0);
    let r1 = pow(1.0 - sat(abs(n1 - 0.5) * 2.2), 3.6);
    let r2 = pow(1.0 - sat(abs(n2 - 0.5) * 2.2), 4.0);
    return sat(r1 * 0.65 + r2 * 0.75);
}

fn reefCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.65 * sin(a) - 0.25 * cos(2.0 * a + 0.5);
}

fn evalReefHeight(xz : vec2f, zScroll : f32) -> f32 {
    let pzLin = xz.y + zScroll;
    let lx = abs(xz.x - reefCenterX(pzLin));
    let canyon = smoothstep(1.15, 3.65, lx) * 1.95 + smoothstep(3.4, 7.8, lx) * 1.45;
    let boulderMacro = (noise2Z(vec2f(xz.x * 0.5, pzLin * 0.5), 12.0) - 0.38) * 1.05 * smoothstep(0.4, 1.9, lx);
    let boulderMid = (noise2Z(vec2f(xz.x * 1.5, pzLin * 1.5), 36.0) - 0.45) * 0.48;
    let crag = (noise2Z(vec2f(xz.x * 3.5, pzLin * 3.5), 84.0) - 0.5) * 0.22;
    return -0.68 + canyon + boulderMacro + boulderMid + crag;
}

fn evalOceanBackdrop(eye : vec3f, ray : vec3f, t : f32, zScroll : f32) -> vec3f {
    let sr = 0.50 + 0.85 * sat(uniforms.sunrays);
    let clar = sat(uniforms.clarity);

    let deepCol = mix(vec3f(0.008, 0.068, 0.095), vec3f(0.015, 0.115, 0.145), clar);
    let midCol = mix(vec3f(0.032, 0.215, 0.245), vec3f(0.055, 0.345, 0.370), clar);
    let zenCol = vec3f(0.24, 0.68, 0.68) * sr;
    var col = mix(deepCol, midCol, smoothstep(-0.35, 0.12, ray.y));
    col = mix(col, zenCol, smoothstep(0.08, 0.65, ray.y));

    if (ray.y > 0.03) {
        let st = (9.4 - eye.y) / ray.y;
        if (st > 0.0 && st < 72.0) {
            let sp = eye + ray * st;
            let wUV = vec2f(sp.x * 0.5, (sp.z + zScroll) * 0.5);
            let wave1 = noise2Z(wUV + vec2f(0.35 * cos(t), 0.35 * sin(t)), 12.0);
            let wave2 = noise2Z(wUV * 2.0 - vec2f(0.42 * sin(t), 0.32 * cos(t)), 24.0);
            let ripple = smoothstep(0.24, 0.78, wave1 * 0.55 + wave2 * 0.45);
            let snell = exp(-length((sp.xz - vec2f(0.15, 11.2)) * vec2f(0.095, 0.075)));
            let sunBurst = exp(-length((sp.xz - vec2f(0.0, 9.8)) * vec2f(0.18, 0.14)));
            var surfCol = mix(vec3f(0.16, 0.56, 0.60), vec3f(1.85, 2.15, 2.02), sat(ripple * 0.65 + snell * 0.72)) * sr;
            surfCol += vec3f(1.95, 2.25, 2.10) * sunBurst * (0.48 + 0.52 * ripple) * sr;
            let surfFade = smoothstep(0.03, 0.18, ray.y) * exp(-st * 0.018);
            col = mix(col, surfCol, surfFade * 0.92);
        }
    }
    return col;
}

struct KelpHit {
    hit : bool,
    t : f32,
    col : vec3f,
};

fn traceKelpForest(eye : vec3f, ray : vec3f, tMax : f32, zScroll : f32, t : f32) -> KelpHit {
    var outT = tMax;
    var outCol = vec3f(0.0);
    if (ray.z < 0.04) { return KelpHit(false, outT, outCol); }

    let sr = 0.50 + 0.85 * sat(uniforms.sunrays);
    let kg = 0.45 + 0.95 * sat(uniforms.kelpGlow);
    let swAmt = 0.14 + 0.34 * sat(uniforms.surge);

    let pzStart = eye.z + zScroll;
    let rowStep = 2.40;
    let r0 = floor(pzStart / rowStep);
    var hit = false;

    for (var rk : i32 = 0; rk < 12; rk = rk + 1) {
        let rIdx = r0 + f32(rk);
        let rowZ = (rIdx + 0.5) * rowStep - zScroll;
        if (rowZ < eye.z + 0.8 || rowZ > 28.5) { continue; }
        let approxT = (rowZ - eye.z) / ray.z;
        if (approxT >= outT) { break; }

        let rMod = wrapMod(rIdx, 10.0);
        let rpz = rowZ + zScroll;
        let cx = reefCenterX(rpz);
        let approxP = eye + ray * approxT;
        let side = select(1.0, -1.0, approxP.x - cx < 0.0);

        for (var ci : i32 = 0; ci < 2; ci = ci + 1) {
            let fc = f32(ci);
            let h1 = hash21(vec2f(rMod * 7.3 + fc * 3.1, side * 19.0 + 5.0));
            let h2 = hash21(vec2f(rMod * 11.7 + fc * 5.9, side * 29.0 + 13.0));
            let h3 = hash21(vec2f(rMod * 17.1 + fc * 9.3, side * 37.0 + 7.0));

            let kx = cx + side * (2.35 + fc * 1.90 + 1.05 * (h1 - 0.5));
            let kz = rowZ + (h2 - 0.5) * 1.45;
            if (kz < eye.z + 1.35) { continue; }

            let kt = (kz - eye.z) / ray.z;
            if (kt <= 1.35 || kt >= outT) { continue; }
            let hp = eye + ray * kt;
            if (hp.y < -0.6 || hp.y > 9.4) { continue; }

            let hFrac = sat((hp.y + 0.4) / 9.5);
            let archLean = (h3 - 0.5) * 1.25 * hFrac - side * (0.42 + 0.34 * h1) * hFrac * hFrac;
            let swellX = archLean + swAmt * (sin(t + rMod * 0.628 + hp.y * 0.35) + 0.35 * cos(t * 2.0 + fc * 2.1)) * (0.18 + 0.82 * hFrac);
            let dx = hp.x - (kx + swellX);
            let hpSurfaceFade = 1.0 - smoothstep(8.2, 9.35, hp.y);
            let colR = (0.78 + 0.52 * h3 + 0.48 * smoothstep(4.6, 8.8, hp.y)) * (0.35 + 0.65 * hpSurfaceFade);
            if (abs(dx) > colR * 1.24) { continue; }

            let stipeWave = 0.085 * sin(hp.y * 1.35 + h1 * 9.0) + 0.035 * cos(hp.y * 2.8 - h2 * 7.0);
            let dStipe = min(abs(dx - stipeWave), abs(dx + stipeWave * 0.82 - 0.058));
            let stipeMask = (1.0 - smoothstep(0.018, 0.044, dStipe)) * hpSurfaceFade;
            let bladderY = fract(hp.y * 3.1 + h2);
            let bladder = (1.0 - smoothstep(0.022, 0.050, length(vec2f(abs(dx) - 0.082, (bladderY - 0.5) * 0.28)))) * hpSurfaceFade;

            let adx = abs(dx);
            let bladeSign = select(-1.0, 1.0, dx >= 0.0);
            let plantVar = 0.72 + 0.56 * h1;
            let clumpWarp = 0.58 * sin(hp.y * (0.75 + 0.45 * h3) + h1 * 11.0 + bladeSign * 1.6) + 0.26 * cos(hp.y * 1.85 - h2 * 9.0);
            let swayLag = 0.22 * adx * sin(t + hp.y * 0.65 + h3 * 6.0 + bladeSign * 0.9);
            let droopY = hp.y + (0.95 + 0.62 * plantVar) * adx * adx + clumpWarp + swayLag;
            let bladeFreq = 1.55 + 0.95 * h2;
            let bIdx = floor(droopY * bladeFreq + bladeSign * 0.42);
            let bPhase = fract(droopY * bladeFreq + bladeSign * 0.42) - 0.5;
            let bHash = hash21(vec2f(bIdx + rMod * 13.0, fc * 7.0 + bladeSign * 3.0));
            let bHashB = hash21(vec2f(bIdx * 3.0 + rMod * 19.0, fc * 13.0 + bladeSign * 5.0));
            let bExist = step(0.20, bHash);
            let bladeLen = min(colR * 1.12, colR * (0.34 + 0.82 * bHash) * bExist);
            let uLen = sat(adx / max(0.12, bladeLen));
            let centerShift = (bHashB - 0.5) * 0.14 + 0.08 * sin(adx * 16.0 + bHash * 12.0) * sin(uLen * PI);
            let bladeHalfW = min(0.36, (0.31 + 0.06 * bHashB) * sin(pow(uLen, 0.55) * PI) * (1.0 - 0.25 * uLen)) * step(adx, bladeLen);
            let bladeMask = (1.0 - smoothstep(bladeHalfW * 0.55, max(0.01, bladeHalfW), abs(bPhase - centerShift))) * step(0.02, bladeHalfW) * hpSurfaceFade;

            let droopY2 = hp.y + (1.45 + 0.45 * h3) * adx * adx - clumpWarp * 0.72 + swayLag * 1.25;
            let bIdx2 = floor(droopY2 * (bladeFreq * 0.76) + 0.58 - bladeSign * 0.31);
            let bPhase2 = fract(droopY2 * (bladeFreq * 0.76) + 0.58 - bladeSign * 0.31) - 0.5;
            let bHash2 = hash21(vec2f(bIdx2 + rMod * 23.0, fc * 11.0 - bladeSign * 5.0));
            let bladeLen2 = min(colR * 1.08, colR * (0.32 + 0.76 * bHash2) * step(0.24, bHash2));
            let uLen2 = sat(adx / max(0.12, bladeLen2));
            let centerShift2 = (bHash2 - 0.5) * 0.12 + 0.07 * cos(adx * 20.0 - bHash2 * 11.0) * sin(uLen2 * PI);
            let bladeHalfW2 = min(0.35, 0.30 * sin(pow(uLen2, 0.60) * PI)) * step(adx, bladeLen2);
            let bladeMask2 = (1.0 - smoothstep(bladeHalfW2 * 0.55, max(0.01, bladeHalfW2), abs(bPhase2 - centerShift2))) * step(0.02, bladeHalfW2) * hpSurfaceFade;

            let totalMask = max(max(stipeMask, bladder), max(bladeMask, bladeMask2 * 0.85));
            if (totalMask > 0.38) {
                let corru = 0.5 + 0.5 * sin(adx * 34.0 + droopY * 11.0 + bHash * 8.0);
                let midRib = exp(-sq((bPhase - centerShift) / max(0.03, bladeHalfW * 0.28)));
                let edgeThin = 1.0 - sat(abs(bPhase - centerShift) / max(0.05, bladeHalfW));
                let topSun = smoothstep(-0.2, 8.6, hp.y);
                let sunBacklit = sat(0.16 + 0.84 * topSun) * (0.28 + 0.72 * (1.0 - abs(dx) / max(0.2, colR) * 0.36)) * sr;
                let frondShade = 0.45 + 0.55 * bHashB;
                let darkOlive = vec3f(0.010, 0.022, 0.006);
                let midKelp = vec3f(0.145, 0.128, 0.018) * kg * frondShade;
                let goldTrans = vec3f(0.84, 0.60, 0.088) * kg * sr;
                var col = mix(darkOlive, midKelp, sat(0.16 + 0.48 * corru + 0.36 * topSun));
                col = mix(col, goldTrans, sat(pow(edgeThin, 1.45) * sunBacklit * (0.68 + 0.25 * corru) * (1.0 - stipeMask * 0.7)));
                col = mix(col, vec3f(0.038, 0.034, 0.008), midRib * 0.42 * (1.0 - stipeMask));
                col = mix(col, vec3f(0.052, 0.046, 0.012), stipeMask * 0.80);
                col += vec3f(0.30, 0.28, 0.06) * bladder * topSun * 0.72;
                if (bladeMask < 0.38 && stipeMask < 0.38) { col *= 0.46; }
                let caust = evalCaustics(vec2f(hp.x, hp.z + zScroll), t) * topSun;
                col += vec3f(0.14, 0.38, 0.32) * caust * 0.26 * sr;

                outT = kt;
                outCol = col;
                hit = true;
            }
        }
    }
    return KelpHit(hit, outT, outCol);
}

fn traceFishSchool(eye : vec3f, ray : vec3f, tMax : f32, t : f32) -> KelpHit {
    var outT = tMax;
    var outCol = vec3f(0.0);
    let scAmt = sat(uniforms.school);
    if (scAmt < 0.02 || ray.z < 0.12) { return KelpHit(false, outT, outCol); }
    var hit = false;

    for (var i : i32 = 0; i < 34; i = i + 1) {
        let fi = f32(i);
        let h1 = hash21(vec2f(fi * 5.7 + 1.3, 19.1));
        let h2 = hash21(vec2f(fi * 9.3 + 4.7, 31.7));
        let h3 = hash21(vec2f(fi * 13.1 + 8.2, 47.3));

        let fz = 6.2 + 10.5 * h1;
        let ft = (fz - eye.z) / ray.z;
        if (ft <= 2.0 || ft >= outT) { continue; }

        let ribbonX = (h2 - 0.5) * 7.8 + 1.55 * sin(t + fi * 0.34);
        let ribbonY = 2.15 + 0.55 * sin(ribbonX * 0.45 + 0.4) + (h3 - 0.5) * 1.65 + 0.32 * cos(t + h2 * TAU);
        let hp = eye + ray * ft;
        let d = hp.xy - vec2f(ribbonX, ribbonY);
        let fLen = 0.16 + 0.10 * h3;
        let fH = 0.038 + 0.022 * h2;
        let tailWag = 0.015 * sin(t * 4.0 + fi * 2.3) * sat(-d.x / fLen);
        let q = vec2f(d.x / fLen, (d.y - tailWag) / fH);
        let body = length(q);
        let tail = step(0.62, -q.x) * step(-q.x, 1.35) * step(abs(q.y), 0.25 + 0.72 * (-q.x - 0.62));
        if (body < 1.0 || tail > 0.5) {
            let silverFlash = 0.35 + 0.65 * pow(sat(0.5 + 0.5 * sin(t * 2.0 + fi * 3.1)), 3.2);
            let belly = 1.0 - smoothstep(-0.7, 0.5, q.y);
            let fishCol = mix(vec3f(0.012, 0.042, 0.068), vec3f(0.32, 0.54, 0.60), belly * 0.58 + silverFlash * 0.32);
            outT = ft;
            outCol = fishCol * (0.45 + 0.65 * scAmt);
            hit = true;
        }
    }
    return KelpHit(hit, outT, outCol);
}

fn traceReef(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32) -> f32 {
    if (ray.y > 0.20) { return maxDist; }
    var tm = 0.45;
    var lastT = tm;
    for (var i : i32 = 0; i < 36; i = i + 1) {
        if (tm > maxDist) { break; }
        let p = eye + ray * tm;
        let h = evalReefHeight(p.xz, zScroll);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 3; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= evalReefHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.08, (p.y - h) * 0.62 + 0.032 * tm);
    }
    return maxDist;
}

fn shadeReef(p : vec3f, ray : vec3f, zScroll : f32, t : f32) -> vec3f {
    let sr = 0.50 + 0.85 * sat(uniforms.sunrays);
    let pzLin = p.z + zScroll;
    let e = 0.06;
    let hL = evalReefHeight(p.xz - vec2f(e, 0.0), zScroll);
    let hR = evalReefHeight(p.xz + vec2f(e, 0.0), zScroll);
    let hD = evalReefHeight(p.xz - vec2f(0.0, e), zScroll);
    let hU = evalReefHeight(p.xz + vec2f(0.0, e), zScroll);
    let n = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    let rockTex = fbm3Z(vec2f(p.x * 2.5, pzLin * 2.5), 60.0);
    let algaeTex = noise2Z(vec2f(p.x * 6.0, pzLin * 6.0), 144.0);
    let lx = abs(p.x - reefCenterX(pzLin));

    let sandCol = vec3f(0.042, 0.088, 0.085);
    var granite = mix(vec3f(0.014, 0.022, 0.020), vec3f(0.095, 0.088, 0.072), rockTex);
    granite = mix(granite, vec3f(0.078, 0.088, 0.022), smoothstep(0.30, 0.76, n.y) * smoothstep(0.28, 0.72, algaeTex) * 0.85);
    granite = mix(granite, vec3f(0.15, 0.072, 0.085), smoothstep(0.68, 0.88, algaeTex) * smoothstep(1.1, 2.8, lx) * 0.52);
    let baseCol = mix(sandCol, granite, smoothstep(0.45, 1.55, lx));

    let caust = evalCaustics(vec2f(p.x, pzLin), t) * smoothstep(0.05, 0.75, n.y);
    let amb = vec3f(0.032, 0.145, 0.165) * (0.28 + 0.72 * sat(n.y));
    let sunLit = vec3f(0.34, 0.86, 0.80) * sat(n.y) * (0.42 + 1.25 * caust) * sr;
    return baseCol * (amb + sunLit);
}

fn applyOceanAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, t : f32, uv : vec2f) -> vec3f {
    let sr = sat(uniforms.sunrays);
    let clar = sat(uniforms.clarity);
    let pk = sat(uniforms.plankton);

    let fogRate = mix(0.085, 0.042, clar);
    let fog = 1.0 - exp(-max(0.0, min(depth, 28.0) - 1.5) * fogRate);
    let farHorizon = smoothstep(18.0, 23.2, depth);
    let waterFog = mix(vec3f(0.015, 0.135, 0.165), vec3f(0.095, 0.425, 0.445) * (0.55 + 0.55 * sr), sat(ray.y * 0.75 + 0.35));
    var outCol = mix(col, waterFog, sat(max(fog, farHorizon)));

    if (sr > 0.02 && ray.z > 0.12) {
        var shaftAcc = vec3f(0.0);
        for (var k : i32 = 0; k < 5; k = k + 1) {
            let sz = 4.2 + f32(k) * 3.4;
            let st = (sz - eye.z) / ray.z;
            if (st <= 1.2 || st >= depth) { continue; }
            let sp = eye + ray * st;
            if (sp.y < -0.5 || sp.y > 9.4) { continue; }
            let beamX = (9.4 - sp.y) * (0.06 * sin(f32(k) * 1.4));
            let env = exp(-sq((sp.x - beamX) * 0.30)) * smoothstep(-0.2, 2.4, sp.y) * (1.0 - smoothstep(6.8, 9.3, sp.y));
            let rayCoord = (sp.x - beamX) * 2.0 + (9.4 - sp.y) * 0.24 + 0.28 * sin(t + f32(k) * 0.9);
            let stripes = pow(sat(0.5 + 0.5 * sin(rayCoord * 2.8) * cos(rayCoord * 1.4 + f32(k))), 1.5);
            shaftAcc += mix(vec3f(0.16, 0.72, 0.74), vec3f(0.84, 1.06, 0.96), sat(sp.y / 8.5)) * env * (0.28 + 0.72 * stripes) * 0.135;
        }
        outCol += shaftAcc * sr;
    }

    if (pk > 0.02) {
        let mUV = uv * 22.0 + vec2f(0.16 * sin(t), 0.22 * cos(t));
        let mC = floor(mUV);
        let mF = fract(mUV) - vec2f(0.5);
        let mH = hash21(mC + vec2f(17.0, 43.0));
        if (mH > 0.88) {
            let j = (vec2f(hash21(mC + vec2f(2.3)), hash21(mC + vec2f(9.7))) - vec2f(0.5)) * 0.65;
            let speck = exp(-dot(mF - j, mF - j) * 520.0) * (0.45 + 0.55 * sin(2.0 * t + mH * 28.0));
            outCol += vec3f(0.65, 0.98, 0.95) * speck * pk * (0.45 + 0.55 * sr) * 0.34;
        }
    }
    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.surge) - 0.5) * 1.25 + 0.18 * sin(t);
    let eye = vec3f(swayX, 2.25 + (sat(uniforms.altitude) - 0.5) * 1.2 + 0.08 * cos(t), 0.0);
    let lookAt = vec3f(swayX * 0.25, 3.05 + (sat(uniforms.altitude) - 0.5) * 0.4, 18.0);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    var bestT = 34.0;
    var col = evalOceanBackdrop(eye, ray, t, zScroll);

    let rT = traceReef(eye, ray, bestT, zScroll);
    if (rT < bestT) {
        bestT = rT;
        col = shadeReef(eye + ray * rT, ray, zScroll, t);
    }

    let fHit = traceFishSchool(eye, ray, bestT, t);
    if (fHit.hit) {
        bestT = fHit.t;
        col = fHit.col;
    }

    let kHit = traceKelpForest(eye, ray, bestT, zScroll, t);
    if (kHit.hit) {
        bestT = kHit.t;
        col = kHit.col;
    }

    col = applyOceanAtmosphere(eye, ray, col, bestT, t, uv);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

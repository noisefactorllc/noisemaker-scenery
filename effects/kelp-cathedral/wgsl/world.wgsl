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
const SURF_Y : f32 = 9.4;

@group(0) @binding(1) var waveTex: texture_2d<f32>;
@group(0) @binding(2) var fluxTex: texture_2d<f32>;
@group(0) @binding(3) var reefTex: texture_2d<f32>;
@group(0) @binding(4) var shaftTex: texture_2d<f32>;
@group(0) @binding(5) var cellTex: texture_2d<f32>;
@group(0) @binding(6) var poseTex: texture_2d<f32>;
@group(0) @binding(7) var tileTex: texture_2d<f32>;
@group(0) @binding(8) var crestTex: texture_2d<f32>;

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

fn waveLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(waveTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(waveTex,a,0),textureLoad(waveTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(waveTex,a+vec2i(0,1),0),textureLoad(waveTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn fluxLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(fluxTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(fluxTex,a,0),textureLoad(fluxTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(fluxTex,a+vec2i(0,1),0),textureLoad(fluxTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn reefLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(reefTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(reefTex,a,0),textureLoad(reefTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(reefTex,a+vec2i(0,1),0),textureLoad(reefTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

// A single direction in air defines both Snell's window and the
// underwater beam axis. The horizontal wave train repeats in world space.
fn airSun() -> vec3f { return normalize(vec3f(-0.263,0.638,0.925)); }
fn sunlight() -> vec3f { return -refract(-airSun(),vec3f(0.0,1.0,0.0),0.75); }
fn slopeSun() -> vec2f { return sunlight().xz/sunlight().y; }
fn seaUV(p: vec2f) -> vec2f {
    return (fract(p/vec2f(6.0,9.0))*vec2f(384.0,576.0)+vec2f(1.0))/vec2f(386.0,578.0);
}

fn waveAt(p: vec2f) -> vec4f { return waveLinear(seaUV(p)); }

fn causticAt(p: vec2f, depth: f32) -> f32 {
    var uv: vec2f = (fract(p/vec2f(6.0,9.0))*vec2f(144.0,216.0)+vec2f(1.0))/vec2f(146.0,218.0);
    var flux: vec2f = fluxLinear(uv).xy;
    return mix(flux.x,flux.y,smoothstep(1.29,3.227,depth));
}

// The wave and light fields share a full longitudinal camera period.
fn oceanSurfaceHFast(xz: vec2f, zScroll: f32, t: f32) -> f32 {
    var u: vec2f = 24.0*vec2f(16.0,24.0)*fract((xz+vec2f(0.0,zScroll))/vec2f(16.0,24.0))+vec2f(0.5);
    var f: vec2f = fract(u);
    var c: vec4f = textureLoad(crestTex,vec2i(u),0);
    return 9.4+2.66666667*mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}
fn evalCausticScalarAt(uW: vec2f, focusD: f32) -> f32 {
    return sat((causticAt(uW*0.375,focusD)-0.664)*0.419);
}
fn evalJacobianCaustics(p: vec3f, zScroll: f32, t: f32) -> vec3f {
    var depth: f32 = 9.4-p.y;
    var at: vec2f = (p.xz+vec2f(0.0,zScroll)+depth*slopeSun())*0.375;
    var power: f32 = causticAt(at,0.375*depth);
    var spot: f32 = max(0.0,power-0.579);
    return vec3f(0.899,1.0,0.919)*spot/(1.0+0.416*spot);
}
fn reefAt(xz: vec2f, zScroll: f32) -> vec4f {
    var p: vec2f = vec2f(168.0+21.0*xz.x,1.0+504.0*fract((xz.y+zScroll)/24.0));
    return reefLinear(p/vec2f(336.0,506.0));
}
fn evalReefHeight(xz: vec2f, zScroll: f32) -> f32 {
    var u: vec2f = vec2f(167.5+21.0*xz.x,0.5+504.0*fract((xz.y+zScroll)/24.0));
    u.x = clamp(u.x,0.0,335.0);
    var f: vec2f = fract(u);
    var c: vec4f = textureLoad(cellTex,vec2i(u),0);
    return mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}

fn sunAirDir() -> vec3f { return airSun(); }
fn sunWaterDown() -> vec3f { return -sunlight(); }

fn reefCenterX(pzLin : f32) -> f32 {
    let a = pzLin * (TAU / PERIOD_Z);
    return 0.62 * sin(a) - 0.24 * cos(2.0 * a + 0.5);
}

struct BackdropHit {
    col : vec3f,
    surfHitT : f32,
};

fn traceOceanSurface(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32, t : f32) -> f32 {
    if (ray.y <= 0.137) { return maxDist; }
    let yMin = SURF_Y - 0.741;
    let yMax = SURF_Y + 0.741;
    let tLo = max(0.35, (yMin - eye.y) / ray.y);
    let tHi = min(min(maxDist, 54.0), (yMax - eye.y) / ray.y);
    if (tLo >= tHi) { return maxDist; }

    let dt = (tHi - tLo) / 11.0;
    var prevT = tLo;
    for (var i : i32 = 1; i <= 11; i = i + 1) {
        let curT = tLo + dt * f32(i);
        let p = eye + ray * curT;
        if (p.y >= oceanSurfaceHFast(p.xz, zScroll, t)) {
            var lo = prevT;
            var hi = curT;
            for (var b : i32 = 0; b < 4; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y >= oceanSurfaceHFast(pm.xz, zScroll, t)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        prevT = curT;
    }
    return maxDist;
}

fn evalOceanBackdrop(eye : vec3f, ray : vec3f, t : f32, zScroll : f32) -> BackdropHit {
    let sr = 0.50 + 0.85 * sat(uniforms.sunrays);
    let clar = sat(uniforms.clarity);
    var surfHitT = 60.0;

    let deepCol = mix(vec3f(0.004, 0.030, 0.052), vec3f(0.008, 0.058, 0.086), clar);
    let midCol = mix(vec3f(0.018, 0.145, 0.195), vec3f(0.034, 0.245, 0.295), clar);
    let zenCol = vec3f(0.101, 0.403, 0.469) * sr;
    var col = mix(deepCol, midCol, smoothstep(-0.32, 0.14, ray.y));
    col = mix(col, zenCol, smoothstep(0.10, 0.68, ray.y));

    let st = traceOceanSurface(eye, ray, 54.0, zScroll, t);
    if (st < 53.5) {
        surfHitT = st;
        let sp = eye + ray * st;

        let xzW = vec2f(sp.x, sp.z + zScroll);
        var hg: vec3f = waveAt(xzW*0.375).xyz;
        var hgCap: vec3f = waveAt(1.125*xzW+vec2f(0.41,0.0)).xyz*0.29;
        let microX = (noise2Z(vec2f(sp.x * 8.5 - 0.3 * sin(t), xzW.y * 8.0), 192.0) - 0.5) * 0.34;
        let microZ = (noise2Z(vec2f(sp.x * 8.5 + 0.3 * cos(t), xzW.y * 8.0), 192.0) - 0.5) * 0.34;
        let nUp = normalize(vec3f(-(hg.y * 1.15 + hgCap.y * 0.62 + microX), 1.0, -(hg.z * 1.15 + hgCap.z * 0.62 + microZ)));
        let nUnder = -nUp;

        let eta = 1.3333;
        let cosI = sat(dot(-ray, nUnder));
        let c2 = 1.0 - eta * eta * max(0.0, 1.0 - cosI * cosI);
        let sAir = sunAirDir();

        let reflRay = reflect(ray, nUnder);
        let kelpRefl = smoothstep(0.24, 0.76, noise2Z(vec2f(sp.x * 1.0, xzW.y * 1.0), 24.0));
        let surfCaust = evalCausticScalarAt(xzW + reflRay.xz * 1.8, 2.0);
        var tirBase = mix(vec3f(0.005, 0.052, 0.088), vec3f(0.032, 0.235, 0.285), sat(0.24 + 0.76 * sat(-reflRay.y)));
        tirBase = mix(tirBase, vec3f(0.038, 0.135, 0.062), kelpRefl * 0.63 * (1.0 - smoothstep(0.18, 0.62, cosI)));
        let waveRelief = sat(dot(nUp, normalize(vec3f(-0.32, 0.58, 0.74))));
        let silverCrest = pow(max(1e-4, waveRelief), 4.6) * (0.40 + 0.60 * surfCaust);
        tirBase += vec3f(0.52, 0.82, 0.83) * silverCrest * 1.15 * sr + vec3f(0.04, 0.22, 0.26) * surfCaust * 0.26 * sr;

        let cosT = sqrt(max(0.0, c2));
        let airRay = normalize(eta * ray + (eta * cosI - cosT) * nUnder);
        let snellTrans = smoothstep(0.0, 0.075, c2) * (1.0 - pow(max(1e-4, 1.0 - cosT), 4.8));

        let sunAlign = sat(dot(airRay, sAir));
        let skyDome = mix(vec3f(0.065, 0.34, 0.48), vec3f(0.26, 0.72, 0.86), smoothstep(0.05, 0.82, airRay.y));
        let sunHalo = pow(max(1e-4, sunAlign), 10.0) * 1.15 + pow(max(1e-4, sunAlign), 64.0) * 2.95;
        let skyCol = (skyDome + vec3f(1.18, 1.16, 1.00) * sunHalo) * (sr/(1.0+0.361*sunHalo));
        let crestGlint = pow(max(1e-4, sat(dot(reflect(-sAir, nUp), -ray))), 44.0) * 0.75 * sr;

        let surfCol = mix(tirBase, skyCol, sat(snellTrans)) + vec3f(0.81, 0.90, 0.91) * crestGlint * 0.45;

        let distAtten = exp(-max(0.0, st - 5.0) * mix(0.042, 0.022, clar));
        let angleFade = smoothstep(0.022, 0.12, ray.y);
        col = mix(col, surfCol, sat(distAtten * angleFade));
    }
    return BackdropHit(col, surfHitT);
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
    let sDown = sunWaterDown();
    let lightDir = -sDown;

    let pzStart = eye.z + zScroll;
    let rowStep = 2.40;
    let r0 = floor(pzStart / rowStep);
    var hit = false;

    for (var rk : i32 = -1; rk < 12; rk = rk + 1) {
        let rIdx = r0 + f32(rk);
        let rowZ = (rIdx + 0.5) * rowStep - zScroll;
        if (rowZ < eye.z - 2.6 || rowZ > 29.5) { continue; }
        let refT = (max(rowZ, eye.z + 0.6) - eye.z) / max(ray.z, 0.08);
        if (rowZ > eye.z + 2.6 && (refT >= outT + 1.8 || (rowZ-eye.z-4.15)*ray.y>ray.z*(9.35-eye.y))) { break; }

        let rMod = wrapMod(rIdx, 10.0);
        let rpz = rowZ + zScroll;
        let cx = reefCenterX(rpz);
        let approxP = eye + ray * clamp(refT, 0.6, 30.0);
        let side = select(1.0, -1.0, approxP.x - cx < 0.0);

        for (var ci : i32 = 0; ci < 2; ci = ci + 1) {
            let fc = f32(ci);

            var zID: i32 = 4*i32(rMod)+ci+i32(side+1.0);
            var basis: vec4f = textureLoad(poseTex,vec2i(zID,2),0);
            var kx: f32 = cx+basis.x;
            var kz: f32 = rowZ+basis.y;
            var pN: vec3f = vec3f(basis.z,0.0,basis.w);
            var pT: vec3f = vec3f(basis.w,0.0,-basis.z);
            let denom = dot(ray, pN);
            if (abs(denom) < 0.16) { continue; }
            let kt = dot(vec3f(kx, eye.y, kz) - eye, pN) / denom;
            if (kt <= 0.55 || kt >= outT || kt >= 27.2) { continue; }

            let hp = eye + ray * kt;
            if (hp.y < -0.7 || hp.y > 9.35) { continue; }

            var seed: vec4f = textureLoad(poseTex,vec2i(zID,1),0);
            var h1: f32 = seed.x;
            var h2: f32 = seed.y;
            var h3: f32 = seed.z;
            var h4: f32 = seed.w;
            let hFrac = sat((hp.y + 0.5) / 9.5);
            let nearFade = smoothstep(0.55, 2.35, kt);
            let farFade = 1.0 - smoothstep(23.0, 27.2, kt);
            let archLean = (h3 - 0.5) * 1.25 * hFrac - side * (0.30 + 0.28 * h1) * hFrac * hFrac;
            let swellX = archLean + swAmt * (sin(t + rMod * 0.628 + hp.y * 0.35) + 0.35 * cos(t * 2.0 + fc * 2.1)) * (0.18 + 0.82 * hFrac);
            let dx = dot(hp.xz - vec2f(kx, kz), pT.xz) - swellX;
            let hpSurfaceFade = (1.0 - smoothstep(5.12+2.97*h4, 6.92+2.38*h4, hp.y)) * nearFade * farFade;
            if (hpSurfaceFade <= 0.01) { continue; }
            let colR = (0.69 + 0.72 * h3 + 0.42 * smoothstep(4.8, 8.8, hp.y)) * (0.35 + 0.65 * hpSurfaceFade);
            if (abs(dx) > colR * 1.26) { continue; }

            let stipeWave = 0.092 * sin(hp.y * 1.35 + h1 * 9.0) + 0.038 * cos(hp.y * 2.8 - h2 * 7.0);
            let dStipe = min(abs(dx - stipeWave), abs(dx + stipeWave * 0.82 - 0.060));
            let stipeMask = (1.0 - smoothstep(0.018, 0.044, dStipe)) * hpSurfaceFade;
            let bladderY = fract(hp.y * 3.1 + h2);
            let bladder = (1.0 - smoothstep(0.022, 0.048, length(vec2f(abs(dx) - 0.082, (bladderY - 0.5) * 0.28)))) * hpSurfaceFade;

            let adx = abs(dx);
            let bladeSign = select(-1.0, 1.0, dx >= 0.0);
            let sideSkew = select(1.15 - 0.40 * h1, 0.85 + 0.45 * h4, bladeSign > 0.0);
            let clumpWarp = 0.62 * sin(hp.y * (0.72 + 0.48 * h3) + h1 * 11.0 + bladeSign * 2.1) + 0.28 * cos(hp.y * 1.9 - h2 * 9.0);
            let swayLag = 0.39 * adx * sin(t + hp.y * 0.65 + h3 * 6.0 + bladeSign * 1.3);
            let droopY = hp.y + (0.48 + 0.68 * sideSkew) * adx * adx + clumpWarp + swayLag;
            let bladeFreq = (1.45 + 0.95 * h2) * mix(0.88, 1.14, step(0.0, bladeSign));
            let bIdx = floor(droopY * bladeFreq + bladeSign * 0.63);
            let bPhase = fract(droopY * bladeFreq + bladeSign * 0.63) - 0.5;
            let bHash = hash21(vec2f(bIdx + rMod * 13.0, fc * 7.0 + bladeSign * 3.7));
            let bHashB = hash21(vec2f(bIdx * 3.0 + rMod * 19.0, fc * 13.0 + bladeSign * 6.1));
            let bExist = step(0.24, bHash);
            let bladeLen = min(colR * 1.14, colR * (0.30 + 0.88 * bHash) * bExist);
            let uLen = sat(adx / max(0.12, bladeLen));
            let ruffle = 0.76 + 0.24 * sin(uLen * 19.0 + bHash * 15.0) * (0.4 + 0.6 * uLen);
            let frayTip = 1.0 - 0.55 * smoothstep(0.68, 1.0, uLen) * (0.5 + 0.5 * sin(uLen * 36.0 + bHashB * 21.0));
            let centerShift = (bHashB - 0.5) * 0.16 + 0.135 * sin(adx * 15.0 + bHash * 12.0) * sin(uLen * PI);
            let bladeHalfW = min(0.35, (0.32 + 0.11 * bHashB) * sin(pow(max(1e-4, uLen), 0.52) * PI) * (1.0 - 0.28 * uLen) * ruffle * frayTip) * step(adx, bladeLen);
            let bladeMask = (1.0 - smoothstep(bladeHalfW * 0.50, max(0.01, bladeHalfW), abs(bPhase - centerShift))) * step(0.02, bladeHalfW) * hpSurfaceFade;

            let droopY2 = hp.y + (1.55 + 0.50 * h3) * adx * adx - clumpWarp * 0.72 + swayLag * 1.25;
            let bIdx2 = floor(droopY2 * (bladeFreq * 0.74) + 0.58 - bladeSign * 0.41);
            let bPhase2 = fract(droopY2 * (bladeFreq * 0.74) + 0.58 - bladeSign * 0.41) - 0.5;
            let bHash2 = hash21(vec2f(bIdx2 + rMod * 23.0, fc * 11.0 - bladeSign * 5.3));
            let bladeLen2 = min(colR * 1.08, colR * (0.28 + 0.78 * bHash2) * step(0.28, bHash2));
            let uLen2 = sat(adx / max(0.12, bladeLen2));
            let ruffle2 = 0.78 + 0.22 * cos(uLen2 * 22.0 - bHash2 * 13.0);
            let centerShift2 = (bHash2 - 0.5) * 0.14 + 0.08 * cos(adx * 19.0 - bHash2 * 11.0) * sin(uLen2 * PI);
            let bladeHalfW2 = min(0.34, 0.27 * sin(pow(max(1e-4, uLen2), 0.58) * PI) * ruffle2) * step(adx, bladeLen2);
            let bladeMask2 = (1.0 - smoothstep(bladeHalfW2 * 0.50, max(0.01, bladeHalfW2), abs(bPhase2 - centerShift2))) * step(0.02, bladeHalfW2) * hpSurfaceFade;

            let totalMask = max(max(stipeMask, bladder), max(bladeMask, bladeMask2 * 0.85));
            if (totalMask > 0.38) {
                let corruPh = adx * 34.0 + droopY * 11.0 + bHash * 8.0;
                let corru = 0.5 + 0.5 * sin(corruPh);
                let corruSlope = cos(corruPh);
                let crossTilt = clamp((bPhase - centerShift) / max(0.05, bladeHalfW), -1.0, 1.0);
                let faceN = select(pN, -pN, dot(pN, ray) > 0.0);
                let bladeN = normalize(faceN + pT * (corruSlope * 0.52 + (uLen - 0.45) * 0.40 * bladeSign) + vec3f(0.0, 0.24 + 0.612 * crossTilt, 0.0));
                let ndl = sat(dot(bladeN, lightDir));
                let backTrans = sat(dot(-bladeN, lightDir) * 0.6 + 0.4) * pow(max(1e-4, 1.0 - abs(crossTilt)), 0.7);

                let midRib = exp(-sq((bPhase - centerShift) / max(0.03, bladeHalfW * 0.26)));
                let edgeThin = 1.0 - sat(abs(bPhase - centerShift) / max(0.05, bladeHalfW));
                let topSun = smoothstep(-0.2, 8.6, hp.y);
                let frondShade = 0.38 + 0.62 * bHashB;
                let darkOlive = vec3f(0.008, 0.018, 0.005);
                let midKelp = vec3f(0.140, 0.118, 0.014) * kg * frondShade;
                let goldTrans = vec3f(0.92, 0.62, 0.075) * kg * sr;
                var col = mix(darkOlive, midKelp, sat(0.12 + 0.42 * ndl + 0.28 * corru + 0.24 * topSun));
                let glowAmt = sat((0.28 + 0.72 * topSun) * (0.45 * pow(max(1e-4, edgeThin), 1.3) + 0.55 * backTrans) * (0.55 + 0.45 * corru) * (1.0 - stipeMask * 0.75));
                col = mix(col, goldTrans, glowAmt * 0.961 * frondShade);
                col = mix(col, vec3f(0.030, 0.026, 0.006), midRib * 0.46 * (1.0 - stipeMask));
                col = mix(col, vec3f(0.044, 0.038, 0.010), stipeMask * 0.82);
                col += vec3f(0.32, 0.28, 0.05) * bladder * topSun * 0.72;
                if (bladeMask < 0.38 && stipeMask < 0.38) { col *= 0.42; }
                let caust = evalJacobianCaustics(hp, zScroll, t) * topSun;
                col += vec3f(0.289, 0.334, 0.207) * caust * (0.34 + 0.42 * ndl) * sr;

                var bladeUV: vec2f = vec2f(dx*9.7+4.1*corru,11.7*hp.y);
                var speckle: f32 = noise2(bladeUV);
                var lipid: f32 = noise2(vec2f(53.0*dx,11.5*droopY));
                var sunGaps: f32 = sat(2.13*frondShade-0.927+0.49*sin(hp.y*3.013+h2*6.185));
                var tint: vec3f = mix(vec3f(0.037,0.077,0.031),vec3f(1.12,1.01,0.589),sunGaps);
                col *= tint*(0.416+0.87*speckle+0.463*lipid);
                col += vec3f(0.462,0.369,0.147)*sunGaps*sq(speckle)*sq(corruSlope)*ndl;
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
    if (scAmt < 0.02 || ray.z < 0.12 || abs(ray.y)>0.47 || abs(ray.x)>0.82) { return KelpHit(false, outT, outCol); }
    var hit = false;

    var tile: vec2i = vec2i(clamp(40.0*ray.xy/ray.z+vec2f(60.0,32.0),vec2f(0.0),vec2f(119.0,63.0)));
    var bits: vec2f = textureLoad(tileTex,tile,0).xy;
    // Recover the lowest live index from the isolated bit exponent.
    var lo: u32 = u32(bits.x);
    var hi: u32 = u32(bits.y);
    for (var k: i32 = 0; k<34; k++) {
        var i: i32 = 0;
        if (lo!=0u) {
            i = i32(bitcast<u32>(f32(lo&(~lo+1u)))>>23u)-127;
            lo &= lo-1u;
        }
        else if (hi!=0u) {
            i = 17+i32(bitcast<u32>(f32(hi&(~hi+1u)))>>23u)-127;
            hi &= hi-1u;
        }
        else { break; }
        let fi = f32(i);

        var fish: vec4f = textureLoad(poseTex,vec2i(i,0),0);
        var ft: f32 = (fish.z-eye.z)/ray.z;
        var d: vec2f = eye.xy+ray.xy*ft-fish.xy;
        if (ft>=outT || abs(d.x)>1.63*fish.w || abs(d.y)>fish.w*1.18) { continue; }
        var fLen: f32 = fish.w;
        var h2: f32 = hash21(vec2f(fi*9.3+4.7,31.7));
        var fH: f32 = (0.246+0.162*h2)*fLen;
        if (abs(d.x)>1.63*fLen || abs(d.y)>2.45*fH) { continue; }
        var yaw: f32 = cos(t+fi*0.34);
        var turnX: f32 = d.x/fLen*mix(-1.0,1.0,step(0.0,yaw))/sqrt(0.044+0.956*yaw*yaw);
        var arch: f32 = 0.249*sin(t*3.0+fi)*turnX;
        var beat: f32 = 0.349*sin(14.0*t+fi*2.3)*sat(-turnX);
        var q: vec2f = vec2f(turnX,d.y/fH-arch-beat);
        var body: f32 = dot(q*vec2f(1.0,1.0-0.39*q.x),q*vec2f(1.0,1.0-0.39*q.x));
        var fan: f32 = -0.71-q.x;
        var tail: f32 = step(abs(q.y),0.113+1.19*fan)*step(fan,0.473+abs(q.y)*0.299);
        if (body<1.0 || tail>0.5) {
            var silver: f32 = 0.067+0.93*pow(sat(0.5+0.5*sin(t*3.0+fi*3.1)),4.0);
            var line: f32 = exp(-12.4*sq(q.y+0.281));
            var eyeSpot: f32 = exp(-128.0*sq(q.x-0.673)-7.9*sq(q.y-0.211));
            var dorsal: vec3f = vec3f(0.003,0.012,0.023);
            var belly: vec3f = vec3f(0.383,0.488,0.491)*silver*(0.659+0.451*line);
            var fishCol: vec3f = mix(dorsal,belly,(1.0-smoothstep(-0.241,0.199,q.y))*(1.0-eyeSpot)*(1.0-tail*0.95));
            outT = ft;
            outCol = fishCol * (0.45 + 0.65 * scAmt);
            hit = true;
        }
    }
    return KelpHit(hit, outT, outCol);
}

fn traceReef(eye : vec3f, ray : vec3f, maxDist : f32, zScroll : f32) -> f32 {
    if (ray.y > 0.496 || maxDist<0.41) { return maxDist; }
    var tm = 0.45;
    var lastT = tm;
    for (var i : i32 = 0; i < 36; i = i + 1) {
        if (tm > maxDist || tm > 25.5 || eye.y+tm*ray.y>5.84) { break; }
        let p = eye + ray * tm;
        let h = evalReefHeight(p.xz, zScroll);
        if (p.y <= h) {
            var lo = lastT;
            var hi = tm;
            for (var b : i32 = 0; b < 5; b = b + 1) {
                let mid = 0.5 * (lo + hi);
                let pm = eye + ray * mid;
                if (pm.y <= evalReefHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.055, (p.y - h) * 0.42 + 0.009 * tm);
    }
    return maxDist;
}

fn shadeReef(p: vec3f, ray: vec3f, zScroll: f32, t: f32) -> vec3f {
    var a: vec4f = reefAt(p.xz,zScroll);
    var e: vec2f = vec2f(0.041,0.0);
    var x: f32 = evalReefHeight(p.xz-e,zScroll)-evalReefHeight(p.xz+e,zScroll);
    var z: f32 = evalReefHeight(p.xz-e.yx,zScroll)-evalReefHeight(p.xz+e.yx,zScroll);
    var n: vec3f = normalize(vec3f(x,0.082,z));
    var h: f32 = p.z+zScroll;
    var q: vec2f = vec2f(p.x+0.771*p.y,h-0.691*p.y);
    var barnacle: f32 = noise2Z(q*17.5,420.0);
    var silt: f32 = noise2Z(vec2f(0.73*p.x-0.612*p.y,h+0.895*p.y)*87.0,2088.0);
    var pores: f32 = noise2(vec2f(p.x,p.y)*37.0);
    var crust: f32 = smoothstep(0.53,0.765,0.71*barnacle+0.32*silt);
    n = normalize(n+vec3f(0.41*(pores-0.5),0.639*crust,0.44*(a.w-0.5)));
    var bank: f32 = smoothstep(1.03,2.131,abs(p.x-reefCenterX(h))+0.253*a.y);
    n = normalize(mix(vec3f(0.0,1.0,0.0),n,0.411+0.589*bank));
    var sand: vec3f = vec3f(0.144,0.221,0.177)*(0.868+0.259*silt);
    var slate: vec3f = mix(vec3f(0.023,0.033,0.042),vec3f(0.126,0.071,0.056),sat(a.y));
    var moss: f32 = smoothstep(0.411,0.75,a.w*0.461+0.53*barnacle)*smoothstep(0.03,0.72,n.y);
    slate = mix(slate,vec3f(0.099,0.092,0.012),moss);
    slate += vec3f(0.185,0.099,0.081)*crust;
    var color: vec3f = mix(sand,slate,bank);
    var grain: f32 = 0.081+1.17*silt+0.492*pores;
    grain = mix(0.843+0.339*silt,grain,bank);
    var occlusion: f32 = 1.0-0.61*(1.0-a.z)*bank;
    var sr: f32 = 0.461+1.09*uniforms.sunrays;
    var light: vec3f = sunlight();
    var nl: f32 = sat(dot(n,light));
    var sky: f32 = 0.294+0.711*sat(n.y);
    var clear: f32 = smoothstep(-0.32,0.221,p.y+0.611*light.y-evalReefHeight(p.xz+0.611*light.xz,zScroll));
    var caust: vec3f = evalJacobianCaustics(p,zScroll,t);
    var beam: f32 = sr*(0.23+0.771*clear)*(0.21*sky+0.85*nl);
    var illum: vec3f = vec3f(0.138,0.214,0.207)*(0.46+sky)+beam*(vec3f(0.19,0.21,0.161)+caust*1.88);
    var glint: f32 = pow(sat(dot(reflect(ray,n),light)),17.0);
    return color*illum*grain*occlusion+vec3f(0.191,0.321,0.317)*glint*pores*beam;
}

fn curtains(eye: vec3f, ray: vec3f, depth: f32, zScroll: f32, surfHitT: f32) -> vec3f {
    var endD: f32 = min(depth,23.6);
    var origin: vec2f = eye.xz+vec2f(0.0,zScroll)+(9.4-eye.y)*slopeSun();
    var slope: vec2f = ray.xz-ray.y*slopeSun();
    if (slope.y<=0.0) { return vec3f(0.0); }
    var radius: f32 = 0.733/max(0.19,slope.y);
    var angular: f32 = smoothstep(0.0,0.137,slope.y);
    var station: f32 = floor(origin.y/1.2);
    var mieCos: f32 = sat(dot(ray,sunlight()));
    var beams: vec3f = vec3f(0.0);
    for (var i: i32 = 1; i<=15; i++) {
        var layer: f32 = (station+f32(i))*1.2;
        var d: f32 = (layer-origin.y)/max(0.002,slope.y);
        if (d>endD+radius) { break; }
        var h: f32 = 9.4-eye.y-d*ray.y;
        var q: vec2f = origin+d*slope;
        var u: f32 = clamp(q.x*(1024.0/24.0)+512.0,0.0,1023.0);
        var row: i32 = i32(wrapMod(station+f32(i),20.0));
        var edge: vec2f = textureLoad(shaftTex,vec2i(i32(u),row),0).xy;
        var cone: f32 = mix(edge.x,edge.y,fract(u));
        var gain: f32 = smoothstep(0.52,2.21,d);
        gain *= 1.0-smoothstep(endD-radius,endD+radius,d);
        gain *= (1.0-smoothstep(14.7,17.72,layer-origin.y))*smoothstep(-1.116,0.855,h);
        var power: f32 = gain*cone*exp(-0.086*d-0.238*abs(h));
        beams += mix(vec3f(0.142,0.694,0.779),vec3f(1.11,1.16,0.952),exp(-abs(h)*0.33))*power;
    }
    return angular*beams*(0.139+0.961*pow(mieCos,4.0))*uniforms.sunrays;
}

fn applyOceanAtmosphere(eye : vec3f, ray : vec3f, col : vec3f, depth : f32, surfHitT : f32, zScroll : f32, t : f32, uv : vec2f) -> vec3f {
    let sr = sat(uniforms.sunrays);
    let clar = sat(uniforms.clarity);
    let pk = sat(uniforms.plankton);

    let fogDepth = min(depth, 28.0);
    let fogRate = mix(0.077, 0.036, clar);
    let fog = 1.0 - exp(-max(0.0, fogDepth - 1.5) * fogRate);
    let isSurface = (1.0 - smoothstep(15.0, 39.0, surfHitT)) * smoothstep(surfHitT - 0.6, surfHitT - 0.05, depth) * smoothstep(0.03, 0.15, ray.y);
    let farHorizon = smoothstep(17.5, 24.0, depth) * (1.0 - isSurface * 0.78);
    let waterFog = mix(vec3f(0.003, 0.031, 0.049), vec3f(0.036, 0.214, 0.249) * (0.55 + 0.55 * sr), sat(ray.y * 0.80 + 0.32));
    var outCol = mix(col, waterFog, sat(max(fog * (1.0 - isSurface * 0.72), farHorizon)));

    outCol += curtains(eye,ray,depth,zScroll,surfHitT);

    if (pk > 0.02) {
        for (var layer : i32 = 0; layer < 2; layer = layer + 1) {
            let fl = f32(layer);
            let scale = mix(17.0, 29.0, fl);
            let mUV = uv * scale + vec2f(0.18 * sin(t + fl * 1.4), 0.22 * cos(t - fl * 0.9));
            let mC = floor(mUV);
            let mF = fract(mUV) - vec2f(0.5);
            let mH = hash21(mC + vec2f(17.0 + fl * 31.0, 43.0 + fl * 19.0));
            if (mH > 0.80) {
                let j = (vec2f(hash21(mC + vec2f(2.3 + fl)), hash21(mC + vec2f(9.7 - fl))) - vec2f(0.5)) * 0.68;
                let sharp = mix(240.0, 380.0, fl);
                let speck = exp(-dot(mF - j, mF - j) * sharp) * (0.56 + 0.44 * sin(2.0 * t + mH * 28.0));
                let sunBand = 0.38 + 0.62 * exp(-sq(uv.x * 1.6));
                outCol += vec3f(0.72, 1.00, 0.98) * speck * pk * (0.45 + 0.55 * sr) * sunBand * mix(0.52, 0.34, fl);
            }
        }
    }
    return outCol;
}

@fragment
fn main(@location(0) uvIn : vec2f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (vec2f(uvIn.x, 1.0 - uvIn.y) - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    let t = fract(uniforms.time) * TAU;
    let zScroll = fract(uniforms.travel) * PERIOD_Z;

    let swayX = (sat(uniforms.surge) - 0.5) * 1.25 + 0.18 * sin(t);
    let eye = vec3f(swayX, 2.05 + (sat(uniforms.altitude) - 0.5) * 1.2 + 0.08 * cos(t), 0.0);
    let lookAt = vec3f(swayX * 0.25, 4.52 + (sat(uniforms.altitude) - 0.5) * 0.45, 17.5);
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    let bg = evalOceanBackdrop(eye, ray, t, zScroll);
    let surfHitT = bg.surfHitT;
    var col = bg.col;
    var bestT = min(54.0, surfHitT);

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

    col = applyOceanAtmosphere(eye, ray, col, bestT, surfHitT, zScroll, t, uv);
    return vec4f(max(col, vec3f(0.0)), 1.0);
}

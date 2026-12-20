struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    tide: f32,
    dusk: f32,
    lanterns: f32,
    mist: f32,
    ripple: f32,
    weathering: f32,
    drift: f32,
    _pad0: f32,
};

@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const PI: f32 = 3.14159265359;
const TAU: f32 = 6.28318530718;
const BAY_Z: f32 = 5.4;
const TORO_Z: f32 = 2.7;
const PERIOD_Z: f32 = 10.8;

struct TraceHit {
    hit: bool,
    t: f32,
    n: vec3f,
    col: vec3f,
};

struct WorldRes {
    col: vec3f,
    hitDist: f32,
};

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var p3 = fract(vec3f(p.x, p.y, p.x) * 0.1031);
    p3 += vec3f(dot(p3, vec3f(p3.y, p3.z, p3.x) + vec3f(33.33)));
    return fract((p3.x + p3.y) * p3.z);
}

fn noise2(p: vec2f) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (vec2f(3.0) - 2.0 * f);
    let a = hash21(i);
    let b = hash21(i + vec2f(1.0, 0.0));
    let c = hash21(i + vec2f(0.0, 1.0));
    let d = hash21(i + vec2f(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

fn fbm4(pIn: vec2f) -> f32 {
    var p = pIn;
    var s = 0.0;
    var a = 0.5;
    for (var i = 0; i < 4; i++) {
        s += a * noise2(p);
        p = vec2f(0.80 * p.x + 0.60 * p.y, -0.60 * p.x + 0.80 * p.y) * 2.03 + vec2f(17.3, 11.7);
        a *= 0.5;
    }
    return s;
}

fn sdBox(p: vec3f, b: vec3f) -> f32 {
    let q = abs(p) - b;
    return length(max(q, vec3f(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

fn sdCylY(p: vec3f, r: f32, h: f32) -> f32 {
    let d = abs(vec2f(length(p.xz), p.y)) - vec2f(r, h);
    return min(max(d.x, d.y), 0.0) + length(max(d, vec2f(0.0)));
}

fn evalHazeCol(rd: vec3f) -> vec3f {
    let dsk = sat(uniforms.dusk);
    let h = sat(rd.y);
    let sunX = sat(0.45 + 0.62 * rd.x);
    let zenith = mix(vec3f(0.055, 0.075, 0.20), vec3f(0.085, 0.095, 0.24), dsk);
    let midLeft = mix(vec3f(0.15, 0.14, 0.30), vec3f(0.22, 0.16, 0.34), dsk);
    let midRight = mix(vec3f(0.42, 0.28, 0.34), vec3f(0.62, 0.36, 0.32), dsk);
    let horizLeft = mix(vec3f(0.28, 0.22, 0.34), vec3f(0.42, 0.27, 0.38), dsk);
    let horizRight = mix(vec3f(0.56, 0.36, 0.28), vec3f(0.76, 0.45, 0.29), dsk);

    let horiz = mix(horizLeft, horizRight, smoothstep(0.10, 0.90, sunX));
    let mid = mix(midLeft, midRight, smoothstep(0.15, 0.94, sunX));
    var col = mix(horiz, mid, smoothstep(0.01, 0.24, h));
    col = mix(col, zenith, smoothstep(0.18, 0.72, h));
    return col;
}

fn evalSky(rd: vec3f, t: f32) -> vec3f {
    let dsk = sat(uniforms.dusk);
    let sunX = sat(0.45 + 0.62 * rd.x);
    var col = evalHazeCol(rd);

    let sunDir = normalize(vec3f(0.66, 0.08, 0.74));
    let sDot = sat(dot(rd, sunDir));
    col += mix(vec3f(0.18, 0.10, 0.06), vec3f(0.32, 0.16, 0.08), dsk) * pow(sDot, 5.0);

    if (rd.y > 0.005) {
        let cUV = rd.xz / (rd.y + 0.19);
        let driftC = vec2f(0.08 * sin(t), 0.05 * cos(t));
        let w1 = fbm4(cUV * vec2f(0.44, 1.45) + vec2f(2.7, -1.5) + driftC);
        let w2 = noise2(cUV * vec2f(1.15, 2.85) + vec2f(w1 * 1.5, -w1 * 0.7));
        var cloud = smoothstep(0.40, 0.76, w1 * 0.68 + w2 * 0.32);
        cloud *= smoothstep(0.01, 0.10, rd.y) * (1.0 - smoothstep(0.45, 0.86, rd.y));
        let cloudLit = mix(vec3f(0.32, 0.20, 0.32), vec3f(0.84, 0.46, 0.32), smoothstep(0.15, 0.88, sunX));
        let cloudShade = mix(vec3f(0.10, 0.10, 0.21), vec3f(0.24, 0.15, 0.24), smoothstep(0.20, 0.90, sunX));
        let cCol = mix(cloudShade, cloudLit, smoothstep(0.30, 0.76, w2));
        col = mix(col, cCol, cloud * 0.64);
    }

    let az = atan2(rd.x, max(rd.z, 0.001));
    let elev = rd.y;
    if (elev > -0.004 && elev < 0.14) {
        let ridgeFar = (0.022 + 0.016 * sin(az * 5.2 + 0.8) + 0.009 * sin(az * 11.4 - 1.2)) * smoothstep(0.02, 0.32, abs(az));
        let ridgeMid = (0.048 + 0.026 * sin(az * 4.1 - 0.5) + 0.014 * cos(az * 9.5 + 2.0)) * smoothstep(0.14, 0.46, abs(az));
        let ridgeNear = (0.074 + 0.028 * sin(az * 3.4 + 1.4) + 0.012 * noise2(vec2f(az * 18.0, 8.2))) * smoothstep(0.32, 0.62, abs(az));

        let mFar = 1.0 - smoothstep(ridgeFar - 0.003, ridgeFar + 0.003, elev);
        let mMid = 1.0 - smoothstep(ridgeMid - 0.003, ridgeMid + 0.003, elev);
        let mNear = 1.0 - smoothstep(ridgeNear - 0.0025, ridgeNear + 0.0025, elev);
        let farCol = mix(vec3f(0.12, 0.12, 0.21), vec3f(0.24, 0.17, 0.23), smoothstep(0.15, 0.90, sunX));
        let midCol = mix(vec3f(0.065, 0.08, 0.14), vec3f(0.15, 0.12, 0.16), smoothstep(0.15, 0.90, sunX));
        let nearCol = mix(vec3f(0.032, 0.048, 0.075), vec3f(0.085, 0.078, 0.10), smoothstep(0.15, 0.90, sunX));
        let pineTex = 0.80 + 0.34 * noise2(vec2f(az * 95.0, elev * 180.0));
        col = mix(col, farCol, mFar * 0.84);
        col = mix(col, midCol, mMid * 0.92);
        col = mix(col, nearCol * pineTex, mNear * 0.98);
    }
    return col;
}

fn mapTorii(q: vec3f, bayMod: f32) -> vec2f {
    let ax = abs(q.x);

    let hFrac = sat(q.y / 4.72);
    let pilX = mix(1.94, 1.78, hFrac);
    let pilR = mix(0.255, 0.212, hFrac);
    var dPil = sdCylY(vec3f(ax - pilX, q.y - 2.34, q.z), pilR, 2.40);
    let dCollar = sdCylY(vec3f(ax - 1.78, q.y - 4.56, q.z), 0.258, 0.075);
    dPil = min(dPil, dCollar);

    let nemBump = 0.018 * (sin(atan2(q.z, ax - 1.94) * 7.0 + bayMod * 3.1) * cos(q.y * 19.0));
    let dNem = sdCylY(vec3f(ax - 1.94, q.y - 0.16, q.z), 0.300 + 0.022 * (1.0 - sat(q.y * 2.1)) + nemBump, 0.44);

    let dNuki = sdBox(vec3f(ax, q.y - 3.74, q.z), vec3f(2.96, 0.145, 0.105));
    let dWedge = sdBox(vec3f(abs(ax - 1.815) - 0.25, q.y - 3.74, q.z), vec3f(0.065, 0.185, 0.125));

    let dStrut = sdBox(vec3f(ax, q.y - 4.22, q.z), vec3f(0.115, 0.42, 0.095));
    let dPlaqueFrame = sdBox(vec3f(ax, q.y - 4.24, q.z), vec3f(0.24, 0.32, 0.128));
    let dPlaqueFace = sdBox(vec3f(ax, q.y - 4.24, abs(q.z) - 0.122), vec3f(0.17, 0.25, 0.018));

    let curve = 0.044 * pow(max(0.0, ax - 0.65), 2.10);
    let tipSlopeShim = max(0.0, (q.y - 4.70 - curve) * 0.42);
    let tipSlopeKas  = max(0.0, (q.y - 4.92 - curve) * 0.55);

    let dShim = sdBox(vec3f(ax, q.y - (4.70 + curve), q.z), vec3f(3.38 + tipSlopeShim, 0.155, 0.185));
    let kasHalfW = 3.68 + tipSlopeKas;
    var dKas = sdBox(vec3f(ax, q.y - (4.94 + curve), q.z), vec3f(kasHalfW, 0.125, 0.265));
    let dKasRim = sdBox(vec3f(ax, q.y - (5.05 + curve), q.z), vec3f(kasHalfW + 0.06, 0.042, 0.295));
    dKas = min(dKas, dKasRim);

    let dRed = min(min(dPil, dNuki), min(dStrut, dShim));
    let dBlack = min(min(dKas, dWedge), dPlaqueFrame);

    var res = vec2f(dRed, 1.0);
    if (dBlack < res.x) { res = vec2f(dBlack, 2.0); }
    if (dNem < res.x)   { res = vec2f(dNem, 3.0); }
    if (dPlaqueFace < res.x) { res = vec2f(dPlaqueFace, 4.0); }
    return res;
}

fn mapToro(q: vec3f) -> vec2f {
    let dBase0 = sdBox(q - vec3f(0.0, 0.09, 0.0), vec3f(0.46, 0.09, 0.46)) - 0.015;
    let dBase1 = sdBox(q - vec3f(0.0, 0.24, 0.0), vec3f(0.36, 0.08, 0.36)) - 0.012;

    let sy = sat((q.y - 0.30) / 0.82);
    let sRad = mix(0.24, 0.165, sin(sy * PI)) + 0.03 * (1.0 - sy);
    let dShaft = sdCylY(q - vec3f(0.0, 0.71, 0.0), sRad, 0.43);

    let cy = sat((q.y - 1.10) / 0.24);
    let cHalf = mix(0.22, 0.36, cy);
    let dChudai = sdBox(q - vec3f(0.0, 1.22, 0.0), vec3f(cHalf, 0.115, cHalf)) - 0.018;

    let qf = q - vec3f(0.0, 1.54, 0.0);
    let dCore = sdBox(qf, vec3f(0.205, 0.195, 0.205));
    let qc = vec3f(abs(qf.x) - 0.22, qf.y, abs(qf.z) - 0.22);
    let dPosts = sdBox(qc, vec3f(0.042, 0.215, 0.042));
    let dLatH = sdBox(vec3f(qf.x, abs(qf.y) - 0.065, qf.z), vec3f(0.222, 0.014, 0.222));
    let dLatV1 = sdBox(vec3f(qf.x, qf.y, qf.z), vec3f(0.015, 0.20, 0.222));
    let dLatV2 = sdBox(vec3f(qf.x, qf.y, qf.z), vec3f(0.222, 0.20, 0.015));
    let dLattice = min(dLatH, min(dLatV1, dLatV2));

    let qr = q - vec3f(0.0, 1.88, 0.0);
    let rh = clamp(qr.y, -0.16, 0.20);
    let rFrac = sat((rh + 0.16) / 0.36);
    let eaveCurl = 0.075 * pow(max(abs(qr.x), abs(qr.z)), 2.0);
    let roofHalf = mix(0.56, 0.15, pow(rFrac, 0.78));
    let dRoof = sdBox(vec3f(qr.x, qr.y - eaveCurl, qr.z), vec3f(roofHalf, 0.16, roofHalf)) - 0.022;
    let dEave = sdBox(q - vec3f(0.0, 1.75, 0.0), vec3f(0.32, 0.04, 0.32));

    let dFinBase = sdCylY(q - vec3f(0.0, 2.07, 0.0), 0.125, 0.045);
    let dHoju = length((q - vec3f(0.0, 2.20, 0.0)) * vec3f(1.15, 0.78, 1.15)) - 0.11;

    var dStone = min(min(dBase0, dBase1), min(dShaft, dChudai));
    dStone = min(dStone, min(min(dPosts, dEave), min(dRoof, min(dFinBase, dHoju))));

    var res = vec2f(dStone, 1.0);
    if (dCore < res.x)    { res = vec2f(dCore, 2.0); }
    if (dLattice < res.x) { res = vec2f(dLattice, 3.0); }
    return res;
}

fn dikeHeight(xz: vec2f) -> f32 {
    let ax = abs(xz.x);
    let ridge = smoothstep(3.45, 4.30, ax) * (1.0 - smoothstep(5.95, 7.15, ax));
    if (ridge <= 0.001) { return -0.35; }
    let angZ = xz.y * (TAU / PERIOD_Z);
    let r1 = 1.0 - abs(sin(angZ * 5.0 + ax * 2.4));
    let r2 = 1.0 - abs(cos(angZ * 9.0 - ax * 3.8 + r1 * 1.1));
    let r3 = 1.0 - abs(sin(angZ * 17.0 + ax * 6.2));
    let crag = 0.22 * r1 * r1 + 0.12 * r2 - 0.06 * r3;
    let localZ = abs(wrapMod(xz.y, TORO_Z) - 0.5 * TORO_Z);
    let padMask = 1.0 - smoothstep(0.45, 0.88, length(vec2f(ax - 4.78, localZ)));
    let rawH = -0.18 + ridge * (0.42 + crag);
    return mix(rawH, 0.45, padMask * 0.88);
}

fn evalLanternLight(p: vec3f, n: vec3f, zScroll: f32, t: f32) -> vec3f {
    let lBoost = 0.24 + 1.20 * sat(uniforms.lanterns);
    let pz = p.z + zScroll;
    let idx = floor(pz / TORO_Z);
    var acc = vec3f(0.0);
    for (var di = -1; di <= 1; di++) {
        let k = idx + f32(di);
        let lz = (k + 0.5) * TORO_Z - zScroll;
        let kMod = wrapMod(k, 4.0);
        let side = select(-1.0, 1.0, p.x >= 0.0);
        let lp = vec3f(side * 4.78, 1.98, lz);
        let toL = lp - p;
        let d2 = dot(toL, toL);
        let invD = inverseSqrt(max(d2, 0.02));
        let ndl = max(dot(n, toL * invD), 0.14);
        let flick = 0.93 + 0.07 * sin(2.0 * t + kMod * 1.9 + side * 1.3);
        let att = 1.0 / (1.0 + 0.24 * d2);
        acc += vec3f(1.65, 0.84, 0.24) * (ndl * att * lBoost * flick);
    }
    return acc;
}

fn traceToriiBays(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32, t: f32, isRefl: bool) -> TraceHit {
    var out = TraceHit(false, tMax, vec3f(0.0, 0.0, -1.0), vec3f(0.0));
    if (ray.z < 0.02) { return out; }

    let pzStart = max(0.0, eye.z) + zScroll;
    let b0 = floor((pzStart - 0.5) / BAY_Z);
    let maxBays = select(8, 5, isRefl);
    let maxSteps = select(20, 14, isRefl);
    let sunDir = normalize(vec3f(0.66, 0.12, 0.74));
    let wth = sat(uniforms.weathering);
    let dsk = sat(uniforms.dusk);

    for (var bk = 0; bk < 8; bk++) {
        if (bk >= maxBays) { break; }
        let bIdx = b0 + f32(bk);
        let bayZ = (bIdx + 0.5) * BAY_Z - zScroll;
        let tEnter = max(0.15, (bayZ - 0.40 - eye.z) / ray.z);
        let tExit  = min(out.t, (bayZ + 0.40 - eye.z) / ray.z);
        if (tEnter >= tExit) { continue; }

        let pMid = eye + ray * (0.5 * (tEnter + tExit));
        if (abs(pMid.x) > 4.25 || pMid.y > 5.85 || pMid.y < -0.55) { continue; }

        let bMod = wrapMod(bIdx, 2.0);
        var tm = tEnter;
        for (var s = 0; s < 20; s++) {
            if (s >= maxSteps || tm >= tExit) { break; }
            let p = eye + ray * tm;
            let q = vec3f(p.x, p.y, p.z - bayZ);
            let res = mapTorii(q, bMod);
            if (res.x < 0.008) {
                out.t = tm;
                out.hit = true;
                let e = 0.005;
                let k1 = vec3f(1.0, -1.0, -1.0);
                let k2 = vec3f(-1.0, -1.0, 1.0);
                let k3 = vec3f(-1.0, 1.0, -1.0);
                let k4 = vec3f(1.0, 1.0, 1.0);
                let n = normalize(
                    k1 * mapTorii(q + k1 * e, bMod).x + k2 * mapTorii(q + k2 * e, bMod).x +
                    k3 * mapTorii(q + k3 * e, bMod).x + k4 * mapTorii(q + k4 * e, bMod).x
                );

                let grain = fbm4(vec2f(q.x * 11.5 + bMod * 4.1, q.y * 1.4 + q.z * 3.0));
                let peel = smoothstep(0.54, 0.84, noise2(vec2f(q.x * 9.5 + q.z * 5.2, q.y * 3.2 + bMod * 7.0)));
                let wetRim = 1.0 - smoothstep(0.08, 0.80, q.y);
                var jointShade = 1.0 - 0.36 * smoothstep(3.45, 3.80, q.y) * (1.0 - smoothstep(3.80, 4.02, q.y));
                jointShade *= 1.0 - 0.32 * smoothstep(4.42, 4.74, q.y) * (1.0 - smoothstep(4.74, 4.92, q.y));

                var albedo = vec3f(0.46, 0.078, 0.036);
                var rough = 0.42;
                if (res.y < 1.5) {
                    let freshRed = vec3f(0.54, 0.088, 0.038);
                    let agedTimber = vec3f(0.18, 0.055, 0.030);
                    albedo = mix(freshRed * (0.84 + 0.24 * grain), agedTimber, peel * (0.14 + 0.42 * wth));
                    albedo = mix(albedo, vec3f(0.06, 0.025, 0.016), wetRim * 0.70);
                    albedo *= jointShade;
                    rough = mix(0.45, 0.18, wetRim);
                } else if (res.y < 2.5) {
                    albedo = mix(vec3f(0.028, 0.030, 0.038), vec3f(0.075, 0.072, 0.082), grain);
                    rough = 0.30;
                } else if (res.y < 3.5) {
                    let barn = fbm4(vec2f(atan2(q.z, abs(q.x) - 1.94) * 9.0, q.y * 16.0 + bMod * 3.0));
                    albedo = mix(vec3f(0.018, 0.020, 0.024), vec3f(0.11, 0.115, 0.078), smoothstep(0.44, 0.76, barn) * (0.45 + 0.55 * wth));
                    albedo = mix(albedo, vec3f(0.025, 0.065, 0.022), smoothstep(0.55, 0.85, grain) * wetRim * 0.75);
                    rough = 0.22;
                } else {
                    let stroke = smoothstep(0.62, 0.86, noise2(vec2f(q.x * 26.0, q.y * 12.0)));
                    let centerMask = (1.0 - smoothstep(0.03, 0.11, abs(q.x))) * (1.0 - smoothstep(0.04, 0.19, abs(q.y - 4.24)));
                    albedo = mix(vec3f(0.022, 0.018, 0.016), vec3f(0.58, 0.40, 0.14), stroke * centerMask);
                    rough = 0.28;
                }

                let ndl = sat(dot(n, sunDir));
                let sunCol = mix(vec3f(0.72, 0.40, 0.26), vec3f(1.06, 0.56, 0.30), dsk);
                let skyAmb = mix(vec3f(0.10, 0.12, 0.24), vec3f(0.32, 0.20, 0.26), sat(n.x * 0.5 + 0.5)) * (0.42 + 0.58 * sat(n.y * 0.5 + 0.5));
                let waterBounce = mix(vec3f(0.18, 0.14, 0.18), vec3f(0.38, 0.24, 0.18), dsk) * sat(-n.y * 0.65 + 0.35) * (0.38 + 0.62 * exp(-q.y * 0.45));
                let lanLit = evalLanternLight(p, n, zScroll, t) * 0.40;

                let hVec = normalize(sunDir - ray);
                let spec = pow(sat(dot(n, hVec)), mix(28.0, 10.0, rough)) * (0.32 - 0.20 * rough);
                let fres = pow(1.0 - sat(dot(n, -ray)), 4.0) * 0.20;
                let envSpec = evalHazeCol(reflect(ray, n)) * fres * (1.0 - rough * 0.6);

                out.n = n;
                out.col = albedo * (skyAmb + sunCol * ndl * 0.88 + waterBounce + lanLit) + sunCol * spec + envSpec;
                break;
            }
            tm += max(0.016, res.x * 0.90);
        }
        if (out.hit) { break; }
    }
    return out;
}

fn traceToroBays(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32, t: f32, isRefl: bool) -> TraceHit {
    var out = TraceHit(false, tMax, vec3f(0.0, 0.0, -1.0), vec3f(0.0));
    if (ray.z < 0.02 || (abs(eye.x) < 3.0 && abs(ray.x) < 0.13)) { return out; }

    let pzStart = max(0.0, eye.z) + zScroll;
    let k0 = floor((pzStart - 0.65) / TORO_Z);
    let maxBays = select(10, 6, isRefl);
    let maxSteps = select(18, 12, isRefl);
    let sunDir = normalize(vec3f(0.66, 0.12, 0.74));
    let dsk = sat(uniforms.dusk);
    let lBoost = 0.28 + 1.22 * sat(uniforms.lanterns);

    for (var kk = 0; kk < 10; kk++) {
        if (kk >= maxBays) { break; }
        let kIdx = k0 + f32(kk);
        let bayZ = (kIdx + 0.5) * TORO_Z - zScroll;
        let tEnter = max(0.15, (bayZ - 0.65 - eye.z) / ray.z);
        let tExit  = min(out.t, (bayZ + 0.65 - eye.z) / ray.z);
        if (tEnter >= tExit) { continue; }

        let pMid = eye + ray * (0.5 * (tEnter + tExit));
        let side = select(-1.0, 1.0, pMid.x >= 0.0);
        if (abs(abs(pMid.x) - 4.78) > 0.76 || pMid.y < 0.36 || pMid.y > 2.86) { continue; }

        let kMod = wrapMod(kIdx, 4.0);
        var tm = tEnter;
        for (var s = 0; s < 18; s++) {
            if (s >= maxSteps || tm >= tExit) { break; }
            let p = eye + ray * tm;
            let q = p - vec3f(side * 4.78, 0.44, bayZ);
            let res = mapToro(q);
            if (res.x < 0.008) {
                out.t = tm;
                out.hit = true;
                if (res.y > 1.5 && res.y < 2.5) {
                    let flick = 0.93 + 0.07 * sin(2.0 * t + kMod * 1.9 + side * 1.3);
                    let coreGlow = 1.0 - smoothstep(0.04, 0.24, length(q.xy - vec2f(0.0, 1.52)));
                    out.n = normalize(q - vec3f(0.0, 1.54, 0.0));
                    out.col = mix(vec3f(1.85, 0.88, 0.20), vec3f(3.30, 2.15, 0.82), coreGlow) * lBoost * flick;
                } else {
                    let e = 0.005;
                    let k1 = vec3f(1.0, -1.0, -1.0);
                    let k2 = vec3f(-1.0, -1.0, 1.0);
                    let k3 = vec3f(-1.0, 1.0, -1.0);
                    let k4 = vec3f(1.0, 1.0, 1.0);
                    let n = normalize(
                        k1 * mapToro(q + k1 * e).x + k2 * mapToro(q + k2 * e).x +
                        k3 * mapToro(q + k3 * e).x + k4 * mapToro(q + k4 * e).x
                    );
                    if (res.y > 2.5) {
                        out.n = n;
                        out.col = vec3f(0.032, 0.020, 0.012) + vec3f(0.24, 0.11, 0.025) * lBoost * 0.25;
                    } else {
                        let gran = fbm4(vec2f(atan2(q.z, q.x) * 4.2 + kMod * 3.0, q.y * 8.5));
                        let pit = noise2(vec2f(atan2(q.z, q.x) * 16.0, q.y * 24.0));
                        let moss = smoothstep(0.35, 0.78, n.y) * smoothstep(0.45, 0.75, gran) * (0.35 + 0.65 * sat(uniforms.weathering));
                        var stone = mix(vec3f(0.09, 0.095, 0.105), vec3f(0.24, 0.23, 0.225), gran) * (0.74 + 0.44 * pit);
                        stone = mix(stone, vec3f(0.055, 0.105, 0.042), moss * 0.78);

                        let inBox = 1.0 - smoothstep(0.18, 0.48, length(q - vec3f(0.0, 1.54, 0.0)));
                        let flick = 0.93 + 0.07 * sin(2.0 * t + kMod * 1.9 + side * 1.3);
                        let ndl = sat(dot(n, sunDir));
                        let sunCol = mix(vec3f(0.68, 0.40, 0.26), vec3f(0.98, 0.54, 0.30), dsk);
                        let skyAmb = mix(vec3f(0.11, 0.13, 0.25), vec3f(0.30, 0.20, 0.26), sat(n.x * 0.5 + 0.5)) * (0.42 + 0.58 * sat(n.y * 0.5 + 0.5));
                        let innerWarm = vec3f(2.2, 1.12, 0.30) * inBox * lBoost * flick * (0.35 + 0.65 * sat(-n.y + 0.5));
                        out.n = n;
                        out.col = stone * (skyAmb + sunCol * ndl * 0.72 + innerWarm);
                    }
                }
                break;
            }
            tm += max(0.014, res.x * 0.90);
        }
        if (out.hit) { break; }
    }
    return out;
}

fn traceDikes(eye: vec3f, ray: vec3f, tMax: f32, zScroll: f32, t: f32, isRefl: bool) -> TraceHit {
    var out = TraceHit(false, tMax, vec3f(0.0, 1.0, 0.0), vec3f(0.0));
    if (ray.z < 0.02 || (abs(eye.x) < 3.0 && abs(ray.x) < 0.11)) { return out; }

    var tA = 0.25;
    var tB = min(tMax, select(32.0, 18.0, isRefl));
    if (abs(ray.y) > 0.0001) {
        let ty0 = (-0.18 - eye.y) / ray.y;
        let ty1 = (0.72 - eye.y) / ray.y;
        tA = max(tA, min(ty0, ty1));
        tB = min(tB, max(ty0, ty1));
    } else if (eye.y < -0.18 || eye.y > 0.72) {
        return out;
    }
    if (tA >= tB) { return out; }

    var tm = tA;
    let maxSteps = select(18, 10, isRefl);
    for (var i = 0; i < 18; i++) {
        if (i >= maxSteps || tm >= tB) { break; }
        var p = eye + ray * tm;
        let ax = abs(p.x);
        if (ax < 3.35 || ax > 7.20) {
            tm += 0.42;
            continue;
        }
        let h = dikeHeight(vec2f(p.x, p.z + zScroll));
        let d = p.y - h;
        if (d < 0.020) {
            tm -= max(0.0, 0.020 - d) * 0.5;
            p = eye + ray * tm;
            let e = 0.035;
            let wp = vec2f(p.x, p.z + zScroll);
            let hx = dikeHeight(wp + vec2f(e, 0.0)) - dikeHeight(wp - vec2f(e, 0.0));
            let hz = dikeHeight(wp + vec2f(0.0, e)) - dikeHeight(wp - vec2f(0.0, e));
            var n = normalize(vec3f(-hx, 2.0 * e, -hz));

            let azD = wp.y * (TAU / PERIOD_Z);
            let wpPer = vec2f(wp.x * 2.4 + 2.6 * cos(azD), 2.6 * sin(azD) + wp.x * 0.7);
            let crag = fbm4(wpPer);
            let grit = noise2(wpPer * 4.5);
            n = normalize(n + vec3f((grit - 0.5) * 0.42, 0.0, (crag - 0.5) * 0.42));

            let wet = 1.0 - smoothstep(0.02, 0.28, p.y);
            let moss = smoothstep(0.48, 0.84, n.y) * smoothstep(0.44, 0.76, crag) * smoothstep(0.10, 0.36, p.y);
            var rock = mix(vec3f(0.016, 0.019, 0.024), vec3f(0.068, 0.066, 0.072), crag) * (0.65 + 0.55 * grit);
            rock = mix(rock, vec3f(0.024, 0.062, 0.018), moss * (0.45 + 0.55 * sat(uniforms.weathering)));
            rock *= mix(1.0, 0.48, wet);

            let sunDir = normalize(vec3f(0.66, 0.12, 0.74));
            let ndl = sat(dot(n, sunDir));
            let sunCol = mix(vec3f(0.68, 0.40, 0.26), vec3f(0.98, 0.54, 0.30), sat(uniforms.dusk));
            let skyAmb = vec3f(0.11, 0.12, 0.20) * (0.42 + 0.58 * sat(n.y));
            let lanLit = evalLanternLight(p, n, zScroll, t) * 0.72;
            let refl = reflect(ray, n);
            let wetSpec = pow(sat(dot(refl, sunDir)), 20.0) * (0.14 + 0.44 * wet);
            let envWet = evalHazeCol(refl) * pow(1.0 - sat(dot(n, -ray)), 4.0) * (0.08 + 0.26 * wet);

            out.t = tm;
            out.n = n;
            out.col = rock * (skyAmb + sunCol * ndl * 0.62 + lanLit) + sunCol * wetSpec + envWet;
            out.hit = true;
            break;
        }
        tm += max(0.075, d * 0.68);
    }
    return out;
}

fn traceWorld(eye: vec3f, ray: vec3f, zScroll: f32, t: f32, isRefl: bool) -> WorldRes {
    var bestT = 90.0;
    var col = evalSky(ray, t);

    let hTorii = traceToriiBays(eye, ray, bestT, zScroll, t, isRefl);
    if (hTorii.hit) {
        bestT = hTorii.t;
        col = hTorii.col;
    }
    let hToro = traceToroBays(eye, ray, bestT, zScroll, t, isRefl);
    if (hToro.hit) {
        bestT = hToro.t;
        col = hToro.col;
    }
    let hDike = traceDikes(eye, ray, bestT, zScroll, t, isRefl);
    if (hDike.hit) {
        bestT = hDike.t;
        col = hDike.col;
    }

    if (bestT < 89.0) {
        let pHit = eye + ray * bestT;
        let hazeCol = evalHazeCol(normalize(vec3f(ray.x, max(ray.y, 0.03), ray.z)));
        let distFog = 1.0 - exp(-bestT * mix(0.010, 0.022, sat(uniforms.mist)));
        col = mix(col, hazeCol, distFog * 0.62);

        if (!isRefl) {
            let lowY = 1.0 - smoothstep(0.05, 1.25, max(0.0, pHit.y));
            let dikeBand = smoothstep(2.2, 4.4, abs(pHit.x)) * (1.0 - smoothstep(5.4, 7.6, abs(pHit.x)));
            let farCorridor = smoothstep(14.0, 34.0, bestT) * (1.0 - smoothstep(1.6, 3.6, abs(pHit.x)));
            let azM = (pHit.z + zScroll) * (TAU / PERIOD_Z);
            let mTex = noise2(vec2f(pHit.x * 0.55 + 0.65 * cos(azM) + 0.15 * sin(t), 0.65 * sin(azM) + 0.12 * cos(t)));
            let mistAmt = lowY * max(dikeBand * 0.34, farCorridor * 0.55) * smoothstep(0.28, 0.82, mTex) * sat(uniforms.mist);
            let mistCol = mix(vec3f(0.28, 0.25, 0.34), vec3f(0.56, 0.40, 0.36), sat(0.45 + 0.55 * ray.x));
            col = mix(col, mistCol, sat(mistAmt));
        }
    }
    return WorldRes(col, bestT);
}

fn evalWaterNormal(wp: vec2f, zScroll: f32, t: f32) -> vec3f {
    let rAmp = (0.0045 + 0.0125 * sat(uniforms.ripple)) * (0.78 + 0.44 * sat(uniforms.tide));
    let kz1 = TAU / PERIOD_Z;
    let p1 = wp.x * 1.4 + wp.y * (kz1 * 6.0) - t * 1.0;
    let p2 = wp.x * -2.2 + wp.y * (kz1 * 11.0) + t * 2.0;
    let p3 = wp.x * 3.6 + wp.y * (kz1 * 19.0) - t * 2.0;
    let p4 = wp.x * -5.4 + wp.y * (kz1 * 30.0) + t * 3.0;

    var gx = rAmp * (
        0.55 * 1.4 * cos(p1) +
        0.38 * -2.2 * cos(p2) +
        0.24 * 3.6 * cos(p3) +
        0.14 * -5.4 * cos(p4)
    );
    var gz = rAmp * (
        0.55 * (kz1 * 6.0) * cos(p1) +
        0.38 * (kz1 * 11.0) * cos(p2) +
        0.24 * (kz1 * 19.0) * cos(p3) +
        0.14 * (kz1 * 30.0) * cos(p4)
    );

    let localZ = wrapMod(wp.y, BAY_Z) - 0.5 * BAY_Z;
    let dPil = vec2f(abs(wp.x) - 1.94, localZ);
    let rPil = length(dPil);
    if (rPil > 0.24 && rPil < 1.80) {
        let ringEnv = (1.0 - smoothstep(0.28, 1.80, rPil)) * smoothstep(0.24, 0.34, rPil);
        let ringSlope = cos(rPil * 18.0 - t * 2.0) * ringEnv * (0.012 + 0.016 * sat(uniforms.tide));
        let dir = dPil / max(rPil, 0.001);
        gx += sign(wp.x) * dir.x * ringSlope;
        gz += dir.y * ringSlope;
    }

    return normalize(vec3f(-gx, 1.0, -gz));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f {
    let res = max(uniforms.resolution, vec2f(1.0));
    let uv = (pos.xy - 0.5 * res) / min(res.y, res.x * 1.24);
    let t = uniforms.time * TAU;

    let zScroll = uniforms.travel * PERIOD_Z;
    let waterY = -0.04 + 0.10 * sat(uniforms.tide);

    let dr = sat(uniforms.drift) - 0.5;
    let eye = vec3f(
        0.24 * dr,
        1.72 + 0.08 * sin(t) + 0.05 * sat(uniforms.tide),
        -4.15
    );
    let lookAt = vec3f(
        -0.06 * dr,
        1.92 + 0.04 * cos(t),
        14.0
    );
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let fov = 0.96;
    let ray = normalize(fwd * fov + right * uv.x + up * uv.y);

    let wRes = traceWorld(eye, ray, zScroll, t, false);
    var finalCol = wRes.col;

    if (ray.y < -0.001) {
        let tWater = (waterY - eye.y) / ray.y;
        if (tWater > 0.15 && tWater < wRes.hitDist) {
            let pw = eye + ray * tWater;
            let wp = vec2f(pw.x, pw.z + zScroll);

            let distFade = 1.0 / (1.0 + 0.026 * tWater);
            let wnRaw = evalWaterNormal(wp, zScroll, t);
            let wn = normalize(mix(vec3f(0.0, 1.0, 0.0), wnRaw, 0.35 + 0.65 * distFade));

            var reflRay = reflect(ray, wn);
            reflRay.y = max(reflRay.y, 0.002);
            reflRay = normalize(reflRay);

            let rRes = traceWorld(pw + vec3f(0.0, 0.02, 0.0), reflRay, zScroll, t, true);
            let lanGlow = evalLanternLight(pw, wn, zScroll, t) * 0.24;

            let cosTheta = sat(dot(-ray, wn));
            let fres = 0.06 + 0.90 * pow(1.0 - cosTheta, 3.8);
            let localZ = wrapMod(wp.y, BAY_Z) - 0.5 * BAY_Z;
            let nearSolid = max(
                1.0 - smoothstep(0.28, 1.35, length(vec2f(abs(pw.x) - 1.94, localZ))),
                smoothstep(2.95, 3.85, abs(pw.x))
            );
            var waterBody = mix(vec3f(0.012, 0.018, 0.032), vec3f(0.032, 0.028, 0.026), nearSolid);
            let azW = wp.y * (TAU / PERIOD_Z);
            let foam = nearSolid * smoothstep(0.46, 0.80, noise2(vec2f(wp.x * 4.2 + 3.2 * cos(azW), 3.2 * sin(azW) - 0.4 * sin(t)))) * 0.12;
            waterBody += vec3f(0.24, 0.22, 0.26) * foam;

            var waterCol = mix(waterBody + lanGlow * 0.45, rRes.col * 0.90 + lanGlow * 0.26, sat(fres * 1.15));

            let dikeMist = smoothstep(2.2, 4.4, abs(pw.x)) * (1.0 - smoothstep(5.5, 7.8, abs(pw.x)));
            let corridorMist = smoothstep(14.0, 36.0, tWater) * (1.0 - smoothstep(1.8, 4.0, abs(pw.x)));
            let mNoise = noise2(vec2f(pw.x * 0.50 + 0.65 * cos(azW) + 0.12 * sin(t), 0.65 * sin(azW) - 0.10 * cos(t)));
            let mFac = max(dikeMist * 0.34, corridorMist * 0.56) * smoothstep(0.28, 0.82, mNoise) * sat(uniforms.mist);
            let mistCol = mix(vec3f(0.28, 0.25, 0.34), vec3f(0.56, 0.40, 0.36), sat(0.45 + 0.55 * ray.x));
            waterCol = mix(waterCol, mistCol, sat(mFac));

            let farWater = smoothstep(28.0, 78.0, tWater);
            let horizCol = evalHazeCol(normalize(vec3f(ray.x, 0.008, ray.z)));
            waterCol = mix(waterCol, horizCol, farWater * 0.82);

            finalCol = waterCol;
        }
    }

    return vec4f(max(finalCol, vec3f(0.0)), 1.0);
}

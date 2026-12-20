struct Uniforms {
    data : array<vec4<f32>, 3>,
};
@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const ROOM_R : f32 = 8.4;
const DOME_Y : f32 = 4.65;
const SLIT_AZ : f32 = 0.56;

fn sat(x : f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x : f32) -> f32 { return x * x; }
fn wrapMod(x : f32, m : f32) -> f32 { return x - m * floor(x / m); }

fn rot2(p : vec2<f32>, a : f32) -> vec2<f32> {
    let c = cos(a);
    let s = sin(a);
    return vec2<f32>(c * p.x - s * p.y, s * p.x + c * p.y);
}

fn hash21(p : vec2<f32>) -> f32 {
    var p3 = fract(vec3<f32>(p.x, p.y, p.x) * 0.1031);
    p3 += vec3<f32>(dot(p3, vec3<f32>(p3.y, p3.z, p3.x) + vec3<f32>(33.33)));
    return fract((p3.x + p3.y) * p3.z);
}

fn noise2(p : vec2<f32>) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (vec2<f32>(3.0) - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2<f32>(1.0, 0.0)), u.x),
        mix(hash21(i + vec2<f32>(0.0, 1.0)), hash21(i + vec2<f32>(1.0, 1.0)), u.x),
        u.y
    );
}

fn fbm4(pIn : vec2<f32>) -> f32 {
    var p = pIn;
    var s = 0.0;
    var a = 0.5;
    for (var i : i32 = 0; i < 4; i = i + 1) {
        s += a * noise2(p);
        p = vec2<f32>(0.80 * p.x + 0.60 * p.y, -0.60 * p.x + 0.80 * p.y) * 2.03 + vec2<f32>(13.7, 9.3);
        a *= 0.5;
    }
    return s;
}

fn sdBox(p : vec3<f32>, b : vec3<f32>) -> f32 {
    let q = abs(p) - b;
    return length(max(q, vec3<f32>(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// ---------- Deep Midnight Sky & Luminous Milky Way Core ----------
fn evalMilkyWay(rd : vec3<f32>, t : f32, starlight : f32) -> vec3<f32> {
    let sBoost = 0.38 + 1.15 * sat(starlight);
    let elev = sat(rd.y);
    var sky = mix(vec3<f32>(0.018, 0.032, 0.072), vec3<f32>(0.004, 0.009, 0.025), pow(elev, 0.72));

    let az = atan2(rd.x, max(rd.z, 0.001));
    let el = asin(clamp(rd.y, -1.0, 1.0));
    let gUV = rot2(vec2<f32>(az - 0.48, el - 0.56), -0.36);

    let band = exp(-sq((gUV.x + 0.10 * sin(gUV.y * 2.8)) * 4.4));
    let c1 = fbm4(gUV * vec2<f32>(5.4, 3.8) + vec2<f32>(1.9, -0.6));
    let c2 = fbm4(gUV * vec2<f32>(13.5, 9.2) + vec2<f32>(c1 * 1.9, -c1 * 1.3));
    let rift = smoothstep(0.32, 0.72, c2) * exp(-sq(gUV.x * 7.8));

    let coreV = vec2<f32>(gUV.x * 3.4, (gUV.y + 0.16) * 2.6);
    let coreMask = exp(-dot(coreV, coreV));
    let dustCol = mix(vec3<f32>(0.08, 0.15, 0.30), vec3<f32>(0.24, 0.19, 0.22), sat(coreMask * 1.15 + smoothstep(0.48, 0.86, c1) * 0.45));
    sky += dustCol * band * (0.28 + 0.85 * c1) * (1.0 - 0.76 * rift) * sBoost * 0.72;
    sky += vec3<f32>(0.28, 0.20, 0.18) * coreMask * (0.40 + 0.65 * c1) * (1.0 - 0.60 * rift) * 0.36 * sBoost;

    let s1 = vec2<f32>(az * 54.0, el * 54.0);
    let i1 = floor(s1);
    let f1 = fract(s1) - vec2<f32>(0.5);
    let h1 = hash21(i1);
    if (h1 > 0.72) {
        let j1 = (vec2<f32>(hash21(i1 + vec2<f32>(3.7)), hash21(i1 + vec2<f32>(9.2))) - vec2<f32>(0.5)) * 0.68;
        let d1 = f1 - j1;
        let tw = 0.78 + 0.22 * sin(t * 2.0 + h1 * 47.0);
        let st = exp(-dot(d1, d1) * 165.0) * smoothstep(0.72, 0.995, h1) * tw;
        let stCol = mix(vec3<f32>(0.76, 0.88, 1.18), vec3<f32>(1.18, 0.95, 0.74), fract(h1 * 19.0));
        sky += stCol * st * 2.5 * sBoost;
    }

    let s2 = vec2<f32>(az * 124.0, el * 124.0);
    let i2 = floor(s2);
    let f2 = fract(s2) - vec2<f32>(0.5);
    let h2 = hash21(i2 + vec2<f32>(41.0, 17.0));
    if (h2 > 0.70) {
        let j2 = (vec2<f32>(hash21(i2 + vec2<f32>(5.1)), hash21(i2 + vec2<f32>(12.8))) - vec2<f32>(0.5)) * 0.64;
        let d2 = f2 - j2;
        let st2 = exp(-dot(d2, d2) * 145.0) * smoothstep(0.70, 0.99, h2) * (0.35 + 0.95 * band);
        sky += vec3<f32>(0.84, 0.90, 1.06) * st2 * 1.45 * sBoost;
    }

    let s3 = vec2<f32>(az * 235.0, el * 235.0);
    let i3 = floor(s3);
    let f3 = fract(s3) - vec2<f32>(0.5);
    let h3 = hash21(i3 + vec2<f32>(83.0, 29.0));
    if (h3 > 0.76) {
        let st3 = exp(-dot(f3, f3) * 110.0) * smoothstep(0.76, 0.99, h3) * (0.20 + 1.15 * band);
        sky += vec3<f32>(0.78, 0.85, 1.02) * st3 * 0.85 * sBoost;
    }
    return sky;
}

// ---------- Warm Tungsten Pilaster Sconce Ring + Cool Starlight Slit Illumination ----------
fn evalRotundaLights(p : vec3<f32>, n : vec3<f32>, lamps : f32, starlight : f32) -> vec3<f32> {
    let lBoost = 0.25 + 1.18 * sat(lamps);
    let sBoost = 0.35 + 0.95 * sat(starlight);
    let ang = atan2(p.x, p.z);
    let bayStep = TAU / 12.0;
    let pierIdx = floor(ang / bayStep);
    var acc = vec3<f32>(0.0);
    for (var di : i32 = -1; di <= 1; di = di + 1) {
        let aL = (pierIdx + f32(di) + 0.5) * bayStep;
        let lp = vec3<f32>(sin(aL) * 7.88, 2.48, cos(aL) * 7.88);
        let toL = lp - p;
        let d2 = dot(toL, toL);
        let invD = inverseSqrt(max(d2, 0.06));
        let ndl = max(dot(n, toL * invD), 0.10);
        let att = 1.0 / (1.0 + 0.11 * d2);
        acc += vec3<f32>(1.95, 1.10, 0.40) * (ndl * att * lBoost);
    }
    let aMez = (pierIdx + 0.5) * bayStep;
    let mp = vec3<f32>(sin(aMez) * 7.65, 4.68, cos(aMez) * 7.65);
    let toM = mp - p;
    let dm2 = dot(toM, toM);
    let ndm = max(dot(n, toM * inverseSqrt(max(dm2, 0.12))), 0.05);
    acc += vec3<f32>(1.15, 0.62, 0.22) * (ndm / (1.0 + 0.16 * dm2)) * lBoost * 0.65;

    let slitDir = normalize(vec3<f32>(0.16, 0.88, 0.44));
    let nds = sat(dot(n, slitDir) * 0.65 + 0.35);
    acc += vec3<f32>(0.14, 0.25, 0.50) * sBoost * nds;
    return acc;
}

// ---------- Metallic Specular Helper for Burnished Brass & Dark Cast Iron ----------
fn evalRotundaSpec(p : vec3<f32>, n : vec3<f32>, v : vec3<f32>, roughPow : f32, bBoost : f32, lamps : f32, starlight : f32) -> vec3<f32> {
    let lBoost = 0.25 + 1.18 * sat(lamps);
    let sBoost = 0.35 + 0.95 * sat(starlight);
    let ang = atan2(p.x, p.z);
    let bayStep = TAU / 12.0;
    let pierIdx = floor(ang / bayStep);
    var spec = vec3<f32>(0.0);
    for (var di : i32 = -1; di <= 1; di = di + 1) {
        let aL = (pierIdx + f32(di) + 0.5) * bayStep;
        let lp = vec3<f32>(sin(aL) * 7.88, 2.48, cos(aL) * 7.88);
        let toL = lp - p;
        let d2 = dot(toL, toL);
        let lDir = toL * inverseSqrt(max(d2, 0.06));
        let h = normalize(lDir + v);
        let sp = pow(sat(dot(n, h)), roughPow);
        spec += vec3<f32>(1.95, 1.24, 0.54) * (sp / (1.0 + 0.045 * d2)) * lBoost;
    }
    let slitDir = normalize(vec3<f32>(0.18, 0.86, 0.47));
    let hs = normalize(slitDir + v);
    let spSky = pow(sat(dot(n, hs)), roughPow * 0.85);
    spec += vec3<f32>(0.75, 0.90, 1.25) * spSky * sBoost * 1.15;
    return spec * bBoost;
}

// ---------- Central Ornate Cast-Iron Pier & Brass/Gunmetal Equatorial Refractor Telescope ----------
fn mapTelescope(p : vec3<f32>, domeYaw : f32, elAng : f32) -> vec2<f32> {
    let oct = max(max(abs(p.x), abs(p.z)), (abs(p.x) + abs(p.z)) * 0.7071);
    let dPlinth0 = max(oct - 1.08, abs(p.y - 0.10) - 0.10) - 0.018;
    let dPlinth1 = max(oct - 0.88, abs(p.y - 0.30) - 0.12) - 0.022;
    let dPlinth2 = max(oct - 0.72, abs(p.y - 0.52) - 0.12) - 0.020;

    let pierW = mix(0.60, 0.43, sat((p.y - 0.58) / 3.05));
    var dCol = max(oct - pierW, abs(p.y - 2.12) - 1.56) - 0.018;
    let fluteZ = 0.012 * cos(p.x * 54.0);
    let fluteX = 0.012 * cos(p.z * 54.0);
    let recZ = max(max(abs(p.x) - 0.22, abs(p.y - 2.12) - 1.12), (pierW - 0.075 + fluteZ) - abs(p.z));
    let recX = max(max(abs(p.z) - 0.22, abs(p.y - 2.12) - 1.12), (pierW - 0.075 + fluteX) - abs(p.x));
    dCol = max(dCol, -min(recZ, recX));

    let bAng = wrapMod(atan2(p.x, p.z) + PI / 8.0, TAU / 8.0) - PI / 8.0;
    let bR = length(p.xz);
    let bLoc = vec2<f32>(bR * cos(bAng), bR * sin(bAng));
    let dBoltsLo = length(vec3<f32>(bLoc.x - 0.96, p.y - 0.21, bLoc.y)) - 0.042;
    let dBoltsHi = length(vec3<f32>(bLoc.x - 0.57, p.y - 3.74, bLoc.y)) - 0.032;

    let dCap0 = max(oct - 0.56, abs(p.y - 3.68) - 0.09) - 0.015;
    let dCap1 = max(oct - 0.64, abs(p.y - 3.85) - 0.08) - 0.018;
    let dPier = min(min(min(dPlinth0, dPlinth1), min(dPlinth2, dCol)), min(min(dCap0, dCap1), min(dBoltsLo, dBoltsHi)));

    var pEq = p - vec3<f32>(0.0, 4.38, 0.0);
    let pEq1 = rot2(pEq.xz, -domeYaw);
    let pEq2 = rot2(pEq1, SLIT_AZ);
    pEq = vec3<f32>(pEq2.x, pEq.y, pEq2.y);

    let dCheekL = sdBox(pEq - vec3<f32>(-0.30, 0.06, 0.0), vec3<f32>(0.09, 0.44, 0.34)) - 0.03;
    let dCheekR = sdBox(pEq - vec3<f32>(0.30, 0.06, 0.0), vec3<f32>(0.09, 0.44, 0.34)) - 0.03;
    let dBasePlate = sdBox(pEq - vec3<f32>(0.0, -0.34, 0.0), vec3<f32>(0.42, 0.11, 0.38)) - 0.025;
    let dFork = min(min(dCheekL, dCheekR), dBasePlate);

    let polarAxis = normalize(vec3<f32>(0.0, 0.72, -0.69));
    let pOff = pEq - vec3<f32>(0.0, 0.14, 0.0);
    let pAlong = dot(pOff, polarAxis);
    let pRad = length(pOff - polarAxis * pAlong);
    let dPolar = max(pRad - 0.21, abs(pAlong) - 0.58) - 0.018;
    let dTrunnion = max(length(pEq.yz - vec2<f32>(0.40, 0.0)) - 0.13, abs(pEq.x) - 0.56);
    let dIron = min(min(dPier, dFork), min(dPolar, dTrunnion));

    var q = p - vec3<f32>(0.0, 4.82, 0.0);
    let q1 = rot2(q.xz, -domeYaw);
    let q2 = rot2(q1, SLIT_AZ);
    q = vec3<f32>(q2.x, q.y, q2.y);
    let tubeAxis = vec3<f32>(0.0, sin(elAng), cos(elAng));
    let tubeUp = vec3<f32>(0.0, cos(elAng), -sin(elAng));

    let along = dot(q, tubeAxis);
    let rTube = length(q - tubeAxis * along);

    let barrelR = mix(0.24, 0.34, sat((along + 2.25) / 4.83));
    let dBarrel = max(rTube - barrelR, abs(along - 0.16) - 2.42);

    let dewR = mix(0.355, 0.375, sat((along - 2.52) / 0.96));
    let dDew = max(rTube - dewR, abs(along - 3.00) - 0.48);
    let dTail0 = max(rTube - mix(0.16, 0.245, sat((along + 2.75) / 0.55)), abs(along + 2.48) - 0.28);
    let dTail1 = max(rTube - 0.105, abs(along + 3.02) - 0.30);
    let dEyepiece = max(rTube - 0.068, abs(along + 3.38) - 0.14);
    let ringZ = wrapMod(along + 2.15, 1.08) - 0.54;
    let dRings = max(rTube - (barrelR + 0.030), max(abs(ringZ) - 0.052, abs(along - 0.15) - 2.44));

    let qFind = q - tubeUp * 0.42;
    let fAlong = dot(qFind, tubeAxis);
    let fRad = length(qFind - tubeAxis * fAlong);
    let dFinder = max(fRad - 0.075, abs(fAlong + 1.10) - 1.08);
    let qStrut = q - tubeUp * 0.24;
    let sAlong = dot(qStrut, tubeAxis);
    let sH = dot(qStrut, tubeUp);
    let sSide = abs(qStrut.x);
    let dStrut1 = max(max(abs(sAlong + 1.72) - 0.035, abs(sH) - 0.22), sSide - 0.035);
    let dStrut2 = max(max(abs(sAlong + 0.48) - 0.035, abs(sH) - 0.22), sSide - 0.035);

    let cwAxis = normalize(vec3<f32>(0.32, -cos(elAng), -sin(elAng) * 0.72));
    let cwAlong = dot(q, cwAxis);
    let cwRad = length(q - cwAxis * cwAlong);
    let dCwRod = max(cwRad - 0.048, abs(cwAlong - 1.18) - 1.18);
    let dCwDisc1 = max(cwRad - 0.36, abs(cwAlong - 1.72) - 0.13) - 0.015;
    let dCwDisc2 = max(cwRad - 0.34, abs(cwAlong - 2.00) - 0.11) - 0.015;

    let qWh = pEq - vec3<f32>(-0.46, 0.34, -0.04);
    let rWh = length(qWh.yz);
    let whAng = atan2(qWh.y, qWh.z);
    let spokes = abs(sin(whAng * 3.0)) * rWh - 0.026;
    let dWheelRim = max(abs(rWh - 0.48) - 0.042, abs(qWh.x) - 0.042) - 0.008;
    let dWheelIn = max(abs(rWh - 0.36) - 0.018, abs(qWh.x) - 0.032);
    let dWheelSpk = max(max(spokes, rWh - 0.48), abs(qWh.x) - 0.024);
    let dWheelHub = max(rWh - 0.11, abs(qWh.x) - 0.068);
    let dWheel = min(min(min(dWheelRim, dWheelIn), dWheelSpk), dWheelHub);

    let qDial1 = p - vec3<f32>(0.0, 1.32, -0.53);
    let rDial1 = length(qDial1.xy);
    let dPierDial1 = min(max(abs(rDial1 - 0.22) - 0.028, abs(qDial1.z) - 0.045), max(rDial1 - 0.075, abs(qDial1.z) - 0.065));
    let qDial2 = p - vec3<f32>(0.0, 1.88, -0.49);
    let rDial2 = length(qDial2.xy);
    let dPierDial2 = max(abs(rDial2 - 0.14) - 0.024, abs(qDial2.z) - 0.040);
    let dGovRod = max(length(p.xz - vec2<f32>(0.0, -0.50)) - 0.022, abs(p.y - 2.35) - 1.10);

    var dBrass = min(min(dDew, min(dTail0, min(dTail1, dEyepiece))), min(dRings, dFinder));
    dBrass = min(dBrass, min(min(dStrut1, dStrut2), min(dCwRod, min(dCwDisc1, dCwDisc2))));
    dBrass = min(dBrass, min(dWheel, min(min(dPierDial1, dPierDial2), dGovRod)));

    var res = vec2<f32>(dIron, 1.0);
    if (dBrass < res.x)  { res = vec2<f32>(dBrass, 2.0); }
    if (dBarrel < res.x) { res = vec2<f32>(dBarrel, 3.0); }
    return res;
}

struct TraceOut {
    col : vec3<f32>,
    dist : f32,
};

fn traceRoom(eye : vec3<f32>, ray : vec3<f32>, domeYaw : f32, elAng : f32, t : f32, isRefl : bool, starlight : f32, lamps : f32, brass : f32) -> TraceOut {
    var bestT = 60.0;
    var bestCol = evalMilkyWay(ray, t, starlight);
    let bBoost = 0.50 + 0.80 * sat(brass);
    let lBoost = 0.25 + 1.18 * sat(lamps);
    let sBoost = 0.35 + 0.95 * sat(starlight);

    // 1. Hemispherical Riveted Steel & Patinated Bronze Observatory Dome
    let oc = eye - vec3<f32>(0.0, DOME_Y, 0.0);
    let b = dot(oc, ray);
    let c = dot(oc, oc) - ROOM_R * ROOM_R;
    let disc = b * b - c;
    if (disc > 0.0) {
        let tSph = -b + sqrt(disc);
        if (tSph > 0.1 && tSph < bestT) {
            let hp = eye + ray * tSph;
            if (hp.y >= DOME_Y - 0.05) {
                var loc = hp - vec3<f32>(0.0, DOME_Y, 0.0);
                let locXZ = rot2(loc.xz, -domeYaw);
                let slitXZ = rot2(locXZ, SLIT_AZ);
                let slitLoc = vec3<f32>(slitXZ.x, loc.y, slitXZ.y);
                let slitHalfW = 1.32;
                let inSlit = (abs(slitLoc.x) < slitHalfW && slitLoc.z > -0.95 && slitLoc.y > 0.12);
                if (!inSlit) {
                    bestT = tSph;
                    let nLoc = normalize(-slitLoc);
                    let azD = atan2(slitLoc.x, slitLoc.z);
                    let elD = asin(clamp(slitLoc.y / ROOM_R, 0.0, 1.0));

                    let ribU = fract(azD * 20.0 / TAU) - 0.5;
                    let ringU = fract(elD * 7.0 / (0.5 * PI)) - 0.5;
                    let ribMask = 1.0 - smoothstep(0.035, 0.075, abs(ribU));
                    let ribEdge = smoothstep(0.035, 0.085, abs(ribU)) * (1.0 - smoothstep(0.085, 0.14, abs(ribU)));
                    let ringMask = 1.0 - smoothstep(0.028, 0.062, abs(ringU));
                    let girderDist = abs(abs(slitLoc.x) - (slitHalfW + 0.18));
                    let isGirder = (girderDist < 0.22 && slitLoc.z > -1.4);

                    let tanAz = normalize(vec3<f32>(cos(azD), 0.0, -sin(azD)));
                    let tanEl = normalize(cross(tanAz, nLoc));
                    let bumpAz = clamp(ribU * 14.0, -1.0, 1.0) * ribEdge * 0.38;
                    let bumpEl = clamp(ringU * 16.0, -1.0, 1.0) * ringMask * 0.28;
                    var n = normalize(nLoc + tanAz * bumpAz + tanEl * bumpEl);
                    let nXZ = rot2(n.xz, domeYaw - SLIT_AZ);
                    n = vec3<f32>(nXZ.x, n.y, nXZ.y);

                    let plateN = fbm4(vec2<f32>(azD * 8.0, elD * 12.0));
                    let panelVar = hash21(vec2<f32>(floor(azD * 20.0 / TAU), floor(elD * 7.0 / (0.5 * PI))));
                    let patSteel = mix(vec3<f32>(0.038, 0.030, 0.025), vec3<f32>(0.115, 0.088, 0.068), plateN * 0.72 + panelVar * 0.28);
                    let ribCol = vec3<f32>(0.032, 0.028, 0.026);
                    var domeCol = mix(patSteel, ribCol, max(ribMask, ringMask) * 0.65);
                    if (isGirder) {
                        let flange = 1.0 - smoothstep(0.02, 0.06, abs(girderDist - 0.12));
                        domeCol = mix(vec3<f32>(0.075, 0.085, 0.105), vec3<f32>(0.16, 0.18, 0.22), flange * 0.65 + plateN * 0.35);
                    }
                    let baseBounce = exp(-max(0.0, hp.y - DOME_Y) * 0.55);
                    let lit = evalRotundaLights(hp, n, lamps, starlight) * (0.72 + 0.55 * baseBounce) + vec3<f32>(0.022, 0.028, 0.048);
                    let sp = evalRotundaSpec(hp, n, -ray, select(18.0, 32.0, isGirder), select(0.28, 0.55, isGirder), lamps, starlight);
                    let slitRim = exp(-abs(abs(slitLoc.x) - slitHalfW) * 2.8) * sBoost;
                    bestCol = domeCol * lit + sp + vec3<f32>(0.24, 0.36, 0.62) * slitRim * select(0.22, 0.65, isGirder);
                }
            }
        }
    }

    // 2. Circular Lower Classical Stone Rotunda Wall, Deep Shadowed Arches & Single Centered Pilaster Sconces
    let aCyl = dot(ray.xz, ray.xz);
    if (aCyl > 1e-5) {
        let bCyl = dot(eye.xz, ray.xz);
        let cCyl = dot(eye.xz, eye.xz) - ROOM_R * ROOM_R;
        let dCyl = bCyl * bCyl - aCyl * cCyl;
        if (dCyl > 0.0) {
            let tWall = (-bCyl + sqrt(dCyl)) / aCyl;
            if (tWall > 0.1 && tWall < bestT) {
                let hp = eye + ray * tWall;
                if (hp.y >= 0.0 && hp.y <= DOME_Y + 0.05) {
                    bestT = tWall;
                    let n = normalize(vec3<f32>(-hp.x, 0.0, -hp.z));
                    let ang = atan2(hp.x, hp.z);
                    let bayStep = TAU / 12.0;
                    let bayU = wrapMod(ang + 0.5 * bayStep, bayStep) - 0.5 * bayStep;
                    let bayX = bayU * ROOM_R;
                    let bayIdx = floor((ang + 0.5 * bayStep) / bayStep);

                    let archR = length(vec2<f32>(bayX / 1.38, max(0.0, hp.y - 2.38) / 1.32));
                    let inArch = (archR < 1.0 && hp.y > 0.10);
                    let archMolding = 1.0 - smoothstep(0.0, 0.085, abs(archR - 1.02));

                    let stoneN = fbm4(vec2<f32>(ang * 16.0, hp.y * 2.8));
                    var col = mix(vec3<f32>(0.068, 0.060, 0.052), vec3<f32>(0.145, 0.128, 0.108), stoneN);

                    if (inArch) {
                        let recessAO = 0.28 + 0.72 * smoothstep(0.0, 0.45, 1.0 - archR);
                        let topShadow = smoothstep(2.25, 3.75, hp.y);
                        let topShade = 1.0 - topShadow;
                        if (hp.y < 1.28) {
                            let panelU = fract(bayX * 1.45) - 0.5;
                            let panelEdge = 1.0 - smoothstep(0.34, 0.44, abs(panelU));
                            let panelTrim = 1.0 - smoothstep(0.02, 0.06, abs(hp.y - 1.24));
                            col = vec3<f32>(0.062, 0.032, 0.016) * (0.72 + 0.35 * stoneN) * (0.72 + 0.28 * panelEdge);
                            col += vec3<f32>(0.05, 0.028, 0.014) * panelTrim;
                        } else if (wrapMod(bayIdx, 2.0) < 0.5) {
                            let inFrame = (abs(bayX) < 0.88 && hp.y > 1.48 && hp.y < 2.52);
                            if (inFrame) {
                                let border = (abs(bayX) > 0.81 || hp.y < 1.55 || hp.y > 2.45);
                                if (border) {
                                    col = vec3<f32>(0.18, 0.12, 0.05) * bBoost;
                                } else {
                                    let isDarkMap = (wrapMod(bayIdx, 4.0) < 1.5);
                                    let cUV = vec2<f32>(bayX, hp.y - 2.00);
                                    let cr = length(cUV);
                                    let cRings = 1.0 - smoothstep(0.0, 0.016, min(abs(cr - 0.38), abs(cr - 0.22)));
                                    let cCross = 1.0 - smoothstep(0.0, 0.014, min(abs(cUV.x), abs(cUV.y)));
                                    let pTex = fbm4(cUV * 12.0);
                                    if (isDarkMap) {
                                        col = mix(vec3<f32>(0.022, 0.030, 0.048), vec3<f32>(0.048, 0.058, 0.082), pTex);
                                        col += vec3<f32>(0.28, 0.22, 0.11) * max(cRings, cCross * 0.65);
                                    } else {
                                        col = mix(vec3<f32>(0.12, 0.095, 0.065), vec3<f32>(0.20, 0.16, 0.11), pTex);
                                        col *= (1.0 - 0.35 * max(cRings, cCross * 0.6));
                                    }
                                    let pv = vec2<f32>(bayX * 1.4, (hp.y - 2.45) * 1.6);
                                    let picPool = exp(-dot(pv, pv));
                                    col *= (0.45 + 0.95 * picPool);
                                }
                            } else {
                                let wallStars = smoothstep(0.94, 0.99, hash21(floor(vec2<f32>(bayX * 26.0, hp.y * 26.0))));
                                col = vec3<f32>(0.018, 0.022, 0.032) * (0.7 + 0.4 * stoneN) + vec3<f32>(0.16, 0.14, 0.09) * wallStars * 0.55;
                            }
                        } else {
                            let shelfU = fract((hp.y - 1.28) * 2.25);
                            let shelfBar = 1.0 - smoothstep(0.0, 0.09, min(shelfU, 1.0 - shelfU));
                            let bColIdx = floor(bayX * 13.0);
                            let bRowIdx = floor((hp.y - 1.28) * 2.25);
                            let bh = hash21(vec2<f32>(bColIdx, bRowIdx));
                            let bHLim = 0.62 + 0.26 * hash21(vec2<f32>(bColIdx + 7.1, bRowIdx + 3.3));
                            let hasBook = (shelfU > 0.08 && shelfU < bHLim && bh > 0.22);
                            let spine = mix(vec3<f32>(0.045, 0.020, 0.012), vec3<f32>(0.14, 0.075, 0.038), fract(bh * 7.3));
                            col = select(vec3<f32>(0.014, 0.010, 0.008), spine, hasBook);
                            col = mix(col, vec3<f32>(0.042, 0.022, 0.011), shelfBar);
                            col *= (0.35 + 0.65 * topShade);
                        }
                        col *= (0.55 + 0.45 * recessAO);
                    } else {
                        let course = 1.0 - smoothstep(0.0, 0.028, abs(fract(hp.y * 2.1) - 0.5));
                        let capTrim = 1.0 - smoothstep(0.0, 0.08, abs(hp.y - 3.92));
                        col *= (1.0 - 0.22 * course) * (1.0 + 0.25 * archMolding + 0.28 * capTrim);
                    }

                    let lit = evalRotundaLights(hp, n, lamps, starlight);
                    bestCol = col * (lit + vec3<f32>(0.018, 0.022, 0.034));

                    let pierU = wrapMod(ang, bayStep) - 0.5 * bayStep;
                    let pierX = pierU * ROOM_R;
                    let scDist = length(vec2<f32>(pierX, hp.y - 2.48));
                    if (scDist < 0.42) {
                        let globe = 1.0 - smoothstep(0.06, 0.145, scDist);
                        let halo = exp(-scDist * 7.8) * 0.62;
                        bestCol += vec3<f32>(2.8, 1.55, 0.55) * halo * lBoost;
                        bestCol = mix(bestCol, vec3<f32>(4.2, 2.75, 1.25) * lBoost, globe);
                    }
                    if (inArch && wrapMod(bayIdx, 2.0) < 0.5) {
                        if (abs(bayX) < 0.24 && abs(hp.y - 2.57) < 0.022) {
                            bestCol = vec3<f32>(0.26, 0.19, 0.08) * bBoost;
                        }
                        let plDist = length(vec2<f32>(bayX * 0.85, (hp.y - 2.53) * 2.2));
                        if (plDist < 0.34 && hp.y < 2.56) {
                            bestCol += vec3<f32>(0.85, 0.56, 0.22) * exp(-plDist * 7.5) * 0.34 * lBoost;
                        }
                    }
                }
            }
        }

        // 3. Cantilevered Dark-Oak Mezzanine Gallery Fascia + Fine Wrought-Iron Balustrade
        let cRail = dot(eye.xz, eye.xz) - 7.30 * 7.30;
        let dRail = bCyl * bCyl - aCyl * cRail;
        if (dRail > 0.0) {
            let tRail = (-bCyl + sqrt(dRail)) / aCyl;
            if (tRail > 0.1 && tRail < bestT) {
                let hp = eye + ray * tRail;
                if (hp.y >= 4.22 && hp.y <= 5.40) {
                    let ang = atan2(hp.x, hp.z);
                    let isFascia = (hp.y < 4.54);
                    let isTopRail = (hp.y > 5.30);
                    let isMidRail = (hp.y > 5.14 && hp.y < 5.20);
                    let isPicket = (abs(fract(ang * 180.0 / TAU) - 0.5) < 0.10);
                    let isPost = (abs(fract(ang * 12.0 / TAU) - 0.5) < 0.025);
                    if (isFascia || isTopRail || isMidRail || isPicket || isPost) {
                        bestT = tRail;
                        let n = normalize(vec3<f32>(-hp.x, 0.0, -hp.z));
                        var matCol = select(vec3<f32>(0.020, 0.020, 0.022), vec3<f32>(0.068, 0.044, 0.026), isFascia);
                        if (isFascia) {
                            let mold = 1.0 - smoothstep(0.0, 0.028, abs(hp.y - 4.46));
                            matCol *= (0.85 + 0.35 * mold);
                        }
                        let lit = evalRotundaLights(hp, n, lamps, starlight) * 0.72 + vec3<f32>(0.03, 0.038, 0.062);
                        let sp = evalRotundaSpec(hp, n, -ray, 28.0, select(0.42, 0.18, isFascia), lamps, starlight);
                        bestCol = matCol * lit + sp + select(vec3<f32>(0.0), vec3<f32>(0.18, 0.13, 0.07) * bBoost * 0.28, isTopRail);
                    }
                }
            }
        }
    }

    // Mezzanine dark-oak soffit underside with iron corbel ribs
    if (ray.y > 0.01) {
        let tMez = (4.22 - eye.y) / ray.y;
        if (tMez > 0.1 && tMez < bestT) {
            let hp = eye + ray * tMez;
            let rH = length(hp.xz);
            if (rH >= 7.28 && rH <= ROOM_R) {
                bestT = tMez;
                let ang = atan2(hp.x, hp.z);
                let corbel = 1.0 - smoothstep(0.02, 0.06, abs(fract(ang * 24.0 / TAU) - 0.5));
                let lit = evalRotundaLights(hp, vec3<f32>(0.0, -1.0, 0.0), lamps, starlight);
                bestCol = mix(vec3<f32>(0.055, 0.032, 0.016), vec3<f32>(0.024, 0.022, 0.024), corbel) * (lit + vec3<f32>(0.02, 0.02, 0.03));
            }
        }
    }

    // 4. Colossal Cast-Iron Pier & Burnished Antique Brass/Gunmetal Equatorial Refractor Telescope
    let ocT = eye - vec3<f32>(0.0, 3.85, 0.0);
    let bT = dot(ocT, ray);
    let cT = dot(ocT, ocT) - 4.75 * 4.75;
    let dT = bT * bT - cT;
    if (dT > 0.0) {
        let sqD = sqrt(dT);
        let t0 = max(0.15, -bT - sqD);
        let t1 = min(bestT, -bT + sqD);
        if (t0 < t1) {
            var tm = t0;
            let maxS = select(44, 22, isRefl);
            for (var i : i32 = 0; i < 44; i = i + 1) {
                if (i >= maxS || tm >= t1) { break; }
                let p = eye + ray * tm;
                let resT = mapTelescope(p, domeYaw, elAng);
                if (resT.x < 0.006) {
                    bestT = tm;
                    let e = 0.0045;
                    let k1 = vec3<f32>(1.0, -1.0, -1.0);
                    let k2 = vec3<f32>(-1.0, -1.0, 1.0);
                    let k3 = vec3<f32>(-1.0, 1.0, -1.0);
                    let k4 = vec3<f32>(1.0, 1.0, 1.0);
                    let n = normalize(
                        k1 * mapTelescope(p + k1 * e, domeYaw, elAng).x +
                        k2 * mapTelescope(p + k2 * e, domeYaw, elAng).x +
                        k3 * mapTelescope(p + k3 * e, domeYaw, elAng).x +
                        k4 * mapTelescope(p + k4 * e, domeYaw, elAng).x
                    );

                    let v = -ray;
                    let lit = evalRotundaLights(p, n, lamps, starlight);
                    let refl = reflect(ray, n);
                    let fres = pow(1.0 - sat(dot(n, v)), 3.4);
                    let pat = fbm4(vec2<f32>(atan2(p.z, p.x) * 5.0, p.y * 4.6));
                    let tarnish = fbm4(vec2<f32>(p.x * 9.5 + pat * 1.4, p.y * 8.5 - p.z * 7.0));
                    let envRefl = mix(vec3<f32>(0.42, 0.25, 0.10) * lBoost, vec3<f32>(0.32, 0.48, 0.85) * sBoost, smoothstep(-0.15, 0.65, refl.y));

                    if (resT.y < 1.5) {
                        let rivet = smoothstep(0.72, 0.95, sin(p.y * 28.0) * sin(atan2(p.z, p.x) * 32.0));
                        var iron = mix(vec3<f32>(0.010, 0.011, 0.012), vec3<f32>(0.038, 0.032, 0.024), pat * 0.62 + tarnish * 0.28 + rivet * 0.16);
                        iron = mix(iron, vec3<f32>(0.024, 0.034, 0.028), smoothstep(0.62, 0.90, tarnish) * 0.38);
                        let sp = evalRotundaSpec(p, n, v, 38.0, 0.24 * (0.55 + 0.65 * pat), lamps, starlight);
                        bestCol = iron * (lit * 0.76 + vec3<f32>(0.018, 0.022, 0.032)) + sp * vec3<f32>(0.75, 0.70, 0.62) + envRefl * fres * 0.22;
                    } else if (resT.y < 2.5) {
                        let degTick = 0.5 + 0.5 * sin(atan2(p.y - 4.72, p.z) * 72.0);
                        let engrave = select(1.0, 0.80 + 0.20 * degTick, p.y > 4.0 && p.y < 5.3);
                        let brassBase = mix(vec3<f32>(0.036, 0.025, 0.009), vec3<f32>(0.145, 0.100, 0.032), pat * 0.68 + (1.0 - tarnish) * 0.32) * engrave * bBoost;
                        let brassF0 = mix(vec3<f32>(0.72, 0.52, 0.18), vec3<f32>(1.12, 0.85, 0.35), pat) * engrave * bBoost;
                        let spBroad = evalRotundaSpec(p, n, v, 18.0, 0.48 * (0.65 + 0.35 * (1.0 - tarnish)), lamps, starlight);
                        let spSharp = evalRotundaSpec(p, n, v, 86.0, 1.70, lamps, starlight);
                        bestCol = brassBase * (lit * 0.76 + vec3<f32>(0.028, 0.022, 0.010))
                            + brassF0 * (spBroad * 0.42 + spSharp * 0.88)
                            + brassF0 * envRefl * (0.18 + 0.75 * fres);
                    } else {
                        let gunmetal = mix(vec3<f32>(0.012, 0.015, 0.022), vec3<f32>(0.038, 0.042, 0.052), pat);
                        let spSharp = evalRotundaSpec(p, n, v, 64.0, 1.15, lamps, starlight);
                        let spBroad = evalRotundaSpec(p, n, v, 16.0, 0.32, lamps, starlight);
                        bestCol = gunmetal * (lit * 0.82 + vec3<f32>(0.025, 0.035, 0.058))
                            + vec3<f32>(0.85, 0.92, 1.08) * (spSharp * 0.72 + spBroad * 0.26)
                            + envRefl * (0.14 + 0.72 * fres);
                    }
                    break;
                }
                tm += max(0.012, resT.x * 0.86);
            }
        }
    }

    return TraceOut(bestCol, bestT);
}

@fragment
fn main(@builtin(position) pos : vec4<f32>) -> @location(0) vec4<f32> {
    let res = max(uniforms.data[0].xy, vec2<f32>(1.0));
    let time = uniforms.data[0].z;
    let orbit = uniforms.data[0].w;
    let track = uniforms.data[1].x;
    let altitude = uniforms.data[1].y;
    let starlight = uniforms.data[1].z;
    let lamps = uniforms.data[1].w;
    let brass = uniforms.data[2].x;
    let polish = uniforms.data[2].y;
    let motes = uniforms.data[2].z;

    let uv = (pos.xy - 0.5 * res) / min(res.y, res.x * 1.24);
    let t = time * TAU;

    let camYaw = (sat(orbit) - 0.5) * 0.78;
    let alt = sat(altitude) - 0.5;
    let camR = 6.55;
    let eye = vec3<f32>(
        sin(camYaw) * camR,
        2.28 + 0.55 * alt + 0.05 * sin(t),
        -cos(camYaw) * camR
    );
    let lookAt = vec3<f32>(
        0.0,
        3.62 + 0.30 * alt,
        0.0
    );
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3<f32>(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.78 + right * uv.x + up * uv.y);

    let domeYaw = (sat(track) - 0.5) * 0.55;
    let elAng = 0.68 + 0.16 * (sat(track) - 0.5);

    let mainHit = traceRoom(eye, ray, domeYaw, elAng, t, false, starlight, lamps, brass);
    var col = mainHit.col;
    var roomDist = mainHit.dist;

    if (ray.y < -0.001) {
        let tFl = -eye.y / ray.y;
        if (tFl > 0.1 && tFl < roomDist) {
            let pw = eye + ray * tFl;
            let r = length(pw.xz);
            if (r <= ROOM_R + 0.05) {
                let ang = atan2(pw.x, pw.z);
                let marble = fbm4(pw.xz * 0.82);
                let vein1 = pow(1.0 - sat(abs(fbm4(pw.xz * 2.15 + vec2<f32>(marble * 1.8, -marble * 1.1)) - 0.5) * 3.4), 5.0);
                let vein2 = pow(1.0 - sat(abs(fbm4(pw.xz * 4.4 - vec2<f32>(marble * 1.4, marble * 1.6)) - 0.5) * 3.8), 6.0);

                let r1 = abs(r - 1.28);
                let r2 = abs(r - 2.68);
                let r3 = abs(r - 3.35);
                let r4 = abs(r - 5.45);
                let ringMask = 1.0 - smoothstep(0.018, 0.045, min(min(r1, r2), min(r3, r4)));

                let starAng8 = wrapMod(ang + PI / 8.0, TAU / 8.0) - PI / 8.0;
                let starEdge8 = 2.68 - abs(starAng8) * 5.0;
                let inStar8 = select(0.0, 1.0, r > 1.28 && r < starEdge8);
                let starFacet = select(0.48, 0.95, starAng8 > 0.0);
                let starOutline = (1.0 - smoothstep(0.0, 0.038, abs(r - starEdge8))) * step(1.28, r);
                let radTicks = select(0.0, 1.0, r > 2.68 && r < 3.35 && abs(fract(ang * 48.0 / TAU) - 0.5) < 0.035);
                let brassMask = sat(max(max(ringMask, starOutline * 0.9), max(inStar8 * starFacet * 0.72, radTicks * 0.65)));

                let obsidian = mix(vec3<f32>(0.010, 0.013, 0.018), vec3<f32>(0.038, 0.042, 0.050), marble * 0.55)
                    + vec3<f32>(0.14, 0.14, 0.15) * (vein1 * 0.58 + vein2 * 0.30);
                let inlay = vec3<f32>(0.38, 0.27, 0.10) * (0.50 + 0.80 * sat(brass));
                let floorCol = mix(obsidian, inlay, brassMask);

                let flN = normalize(vec3<f32>((marble - 0.5) * 0.014, 1.0, (vein1 - 0.5) * 0.014));
                let rRay = reflect(ray, flN);
                let reflHit = traceRoom(pw + vec3<f32>(0.0, 0.02, 0.0), rRay, domeYaw, elAng, t, true, starlight, lamps, brass);

                let lit = evalRotundaLights(pw, flN, lamps, starlight);
                let floorSpec = evalRotundaSpec(pw, flN, -ray, mix(36.0, 18.0, brassMask), mix(0.85, 0.55, brassMask), lamps, starlight);
                let fres = 0.09 + 0.78 * pow(1.0 - sat(dot(flN, -ray)), 2.8);
                let pAmt = sat(polish) * mix(0.84, 0.42, brassMask);
                col = mix(floorCol * (lit + vec3<f32>(0.018, 0.022, 0.032)), reflHit.col * 0.88, fres * pAmt) + floorSpec * sat(polish) * 0.62;
                roomDist = tFl;
            }
        }
    }

    let mBoost = sat(motes);
    if (mBoost > 0.01) {
        let mUV = uv * 24.0 + vec2<f32>(0.18 * sin(t), 0.14 * cos(t));
        let mC = floor(mUV);
        let mF = fract(mUV) - vec2<f32>(0.5);
        let mH = hash21(mC + vec2<f32>(13.0, 29.0));
        if (mH > 0.87) {
            let j = (vec2<f32>(hash21(mC + vec2<f32>(2.1)), hash21(mC + vec2<f32>(7.7))) - vec2<f32>(0.5)) * 0.68;
            let md = mF - j;
            let mGlow = exp(-dot(md, md) * 620.0) * (0.45 + 0.55 * sin(2.0 * t + mH * 33.0));
            col += mix(vec3<f32>(1.55, 1.08, 0.48), vec3<f32>(0.72, 0.92, 1.40), fract(mH * 13.0)) * mGlow * mBoost * 0.52;
        }
    }

    return vec4<f32>(max(col, vec3<f32>(0.0)), 1.0);
}

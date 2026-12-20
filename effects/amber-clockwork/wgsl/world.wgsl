struct Uniforms {
    data : array<vec4<f32>, 3>,
};
@group(0) @binding(0) var<uniform> uniforms : Uniforms;

const PI : f32 = 3.14159265359;
const TAU : f32 = 6.28318530718;
const BAY_Z : f32 = 6.0;
const PERIOD_Z : f32 = 12.0;

fn sat(x : f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x : f32) -> f32 { return x * x; }
fn wrapMod(x : f32, m : f32) -> f32 { return x - m * floor(x / m); }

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

fn noise2Z(p : vec2<f32>, repY : f32) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (vec2<f32>(3.0) - 2.0 * f);
    let y0 = wrapMod(i.y, repY);
    let y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2<f32>(i.x, y0)), hash21(vec2<f32>(i.x + 1.0, y0)), u.x),
        mix(hash21(vec2<f32>(i.x, y1)), hash21(vec2<f32>(i.x + 1.0, y1)), u.x),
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

fn sdSeg2(p : vec2<f32>, a : vec2<f32>, b : vec2<f32>) -> f32 {
    let pa = p - a;
    let ba = b - a;
    let h = clamp(dot(pa, ba) / max(1e-6, dot(ba, ba)), 0.0, 1.0);
    return length(pa - ba * h);
}

// ---------- Colossal Backlit Amber Roman-Numeral Rose-Window Clock Face ----------
fn shadeClockRoseWall(p : vec3<f32>, gearTurn : f32, sunbeams : f32, dialGlow : f32) -> vec3<f32> {
    let c = p.xy - vec2<f32>(0.0, 4.85);
    let r = length(c);
    let gBoost = 0.35 + 1.05 * sat(dialGlow);

    let ashlar = fbm4(p.xy * 1.45);
    let jointX = 1.0 - smoothstep(0.0, 0.035, abs(fract(p.x * 1.1 + 0.5 * floor(p.y * 2.2)) - 0.5));
    let jointY = 1.0 - smoothstep(0.0, 0.035, abs(fract(p.y * 2.2) - 0.5));
    let stoneShade = (0.72 + 0.38 * ashlar) * (1.0 - 0.32 * max(jointX, jointY));
    var wallCol = vec3<f32>(0.095, 0.082, 0.068) * stoneShade;
    let lowArch = length(vec2<f32>(p.x * 1.1, max(0.0, p.y - 1.65)));
    if (p.y < 3.1 && lowArch < 1.35) {
        wallCol *= 0.42;
    }
    let rimGlow = exp(-max(0.0, r - 2.48) * 1.55) * gBoost;
    wallCol = wallCol * 0.62 + vec3<f32>(0.28, 0.16, 0.06) * rimGlow;

    if (r > 2.66) {
        return wallCol;
    }
    if (r > 2.48) {
        let bevel = 0.65 + 0.35 * cos((r - 2.48) / 0.18 * PI);
        return vec3<f32>(0.08, 0.065, 0.052) * bevel + vec3<f32>(0.18, 0.10, 0.04) * gBoost * 0.35;
    }

    let ang = atan2(c.x, c.y);
    let radial = r / 2.48;
    let glassTex = 0.86 + 0.22 * fbm4(c * 3.8);
    var glass = mix(vec3<f32>(1.52, 1.02, 0.38), vec3<f32>(0.84, 0.42, 0.12), pow(radial, 1.30)) * glassTex * gBoost;
    let dSpot = c - vec2<f32>(0.45, 0.55);
    let sunSpot = exp(-dot(dSpot, dSpot) * 0.55);
    glass += vec3<f32>(0.55, 0.38, 0.16) * sunSpot * gBoost * (0.35 + 0.65 * sat(sunbeams));

    let ring1 = abs(radial - 0.96);
    let ring2 = abs(radial - 0.72);
    let ring3 = abs(radial - 0.42);
    let ring4 = abs(radial - 0.13);
    let secAng = wrapMod(ang + PI / 12.0, TAU / 12.0) - PI / 12.0;
    let spokeW = abs(secAng) * max(r, 0.05);
    let minuteTick = abs(wrapMod(ang, TAU / 60.0) - TAU / 120.0) * r;

    var isLead = (ring1 < 0.025) || (ring2 < 0.024) || (ring3 < 0.018) || (ring4 < 0.028)
        || (spokeW < 0.040 && radial > 0.13)
        || (minuteTick < 0.018 && radial > 0.90 && radial < 0.96);

    if (!isLead && radial > 0.75 && radial < 0.92) {
        let hr = floor(wrapMod(ang + PI / 12.0, TAU) / (TAU / 12.0));
        let uNum = secAng * r / 0.22;
        let vNum = (radial - 0.835) / 0.08;
        var stroke = 1.0;
        if (abs(uNum) < 0.13) { stroke = 0.0; }
        if (wrapMod(hr, 3.0) < 0.5 && abs(abs(uNum) - 0.34) < 0.11) { stroke = 0.0; }
        if (hr > 3.5 && hr < 8.5 && abs(abs(uNum) - (0.14 + 0.22 * (vNum + 1.0) * 0.5)) < 0.095) { stroke = 0.0; }
        if (hr < 0.5 || hr > 8.5) {
            let xArm = min(abs(uNum - 0.28 * vNum), abs(uNum + 0.28 * vNum));
            if (xArm < 0.10) { stroke = 0.0; }
        }
        if (stroke < 0.5) { isLead = true; }
    }

    let minAng = gearTurn * TAU + 0.65;
    let hrAng = 2.15 + 0.11 * sin(gearTurn * TAU);
    let dMin = vec2<f32>(sin(minAng), cos(minAng));
    let dHr  = vec2<f32>(sin(hrAng), cos(hrAng));
    let distMin = sdSeg2(c, -dMin * 0.45, dMin * 2.18);
    let distHr  = sdSeg2(c, -dHr * 0.34, dHr * 1.52);
    let spadeMin = length(c - dMin * 1.78);
    let spadeHr  = length(c - dHr * 1.18);
    if (distMin < 0.092 || distHr < 0.128 || spadeMin < 0.18 || spadeHr < 0.21 || r < 0.28) {
        return vec3<f32>(0.012, 0.009, 0.008);
    }

    if (isLead) {
        return vec3<f32>(0.022, 0.016, 0.012);
    }
    return glass;
}

// ---------- Gothic Clock Tower Cathedral Architecture SDF ----------
fn mapCathedral(p : vec3<f32>, zScroll : f32) -> vec2<f32> {
    let pz = p.z + zScroll;
    let bz = wrapMod(pz, BAY_Z);
    let dBayZ = min(bz, BAY_Z - bz);
    let ax = abs(p.x);

    let naveRoof = 9.45 - 0.26 * pow(ax, 1.42);
    let aisleRoof = 7.45 - 0.22 * sq(max(0.0, ax - 5.2));
    let vaultY = mix(naveRoof, aisleRoof, smoothstep(4.2, 5.1, ax));
    var dVault = vaultY - p.y;

    let diag = abs(ax * 0.64 - abs(bz - 0.5 * BAY_Z));
    let ribT = (1.0 - smoothstep(0.12, 0.30, dBayZ)) * 0.32;
    let ribD = (1.0 - smoothstep(0.10, 0.24, diag)) * 0.20 * (1.0 - smoothstep(3.6, 4.7, ax));
    dVault -= max(ribT, ribD) * smoothstep(5.4, 7.2, p.y);

    let winZ = abs(bz - 0.5 * BAY_Z);
    let winArch = length(vec2<f32>(winZ / 0.72, max(0.0, p.y - 5.4) / 1.45));
    let inLancet = select(0.0, 1.0, winArch < 1.0 && p.y > 2.65 && p.y < 6.95);
    let dOuter = (6.65 + 0.38 * inLancet) - ax;
    let dWinGlass = 6.92 - ax;

    let plinth = (1.0 - smoothstep(0.55, 0.85, p.y)) * 0.14 + (1.0 - smoothstep(0.0, 0.18, abs(p.y - 5.55))) * 0.14;
    let pierBox = vec2<f32>(abs(ax - 4.65) - (0.48 + plinth), dBayZ - (0.48 + plinth));
    let dPier = length(max(pierBox, vec2<f32>(0.0))) + min(max(pierBox.x, pierBox.y), 0.0) - 0.04;

    let arcCut = length(vec2<f32>(bz - 0.5 * BAY_Z, max(0.0, p.y - 4.45))) - 2.15;
    let dSpandrel = max(abs(ax - 4.65) - 0.42, max(4.35 - p.y, -arcCut));

    let dBalc = sdBox(vec3<f32>(ax - 4.65, p.y - 3.05, bz - 0.5 * BAY_Z), vec3<f32>(0.46, 0.48, 2.55));
    let dWalkway = sdBox(vec3<f32>(ax, p.y + 0.15, 0.0), vec3<f32>(1.28, 0.15, 40.0));
    let dSideFloor = p.y - (-0.85);
    let dFloor = min(dWalkway, dSideFloor);

    let dGantry = sdBox(vec3<f32>(ax - 3.10, p.y - 7.15, 0.0), vec3<f32>(0.12, 0.14, 40.0));
    let dRailTop = sdBox(vec3<f32>(ax - 1.24, p.y - 0.82, 0.0), vec3<f32>(0.035, 0.035, 40.0));
    let dRailPost = sdBox(vec3<f32>(ax - 1.24, p.y - 0.40, wrapMod(pz, 1.5) - 0.75), vec3<f32>(0.032, 0.42, 0.032));
    let frameZ = abs(bz - 0.5 * BAY_Z);
    let dFrameCol = sdBox(vec3<f32>(ax - 3.10, p.y - 3.2, abs(frameZ - 1.55)), vec3<f32>(0.13, 3.9, 0.13));
    let dFrameBeam = sdBox(vec3<f32>(ax - 3.10, abs(p.y - 3.5) - 2.4, frameZ), vec3<f32>(0.12, 0.12, 1.68));

    let dStone = min(min(dVault, dOuter), min(min(dPier, dSpandrel), min(dBalc, dFloor)));
    let dIron = min(min(dGantry, min(dRailTop, dRailPost)), min(dFrameCol, dFrameBeam));

    var res = vec2<f32>(dStone, 1.0);
    if (dIron < res.x) { res = vec2<f32>(dIron, 2.0); }
    if (inLancet > 0.5 && dWinGlass < res.x) { res = vec2<f32>(dWinGlass, 3.0); }
    return res;
}

// ---------- True Extruded 3D Clockwork Gear SDF ----------
fn sdOneGear3D(zy : vec2<f32>, xFromPlane : f32, xFromAxleC : f32, rPitch : f32, nTeeth : f32, rotAng : f32) -> vec2<f32> {
    let lim = rPitch + 0.24;
    if (abs(zy.x) > lim || abs(zy.y) > lim) {
        return vec2<f32>(max(length(zy) - (rPitch + 0.06), abs(xFromPlane) - 0.12), 1.0);
    }
    let r = length(zy);
    if (r > lim) {
        return vec2<f32>(max(r - (rPitch + 0.06), abs(xFromPlane) - 0.12), 1.0);
    }

    let ang = atan2(zy.y, zy.x) - rotAng;
    let toothWave = clamp(cos(ang * nTeeth) * 2.1, -1.0, 1.0) * 0.5 + 0.5;
    let outerR = rPitch - 0.044 + 0.086 * toothWave;

    let rimIn = rPitch * 0.72;
    let hubR = rPitch * 0.25;
    let axleR = max(0.085, rPitch * 0.115);

    let spAng = wrapMod(ang + PI / 6.0, TAU / 6.0) - PI / 6.0;
    let spHalfW = mix(rPitch * 0.082, rPitch * 0.056, sat((r - hubR) / max(0.01, rimIn - hubR)));
    let dSpoke = abs(spAng) * r - spHalfW;
    let dWinRad = max(hubR - r, r - rimIn);
    let dWindow = max(dWinRad, -dSpoke);

    let d2D = max((r - outerR) * 0.55, -dWindow);

    let qGear = vec2<f32>(d2D, abs(xFromPlane) - 0.095);
    let dGear = length(max(qGear, vec2<f32>(0.0))) + min(max(qGear.x, qGear.y), 0.0) - 0.014;

    let qBoss = vec2<f32>(r - hubR * 0.86, abs(xFromPlane) - 0.155);
    let dBoss = length(max(qBoss, vec2<f32>(0.0))) + min(max(qBoss.x, qBoss.y), 0.0) - 0.012;

    let qAxle = vec2<f32>(r - axleR, abs(xFromAxleC) - 0.44);
    let dAxle = length(max(qAxle, vec2<f32>(0.0))) + min(max(qAxle.x, qAxle.y), 0.0) - 0.008;

    let dBody = min(dGear, dBoss);
    if (dAxle < dBody) {
        return vec2<f32>(dAxle, 2.0);
    }
    return vec2<f32>(dBody, 1.0);
}

struct GearEval {
    dist : f32,
    part : f32,
    localZY : vec2<f32>,
    bMod : f32,
};

fn mapGearTrain3D(p : vec3<f32>, gx : f32, axleCenter : f32, zScroll : f32, planeI : i32, gearTurn : f32) -> GearEval {
    let hpz = p.z + zScroll;
    let bay = floor(hpz / BAY_Z);
    let bz = hpz - (bay + 0.5) * BAY_Z;
    let bMod = wrapMod(bay, 2.0);

    let xFromPlane = p.x - gx;
    let xFromAxleC = p.x - axleCenter;
    let baseTurn = gearTurn * TAU;

    let zFlip = select(-1.0, 1.0, planeI == 0);
    let yShift = select(1.28 - 0.12 * bMod, 0.14 * bMod, planeI == 0);
    let zy = vec2<f32>(bz * zFlip, p.y - yShift);

    let ph1 = 0.15;
    let ph2 = 5.54706;
    let ph3 = 0.25920;

    let c1 = vec2<f32>(-0.58, 1.48);
    let c2 = vec2<f32>(0.6588, 3.2495);
    let c3 = vec2<f32>(-0.1227, 4.1601);

    let r1 = sdOneGear3D(zy - c1, xFromPlane, xFromAxleC, 1.44, 36.0, baseTurn + ph1);
    let r2 = sdOneGear3D(zy - c2, xFromPlane, xFromAxleC, 0.72, 18.0, -2.0 * baseTurn + ph2);
    let r3 = sdOneGear3D(zy - c3, xFromPlane, xFromAxleC, 0.48, 12.0, 3.0 * baseTurn + ph3);

    var best = r1;
    var bestZY = zy - c1;
    if (r2.x < best.x) { best = r2; bestZY = zy - c2; }
    if (r3.x < best.x) { best = r3; bestZY = zy - c3; }
    return GearEval(best.x, best.y, bestZY, bMod);
}

struct HitRes {
    hit : bool,
    t : f32,
    n : vec3<f32>,
    col : vec3<f32>,
};

fn traceClockworkGears(eye : vec3<f32>, ray : vec3<f32>, tMax : f32, zScroll : f32, gearTurn : f32, sunbeams : f32, dialGlow : f32, brass : f32) -> HitRes {
    var outT = tMax;
    var outN = vec3<f32>(1.0, 0.0, 0.0);
    var outCol = vec3<f32>(0.0);
    if (ray.z < 0.02 || abs(ray.x) < 0.006) {
        return HitRes(false, tMax, outN, outCol);
    }

    var hitAny = false;
    let bBoost = 0.45 + 0.85 * sat(brass);
    let gBoost = 0.35 + 1.05 * sat(dialGlow);
    let sBoost = 0.35 + 0.90 * sat(sunbeams);
    let sunDir = normalize(vec3<f32>(0.68, 0.62, -0.38));

    let side = select(-1.0, 1.0, ray.x > 0.0);
    for (var planeI : i32 = 0; planeI < 2; planeI = planeI + 1) {
            let gx = side * select(3.54, 2.66, planeI == 0);
            let axleCenter = side * select(3.36, 2.86, planeI == 0);
            let xLo = min(gx - 0.19, axleCenter - 0.46);
            let xHi = max(gx + 0.19, axleCenter + 0.46);
            let tA = (xLo - eye.x) / ray.x;
            let tB = (xHi - eye.x) / ray.x;
            let t0 = max(0.45, min(tA, tB));
            let t1 = min(outT, max(tA, tB));
            if (t0 >= t1) { continue; }

            let pStart = eye + ray * t0;
            let pEnd = eye + ray * t1;
            if (max(pStart.z, pEnd.z) < 0.4 || min(pStart.z, pEnd.z) > 25.8) { continue; }
            if (max(pStart.y, pEnd.y) < -0.2 || min(pStart.y, pEnd.y) > 6.8) { continue; }

            var tm = t0;
            for (var st : i32 = 0; st < 13; st = st + 1) {
                if (tm >= t1) { break; }
                let p = eye + ray * tm;
                if (p.z < 0.4 || p.z > 24.5) { tm += 0.25; continue; }
                let gRes = mapGearTrain3D(p, gx, axleCenter, zScroll, planeI, gearTurn);
                if (gRes.dist < 0.009) {
                    let e = 0.007;
                    let dx = mapGearTrain3D(p + vec3<f32>(e, 0.0, 0.0), gx, axleCenter, zScroll, planeI, gearTurn).dist - gRes.dist;
                    let dy = mapGearTrain3D(p + vec3<f32>(0.0, e, 0.0), gx, axleCenter, zScroll, planeI, gearTurn).dist - gRes.dist;
                    let dz = mapGearTrain3D(p + vec3<f32>(0.0, 0.0, e), gx, axleCenter, zScroll, planeI, gearTurn).dist - gRes.dist;
                    let n = normalize(vec3<f32>(dx, dy, dz) + vec3<f32>(1e-6));

                    let isFace = smoothstep(0.55, 0.88, abs(n.x));
                    let isAxle = step(1.5, gRes.part);
                    let patina = fbm4(gRes.localZY * 6.5 + vec2<f32>(gRes.bMod * 5.0));
                    let brush = 0.5 + 0.5 * sin(length(gRes.localZY) * 95.0);

                    let bronzeFace = mix(vec3<f32>(0.022, 0.016, 0.007), vec3<f32>(0.095, 0.064, 0.022), (0.35 + 0.35 * brush + 0.30 * patina) * bBoost);
                    let darkSteel = mix(vec3<f32>(0.012, 0.012, 0.012), vec3<f32>(0.036, 0.034, 0.032), patina);
                    let matBase = mix(darkSteel, bronzeFace, isFace * (1.0 - isAxle));
                    let specTint = mix(vec3<f32>(0.58, 0.54, 0.46), vec3<f32>(1.15, 0.84, 0.36) * bBoost, isFace * (1.0 - isAxle));

                    let toRose = normalize(vec3<f32>(0.0, 4.85, 26.5) - p);
                    let ndlSun = sat(dot(n, sunDir));
                    let ndlRose = sat(dot(n, toRose));
                    let hSun = normalize(sunDir - ray);
                    let hRose = normalize(toRose - ray);
                    let specSun = pow(sat(dot(n, hSun)), 68.0) * 1.38 + pow(sat(dot(n, hSun)), 20.0) * 0.24;
                    let specRose = pow(sat(dot(n, hRose)), 48.0) * 0.78 * gBoost;
                    let fres = pow(1.0 - sat(dot(n, -ray)), 3.8);
                    let bevelEdge = (1.0 - isFace) * smoothstep(0.18, 0.65, abs(n.x));

                    let amb = vec3<f32>(0.018, 0.016, 0.014);
                    let lit = amb
                        + vec3<f32>(0.88, 0.64, 0.32) * ndlSun * sBoost
                        + vec3<f32>(0.75, 0.44, 0.16) * ndlRose * gBoost * 0.35;
                    let col = matBase * lit
                        + specTint * (vec3<f32>(1.25, 0.96, 0.48) * specSun * sBoost + vec3<f32>(1.12, 0.70, 0.26) * specRose)
                        + specTint * (0.20 * fres + 0.32 * bevelEdge * (0.35 + 0.65 * ndlSun));

                    outT = tm;
                    outN = n;
                    outCol = col;
                    hitAny = true;
                    break;
                }
                tm += max(0.016, gRes.dist * 0.85);
            }
    }
    return HitRes(hitAny, outT, outN, outCol);
}

// ---------- Colossal Swinging Gilded Brass Pendulums ----------
fn tracePendulums(eye : vec3<f32>, ray : vec3<f32>, tMax : f32, pendulum : f32, sunbeams : f32, dialGlow : f32, brass : f32) -> HitRes {
    var outT = tMax;
    var outN = vec3<f32>(0.0, 0.0, -1.0);
    var outCol = vec3<f32>(0.0);
    if (ray.z < 0.05) {
        return HitRes(false, tMax, outN, outCol);
    }

    var hitAny = false;
    let pAngle = 0.32 * sin(pendulum * TAU + 0.45);
    let bBoost = 0.45 + 0.85 * sat(brass);
    let gBoost = 0.35 + 1.05 * sat(dialGlow);
    let sunDir = normalize(vec3<f32>(0.68, 0.62, -0.38));

    for (var pi : i32 = 0; pi < 2; pi = pi + 1) {
        let pz = select(15.6, 7.4, pi == 0);
        let ang = select(-pAngle * 0.85 + 0.12, pAngle, pi == 0);
        let pivotY = 10.2;
        let rodLen = select(6.10, 5.65, pi == 0);
        let bobR = select(0.48, 0.56, pi == 0);

        let tz = (pz - eye.z) / ray.z;
        if (tz <= 0.5 || tz >= outT) { continue; }
        let hp = eye + ray * tz;

        let pivot = vec2<f32>(0.0, pivotY);
        let dir = vec2<f32>(sin(ang), -cos(ang));
        let perp = vec2<f32>(dir.y, -dir.x);
        let bobC = pivot + dir * rodLen;

        let relB = hp.xy - bobC;
        let rB = length(relB);
        if (rB < bobR) {
            let uR = rB / bobR;
            let nz = -sqrt(max(0.05, 1.0 - 0.65 * uR * uR));
            let n = normalize(vec3<f32>(relB.x / bobR * 0.85, relB.y / bobR * 0.85, nz));
            let ring = smoothstep(0.76, 0.82, uR) * (1.0 - smoothstep(0.84, 0.90, uR));
            let spun = 0.5 + 0.5 * sin(rB * 140.0);
            let gold = mix(vec3<f32>(0.065, 0.044, 0.015), vec3<f32>(0.32, 0.22, 0.075), (0.35 + 0.40 * spun + 0.25 * ring) * bBoost);
            let hSun = normalize(sunDir - ray);
            let spec = pow(sat(dot(n, hSun)), 64.0) * 2.4 + pow(sat(dot(n, hSun)), 16.0) * 0.45;
            let fres = pow(1.0 - sat(dot(n, -ray)), 3.2);
            let col = gold * (vec3<f32>(0.045, 0.036, 0.022) + vec3<f32>(1.05, 0.78, 0.38) * sat(dot(n, sunDir)) * (0.45 + 0.60 * sat(sunbeams)))
                + vec3<f32>(1.55, 1.15, 0.48) * spec * bBoost + vec3<f32>(0.70, 0.44, 0.16) * fres * gBoost * 0.52;
            outT = tz;
            outN = n;
            outCol = col;
            hitAny = true;
            continue;
        }

        let relP = hp.xy - pivot;
        let along = dot(relP, dir);
        let across = dot(relP, perp);
        if (along > 0.0 && along < rodLen) {
            let dRod = abs(abs(across) - 0.085);
            let clampBand = abs(wrapMod(along, 1.35) - 0.675);
            let hitRod = (dRod < 0.036) || (abs(across) < 0.14 && clampBand < 0.055);
            if (hitRod) {
                let uAcross = clamp((abs(across) - 0.085) / 0.036, -1.0, 1.0);
                let n = normalize(vec3<f32>(perp * uAcross * 0.8, -0.6));
                let gold = vec3<f32>(0.32, 0.22, 0.08) * bBoost;
                let spec = pow(sat(dot(n, normalize(sunDir - ray))), 44.0) * 1.9;
                outT = tz;
                outN = n;
                outCol = gold * (vec3<f32>(0.08, 0.06, 0.04) + vec3<f32>(1.1, 0.82, 0.42) * sat(dot(n, sunDir))) + vec3<f32>(1.45, 1.08, 0.48) * spec * bBoost;
                hitAny = true;
            }
        }
    }
    return HitRes(hitAny, outT, outN, outCol);
}

// ---------- Cathedral Limestone Shading + Clerestory Sunlight ----------
fn shadeCathedral(p : vec3<f32>, n : vec3<f32>, ray : vec3<f32>, matId : f32, zScroll : f32, sunbeams : f32, dialGlow : f32) -> vec3<f32> {
    let gBoost = 0.35 + 1.05 * sat(dialGlow);
    let sBoost = 0.35 + 1.05 * sat(sunbeams);
    let sunDir = normalize(vec3<f32>(0.68, 0.62, -0.38));

    if (matId > 2.5) {
        let lead = 1.0 - smoothstep(0.0, 0.03, abs(fract(p.y * 2.2) - 0.5));
        let leadZ = 1.0 - smoothstep(0.0, 0.03, abs(fract((p.z + zScroll) * 2.4) - 0.5));
        return vec3<f32>(2.6, 2.15, 1.48) * sBoost * (1.0 - 0.85 * max(lead, leadZ));
    }

    let pzLin = p.z + zScroll;
    var tw = abs(n);
    tw = tw * tw;
    tw /= max(0.0001, tw.x + tw.y + tw.z);
    var stoneN = 0.0;
    var grain = 0.0;
    if (tw.x > 0.01) {
        stoneN += (noise2Z(vec2<f32>(p.y * 1.6, pzLin * 1.5), 18.0) * 0.65 + noise2Z(vec2<f32>(p.y * 3.4, pzLin * 3.0), 36.0) * 0.35) * tw.x;
        grain += noise2Z(vec2<f32>(p.y * 9.5, pzLin * 9.0), 108.0) * tw.x;
    }
    if (tw.y > 0.01) {
        stoneN += (noise2Z(vec2<f32>(p.x * 1.6, pzLin * 1.5), 18.0) * 0.65 + noise2Z(vec2<f32>(p.x * 3.4, pzLin * 3.0), 36.0) * 0.35) * tw.y;
        grain += noise2Z(vec2<f32>(p.x * 9.5, pzLin * 9.0), 108.0) * tw.y;
    }
    if (tw.z > 0.01) {
        stoneN += (noise2(vec2<f32>(p.x * 1.6, p.y * 1.6)) * 0.65 + noise2(vec2<f32>(p.x * 3.4, p.y * 3.4)) * 0.35) * tw.z;
        grain += noise2(vec2<f32>(p.x * 9.5, p.y * 9.5)) * tw.z;
    }

    var albedo : vec3<f32>;
    var specPow = 18.0;
    var specAmp = 0.12;
    if (matId > 1.5) {
        albedo = mix(vec3<f32>(0.022, 0.020, 0.020), vec3<f32>(0.062, 0.056, 0.050), stoneN);
        specPow = 36.0;
        specAmp = 0.45;
    } else {
        let jY = 1.0 - smoothstep(0.0, 0.028, abs(fract(p.y * 2.0) - 0.5));
        let jZ = 1.0 - smoothstep(0.0, 0.028, abs(fract(pzLin * 1.0 + 0.5 * floor(p.y * 2.0)) - 0.5));
        let mortar = max(jY, jZ);
        albedo = mix(vec3<f32>(0.060, 0.054, 0.048), vec3<f32>(0.145, 0.130, 0.110), stoneN) * (0.74 + 0.42 * grain) * (1.0 - 0.38 * mortar);
    }

    let bz = wrapMod(pzLin, BAY_Z);
    let beamPhase = (bz - 0.5 * BAY_Z) + (p.y - 3.0) * 0.18;
    let sunPool = exp(-sq(beamPhase * 0.85)) * smoothstep(-3.8, 4.8, p.x + p.y * 0.45);

    let toRose = vec3<f32>(0.0, 4.85, 26.5) - p;
    let rDist = length(toRose);
    let roseDir = toRose / max(0.1, rDist);
    let ndlRose = max(dot(n, roseDir), 0.10);
    let roseAtt = 1.0 / (1.0 + 0.016 * rDist * rDist);

    let ndlSun = sat(dot(n, sunDir));
    let amb = vec3<f32>(0.034, 0.032, 0.034) * (0.45 + 0.55 * sat(n.y * 0.5 + 0.5));
    let lit = amb
        + vec3<f32>(1.35, 0.98, 0.52) * ndlSun * (0.20 + 0.98 * sunPool) * sBoost
        + vec3<f32>(1.25, 0.76, 0.25) * ndlRose * roseAtt * gBoost * 0.82;

    let spec = pow(sat(dot(n, normalize(sunDir - ray))), specPow) * specAmp * sBoost;
    let floorAO = 0.45 + 0.55 * smoothstep(-0.8, 0.6, p.y);
    return albedo * floorAO * lit + vec3<f32>(1.2, 0.92, 0.52) * spec;
}

// ---------- Volumetric Clerestory Sunbeams, Rose-Window Haze & Fine Drifting Dust Motes ----------
fn applyAtmosphere(eye : vec3<f32>, ray : vec3<f32>, col : vec3<f32>, depth : f32, zScroll : f32, t : f32, sunbeams : f32, dialGlow : f32, dust : f32) -> vec3<f32> {
    let sBoost = sat(sunbeams);
    let gBoost = sat(dialGlow);
    let dBoost = sat(dust);

    let fog = 1.0 - exp(-max(0.0, depth - 5.5) * 0.018);
    let fogCol = mix(vec3<f32>(0.028, 0.024, 0.022), vec3<f32>(0.16, 0.10, 0.045), gBoost * 0.52);
    var outCol = mix(col, fogCol, fog * 0.54);

    if (ray.z > 0.12) {
        let startBay = floor((eye.z + zScroll) / BAY_Z);
        for (var k : i32 = 0; k < 4; k = k + 1) {
            let kf = f32(k);
            let sz = (startBay + kf + 0.5) * BAY_Z - zScroll;
            let st = (sz - eye.z) / ray.z;
            if (st <= 1.2 || st >= depth || sz > 25.8) { continue; }
            let sp = eye + ray * st;
            if (abs(sp.x) > 5.4 || sp.y < -0.5 || sp.y > 9.0) { continue; }
            let beamCoord = (sp.y - 4.6) - (sp.x - 1.5) * 0.92;
            let shaft = exp(-sq(beamCoord * 0.54)) * smoothstep(-4.6, 5.2, sp.x + sp.y * 0.35);
            let wisp = 0.55 + 0.45 * noise2(vec2<f32>(sp.x * 0.75 + 0.25 * sin(t), sp.y * 0.55 - 0.20 * cos(t)));
            outCol += vec3<f32>(0.88, 0.62, 0.26) * shaft * wisp * sBoost * 0.11 * exp(-0.045 * st);

            if (dBoost > 0.02) {
                let mUV = sp.xy * 2.6 + vec2<f32>(0.18 * sin(t + kf), 0.14 * cos(t - kf));
                let mCell = floor(mUV);
                let mF = fract(mUV) - vec2<f32>(0.5);
                let mH = hash21(mCell + vec2<f32>(kf * 19.0, 7.0));
                if (mH > 0.82) {
                    let jitter = (vec2<f32>(hash21(mCell + vec2<f32>(3.1)), hash21(mCell + vec2<f32>(8.7))) - vec2<f32>(0.5)) * 0.62;
                    let md = mF - jitter;
                    let mote = exp(-dot(md, md) * 280.0);
                    outCol += vec3<f32>(1.45, 1.08, 0.48) * mote * (0.28 + 0.72 * shaft) * dBoost * (0.4 + 0.6 * sBoost);
                }
            }
        }
    }

    let toRose = normalize(vec3<f32>(0.0, 4.85, 26.5) - eye);
    let rAlign = sat(dot(ray, toRose));
    outCol += vec3<f32>(0.40, 0.22, 0.07) * pow(rAlign, 18.0) * gBoost * 0.18;
    return outCol;
}

@fragment
fn main(@builtin(position) pos : vec4<f32>) -> @location(0) vec4<f32> {
    let res = max(uniforms.data[0].xy, vec2<f32>(1.0));
    let time = uniforms.data[0].z;
    let travel = uniforms.data[0].w;
    let gearTurn = uniforms.data[1].x;
    let pendulum = uniforms.data[1].y;
    let sunbeams = uniforms.data[1].z;
    let dialGlow = uniforms.data[1].w;
    let brass = uniforms.data[2].x;
    let dust = uniforms.data[2].y;
    let altitude = uniforms.data[2].z;

    let uv = (pos.xy - 0.5 * res) / min(res.y, res.x * 1.24);
    let t = time * TAU;
    let zScroll = travel * PERIOD_Z;

    let alt = sat(altitude) - 0.5;
    let eye = vec3<f32>(
        0.16 * sin(t),
        2.65 + 0.55 * alt + 0.06 * cos(t),
        0.0
    );
    let lookAt = vec3<f32>(
        -0.06 * sin(t),
        3.95 + 0.25 * alt,
        24.0
    );
    let fwd = normalize(lookAt - eye);
    let right = normalize(cross(vec3<f32>(0.0, 1.0, 0.0), fwd));
    let up = cross(fwd, right);
    let ray = normalize(fwd * 0.94 + right * uv.x + up * uv.y);

    var bestT = select(40.0, 26.5 / max(ray.z, 0.001), ray.z > 0.001);
    var finalCol = vec3<f32>(0.04, 0.035, 0.03);
    var hitSolid = false;

    let gHit = traceClockworkGears(eye, ray, bestT, zScroll, gearTurn, sunbeams, dialGlow, brass);
    if (gHit.hit) {
        bestT = gHit.t;
        finalCol = gHit.col;
        hitSolid = true;
    }
    let pHit = tracePendulums(eye, ray, bestT, pendulum, sunbeams, dialGlow, brass);
    if (pHit.hit) {
        bestT = pHit.t;
        finalCol = pHit.col;
        hitSolid = true;
    }

    var tm = 0.25;
    let marchLim = min(bestT, 26.45);
    for (var i : i32 = 0; i < 34; i = i + 1) {
        if (tm >= marchLim) { break; }
        let p = eye + ray * tm;
        let resC = mapCathedral(p, zScroll);
        if (resC.x < 0.014) {
            bestT = tm;
            let e = 0.012;
            let dx = mapCathedral(p + vec3<f32>(e, 0.0, 0.0), zScroll).x - resC.x;
            let dy = mapCathedral(p + vec3<f32>(0.0, e, 0.0), zScroll).x - resC.x;
            let dz = mapCathedral(p + vec3<f32>(0.0, 0.0, e), zScroll).x - resC.x;
            let n = normalize(vec3<f32>(dx, dy, dz) + vec3<f32>(1e-6));
            finalCol = shadeCathedral(p, n, ray, resC.y, zScroll, sunbeams, dialGlow);
            hitSolid = true;
            break;
        }
        tm += max(0.065, resC.x * 0.92);
    }

    if (!hitSolid && ray.z > 0.001) {
        finalCol = shadeClockRoseWall(eye + ray * bestT, gearTurn, sunbeams, dialGlow);
    }

    finalCol = applyAtmosphere(eye, ray, finalCol, bestT, zScroll, t, sunbeams, dialGlow, dust);
    return vec4<f32>(max(finalCol, vec3<f32>(0.0)), 1.0);
}

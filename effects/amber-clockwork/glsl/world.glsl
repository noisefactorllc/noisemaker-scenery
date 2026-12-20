#version 300 es
precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float gearTurn;
uniform float pendulum;
uniform float sunbeams;
uniform float dialGlow;
uniform float brass;
uniform float dust;
uniform float altitude;

out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float BAY_Z = 6.0;
const float PERIOD_Z = 12.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

float noise2Z(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float y0 = wrapMod(i.y, repY);
    float y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2(i.x, y0)), hash21(vec2(i.x + 1.0, y0)), u.x),
        mix(hash21(vec2(i.x, y1)), hash21(vec2(i.x + 1.0, y1)), u.x),
        u.y
    );
}

float fbm4(vec2 p) {
    float s = 0.0;
    float a = 0.5;
    mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
    for (int i = 0; i < 4; i++) {
        s += a * noise2(p);
        p = rot * p * 2.03 + vec2(13.7, 9.3);
        a *= 0.5;
    }
    return s;
}

float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

float sdSeg2(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(1e-6, dot(ba, ba)), 0.0, 1.0);
    return length(pa - ba * h);
}

// ---------- Colossal Backlit Amber Roman-Numeral Rose-Window Clock Face (at z = 26.5m) ----------
vec3 shadeClockRoseWall(vec3 p, float t) {
    vec2 c = p.xy - vec2(0.0, 4.85);
    float r = length(c);
    float gBoost = 0.35 + 1.05 * sat(dialGlow);

    float ashlar = fbm4(p.xy * 1.45);
    float jointX = 1.0 - smoothstep(0.0, 0.035, abs(fract(p.x * 1.1 + 0.5 * floor(p.y * 2.2)) - 0.5));
    float jointY = 1.0 - smoothstep(0.0, 0.035, abs(fract(p.y * 2.2) - 0.5));
    float stoneShade = (0.72 + 0.38 * ashlar) * (1.0 - 0.32 * max(jointX, jointY));
    vec3 wallCol = vec3(0.095, 0.082, 0.068) * stoneShade;
    float lowArch = length(vec2(p.x * 1.1, max(0.0, p.y - 1.65)));
    if (p.y < 3.1 && lowArch < 1.35) {
        wallCol *= 0.42;
    }
    float rimGlow = exp(-max(0.0, r - 2.48) * 1.55) * gBoost;
    wallCol = wallCol * 0.62 + vec3(0.28, 0.16, 0.06) * rimGlow;

    if (r > 2.66) {
        return wallCol;
    }
    if (r > 2.48) {
        float bevel = 0.65 + 0.35 * cos((r - 2.48) / 0.18 * PI);
        return vec3(0.08, 0.065, 0.052) * bevel + vec3(0.18, 0.10, 0.04) * gBoost * 0.35;
    }

    // Controlled luminous honey-amber stained glass so dark wrought-iron hands & Roman numerals stay razor-sharp (never lost in bloom!)
    float ang = atan(c.x, c.y);
    float radial = r / 2.48;
    float glassTex = 0.86 + 0.22 * fbm4(c * 3.8);
    vec3 glass = mix(vec3(1.52, 1.02, 0.38), vec3(0.84, 0.42, 0.12), pow(radial, 1.30)) * glassTex * gBoost;
    float sunSpot = exp(-dot(c - vec2(0.45, 0.55), c - vec2(0.45, 0.55)) * 0.55);
    glass += vec3(0.55, 0.38, 0.16) * sunSpot * gBoost * (0.35 + 0.65 * sat(sunbeams));

    // Iron concentric tracery rings & 12 radial Gothic mullions
    float ring1 = abs(radial - 0.96);
    float ring2 = abs(radial - 0.72);
    float ring3 = abs(radial - 0.42);
    float ring4 = abs(radial - 0.13);
    float secAng = wrapMod(ang + PI / 12.0, TAU / 12.0) - PI / 12.0;
    float spokeW = abs(secAng) * max(r, 0.05);
    float minuteTick = abs(wrapMod(ang, TAU / 60.0) - TAU / 120.0) * r;

    bool isLead = (ring1 < 0.025) || (ring2 < 0.024) || (ring3 < 0.018) || (ring4 < 0.028)
        || (spokeW < 0.040 && radial > 0.13)
        || (minuteTick < 0.018 && radial > 0.90 && radial < 0.96);

    if (!isLead && radial > 0.75 && radial < 0.92) {
        float hr = floor(wrapMod(ang + PI / 12.0, TAU) / (TAU / 12.0));
        float uNum = secAng * r / 0.22;
        float vNum = (radial - 0.835) / 0.08;
        float stroke = 1.0;
        if (abs(uNum) < 0.13) { stroke = 0.0; }
        if (mod(hr, 3.0) < 0.5 && abs(abs(uNum) - 0.34) < 0.11) { stroke = 0.0; }
        if (hr > 3.5 && hr < 8.5 && abs(abs(uNum) - (0.14 + 0.22 * (vNum + 1.0) * 0.5)) < 0.095) { stroke = 0.0; }
        if (hr < 0.5 || hr > 8.5) {
            float xArm = min(abs(uNum - 0.28 * vNum), abs(uNum + 0.28 * vNum));
            if (xArm < 0.10) { stroke = 0.0; }
        }
        if (stroke < 0.5) { isLead = true; }
    }

    // Bold wrought-iron cathedral clock hands — BOTH strictly periodic across gearTurn in [0, 1] (zero snap at 0.99998 vs 0.00002)!
    float minAng = gearTurn * TAU + 0.65; // exact 1 full rotation per loop
    float hrAng = 2.15 + 0.11 * sin(gearTurn * TAU); // smooth periodic horological excursion (zero wrap discontinuity!)
    vec2 dMin = vec2(sin(minAng), cos(minAng));
    vec2 dHr  = vec2(sin(hrAng), cos(hrAng));
    float distMin = sdSeg2(c, -dMin * 0.45, dMin * 2.18);
    float distHr  = sdSeg2(c, -dHr * 0.34, dHr * 1.52);
    // Ornamental diamond spade tips near outer end of each wrought-iron hand
    float spadeMin = length(c - dMin * 1.78);
    float spadeHr  = length(c - dHr * 1.18);
    if (distMin < 0.092 || distHr < 0.128 || spadeMin < 0.18 || spadeHr < 0.21 || r < 0.28) {
        return vec3(0.012, 0.009, 0.008);
    }

    if (isLead) {
        return vec3(0.022, 0.016, 0.012);
    }
    return glass;
}

// ---------- Gothic Clock Tower Cathedral Architecture SDF ----------
vec2 mapCathedral(vec3 p, float zScroll) {
    float pz = p.z + zScroll;
    float bz = wrapMod(pz, BAY_Z);
    float dBayZ = min(bz, BAY_Z - bz);
    float ax = abs(p.x);

    float naveRoof = 9.45 - 0.26 * pow(ax, 1.42);
    float aisleRoof = 7.45 - 0.22 * sq(max(0.0, ax - 5.2));
    float vaultY = mix(naveRoof, aisleRoof, smoothstep(4.2, 5.1, ax));
    float dVault = vaultY - p.y;

    float diag = abs(ax * 0.64 - abs(bz - 0.5 * BAY_Z));
    float ribT = (1.0 - smoothstep(0.12, 0.30, dBayZ)) * 0.32;
    float ribD = (1.0 - smoothstep(0.10, 0.24, diag)) * 0.20 * (1.0 - smoothstep(3.6, 4.7, ax));
    dVault -= max(ribT, ribD) * smoothstep(5.4, 7.2, p.y);

    float winZ = abs(bz - 0.5 * BAY_Z);
    float winArch = length(vec2(winZ / 0.72, max(0.0, p.y - 5.4) / 1.45));
    float inLancet = (winArch < 1.0 && p.y > 2.65 && p.y < 6.95) ? 1.0 : 0.0;
    float dOuter = (6.65 + 0.38 * inLancet) - ax;
    float dWinGlass = (6.92 - ax);

    float plinth = (1.0 - smoothstep(0.55, 0.85, p.y)) * 0.14 + (1.0 - smoothstep(0.0, 0.18, abs(p.y - 5.55))) * 0.14;
    vec2 pierBox = vec2(abs(ax - 4.65) - (0.48 + plinth), dBayZ - (0.48 + plinth));
    float dPier = length(max(pierBox, vec2(0.0))) + min(max(pierBox.x, pierBox.y), 0.0) - 0.04;

    float arcCut = length(vec2(bz - 0.5 * BAY_Z, max(0.0, p.y - 4.45))) - 2.15;
    float dSpandrel = max(abs(ax - 4.65) - 0.42, max(4.35 - p.y, -arcCut));

    float dBalc = sdBox(vec3(ax - 4.65, p.y - 3.05, bz - 0.5 * BAY_Z), vec3(0.46, 0.48, 2.55));
    float dWalkway = sdBox(vec3(ax, p.y + 0.15, 0.0), vec3(1.28, 0.15, 40.0));
    float dSideFloor = p.y - (-0.85);
    float dFloor = min(dWalkway, dSideFloor);

    // Dark riveted wrought-iron overhead gantry beams, catwalk rails & heavy clock-frame piers at |x| = 3.10m!
    float dGantry = sdBox(vec3(ax - 3.10, p.y - 7.15, 0.0), vec3(0.12, 0.14, 40.0));
    float dRailTop = sdBox(vec3(ax - 1.24, p.y - 0.82, 0.0), vec3(0.035, 0.035, 40.0));
    float dRailPost = sdBox(vec3(ax - 1.24, p.y - 0.40, wrapMod(pz, 1.5) - 0.75), vec3(0.032, 0.42, 0.032));
    float frameZ = abs(bz - 0.5 * BAY_Z);
    float dFrameCol = sdBox(vec3(ax - 3.10, p.y - 3.2, abs(frameZ - 1.55)), vec3(0.13, 3.9, 0.13));
    float dFrameBeam = sdBox(vec3(ax - 3.10, abs(p.y - 3.5) - 2.4, frameZ), vec3(0.12, 0.12, 1.68));

    float dStone = min(min(dVault, dOuter), min(min(dPier, dSpandrel), min(dBalc, dFloor)));
    float dIron = min(min(dGantry, min(dRailTop, dRailPost)), min(dFrameCol, dFrameBeam));

    vec2 res = vec2(dStone, 1.0);
    if (dIron < res.x) { res = vec2(dIron, 2.0); }
    if (inLancet > 0.5 && dWinGlass < res.x) { res = vec2(dWinGlass, 3.0); }
    return res;
}

// ---------- True Extruded 3D Clockwork Gear SDF (Compatible-Pitch Meshed Teeth, Spokes, Raised Boss & Solid Steel Axle!) ----------
// Returns vec2(dist, partId): 1.0 = bronze gear body/boss, 2.0 = dark machined steel axle shaft
vec2 sdOneGear3D(vec2 zy, float xFromPlane, float xFromAxleC, float rPitch, float nTeeth, float rotAng) {
    // Cheap axis-aligned bounding reject before sqrt/atan!
    float lim = rPitch + 0.24;
    if (abs(zy.x) > lim || abs(zy.y) > lim) {
        return vec2(max(length(zy) - (rPitch + 0.06), abs(xFromPlane) - 0.12), 1.0);
    }
    float r = length(zy);
    if (r > lim) {
        return vec2(max(r - (rPitch + 0.06), abs(xFromPlane) - 0.12), 1.0);
    }

    float ang = atan(zy.y, zy.x) - rotAng; // minus rotAng so +rotAng rotates CCW -> exact pitch-line meshing!
    // Uniform module m = 0.080m across all meshed wheels: addendum = +0.042, dedendum = -0.044
    float toothWave = clamp(cos(ang * nTeeth) * 2.1, -1.0, 1.0) * 0.5 + 0.5;
    float outerR = rPitch - 0.044 + 0.086 * toothWave;

    float rimIn = rPitch * 0.72;
    float hubR = rPitch * 0.25;
    float axleR = max(0.085, rPitch * 0.115);

    // 6 solid tapered structural spokes separating the open gear windows
    float spAng = wrapMod(ang + PI / 6.0, TAU / 6.0) - PI / 6.0;
    float spHalfW = mix(rPitch * 0.082, rPitch * 0.056, sat((r - hubR) / max(0.01, rimIn - hubR)));
    float dSpoke = abs(spAng) * r - spHalfW;
    float dWinRad = max(hubR - r, r - rimIn);
    float dWindow = max(dWinRad, -dSpoke);

    // Lipschitz-safe 2D signed distance to the toothed & spoked gear profile
    float d2D = max((r - outerR) * 0.55, -dWindow);

    // Thick extruded 3D gear plate (22cm thick solid cast metal with beveled edges!)
    vec2 qGear = vec2(d2D, abs(xFromPlane) - 0.095);
    float dGear = length(max(qGear, vec2(0.0))) + min(max(qGear.x, qGear.y), 0.0) - 0.014;

    // Raised stepped cast-bronze hub boss flanking the central steel axle!
    vec2 qBoss = vec2(r - hubR * 0.86, abs(xFromPlane) - 0.155);
    float dBoss = length(max(qBoss, vec2(0.0))) + min(max(qBoss.x, qBoss.y), 0.0) - 0.012;

    // Solid continuous dark machined steel axle shaft anchoring the gear straight into the vertical iron clock frame!
    vec2 qAxle = vec2(r - axleR, abs(xFromAxleC) - 0.44);
    float dAxle = length(max(qAxle, vec2(0.0))) + min(max(qAxle.x, qAxle.y), 0.0) - 0.008;

    float dBody = min(dGear, dBoss);
    if (dAxle < dBody) {
        return vec2(dAxle, 2.0);
    }
    return vec2(dBody, 1.0);
}

// Evaluates one truly meshed 3-gear vertical train inside a bay:
// Shared module m = 0.080m -> N1=36 (r1=1.44m, +1 turn), N2=18 (r2=0.72m, -2 turns), N3=12 (r3=0.48m, +3 turns)
// Exact tangency distances D12 = 2.16m, D23 = 1.20m and verified zero-slip tooth phases!
vec2 mapGearTrain3D(vec3 p, float gx, float axleCenter, float zScroll, int planeI, out vec2 outLocalZY, out float outBayMod) {
    float hpz = p.z + zScroll;
    float bay = floor(hpz / BAY_Z);
    float bz = hpz - (bay + 0.5) * BAY_Z;
    float bMod = wrapMod(bay, 2.0);
    outBayMod = bMod;

    float xFromPlane = p.x - gx;
    float xFromAxleC = p.x - axleCenter;
    float baseTurn = gearTurn * TAU;

    // Plane 0: low-to-mid interlocking train; Plane 1: mirrored & lifted mid-to-upper train!
    float zFlip = (planeI == 0) ? 1.0 : -1.0;
    float yShift = (planeI == 0) ? (0.14 * bMod) : (1.28 - 0.12 * bMod);
    vec2 zy = vec2(bz * zFlip, p.y - yShift);

    float ph1 = 0.15;
    float ph2 = 5.54706;
    float ph3 = 0.25920;

    vec2 c1 = vec2(-0.58, 1.48);
    vec2 c2 = vec2(0.6588, 3.2495);
    vec2 c3 = vec2(-0.1227, 4.1601);

    vec2 r1 = sdOneGear3D(zy - c1, xFromPlane, xFromAxleC, 1.44, 36.0, baseTurn + ph1);
    vec2 r2 = sdOneGear3D(zy - c2, xFromPlane, xFromAxleC, 0.72, 18.0, -2.0 * baseTurn + ph2);
    vec2 r3 = sdOneGear3D(zy - c3, xFromPlane, xFromAxleC, 0.48, 12.0, 3.0 * baseTurn + ph3);

    vec2 best = r1;
    outLocalZY = zy - c1;
    if (r2.x < best.x) { best = r2; outLocalZY = zy - c2; }
    if (r3.x < best.x) { best = r3; outLocalZY = zy - c3; }
    return best;
}

// ---------- Fast Slab-Bounded 3D Raymarch for Extruded Clockwork Gear Trains ----------
bool traceClockworkGears(vec3 eye, vec3 ray, float tMax, float zScroll, float t, out float outT, out vec3 outN, out vec3 outCol) {
    outT = tMax;
    outN = vec3(1.0, 0.0, 0.0);
    outCol = vec3(0.0);
    if (ray.z < 0.02 || abs(ray.x) < 0.006) { return false; }

    bool hitAny = false;
    float bBoost = 0.45 + 0.85 * sat(brass);
    float gBoost = 0.35 + 1.05 * sat(dialGlow);
    float sBoost = 0.35 + 0.90 * sat(sunbeams);
    vec3 sunDir = normalize(vec3(0.68, 0.62, -0.38));

    // Single-sided cull: camera stays inside |eye.x| < 0.25, so ray.x > 0 can ONLY hit side = +1, ray.x < 0 ONLY side = -1!
    float side = (ray.x > 0.0) ? 1.0 : -1.0;
    for (int planeI = 0; planeI < 2; planeI++) {
            float gx = side * ((planeI == 0) ? 2.66 : 3.54);
            float axleCenter = side * ((planeI == 0) ? 2.86 : 3.36);
            // Exact slab bounds encompassing the extruded gear, raised hub boss, and protruding steel axle!
            float xLo = min(gx - 0.19, axleCenter - 0.46);
            float xHi = max(gx + 0.19, axleCenter + 0.46);
            float tA = (xLo - eye.x) / ray.x;
            float tB = (xHi - eye.x) / ray.x;
            float t0 = max(0.45, min(tA, tB));
            float t1 = min(outT, max(tA, tB));
            if (t0 >= t1) { continue; }

            // Quick Z & Y slab bounds reject
            vec3 pStart = eye + ray * t0;
            vec3 pEnd = eye + ray * t1;
            if (max(pStart.z, pEnd.z) < 0.4 || min(pStart.z, pEnd.z) > 25.8) { continue; }
            if (max(pStart.y, pEnd.y) < -0.2 || min(pStart.y, pEnd.y) > 6.8) { continue; }

            float tm = t0;
            for (int st = 0; st < 13; st++) {
                if (tm >= t1) { break; }
                vec3 p = eye + ray * tm;
                if (p.z < 0.4 || p.z > 24.5) { tm += 0.25; continue; }
                vec2 localZY;
                float bMod;
                vec2 gRes = mapGearTrain3D(p, gx, axleCenter, zScroll, planeI, localZY, bMod);
                if (gRes.x < 0.009) {
                    // Fast 3-tap forward-difference 3D normal (reuses gRes.x -> 25% fewer SDF evals, crisp tooth/spoke walls!)
                    float e = 0.007;
                    vec2 dummyZY;
                    float dummyB;
                    float dx = mapGearTrain3D(p + vec3(e, 0.0, 0.0), gx, axleCenter, zScroll, planeI, dummyZY, dummyB).x - gRes.x;
                    float dy = mapGearTrain3D(p + vec3(0.0, e, 0.0), gx, axleCenter, zScroll, planeI, dummyZY, dummyB).x - gRes.x;
                    float dz = mapGearTrain3D(p + vec3(0.0, 0.0, e), gx, axleCenter, zScroll, planeI, dummyZY, dummyB).x - gRes.x;
                    vec3 n = normalize(vec3(dx, dy, dz) + vec3(1e-6));

                    float isFace = smoothstep(0.55, 0.88, abs(n.x));
                    float isAxle = step(1.5, gRes.y);
                    float patina = fbm4(localZY * 6.5 + vec2(bMod * 5.0));
                    float brush = 0.5 + 0.5 * sin(length(localZY) * 95.0);

                    // Dark aged antique bronze faces + dark forged steel extruded sides & axles + localized beveled gold specular (zero bloom washout!)
                    vec3 bronzeFace = mix(vec3(0.022, 0.016, 0.007), vec3(0.095, 0.064, 0.022), (0.35 + 0.35 * brush + 0.30 * patina) * bBoost);
                    vec3 darkSteel = mix(vec3(0.012, 0.012, 0.012), vec3(0.036, 0.034, 0.032), patina);
                    vec3 matBase = mix(darkSteel, bronzeFace, isFace * (1.0 - isAxle));
                    vec3 specTint = mix(vec3(0.58, 0.54, 0.46), vec3(1.15, 0.84, 0.36) * bBoost, isFace * (1.0 - isAxle));

                    vec3 toRose = normalize(vec3(0.0, 4.85, 26.5) - p);
                    float ndlSun = sat(dot(n, sunDir));
                    float ndlRose = sat(dot(n, toRose));
                    vec3 hSun = normalize(sunDir - ray);
                    vec3 hRose = normalize(toRose - ray);
                    float specSun = pow(sat(dot(n, hSun)), 68.0) * 1.38 + pow(sat(dot(n, hSun)), 20.0) * 0.24;
                    float specRose = pow(sat(dot(n, hRose)), 48.0) * 0.78 * gBoost;
                    float fres = pow(1.0 - sat(dot(n, -ray)), 3.8);
                    float bevelEdge = (1.0 - isFace) * smoothstep(0.18, 0.65, abs(n.x));

                    vec3 amb = vec3(0.018, 0.016, 0.014);
                    vec3 lit = amb
                        + vec3(0.88, 0.64, 0.32) * ndlSun * sBoost
                        + vec3(0.75, 0.44, 0.16) * ndlRose * gBoost * 0.35;
                    vec3 col = matBase * lit
                        + specTint * (vec3(1.25, 0.96, 0.48) * specSun * sBoost + vec3(1.12, 0.70, 0.26) * specRose)
                        + specTint * (0.20 * fres + 0.32 * bevelEdge * (0.35 + 0.65 * ndlSun));

                    outT = tm;
                    outN = n;
                    outCol = col;
                    hitAny = true;
                    break;
                }
                tm += max(0.016, gRes.x * 0.85);
            }
    }
    return hitAny;
}

// ---------- Colossal Swinging Gilded Brass Pendulums ----------
bool tracePendulums(vec3 eye, vec3 ray, float tMax, float t, out float outT, out vec3 outN, out vec3 outCol) {
    outT = tMax;
    outN = vec3(0.0, 0.0, -1.0);
    outCol = vec3(0.0);
    if (ray.z < 0.05) { return false; }

    bool hitAny = false;
    float pAngle = 0.32 * sin(pendulum * TAU + 0.45);
    float bBoost = 0.45 + 0.85 * sat(brass);
    float gBoost = 0.35 + 1.05 * sat(dialGlow);
    vec3 sunDir = normalize(vec3(0.68, 0.62, -0.38));

    for (int pi = 0; pi < 2; pi++) {
        float pz = (pi == 0) ? 7.4 : 15.6;
        float ang = (pi == 0) ? pAngle : (-pAngle * 0.85 + 0.12);
        float pivotY = 10.2;
        float rodLen = (pi == 0) ? 5.65 : 6.10;
        float bobR = (pi == 0) ? 0.56 : 0.48;

        float tz = (pz - eye.z) / ray.z;
        if (tz <= 0.5 || tz >= outT) { continue; }
        vec3 hp = eye + ray * tz;

        vec2 pivot = vec2(0.0, pivotY);
        vec2 dir = vec2(sin(ang), -cos(ang));
        vec2 perp = vec2(dir.y, -dir.x);
        vec2 bobC = pivot + dir * rodLen;

        vec2 relB = hp.xy - bobC;
        float rB = length(relB);
        if (rB < bobR) {
            float uR = rB / bobR;
            float nz = -sqrt(max(0.05, 1.0 - 0.65 * uR * uR));
            vec3 n = normalize(vec3(relB.x / bobR * 0.85, relB.y / bobR * 0.85, nz));
            float ring = smoothstep(0.76, 0.82, uR) * (1.0 - smoothstep(0.84, 0.90, uR));
            float spun = 0.5 + 0.5 * sin(rB * 140.0);
            vec3 gold = mix(vec3(0.065, 0.044, 0.015), vec3(0.32, 0.22, 0.075), (0.35 + 0.40 * spun + 0.25 * ring) * bBoost);
            vec3 hSun = normalize(sunDir - ray);
            float spec = pow(sat(dot(n, hSun)), 64.0) * 2.4 + pow(sat(dot(n, hSun)), 16.0) * 0.45;
            float fres = pow(1.0 - sat(dot(n, -ray)), 3.2);
            vec3 col = gold * (vec3(0.045, 0.036, 0.022) + vec3(1.05, 0.78, 0.38) * sat(dot(n, sunDir)) * (0.45 + 0.60 * sat(sunbeams)))
                + vec3(1.55, 1.15, 0.48) * spec * bBoost + vec3(0.70, 0.44, 0.16) * fres * gBoost * 0.52;
            outT = tz;
            outN = n;
            outCol = col;
            hitAny = true;
            continue;
        }

        vec2 relP = hp.xy - pivot;
        float along = dot(relP, dir);
        float across = dot(relP, perp);
        if (along > 0.0 && along < rodLen) {
            float dRod = abs(abs(across) - 0.085);
            float clampBand = abs(wrapMod(along, 1.35) - 0.675);
            bool hitRod = (dRod < 0.036) || (abs(across) < 0.14 && clampBand < 0.055);
            if (hitRod) {
                float uAcross = clamp((abs(across) - 0.085) / 0.036, -1.0, 1.0);
                vec3 n = normalize(vec3(perp * uAcross * 0.8, -0.6));
                vec3 gold = vec3(0.32, 0.22, 0.08) * bBoost;
                float spec = pow(sat(dot(n, normalize(sunDir - ray))), 44.0) * 1.9;
                outT = tz;
                outN = n;
                outCol = gold * (vec3(0.08, 0.06, 0.04) + vec3(1.1, 0.82, 0.42) * sat(dot(n, sunDir))) + vec3(1.45, 1.08, 0.48) * spec * bBoost;
                hitAny = true;
            }
        }
    }
    return hitAny;
}

// ---------- Cathedral Limestone Shading + Clerestory Sunlight (Linear Periodic-Z -> Zero Jacobian Streaks!) ----------
vec3 shadeCathedral(vec3 p, vec3 n, vec3 ray, float matId, float zScroll, float t) {
    float gBoost = 0.35 + 1.05 * sat(dialGlow);
    float sBoost = 0.35 + 1.05 * sat(sunbeams);
    vec3 sunDir = normalize(vec3(0.68, 0.62, -0.38));

    if (matId > 2.5) {
        float lead = 1.0 - smoothstep(0.0, 0.03, abs(fract(p.y * 2.2) - 0.5));
        float leadZ = 1.0 - smoothstep(0.0, 0.03, abs(fract((p.z + zScroll) * 2.4) - 0.5));
        return vec3(2.6, 2.15, 1.48) * sBoost * (1.0 - 0.85 * max(lead, leadZ));
    }

    // Linear integer-periodic Z triplanar noise (exact unit Jacobian on every wall, floor & vault, zero sliding seam!)
    float pzLin = p.z + zScroll;
    vec3 tw = abs(n);
    tw = tw * tw;
    tw /= max(0.0001, tw.x + tw.y + tw.z);
    float stoneN = 0.0;
    float grain = 0.0;
    if (tw.x > 0.01) {
        stoneN += (noise2Z(vec2(p.y * 1.6, pzLin * 1.5), 18.0) * 0.65 + noise2Z(vec2(p.y * 3.4, pzLin * 3.0), 36.0) * 0.35) * tw.x;
        grain += noise2Z(vec2(p.y * 9.5, pzLin * 9.0), 108.0) * tw.x;
    }
    if (tw.y > 0.01) {
        stoneN += (noise2Z(vec2(p.x * 1.6, pzLin * 1.5), 18.0) * 0.65 + noise2Z(vec2(p.x * 3.4, pzLin * 3.0), 36.0) * 0.35) * tw.y;
        grain += noise2Z(vec2(p.x * 9.5, pzLin * 9.0), 108.0) * tw.y;
    }
    if (tw.z > 0.01) {
        stoneN += (noise2(vec2(p.x * 1.6, p.y * 1.6)) * 0.65 + noise2(vec2(p.x * 3.4, p.y * 3.4)) * 0.35) * tw.z;
        grain += noise2(vec2(p.x * 9.5, p.y * 9.5)) * tw.z;
    }

    vec3 albedo;
    float specPow = 18.0;
    float specAmp = 0.12;
    if (matId > 1.5) {
        albedo = mix(vec3(0.022, 0.020, 0.020), vec3(0.062, 0.056, 0.050), stoneN);
        specPow = 36.0;
        specAmp = 0.45;
    } else {
        float jY = 1.0 - smoothstep(0.0, 0.028, abs(fract(p.y * 2.0) - 0.5));
        float jZ = 1.0 - smoothstep(0.0, 0.028, abs(fract(pzLin * 1.0 + 0.5 * floor(p.y * 2.0)) - 0.5));
        float mortar = max(jY, jZ);
        albedo = mix(vec3(0.060, 0.054, 0.048), vec3(0.145, 0.130, 0.110), stoneN) * (0.74 + 0.42 * grain) * (1.0 - 0.38 * mortar);
    }

    float bz = wrapMod(pzLin, BAY_Z);
    float beamPhase = (bz - 0.5 * BAY_Z) + (p.y - 3.0) * 0.18;
    float sunPool = exp(-sq(beamPhase * 0.85)) * smoothstep(-3.8, 4.8, p.x + p.y * 0.45);

    vec3 toRose = vec3(0.0, 4.85, 26.5) - p;
    float rDist = length(toRose);
    vec3 roseDir = toRose / max(0.1, rDist);
    float ndlRose = max(dot(n, roseDir), 0.10);
    float roseAtt = 1.0 / (1.0 + 0.016 * rDist * rDist);

    float ndlSun = sat(dot(n, sunDir));
    vec3 amb = vec3(0.034, 0.032, 0.034) * (0.45 + 0.55 * sat(n.y * 0.5 + 0.5));
    vec3 lit = amb
        + vec3(1.35, 0.98, 0.52) * ndlSun * (0.20 + 0.98 * sunPool) * sBoost
        + vec3(1.25, 0.76, 0.25) * ndlRose * roseAtt * gBoost * 0.82;

    float spec = pow(sat(dot(n, normalize(sunDir - ray))), specPow) * specAmp * sBoost;
    float floorAO = 0.45 + 0.55 * smoothstep(-0.8, 0.6, p.y);
    return albedo * floorAO * lit + vec3(1.2, 0.92, 0.52) * spec;
}

// ---------- Volumetric Clerestory Sunbeams, Rose-Window Haze & Fine Drifting Dust Motes ----------
vec3 applyAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t) {
    float sBoost = sat(sunbeams);
    float gBoost = sat(dialGlow);
    float dBoost = sat(dust);

    float fog = 1.0 - exp(-max(0.0, depth - 5.5) * 0.018);
    vec3 fogCol = mix(vec3(0.028, 0.024, 0.022), vec3(0.16, 0.10, 0.045), gBoost * 0.52);
    vec3 outCol = mix(col, fogCol, fog * 0.54);

    if (ray.z > 0.12) {
        float startBay = floor((eye.z + zScroll) / BAY_Z);
        for (int k = 0; k < 4; k++) {
            float sz = (startBay + float(k) + 0.5) * BAY_Z - zScroll;
            float st = (sz - eye.z) / ray.z;
            if (st <= 1.2 || st >= depth || sz > 25.8) { continue; }
            vec3 sp = eye + ray * st;
            if (abs(sp.x) > 5.4 || sp.y < -0.5 || sp.y > 9.0) { continue; }
            float beamCoord = (sp.y - 4.6) - (sp.x - 1.5) * 0.92;
            float shaft = exp(-sq(beamCoord * 0.54)) * smoothstep(-4.6, 5.2, sp.x + sp.y * 0.35);
            float wisp = 0.55 + 0.45 * noise2(vec2(sp.x * 0.75 + 0.25 * sin(t), sp.y * 0.55 - 0.20 * cos(t)));
            outCol += vec3(0.88, 0.62, 0.26) * shaft * wisp * sBoost * 0.11 * exp(-0.045 * st);

            if (dBoost > 0.02) {
                vec2 mUV = sp.xy * 2.6 + vec2(0.18 * sin(t + float(k)), 0.14 * cos(t - float(k)));
                vec2 mCell = floor(mUV);
                vec2 mF = fract(mUV) - vec2(0.5);
                float mH = hash21(mCell + vec2(float(k) * 19.0, 7.0));
                if (mH > 0.82) {
                    vec2 jitter = (vec2(hash21(mCell + 3.1), hash21(mCell + 8.7)) - 0.5) * 0.62;
                    float mote = exp(-dot(mF - jitter, mF - jitter) * 280.0);
                    outCol += vec3(1.45, 1.08, 0.48) * mote * (0.28 + 0.72 * shaft) * dBoost * (0.4 + 0.6 * sBoost);
                }
            }
        }
    }

    vec3 toRose = normalize(vec3(0.0, 4.85, 26.5) - eye);
    float rAlign = sat(dot(ray, toRose));
    outCol += vec3(0.40, 0.22, 0.07) * pow(rAlign, 18.0) * gBoost * 0.18;
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (gl_FragCoord.xy - 0.5 * res) / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = travel * PERIOD_Z;

    float alt = sat(altitude) - 0.5;
    vec3 eye = vec3(
        0.16 * sin(t),
        2.65 + 0.55 * alt + 0.06 * cos(t),
        0.0
    );
    vec3 lookAt = vec3(
        -0.06 * sin(t),
        3.95 + 0.25 * alt,
        24.0
    );
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.94 + right * uv.x + up * uv.y);

    float bestT = 26.5 / max(ray.z, 0.001);
    if (ray.z <= 0.001) { bestT = 40.0; }
    vec3 finalCol = vec3(0.04, 0.035, 0.03);
    bool hitSolid = false;

    // 1. Trace foreground extruded 3D gear trains & pendulums FIRST to clamp bestT before cathedral march!
    float gT;
    vec3 gN;
    vec3 gCol;
    if (traceClockworkGears(eye, ray, bestT, zScroll, t, gT, gN, gCol)) {
        bestT = gT;
        finalCol = gCol;
        hitSolid = true;
    }
    if (tracePendulums(eye, ray, bestT, t, gT, gN, gCol)) {
        bestT = gT;
        finalCol = gCol;
        hitSolid = true;
    }

    // 2. Raymarch Gothic cathedral vault, piers, balconies & iron frames ONLY up to bestT!
    float tm = 0.25;
    float marchLim = min(bestT, 26.45);
    for (int i = 0; i < 34; i++) {
        if (tm >= marchLim) { break; }
        vec3 p = eye + ray * tm;
        vec2 resC = mapCathedral(p, zScroll);
        if (resC.x < 0.014) {
            bestT = tm;
            float e = 0.012;
            float dx = mapCathedral(p + vec3(e, 0.0, 0.0), zScroll).x - resC.x;
            float dy = mapCathedral(p + vec3(0.0, e, 0.0), zScroll).x - resC.x;
            float dz = mapCathedral(p + vec3(0.0, 0.0, e), zScroll).x - resC.x;
            vec3 n = normalize(vec3(dx, dy, dz) + vec3(1e-6));
            finalCol = shadeCathedral(p, n, ray, resC.y, zScroll, t);
            hitSolid = true;
            break;
        }
        tm += max(0.065, resC.x * 0.92);
    }

    // 3. Shade far backlit amber rose-window clock wall ONLY for rays that actually reach z = 26.5m!
    if (!hitSolid && ray.z > 0.001) {
        finalCol = shadeClockRoseWall(eye + ray * bestT, t);
    }

    finalCol = applyAtmosphere(eye, ray, finalCol, bestT, zScroll, t);
    fragColor = vec4(max(finalCol, vec3(0.0)), 1.0);
}

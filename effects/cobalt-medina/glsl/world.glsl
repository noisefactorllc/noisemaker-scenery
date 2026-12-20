#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float stroll;
uniform float altitude;
uniform float lanterns;
uniform float cobalt;
uniform float wetness;
uniform float twilight;
uniform float foliage;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float BAY_Z = 6.0;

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

float fbm3Z(vec2 p, float repY) {
    float v = 0.0;
    float a = 0.52;
    vec2 q = p;
    float r = repY;
    for (int i = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// Winding Chefchaouen medina alley centerline
float alleyCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.62 * sin(a) - 0.20 * cos(2.0 * a + 0.45);
}

// Smooth wall half-width keeping SDF continuous across bays
float alleyWallX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 1.94 + 0.08 * sin(2.0 * a + 0.3) - 0.05 * cos(4.0 * a);
}

// Gently terraced medina roofline parapet height
float alleyWallH(float pzLin, float side) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 6.45 + 0.48 * sin(2.0 * a + side * 1.1) + 0.28 * cos(4.0 * a - side * 0.7);
}

// Deep blue-hour Moroccan twilight sky seamlessly meeting distant misty blue kasbah silhouettes
vec3 evalMedinaSky(vec3 rd, float t) {
    float tw = 0.52 + 0.72 * sat(twilight);
    float up = sat(rd.y);
    vec3 horCol = vec3(0.085, 0.175, 0.39) * tw;
    vec3 zenCol = vec3(0.020, 0.058, 0.17) * tw;
    vec3 sky = mix(horCol, zenCol, smoothstep(0.0, 0.64, up));
    if (rd.y > 0.01) {
        vec2 cUV = rd.xz / (rd.y + 0.22);
        float c1 = noise2(cUV * 1.5 + vec2(0.12 * sin(t), 0.14 * cos(t)));
        float c2 = noise2(cUV * 3.8 - vec2(0.10 * cos(t), 0.08 * sin(t)));
        float mask = smoothstep(0.30, 0.76, c1 * 0.62 + c2 * 0.38);
        sky = mix(sky, vec3(0.18, 0.31, 0.56) * tw, mask * 0.50);
    }
    // Soft misty distant terraced blue kasbah mass closing the lower vanishing horizon without sharp cutouts
    float az = atan(rd.x, max(rd.z, 0.001));
    float endH = 0.145 + 0.038 * smoothstep(0.03, 0.14, abs(az - 0.02)) + 0.014 * sin(az * 22.0);
    float kasbahMask = 1.0 - smoothstep(endH - 0.012, endH + 0.006, rd.y);
    vec3 mistTone = mix(vec3(0.042, 0.088, 0.205) * tw, vec3(0.22, 0.14, 0.08) * sat(lanterns), 0.22);
    vec3 kasbahCol = mix(mistTone, vec3(0.075, 0.145, 0.31) * tw, smoothstep(0.0, endH, rd.y) * 0.45);
    sky = mix(sky, kasbahCol, kasbahMask);
    return sky;
}

// Warm localized Moravian star lantern wall spill with pierced radial filigree shadows
vec3 evalStarLanternLights(vec3 p, vec3 n, float zScroll, float t) {
    float lBoost = 0.35 + 1.15 * sat(lanterns);
    float pzLin = p.z + zScroll;
    float k0 = floor(pzLin / BAY_Z);
    vec3 acc = vec3(0.0);

    for (int k = -1; k <= 1; k++) {
        float idx = k0 + float(k);
        float lz = (idx + 0.5) * BAY_Z - zScroll;
        float idMod = wrapMod(idx, 4.0);
        float sideOff = (wrapMod(idMod, 2.0) < 0.5) ? -0.34 : 0.34;
        float lx = alleyCenterX(lz + zScroll) + sideOff;
        float ly = 3.22 + 0.18 * sin(idMod * 1.9);
        vec3 toL = vec3(lx, ly, lz) - p;
        float d2 = dot(toL, toL);
        vec3 lDir = toL / max(0.08, sqrt(d2));
        float diff = 0.14 + 0.86 * sat(dot(n, lDir));
        float fAng = atan(lDir.y, lDir.z);
        float fAz = atan(lDir.x, lDir.z);
        // Intricate pierced brass star filigree cast across nearby limewashed plaster
        float filigree = 0.56 + 0.44 * smoothstep(-0.30, 0.58, sin(fAng * 18.0) * cos(fAz * 18.0));
        float flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 2.1);
        float dFade = 1.0 - smoothstep(5.6, 8.6, abs(lz - p.z));
        // Strong warm golden spill right beside each lantern tapering cleanly down the alley
        float localPool = 1.0 / (0.42 + 0.44 * d2);
        acc += vec3(2.45, 1.44, 0.48) * lBoost * flick * filigree * diff * dFade * localPool;
    }
    return acc;
}

// Chefchaouen facades, molded doorway surrounds, varied bay upper windows, iron brackets, seated eaves & pots
// matId: 1 = flaking limewash stucco, 2 = carved dark cedar door/shutter, 3 = terracotta tiles/pots, 4 = wrought iron/glass
vec2 mapMedina(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float cx = alleyCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);
    float side = (dx >= 0.0) ? 1.0 : -1.0;

    float bayIdx = floor(pzLin / BAY_Z);
    float bMod = wrapMod(bayIdx, 4.0);
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float wallX = alleyWallX(pzLin);
    float wallH = alleyWallH(pzLin, side);
    float plasterWave = 0.024 * sin(p.y * 2.6 + pzLin * (4.0 * TAU / PERIOD_Z))
                      + 0.014 * cos(p.y * 5.2 - pzLin * (8.0 * TAU / PERIOD_Z));
    float dWall = max(wallX + plasterWave - ax, p.y - wallH);

    // Molded horizontal stucco stringcourse ledge & wall relief cornice dividing lower/upper story
    float dBelt = sdBox(vec3(ax - (wallX - 0.04), p.y - 2.98, 0.0), vec3(0.09, 0.065, 10.0));
    float dBasePlinth = max((wallX - 0.05) - ax, p.y - 0.24);
    dWall = min(dWall, min(dBelt, dBasePlinth));

    // Recessed horseshoe doorway archway with molded surround pilasters
    float doorZ = bz - side * 0.35;
    float archCenterY = 1.78;
    vec2 archP = vec2(doorZ, p.y - archCenterY);
    float inHorseshoe = (p.y < archCenterY) ? (abs(doorZ) - 0.56) : (length(archP) - 0.64);
    float dDoorCut = max(max(inHorseshoe, -p.y - 0.1), ax - (wallX + 0.36));
    dWall = max(dWall, -dDoorCut);

    float dFrame = max(max(abs(doorZ) - 0.88, max(p.y - 2.68, -p.y)), (wallX - 0.10) - ax);
    dFrame = max(dFrame, -dDoorCut);
    dWall = min(dWall, dFrame);

    float dDoor = max(max(inHorseshoe - 0.05, -p.y - 0.1), (wallX + 0.28) - ax);

    // Varied upper windows by bay: alternating single tall arched casements and twin shuttered casements
    float winZ1 = bz + side * 0.82;
    float winZ2 = bz - side * 1.18;
    float winH = (wrapMod(bMod + (side > 0.0 ? 1.0 : 0.0), 2.0) < 0.5) ? 0.56 : 0.44;
    float winY1 = 3.92 + 0.18 * sin(bMod * 1.7 + side);
    float winY2 = 4.48 - 0.14 * cos(bMod * 2.1 - side);
    float dWinCut1 = max(max(abs(winZ1) - 0.36, abs(p.y - winY1) - winH), ax - (wallX + 0.28));
    float dWinCut2 = max(max(abs(winZ2) - 0.28, abs(p.y - winY2) - 0.42), ax - (wallX + 0.26));
    float dWinCut = min(dWinCut1, dWinCut2);
    dWall = max(dWall, -dWinCut);

    // Molded projecting window sills and arched upper frames
    float dSill1 = sdBox(vec3(ax - (wallX - 0.06), p.y - (winY1 - winH - 0.04), winZ1), vec3(0.12, 0.055, 0.44));
    float dSill2 = sdBox(vec3(ax - (wallX - 0.05), p.y - (winY2 - 0.46), winZ2), vec3(0.10, 0.048, 0.34));
    dWall = min(dWall, min(dSill1, dSill2));

    float dWinBack1 = max(max(abs(winZ1) - 0.38, abs(p.y - winY1) - (winH + 0.02)), (wallX + 0.23) - ax);
    float dWinBack2 = max(max(abs(winZ2) - 0.30, abs(p.y - winY2) - 0.44), (wallX + 0.21) - ax);
    float dWinBack = min(dWinBack1, dWinBack2);

    // Scalloped terracotta clay barrel-tile doorway hoods & parapet roof tiles seated flush into masonry
    float barrelRib = 0.024 * abs(sin(pzLin * (48.0 * TAU / PERIOD_Z)));
    float dHood = sdBox(vec3(ax - (wallX - 0.06), p.y - (2.76 + barrelRib), doorZ), vec3(0.32, 0.09, 0.96));
    // Flush parapet coping tile seated solidly atop the wall crown
    float dRoofEave = sdBox(vec3(ax - (wallX + 0.08), p.y - (wallH + 0.06 + barrelRib), 0.0), vec3(0.38, 0.11, 10.0));
    // Small terracotta awning over main upper bay window
    float dWinHood = sdBox(vec3(ax - (wallX - 0.04), p.y - (winY1 + winH + 0.08 + barrelRib * 0.7), winZ1), vec3(0.22, 0.065, 0.46));

    // Rounded bulbous terracotta flowerpots grounded beside each doorway
    float potZ = doorZ + 1.08;
    vec3 pq = vec3(ax - (wallX - 0.28), p.y - 0.26, potZ);
    float potBulge = 0.175 + 0.075 * sin(sat(p.y / 0.52) * PI * 0.82);
    float dPot = max(length(pq.xz) - potBulge, abs(pq.y) - 0.26);
    float dTerra = min(min(min(dHood, dRoofEave), dWinHood), dPot);

    // Wrought-iron cross-wires, ornamental scroll wall brackets & horizontal wall conduit pipe
    float lZ = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float wireArc = 4.24 - 0.15 * (1.0 - sq(dx / 2.0));
    float dWire = max(length(vec2(p.y - wireArc, lZ)) - 0.015, ax - (wallX + 0.12));
    // Ornamental dark iron scroll bracket bracing the lantern wire into each side wall
    float dBracketArm = sdBox(vec3(ax - (wallX - 0.22), p.y - 4.22, lZ), vec3(0.28, 0.025, 0.022));
    float dBracketBrace = max(abs((ax - (wallX - 0.36)) + (p.y - 3.92) * 0.85) - 0.022, max(abs(lZ) - 0.020, max(3.75 - p.y, max(p.y - 4.24, (wallX - 0.42) - ax))));
    float dConduit = length(vec2(ax - (wallX - 0.03), p.y - 3.06)) - 0.016;
    float dIron = min(min(dWinBack, dWire), min(min(dBracketArm, dBracketBrace), dConduit));

    vec2 best = vec2(dWall, 1.0);
    if (dDoor < best.x) { best = vec2(dDoor, 2.0); }
    if (dIron < best.x) { best = vec2(dIron, 4.0); }
    if (dTerra < best.x) { best = vec2(dTerra, 3.0); }
    return best;
}

// Sharp polyhedral pierced-brass Moravian star lanterns with dark soldered bronze ribs
bool traceStarLanterns(vec3 eye, vec3 ray, float tMax, float zScroll, float t, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    if (ray.z < 0.04) { return false; }

    float lBoost = 0.35 + 1.15 * sat(lanterns);
    float pzStart = eye.z + zScroll;
    float k0 = floor(pzStart / BAY_Z);
    bool hit = false;

    for (int k = 0; k < 6; k++) {
        float idx = k0 + float(k);
        float lz = (idx + 0.5) * BAY_Z - zScroll;
        if (lz < eye.z + 0.8 || lz > 34.0) { continue; }
        float idMod = wrapMod(idx, 4.0);
        float sideOff = (wrapMod(idMod, 2.0) < 0.5) ? -0.34 : 0.34;
        float swayX = 0.04 * sin(t + idMod * 1.57);
        vec3 c = vec3(alleyCenterX(lz + zScroll) + sideOff + swayX, 3.22 + 0.18 * sin(idMod * 1.9), lz);

        vec3 oc = eye - c;
        float qb = dot(oc, ray);
        float qc = dot(oc, oc) - 0.45 * 0.45;
        float disc = qb * qb - qc;
        if (disc < 0.0) { continue; }
        float sqD = sqrt(disc);
        float tNear = max(0.35, -qb - sqD);
        float tFar = min(outT, -qb + sqD);
        if (tNear >= tFar) { continue; }

        float tm = tNear;
        for (int st = 0; st < 22; st++) {
            if (tm > tFar) { break; }
            vec3 p = eye + ray * tm;
            vec3 q = p - c;
            float rot = t * 0.5 + idMod * 1.1;
            float cr = cos(rot);
            float sr = sin(rot);
            q = vec3(q.x * cr - q.z * sr, q.y, q.x * sr + q.z * cr);

            float r = length(q);
            vec3 aq = abs(q) / max(0.001, r);
            float axisSpikes = pow(max(aq.x, max(aq.y, aq.z)), 8.5);
            float diagSpikes = pow(sat((aq.x + aq.y + aq.z) * 0.57735), 9.5);
            float starR = 0.11 + 0.30 * max(axisSpikes, diagSpikes);
            float dStar = (r - starR) * 0.44;
            float dChain = max(length(q.xz) - 0.012, max(-q.y, q.y - 1.02));
            float d = min(dStar, dChain);
            if (d < 0.006) {
                outT = tm;
                hit = true;
                if (dChain < dStar) {
                    outCol = vec3(0.020, 0.016, 0.012);
                } else {
                    float ribA = min(min(abs(aq.x - aq.y), abs(aq.y - aq.z)), abs(aq.x - aq.z));
                    float ribB = min(aq.x, min(aq.y, aq.z));
                    float bronzeFrame = 1.0 - smoothstep(0.055, 0.105, min(ribA, ribB * 1.15));
                    float lace = 0.5 + 0.5 * sin(atan(q.z, q.x) * 26.0) * cos(q.y * 62.0);
                    float glassHole = smoothstep(0.30, 0.76, lace) * (1.0 - bronzeFrame * 0.96);
                    float coreGlow = exp(-r * 7.5);
                    float flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 2.1);
                    vec3 darkBrass = vec3(0.042, 0.022, 0.008);
                    vec3 warmGlass = mix(vec3(1.55, 0.78, 0.16), vec3(2.55, 1.85, 0.82), sat(coreGlow * 1.1 + glassHole * 0.30)) * lBoost * flick;
                    outCol = mix(darkBrass, warmGlass, sat(0.10 + 0.85 * glassHole + coreGlow * 0.48) * (1.0 - bronzeFrame * 0.82));
                }
                break;
            }
            tm += max(0.009, d);
        }
    }
    return hit;
}

// Layered feathery potted ferns anchored inside terracotta wall pots
bool tracePottedFerns(vec3 eye, vec3 ray, float tMax, float zScroll, float t, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    if (ray.z < 0.05) { return false; }

    float fBoost = 0.55 + 0.85 * sat(foliage);
    float pzStart = eye.z + zScroll;
    float k0 = floor(pzStart / BAY_Z);
    bool hit = false;

    for (int k = 0; k < 5; k++) {
        float idx = k0 + float(k);
        float bMod = wrapMod(idx, 4.0);
        for (int s = 0; s < 2; s++) {
            float side = (s == 0) ? -1.0 : 1.0;
            float fzBase = (idx + 0.5) * BAY_Z + side * 0.35 - 1.08 - zScroll;
            if (fzBase < eye.z + 0.5 || fzBase > 25.0) { continue; }
            // Two staggered depth cards per pot give lush 3D feathery fern volume
            for (int l = 0; l < 2; l++) {
                float fl = float(l);
                float fz = fzBase + (fl - 0.5) * 0.14;
                float ft = (fz - eye.z) / ray.z;
                if (ft <= 0.4 || ft >= outT) { continue; }

                float lpz = fz + zScroll;
                float wallX = alleyWallX(lpz);
                float fx = alleyCenterX(lpz) + side * (wallX - 0.28);
                vec3 hp = eye + ray * ft;
                vec2 q = vec2(hp.x - fx, hp.y - (0.50 + 0.04 * fl));
                // Gentle outward droop curving outer fern fronds over the pot rim
                float droopY = q.y + 0.35 * q.x * q.x;
                vec2 qd = vec2(q.x, droopY);
                float r = length(qd);
                if (r > 0.52 || q.y < -0.10) { continue; }

                float ang = atan(qd.y + 0.14, qd.x);
                float sway = 0.042 * sin(t + bMod * 1.9 + side + fl * 1.4);
                float fan = smoothstep(-0.14, 0.34, qd.y + 0.14);
                float f1 = pow(sat(0.5 + 0.5 * cos((ang + sway + fl * 0.45) * 18.0)), 1.65);
                float f2 = pow(sat(0.5 + 0.5 * sin((ang - sway * 0.8 + fl * 0.7) * 11.0 + 1.1)), 1.75);
                float radLim = (0.14 + 0.34 * max(f1, f2 * 0.88)) * fan;
                if (r < radLim) {
                    float uR = sat(r / max(0.05, radLim));
                    float pinna = 0.62 + 0.38 * sin(uR * 28.0 + ang * 18.0);
                    vec3 leafCol = mix(vec3(0.008, 0.032, 0.008), vec3(0.088, 0.185, 0.034), uR * pinna) * fBoost * (0.82 + 0.24 * fl);
                    vec3 lit = vec3(0.14, 0.24, 0.42) * sat(twilight) + evalStarLanternLights(hp, vec3(-side * 0.5, 0.85, 0.0), zScroll, t) * 0.62;
                    outT = ft;
                    outCol = leafCol * lit;
                    hit = true;
                }
            }
        }
    }
    return hit;
}

// Hand-troweled Chefchaouen flaking limewash stucco, carved cedar doors, scalloped terracotta & grilled windows
vec3 shadeMedinaWall(vec3 p, vec3 n, float matId, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float tw = 0.52 + 0.72 * sat(twilight);
    float cob = 0.55 + 0.65 * sat(cobalt);

    float plasterMacro = fbm3Z(vec2(p.y * 1.8, pzLin * 1.5), 36.0);
    float plasterFine = noise2Z(vec2(p.y * 7.5 + p.x * 3.0, pzLin * 6.0), 144.0);
    float grit = noise2Z(vec2(p.y * 18.0, pzLin * 12.0), 288.0);
    float flakeEdge = abs(plasterMacro - 0.54);

    vec3 bumpN = normalize(n + vec3(0.0, (plasterFine - 0.5) * 0.24 + (grit - 0.5) * 0.15, (plasterMacro - 0.5) * 0.22 + (grit - 0.5) * 0.14));

    vec3 albedo = vec3(0.15);
    vec3 emissive = vec3(0.0);
    if (matId < 1.5) {
        float dadoEdge = 1.68 + (plasterMacro - 0.5) * 0.74 + (plasterFine - 0.5) * 0.24;
        float dado = 1.0 - smoothstep(dadoEdge - 0.22, dadoEdge + 0.35, p.y);
        float peel = smoothstep(0.55, 0.74, plasterMacro * 0.68 + plasterFine * 0.32);
        float chipLine = 1.0 - smoothstep(0.015, 0.055, flakeEdge);

        vec3 deepCobalt = vec3(0.052, 0.140, 0.42) * cob;
        vec3 powderPeriwinkle = vec3(0.24, 0.35, 0.58) * cob;
        vec3 paleLimestone = vec3(0.36, 0.40, 0.45);
        vec3 wall = mix(powderPeriwinkle, deepCobalt, dado * 0.88);
        wall = mix(wall, paleLimestone, peel * 0.58);
        wall *= (0.76 + 0.34 * grit) * (1.0 - chipLine * 0.24);
        float dampBase = 1.0 - smoothstep(0.0, 0.52, p.y);
        wall *= mix(1.0, 0.58, dampBase * 0.78);
        albedo = wall;
    } else if (matId < 2.5) {
        // Carved weathered dark cedar double door with strictly integer-periodic plank seams (92 cycles / 24m)
        float plank = 1.0 - smoothstep(0.018, 0.065, abs(fract(pzLin * (92.0 / PERIOD_Z)) - 0.5));
        float rail = 1.0 - smoothstep(0.04, 0.10, abs(fract(p.y * 1.15) - 0.5));
        float woodGrain = noise2Z(vec2(p.y * 2.5, pzLin * 16.0), 384.0);
        vec3 darkCedar = vec3(0.032, 0.016, 0.008);
        vec3 warmWalnut = vec3(0.118, 0.064, 0.028);
        albedo = mix(darkCedar, warmWalnut, sat(woodGrain * 0.65 + plasterFine * 0.35)) * (1.0 - 0.48 * plank) * (0.82 + 0.25 * rail);
    } else if (matId < 3.5) {
        float rib = 0.5 + 0.5 * sin(pzLin * (48.0 * TAU / PERIOD_Z));
        vec3 clayDark = vec3(0.105, 0.042, 0.022);
        vec3 clayWarm = vec3(0.24, 0.100, 0.050);
        albedo = mix(clayDark, clayWarm, sat(plasterMacro * 0.55 + rib * 0.30 + grit * 0.15));
        // Subtle pot base contact AO where clay rests on the cobblestones
        albedo *= mix(0.55, 1.0, smoothstep(0.0, 0.16, p.y));
    } else {
        // Wrought-iron brackets, cross-wires, and grilled upper windows with occasional warm candlelit room glow
        float grZ = abs(fract(pzLin * 5.0) - 0.5);
        float grY = abs(fract(p.y * 5.0) - 0.5);
        float bar = sat(step(grZ, 0.11) + step(grY, 0.11));
        float isWin = smoothstep(alleyWallX(pzLin) + 0.14, alleyWallX(pzLin) + 0.22, abs(p.x - alleyCenterX(pzLin)));
        float bayMod = wrapMod(floor(pzLin / BAY_Z), 4.0);
        float roomLit = step(0.45, hash21(vec2(bayMod * 3.0 + (p.x > alleyCenterX(pzLin) ? 7.0 : 1.0), floor(p.y * 0.5))));
        albedo = mix(vec3(0.010, 0.018, 0.036), vec3(0.022, 0.024, 0.028), bar);
        emissive = vec3(0.82, 0.46, 0.16) * isWin * (1.0 - bar) * roomLit * sat(lanterns) * 0.65;
    }

    float wallX = alleyWallX(pzLin);
    float recessAO = 1.0 - smoothstep(wallX + 0.04, wallX + 0.34, abs(p.x - alleyCenterX(pzLin))) * 0.48;
    // Contact shadow right under eaves and stringcourses
    float eaveAO = 1.0 - 0.32 * exp(-abs(p.y - 2.66) * 8.0);
    vec3 skyAmb = mix(vec3(0.052, 0.115, 0.26), vec3(0.19, 0.33, 0.60), sat(bumpN.y * 0.5 + 0.5)) * tw;
    vec3 lLit = evalStarLanternLights(p, bumpN, zScroll, t);
    return albedo * recessAO * eaveAO * (skyAmb + lLit) + emissive;
}

// Worn irregular chipped Moroccan cobblestones with pot contact shadows & wet gold starlight reflection
vec3 shadeCobbles(vec3 p, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float wet = sat(wetness);
    float tw = 0.52 + 0.72 * sat(twilight);

    float cx = alleyCenterX(pzLin);
    float relX = p.x - cx;
    float row = floor(pzLin * 3.0);
    float rowMod = wrapMod(row, 72.0);
    float rowOff = hash21(vec2(rowMod, 19.7)) * 0.85;
    // Slight per-stone irregular length warp and edge chipping break up any regular tile grid
    float warpU = (noise2Z(vec2(relX * 2.5, pzLin * 2.0), 48.0) - 0.5) * 0.22;
    float chipN = noise2Z(vec2(p.x * 18.0, pzLin * 16.0), 384.0);
    vec2 cUV = vec2(relX * 3.2 + rowOff + warpU, pzLin * 3.0 + (chipN - 0.5) * 0.08);
    vec2 cF = fract(cUV) - vec2(0.5);
    vec2 cId = vec2(floor(cUV.x), wrapMod(floor(cUV.y), 72.0));
    float ch = hash21(cId + vec2(11.3, 27.9));
    float ch2 = hash21(cId + vec2(43.1, 7.3));

    float edgeDist = max(abs(cF.x) + (chipN - 0.5) * 0.07, abs(cF.y) + (chipN - 0.5) * 0.07);
    float roundCorner = length(max(abs(cF) - vec2(0.28), vec2(0.0)));
    float joint = sat(smoothstep(0.36, 0.47, edgeDist) + smoothstep(0.08, 0.16, roundCorner));
    float stoneTex = fbm3Z(vec2(p.x * 5.0, pzLin * 4.0), 96.0);
    float grit = noise2Z(vec2(p.x * 16.0, pzLin * 12.0), 288.0);

    vec3 stoneCool = vec3(0.032, 0.036, 0.044);
    vec3 stoneWarm = vec3(0.118, 0.112, 0.116);
    vec3 cobCol = mix(stoneCool, stoneWarm, sat(0.18 + 0.52 * ch + 0.24 * (stoneTex - 0.5) + 0.12 * ch2)) * (0.78 + 0.38 * grit);
    cobCol = mix(cobCol, vec3(0.010, 0.013, 0.018), joint * 0.90);

    // Powdery cobalt limewash dust & contact AO hugging outer walls and terracotta flowerpots
    float lx = abs(relX);
    float wallX = alleyWallX(pzLin);
    cobCol = mix(cobCol, vec3(0.055, 0.135, 0.34) * sat(cobalt), smoothstep(1.30, 1.92, lx) * 0.54);
    float wallAO = 1.0 - smoothstep(wallX - 0.45, wallX, lx) * 0.46;

    // Ground contact shadow directly beneath every terracotta flowerpot
    float side = (relX >= 0.0) ? 1.0 : -1.0;
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float potZ = (bz - side * 0.35) + 1.08;
    float potDist = length(vec2(lx - (wallX - 0.28), potZ));
    float potAO = 1.0 - 0.65 * exp(-sq(potDist * 3.2));

    vec3 n = normalize(vec3(cF.x * 0.24 + (stoneTex - 0.5) * 0.14 + (chipN - 0.5) * 0.08, 1.0, cF.y * 0.24 + (ch - 0.5) * 0.14));
    vec3 skyAmb = vec3(0.12, 0.22, 0.43) * tw;
    vec3 lLit = evalStarLanternLights(p, n, zScroll, t) * 0.94;
    vec3 col = cobCol * wallAO * potAO * (skyAmb + lLit);

    float centerWear = 1.0 - smoothstep(0.25, 1.35, lx);
    float puddle = sat(wet * (0.36 + 0.64 * smoothstep(0.24, 0.72, stoneTex + centerWear * 0.22)) * (1.0 - joint * 0.74));
    if (puddle > 0.05) {
        vec3 bounce = reflect(ray, n);
        bounce.y = max(0.02, bounce.y);
        bounce = normalize(bounce);
        vec3 rCol = evalMedinaSky(bounce, t) * 0.55;
        float lSpec = 0.0;
        float k0 = floor(pzLin / BAY_Z);
        for (int k = 0; k <= 3; k++) {
            float idx = k0 + float(k);
            float lz = (idx + 0.5) * BAY_Z - zScroll;
            float dz = lz - p.z;
            if (dz <= 0.2 || dz > 22.0) { continue; }
            float sFade = smoothstep(0.2, 2.0, dz) * (1.0 - smoothstep(15.0, 21.5, dz));
            float idMod = wrapMod(idx, 4.0);
            float sideOff = (wrapMod(idMod, 2.0) < 0.5) ? -0.34 : 0.34;
            vec3 toL = normalize(vec3(alleyCenterX(lz + zScroll) + sideOff, 3.22, lz) - p);
            lSpec += pow(sat(dot(bounce, toL)), 34.0) * sFade / (1.0 + 0.025 * sq(dz));
        }
        rCol += vec3(3.2, 1.95, 0.65) * lSpec * (0.35 + 1.15 * sat(lanterns)) * 0.96;
        float fres = mix(0.14, 0.84, pow(1.0 - sat(dot(n, -ray)), 2.8)) * puddle;
        col = mix(col, rCol, fres);
    }
    return col;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(stroll) - 0.5) * 0.78 + 0.055 * sin(t);
    vec3 eye = vec3(alleyCenterX(zScroll) + swayX, 1.50 + (sat(altitude) - 0.5) * 0.52 + 0.022 * sin(2.0 * t), 0.0);
    vec3 lookAt = vec3(alleyCenterX(zScroll + 13.0) + swayX * 0.22, 1.92 + (sat(altitude) - 0.5) * 0.25, 13.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.86 + right * uv.x + up * uv.y);

    float floorT = 40.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        floorT = -eye.y / ray.y;
    }

    float maxT = min(floorT + 0.05, 38.0);
    float bestT = maxT;
    bool hitWall = false;
    vec3 hp = eye;
    float matId = 1.0;

    float tm = 0.22;
    for (int i = 0; i < 84; i++) {
        if (tm >= maxT) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 7.8 && ray.y > 0.0) { break; }
        vec2 resM = mapMedina(p, zScroll);
        float hitEps = 0.007 + 0.0018 * tm;
        if (resM.x < hitEps) {
            bestT = tm;
            hp = p;
            matId = resM.y;
            hitWall = true;
            break;
        }
        tm += max(0.022 + 0.004 * tm, resM.x * 0.68);
    }

    vec3 skyCol = evalMedinaSky(ray, t);
    vec3 col = skyCol;
    float depth = 40.0;
    if (hitWall) {
        depth = bestT;
        float e = 0.014;
        float d0 = mapMedina(hp, zScroll).x;
        vec3 n = normalize(vec3(
            mapMedina(hp + vec3(e, 0.0, 0.0), zScroll).x - d0,
            mapMedina(hp + vec3(0.0, e, 0.0), zScroll).x - d0,
            mapMedina(hp + vec3(0.0, 0.0, e), zScroll).x - d0
        ) + vec3(1e-6));
        col = shadeMedinaWall(hp, n, matId, ray, zScroll, t);
    } else if (floorT < 38.0) {
        depth = floorT;
        col = shadeCobbles(eye + ray * floorT, ray, zScroll, t);
    }

    float fT;
    vec3 fCol;
    if (tracePottedFerns(eye, ray, depth, zScroll, t, fT, fCol)) {
        depth = fT;
        col = fCol;
    }

    float lT;
    vec3 lCol;
    if (traceStarLanterns(eye, ray, depth, zScroll, t, lT, lCol)) {
        depth = lT;
        col = lCol;
    }

    // Dissolve distant alley architecture smoothly into the matching misty kasbah/sky tone
    if (depth < 37.5) {
        float fog = 1.0 - exp(-max(0.0, depth - 5.5) * 0.032);
        float farHorizon = smoothstep(23.0, 35.0, depth);
        vec3 fogCol = mix(vec3(0.042, 0.088, 0.205) * (0.52 + 0.72 * sat(twilight)), vec3(0.22, 0.14, 0.08) * sat(lanterns), 0.22);
        vec3 farCol = mix(fogCol, skyCol, smoothstep(28.0, 35.5, depth));
        col = mix(col, farCol, sat(max(fog * 0.76, farHorizon)));
    }

    // Warm atmospheric halation around visible star lanterns
    if (ray.z > 0.12) {
        float lBoost = 0.35 + 1.15 * sat(lanterns);
        float k0 = floor((eye.z + zScroll) / BAY_Z);
        for (int k = 0; k < 6; k++) {
            float idx = k0 + float(k);
            float lz = (idx + 0.5) * BAY_Z - zScroll;
            float dz = lz - eye.z;
            if (dz <= 0.6 || dz > 30.0) { continue; }
            float hFade = smoothstep(0.6, 2.2, dz) * (1.0 - smoothstep(22.0, 29.5, dz));
            float idMod = wrapMod(idx, 4.0);
            float sideOff = (wrapMod(idMod, 2.0) < 0.5) ? -0.34 : 0.34;
            vec3 toL = vec3(alleyCenterX(lz + zScroll) + sideOff, 3.22 + 0.18 * sin(idMod * 1.9), lz) - eye;
            float lDist = length(toL);
            if (lDist > depth + 0.45) { continue; }
            float angDist = length(ray - toL / max(0.01, lDist)) * lDist;
            float vis = smoothstep(lDist - 0.55, lDist + 0.15, depth);
            float halo = exp(-angDist * 4.2) * 0.24 + exp(-angDist * 1.3) * 0.06;
            col += vec3(2.4, 1.45, 0.45) * lBoost * halo * vis * hFade / (1.0 + 0.025 * lDist * lDist);
        }
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

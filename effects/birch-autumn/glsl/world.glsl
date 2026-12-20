#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float canopy;
uniform float sunbeams;
uniform float leaves;
uniform float mist;
uniform float warmth;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float BAY_Z = 3.0;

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

float sdSegment(vec3 p, vec3 a, vec3 b, float ra, float rb) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

// Winding mossy Nordic woodland trail centerline periodic over PERIOD_Z
float trailCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.82 * sin(a) - 0.30 * cos(2.0 * a + 0.5);
}

// Fast analytic bank base height without fbm3Z for trunk grounding inside raymarch loop
float forestBankBase(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cx = trailCenterX(pzLin);
    float dx = xz.x - cx;
    float leftBank = smoothstep(0.95, 4.8, -dx) * 0.85;
    float rightBank = smoothstep(1.15, 5.6, dx) * 0.52;
    return leftBank + rightBank;
}

// Gently sloping autumn forest floor with depressed leaf-strewn path and mossy hill flanks
float forestGroundY(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cx = trailCenterX(pzLin);
    float dx = xz.x - cx;
    float ax = abs(dx);
    float leftBank = smoothstep(0.95, 4.8, -dx) * 0.85;
    float rightBank = smoothstep(1.15, 5.6, dx) * 0.52;
    float mound = (fbm3Z(vec2(xz.x * 0.72, pzLin * 0.5), 12.0) - 0.45) * 0.28 * smoothstep(0.85, 2.4, ax);
    float ruts = -0.045 * exp(-sq((ax - 0.42) * 3.8));
    return leftBank + rightBank + mound + ruts;
}

// Sunlit golden autumn birch forest horizon glow with misty background birch stand silhouettes
vec3 evalBirchSky(vec3 rd, vec3 sunDir) {
    float sb = 0.55 + 0.65 * sat(sunbeams);
    float up = sat(rd.y);
    float az = atan(rd.x, max(rd.z, 0.001));
    float cosT = dot(rd, sunDir);
    float sunDot = sat(cosT);
    float g = 0.64;
    float hg = (1.0 - g * g) / (4.0 * PI * pow(max(0.08, 1.0 + g * g - 2.0 * g * cosT), 1.5));
    float mie = sat(hg * 0.25) * exp(-up * 3.8);

    vec3 zenBlue = vec3(0.22, 0.34, 0.48);
    vec3 midGold = vec3(0.86, 0.74, 0.48) * sb;
    vec3 horMist = vec3(0.72, 0.62, 0.38) * sb;
    vec3 sky = mix(horMist, midGold, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenBlue, smoothstep(0.22, 0.68, up));
    sky += vec3(1.10, 0.86, 0.48) * (pow(max(1e-4, sunDot), 7.0) * 0.48 + mie * 0.36) * sb;

    // Distant sunlit wooded autumn birch hillside with organic non-periodic hazy tree silhouettes
    float woodTop = 0.42 + 0.14 * fbm4(vec2(az * 6.4 + 1.1, 2.5));
    if (rd.y < woodTop) {
        float aa = 1.0 - smoothstep(woodTop - 0.016, woodTop, rd.y);
        float foil = fbm4(vec2(az * 22.0, rd.y * 26.0));
        float hillShade = fbm4(vec2(az * 7.5 + 3.2, rd.y * 10.0));
        // Irregular cell-hashed distant slender birch stems (two depth layers, no uniform stripe spacing)
        float trA = 0.0;
        {
            float sU = az * 18.0;
            float ci = floor(sU);
            float cf = fract(sU);
            float hPos = 0.22 + 0.56 * hash21(vec2(ci, 13.7));
            float hVis = step(0.42, hash21(vec2(ci, 29.1)));
            float hW = 0.045 + 0.045 * hash21(vec2(ci, 47.3));
            trA = (1.0 - smoothstep(hW * 0.4, hW, abs(cf - hPos))) * hVis;
        }
        float trB = 0.0;
        {
            float sU = az * 31.0 + 4.3;
            float ci = floor(sU);
            float cf = fract(sU);
            float hPos = 0.20 + 0.60 * hash21(vec2(ci, 61.9));
            float hVis = step(0.54, hash21(vec2(ci, 73.3)));
            float hW = 0.035 + 0.035 * hash21(vec2(ci, 89.7));
            trB = (1.0 - smoothstep(hW * 0.4, hW, abs(cf - hPos))) * hVis;
        }
        float farStem = sat(trA * 0.55 + trB * 0.35) * (1.0 - smoothstep(0.10, 0.30, rd.y));
        vec3 deepWood = vec3(0.085, 0.068, 0.024);
        vec3 amberCanopy = mix(deepWood, vec3(0.52, 0.31, 0.072) * sb, sat(foil * 0.65 + hillShade * 0.35));
        vec3 farBirch = mix(amberCanopy, vec3(0.62, 0.57, 0.48) * sb, farStem * 0.42);
        vec3 mistCol = mix(vec3(0.28, 0.22, 0.12), vec3(0.66, 0.50, 0.26) * sb, sat(pow(max(1e-4, sunDot), 1.3) * 0.72 + 0.28));
        farBirch = mix(farBirch, mistCol, sat(0.32 + 0.40 * (1.0 - smoothstep(-0.02, 0.22, rd.y))));
        sky = mix(sky, farBirch, aa * 0.92);
    }
    return sky;
}

// Forest floor and staggered rows of slender white silver-birch trunks with arching boughs
// matId: 1 = mossy autumn leaf trail floor, 2 = silver birch bark trunk & branches, 3 = mossy woodland boulder
vec2 mapBirchForest(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float cx = trailCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);
    float side = (dx >= 0.0) ? 1.0 : -1.0;

    float gY = (p.y < 1.85) ? forestGroundY(p.xz, zScroll) : (forestBankBase(p.xz, zScroll) + 0.16);
    vec2 best = vec2(p.y - gY, 1.0);

    if (ax > 0.35 && ax < 7.2 && p.y < 7.5) {
        float bIdx = floor(pzLin / BAY_Z);
        float bMod = wrapMod(bIdx, 8.0);
        float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;

        // Inner hero silver birch trunk flanking the winding trail
        float h1 = hash21(vec2(bMod * 11.7 + side * 5.3, 3.1));
        float h2 = hash21(vec2(bMod * 7.3 - side * 9.1, 17.9));
        float h3 = hash21(vec2(bMod * 19.1 + side * 3.7, 29.3));

        float tX1 = 1.68 + 0.95 * h1;
        float tZ1 = (h2 - 0.5) * 1.10;
        float baseY1 = forestBankBase(vec2(cx + side * tX1, p.z - bz + tZ1), zScroll);
        float leanX1 = (h3 - 0.5) * 0.42 - 0.08;
        float swayBend = 0.06 * sin(p.y * 0.85 + bMod * 1.9);
        float rad1 = (0.115 + 0.062 * h3) * mix(1.22, 0.62, sat((p.y - baseY1) / 6.5));
        float flare1 = 0.055 * exp(-max(0.0, p.y - baseY1) * 2.8);
        vec2 q1 = vec2(ax - (tX1 + leanX1 * sat((p.y - baseY1) / 5.5) + swayBend), bz - tZ1);
        float dT1 = length(q1) - (rad1 + flare1);
        dT1 = max(dT1, baseY1 - 0.35 - p.y);
        if (dT1 < best.x) { best = vec2(dT1, 2.0); }

        // Irregular gracefully sweeping Betula pendula boughs (varied heights, reach, angles & natural wobble — no symmetric tunnel ribs)
        float hBr = hash21(vec2(bMod * 23.7 + side * 11.3, 41.9));
        if (p.y > baseY1 + 2.35 && hBr > 0.28) {
            float brY = baseY1 + 2.75 + 1.65 * h2;
            float rootX = tX1 + leanX1 * sat((brY - baseY1) / 5.5) + 0.06 * sin(brY * 0.85 + bMod * 1.9);
            float reachDir = (hBr > 0.82) ? -1.0 : 1.0;
            float spanX = 0.85 + 0.95 * h1;
            float s = sat((rootX - ax) * reachDir / max(0.3, spanX));
            float lift = 0.55 + 0.88 * h3;
            float droop = 0.45 + 0.75 * fract(h1 * 3.7 + h2 * 2.3);
            float wobble = 0.055 * s * sin(s * 9.5 + bMod * 3.1 + side * 1.7);
            float archY = brY + lift * (1.65 * s - droop * s * s) + wobble;
            float archZ = clamp(tZ1 + (h3 - 0.5) * 1.25 * s + 0.14 * s * sin(s * PI + h1 * 4.0), -1.38, 1.38);
            float bRad = mix(0.036, 0.018, s);
            float dBr = length(vec2(p.y - archY, bz - archZ)) - bRad;
            float xLo = min(rootX, rootX - reachDir * spanX);
            float xHi = max(rootX, rootX - reachDir * spanX);
            dBr = max(dBr, max(ax - xHi, xLo - ax));
            dBr *= 0.72;
            if (dBr < best.x) { best = vec2(dBr, 4.0); }
        }

        // Secondary deeper midground birch trunk giving dense Nordic grove parallax
        float tX2 = 3.55 + 1.75 * h2;
        float tZ2 = (h3 - 0.5) * 1.18;
        float rad2 = (0.095 + 0.052 * h1) * mix(1.18, 0.65, sat(p.y / 6.5));
        float dT2 = length(vec2(ax - (tX2 + (h1 - 0.5) * 0.35), bz - tZ2)) - rad2;
        if (dT2 < best.x) { best = vec2(dT2, 2.0); }

        // Faceted angular mossy granite woodland boulder nestled beside birch roots
        if (h1 > 0.56 && p.y < baseY1 + 0.68) {
            vec3 bq = vec3(ax - (tX1 + 0.62), (p.y - (baseY1 + 0.12)) * 1.55, bz - (tZ1 + 0.44));
            float bRad = 0.28 + 0.14 * h2;
            float cutA = abs(bq.x * 0.76 + bq.y * 0.60) - bRad * 0.78;
            float cutB = abs(bq.z * 0.74 - bq.x * 0.44 + bq.y * 0.48) - bRad * 0.80;
            float cragB = (noise2Z(vec2(p.x * 5.2, pzLin * 5.0), 120.0) - 0.5) * 0.11;
            float dBld = (max(length(bq) - bRad, max(cutA, cutB)) + cragB) * 0.78;
            if (dBld < best.x) { best = vec2(dBld, 3.0); }
        }
    }

    return best;
}

// Shade fallen golden-copper leaf trail, papery white dark-lenticel silver birch bark, and mossy stones
vec3 shadeBirchForest(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float cx = trailCenterX(pzLin);
    float ax = abs(p.x - cx);
    float sb = 0.55 + 0.65 * sat(sunbeams);
    float lAmt = sat(leaves);

    // Sun-dappled woodland floor shafts filtered through the upper golden birch canopy
    float dap = fbm3Z(vec2((p.x - p.y * 0.65) * 1.5, (pzLin - p.y * 0.35) * 1.25), 30.0);
    float sunPatch = smoothstep(0.36, 0.70, dap);

    vec3 n = nIn;
    vec3 albedo = vec3(0.2);

    if (matId < 1.5) {
        // Isotropic multi-scale fallen birch leaf litter, organic curved loam path & twig/moss breakup (no painted stripes)
        float grit = fbm3Z(vec2(p.x * 2.2 + 0.6 * sin(pzLin * (TAU / 12.0)), pzLin * 2.0), 48.0);
        float patchDrift = fbm3Z(vec2(p.x * 1.15 - grit * 1.4, pzLin * 1.0 + grit * 1.2), 24.0);
        float fineA = noise2Z(vec2(p.x * 14.0 + patchDrift * 4.5, pzLin * 14.0 - grit * 4.2), 336.0);
        float fineB = noise2Z(vec2(p.x * 34.0 - fineA * 3.2, pzLin * 34.0 + grit * 3.5), 816.0);
        float leafDot = noise2Z(vec2(p.x * 58.0 + fineB * 2.8, pzLin * 58.0 - fineA * 2.6), 1392.0);
        float leafTex = sat(fineA * 0.42 + fineB * 0.36 + leafDot * 0.22);

        float axWarp = abs(p.x - cx + (grit - 0.5) * 0.95 + (patchDrift - 0.5) * 0.55);
        float onTrail = 1.0 - smoothstep(0.55, 1.58, axWarp);
        float fernClump = (1.0 - onTrail * 0.75) * smoothstep(0.36, 0.76, patchDrift * 0.58 + fineA * 0.42);
        vec3 darkEarth = mix(vec3(0.028, 0.018, 0.010), vec3(0.068, 0.044, 0.024), fineB);
        vec3 mossGreen = mix(vec3(0.018, 0.056, 0.010), vec3(0.095, 0.155, 0.022), sat(grit * 0.55 + fineA * 0.45));
        vec3 russetFern = mix(vec3(0.18, 0.078, 0.016), vec3(0.38, 0.17, 0.028), fineB);
        vec3 copperLeaf = mix(vec3(0.28, 0.11, 0.016), vec3(0.76, 0.46, 0.068), sat(fineB * 0.55 + leafDot * 0.45));

        albedo = mix(mossGreen, darkEarth, sat(onTrail * (0.42 + 0.58 * grit) + smoothstep(0.62, 0.88, patchDrift) * 0.28));
        albedo = mix(albedo, russetFern, fernClump * 0.62);
        float leafScatter = smoothstep(0.54 - 0.26 * lAmt, 0.80 - 0.20 * lAmt, leafTex + (patchDrift - 0.45) * 0.28 - onTrail * 0.10) * (0.36 + 0.64 * lAmt);
        albedo = mix(albedo, copperLeaf, sat(leafScatter * 0.88));
        float darkTwig = smoothstep(0.78, 0.94, 1.0 - abs(fineB * 2.0 - 1.0)) * smoothstep(0.45, 0.80, grit);
        albedo *= mix(1.0, 0.42, darkTwig * 0.55);
        n = normalize(nIn + vec3((fineB - 0.5) * 0.42 + (leafDot - 0.5) * 0.22, 0.0, (fineA - 0.5) * 0.38 + (leafDot - 0.5) * 0.22));
    } else if (matId < 2.5) {
        // High-contrast papery Nordic silver birch bark: crisp chalk-white outer skin, peeling amber strips & sharp charcoal lenticels
        float ringY = p.y * 14.0 + sin(p.x * 5.2 + pzLin * (TAU / 6.0)) * 0.85;
        float horizBand = noise2Z(vec2(ringY, p.x * 2.4 + pzLin * 1.0), 24.0);
        float fineBark = noise2Z(vec2(p.x * 11.0, p.y * 34.0 + pzLin * 4.0), 96.0);
        float lentThin = smoothstep(0.58, 0.78, 0.5 + 0.5 * sin(ringY * 3.1 + horizBand * 4.2)) * smoothstep(0.40, 0.76, fineBark);
        float lenticel = sat(smoothstep(0.60, 0.76, horizBand * 0.68 + fineBark * 0.32) + lentThin * 0.85);
        float peelPatch = smoothstep(0.64, 0.82, noise2Z(vec2(p.y * 5.2, p.x * 3.8 + pzLin * 2.0), 48.0));
        float knots = smoothstep(0.70, 0.86, noise2Z(vec2(p.x * 4.4 + p.y * 2.4, pzLin * 3.0), 72.0));
        float gY = forestGroundY(p.xz, zScroll);
        float darkBase = 1.0 - smoothstep(0.16, 0.98, p.y - gY);
        float baseMoss = (1.0 - smoothstep(0.05, 0.52, p.y - gY)) * smoothstep(0.35, 0.75, fineBark);

        vec3 whiteBark = mix(vec3(0.72, 0.70, 0.65), vec3(0.96, 0.94, 0.88), sat(fineBark * 0.68 + 0.28));
        vec3 peelAmber = vec3(0.44, 0.24, 0.10);
        vec3 charcoalBark = vec3(0.014, 0.013, 0.012);
        vec3 fissuredBase = mix(vec3(0.014, 0.013, 0.012), vec3(0.11, 0.095, 0.078), fineBark);
        albedo = mix(whiteBark, peelAmber, peelPatch * 0.58);
        albedo = mix(albedo, charcoalBark, sat(lenticel * 0.94 + knots * 0.86));
        albedo = mix(albedo, fissuredBase, darkBase * 0.94);
        albedo = mix(albedo, vec3(0.045, 0.11, 0.020), baseMoss * 0.58);
        n = normalize(nIn + vec3((fineBark - 0.5) * 0.34 + (lenticel - 0.5) * 0.26, (horizBand - 0.5) * 0.32 - lentThin * 0.24, (fineBark - 0.5) * 0.34));
    } else if (matId < 3.5) {
        float st = fbm3Z(vec2(p.x * 4.0, pzLin * 4.0), 96.0);
        vec3 granite = mix(vec3(0.14, 0.14, 0.13), vec3(0.28, 0.27, 0.24), st);
        albedo = mix(granite, vec3(0.075, 0.16, 0.028), smoothstep(0.35, 0.78, nIn.y) * 0.78);
    } else {
        // Dark mahogany-brown slender birch upper boughs and twigs
        float twigTex = noise2Z(vec2(p.y * 20.0, pzLin * 6.0), 144.0);
        albedo = mix(vec3(0.032, 0.020, 0.014), vec3(0.12, 0.078, 0.048), twigTex);
    }

    float ndl = sat(dot(n, sunDir));
    vec3 amb = mix(vec3(0.10, 0.095, 0.075), vec3(0.28, 0.24, 0.15), sat(n.y * 0.5 + 0.5));
    vec3 sunLit = vec3(1.58, 1.18, 0.62) * ndl * (0.28 + 0.72 * sunPatch) * sb;
    return albedo * (amb + sunLit);
}

// Depth-tested glowing golden autumn birch leaf canopy overhead and drifting leaves + sunbeams
vec3 compositeBirchCanopy(vec3 eye, vec3 ray, vec3 bgCol, float depth, float zScroll, float t, vec3 sunDir) {
    float cAmt = sat(canopy);
    float sb = 0.55 + 0.65 * sat(sunbeams);
    float lAmt = sat(leaves);
    if (ray.z <= 0.10) { return bgCol; }

    vec3 accCol = vec3(0.0);
    float trans = 1.0;

    if (cAmt > 0.02) {
        float cStep = 2.4;
        float uCan = (eye.z + zScroll) / cStep;
        float k0 = floor(uCan);
        float kFrac = fract(uCan);
        for (int k = 1; k <= 10; k++) {
            if (trans < 0.05) { break; }
            float idx = k0 + float(k);
            float cMod = wrapMod(idx, 10.0);
            float cz = idx * cStep - zScroll;
            float ct = (cz - eye.z) / ray.z;
            if (ct <= 1.6 || ct >= depth || ct > 26.0) { continue; }
            vec3 cp = eye + ray * ct;
            if (cp.y < 2.2 || cp.y > 7.8) { continue; }

            float stationFade = (k == 1) ? (1.0 - kFrac) : ((k == 10) ? kFrac : 1.0);
            float cx = trailCenterX(cz + zScroll);
            float dx = cp.x - cx;
            float ax = abs(dx);
            float sway = 0.08 * sin(t + cMod * 1.4 + dx * 0.8);
            float archLow = 3.25 - 0.65 * smoothstep(0.6, 3.8, ax);
            float hMask = smoothstep(archLow - 0.4, archLow + 1.1, cp.y);
            if (hMask <= 0.01) { continue; }

            float lfA = fbm4(vec2((dx + sway) * 1.45 + cMod * 2.7, cp.y * 1.55));
            float lfB = noise2(vec2((dx + sway) * 6.8 - cMod * 3.1, cp.y * 7.6));
            float lfC = noise2(vec2(dx * 16.0 + cMod * 5.3, cp.y * 17.0));
            float cluster = sat(lfA * 0.48 + lfB * 0.32 + lfC * 0.20);
            float thresh = 0.65 - 0.25 * cAmt - 0.08 * smoothstep(1.2, 4.2, ax);
            float alpha = smoothstep(thresh, thresh + 0.18, cluster) * hMask * stationFade;
            if (alpha > 0.02) {
                float rangeFade = smoothstep(1.8, 4.2, ct) * (1.0 - smoothstep(18.0, 25.5, ct));
                float aEff = sat(alpha * rangeFade * 0.88);
                vec3 amberDark = vec3(0.048, 0.024, 0.006);
                vec3 birchGold = vec3(0.46, 0.25, 0.036) * sb;
                vec3 sunlitYellow = vec3(0.92, 0.60, 0.11) * sb;
                float backLit = pow(max(1e-4, sat(dot(ray, sunDir))), 1.8) * (0.38 + 0.62 * lfC);
                vec3 lfCol = mix(amberDark, birchGold, sat(smoothstep(0.22, 0.78, lfB * 0.58 + lfC * 0.42)));
                lfCol = mix(lfCol, sunlitYellow, sat(backLit * 0.58 + smoothstep(0.70, 0.94, lfC) * 0.44));
                float fog = 1.0 - exp(-max(0.0, ct - 7.5) * (0.026 + 0.028 * sat(mist)));
                vec3 fogCol = mix(vec3(0.30, 0.22, 0.12), vec3(0.76, 0.58, 0.30) * sb, pow(max(1e-4, sat(dot(ray, sunDir))), 1.4));
                lfCol = mix(lfCol, fogCol, sat(fog * 0.62));
                accCol += lfCol * aEff * trans;
                trans *= (1.0 - aEff);
            }
        }
    }

    vec3 outCol = accCol + bgCol * trans;

    // Station-feathered diagonal warm golden morning sunbeams filtering down from upper-right across the birch trail
    float sbAmt = sat(sunbeams);
    if (sbAmt > 0.02) {
        vec3 beamAcc = vec3(0.0);
        float bStep = 4.0;
        float uB = (eye.z + zScroll) / bStep;
        float k0 = floor(uB);
        float kFrac = fract(uB);
        for (int k = 1; k <= 6; k++) {
            float idx = k0 + float(k);
            float bMod = wrapMod(idx, 6.0);
            float sz = idx * bStep - zScroll;
            float st = (sz - eye.z) / ray.z;
            if (st <= 2.0 || st >= depth || st > 24.0) { continue; }
            vec3 sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 5.5) { continue; }
            float stationFade = (k == 1) ? (1.0 - kFrac) : ((k == 6) ? kFrac : 1.0);
            float cx = trailCenterX(sz + zScroll);
            float beamX = cx + 1.85 - (4.5 - sp.y) * 0.72 + 0.35 * sin(bMod * 2.1);
            float dxB = sp.x - beamX;
            float env = exp(-sq(dxB * 0.78)) * smoothstep(0.0, 0.85, sp.y) * (1.0 - smoothstep(3.5, 5.4, sp.y));
            float rayA = smoothstep(0.18, 0.88, 0.5 + 0.5 * sin(dxB * 5.0 + 0.22 * sin(t + bMod * 1.6)));
            float rayB = smoothstep(0.28, 0.92, 0.5 + 0.5 * sin(dxB * 10.6 - 0.18 * cos(t - bMod * 1.1) + 1.1));
            float stripe = 0.26 + 0.54 * rayA + 0.40 * rayB;
            float rangeFade = smoothstep(2.2, 5.4, st) * (1.0 - smoothstep(16.0, 23.5, st)) * stationFade;
            beamAcc += vec3(1.08, 0.82, 0.40) * env * stripe * rangeFade * 0.165;
        }
        outCol += beamAcc * sbAmt;
    }

    // Gently falling drifting golden autumn birch leaves tumbling through the sunlit air
    if (lAmt > 0.02) {
        float pStep = 3.0;
        float k0 = floor((eye.z + zScroll) / pStep);
        for (int k = 0; k < 5; k++) {
            float idx = k0 + float(k);
            float pMod = wrapMod(idx, 8.0);
            float pz = (idx + 0.42) * pStep - zScroll;
            float pt = (pz - eye.z) / ray.z;
            if (pt <= 1.2 || pt >= depth || pt > 15.0) { continue; }
            vec3 pp = eye + ray * pt;
            if (pp.y < 0.2 || pp.y > 4.2) { continue; }
            float cx = trailCenterX(pz + zScroll);
            float fallT = fract(time + pMod * 0.125);
            float leafLife = sin(fallT * PI);
            vec2 loc = vec2(pp.x - cx + 0.34 * sin(t + pMod * 1.7), pp.y + 0.70 * fallT) * 2.0;
            vec2 cell = floor(loc);
            vec2 cf = fract(loc) - 0.5;
            float ph = hash21(cell + vec2(pMod * 11.0, 19.0));
            if (ph > 0.91 - 0.08 * lAmt) {
                vec2 jc = (vec2(hash21(cell + 4.3), hash21(cell + 8.9)) - 0.5) * 0.52;
                vec2 q = cf - jc;
                float a = t + ph * TAU;
                float ca = cos(a);
                float sa = sin(a);
                vec2 qr = vec2(q.x * ca - q.y * sa, q.x * sa + q.y * ca);
                float spot = exp(-sq(qr.x * 14.0) - sq(qr.y * 28.0));
                if (spot > 0.08) {
                    float rangeFade = smoothstep(1.3, 2.8, pt) * (1.0 - smoothstep(10.5, 14.5, pt));
                    vec3 lCol = mix(vec3(0.76, 0.42, 0.08), vec3(1.04, 0.80, 0.22), sat(ph * 1.4));
                    outCol = mix(outCol, lCol, sat(spot * rangeFade * leafLife * 0.90 * lAmt));
                }
            }
        }
    }
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 0.92 + 0.075 * sin(t);
    float cx0 = trailCenterX(zScroll);
    float eyeX = cx0 + swayX;
    float eyeY = forestGroundY(vec2(eyeX, 0.0), zScroll) + 1.42 + (sat(altitude) - 0.5) * 0.65 + 0.025 * cos(2.0 * t);
    vec3 eye = vec3(eyeX, eyeY, 0.0);
    vec3 lookAt = vec3(trailCenterX(zScroll + 12.0) + swayX * 0.22, eyeY + 0.14 + (sat(altitude) - 0.5) * 0.24, 13.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(0.68, 0.34, 0.65));

    float maxDist = 36.0;
    vec3 skyCol = evalBirchSky(ray, sunDir);
    vec3 col = skyCol;
    float bestT = maxDist;
    bool hit = false;
    vec3 hp = eye;
    float matId = 1.0;

    float tm = 0.25;
    for (int i = 0; i < 58; i++) {
        if (tm >= maxDist) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 7.8 && ray.y > 0.0) { break; }
        vec2 resB = mapBirchForest(p, zScroll);
        if (resB.x < 0.008 + 0.0014 * tm) {
            bestT = tm;
            hp = p;
            matId = resB.y;
            hit = true;
            break;
        }
        tm += max(0.018, resB.x * 0.74);
    }

    if (!hit && ray.y < -0.002) {
        float estT = clamp((forestGroundY(eye.xz, zScroll) - eye.y) / ray.y, 1.0, maxDist - 0.5);
        for (int g = 0; g < 3; g++) {
            vec3 gp = eye + ray * estT;
            float gh = forestGroundY(gp.xz, zScroll);
            estT = clamp(estT + (gh - gp.y) / min(-0.02, ray.y), 0.5, maxDist - 0.5);
        }
        bestT = estT;
        hp = eye + ray * estT;
        matId = 1.0;
        hit = true;
    }

    if (hit) {
        float e = 0.016;
        float d0 = mapBirchForest(hp, zScroll).x;
        vec3 n = normalize(vec3(
            mapBirchForest(hp + vec3(e, 0.0, 0.0), zScroll).x - d0,
            mapBirchForest(hp + vec3(0.0, e, 0.0), zScroll).x - d0,
            mapBirchForest(hp + vec3(0.0, 0.0, e), zScroll).x - d0
        ) + vec3(1e-6));
        col = shadeBirchForest(hp, n, matId, ray, zScroll, sunDir);
        float sb = 0.55 + 0.65 * sat(sunbeams);
        float fog = 1.0 - exp(-max(0.0, bestT - 8.5) * (0.020 + 0.026 * sat(mist)));
        float farFade = smoothstep(24.5, maxDist - 1.5, bestT);
        vec3 fogCol = mix(vec3(0.22, 0.17, 0.095), vec3(0.54, 0.42, 0.23) * sb, sat(pow(max(1e-4, sat(dot(ray, sunDir))), 1.4) * 0.70 + 0.20));
        col = mix(col, mix(fogCol, skyCol * 0.84, farFade), sat(max(fog * 0.58, farFade * 0.88)));
    }

    col = compositeBirchCanopy(eye, ray, col, bestT, zScroll, t, sunDir);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

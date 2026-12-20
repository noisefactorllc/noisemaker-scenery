#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float lavender;
uniform float sunlight;
uniform float breeze;
uniform float haze;
uniform float warmth;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float ROW_W = 0.82;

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

float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// Gentle S-curving contour following the Valensole plateau lavender rows
float rowCurveX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 1.35 * sin(a) + 0.48 * cos(2.0 * a + 0.5);
}

// Undulating Provencal hill elevation under the lavender rows
float hillBaseY(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float swellX = 0.65 * sin(xz.x * 0.14 + 0.45) + 0.42 * cos(xz.x * 0.24 - a);
    float swellZ = 0.55 * sin(a - 0.3) + 0.24 * cos(2.0 * a + 0.6);
    float plateau = 0.38 * smoothstep(-2.0, 6.0, xz.x);
    return swellX + swellZ + plateau;
}

// Combined hill + mounded parallel lavender hedge rows (x = height, y = bush mask)
vec2 lavenderGround(vec2 xz, float zScroll, float t) {
    float pzLin = xz.y + zScroll;
    float baseH = hillBaseY(xz, zScroll);
    float uRow = (xz.x - rowCurveX(pzLin)) / ROW_W;
    float rF = fract(uRow) - 0.5;
    float sway = 0.028 * sat(breeze) * sin(t + pzLin * (TAU / 4.0) + floor(uRow) * 1.3);
    float dRow = abs(rF - sway);
    // Clear small level farmstead clearing only for the single near-ridge farmstead (no distant duplicate patch)
    float pzFarm = wrapMod(pzLin - 14.0, PERIOD_Z) - 0.5 * PERIOD_Z;
    float dFarm = length(vec2((xz.x - 6.6) * 0.55, pzFarm * 0.48));
    float farmClear = mix(smoothstep(1.05, 1.85, dFarm), 1.0, smoothstep(24.5, 30.5, xz.y));

    float bushEnv = sqrt(max(0.0, 1.0 - sq(sat(dRow / 0.385)))) * farmClear;
    float farSmooth = smoothstep(14.0, 28.0, max(0.0, xz.y));
    float geomEnv = mix(bushEnv, 0.58 * farmClear, farSmooth);
    float fluff = noise2Z(vec2(xz.x * 11.0, pzLin * 10.0), 240.0);
    float hedgeH = (0.30 + 0.10 * sat(lavender)) * geomEnv * (0.84 + 0.28 * mix(fluff, 0.5, farSmooth));
    return vec2(baseH + hedgeH, bushEnv);
}

float sdSegment(vec3 p, vec3 a, vec3 b, float ra, float rb) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

// Stone Provencal mas farmhouse, terracotta roof, wind-chipped cypresses & gnarled olive/oak tree on ridge crest
// matId: 1 = stone farmhouse wall, 2 = terracotta roof tiles, 3 = chipped cypress & olive foliage, 4 = gnarled bark trunk
vec2 mapFarmstead(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float pzFarm = wrapMod(pzLin - 14.0, PERIOD_Z) - 0.5 * PERIOD_Z;
    float fx = p.x - 6.6;
    if (abs(fx) > 4.4 || abs(pzFarm) > 4.4) {
        return vec2(max(abs(fx) - 4.0, abs(pzFarm) - 4.0) + 0.4, 1.0);
    }

    float baseY = hillBaseY(vec2(6.6, pzLin - pzFarm), 0.0);
    vec3 q = vec3(fx, p.y - baseY, pzFarm);

    // Seated two-story stone Provencal mas body + side wing + chimney stack
    float dMain = sdBox(q - vec3(0.0, 0.66, 0.0), vec3(1.15, 1.24, 0.72));
    float dWing = sdBox(q - vec3(-1.32, 0.30, 0.12), vec3(0.58, 0.84, 0.56));
    float dChim = sdBox(q - vec3(0.62, 2.28, -0.10), vec3(0.13, 0.42, 0.13));
    float dWall = min(min(dMain, dWing), dChim);

    // Low-pitched Mediterranean terracotta gable roofs + ridge tiles
    float roofY1 = 1.92 + 0.34 * max(0.0, 1.0 - abs(q.z) / 0.86);
    float dRoof1 = max(sdBox(q - vec3(0.0, 2.02, 0.0), vec3(1.28, 0.36, 0.90)), q.y - roofY1);
    float dRidge1 = sdBox(q - vec3(0.0, 2.27, 0.0), vec3(1.28, 0.045, 0.065));
    float roofY2 = 1.14 + 0.22 * max(0.0, 1.0 - abs(q.z - 0.12) / 0.68);
    float dRoof2 = max(sdBox(q - vec3(-1.32, 1.22, 0.12), vec3(0.70, 0.24, 0.70)), q.y - roofY2);
    float dRoof = min(min(dRoof1, dRidge1), dRoof2);

    // Inward-only branch-oriented 3D foliage carving (chipped botanical silhouettes without detached floating leaf islands)
    float erCoarse = (noise2(vec2(q.x * 3.8 + q.z * 2.7, q.y * 4.4 - q.x * 1.6)) - 0.5) * 0.26
                   + (noise2(vec2(q.z * 4.2 - q.y * 2.2, q.x * 3.6 + q.y * 2.5)) - 0.5) * 0.18;
    float erFine = (1.0 - abs(noise2(vec2(q.x * 11.5 - q.z * 8.5, q.y * 12.0 + q.x * 5.0)) * 2.0 - 1.0) - 0.5) * 0.14;
    float foliageChip = max(0.0, erCoarse + erFine + 0.09);

    // Sentinel dark Italian cypress spires with vertical feathery branch-tuft flutes
    float hC1 = sat(q.y / 3.45);
    vec2 c1v = vec2(q.x + 2.08 + 0.05 * sin(q.y * 1.4), q.z + 0.35);
    float c1Ang = atan(c1v.y, c1v.x);
    float c1Flute = 0.042 * sin(c1Ang * 7.0 + q.y * 4.2) + erFine * 0.42;
    float dCyp1 = max(length(c1v) - (0.29 * sin(hC1 * PI) * (1.0 - 0.34 * hC1) + 0.045 + c1Flute), max(-0.2 - q.y, q.y - 3.45)) * 0.80;

    float hC2 = sat(q.y / 3.72);
    vec2 c2v = vec2(q.x - 1.55 - 0.04 * cos(q.y * 1.3), q.z - 0.28);
    float c2Ang = atan(c2v.y, c2v.x);
    float c2Flute = 0.040 * sin(c2Ang * 6.0 - q.y * 4.6) + erFine * 0.40;
    float dCyp2 = max(length(c2v) - (0.27 * sin(hC2 * PI) * (1.0 - 0.34 * hC2) + 0.042 + c2Flute), max(-0.2 - q.y, q.y - 3.72)) * 0.80;

    // Gnarled forked Provencal olive/oak trunk and three spreading woody boughs (matId 4)
    vec3 trBase = vec3(2.68, -0.20, 0.14);
    vec3 trFork = vec3(2.58, 0.94, 0.10);
    float dBark = min(
        sdSegment(q, trBase, trFork, 0.16, 0.115),
        min(
            sdSegment(q, trFork, vec3(2.08, 1.56, 0.24), 0.095, 0.048),
            min(
                sdSegment(q, trFork, vec3(3.14, 1.66, -0.02), 0.090, 0.045),
                sdSegment(q, trFork, vec3(2.56, 1.88, 0.08), 0.082, 0.040)
            )
        )
    );

    // Asymmetric branch-clustered eroded olive/oak crown puffs + small low courtyard shrub
    float dOakA = length(vec3((q.x - 2.08) * 1.05, (q.y - 1.72) * 1.32, (q.z - 0.24) * 1.05)) - 0.62 + foliageChip;
    float dOakB = length(vec3((q.x - 3.12) * 0.96, (q.y - 1.86) * 1.24, (q.z + 0.04) * 0.98)) - 0.68 + foliageChip * 1.08;
    float dOakC = length(vec3((q.x - 2.56) * 0.92, (q.y - 2.18) * 1.28, (q.z - 0.08) * 0.95)) - 0.64 + foliageChip * 0.95;
    float dOakD = length(vec3((q.x - 2.78) * 1.12, (q.y - 1.52) * 1.42, (q.z - 0.34) * 1.12)) - 0.46 + foliageChip * 0.85;
    float dShrub = length(vec3((q.x + 2.15) * 1.15, (q.y - 0.34) * 1.48, (q.z - 0.16) * 1.15)) - 0.38 + foliageChip * 0.65;
    float dOakCrown = min(min(min(dOakA, dOakB), min(dOakC, dOakD)), dShrub) * 0.68;
    float dFoliage = min(min(dCyp1, dCyp2), dOakCrown);

    vec2 best = vec2(dWall, 1.0);
    if (dRoof < best.x) { best = vec2(dRoof, 2.0); }
    if (dFoliage < best.x) { best = vec2(dFoliage, 3.0); }
    if (dBark < best.x) { best = vec2(dBark, 4.0); }
    return best;
}

// Golden-hour Provence Valensole sky with volumetric directional-lit sunset clouds, Mie glow, and hazy Luberon ridges
vec3 evalProvenceSky(vec3 rd, vec3 sunDir) {
    float sunAmt = 0.55 + 0.65 * sat(sunlight);
    float hzAmt = sat(haze);
    float up = sat(rd.y);
    float az = atan(rd.x, max(rd.z, 0.001));
    float cosTheta = dot(rd, sunDir);
    float sunDot = sat(cosTheta);

    // Henyey-Greenstein forward scattering anisotropy (g = 0.68) for golden sunset aureole
    float g = 0.68;
    float hg = (1.0 - g * g) / (4.0 * PI * pow(max(1e-4, 1.0 + g * g - 2.0 * g * cosTheta), 1.5));
    float mieGlow = sat(hg * 0.24) * exp(-up * 4.5);

    vec3 zenCol = vec3(0.14, 0.22, 0.44);
    vec3 midCol = mix(vec3(0.36, 0.33, 0.48), vec3(0.72, 0.49, 0.38) * sunAmt, sat(pow(max(1e-4, sunDot), 1.35) * 0.72 + 0.14));
    vec3 horCol = mix(vec3(0.50, 0.43, 0.48), vec3(0.84, 0.57, 0.35) * sunAmt, sat(pow(max(1e-4, sunDot), 1.15) * 0.84 + 0.18));
    vec3 sky = mix(horCol, midCol, smoothstep(0.0, 0.22, up));
    sky = mix(sky, zenCol, smoothstep(0.16, 0.58, up));
    sky += vec3(0.92, 0.62, 0.34) * (mieGlow * 0.55 + pow(max(1e-4, sunDot), 8.0) * 0.22) * sunAmt;

    // Two-layer volumetric sunset clouds: sun-marched directional self-shadowing + warm apricot silver-lining rims
    if (rd.y > 0.012) {
        vec2 cUV = rd.xz / (rd.y + 0.16);
        vec2 sunStep = sunDir.xz * 0.16;
        // High wispy sunset cloud veil
        float cir = fbm4(cUV * vec2(0.32, 0.95) + vec2(3.1, -1.2));
        float cirMask = smoothstep(0.46, 0.80, cir) * smoothstep(0.06, 0.26, up) * (1.0 - smoothstep(0.48, 0.85, up));
        vec3 cirCol = mix(vec3(0.42, 0.36, 0.48), vec3(0.92, 0.68, 0.48) * sunAmt, sat(0.25 + 0.75 * sunDot));
        sky = mix(sky, cirCol, cirMask * 0.38);

        // Main low-mid billowing Provencal evening cumulus with directional optical-depth shadow probe
        float cBase1 = fbm4(cUV * vec2(0.46, 0.74) + vec2(1.1, 0.7));
        float cDet1 = fbm4(cUV * vec2(1.32, 1.64) + vec2(cBase1 * 1.15, -0.55));
        float dens = smoothstep(0.40, 0.78, cBase1 * 0.58 + cDet1 * 0.42);
        float cBaseSun = fbm4((cUV + sunStep) * vec2(0.46, 0.74) + vec2(1.1, 0.7));
        float cDetSun = fbm4((cUV + sunStep) * vec2(1.32, 1.64) + vec2(cBaseSun * 1.15, -0.55));
        float sunOccl = smoothstep(0.38, 0.80, cBaseSun * 0.58 + cDetSun * 0.42);
        float directLit = exp(-sunOccl * 2.15);
        float rimGlow = (1.0 - smoothstep(0.18, 0.72, dens)) * (0.35 + 0.65 * pow(max(1e-4, sunDot), 1.8));
        float cloudFade = smoothstep(0.015, 0.10, up) * (1.0 - smoothstep(0.38, 0.74, up));
        float alpha = sat(dens * cloudFade * 0.88);

        vec3 clShadow = vec3(0.22, 0.20, 0.34);
        vec3 clMid = vec3(0.58, 0.38, 0.40) * sunAmt;
        vec3 clSunRim = vec3(0.96, 0.66, 0.42) * sunAmt;
        vec3 clCol = mix(clShadow, clMid, sat(0.24 + 0.76 * directLit));
        clCol = mix(clCol, clSunRim, sat(directLit * (0.42 + 0.58 * sunDot) + rimGlow * 0.65));
        clCol += vec3(0.88, 0.58, 0.32) * mieGlow * (0.35 + 0.65 * (1.0 - dens)) * sunAmt * 0.55;
        sky = mix(sky, clCol, alpha);
    }

    // Layered hazy Luberon mountain ridges receding in blue-lavender aerial extinction
    float farRidge = 0.056 + 0.022 * sin(az * 3.1 + 0.8) + 0.014 * cos(az * 6.4 - 0.9) + 0.014 * fbm4(vec2(az * 11.0, 2.1));
    if (rd.y < farRidge) {
        float aa1 = 1.0 - smoothstep(farRidge - 0.0024, farRidge, rd.y);
        vec3 ridgeFar = mix(vec3(0.28, 0.31, 0.46), vec3(0.74, 0.54, 0.44) * sunAmt, sat(pow(max(1e-4, sunDot), 1.35) * 0.65 + 0.25 * hzAmt));
        sky = mix(sky, ridgeFar, aa1 * 0.84);
    }

    float hedgeCanopy = 0.011 * smoothstep(0.34, 0.82, fbm4(vec2(az * 34.0 + 1.2, 4.1))) * smoothstep(-0.85, 0.35, -az);
    float nearRidge = 0.036 + 0.026 * sin(az * 3.8 + 0.9) + 0.011 * fbm4(vec2(az * 22.0, 5.4)) + hedgeCanopy;
    if (rd.y < nearRidge) {
        float aa2 = 1.0 - smoothstep(nearRidge - 0.0020, nearRidge, rd.y);
        float woodTex = fbm4(vec2(az * 54.0, rd.y * 62.0));
        float isHedge = smoothstep(nearRidge - hedgeCanopy - 0.008, nearRidge - 0.001, rd.y);
        vec3 treeHill = mix(vec3(0.055, 0.082, 0.036), vec3(0.21, 0.19, 0.082) * sunAmt, woodTex);
        treeHill = mix(treeHill, vec3(0.038, 0.064, 0.024) * (0.75 + 0.55 * woodTex), isHedge * 0.68);
        treeHill = mix(treeHill, mix(vec3(0.34, 0.32, 0.44), vec3(0.82, 0.62, 0.44) * sunAmt, pow(max(1e-4, sunDot), 1.4)), 0.30 + 0.32 * hzAmt);
        sky = mix(sky, treeHill, aa2);
    }
    return sky;
}

// Trace undulating lavender field heightfield
float traceField(vec3 eye, vec3 ray, float maxDist, float zScroll, float t) {
    if (ray.y > 0.18) { return maxDist; }
    float tm = 0.25;
    float lastT = tm;
    for (int i = 0; i < 96; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 4.2 && ray.y > 0.0) { return maxDist; }
        float h = lavenderGround(p.xz, zScroll, t).x;
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 5; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= lavenderGround(pm.xz, zScroll, t).x) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.020, (p.y - h) * 0.32 + 0.013 * tm);
    }
    return maxDist;
}

// Shade furrowed purple lavender blossom hedges and dry warm ochre Provence soil tracks
vec3 shadeField(vec3 p, vec3 eye, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float lavBoost = 0.55 + 0.72 * sat(lavender);
    float sunAmt = 0.55 + 0.65 * sat(sunlight);
    float dist = length(p - eye);
    float distAtten = exp(-dist * 0.11);

    float e = 0.042;
    vec2 gC = lavenderGround(p.xz, zScroll, t);
    float hL = lavenderGround(p.xz - vec2(e, 0.0), zScroll, t).x;
    float hR = lavenderGround(p.xz + vec2(e, 0.0), zScroll, t).x;
    float hD = lavenderGround(p.xz - vec2(0.0, e), zScroll, t).x;
    float hU = lavenderGround(p.xz + vec2(0.0, e), zScroll, t).x;
    vec3 nBase = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    float bushMask = gC.y;
    float spikeA = noise2Z(vec2(p.x * 22.0, pzLin * 20.0), 480.0);
    float spikeB = noise2Z(vec2(p.x * 56.0 + spikeA * 2.2, pzLin * 52.0), 1248.0);
    float micro = mix(0.50, spikeA * 0.52 + spikeB * 0.48, distAtten);
    float crevice = mix(0.72, 0.38 + 0.62 * smoothstep(0.16, 0.76, spikeA * 0.5 + spikeB * 0.5), distAtten);

    // Warm stony Provencal ochre soil speckled with pale calcareous gravel clasts & bush-overhang AO
    vec3 soilDark = vec3(0.068, 0.044, 0.024);
    vec3 soilWarm = vec3(0.21, 0.145, 0.082);
    vec3 soilCol = mix(soilDark, soilWarm, sat(spikeA * 0.6 + spikeB * 0.4));
    float clast = smoothstep(0.76, 0.94, noise2Z(vec2(p.x * 38.0 + spikeA * 2.0, pzLin * 36.0), 864.0)) * distAtten;
    soilCol = mix(soilCol, vec3(0.42, 0.36, 0.28), clast * 0.56);
    float furrowAO = mix(0.44, 1.0, 1.0 - smoothstep(0.0, 0.26, bushMask));
    soilCol *= furrowAO;

    // Dense silver-sage green undergrowth transitioning into deep velvety royal-violet florets (no white speckles)
    vec3 stemSage = vec3(0.045, 0.076, 0.042);
    vec3 deepViolet = vec3(0.085, 0.044, 0.21) * lavBoost;
    vec3 midLavender = vec3(0.26, 0.135, 0.44) * lavBoost;
    vec3 warmBloom = vec3(0.40, 0.22, 0.54) * lavBoost;

    float crownTop = smoothstep(0.22, 0.80, bushMask);
    float baseAO = mix(0.34, 1.0, smoothstep(0.04, 0.44, bushMask));
    vec3 bushCol = mix(stemSage, deepViolet, sat(0.18 + 0.82 * crownTop));
    bushCol = mix(bushCol, midLavender, sat(crownTop * (0.30 + 0.70 * micro)));
    bushCol = mix(bushCol, warmBloom, sat(crownTop * smoothstep(0.54, 0.86, spikeA * 0.55 + spikeB * 0.45) * 0.56));
    bushCol *= crevice * baseAO;

    vec3 albedo = mix(soilCol, bushCol, smoothstep(0.06, 0.28, bushMask));
    vec3 n = normalize(nBase + vec3((spikeB - 0.5) * 0.46, 0.0, (spikeA - 0.5) * 0.46) * distAtten);

    // Warm low-angle golden sunset grazing across sunward ridge flanks and violet flower crests
    float ndl = sat(dot(n, sunDir));
    float wrapSun = sat(dot(n, sunDir) * 0.65 + 0.35);
    float grazeSlope = smoothstep(-0.15, 0.55, -nBase.x) * crownTop;
    float warmEdge = crownTop * pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 2.5) * smoothstep(-0.2, 0.8, dot(ray, sunDir));
    vec3 skyAmb = mix(vec3(0.095, 0.105, 0.205), vec3(0.22, 0.20, 0.32), sat(n.y * 0.5 + 0.5));
    vec3 sunLit = vec3(1.36, 0.92, 0.50) * mix(ndl, wrapSun, bushMask * 0.40) * sunAmt;
    return albedo * (skyAmb + sunLit) + vec3(0.84, 0.48, 0.24) * (warmEdge * 0.16 + grazeSlope * 0.12) * sunAmt;
}

vec3 shadeFarmstead(vec3 p, vec3 nIn, float matId, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float sunAmt = 0.55 + 0.65 * sat(sunlight);
    float tex = fbm3Z(vec2((p.x + p.y) * 3.5, pzLin * 3.0), 72.0);
    float fine = noise2Z(vec2(p.x * 16.0 + p.y * 12.0, pzLin * 14.0), 336.0);
    vec3 n = nIn;
    vec3 alb;
    float shadowMult = 1.0;

    if (matId < 1.5) {
        // Coursed dry-laid honey-limestone Provencal masonry with dark eave contact shadow & golden sun dapple
        float pzFarm = wrapMod(pzLin - 14.0, PERIOD_Z) - 0.5 * PERIOD_Z;
        float baseY = hillBaseY(vec2(6.6, pzLin - pzFarm), 0.0);
        float ly = p.y - baseY;
        float lx = p.x - 6.6;
        float rowIdx = floor(ly * 7.5);
        float colF = fract((lx + pzFarm) * 3.8 + 0.5 * mod(rowIdx, 2.0));
        float rowF = fract(ly * 7.5);
        float mortar = (1.0 - smoothstep(0.04, 0.14, min(rowF, 1.0 - rowF))) + 0.65 * (1.0 - smoothstep(0.03, 0.11, min(colF, 1.0 - colF)));
        float stoneId = hash21(vec2(floor((lx + pzFarm) * 3.8 + 0.5 * mod(rowIdx, 2.0)), rowIdx));

        alb = mix(vec3(0.40, 0.30, 0.19), vec3(0.74, 0.58, 0.38), sat(tex * 0.50 + stoneId * 0.35 + fine * 0.15));
        alb *= (1.0 - sat(mortar) * 0.24);
        n = normalize(nIn + vec3((fine - 0.5) * 0.22, (rowF - 0.5) * 0.18, (fine - 0.5) * 0.22));

        float wf = abs(fract(lx * 1.15 + 0.22) - 0.5);
        bool winY = ((ly > 0.36 && ly < 0.84) || (ly > 1.16 && ly < 1.58));
        bool win = (wf < 0.13) && winY && (abs(lx) < 0.94);
        bool shutter = (wf >= 0.13 && wf < 0.21) && winY && (abs(lx) < 1.02);
        bool sill = (wf < 0.16) && ((abs(ly - 0.34) < 0.045) || (abs(ly - 1.14) < 0.045)) && (abs(lx) < 0.96);
        if (win) { alb = vec3(0.068, 0.075, 0.088); }
        else if (shutter) { alb = vec3(0.16, 0.21, 0.23); }
        else if (sill) { alb = vec3(0.78, 0.69, 0.54); }

        // Crisp dark overhanging roof eave contact shadows on both main mas and side wing
        float eaveMain = (1.0 - smoothstep(0.0, 0.24, 1.92 - ly)) * smoothstep(1.62, 1.94, ly) * (1.0 - smoothstep(1.16, 1.24, abs(lx)));
        float eaveWing = (1.0 - smoothstep(0.0, 0.20, 1.14 - ly)) * smoothstep(0.90, 1.16, ly) * smoothstep(-1.94, -1.86, lx) * (1.0 - smoothstep(-0.76, -0.68, lx));
        float eaveAO = 1.0 - 0.62 * sat(max(eaveMain, eaveWing));
        float groundAO = smoothstep(-0.08, 0.32, ly);
        // Diagonal golden tree-dappled sunlight across the warm limestone facade
        float dapple = 0.72 + 0.34 * smoothstep(0.28, 0.74, noise2(vec2(lx * 2.2 - ly * 1.4, pzFarm * 2.0 + 3.1)));
        shadowMult = eaveAO * mix(0.68, 1.0, groundAO) * dapple;
    } else if (matId < 2.5) {
        float tileRib = 0.5 + 0.5 * sin(p.x * 38.0 + tex * 2.0);
        alb = mix(vec3(0.30, 0.14, 0.078), vec3(0.60, 0.31, 0.16), sat(tex * 0.52 + tileRib * 0.48));
        n = normalize(nIn + vec3((tileRib - 0.5) * 0.22, 0.0, (fine - 0.5) * 0.16));
    } else if (matId < 3.5) {
        // Mottled Mediterranean olive-silver and deep cypress botanical leaf clusters
        float leafA = noise2(vec2(p.x * 12.0 + p.y * 8.0, pzLin * 11.0));
        float leafB = noise2(vec2(p.x * 26.0 - p.y * 19.0, pzLin * 22.0));
        vec3 deepLeaf = vec3(0.018, 0.044, 0.014);
        vec3 oliveLeaf = vec3(0.14, 0.195, 0.068);
        vec3 silverTip = vec3(0.24, 0.27, 0.13);
        alb = mix(deepLeaf, oliveLeaf, sat(tex * 0.45 + leafA * 0.55));
        alb = mix(alb, silverTip, smoothstep(0.58, 0.88, leafA * 0.5 + leafB * 0.5) * 0.52);
        n = normalize(nIn + vec3((leafA - 0.5) * 0.48, (leafB - 0.5) * 0.36, (leafA - 0.5) * 0.44));
    } else {
        // Weathered gnarled warm grey-brown olive/oak bark with vertical bark fissures
        float fissure = 1.0 - abs(noise2(vec2(p.x * 22.0 + pzLin * 18.0, p.y * 7.0)) * 2.0 - 1.0);
        alb = mix(vec3(0.075, 0.056, 0.042), vec3(0.22, 0.175, 0.13), sat(tex * 0.55 + fissure * 0.45));
        n = normalize(nIn + vec3((fissure - 0.5) * 0.34, 0.0, (fine - 0.5) * 0.28));
    }
    float ndl = sat(dot(n, sunDir));
    float rimWarm = pow(max(1e-4, 1.0 - sat(dot(n, normalize(vec3(0.0, 0.1, -1.0))))), 2.2) * smoothstep(-0.2, 0.6, -n.x);
    vec3 amb = mix(vec3(0.10, 0.11, 0.19), vec3(0.24, 0.22, 0.30), sat(n.y * 0.5 + 0.5));
    return alb * (amb * mix(0.65, 1.0, shadowMult) + vec3(1.68, 1.15, 0.58) * ndl * sunAmt * shadowMult) + vec3(0.58, 0.38, 0.18) * rimWarm * 0.24 * sunAmt;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.65 + 0.12 * sin(t);
    float eyeX = rowCurveX(zScroll) + 0.42 + swayX;
    float eyeY = hillBaseY(vec2(eyeX, 0.0), zScroll) + 1.52 + (sat(altitude) - 0.5) * 0.95 + 0.025 * cos(2.0 * t);
    vec3 eye = vec3(eyeX, eyeY, 0.0);
    vec3 lookAt = vec3(rowCurveX(zScroll + 14.0) + 2.15 + swayX * 0.22, eyeY - 0.18 + (sat(altitude) - 0.5) * 0.32, 14.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(-0.68, 0.20, 0.70));

    float maxDist = 54.0;
    vec3 skyCol = evalProvenceSky(ray, sunDir);
    vec3 col = skyCol;
    float bestT = maxDist;

    bool hitSurface = false;
    float fT = traceField(eye, ray, maxDist, zScroll, t);
    if (fT < maxDist - 0.2) {
        bestT = fT;
        hitSurface = true;
        col = shadeField(eye + ray * fT, eye, ray, zScroll, t, sunDir);
    }

    // Analytic ray-to-segment intersection against dense fanning foreground lavender tufts (3x3 cells x 4 fine spikes)
    if (bestT < 9.5 && ray.y < 0.08) {
        float lavBoost = 0.55 + 0.72 * sat(lavender);
        float sunAmt = 0.55 + 0.65 * sat(sunlight);
        vec3 seedP = eye + ray * max(0.35, bestT - 0.14);
        float STALK_S = 5.0;
        vec2 baseCell = floor(vec2(seedP.x * STALK_S, (seedP.z + zScroll) * STALK_S));
        float nearSc = bestT;
        float nearCov = 0.0;
        vec3 nearCol = vec3(0.0);
        float backCov = 0.0;
        vec3 backCol = vec3(0.0);

        for (int oz = -1; oz <= 1; oz++) {
            for (int ox = -1; ox <= 1; ox++) {
                vec2 cId = baseCell + vec2(float(ox), float(oz));
                vec2 cKey = vec2(cId.x, wrapMod(cId.y, 120.0));
                float h1 = hash21(cKey + vec2(3.1, 7.3));
                float h2 = hash21(cKey + vec2(19.7, 5.9));
                vec2 sXZ = vec2((cId.x + 0.16 + 0.68 * h1) / STALK_S, (cId.y + 0.16 + 0.68 * h2) / STALK_S - zScroll);
                vec2 lg = lavenderGround(sXZ, zScroll, t);
                if (lg.y < 0.20) { continue; }
                float pzL = sXZ.y + zScroll;
                float uRow = (sXZ.x - rowCurveX(pzL)) / ROW_W;
                float rF = fract(uRow) - 0.5;
                float swayX2 = 0.026 * sat(breeze) * sin(t + pzL * (TAU / 4.0) + floor(uRow) + h1 * 2.0);
                // Root tuft deeply inside bush crown so green stems stay naturally recessed
                vec3 p0 = vec3(sXZ.x, lg.x - 0.075, sXZ.y);
                vec3 w0 = eye - p0;

                for (int k = 0; k < 4; k++) {
                    float fk = float(k);
                    float hk1 = hash21(cKey + vec2(11.3 + fk * 7.7, 29.1 + fk * 3.3));
                    float hk2 = hash21(cKey + vec2(41.9 + fk * 5.1, 13.7 + fk * 9.7));
                    float ang = (fk * 1.5707963) + h1 * TAU + (hk1 - 0.5) * 0.72;
                    float spread = 0.048 + 0.058 * hk2;
                    float hStalk = 0.135 + 0.105 * hk1;
                    vec3 uSeg = vec3(rF * 0.24 + cos(ang) * spread + swayX2, hStalk, sin(ang) * spread);

                    float b = dot(ray, uSeg);
                    float c = dot(uSeg, uSeg);
                    float d = dot(ray, w0);
                    float e = dot(uSeg, w0);
                    float denom = max(1e-5, c - b * b);
                    float sc = max(0.0, (b * e - c * d) / denom);
                    if (sc < 0.35 || sc > bestT) { continue; }
                    float tc = sat((e - b * d) / denom);
                    vec3 dVec = (eye + ray * sc) - (p0 + uSeg * tc);
                    float distS = length(dVec);
                    // Slender tapered lavender flower spike (~half width, soft bead modulation, tapered tip)
                    float spikeHead = smoothstep(0.32, 0.54, tc) * (1.0 - smoothstep(0.82, 1.01, tc));
                    float tipTaper = 1.0 - 0.58 * smoothstep(0.80, 1.0, tc);
                    float calyxBead = 0.82 + 0.18 * sin(tc * 42.0 + hk2 * 6.0);
                    float radS = mix(0.0036, 0.0084 * calyxBead, spikeHead) * tipTaper;
                    float aaW = 0.0022 + 0.0011 * sc;
                    float cov = (1.0 - smoothstep(radS - aaW, radS + aaW, distS)) * (1.0 - smoothstep(5.0, 9.2, sc));
                    if (cov > 0.04) {
                        vec3 stemC = vec3(0.036, 0.062, 0.036);
                        vec3 budDeep = vec3(0.085, 0.042, 0.21) * lavBoost;
                        vec3 budLit = vec3(0.28, 0.145, 0.46) * lavBoost;
                        vec3 floretC = mix(budDeep, budLit, sat(0.22 + 0.68 * smoothstep(0.38, 0.94, tc) + 0.16 * hk1));
                        vec3 sCol = mix(stemC, floretC, smoothstep(0.26, 0.46, tc)) * (0.28 + 0.86 * sunAmt);
                        sCol += vec3(0.58, 0.34, 0.22) * smoothstep(0.58, 0.96, tc) * 0.11 * sunAmt;
                        if (sc < nearSc) {
                            if (nearCov > 0.04) {
                                backCov = nearCov;
                                backCol = nearCol;
                            }
                            nearSc = sc;
                            nearCov = cov;
                            nearCol = sCol;
                        } else if (cov > backCov) {
                            backCov = cov;
                            backCol = sCol;
                        }
                    }
                }
            }
        }
        if (backCov > 0.02) {
            col = mix(col, backCol, sat(backCov * 0.88));
        }
        if (nearCov > 0.02) {
            col = mix(col, nearCol, sat(nearCov * 0.92));
        }
    }

    // Raymarch single ridge-top honey-stone Provencal farmstead (fade beyond 24.5..30.5m so second periodic clone never appears)
    float tm = 1.0;
    float maxB = min(bestT, 32.5);
    for (int i = 0; i < 48; i++) {
        if (tm >= maxB) { break; }
        vec3 p = eye + ray * tm;
        if (p.z > 30.8) { break; }
        if (p.y > 7.5 && ray.y > 0.0) { break; }
        vec2 fb = mapFarmstead(p, zScroll);
        if (fb.x < 0.014 + 0.0012 * tm) {
            float farmVis = smoothstep(2.6, 4.6, p.z) * (1.0 - smoothstep(24.5, 30.5, p.z));
            if (farmVis > 0.01) {
                float e = 0.018;
                vec3 n = normalize(vec3(
                    mapFarmstead(p + vec3(e, 0.0, 0.0), zScroll).x - fb.x,
                    mapFarmstead(p + vec3(0.0, e, 0.0), zScroll).x - fb.x,
                    mapFarmstead(p + vec3(0.0, 0.0, e), zScroll).x - fb.x
                ) + vec3(1e-6));
                vec3 farmCol = shadeFarmstead(p, n, fb.y, zScroll, sunDir);
                col = mix(col, farmCol, farmVis);
                bestT = mix(bestT, tm, farmVis);
                hitSurface = true;
            }
            break;
        }
        tm += max(0.04, fb.x * 0.78);
    }

    if (hitSurface) {
        float fog = 1.0 - exp(-max(0.0, bestT - 12.0) * (0.015 + 0.022 * sat(haze)));
        float farFade = smoothstep(32.0, maxDist - 2.0, bestT);
        col = mix(col, skyCol, sat(max(fog * 0.62, farFade)));
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

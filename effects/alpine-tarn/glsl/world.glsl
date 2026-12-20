#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float alpenglow;
uniform float snow;
uniform float clarity;
uniform float ripples;
uniform float mist;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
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

float fbm2Z(vec2 p, float repY) {
    float v = 0.62 * noise2Z(p, repY);
    v += 0.38 * noise2Z(vec2(p.x * 2.0 + 7.13, p.y * 2.0), repY * 2.0);
    return v;
}

float ridged2Z(vec2 p, float repY) {
    float n1 = 1.0 - abs(noise2Z(p, repY) * 2.0 - 1.0);
    float n2 = 1.0 - abs(noise2Z(vec2(p.x * 2.1 + 5.7, p.y * 2.0), repY * 2.0) * 2.0 - 1.0);
    return n1 * n1 * 0.66 + n2 * n2 * 0.34;
}

float fbm3(vec2 p) {
    float s = 0.0;
    float a = 0.54;
    for (int i = 0; i < 3; i++) {
        s += a * noise2(p);
        p = vec2(p.x * 1.62 - p.y * 1.18, p.x * 1.18 + p.y * 1.62) + vec2(9.1, 4.7);
        a *= 0.48;
    }
    return s;
}

// Periodic alpine tarn channel centerline and variable shoreline cove width
float tarnCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.62 * sin(a) - 0.28 * cos(2.0 * a + 0.7);
}

float tarnHalfWidth(float pzLin, float side) {
    float a = pzLin * (TAU / PERIOD_Z);
    float leftMod = 1.05 * sin(a + 0.6) + 0.62 * cos(2.0 * a - 0.5);
    float rightMod = 1.12 * cos(a - 0.4) + 0.58 * sin(2.0 * a + 0.9);
    float w = 5.45 + ((side < 0.0) ? leftMod : rightMod) * 1.15;
    return max(2.85, w);
}

// Shallow submerged cobble shelf rising to mossy granite promontories and craggy valley flanks
float tarnHeight(vec2 xz) {
    float pzLin = xz.y;
    float cx = tarnCenterX(pzLin);
    float dx = xz.x - cx;
    float side = (dx < 0.0) ? -1.0 : 1.0;
    float hw = tarnHalfWidth(pzLin, side);
    float shoreDist = abs(dx) - hw;

    // Shallow crystal-clear cobble apron sloping gently into the deeper mirror tarn
    if (shoreDist < -0.55) {
        float depthFrac = sat((-shoreDist - 0.55) / 3.4);
        float bedUndul = (noise2Z(vec2(xz.x * 0.55, pzLin * 0.5), 12.0) - 0.5) * 0.09;
        return -(0.11 + 0.56 * smoothstep(0.0, 1.0, depthFrac)) + bedUndul;
    }

    float shelf = smoothstep(-0.55, 0.55, shoreDist);
    float rockNoise = fbm2Z(vec2(xz.x * 0.65 + side * 3.1, pzLin * 0.5), 12.0);
    // Stepped angular glaciated granite bedrock ledges and fractured shoreline slabs
    float slabStep = (floor(rockNoise * 3.2) + smoothstep(0.18, 0.82, fract(rockNoise * 3.2))) / 3.2;
    float cragFine = ridged2Z(vec2(xz.x * 1.05 + side * 2.1, pzLin * (12.0 / PERIOD_Z)), 12.0);
    float boulder = smoothstep(0.54, 0.86, ridged2Z(vec2(xz.x * 0.95 + 1.4, pzLin * 0.75), 18.0)) * 0.22 * (1.0 - smoothstep(1.6, 3.8, shoreDist));
    float promontory = shelf * (0.14 + 0.34 * slabStep + 0.20 * cragFine) + boulder * shelf;

    // Low terraced foreground granite benches so the panoramic glacial cirque rises unobstructed above the tarn
    float wallT = max(0.0, shoreDist - 2.65);
    float crag = ridged2Z(vec2(xz.x * 0.36 + side * 1.7, pzLin * (6.0 / PERIOD_Z)), 6.0);
    float flankRise = min(1.75, pow(max(1e-4, wallT * 0.12), 1.10) * (0.78 + 0.82 * crag));
    float talus = smoothstep(0.9, 4.4, shoreDist) * 0.24 * cragFine;

    float bedDip = (1.0 - shelf) * (-0.12 + 0.04 * rockNoise);
    return bedDip + promontory + talus + flankRise;
}

float cirqueRidgeH(float u) {
    // Asymmetric multi-crag left massif, low offset central glacial saddle/tooth, and dominant broken sunlit RHS ridge
    float leftMain = 0.258 * max(0.0, 1.0 - abs(u + 0.44) * 2.25);
    float leftOuter = 0.232 * max(0.0, 1.0 - abs(u + 0.68) * 2.35);
    float leftStep = 0.196 * max(0.0, 1.0 - abs(u + 0.28) * 3.20);
    float leftPeak = max(max(leftMain, leftOuter), leftStep);

    // Asymmetric twin-notched center crag beside a sweeping hanging-glacier col (matches study amphitheater)
    float midCragL = 0.198 * max(0.0, 1.0 - abs(u + 0.088) * ((u + 0.088 < 0.0) ? 5.2 : 3.6));
    float midCragR = 0.168 * max(0.0, 1.0 - abs(u + 0.025) * 4.4);
    float saddleFloor = 0.118 * max(0.0, 1.0 - abs(u - 0.045) * 1.90);
    float midPeak = max(max(midCragL, midCragR), saddleFloor);

    // Broken serrated sunlit alpine ridge rising across the right-hand skyline
    float rightShoulder = 0.212 * max(0.0, 1.0 - abs(u - 0.19) * 3.10);
    float rightHorn = 0.264 * max(0.0, 1.0 - abs(u - 0.35) * 2.85);
    float rightSummit = 0.318 * max(0.0, 1.0 - abs(u - 0.56) * 2.10);
    float rightFar = 0.296 * max(0.0, 1.0 - abs(u - 0.82) * 1.95);
    float rightPeak = max(max(rightShoulder, rightHorn), max(rightSummit, rightFar));

    float ridgeMacro = max(max(leftPeak, midPeak), rightPeak) + 0.036 * smoothstep(0.36, 0.96, abs(u));
    float j1 = 1.0 - abs(noise2(vec2(u * 9.5 + 3.2, 2.4)) * 2.0 - 1.0);
    float j2 = 1.0 - abs(noise2(vec2(u * 24.0 - 1.7, 6.1)) * 2.0 - 1.0);
    float j3 = 1.0 - abs(noise2(vec2(u * 54.0 + 5.4, 9.3)) * 2.0 - 1.0);
    return ridgeMacro + (j1 * 0.038 + j2 * 0.019 + j3 * 0.009 - 0.018) * smoothstep(0.02, 0.14, ridgeMacro);
}

// Distant panoramic glacial cirque amphitheater, hanging glaciers, alpenglow peaks, and shoreline spruces
vec3 evalAlpineHorizon(vec3 rd, vec3 sunDir, float zScroll, float t) {
    float glowAmt = sat(alpenglow);
    float snowAmt = sat(snow);
    float mAmt = sat(mist);
    float phase = zScroll * (TAU / PERIOD_Z);

    // Crisp dawn cobalt-cerulean sky with soft periwinkle lavender band
    float yUp = sat(rd.y);
    vec3 skyZenith = vec3(0.075, 0.175, 0.42);
    vec3 skyMid = vec3(0.22, 0.35, 0.60);
    vec3 skyLow = mix(vec3(0.42, 0.45, 0.60), vec3(0.72, 0.50, 0.52), glowAmt * 0.72);
    vec3 sky = mix(skyMid, skyZenith, pow(max(1e-4, yUp), 0.60));
    sky = mix(skyLow, sky, smoothstep(0.0, 0.34, yUp));

    // Layered sunlit dawn high cloud streaks with directional rose-peach undersides
    float az = atan(rd.x, max(0.08, rd.z));
    vec2 cloudUv = vec2(az * 2.2 + 0.06 * sin(t), yUp * 7.2);
    float clDens = smoothstep(0.44, 0.80, fbm3(cloudUv));
    float clSun = smoothstep(0.42, 0.82, fbm3(cloudUv + vec2(-0.22, -0.18)));
    float clLit = exp(-clSun * 1.8);
    float highCloud = clDens * smoothstep(0.05, 0.20, yUp) * (1.0 - smoothstep(0.36, 0.64, yUp));
    vec3 clShade = vec3(0.32, 0.38, 0.56);
    vec3 clGlow = vec3(0.92, 0.62, 0.56);
    vec3 highCloudCol = mix(clShade, clGlow, sat(clLit * 0.55 + glowAmt * (0.35 + 0.65 * smoothstep(-0.35, 0.40, -az))));
    sky = mix(sky, highCloudCol, highCloud * 0.34);

    // Jagged multi-horn alpine cirque skyline silhouette with true slope facets (continuous across center)
    float u = az + 0.03 * sin(phase);
    float ridgeH = cirqueRidgeH(u);

    vec3 col = sky;
    if (rd.y < ridgeH) {
        float hFrac = sat((ridgeH - rd.y) / max(0.06, ridgeH));
        float dRidge = (cirqueRidgeH(u + 0.008) - cirqueRidgeH(u - 0.008)) * 22.0;
        // Continuous smooth slope tilt across center peak + carved glacial granite ribs & arêtes
        float slopeTilt = clamp(-u * 2.8, -1.0, 1.0);
        vec2 pUv = vec2(u * 42.0 + slopeTilt * rd.y * 26.0, rd.y * 19.0);
        float ribA = 1.0 - abs(fbm3(pUv + vec2(3.1, 1.7)) * 2.0 - 1.0);
        float ribSun = 1.0 - abs(fbm3(pUv + vec2(3.1 - 0.42, 1.7 + 0.14)) * 2.0 - 1.0);
        float ribB = 1.0 - abs(fbm3(vec2(u * 78.0 - slopeTilt * rd.y * 38.0, rd.y * 34.0) + vec2(ribA * 1.4, 0.0)) * 2.0 - 1.0);
        float strata = noise2(vec2(u * 34.0, rd.y * 74.0 + ribA * 1.8));
        float granFine = noise2(vec2(u * 136.0, rd.y * 112.0));
        float microSlope = (ribB - ribA) * 1.85 + (granFine - 0.5) * 0.45;
        vec3 pn = normalize(vec3(-dRidge * 0.65 + microSlope, 0.40 + 0.36 * strata, -0.82));

        // Glacial granite ribs casting directional dawn shadows into recessed cirque bowls
        float ridgeCast = smoothstep(0.004, 0.052, cirqueRidgeH(u - 0.055) - (rd.y + 0.018));
        float ribCast = smoothstep(0.04, 0.34, ribSun - ribA);
        float bowlShadow = sat(1.0 - max(ridgeCast * 0.78, ribCast * 0.72));

        // Direct sunrise alpenglow illuminating sun-facing right peaks and prominent granite ribs
        float directSun = sat(dot(pn, sunDir)) * (0.28 + 0.72 * bowlShadow);
        float rightBias = smoothstep(-0.12, 0.36, u + (rd.y - 0.14) * 1.35) * smoothstep(0.09, 0.25, rd.y);
        float ridgeCrest = 1.0 - smoothstep(0.05, 0.52, hFrac);
        float rightWarmth = sat(directSun * 0.68 + rightBias * (0.36 + 0.64 * ridgeCrest) * (0.30 + 0.70 * bowlShadow));

        // Slope-settled snow & hanging cirque glaciers nestled in recessed shelves/saddle basin
        float slopeHold = smoothstep(0.24, 0.68, pn.y + (strata - 0.48) * 0.42 - ribA * 0.26);
        float chute = pow(max(1e-4, 1.0 - ribA), 2.8) * smoothstep(0.06, 0.22, rd.y) * smoothstep(0.34, 0.76, strata);
        float saddleGlacier = exp(-sq((u + 0.05 + (rd.y - 0.10) * 0.72) * 7.2)) * smoothstep(0.062, 0.125, rd.y) * (1.0 - smoothstep(0.145, 0.185, rd.y));
        float rightShelfY = rd.y - (u - 0.36) * 0.14;
        float rightGlacier = exp(-sq((u - 0.42) * 3.8)) * smoothstep(0.140, 0.195, rightShelfY) * (1.0 - smoothstep(0.215, 0.275, rightShelfY));
        float leftShelfY = rd.y + (u + 0.44) * 0.12;
        float leftGlacier = exp(-sq((u + 0.44) * 4.8)) * smoothstep(0.135, 0.185, leftShelfY) * (1.0 - smoothstep(0.205, 0.255, leftShelfY));
        float cornice = (1.0 - smoothstep(0.03, 0.18, hFrac)) * smoothstep(0.48, 0.84, strata) * smoothstep(0.16, 0.25, rd.y);
        float glacierSheet = sat(saddleGlacier * 0.96 + rightGlacier * 0.94 + leftGlacier * 0.82) * smoothstep(0.20, 0.60, slopeHold + 0.26);
        float snowMask = sat(glacierSheet * (0.52 + 0.52 * snowAmt) + (chute * 0.82 * slopeHold + cornice * 0.44) * snowAmt);
        snowMask *= smoothstep(0.050, 0.105, rd.y);

        // Deep craggy alpine granite massif & sweeping grey talus fans grounded right to the valley floor
        vec3 rockDark = vec3(0.014, 0.020, 0.036);
        vec3 rockMid = vec3(0.074, 0.084, 0.108);
        vec3 screeCol = vec3(0.100, 0.112, 0.130);
        vec3 rockAlb = mix(rockDark, rockMid, sat(ribA * 0.46 + ribB * 0.34 + granFine * 0.20));
        float talusMask = (1.0 - smoothstep(0.025, 0.130, rd.y)) * smoothstep(-0.36, 0.36, 0.42 - abs(u));
        rockAlb = mix(rockAlb, screeCol * (0.78 + 0.40 * granFine), talusMask * 0.66);

        vec3 snowCool = vec3(0.32, 0.44, 0.66);
        vec3 snowWarm = vec3(0.98, 0.68, 0.45);
        vec3 rockWarm = vec3(0.98, 0.50, 0.26);

        vec3 coolAmb = vec3(0.32, 0.44, 0.68) * mix(0.62, 1.0, bowlShadow);
        vec3 litRock = rockAlb * (coolAmb * (0.28 + 0.72 * ribB) + rockWarm * rightWarmth * glowAmt * 1.88);
        vec3 litSnow = mix(snowCool, snowWarm, sat(rightWarmth * glowAmt * 1.42));
        litSnow *= (0.68 + 0.34 * sat(directSun + 0.32));

        vec3 mtnCol = mix(litRock, litSnow, snowMask);
        // Atmospheric aerial perspective separating the far glacial cirque from closer valley shoulders
        mtnCol = mix(mtnCol, vec3(0.15, 0.23, 0.38), 0.22 * (1.0 - smoothstep(0.04, 0.28, rd.y)));

        // Distinct closer mid-ground valley shoulder spurs flanking the glacial tarn with organic craggy profiles
        float spurJitter = 0.026 * (fbm3(vec2(u * 14.0 + 1.3, 4.1)) - 0.45)
            + 0.012 * (1.0 - abs(noise2(vec2(u * 38.0 - 2.1, 7.2)) * 2.0 - 1.0));
        float leftSpur = 0.195 * pow(max(1e-4, smoothstep(0.14, 0.84, -u)), 1.25) + spurJitter * smoothstep(0.12, 0.34, -u);
        float rightSpur = 0.225 * pow(max(1e-4, smoothstep(0.12, 0.84, u)), 1.25) + spurJitter * smoothstep(0.10, 0.32, u);
        float spurH = max(leftSpur, rightSpur);
        if (rd.y < spurH) {
            float spurEdge = (1.0 - smoothstep(spurH - 0.0032, spurH + 0.0032, rd.y)) * smoothstep(0.11, 0.24, abs(u));
            float sRib = 1.0 - abs(fbm3(vec2(u * 54.0, rd.y * 28.0 + 2.3)) * 2.0 - 1.0);
            float sGran = noise2(vec2(u * 165.0, rd.y * 135.0));
            vec3 spurRock = mix(vec3(0.016, 0.024, 0.036), vec3(0.068, 0.078, 0.094), sat(sRib * 0.55 + sGran * 0.45));
            // Upper-ridge grazing sunlight & lush dark conifer woods cloaking the closer flanking slopes
            float spurSun = smoothstep(0.14, 0.25, rd.y) * smoothstep(0.35, 0.78, u) * glowAmt;
            spurRock = spurRock * (vec3(0.28, 0.36, 0.52) + vec3(0.95, 0.52, 0.26) * spurSun * 1.65);
            float sTalus = (1.0 - smoothstep(0.04, 0.14, rd.y)) * smoothstep(0.24, 0.58, abs(u));
            spurRock = mix(spurRock, vec3(0.055, 0.064, 0.074) * (0.75 + 0.45 * sGran), sTalus * 0.55);
            // Upper subalpine spruce forest belt with irregular feathered conifer tips climbing the flanking walls
            float sTreeC = floor(u * 140.0 + 1.9);
            float sTreeF = fract(u * 140.0 + 1.9);
            float sTreeTip = (0.006 + 0.020 * hash21(vec2(sTreeC, 27.3))) * max(0.0, 1.0 - abs(sTreeF - 0.5) * 2.2);
            float upperTimber = spurH * 0.68 + 0.016 * (fbm3(vec2(u * 22.0 + 5.1, 2.7)) - 0.42) + sTreeTip;
            float upperWood = (1.0 - smoothstep(upperTimber - 0.0032, upperTimber + 0.0032, rd.y)) * smoothstep(0.020, 0.075, rd.y);
            float woodTex = noise2(vec2(u * 130.0, rd.y * 145.0));
            vec3 upperSpruce = mix(vec3(0.008, 0.020, 0.016), vec3(0.028, 0.050, 0.028), woodTex);
            spurRock = mix(spurRock, upperSpruce, upperWood * 0.86);
            mtnCol = mix(mtnCol, spurRock, spurEdge);
        }

        // Fuller tiered foreground-shoreline subalpine spruce stands tapering smoothly down to the center glacial scree fan
        float centerOpening = smoothstep(0.05, 0.34, abs(u + 0.015));
        float flankTreeBase = 0.010 * centerOpening + 0.082 * pow(max(1e-4, smoothstep(0.20, 0.80, abs(u + 0.015))), 1.45);
        float standDens = 0.44 + 0.56 * fbm3(vec2(u * 11.0 + 1.9, 3.4));
        float cA = floor(u * 76.0);
        float fA = fract(u * 76.0);
        float pA = 0.24 + 0.52 * hash21(vec2(cA, 7.1));
        float hA = (0.38 + 0.62 * hash21(vec2(cA, 19.3))) * max(0.0, 1.0 - abs(fA - pA) * 2.5);
        float cB = floor(u * 128.0 + 3.7);
        float fB = fract(u * 128.0 + 3.7);
        float pB = 0.22 + 0.56 * hash21(vec2(cB, 31.7));
        float hB = (0.34 + 0.66 * hash21(vec2(cB, 43.9))) * max(0.0, 1.0 - abs(fB - pB) * 2.4);
        float cC = floor(u * 205.0 + 9.2);
        float fC = fract(u * 205.0 + 9.2);
        float hC = hash21(vec2(cC, 61.3)) * max(0.0, 1.0 - abs(fC - 0.5) * 2.1);
        float spireProfile = max(hA, max(hB * 0.88, hC * 0.70));
        float spireTip = (0.006 + 0.048 * spireProfile) * standDens * centerOpening;
        float treeH = flankTreeBase + spireTip;
        float treeMask = (1.0 - smoothstep(treeH - 0.0020, treeH + 0.0020, rd.y)) * smoothstep(0.002, 0.012, treeH) * centerOpening;
        float needleTex = noise2(vec2(u * 145.0, rd.y * 165.0));
        float crownDepth = smoothstep(0.005, max(0.03, treeH), rd.y);
        vec3 spruceCol = mix(vec3(0.004, 0.010, 0.009), vec3(0.022, 0.038, 0.022), sat(needleTex * 0.65 + crownDepth * 0.28));
        mtnCol = mix(mtnCol, spruceCol, treeMask);

        // Thin fragmented dawn mist wisps varying organically in elevation and density across coves and conifer slopes
        float wispA = fbm3(vec2(u * 4.6 + 0.14 * sin(t) + 0.12 * sin(phase), rd.y * 22.0 + 0.08 * cos(t)));
        float wispB = fbm3(vec2(u * 10.5 - 0.18 * cos(t) + 0.20 * cos(phase), rd.y * 38.0 + u * 5.5));
        float patchMask = smoothstep(0.38, 0.78, wispA * 0.56 + wispB * 0.44);
        float coveH = 0.005 + 0.015 * wispA + 0.008 * sin(u * 7.5 + phase);
        float shoreWisp = exp(-sq((rd.y - coveH) / (0.011 + 0.010 * wispB))) * patchMask * (0.32 + 0.68 * (1.0 - smoothstep(0.10, 0.48, abs(u + 0.08))));
        float slopeBaseY = 0.022 + 0.115 * pow(max(1e-4, smoothstep(0.24, 0.78, abs(u))), 1.35) + 0.020 * (wispA - 0.5);
        float slopePocket = smoothstep(0.46, 0.80, wispB) * smoothstep(0.26, 0.52, abs(u)) * (0.45 + 0.55 * smoothstep(-0.1, 0.45, u));
        float slopeWisp = exp(-sq((rd.y - slopeBaseY) / (0.014 + 0.012 * wispA))) * slopePocket;
        float mistFactor = sat((shoreWisp * 0.42 + slopeWisp * 0.34) * mAmt);
        vec3 mistTint = mix(vec3(0.44, 0.53, 0.64), vec3(0.68, 0.60, 0.64), glowAmt * 0.36);
        mtnCol = mix(mtnCol, mistTint, mistFactor);

        float edgeAA = (1.0 - smoothstep(ridgeH - 0.0022, ridgeH + 0.0022, rd.y));
        col = mix(sky, mtnCol, edgeAA);
    }
    return col;
}

// Raymarch periodic rocky shoreline promontories and valley flanks
float traceTarnTerrain(vec3 eye, vec3 ray, float maxT, float zScroll, bool isRefl) {
    float tm = isRefl ? 0.25 : 0.30;
    float prevD = 1.0;
    float prevT = tm;
    int maxSteps = isRefl ? 18 : 40;

    for (int i = 0; i < 40; i++) {
        if (i >= maxSteps || tm >= maxT) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 3.6 && ray.y > 0.0) { return maxT; }
        float h = tarnHeight(vec2(p.x, p.z + zScroll));
        float d = p.y - h;
        if (d < 0.015 + 0.002 * tm) {
            float lo = prevT;
            float hi = tm;
            if (prevD > 0.0) {
                for (int r = 0; r < 3; r++) {
                    float mid = 0.5 * (lo + hi);
                    vec3 mp = eye + ray * mid;
                    if (mp.y - tarnHeight(vec2(mp.x, mp.z + zScroll)) < 0.0) { hi = mid; } else { lo = mid; }
                }
            }
            return 0.5 * (lo + hi);
        }
        prevD = d;
        prevT = tm;
        tm += max(0.08 + tm * 0.022, d * (isRefl ? 0.58 : 0.44) + tm * 0.018);
    }
    return maxT;
}

vec3 calcTerrainNormal(vec3 p, float zScroll, float e) {
    float pzLin = p.z + zScroll;
    float hL = tarnHeight(vec2(p.x - e, pzLin));
    float hR = tarnHeight(vec2(p.x + e, pzLin));
    float hD = tarnHeight(vec2(p.x, pzLin - e));
    float hU = tarnHeight(vec2(p.x, pzLin + e));
    return normalize(vec3(hL - hR, 2.0 * e, hD - hU));
}

// Fractured speckled alpine granite slabs, crustose lichen, mossy heather, wild lupines, and wet shoreline stone
vec3 shadeTarnTerrain(vec3 p, vec3 ray, float zScroll, vec3 sunDir, bool isRefl) {
    float pzLin = p.z + zScroll;
    float glowAmt = sat(alpenglow);
    float snowAmt = sat(snow);
    vec3 n = calcTerrainNormal(p, zScroll, isRefl ? 0.14 : 0.048);

    float texA = noise2Z(vec2(p.x * 1.5, pzLin * 1.5), 36.0);
    float texB = isRefl ? 0.5 : noise2Z(vec2(p.x * 5.2 + texA * 1.8, pzLin * 5.0), 120.0);
    float micro = isRefl ? 0.5 : noise2Z(vec2(p.x * 16.0, pzLin * 16.0), 384.0);
    float grain = isRefl ? 0.5 : noise2Z(vec2(p.x * 36.0 + p.y * 28.0, pzLin * 34.0), 816.0);
    // Angular granite fracture joints and quartz-biotite crystalline speckle
    float crackA = 1.0 - abs(noise2Z(vec2(p.x * 3.1 + p.y * 2.4, pzLin * 3.0), 72.0) * 2.0 - 1.0);
    float crackB = isRefl ? 0.5 : (1.0 - abs(noise2Z(vec2(p.x * 7.8 - p.y * 6.2, pzLin * 7.5), 180.0) * 2.0 - 1.0));
    float jointAO = smoothstep(0.08, 0.52, crackA) * mix(0.68, 1.0, smoothstep(0.12, 0.58, crackB));

    vec3 graniteDark = vec3(0.048, 0.056, 0.068);
    vec3 graniteMid = vec3(0.18, 0.195, 0.21);
    vec3 quartzFleck = vec3(0.38, 0.39, 0.40);
    vec3 albedo = mix(graniteDark, graniteMid, sat(texA * 0.40 + texB * 0.36 + micro * 0.24));
    albedo = mix(albedo, quartzFleck, smoothstep(0.68, 0.94, grain) * 0.48);
    albedo *= mix(0.45, 1.06, jointAO);

    // Pale chartreuse-grey alpine crustose lichen patches clinging to weathered granite boulders
    if (!isRefl) {
        float lichPatch = smoothstep(0.52, 0.80, texA * 0.55 + texB * 0.45) * smoothstep(0.24, 0.65, n.y) * smoothstep(0.14, 0.42, p.y);
        vec3 lichenCol = mix(vec3(0.16, 0.22, 0.13), vec3(0.32, 0.36, 0.21), micro);
        albedo = mix(albedo, lichenCol, lichPatch * 0.42);
    }

    // Damp mossy subalpine heather benches and wild purple alpine lupine clusters near the foreground shoreline
    float flatTop = smoothstep(0.54, 0.84, n.y);
    float shoreBench = smoothstep(0.08, 0.34, p.y) * (1.0 - smoothstep(1.25, 2.4, p.y));
    float mossMask = flatTop * shoreBench * smoothstep(0.30, 0.68, texA * 0.60 + texB * 0.40);
    vec3 mossCol = mix(vec3(0.042, 0.078, 0.024), vec3(0.135, 0.175, 0.048), sat(texB * 0.6 + micro * 0.4));
    albedo = mix(albedo, mossCol, mossMask * 0.88);

    // Subtle purple-indigo alpine lupine blossoms nestled in mossy shore turf
    if (!isRefl && mossMask > 0.22 && p.z < 14.0) {
        float lupPatch = smoothstep(0.56, 0.78, noise2Z(vec2(p.x * 1.9 + 4.3, pzLin * 1.5), 36.0));
        float lupDots = smoothstep(0.62, 0.86, noise2Z(vec2(p.x * 15.0, pzLin * 15.0), 360.0));
        vec3 lupCol = mix(vec3(0.16, 0.13, 0.44), vec3(0.36, 0.26, 0.68), micro);
        albedo = mix(albedo, lupCol, lupPatch * lupDots * mossMask * 0.86);
    }

    // Dark subalpine spruce forest band along middle valley slopes
    float spruceZone = smoothstep(1.0, 1.9, p.y) * (1.0 - smoothstep(3.6, 5.2, p.y));
    float canopyTex = noise2Z(vec2(p.x * 3.2, pzLin * 3.0), 72.0);
    float spruceMask = spruceZone * smoothstep(0.28, 0.65, canopyTex + n.y * 0.35);
    vec3 spruceCol = mix(vec3(0.014, 0.030, 0.020), vec3(0.048, 0.078, 0.040), texB);
    albedo = mix(albedo, spruceCol, spruceMask * 0.88);

    // High-altitude snowpatches on upper valley flanks
    float highSnow = smoothstep(mix(5.8, 3.2, snowAmt), mix(7.6, 4.8, snowAmt), p.y + texA * 1.4) * smoothstep(0.35, 0.72, n.y);
    albedo = mix(albedo, vec3(0.68, 0.74, 0.84), highSnow * snowAmt * 0.90);

    // Slick glossy dark wet granite waterline band right above y = 0
    float wetBand = 1.0 - smoothstep(0.0, 0.24, p.y);
    albedo *= mix(1.0, 0.44, wetBand);
    float rough = mix(0.88, 0.16, wetBand * 0.92);

    vec3 nb = normalize(n + vec3((texB - 0.5) * 0.38 + (crackB - 0.5) * 0.28, (crackA - 0.5) * 0.18, (micro - 0.5) * 0.36));
    float ndl = sat(dot(nb, sunDir));
    float highGlow = smoothstep(1.8, 5.8, p.y) * glowAmt;
    vec3 skyAmb = mix(vec3(0.11, 0.17, 0.28), vec3(0.26, 0.34, 0.50), sat(nb.y * 0.5 + 0.5)) * mix(0.65, 1.0, jointAO);
    vec3 sunCol = mix(vec3(0.55, 0.60, 0.72), vec3(1.42, 0.86, 0.54), sat(0.32 + highGlow * 0.68));
    vec3 col = albedo * (skyAmb * 0.80 + sunCol * ndl * (0.36 + 0.92 * highGlow));

    if (wetBand > 0.04) {
        vec3 refl = reflect(ray, nb);
        float wetSpec = pow(max(1e-4, sat(dot(refl, normalize(vec3(0.0, 0.55, 0.82))))), mix(36.0, 10.0, rough));
        col += vec3(0.28, 0.38, 0.52) * wetSpec * wetBand * 0.48;
    }
    return col;
}

// Multi-scale rounded Voronoi river cobbles with 3D dome shading and dark silty gravel on the shallow lakebed
vec3 shadeSubmergedCobbles(vec2 xz, float waterDepth, float sunFactor) {
    vec2 gA = xz * 3.25;
    vec2 iA = floor(gA);
    vec2 fA = fract(gA);
    float d1 = 8.0;
    float d2 = 8.0;
    vec2 bestId = vec2(0.0);
    vec2 bestVec = vec2(0.0);
    for (int jy = -1; jy <= 1; jy++) {
        for (int jx = -1; jx <= 1; jx++) {
            vec2 off = vec2(float(jx), float(jy));
            vec2 cell = vec2(iA.x + off.x, wrapMod(iA.y + off.y, 78.0));
            vec2 r = off + 0.14 + 0.72 * hash22(cell) - fA;
            float dd = dot(r, r);
            if (dd < d1) {
                d2 = d1;
                d1 = dd;
                bestId = cell;
                bestVec = r;
            } else if (dd < d2) {
                d2 = dd;
            }
        }
    }
    // Tightly packed natural glacial cobble & gravel lakebed (continuous Voronoi stones with dark mineral crevices, no polka dots)
    float hId = hash21(bestId + vec2(17.0, 9.0));
    float hTone = hash21(bestId + vec2(43.0, 29.0));
    float hAng = hash21(bestId + vec2(71.0, 13.0)) * TAU;
    float ca = cos(hAng);
    float sa = sin(hAng);
    vec2 rv = vec2(bestVec.x * ca - bestVec.y * sa, (bestVec.x * sa + bestVec.y * ca) * (1.12 + 0.22 * hTone));
    float pebA = noise2Z(vec2(xz.x * 14.0, xz.y * 14.0), 336.0);
    float pebB = noise2Z(vec2(xz.x * 32.0, xz.y * 32.0), 768.0);
    float clusterField = noise2Z(vec2(xz.x * 1.25 + 2.1, xz.y * 1.25), 30.0);
    float rEll = length(rv) + (pebA - 0.5) * 0.075;
    float stoneRad = 0.38 + 0.24 * hash21(bestId + vec2(5.0, 61.0));
    float rGap = sqrt(d2) - sqrt(d1);
    float cobbleMask = (1.0 - smoothstep(stoneRad - 0.055, stoneRad + 0.025, rEll)) * smoothstep(0.014, 0.068, rGap);

    // Dense dark packed pebble-and-grit lakebed matrix filling every inter-cobble crevice
    vec2 gB = xz * 8.5;
    vec2 cellB = vec2(floor(gB.x), wrapMod(floor(gB.y), 204.0));
    vec2 fB = fract(gB) - (0.20 + 0.60 * hash22(cellB + vec2(11.0, 23.0)));
    float subRad = 0.34 + 0.14 * hash21(cellB + vec2(3.0, 7.0));
    float subPeb = 1.0 - smoothstep(subRad - 0.06, subRad + 0.03, length(fB));
    float subTone = hash21(cellB);
    vec3 siltBase = mix(vec3(0.008, 0.014, 0.016), vec3(0.022, 0.028, 0.026), sat(pebA * 0.6 + pebB * 0.4));
    vec3 smallStone = mix(vec3(0.026, 0.034, 0.038), vec3(0.115, 0.118, 0.110), subTone * subTone) * (0.72 + 0.36 * pebB);
    vec3 siltCol = mix(siltBase, smallStone, subPeb * 0.92);

    // Realistic 3D rounded river-stone dome normal with mostly dark slate cobbles and occasional lighter granite stones
    float domeH = sqrt(max(0.05, 1.0 - sat(sq(rEll / max(0.10, stoneRad)))));
    vec3 cobN = normalize(vec3(-bestVec.x / max(0.10, stoneRad), domeH * 1.15, -bestVec.y / max(0.10, stoneRad)));
    float cobLit = 0.36 + 0.70 * sat(dot(cobN, normalize(vec3(-0.45, 0.78, -0.42))));
    float rimDark = smoothstep(0.0, 0.08, stoneRad - rEll) * smoothstep(0.016, 0.105, rGap);

    vec3 stoneSlate = vec3(0.024, 0.032, 0.038);
    vec3 stoneMid = vec3(0.082, 0.092, 0.096);
    vec3 stoneGranite = vec3(0.24, 0.25, 0.235);
    vec3 stoneOchre = vec3(0.19, 0.15, 0.105);
    vec3 stoneCol = mix(stoneSlate, stoneMid, hTone);
    stoneCol = mix(stoneCol, stoneGranite, smoothstep(0.72, 0.96, hTone) * (0.45 + 0.55 * clusterField));
    stoneCol = mix(stoneCol, stoneOchre, smoothstep(0.68, 0.94, hId) * 0.55);
    stoneCol *= (0.72 + 0.34 * pebB) * cobLit * mix(0.26, 1.04, rimDark);

    vec3 bed = mix(siltCol, stoneCol, cobbleMask * 0.94);

    float caustic = 0.90 + 0.20 * noise2Z(vec2(xz.x * 5.2, xz.y * 5.0), 120.0);
    return bed * (0.56 + 0.48 * sunFactor) * caustic * exp(-waterDepth * 0.64);
}

// Glassy translucent alpine tarn surface: clear shallow cobbles in foreground dropping to deep mirror lake
vec3 shadeTarnWater(vec3 p, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float ripAmp = 0.003 + 0.022 * sat(ripples);
    float clar = 0.34 + 1.25 * sat(clarity);
    float mAmt = sat(mist);

    // Fine gentle dawn breeze ripples preserving a crisp mirror mountain reflection
    float r1 = noise2Z(vec2(p.x * 2.2 + 0.12 * cos(t), pzLin * 3.0), 72.0) - 0.5;
    float r2 = noise2Z(vec2(p.x * 5.8 - 0.16 * sin(t), pzLin * 8.0), 192.0) - 0.5;
    float r3 = sin(pzLin * (TAU / 4.0) - t + p.x * 1.1) * 0.35;
    float farCalm = 1.0 - 0.58 * smoothstep(4.5, 22.0, p.z);
    vec3 wn = normalize(vec3((r1 * 0.55 + r2 * 0.45) * ripAmp * farCalm, 1.0, (r3 * 0.28 + r1 * 0.50 + r2 * 0.52) * ripAmp * 1.38 * farCalm));

    // Refracted shallow cobble bed with rich dark-emerald glacial absorption front
    float bedH = tarnHeight(vec2(p.x, pzLin));
    float waterDepth = max(0.05, -bedH) + smoothstep(2.6, 7.6, p.z) * 1.65;
    vec3 refrRay = normalize(vec3(ray.x * 0.75, min(-0.24, ray.y * 0.92), ray.z * 0.75));
    float bedPath = min(2.6, waterDepth / max(0.24, -refrRay.y));
    vec2 bedXZ = vec2(p.x, pzLin) + refrRay.xz * (bedPath * 0.55);

    vec3 deepTarn = vec3(0.007, 0.032, 0.048);
    vec3 underCol = deepTarn;
    if (p.z < 10.5 && waterDepth < 1.55) {
        vec3 cobbleCol = shadeSubmergedCobbles(bedXZ, waterDepth, 0.85);
        vec3 trans = exp(-bedPath * vec3(1.18, 0.52, 0.42) / clar);
        vec3 scatterTeal = vec3(0.012, 0.064, 0.088) * (1.0 - trans);
        underCol = cobbleCol * trans + scatterTeal;
        underCol = mix(underCol, deepTarn, smoothstep(3.6, 8.8, p.z));
    }

    // Crisp mirror reflection of periodic rocky shores and the panoramic alpenglow cirque peaks
    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.004, bounce.y);
    bounce = normalize(bounce);

    float rMax = 30.0;
    float rDist = traceTarnTerrain(p + vec3(0.0, 0.03, 0.0), bounce, rMax, zScroll, true);
    vec3 reflCol;
    if (rDist < rMax - 0.5) {
        vec3 rp = p + vec3(0.0, 0.03, 0.0) + bounce * rDist;
        reflCol = shadeTarnTerrain(rp, bounce, zScroll, sunDir, true);
        float rFog = 1.0 - exp(-max(0.0, rDist - 8.0) * 0.032);
        vec3 hRefl = evalAlpineHorizon(bounce, sunDir, zScroll, t);
        reflCol = mix(reflCol, hRefl, sat(max(rFog * 0.58, smoothstep(13.5, 26.5, rDist))));
    } else {
        reflCol = evalAlpineHorizon(bounce, sunDir, zScroll, t);
    }

    // Physically grounded Fresnel: crystal clear steep-down shallow cobbles, mirror-like mid/far tarn
    float ndv = sat(dot(wn, -ray));
    float fres = mix(0.035, 0.90, pow(max(1e-4, 1.0 - ndv), 3.3));
    float deepMirror = smoothstep(0.18, 0.72, waterDepth) * smoothstep(2.4, 8.5, p.z);
    float reflMix = sat(mix(fres * 0.65, fres, deepMirror));

    vec3 col = mix(underCol, reflCol * vec3(0.92, 0.96, 1.02), reflMix);

    // Wispy patchy morning surface mist curling unevenly over sheltered coves of the far tarn
    float mistP1 = noise2Z(vec2(p.x * 0.38 + 0.16 * sin(t), pzLin * 0.25), 6.0);
    float mistP2 = noise2Z(vec2(p.x * 0.92 - 0.12 * cos(t), pzLin * 0.50), 12.0);
    float surfMist = smoothstep(10.0, 34.0, p.z) * smoothstep(0.36, 0.78, mistP1 * 0.62 + mistP2 * 0.38);
    col = mix(col, vec3(0.36, 0.46, 0.58), surfMist * mAmt * 0.28);
    return col;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.15 + 0.14 * sin(t);
    float eyeY = 1.12 + (sat(altitude) - 0.5) * 0.54 + 0.018 * cos(t);
    vec3 eye = vec3(tarnCenterX(zScroll) + swayX, eyeY, 0.0);
    vec3 lookAt = vec3(tarnCenterX(zScroll + 12.0) + swayX * 0.35, 1.22 + (sat(altitude) - 0.5) * 0.22, 14.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    // Low dawn sun behind-left illuminating the right-hand peaks in warm peach-rose alpenglow
    vec3 sunDir = normalize(vec3(-0.76, 0.28, -0.58));

    float maxDist = 36.0;
    float gT = traceTarnTerrain(eye, ray, maxDist, zScroll, false);
    float waterT = 1e5;
    if (ray.y < -0.0001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    vec3 col;
    float bestT = maxDist;
    bool hitWater = false;
    bool hitTerrain = false;
    bool terrainValid = (gT < maxDist - 0.01);
    if (ray.y < -0.0001 && (!terrainValid || waterT < gT)) {
        bestT = min(waterT, 180.0);
        hitWater = true;
        col = shadeTarnWater(eye + ray * bestT, ray, zScroll, t, sunDir);
    } else if (terrainValid) {
        bestT = gT;
        hitTerrain = true;
        col = shadeTarnTerrain(eye + ray * gT, ray, zScroll, sunDir, false);
    } else {
        col = evalAlpineHorizon(vec3(ray.x, max(0.001, ray.y), ray.z), sunDir, zScroll, t);
    }

    // Seamless atmospheric blend: far water dissolves into soft horizontal shoreline mist (preserving mirror reflection, never clamped horizon stripes)
    if (hitWater) {
        float mAmt = sat(mist);
        vec3 hitP = eye + ray * bestT;
        float mistXZ = noise2Z(vec2(hitP.x * 0.34 + 0.12 * sin(t), (hitP.z + zScroll) * 0.25), 6.0);
        float shoreHaze = smoothstep(26.0, 118.0, bestT) * (0.48 + 0.52 * smoothstep(0.28, 0.78, mistXZ));
        float horizonWisp = smoothstep(75.0, 175.0, bestT) * (0.38 + 0.62 * mAmt);
        vec3 mistCol = mix(vec3(0.26, 0.35, 0.48), vec3(0.52, 0.58, 0.68), sat(mAmt * 0.58 + horizonWisp * 0.35));
        col = mix(col, mistCol, sat(shoreHaze * (0.26 + 0.34 * mAmt) + horizonWisp * 0.42));
    } else if (hitTerrain) {
        float mAmt = sat(mist);
        vec3 hitP = eye + ray * bestT;
        float mistXZ = noise2Z(vec2(hitP.x * 0.34 + 0.12 * sin(t), (hitP.z + zScroll) * 0.25), 6.0);
        float mistElev = exp(-max(0.0, hitP.y) * 0.72) * (0.35 + 0.65 * smoothstep(0.30, 0.78, mistXZ));
        float farDissolve = smoothstep(14.5, 29.5, bestT);
        float fog = (1.0 - exp(-max(0.0, bestT - 12.0) * (0.012 + 0.018 * mAmt))) * mistElev;
        vec3 mistCol = mix(vec3(0.24, 0.32, 0.45), vec3(0.46, 0.52, 0.62), mAmt * 0.52);
        vec3 targetCol = mistCol;
        if (farDissolve > 0.005) {
            vec3 skyCol = evalAlpineHorizon(vec3(ray.x, max(0.004, ray.y), ray.z), sunDir, zScroll, t);
            targetCol = mix(mistCol, skyCol, sat(0.28 + 0.72 * farDissolve));
        }
        col = mix(col, targetCol, sat(max(fog * 0.44, farDissolve)));
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

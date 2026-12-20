#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float glide;
uniform float altitude;
uniform float sunrise;
uniform float mist;
uniform float ripples;
uniform float foliage;
uniform float clouds;
uniform float shimmer;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float STEP_H = 0.36;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }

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

// Dawn sky, backlit stratocumulus clouds, and layered forested mountain ranges.
vec3 evalDawnSky(vec3 rd, vec3 sunDir, float t, bool withMountains) {
    float sWarm = 0.55 + 0.65 * sat(sunrise);
    float cAmt = sat(clouds);
    float mAmt = sat(mist);

    float elev = sat(rd.y);
    float sunDot = sat(dot(rd, sunDir));
    float az = atan(rd.x, max(rd.z, 0.001));

    // Rich Yuanyang dawn gradient: cool slate-periwinkle zenith -> warm rose-apricot mid-sky -> glowing golden-amber horizon
    vec3 zenithCol = vec3(0.11, 0.145, 0.28);
    vec3 midSky = mix(vec3(0.36, 0.28, 0.39), vec3(0.76, 0.44, 0.29) * sWarm, pow(sunDot, 1.8));
    vec3 horCol = mix(vec3(0.54, 0.38, 0.36), vec3(0.98, 0.56, 0.24) * sWarm, pow(sunDot, 1.3));
    vec3 sky = mix(horCol, midSky, smoothstep(0.02, 0.22, elev));
    sky = mix(sky, zenithCol, smoothstep(0.18, 0.58, elev));

    // Crisp solar aureole & sunrise orb tucked right above the central mountain notch.
    sky += vec3(0.82, 0.42, 0.14) * pow(sunDot, 10.0) * 0.32 * sWarm;
    sky += vec3(1.45, 0.82, 0.30) * pow(sunDot, 95.0) * 0.68 * sWarm;
    float sunDisc = smoothstep(0.99958, 0.99988, dot(rd, sunDir));
    sky += vec3(3.4, 2.35, 1.25) * sunDisc * sWarm;

    // Dramatic backlit stratocumulus clouds
    if (rd.y > 0.015 && cAmt > 0.01) {
        vec2 cUV = rd.xz / (rd.y + 0.085);
        vec2 drift = vec2(0.14 * sin(t), 0.10 * cos(t));
        float c1 = fbm4(cUV * vec2(0.32, 0.56) + drift + vec2(1.9, -1.2));
        float c2 = fbm4(cUV * vec2(0.88, 1.35) - drift * 1.1 + vec2(c1 * 1.15, -c1 * 0.75));
        float cDense = c1 * 0.58 + c2 * 0.42;
        float cMask = smoothstep(0.32, 0.72, cDense) * smoothstep(0.015, 0.12, rd.y) * cAmt;
        float rimLit = sat(pow(sunDot, 1.9) * (0.40 + 0.95 * smoothstep(0.30, 0.68, c2)) + 0.16 * (1.0 - smoothstep(0.45, 0.78, c1)));
        vec3 cloudBase = mix(vec3(0.20, 0.18, 0.30), vec3(0.52, 0.28, 0.28), pow(sunDot, 1.4));
        vec3 cloudLit = vec3(1.25, 0.66, 0.30) * sWarm;
        vec3 cloudCol = mix(cloudBase, cloudLit, sat(rimLit * 0.92));
        sky = mix(sky, cloudCol, cMask * 0.88);
    }

    // Layered mountain ranges stepping down into a misty river gorge.
    if (withMountains) {
        float m0 = 0.128 + 0.042 * sin(az * 3.8 + 0.6) + 0.028 * fbm4(vec2(az * 7.2 + 2.1, 1.4))
                 - 0.044 * exp(-sq((az + 0.04) * 3.2));
        if (rd.y < m0) {
            vec3 col0 = mix(vec3(0.36, 0.31, 0.45), vec3(0.78, 0.50, 0.35) * sWarm, pow(sunDot, 2.0) * 0.68);
            sky = mix(sky, col0, (1.0 - smoothstep(m0 - 0.004, m0, rd.y)) * 0.92);
        }

        float m1 = 0.092 + 0.118 * smoothstep(0.06, 0.60, abs(az - 0.02))
                 + 0.038 * fbm4(vec2(az * 6.5 - 1.5, 4.1))
                 - 0.042 * exp(-sq((az - 0.08) * 3.8));
        if (rd.y < m1) {
            float ridgeTex1 = fbm4(vec2(az * 18.0, rd.y * 48.0));
            float cleftMist = exp(-max(0.0, rd.y - 0.028) * 34.0) * exp(-sq((az - 0.08) * 3.2)) * mAmt;
            vec3 col1 = mix(vec3(0.15, 0.19, 0.31), vec3(0.24, 0.26, 0.38), ridgeTex1 * 0.55);
            col1 = mix(col1, vec3(0.62, 0.44, 0.44), sat(0.12 + 0.50 * cleftMist + 0.34 * pow(sunDot, 2.4)));
            sky = mix(sky, col1, 1.0 - smoothstep(m1 - 0.003, m1, rd.y));
        }

        // Mid-distance forested valley spurs separated by an illuminated river-gorge mist hollow.
        float leftFlank = (1.0 - smoothstep(-0.74, -0.06, az)) * 0.21;
        float rightFlank = smoothstep(0.18, 0.78, az) * 0.17;
        float treeLine2 = 0.007 * (noise2(vec2(az * 46.0, 2.7)) - 0.5);
        float m2 = 0.056 + leftFlank + rightFlank + 0.032 * fbm4(vec2(az * 8.5 + 5.3, 2.7))
                 - 0.042 * exp(-sq((az - 0.10) * 3.8)) + treeLine2;
        if (rd.y < m2) {
            float slopeFolds = fbm4(vec2(az * 24.0 + rd.y * 16.0, rd.y * 54.0));
            float ravineShade = smoothstep(0.28, 0.72, sin(az * 18.0 + rd.y * 28.0 + slopeFolds * 3.5) * 0.5 + 0.5);
            float canopyFine = fbm4(vec2(az * 72.0, rd.y * 150.0));
            float ridgeSun = smoothstep(m2 - 0.018, m2, rd.y) * pow(sunDot, 2.0);
            vec3 shadowFor = vec3(0.045, 0.065, 0.105);
            vec3 litFor = vec3(0.125, 0.138, 0.108);
            vec3 forest = mix(shadowFor, litFor, sat(ravineShade * 0.52 + canopyFine * 0.48));
            forest += vec3(0.50, 0.30, 0.14) * ridgeSun * sWarm * 0.78;
            float valleyDepthHaze = smoothstep(m2, m2 - 0.09, rd.y) * 0.46;
            vec3 depthCol = mix(vec3(0.18, 0.22, 0.32), vec3(0.56, 0.44, 0.44), pow(sunDot, 2.0) * 0.55);
            forest = mix(forest, depthCol, valleyDepthHaze);
            float gorgeMist = exp(-sq((rd.y - 0.032) * 34.0)) * smoothstep(0.32, 0.76, fbm4(vec2(az * 7.5 + 0.20 * sin(t), rd.y * 28.0))) * mAmt;
            vec3 mistCol = mix(vec3(0.58, 0.55, 0.64), vec3(0.95, 0.68, 0.50) * sWarm, pow(sunDot, 1.8) * 0.65);
            vec3 col2 = mix(forest, mistCol, sat(gorgeMist * 0.76));
            sky = mix(sky, col2, 1.0 - smoothstep(m2 - 0.003, m2, rd.y));
        }

        // Near forested valley spurs and distant terraced left-valley slope with crisp depth separation.
        float spurL = (1.0 - smoothstep(-0.78, -0.02, az)) * 0.155;
        float spurR = smoothstep(0.20, 0.80, az) * 0.135;
        float treeLine3 = 0.008 * (noise2(vec2(az * 54.0 + 3.1, 6.4)) - 0.5);
        float m3 = -0.012 + spurL + spurR + 0.022 * fbm4(vec2(az * 11.0 + 1.2, 6.4)) - 0.024 * exp(-sq((az - 0.12) * 4.5)) + treeLine3;
        if (rd.y < m3) {
            float hillFold = fbm4(vec2(az * 20.0 - rd.y * 14.0, rd.y * 52.0));
            float ridgeCrest = smoothstep(0.32, 0.78, sin(az * 16.0 - rd.y * 22.0 + hillFold * 3.8) * 0.5 + 0.5);
            float fineTrees = fbm4(vec2(az * 95.0, rd.y * 210.0));
            vec3 nearFor = mix(vec3(0.024, 0.044, 0.042), vec3(0.095, 0.118, 0.064), sat(ridgeCrest * 0.55 + fineTrees * 0.45));
            // Subtle sunlit distant hillside terrace glints curving along the left mid-valley slope.
            float leftSlope = (1.0 - smoothstep(-0.55, -0.04, az)) * smoothstep(m3 - 0.12, m3 - 0.015, rd.y);
            float distStep = pow(sat(sin((rd.y * 145.0 + az * 26.0 + hillFold * 4.0) * PI)), 10.0);
            nearFor += vec3(0.24, 0.19, 0.12) * distStep * leftSlope * sWarm * 0.28;
            // Atmospheric separation haze toward the gorge floor and drifting valley mist wisps.
            float lowHaze = smoothstep(m3, m3 - 0.095, rd.y) * 0.42;
            vec3 hazeT = mix(vec3(0.22, 0.25, 0.34), vec3(0.62, 0.48, 0.44), pow(sunDot, 1.8) * 0.52);
            nearFor = mix(nearFor, hazeT, lowHaze);
            float wisp = fbm4(vec2(az * 8.5 - 0.18 * sin(t), rd.y * 26.0));
            float lowWisp = exp(-sq((rd.y + 0.008) * 26.0)) * smoothstep(0.36, 0.78, wisp) * mAmt;
            vec3 wispCol = mix(vec3(0.60, 0.56, 0.66), vec3(0.94, 0.70, 0.52) * sWarm, pow(sunDot, 1.6) * 0.60);
            sky = mix(sky, mix(nearFor, wispCol, sat(lowWisp * 0.74)), 1.0 - smoothstep(m3 - 0.003, m3, rd.y));
        }
    }
    return sky;
}

// Analytic terrace slope profile with organic contour irregularity.
float evalHillRaw(vec2 xz) {
    float warpZ = 1.75 * sin(xz.x * 0.16 + 0.5) + 0.90 * cos(xz.x * 0.31 - xz.y * 0.10);
    float warpX = 1.35 * cos(xz.y * 0.14 - 0.4) + 0.65 * sin(xz.y * 0.27 + xz.x * 0.08);
    vec2 q = xz + vec2(warpX, warpZ);

    float baseSlope = 4.95 - 0.160 * q.y + 0.010 * sq(q.x + 0.8);
    vec2 dSpur = (q - vec2(6.2, 22.0)) * vec2(0.118, 0.138);
    float spur = 3.25 * exp(-dot(dSpur, dSpur));
    float leftHill = (1.0 - smoothstep(-24.0, -3.2, q.x)) * (2.55 + 0.055 * max(0.0, q.y - 12.0));
    float backDrop = -9.5 * smoothstep(25.5, 42.0, xz.y);
    float organicEdge = 0.055 * sin(xz.x * 1.15 + xz.y * 0.85) + 0.032 * cos(xz.x * 2.4 - xz.y * 1.9);

    return baseSlope + spur + leftHill + backDrop + organicEdge;
}

// Returns vec4(height, isWater, wallSlopeMask, lvl)
vec4 evalTerrace(vec2 xz) {
    float raw = evalHillRaw(xz);
    float u = raw / STEP_H;
    float lvl = floor(u);
    float f = fract(u);

    float divCoord = (xz.x * 0.145 + xz.y * 0.075 + 0.28 * sin(xz.y * 0.18 + lvl * 1.7)) + lvl * 0.618;
    float divFrac = abs(fract(divCoord) - 0.5);
    float divRough = 0.008 * sin(xz.x * 4.5 + xz.y * 3.8);
    float divMask = 1.0 - smoothstep(0.014, 0.042 + divRough, divFrac);

    float bundRough = 0.028 * sin(xz.x * 3.4 - xz.y * 2.7) + 0.016 * cos(xz.x * 7.1 + xz.y * 5.8);
    float bundW = 0.185 + 0.024 * sin(xz.x * 0.85 + xz.y * 0.65) + bundRough;
    float waterLevel = (lvl + 1.0) * STEP_H;
    float prevWater = lvl * STEP_H;

    if (f < bundW) {
        float tWall = f / bundW;
        float rise = smoothstep(0.0, 0.54, tWall);
        float tuftBump = 0.024 * sin(xz.x * 6.2 + xz.y * 5.4) * sin(tWall * PI);
        float crown = sin(sat((tWall - 0.42) / 0.58) * PI) * 0.095 + tuftBump;
        float h = mix(prevWater, waterLevel, rise) + crown;
        float slopeMask = 1.0 - smoothstep(0.38, 0.76, tWall);
        return vec4(h, 0.0, slopeMask, lvl);
    }

    if (divMask > 0.05) {
        float hDiv = waterLevel + 0.082 * divMask;
        return vec4(hDiv, (divMask < 0.35) ? 1.0 : 0.0, 0.32 * divMask, lvl);
    }

    return vec4(waterLevel, 1.0, 0.0, lvl);
}

// Rustic Open-Sided Timber Ridge Pavilion Perched Squarely on Top of the Right Spur
float mapPavilion(vec3 p, vec3 pavC, out float matId) {
    vec3 q = p - pavC;
    float c = 0.94;
    float s = -0.34;
    q.xz = vec2(c * q.x - s * q.z, s * q.x + c * q.z);

    vec3 qp = vec3(abs(q.x) - 0.88, q.y - 0.76, abs(q.z) - 0.68);
    float dPosts = sdBox(qp, vec3(0.072, 0.80, 0.072));
    float dDeck = sdBox(q - vec3(0.0, 0.14, 0.0), vec3(1.02, 0.16, 0.82));
    float dRail = max(sdBox(q - vec3(0.0, 0.56, 0.0), vec3(0.92, 0.042, 0.72)), -sdBox(q - vec3(0.0, 0.56, 0.0), vec3(0.80, 0.12, 0.60)));
    float dWood = min(min(dPosts, dDeck), dRail);

    float roofH = 2.26 - abs(q.z) * 0.60;
    float dRoofSlab = max(max(abs(q.x) - 1.34, abs(q.z) - 1.14), max(q.y - roofH, (roofH - 0.14) - q.y));
    float dRidgeBeam = sdBox(q - vec3(0.0, 2.24, 0.0), vec3(1.38, 0.07, 0.08));
    float dRoof = min(dRoofSlab, dRidgeBeam);

    matId = (dRoof < dWood) ? 2.0 : 1.0;
    return min(dWood, dRoof);
}

// Evaluate paddy contact occlusion and mirrored foliage reflection for hillside shrubs and bamboo clumps.
vec2 evalFoliageWaterContact(vec3 hp, vec3 reflRay, float t) {
    if (hp.z > 25.0 || abs(hp.x) > 15.5) { return vec2(0.0); }
    float contactAO = 0.0;
    float reflMask = 0.0;
    for (int i = 0; i < 5; i++) {
        vec2 baseXZ;
        float hTree;
        float crownR;
        if (i == 0) { baseXZ = vec2(-8.8, 14.5); hTree = 2.65; crownR = 1.45; }
        else if (i == 1) { baseXZ = vec2(-2.6, 19.6); hTree = 2.85; crownR = 1.65; }
        else if (i == 2) { baseXZ = vec2(12.6, 18.8); hTree = 4.10; crownR = 2.05; }
        else if (i == 3) { baseXZ = vec2(9.4, 21.4); hTree = 2.20; crownR = 1.25; }
        else { baseXZ = vec2(3.6, 23.2); hTree = 1.85; crownR = 1.05; }

        vec2 dBase = hp.xz - baseXZ;
        float dist2 = dot(dBase, dBase);
        if (dist2 < crownR * crownR * 4.0) {
            contactAO = max(contactAO, exp(-dist2 / max(0.35, crownR * crownR * 0.85)));
        }

        if (reflRay.z > 0.05 && baseXZ.y > hp.z - 0.2 && abs(hp.x - baseXZ.x) < crownR * 3.2) {
            float rt = (baseXZ.y - hp.z) / reflRay.z;
            if (rt > 0.05 && rt < 11.0) {
                vec3 rp = hp + reflRay * rt;
                float dx = rp.x - baseXZ.x;
                if (abs(dx) < crownR * 1.25) {
                    float dy = rp.y - (hp.y - 0.14);
                    if (dy > -0.15 && dy < hTree * 1.15) {
                        float uH = sat(dy / max(0.5, hTree));
                        float archW = crownR * (0.45 + 0.55 * sin(pow(uH, 0.72) * PI));
                        float rEll = length(vec2(dx / max(0.25, archW), (dy - hTree * 0.48) / max(0.35, hTree * 0.56)));
                        float leafBreak = noise2(vec2(dx * 3.5 + float(i) * 5.0, dy * 3.5 + 0.2 * sin(t)));
                        float m = 1.0 - smoothstep(0.48, 1.12, rEll - (leafBreak - 0.5) * 0.45);
                        reflMask = max(reflMask, m * exp(-rt * 0.12));
                    }
                }
            }
        }
    }
    return vec2(sat(contactAO), sat(reflMask));
}

// Hillside bamboo groves and subtropical tree silhouettes.
bool traceFoliageClusters(vec3 eye, vec3 ray, float tMax, float t, vec3 sunDir, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    float fBoost = 0.55 + 0.80 * sat(foliage);
    float sWarm = 0.55 + 0.65 * sat(sunrise);
    bool hit = false;

    for (int i = 0; i < 5; i++) {
        vec2 baseXZ;
        float hTree;
        float crownR;
        if (i == 0) { baseXZ = vec2(-8.8, 14.5); hTree = 2.65; crownR = 1.45; }
        else if (i == 1) { baseXZ = vec2(-2.6, 19.6); hTree = 2.85; crownR = 1.65; }
        else if (i == 2) { baseXZ = vec2(12.6, 18.8); hTree = 4.10; crownR = 2.05; }
        else if (i == 3) { baseXZ = vec2(9.4, 21.4); hTree = 2.20; crownR = 1.25; }
        else { baseXZ = vec2(3.6, 23.2); hTree = 1.85; crownR = 1.05; }

        if (ray.z <= 0.05) { continue; }
        float tz = (baseXZ.y - eye.z) / ray.z;
        if (tz <= 4.0 || tz >= outT) { continue; }
        float baseY = evalTerrace(baseXZ).x - 0.14;
        vec3 hp = eye + ray * tz;
        float dx = hp.x - baseXZ.x;
        float dy = hp.y - baseY;
        if (abs(dx) > crownR * 1.50 || dy < -0.15 || dy > hTree * 1.25) { continue; }

        float uH = sat(dy / max(0.5, hTree));
        float sway = 0.055 * sin(t + float(i) * 1.9) * uH * uH;
        float sx = dx - sway;

        // Asymmetric multi-lobe weeping bamboo and hillside tree silhouette.
        float asym = 0.20 * sin(uH * 5.2 + float(i) * 2.1);
        float archW = crownR * (0.34 + 0.66 * sin(pow(uH, 0.66) * PI)) * (0.85 + 0.30 * sin(uH * 9.0 + float(i) * 1.7));
        float normX = (sx - asym * crownR) / max(0.24, archW);
        float normY = (dy - hTree * 0.50) / max(0.35, hTree * 0.54);
        float rEll = length(vec2(normX, normY));

        float sideSign = (sx >= 0.0) ? 1.0 : -1.0;
        vec2 leafUV = vec2(sx * 3.8 - dy * 1.35 * sideSign + float(i) * 7.1, dy * 3.2 + sx * 1.45 * sideSign);
        float fBig = fbm4(leafUV * 0.78);
        float fFine = noise2(leafUV * 4.2 + vec2(fBig * 1.5, -fBig * 1.2));
        float trunk = (1.0 - smoothstep(0.05, 0.16, abs(sx - 0.06 * sin(dy * 2.0 + float(i))))) * (1.0 - smoothstep(0.22, 0.42, uH));
        float stemFan = smoothstep(0.60, 0.90, sin((sx / (0.24 + 0.55 * uH)) * 12.0 + float(i) * 3.0)) * (1.0 - smoothstep(0.18, 0.58, uH)) * (1.0 - smoothstep(0.20, 0.58, abs(normX)));

        float canopyField = (1.06 - rEll) + (fBig - 0.48) * 0.72 + (fFine - 0.50) * 0.38;
        if (canopyField > 0.20 || stemFan > 0.55 || trunk > 0.5) {
            float sunFace = sat(-sx / max(0.4, crownR) * 0.55 + uH * 0.65 + (fFine - 0.45) * 0.45);
            float shadowCore = smoothstep(0.20, 0.72, canopyField);
            vec3 deepShade = vec3(0.012, 0.026, 0.012) * fBoost;
            vec3 midFoliage = vec3(0.042, 0.078, 0.026) * fBoost;
            vec3 sunRimCol = vec3(0.15, 0.17, 0.06) * fBoost * sWarm;
            vec3 col = mix(deepShade, midFoliage, sat(0.25 + 0.65 * fFine * (1.0 - 0.45 * shadowCore)));
            col = mix(col, sunRimCol, sat(pow(sunFace, 1.8) * 0.62));
            col = mix(col, vec3(0.028, 0.020, 0.012), trunk * (1.0 - smoothstep(0.20, 0.45, canopyField)));
            col += vec3(0.36, 0.22, 0.09) * pow(sat(1.0 - shadowCore), 1.6) * pow(sat(dot(ray, sunDir)), 2.2) * sWarm * 0.32;
            outT = tz;
            outCol = col;
            hit = true;
        }
    }
    return hit;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;

    float gSweep = (sat(glide) - 0.5) * 4.2;
    float altShift = (sat(altitude) - 0.5) * 2.2;
    vec3 eye = vec3(
        gSweep + 0.24 * sin(t),
        10.2 + altShift + 0.10 * cos(t),
        -2.2
    );
    vec3 lookAt = vec3(
        -0.5 + gSweep * 0.35,
        4.4 + altShift * 0.32,
        26.0
    );
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.96 + right * uv.x + up * uv.y);

    float sunElev = 0.165 + 0.055 * (sat(sunrise) - 0.5);
    vec3 sunDir = normalize(vec3(-0.20, sunElev, 0.962));
    float sWarm = 0.55 + 0.65 * sat(sunrise);
    float mAmt = sat(mist);
    float fBoost = 0.55 + 0.80 * sat(foliage);
    float shBoost = 0.35 + 1.05 * sat(shimmer);

    vec3 col = evalDawnSky(ray, sunDir, t, true);
    float bestT = 95.0;

    // Analytic heightfield march across Cascading Flooded Terraces
    float tm = 4.2;
    float lastT = tm;
    bool hitTer = false;
    vec4 hitInfo = vec4(0.0);
    for (int i = 0; i < 60; i++) {
        if (tm > 46.0) { break; }
        vec3 p = eye + ray * tm;
        if (p.z > 35.5 || p.y < 0.08 || (p.y > 12.5 && ray.y > 0.02)) { break; }
        vec4 ter = evalTerrace(p.xz);
        float hDiff = p.y - ter.x;
        if (hDiff <= 0.0) {
            float lo = lastT;
            float hi = tm;
            hitInfo = ter;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                vec4 tmInfo = evalTerrace(pm.xz);
                if (pm.y - tmInfo.x <= 0.0) { hi = mid; hitInfo = tmInfo; } else { lo = mid; }
            }
            bestT = hi;
            hitTer = true;
            break;
        }
        lastT = tm;
        tm += clamp(hDiff * 0.45, 0.08, 1.35);
    }

    if (hitTer) {
        vec3 hp = eye + ray * bestT;
        float isWater = hitInfo.y;
        float wallSlope = hitInfo.z;

        if (isWater > 0.5) {
            float ripAmp = (0.003 + 0.016 * sat(ripples)) * exp(-bestT * 0.025);
            vec2 adv = vec2(0.18 * cos(t), 0.22 * sin(t));
            float r1 = noise2(hp.xz * 2.2 + adv);
            float r2 = noise2(hp.xz * 6.0 - adv * 1.4);
            vec3 wn = normalize(vec3((r1 - 0.5) * ripAmp, 1.0, (r2 - 0.5) * ripAmp));

            vec3 reflRay = reflect(ray, wn);
            reflRay.y = max(0.012, reflRay.y);
            reflRay = normalize(reflRay);

            vec3 skyRefl = evalDawnSky(reflRay, sunDir, t, true);
            vec2 folRefl = evalFoliageWaterContact(hp, reflRay, t);
            skyRefl = mix(skyRefl, vec3(0.020, 0.042, 0.020) * fBoost, folRefl.y * 0.82);

            float shoreFrac = fract(evalHillRaw(hp.xz) / STEP_H);
            float shoreDark = smoothstep(0.185, 0.32, shoreFrac) * (1.0 - smoothstep(0.86, 1.0, shoreFrac));
            float riceTuft = smoothstep(0.62, 0.88, noise2(hp.xz * 14.5)) * (1.0 - smoothstep(0.22, 0.56, shoreFrac)) * (1.0 - smoothstep(9.0, 26.0, bestT));
            vec3 mudWater = mix(vec3(0.028, 0.036, 0.034), vec3(0.068, 0.078, 0.072), noise2(hp.xz * 3.2));
            mudWater = mix(mudWater, vec3(0.042, 0.078, 0.024) * fBoost, riceTuft * 0.72);
            mudWater *= (1.0 - 0.52 * folRefl.x);

            float fres = mix(0.28, 0.94, pow(1.0 - sat(dot(wn, -ray)), 2.3)) * (0.60 + 0.40 * shoreDark) * (1.0 - 0.48 * riceTuft) * (1.0 - 0.62 * folRefl.x);
            col = mix(mudWater, skyRefl * (0.90 + 0.16 * shBoost), fres);

            float spec = pow(sat(dot(reflRay, sunDir)), 48.0) * 0.78 + pow(sat(dot(reflRay, sunDir)), 175.0) * 1.75;
            col += vec3(1.30, 0.80, 0.36) * spec * sWarm * shBoost * shoreDark * (1.0 - folRefl.y) * (1.0 - 0.7 * folRefl.x);
        } else {
            // Rough grassy earthen terrace bund with weathered clay slopes and sunlit grass tufts.
            float eps = 0.06;
            float hL = evalTerrace(hp.xz - vec2(eps, 0.0)).x;
            float hR = evalTerrace(hp.xz + vec2(eps, 0.0)).x;
            float hD = evalTerrace(hp.xz - vec2(0.0, eps)).x;
            float hU = evalTerrace(hp.xz + vec2(0.0, eps)).x;
            vec3 n = normalize(vec3(hL - hR, 2.0 * eps, hD - hU));

            float gTex = fbm4(hp.xz * 3.4);
            float tuft = noise2(hp.xz * 18.0);
            float clod = noise2(hp.xz * 9.5 + vec2(gTex * 1.8, -gTex * 1.4));
            n = normalize(n + vec3((tuft - 0.5) * 0.34, 0.0, (clod - 0.5) * 0.34));

            vec3 wetMud = mix(vec3(0.078, 0.060, 0.040), vec3(0.145, 0.112, 0.074), clod * 0.65 + gTex * 0.35);
            vec3 mossGrass = mix(vec3(0.048, 0.095, 0.024), vec3(0.165, 0.215, 0.055), sat(gTex * 0.55 + tuft * 0.55)) * fBoost;
            vec3 dryBlade = vec3(0.22, 0.18, 0.075) * smoothstep(0.68, 0.90, tuft) * (1.0 - wallSlope * 0.6);
            float earthMix = sat(wallSlope * 0.58 + (1.0 - n.y) * 0.45 + (clod - 0.5) * 0.35);
            vec3 albedo = mix(mossGrass + dryBlade * 0.45, wetMud, earthMix);

            vec2 folAO = evalFoliageWaterContact(hp, vec3(0.0, 1.0, 0.0), t);
            albedo *= (1.0 - 0.48 * folAO.x);

            float ndlSun = sat(dot(n, sunDir));
            float skyDiff = 0.38 + 0.62 * sat(n.y * 0.5 + 0.5);
            vec3 amb = mix(vec3(0.18, 0.21, 0.28), vec3(0.42, 0.32, 0.26), 0.48) * skyDiff;
            vec3 sunLit = vec3(1.38, 0.88, 0.46) * (ndlSun * 0.95 + 0.22 * sat(n.y)) * sWarm;
            float rim = pow(1.0 - sat(dot(n, -ray)), 2.8) * smoothstep(-0.1, 0.8, dot(ray, sunDir) + 0.35);
            col = albedo * (amb + sunLit) + vec3(0.56, 0.38, 0.18) * rim * sWarm * 0.28;
        }
    }

    // Rustic Open-Sided Timber Ridge Pavilion perched squarely on top of the right-center spur.
    vec2 pavXZ = vec2(6.0, 22.0);
    float pavBaseY = evalTerrace(pavXZ).x - 0.06;
    vec3 pavC = vec3(pavXZ.x, pavBaseY, pavXZ.y);
    vec3 ocP = eye - (pavC + vec3(0.0, 1.10, 0.0));
    float bP = dot(ocP, ray);
    float cP = dot(ocP, ocP) - 2.35 * 2.35;
    float dP = bP * bP - cP;
    if (dP > 0.0) {
        float sqD = sqrt(dP);
        float t0 = max(1.0, -bP - sqD);
        float t1 = min(bestT, -bP + sqD);
        if (t0 < t1) {
            float tp = t0;
            for (int i = 0; i < 24; i++) {
                if (tp >= t1) { break; }
                vec3 p = eye + ray * tp;
                float mId;
                float dp = mapPavilion(p, pavC, mId);
                if (dp < 0.012) {
                    float e = 0.01;
                    float dm;
                    float dx = mapPavilion(p + vec3(e, 0.0, 0.0), pavC, dm) - dp;
                    float dy = mapPavilion(p + vec3(0.0, e, 0.0), pavC, dm) - dp;
                    float dz = mapPavilion(p + vec3(0.0, 0.0, e), pavC, dm) - dp;
                    vec3 n = normalize(vec3(dx, dy, dz) + vec3(1e-6));
                    vec3 matCol = (mId > 1.5) ? vec3(0.044, 0.046, 0.056) : vec3(0.078, 0.052, 0.032);
                    float ndl = sat(dot(n, sunDir));
                    float fres = pow(1.0 - sat(dot(n, -ray)), 3.0);
                    col = matCol * (vec3(0.20, 0.20, 0.26) + vec3(1.15, 0.74, 0.38) * ndl * sWarm)
                        + vec3(0.68, 0.44, 0.22) * fres * sWarm * 0.26;
                    bestT = tp;
                    break;
                }
                tp += max(0.02, dp * 0.85);
            }
        }
    }

    // Dense Dark-Emerald Weeping Bamboo Groves & Hillside Trees.
    float folT;
    vec3 folCol;
    if (traceFoliageClusters(eye, ray, bestT, t, sunDir, folT, folCol)) {
        bestT = folT;
        col = folCol;
    }

    // Delicate Localized Drifting Gorge Mist Ribbons
    if (mAmt > 0.01) {
        float distFog = (1.0 - exp(-max(0.0, min(bestT, 44.0) - 24.0) * (0.008 + 0.012 * mAmt))) * step(bestT, 55.0);
        vec3 hazeCol = mix(vec3(0.36, 0.32, 0.42), vec3(0.76, 0.50, 0.36) * sWarm, pow(sat(dot(ray, sunDir)), 1.8) * 0.62);
        col = mix(col, hazeCol, distFog * 0.36);

        if (ray.z > 0.15) {
            float mz = 28.5;
            float mt = (mz - eye.z) / ray.z;
            if (mt > 8.0 && mt < bestT) {
                vec3 mp = eye + ray * mt;
                float wisp = fbm4(vec2(mp.x * 0.22 + 0.24 * sin(t), mp.y * 0.72 - 0.12 * cos(t)));
                float vEnv = exp(-sq((mp.y - 3.0) * 1.15)) * smoothstep(0.46, 0.84, wisp);
                float gorgeMask = exp(-sq((mp.x + 2.4) * 0.16));
                float mistAlpha = sat(vEnv * gorgeMask * mAmt * 0.42);
                vec3 mistCol = mix(vec3(0.58, 0.54, 0.64), vec3(0.92, 0.68, 0.50) * sWarm, pow(sat(dot(ray, sunDir)), 1.6) * 0.60);
                col = mix(col, mistCol, mistAlpha);
            }
        }
    }

    if (shBoost > 0.36) {
        vec2 mUV = uv * 24.0 + vec2(0.18 * sin(t), 0.14 * cos(t));
        vec2 mC = floor(mUV);
        vec2 mF = fract(mUV) - vec2(0.5);
        float mH = hash21(mC + vec2(19.0, 41.0));
        if (mH > 0.91) {
            vec2 j = (vec2(hash21(mC + 3.1), hash21(mC + 8.9)) - 0.5) * 0.65;
            float mote = exp(-dot(mF - j, mF - j) * 680.0) * (0.5 + 0.5 * sin(2.0 * t + mH * 30.0));
            col += vec3(1.25, 0.88, 0.48) * mote * sat(shimmer) * 0.32;
        }
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

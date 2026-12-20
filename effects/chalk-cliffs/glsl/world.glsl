#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float surf;
uniform float sunlight;
uniform float chalk;
uniform float turf;
uniform float warmth;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 36.0;
const float BAY_Z = 36.0;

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

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

// Coastal headland curve along the right-hand Normandy chalk escarpment
float cliffBaseX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 3.85 + 0.92 * sin(a + 0.35) + 0.38 * cos(2.0 * a - 0.5);
}

// C1-continuous asymmetric stepped chalk bedding ledges (smooth across periods with broken weathered fractures)
float chalkStrataDisp(vec3 p, float pzLin, float crag) {
    float bedPh = p.y * 2.75 + crag * 1.45 + 0.52 * sin(pzLin * (TAU / 18.0) + p.x * 0.25);
    float asym = 0.55 * sin(bedPh) + 0.20 * sin(2.0 * bedPh - 0.55) + 0.08 * sin(3.0 * bedPh - 1.1);
    float chip = 0.52 + 0.48 * sin(pzLin * (TAU / 6.0) + p.y * 1.8 + p.x * 1.1);
    return asym * 0.082 * chip;
}

// Fast analytic cliff + arch SDF for lightweight directional sun shadows
float mapChalkShadow(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float cx = cliffBaseX(pzLin);

    float pil1 = smoothstep(0.14, 0.86, abs(fract(pzLin * (4.0 / PERIOD_Z) + 0.14 * sin(a * 2.0)) - 0.5) * 2.0);
    float buttress = (pil1 - 0.5) * 0.82 + 0.26 * sin(a * 3.0 - 0.7);
    float bzFiss = wrapMod(pzLin + 4.2, BAY_Z) - 0.5 * BAY_Z;
    float fissure = 1.48 * exp(-sq(bzFiss * 0.68)) * smoothstep(-0.2, 3.2, p.y);
    float wallX = cx + buttress + fissure - 0.08 * max(0.0, p.y - 1.2);
    float inland = max(0.0, p.x - cx);
    float topSlope = 5.35 + 1.95 * (1.0 - exp(-inland * 0.48)) + 0.52 * sin(a + p.x * 0.18);
    float dMain = max(wallX - p.x, p.y - topSlope);

    // Single signature Etretat-style asymmetric sea arch per 36m period (tilted weathered crest & rounded wave-cut foot)
    float bz = wrapMod(pzLin - 25.5, PERIOD_Z) - 0.5 * PERIOD_Z;
    float dArch = 20.0;
    if (abs(bz) < 7.8 && p.x > -8.6 && p.x < cx + 3.2 && p.y < 9.0) {
        float crestTilt = 0.24 * (p.x - (cx - 2.6)) - 0.28 * sin(bz * 0.45);
        float archH = 5.45 + crestTilt;
        float footUndercut = 0.36 * (1.0 - smoothstep(-0.2, 1.35, p.y));
        float spanX = 3.15 - footUndercut;
        vec3 aq = vec3(p.x - (cx - 2.95) + 0.16 * max(0.0, 4.4 - p.y), p.y - (archH * 0.5 - 0.35), bz);
        float dButt = sdBox(aq, vec3(spanX, archH * 0.5 + 0.48, 1.26 + 0.24 * (1.0 - sat(p.y / 5.4)))) - 0.38;
        float archNarrow = 1.0 - 0.18 * smoothstep(0.9, 3.0, p.y);
        vec2 holeUV = vec2((p.x - (cx - 3.05)) / (1.32 * archNarrow), (p.y - 0.58) / 2.48);
        float dHole = (length(holeUV) - 1.0) * 1.18;
        dArch = max(dButt, -dHole);
    }
    return min(dMain, dArch);
}

float traceChalkShadow(vec3 ro, vec3 sunDir, float zScroll) {
    float res = 1.0;
    float t = 0.34;
    for (int i = 0; i < 5; i++) {
        float d = mapChalkShadow(ro + sunDir * t, zScroll);
        res = min(res, 4.4 * d / t);
        if (res < 0.05 || t > 9.0) { break; }
        t += clamp(d * 0.92, 0.40, 2.05);
    }
    return mix(0.28, 1.0, sat(res));
}

// Sculpted layered Normandy chalk cliffs with cleaved pilasters, carved sea arches, Etretat needle stack, and grounded talus cove
// matId: 1 = layered white chalk & flint cliff, 2 = grounded chalk & mossy talus boulders, 3 = shingle beach cove
vec2 mapChalk(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float cx = cliffBaseX(pzLin);

    // Blocky cleaved chalk pilasters, recessed fissure gully, and stepped irregular bedding ledges
    float pil1 = smoothstep(0.14, 0.86, abs(fract(pzLin * (4.0 / PERIOD_Z) + 0.14 * sin(a * 2.0)) - 0.5) * 2.0);
    float pil2 = abs(fract(pzLin * (7.0 / PERIOD_Z) + 0.42) - 0.5) * 2.0;
    float buttress = (pil1 - 0.5) * 0.82 + (pil2 - 0.5) * 0.32 + 0.26 * sin(a * 3.0 - 0.7);
    float bzFiss = wrapMod(pzLin + 4.2, BAY_Z) - 0.5 * BAY_Z;
    float fissure = 1.48 * exp(-sq(bzFiss * 0.68)) * smoothstep(-0.2, 3.2, p.y);
    float crag = 0.0;
    if (p.x > cx - 6.8 || abs(wrapMod(pzLin - 25.5, PERIOD_Z) - 0.5 * PERIOD_Z) < 8.6) {
        crag = (fbm3Z(vec2(p.y * 0.48 + p.x * 0.22, pzLin * 0.5), 18.0) - 0.5) * 0.86;
    }
    float strata = chalkStrataDisp(p, pzLin, crag);
    float wallX = cx + buttress + fissure + crag + strata - 0.08 * max(0.0, p.y - 1.2);
    float inland = max(0.0, p.x - cx);
    float crestRoll = 1.95 * (1.0 - exp(-inland * 0.48)) - 0.12 * max(0.0, inland - 4.2);
    float topSlope = 5.35 + crestRoll + 0.52 * sin(a + p.x * 0.18) + 0.28 * cos(2.0 * a - p.x * 0.24) - 0.32 * exp(-sq(bzFiss * 0.58));
    float dMainCliff = max(wallX - p.x, p.y - topSlope);

    // Narrow pebble shingle cove shelf with shore variation & broad low rounded chalk/moss talus boulder aprons
    float coveW = 2.05 + 0.52 * sin(a * 2.0 + 0.9) + 0.30 * cos(a * 3.0 - 0.4);
    float shoreT = smoothstep(cx - coveW - 1.30, cx + 0.45, p.x);
    float beachH = mix(-4.2, 0.54, shoreT) + (noise2Z(vec2(p.x * 2.8, pzLin * 2.5), 90.0) - 0.5) * 0.12;
    float talusZone = smoothstep(cx - coveW - 0.55, cx - 1.15, p.x) * (1.0 - smoothstep(cx - 0.10, cx + 0.70, p.x));
    float talusMound = 0.0;
    if (p.y < 1.25 && talusZone > 0.01) {
        float tA = noise2Z(vec2(p.x * 0.95, pzLin * 1.0), 36.0);
        float tB = noise2Z(vec2(p.x * 2.15 + 2.1, pzLin * 2.0), 72.0);
        float dome = smoothstep(0.36, 0.72, tA * 0.56 + tB * 0.44);
        // Flatten broad boulder domes smoothly so rubble reads as heavy tumbled chalk slabs, never spikes
        talusMound = (0.34 * dome * (1.55 - 0.55 * dome)) * talusZone;
    }
    float dCove = (p.y - (beachH + talusMound)) * 0.88;
    float coveMat = (talusMound > 0.10) ? 2.0 : 3.0;

    // Single signature Etretat-style weathered asymmetric chalk arch per 36m period framing open sea water
    float bz = wrapMod(pzLin - 25.5, PERIOD_Z) - 0.5 * PERIOD_Z;
    float dArch = 20.0;
    if (abs(bz) < 8.6 && p.x > -9.2 && p.x < cx + 3.4 && p.y < 9.4) {
        float browWeather = (fbm3Z(vec2(p.x * 1.35 - p.y * 0.45, pzLin * 1.0), 36.0) - 0.5) * 0.52 * smoothstep(2.4, 5.2, p.y);
        float crestTilt = 0.24 * (p.x - (cx - 2.6)) - 0.28 * sin(bz * 0.45) + 0.26 * sin(p.x * 0.72);
        float archH = 5.45 + crestTilt + browWeather * 0.65;
        float footUndercut = 0.36 * (1.0 - smoothstep(-0.2, 1.35, p.y));
        float archCrag = (fbm3Z(vec2(p.x * 0.75 + p.y * 0.45, pzLin * 0.5), 18.0) - 0.5) * 0.58 + browWeather * 0.36;
        float spanX = 3.15 - footUndercut;
        vec3 aq = vec3(p.x - (cx - 2.95) + 0.16 * max(0.0, 4.4 - p.y), p.y - (archH * 0.5 - 0.35), bz);
        float dButtress = sdBox(aq, vec3(spanX, archH * 0.5 + 0.48, 1.26 + 0.24 * (1.0 - sat(p.y / 5.4)))) - 0.38 - crag * 0.44 - archCrag - strata * 0.95;
        float archNarrow = 1.0 - 0.18 * smoothstep(0.9, 3.0, p.y);
        vec2 holeUV = vec2((p.x - (cx - 3.05) + crag * 0.20) / (1.32 * archNarrow), (p.y - 0.58 - archCrag * 0.10) / 2.48);
        float dHole = (length(holeUV) - 1.0) * 1.18;
        dButtress = max(dButtress, -dHole);
        dArch = dButtress;
    }

    float dRock = smin(dMainCliff, dArch, 0.58);

    // Single asymmetric offshore Etretat Aiguille needle pinnacle offset seaward & staggered from the arch
    float bzN = wrapMod(pzLin - 32.0, PERIOD_Z) - 0.5 * PERIOD_Z;
    if (abs(bzN) < 4.4 && p.x < cx - 4.0 && p.y < 7.2) {
        float hFrac = sat((p.y + 0.5) / 6.2);
        float nRadX = max(0.09, 1.48 * (1.0 - 0.88 * pow(max(1e-4, hFrac), 0.85)));
        float nRadZ = max(0.08, 1.12 * (1.0 - 0.85 * pow(max(1e-4, hFrac), 0.92)));
        float nCrag = (fbm3Z(vec2(p.y * 0.85 + p.x * 0.55, pzLin * 0.5), 18.0) - 0.5) * 0.40;
        // Asymmetric wind-carved lean and rounded wave-worn shoulder
        float leanX = -0.18 * p.y + 0.24 * sin(p.y * 0.95);
        float leanZ = 0.12 * p.y - 0.16 * cos(p.y * 0.85);
        vec3 nq = vec3(p.x - (cx - 7.35) + leanX, p.y - 2.55, bzN + leanZ);
        float dNeedle = sdBox(nq, vec3(nRadX, 3.05, nRadZ)) - 0.24 - nCrag - strata * 0.78;
        dRock = min(dRock, dNeedle);
    }

    dRock *= 0.76;
    vec2 best = vec2(dRock, 1.0);
    if (dCove < best.x) {
        best = vec2(dCove, coveMat);
    }
    return best;
}

// Golden-hour Normandy coastal sky with Henyey-Greenstein haze and sun-marched backlit cumulus puffs
vec3 evalNormandySky(vec3 rd, vec3 sunDir, bool inRefl) {
    float sunAmt = 0.55 + 0.65 * sat(sunlight);
    float up = sat(rd.y);
    float sunCos = dot(rd, sunDir);
    float sunDot = sat(sunCos);

    // Anisotropic coastal Mie forward scatter near the low Channel sun
    float g = 0.62;
    float hg = (1.0 - g * g) / (4.0 * PI * pow(max(0.08, 1.0 + g * g - 2.0 * g * sunCos), 1.5));
    float mieGlow = sat(hg * 0.28) * exp(-up * 4.5);

    vec3 zenBlue = vec3(0.055, 0.175, 0.39);
    vec3 midBlue = vec3(0.21, 0.38, 0.56);
    vec3 horGold = mix(vec3(0.52, 0.58, 0.60), vec3(0.84, 0.68, 0.46) * sunAmt, sat(pow(max(1e-4, sunDot), 1.25) * 0.85 + 0.18));
    vec3 sky = mix(horGold, midBlue, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenBlue, smoothstep(0.18, 0.66, up));
    sky += vec3(0.88, 0.70, 0.44) * (pow(max(1e-4, sunDot), 10.0) * 0.20 + mieGlow * 0.28) * sunAmt;

    // Volumetric sculpted golden-hour cumulus puffs with sun-marched self-shadowing & peach-gold rims
    if (rd.y > 0.012 && !inRefl) {
        vec2 cUV = rd.xz / (rd.y + 0.14);
        vec2 sunStep = normalize(sunDir.xz + vec2(1e-4)) * 0.28;

        // Soft upper wispy coastal veil
        float veilN = fbm4(cUV * vec2(0.32, 0.48) + vec2(4.2, -1.5));
        float veil = smoothstep(0.56, 0.86, veilN) * smoothstep(0.04, 0.22, up) * (1.0 - smoothstep(0.42, 0.78, up));
        sky = mix(sky, mix(vec3(0.54, 0.60, 0.68), vec3(0.94, 0.80, 0.60) * sunAmt, sat(sunDot * 0.7 + 0.25)), veil * 0.24);

        // Distinct puffy cumulus bank with directional sun-side optical depth
        float c1 = fbm4(cUV * vec2(0.76, 0.88) + vec2(2.3, 0.8));
        float c2 = fbm4(cUV * vec2(2.05, 2.25) + vec2(c1 * 1.15, -0.7));
        float dens = smoothstep(0.49, 0.74, c1 * 0.56 + c2 * 0.44);

        float c1S = fbm4((cUV + sunStep) * vec2(0.76, 0.88) + vec2(2.3, 0.8));
        float c2S = fbm4((cUV + sunStep) * vec2(2.05, 2.25) + vec2(c1S * 1.15, -0.7));
        float sunOccl = smoothstep(0.47, 0.76, c1S * 0.56 + c2S * 0.44);
        float directLit = exp(-sunOccl * 2.45);
        float rim = (1.0 - smoothstep(0.14, 0.68, dens)) * (0.35 + 0.65 * pow(max(1e-4, sunDot), 1.5));

        float bandFade = smoothstep(0.015, 0.075, up) * (1.0 - smoothstep(0.34, 0.66, up));
        float alpha = sat(dens * bandFade * 0.92);

        vec3 clShadow = vec3(0.24, 0.27, 0.37);
        vec3 clMid = vec3(0.62, 0.58, 0.56) * (0.75 + 0.25 * sunAmt);
        vec3 clLit = vec3(1.02, 0.86, 0.62) * sunAmt;
        vec3 clCol = mix(clShadow, clMid, sat(0.20 + 0.80 * directLit));
        clCol = mix(clCol, clLit, sat(directLit * (0.48 + 0.52 * sunDot) + rim * 0.62));
        clCol += vec3(0.95, 0.74, 0.44) * mieGlow * (0.30 + 0.70 * (1.0 - dens)) * sunAmt * 0.48;
        sky = mix(sky, clCol, alpha);
    }

    // Far open English Channel sea horizon below rd.y = 0
    if (rd.y < 0.004) {
        float seaT = 1.0 - smoothstep(-0.06, 0.004, rd.y);
        vec3 farSea = mix(vec3(0.09, 0.22, 0.24), vec3(0.34, 0.42, 0.42) + vec3(0.34, 0.26, 0.14) * pow(max(1e-4, sunDot), 2.4) * sunAmt, exp(-seaT * 3.2));
        sky = mix(sky, farSea, seaT);
    }
    return sky;
}

// Smooth trochoidal Channel swells rolling diagonally shoreward (C-infinity smooth crests, exact PERIOD_Z wrap)
float atlanticWaveH(vec2 xz, float zScroll, float t) {
    float pzLin = xz.y + zScroll;
    float sAmp = 0.42 + 0.72 * sat(surf);
    float ph1 = xz.x * 0.95 + pzLin * (2.0 * TAU / PERIOD_Z) - t * 2.0;
    float ph2 = xz.x * 1.65 - pzLin * (3.0 * TAU / PERIOD_Z) - t * 3.0 + 1.1;
    float ph3 = xz.x * 2.75 + pzLin * (5.0 * TAU / PERIOD_Z) - t * 2.0 + 2.3;
    float swell1 = sin(ph1 + 0.34 * sin(ph1));
    float swell2 = sin(ph2 + 0.24 * sin(ph2));
    float swell3 = cos(ph3);
    float chop = (noise2Z(vec2(xz.x * 2.4 + 0.24 * sin(t), pzLin * 2.0), 72.0) - 0.5) * 0.14;
    return -0.18 + sAmp * (0.145 * swell1 + 0.062 * swell2 + 0.032 * swell3 + chop);
}

float traceOcean(vec3 eye, vec3 ray, float maxDist, float zScroll, float t) {
    if (ray.y > 0.06) { return maxDist; }
    float tm = 0.45;
    float lastT = tm;
    for (int i = 0; i < 20; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        float h = atlanticWaveH(p.xz, zScroll, t);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 2; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= atlanticWaveH(pm.xz, zScroll, t)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.14, (p.y - h) * 0.72 + 0.068 * tm);
    }
    return maxDist;
}

// Shade matte powdery chalk strata, dark nodular flint seams, slick wet tidal rock, coastal turf, and shingle cobbles
vec3 shadeChalk(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float cBoost = 0.65 + 0.55 * sat(chalk);
    float tBoost = 0.50 + 0.80 * sat(turf);
    float sunAmt = 0.55 + 0.65 * sat(sunlight);

    float tex = fbm3Z(vec2(p.y * 1.45 + p.x * 0.85, pzLin * 1.0), 36.0);
    float fine = noise2Z(vec2(p.y * 9.5 + p.x * 5.2, pzLin * 5.0), 180.0);
    float micro = noise2Z(vec2(p.y * 24.0 + p.x * 14.0, pzLin * 12.0), 432.0);

    float crisp = fbm3Z(vec2(p.y * 4.6 + p.x * 3.2, pzLin * 3.0), 108.0);
    vec3 n = normalize(nIn + vec3((fine - 0.5) * 0.50 + (micro - 0.5) * 0.30 + (crisp - 0.5) * 0.28, (tex - 0.5) * 0.30 + (crisp - 0.5) * 0.24, (fine - 0.5) * 0.50 + (micro - 0.5) * 0.28));
    vec3 albedo;
    float roughness = 0.90;
    float cavityAO = 1.0;

    if (matId < 1.5) {
        // Fine irregular horizontal sedimentary chalk bedding & weathered flint traces (continuous granular warp, no blocky grid squares)
        float dip = 0.14 * sin(pzLin * (TAU / PERIOD_Z)) + 0.06 * cos(p.x * 0.35 + pzLin * (TAU / PERIOD_Z));
        float granWarp = (tex - 0.5) * 0.14 + (fine - 0.5) * 0.075 + (crisp - 0.5) * 0.055;
        float yBed = p.y + dip + granWarp;
        float yStrat = yBed + 0.22 * sin(yBed * 0.88 + 0.4) + 0.11 * cos(yBed * 2.15 - 0.7);
        float seamWaveA = sin(yStrat * 7.4 + 0.65 * sin(yStrat * 2.7 + dip * 2.0));
        float seamWaveB = sin(yStrat * 13.6 + 1.5 - 0.50 * cos(yStrat * 3.4));
        float bedBreakA = smoothstep(0.30, 0.78, fbm3Z(vec2(p.x * 0.85 + yStrat * 0.42, pzLin * 0.75), 27.0));
        float bedBreakB = smoothstep(0.36, 0.82, noise2Z(vec2(p.x * 2.6 - yStrat * 0.85, pzLin * 2.0), 72.0));
        float noduleN = noise2Z(vec2(p.x * 6.4 + (fine - 0.5) * 1.4, pzLin * 4.5 + yStrat * 1.8), 162.0);
        // Very fine broken horizontal flint traces (~1/3 darkness) with subtle pale upper chalk lip & mild lower crevice AO
        float flintLineA = smoothstep(0.86, 0.985, seamWaveA) * bedBreakA;
        float flintLineB = smoothstep(0.90, 0.992, seamWaveB) * bedBreakB * 0.65;
        float flintBand = sat((flintLineA + flintLineB) * (0.35 + 0.65 * smoothstep(0.34, 0.78, noduleN)));
        float yLip = yStrat - 0.055;
        float upperLip = smoothstep(0.78, 0.96, sin(yLip * 7.4 + 0.65 * sin(yLip * 2.7 + dip * 2.0))) * (1.0 - flintBand) * bedBreakA;
        float yUnder = yStrat + 0.055;
        float underOccl = smoothstep(0.78, 0.96, sin(yUnder * 7.4 + 0.65 * sin(yUnder * 2.7 + dip * 2.0))) * bedBreakA;
        float bedWave = sin(yStrat * 1.85 + 0.55 * sin(yStrat * 0.85)) + 0.38 * sin(yStrat * 4.3 + 1.1);
        float ledgeLip = smoothstep(0.90, 1.42, -bedWave) * (0.25 + 0.75 * bedBreakA);
        float marlSeam = ledgeLip * smoothstep(0.36, 0.78, noise2Z(vec2(p.x * 2.4, pzLin * 1.5), 54.0));

        float blockFrac = fbm3Z(vec2(p.x * 1.65, pzLin * 1.5), 54.0);
        float vertCrack = abs(blockFrac * 2.0 - 1.0);
        float crackAO = smoothstep(0.08, 0.48, vertCrack);
        float bzFiss = wrapMod(pzLin + 4.2, BAY_Z) - 0.5 * BAY_Z;
        float inFissure = exp(-sq(bzFiss * 0.58));
        cavityAO = mix(0.82, 1.0, crackAO) * (1.0 - flintBand * 0.22 - underOccl * 0.14 - marlSeam * 0.14) * (1.0 - inFissure * 0.14);

        float ledgeSlope = (upperLip * 0.26 - flintBand * 0.22 - ledgeLip * 0.12) * (0.45 + 0.55 * bedBreakA);
        n = normalize(n + vec3((blockFrac - 0.5) * 0.12, ledgeSlope * (1.0 - abs(nIn.y)), (blockFrac - 0.5) * 0.10));

        float dripStreak = fbm3Z(vec2(p.x * 2.4 + tex * 0.8, pzLin * 2.0), 72.0);
        float ochreStain = smoothstep(0.44, 0.84, dripStreak) * (0.26 * smoothstep(0.35, 4.8, p.y) + 0.54 * inFissure) * (0.45 + 0.55 * (1.0 - crackAO));
        float screeWash = (1.0 - smoothstep(0.45, 2.25, p.y)) * smoothstep(0.28, 0.74, fine * 0.55 + tex * 0.45);
        vec3 chalkBright = vec3(0.85, 0.81, 0.72) * cBoost;
        vec3 chalkLip = vec3(0.93, 0.89, 0.80) * cBoost;
        vec3 chalkCream = vec3(0.56, 0.53, 0.47) * cBoost;
        vec3 chalkOchre = vec3(0.64, 0.36, 0.13);
        vec3 chalkScree = vec3(0.46, 0.36, 0.24);
        vec3 flintDark = vec3(0.24, 0.25, 0.26);

        albedo = mix(chalkCream, chalkBright, sat(0.38 + 0.38 * fine + 0.24 * micro));
        albedo = mix(albedo, chalkLip, upperLip * 0.38);
        albedo = mix(albedo, chalkScree, screeWash * 0.32);
        albedo = mix(albedo, chalkOchre, sat(ochreStain * 0.44));
        albedo = mix(albedo, flintDark, sat(flintBand * 0.42 + marlSeam * 0.18));
        roughness = mix(0.94, 0.62, flintBand * 0.55);

        // Glossy dark wet tidal algae skirt + selective damp seepage darkening in lower pockets & crevices
        float tideDark = 1.0 - smoothstep(-0.15, 0.58, p.y);
        float wetSeep = smoothstep(0.52, 0.84, dripStreak * 0.65 + (1.0 - crackAO) * 0.35) * (1.0 - smoothstep(0.45, 2.55, p.y)) * (0.40 + 0.60 * (inFissure + marlSeam));
        albedo *= mix(1.0, 0.56, sat(wetSeep * 0.85));
        roughness = mix(roughness, 0.32, sat(wetSeep * 0.75));
        albedo = mix(albedo, vec3(0.052, 0.068, 0.038), tideDark * 0.84);
        roughness = mix(roughness, 0.16, tideDark * 0.88);

        // Wind-combed Normandy coastal downland grass crowning the cliff rim with chalk-loam edge lip
        float grassMask = smoothstep(0.44, 0.76, nIn.y) * smoothstep(3.2, 5.1, p.y);
        float loamEdge = smoothstep(0.30, 0.52, nIn.y) * (1.0 - smoothstep(0.52, 0.76, nIn.y)) * smoothstep(3.1, 5.0, p.y);
        float bladeComb = noise2Z(vec2(p.x * 12.0 + tex * 3.0, pzLin * 6.0), 216.0);
        vec3 grassCol = mix(vec3(0.072, 0.14, 0.026), vec3(0.28, 0.34, 0.062), sat(tex * 0.45 + bladeComb * 0.55)) * tBoost;
        albedo = mix(albedo, vec3(0.28, 0.21, 0.12), loamEdge * 0.65);
        albedo = mix(albedo, grassCol, grassMask * 0.94);
        roughness = mix(roughness, 0.80, grassMask);
    } else if (matId < 2.5) {
        // Fallen chalk talus blocks with powdery sunlit pale crowns, olive-moss tidal shoulders, and wet dark bases
        vec3 chalkB = mix(vec3(0.52, 0.49, 0.43), vec3(0.80, 0.76, 0.67), sat(0.32 + 0.44 * fine + 0.24 * micro)) * cBoost;
        float mossPatch = smoothstep(0.42, 0.78, tex * 0.62 + fine * 0.38) * smoothstep(0.20, 0.78, nIn.y) * (1.0 - smoothstep(0.45, 0.95, p.y));
        albedo = mix(chalkB, vec3(0.11, 0.20, 0.038) * tBoost, mossPatch * 0.78);
        float wetBase = 1.0 - smoothstep(-0.08, 0.34, p.y);
        albedo = mix(albedo, vec3(0.07, 0.09, 0.055), wetBase * 0.70);
        cavityAO = mix(0.68, 1.0, smoothstep(-0.18, 0.35, p.y));
        roughness = mix(0.88, 0.20, wetBase * 0.85);
    } else {
        // Organic irregular chalk shingle gravel with damp tide darkening
        float pebA = noise2Z(vec2(p.x * 7.5 + tex * 2.2, pzLin * 7.0 - tex * 1.8), 252.0);
        float pebB = noise2Z(vec2(p.x * 19.0 - pebA * 2.4, pzLin * 18.0 + pebA * 2.0), 648.0);
        float stoneR = smoothstep(0.28, 0.78, pebA * 0.54 + pebB * 0.46);
        vec3 pebCol = mix(vec3(0.20, 0.19, 0.17), vec3(0.66, 0.62, 0.54), stoneR);
        albedo = pebCol * (0.76 + 0.30 * micro);
        float moss = smoothstep(0.46, 0.78, tex) * smoothstep(0.08, 0.46, p.y);
        albedo = mix(albedo, vec3(0.11, 0.19, 0.036) * tBoost, moss * 0.54);
        float wetShingle = 1.0 - smoothstep(-0.04, 0.30, p.y);
        albedo *= mix(1.0, 0.50, wetShingle);
        roughness = mix(0.78, 0.18, wetShingle);
    }

    // Directional golden-hour cast shadow from cliff pilasters and sea arch (only traced on lit cliff/talus pixels)
    float rawNdl = dot(n, sunDir);
    float ndl = sat(rawNdl);
    float sunVis = (matId < 2.5 && rawNdl > 0.04 && p.z < 34.0) ? traceChalkShadow(p + nIn * 0.10, sunDir, zScroll) : 1.0;
    float wrapDiff = sat((rawNdl + 0.18 * roughness) / (1.0 + 0.18 * roughness));
    vec3 skyAmb = mix(vec3(0.14, 0.22, 0.32), vec3(0.30, 0.38, 0.48), sat(n.y * 0.5 + 0.5)) * cavityAO;
    vec3 sunLit = vec3(1.18, 0.90, 0.57) * mix(ndl, wrapDiff, 0.45 * roughness) * sunAmt * sunVis * (0.65 + 0.35 * cavityAO);
    float chalkBounce = smoothstep(0.0, 2.6, p.y) * sat(-n.y * 0.5 + 0.5) * 0.20;

    vec3 hVec = normalize(sunDir - ray);
    float specPow = mix(56.0, 8.0, roughness);
    float specAmt = (1.0 - roughness) * (1.0 - roughness) * 0.75;
    float spec = pow(max(1e-4, sat(dot(n, hVec))), specPow) * specAmt * sunAmt * sunVis;
    return albedo * (skyAmb + sunLit + vec3(0.86, 0.76, 0.56) * chalkBounce) + vec3(0.92, 0.84, 0.68) * spec;
}

// Shade Channel sea-green swells with translucent emerald swell crests, lacy shore rollers, and arch surf
vec3 shadeAtlantic(vec3 p, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float sAmt = sat(surf);
    float sunAmt = 0.55 + 0.65 * sat(sunlight);

    float e = 0.065;
    float hC = atlanticWaveH(p.xz, zScroll, t);
    float hL = atlanticWaveH(p.xz - vec2(e, 0.0), zScroll, t);
    float hR = atlanticWaveH(p.xz + vec2(e, 0.0), zScroll, t);
    float hD = atlanticWaveH(p.xz - vec2(0.0, e), zScroll, t);
    float hU = atlanticWaveH(p.xz + vec2(0.0, e), zScroll, t);
    vec3 n = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    float ripA = noise2Z(vec2(p.x * 5.2 + 0.22 * sin(t), pzLin * 5.0), 180.0) - 0.5;
    float ripB = noise2Z(vec2(p.x * 11.5 - 0.20 * cos(t), pzLin * 11.0), 396.0) - 0.5;
    n = normalize(n + vec3(ripA * 0.15 + ripB * 0.09, 0.0, ripA * 0.13 - ripB * 0.09));

    float cx = cliffBaseX(pzLin);
    float nearCoast = 1.0 - smoothstep(-3.2, 6.2, cx - p.x);
    // Analytic cove/arch overhang shading on coastal water pixels
    float bzArchW = wrapMod(pzLin - 25.5, PERIOD_Z) - 0.5 * PERIOD_Z;
    float inArchShade = exp(-sq((bzArchW + 1.8) * 0.42)) * smoothstep(cx - 5.2, cx - 1.2, p.x);
    float seaSun = mix(1.0, 0.52, sat(inArchShade * 0.72));
    float crestH = sat((hC + 0.22) * 2.5);
    float sssWave = pow(max(1e-4, crestH), 1.6) * (0.45 + 0.55 * sat(dot(-ray, sunDir) * 0.5 + 0.5)) * (0.35 + 0.65 * seaSun);

    vec3 deepSea = vec3(0.022, 0.088, 0.115);
    vec3 shallowTurq = vec3(0.048, 0.23, 0.21);
    vec3 crestEmerald = vec3(0.11, 0.39, 0.31);
    vec3 bodyCol = mix(deepSea, shallowTurq, sat(nearCoast * 0.76 + 0.20));
    bodyCol = mix(bodyCol, crestEmerald, sat(sssWave * 0.82)) * mix(0.66, 1.0, seaSun);

    vec3 reflDir = reflect(ray, n);
    reflDir.y = max(0.012, reflDir.y);
    vec3 reflSky = evalNormandySky(normalize(reflDir), sunDir, true);
    float fres = mix(0.06, 0.84, pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.6));
    vec3 col = mix(bodyCol, reflSky * 0.86, fres);

    vec3 hVec = normalize(sunDir - ray);
    float glint = pow(max(1e-4, sat(dot(n, hVec))), 58.0) * 0.82 * sunAmt * seaSun;
    col += vec3(0.92, 0.76, 0.50) * glint * 0.68;

    // Lacy shore-bound breaking rollers aligned directly to incoming swell crests + rocky headland surge
    float rockDist = mapChalk(p, zScroll).x;
    float rockFoam = 1.0 - smoothstep(0.02, 2.05, rockDist);
    float laceA = fbm3Z(vec2(p.x * 2.4 + 0.18 * sin(t), pzLin * 2.0), 72.0);
    float laceB = noise2Z(vec2(p.x * 7.2 + laceA * 2.4, pzLin * 6.0 - laceA * 2.0), 216.0);
    float foamWeb = smoothstep(0.38, 0.74, laceA * 0.48 + laceB * 0.52);

    float ph1 = p.x * 0.95 + pzLin * (2.0 * TAU / PERIOD_Z) - t * 2.0;
    float rollerCrest = sin(ph1 + 0.34 * sin(ph1) + (laceA - 0.5) * 1.15);
    float rollerFoam = smoothstep(0.74, 0.97, rollerCrest) * smoothstep(-5.2, 2.2, p.x) * (0.42 + 0.68 * sAmt);
    float shoreFoam = sat(rockFoam * (0.32 + 0.94 * foamWeb) + smoothstep(0.74, 0.98, rockFoam) * 0.84);
    float foamMask = sat(max(shoreFoam, rollerFoam * (0.58 + 0.42 * foamWeb)));

    vec3 foamCol = mix(vec3(0.54, 0.64, 0.66), vec3(0.86, 0.83, 0.77) * (0.68 + 0.28 * sunAmt), sat((crestH * 0.55 + 0.45) * (0.42 + 0.58 * seaSun)));
    col = mix(col, foamCol, foamMask * 0.92);
    return col;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.65 + 0.14 * sin(t);
    float cx0 = cliffBaseX(zScroll);
    float eyeX = cx0 - 11.4 + swayX;
    float eyeY = 2.95 + (sat(altitude) - 0.5) * 1.45 + 0.04 * cos(2.0 * t);
    vec3 eye = vec3(eyeX, eyeY, 0.0);
    // Establishing coastal gaze framing the single signature chalk arch toward open Channel water & offshore needle
    vec3 lookAt = vec3(cx0 - 3.65 + swayX * 0.22, 2.20 + (sat(altitude) - 0.5) * 0.45, 16.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(-0.72, 0.24, 0.65));

    float maxDist = 78.0;
    vec3 col = vec3(0.0);
    float bestT = maxDist;
    bool hitAny = false;

    float seaT = traceOcean(eye, ray, maxDist - 1.0, zScroll, t);
    if (seaT < maxDist - 1.5) {
        bestT = seaT;
        hitAny = true;
    }

    float tm = 0.45;
    float prevT = tm;
    float rockMax = min(bestT, 72.0);
    bool hitRock = false;
    vec3 hpRock = eye;
    for (int i = 0; i < 38; i++) {
        if (tm >= rockMax) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 11.5 && ray.y > 0.0) { break; }
        vec2 resC = mapChalk(p, zScroll);
        float eps = 0.015 + 0.0014 * tm;
        if (resC.x < eps) {
            float lo = prevT;
            float hi = tm;
            for (int b = 0; b < 2; b++) {
                float mid = 0.5 * (lo + hi);
                if (mapChalk(eye + ray * mid, zScroll).x < 0.015 + 0.0014 * mid) { hi = mid; } else { lo = mid; }
            }
            hpRock = eye + ray * hi;
            bestT = hi;
            hitRock = true;
            hitAny = true;
            break;
        }
        prevT = tm;
        tm += max(0.048 + 0.015 * tm, resC.x * 0.84);
    }

    if (hitRock) {
        float e = 0.024;
        vec2 h0 = mapChalk(hpRock, zScroll);
        vec3 n = normalize(vec3(
            mapChalk(hpRock + vec3(e, 0.0, 0.0), zScroll).x - h0.x,
            mapChalk(hpRock + vec3(0.0, e, 0.0), zScroll).x - h0.x,
            mapChalk(hpRock + vec3(0.0, 0.0, e), zScroll).x - h0.x
        ) + vec3(1e-6));
        col = shadeChalk(hpRock, n, h0.y, ray, zScroll, sunDir);
    } else if (hitAny) {
        col = shadeAtlantic(eye + ray * seaT, ray, zScroll, t, sunDir);
    } else {
        col = evalNormandySky(ray, sunDir, false);
    }

    if (hitAny && bestT > 14.0) {
        float fog = 1.0 - exp(-max(0.0, bestT - 14.0) * 0.014);
        float farFade = smoothstep(50.0, maxDist - 2.0, bestT);
        vec3 skyFog = evalNormandySky(ray, sunDir, bestT < 48.0);
        col = mix(col, skyFog, sat(max(fog * 0.54, farFade)));
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

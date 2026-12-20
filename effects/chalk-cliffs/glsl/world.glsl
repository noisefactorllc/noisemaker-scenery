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
const float BAY_Z = 18.0;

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

// Sculpted layered Normandy chalk cliffs with cleaved vertical buttresses, carved sea arches, and grassy downland top
// matId: 1 = layered white chalk & flint cliff, 3 = shingle beach & chalk talus
vec2 mapChalk(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float cx = cliffBaseX(pzLin);

    // Angular cleaved chalk pilasters, one deep concave weathered fissure, and natural sedimentary bedding
    float pil1 = abs(fract(pzLin * (4.0 / PERIOD_Z) + 0.14 * sin(a * 2.0)) - 0.5) * 2.0;
    float pil2 = abs(fract(pzLin * (7.0 / PERIOD_Z) + 0.42) - 0.5) * 2.0;
    float buttress = (pil1 - 0.5) * 0.72 + (pil2 - 0.5) * 0.34;
    float bzFiss = wrapMod(pzLin + 4.2, BAY_Z) - 0.5 * BAY_Z;
    float fissure = 1.48 * exp(-sq(bzFiss * 0.68)) * smoothstep(-0.2, 3.2, p.y);
    float crag = (fbm3Z(vec2(p.y * 0.48 + p.x * 0.22, pzLin * 0.5), 18.0) - 0.5) * 0.86;
    float bedPh = p.y * 3.4 + crag * 1.35 + sin(pzLin * (TAU / 18.0)) * 0.65;
    float strata = 0.044 * (sin(bedPh) + 0.28 * sin(2.0 * bedPh));
    float wallX = cx + buttress + fissure + crag + strata - 0.08 * max(0.0, p.y - 1.2);
    float inland = max(0.0, p.x - cx);
    float crestRoll = 1.85 * (1.0 - exp(-inland * 0.48)) - 0.14 * max(0.0, inland - 4.2);
    float topSlope = 5.35 + crestRoll + 0.52 * sin(a + p.x * 0.18) + 0.28 * cos(2.0 * a - p.x * 0.24) - 0.32 * exp(-sq(bzFiss * 0.58));
    float dMainCliff = max(wallX - p.x, p.y - topSlope);

    // Narrow pebble shingle cove shelf descending steeply into deep Atlantic water seaward
    float coveW = 1.85 + 0.35 * sin(a * 2.0 + 0.9);
    float coveH = mix(-4.2, 0.52, smoothstep(cx - coveW - 1.2, cx + 0.4, p.x)) + (noise2Z(vec2(p.x * 2.8, pzLin * 2.5), 90.0) - 0.5) * 0.14;
    float dCove = p.y - coveH;

    // Asymmetric Etretat-style weathered chalk headland arches jutting leftward into the surf
    float pzBay = pzLin - 9.0;
    float bIdx = floor(pzBay / BAY_Z);
    float bMod = wrapMod(bIdx, 2.0);
    float bz = wrapMod(pzBay, BAY_Z) - 0.5 * BAY_Z;
    float dArch = 20.0;
    if (abs(bz) < 8.4 && p.x > -9.2 && p.x < cx + 3.4 && p.y < 9.2) {
        float shoulderBoost = bMod * (1.0 - smoothstep(cx - 5.2, cx - 1.8, p.x)) * 0.85;
        float browWeather = (fbm3Z(vec2(p.x * 1.45 - p.y * 0.65 + bMod * 2.1, pzLin * 1.0), 36.0) - 0.5) * 0.48 * smoothstep(2.4, 5.0, p.y);
        float archH = 5.35 + 0.38 * bMod + shoulderBoost - 0.24 * max(0.0, cx - 1.4 - p.x) + 0.32 * sin(p.x * 0.85 + bMod * 2.2) + browWeather * 0.65;
        float legLean = 0.22 * max(0.0, 4.8 - p.y);
        float archCrag = (fbm3Z(vec2(p.x * 0.85 + p.y * 0.55 + bMod * 3.1, pzLin * 0.5), 18.0) - 0.5) * 0.68 + browWeather * 0.45;
        float spanX = 2.85 + 0.32 * bMod;
        vec3 aq = vec3(p.x - (cx - 2.75 - 0.22 * bMod) + legLean * 0.34, p.y - (archH * 0.5 - 0.35), bz);
        float dButtress = sdBox(aq, vec3(spanX, archH * 0.5 + 0.48, 1.22 + 0.28 * (1.0 - sat(p.y / 5.4)))) - 0.32 - crag * 0.52 - archCrag - strata * 0.90;
        vec2 holeUV = vec2((p.x - (cx - 2.95 - 0.26 * bMod) + crag * 0.18) / (1.12 + 0.14 * bMod), (p.y - 0.64) / (2.22 + 0.24 * bMod));
        float dHole = (length(holeUV) - 1.0) * 1.14;
        dButtress = max(dButtress, -dHole);
        dArch = dButtress;
    }

    float dRock = smin(dMainCliff, dArch, 0.55) * 0.72;
    vec2 best = vec2(dRock, 1.0);
    if (dCove < best.x) {
        best = vec2(dCove, 3.0);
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
    for (int i = 0; i < 44; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        float h = atlanticWaveH(p.xz, zScroll, t);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= atlanticWaveH(pm.xz, zScroll, t)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.08, (p.y - h) * 0.58 + 0.045 * tm);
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

    if (matId < 2.5) {
        // Warped irregular chalk bedding planes, eroded nodular chert courses, cleaved vertical joints, and ochre seepage
        float warpN = fbm3Z(vec2(p.x * 0.38 + p.y * 0.22, pzLin * 0.25), 9.0);
        float yWarp = p.y + (warpN - 0.5) * 0.88 + 0.22 * sin(pzLin * (TAU / 18.0) + p.x * 0.28);
        float strataW = sin(yWarp * 2.35 + 0.95 * sin(yWarp * 0.82) + 0.45 * cos(yWarp * 4.7));
        float strataN = fbm3Z(vec2(yWarp * 2.6, pzLin * 0.5), 18.0);
        float marlSeam = smoothstep(0.72, 0.96, abs(strataW)) * (0.40 + 0.60 * strataN);

        float erodeMask = smoothstep(0.32, 0.78, fbm3Z(vec2(p.x * 0.9 + p.y * 0.45, pzLin * 0.5), 18.0));
        float noduleN = noise2Z(vec2(p.x * 6.5 + p.y * 14.0, pzLin * 4.0), 144.0);
        float flintBand = smoothstep(0.82, 0.97, strataW) * erodeMask * smoothstep(0.42, 0.80, noduleN);

        float blockFrac = fbm3Z(vec2(p.x * 1.85 + p.y * 0.42, pzLin * 1.5), 54.0);
        float vertCrack = abs(blockFrac * 2.0 - 1.0);
        float crackAO = smoothstep(0.08, 0.48, vertCrack);
        float bzFiss = wrapMod(pzLin + 4.2, BAY_Z) - 0.5 * BAY_Z;
        float inFissure = exp(-sq(bzFiss * 0.58));
        cavityAO = mix(0.58, 1.0, crackAO) * (1.0 - flintBand * 0.28 - marlSeam * 0.22) * (1.0 - inFissure * 0.16);

        // Micro-shelf normal bevel across irregular weathered chalk ledges
        float ledgeSlope = cos(yWarp * 2.35 + 0.95 * sin(yWarp * 0.82)) * 0.22 + (strataN - 0.5) * 0.18;
        n = normalize(n + vec3((blockFrac - 0.5) * 0.22, ledgeSlope * (1.0 - abs(nIn.y)), (blockFrac - 0.5) * 0.18));

        float dripStreak = fbm3Z(vec2(p.x * 2.4 + tex * 0.9, pzLin * 2.0), 72.0);
        float ochreStain = smoothstep(0.32, 0.78, dripStreak) * (0.44 * smoothstep(0.25, 4.8, p.y) + 0.80 * inFissure) * (0.50 + 0.50 * (1.0 - crackAO));
        float screeWash = (1.0 - smoothstep(0.45, 2.25, p.y)) * smoothstep(0.28, 0.74, fine * 0.55 + tex * 0.45);
        vec3 chalkBright = vec3(0.79, 0.75, 0.66) * cBoost;
        vec3 chalkCream = vec3(0.50, 0.47, 0.41) * cBoost;
        vec3 chalkOchre = vec3(0.64, 0.36, 0.13);
        vec3 chalkScree = vec3(0.44, 0.34, 0.22);
        vec3 flintDark = vec3(0.15, 0.16, 0.17);

        albedo = mix(chalkCream, chalkBright, sat(0.30 + 0.42 * fine + 0.28 * micro));
        albedo = mix(albedo, chalkScree, screeWash * 0.42);
        albedo = mix(albedo, chalkOchre, sat(ochreStain * 0.66));
        albedo = mix(albedo, flintDark, sat(flintBand * 0.72 + marlSeam * 0.24));
        roughness = mix(0.94, 0.60, flintBand * 0.65);

        // Glossy dark wet tidal algae skirt right along the breaking surf waterline
        float tideDark = 1.0 - smoothstep(-0.15, 0.58, p.y);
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
    } else {
        // Organic irregular chalk talus boulders and shingle gravel with damp tide darkening
        float pebA = noise2Z(vec2(p.x * 7.5 + tex * 2.2, pzLin * 7.0 - tex * 1.8), 252.0);
        float pebB = noise2Z(vec2(p.x * 19.0 - pebA * 2.4, pzLin * 18.0 + pebA * 2.0), 648.0);
        float stoneR = smoothstep(0.28, 0.78, pebA * 0.54 + pebB * 0.46);
        vec3 pebCol = mix(vec3(0.22, 0.21, 0.19), vec3(0.72, 0.68, 0.59), stoneR);
        albedo = pebCol * (0.76 + 0.30 * micro);
        float moss = smoothstep(0.46, 0.78, tex) * smoothstep(0.08, 0.46, p.y);
        albedo = mix(albedo, vec3(0.11, 0.19, 0.036) * tBoost, moss * 0.54);
        float wetShingle = 1.0 - smoothstep(-0.04, 0.30, p.y);
        albedo *= mix(1.0, 0.52, wetShingle);
        roughness = mix(0.78, 0.20, wetShingle);
    }

    // Matte Oren-Nayar-inspired diffuse response + roughness-driven Fresnel specular (wet rock shines, chalk stays matte)
    float rawNdl = dot(n, sunDir);
    float ndl = sat(rawNdl);
    float wrapDiff = sat((rawNdl + 0.18 * roughness) / (1.0 + 0.18 * roughness));
    vec3 skyAmb = mix(vec3(0.13, 0.20, 0.29), vec3(0.28, 0.36, 0.46), sat(n.y * 0.5 + 0.5)) * cavityAO;
    vec3 sunLit = vec3(1.16, 0.90, 0.58) * mix(ndl, wrapDiff, 0.45 * roughness) * sunAmt * (0.65 + 0.35 * cavityAO);
    float chalkBounce = smoothstep(0.0, 2.6, p.y) * sat(-n.y * 0.5 + 0.5) * 0.18;

    vec3 hVec = normalize(sunDir - ray);
    float specPow = mix(56.0, 8.0, roughness);
    float specAmt = (1.0 - roughness) * (1.0 - roughness) * 0.75;
    float spec = pow(max(1e-4, sat(dot(n, hVec))), specPow) * specAmt * sunAmt;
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
    float crestH = sat((hC + 0.22) * 2.5);
    float sssWave = pow(max(1e-4, crestH), 1.6) * (0.45 + 0.55 * sat(dot(-ray, sunDir) * 0.5 + 0.5));

    vec3 deepSea = vec3(0.022, 0.088, 0.115);
    vec3 shallowTurq = vec3(0.048, 0.23, 0.21);
    vec3 crestEmerald = vec3(0.11, 0.39, 0.31);
    vec3 bodyCol = mix(deepSea, shallowTurq, sat(nearCoast * 0.76 + 0.20));
    bodyCol = mix(bodyCol, crestEmerald, sat(sssWave * 0.82));

    vec3 reflDir = reflect(ray, n);
    reflDir.y = max(0.012, reflDir.y);
    vec3 reflSky = evalNormandySky(normalize(reflDir), sunDir, true);
    float fres = mix(0.06, 0.84, pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.6));
    vec3 col = mix(bodyCol, reflSky * 0.86, fres);

    vec3 hVec = normalize(sunDir - ray);
    float glint = pow(max(1e-4, sat(dot(n, hVec))), 58.0) * 0.82 * sunAmt;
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

    vec3 foamCol = mix(vec3(0.58, 0.68, 0.68), vec3(0.84, 0.82, 0.76) * (0.68 + 0.28 * sunAmt), sat(crestH * 0.55 + 0.45));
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
    float eyeX = cx0 - 11.15 + swayX;
    float eyeY = 3.05 + (sat(altitude) - 0.5) * 1.45 + 0.04 * cos(2.0 * t);
    vec3 eye = vec3(eyeX, eyeY, 0.0);
    vec3 lookAt = vec3(cx0 - 2.35 + swayX * 0.22, 2.25 + (sat(altitude) - 0.5) * 0.45, 16.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(-0.72, 0.24, 0.65));

    float maxDist = 78.0;
    vec3 skyCol = evalNormandySky(ray, sunDir, false);
    vec3 col = skyCol;
    float bestT = maxDist;

    float seaT = traceOcean(eye, ray, maxDist - 1.0, zScroll, t);
    if (seaT < maxDist - 1.5) {
        bestT = seaT;
        col = shadeAtlantic(eye + ray * seaT, ray, zScroll, t, sunDir);
    }

    float tm = 0.45;
    float prevT = tm;
    float rockMax = min(bestT, 72.0);
    for (int i = 0; i < 72; i++) {
        if (tm >= rockMax) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 12.0 && ray.y > 0.0) { break; }
        vec2 resC = mapChalk(p, zScroll);
        float eps = 0.012 + 0.0008 * tm;
        if (resC.x < eps) {
            float lo = prevT;
            float hi = tm;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                if (mapChalk(eye + ray * mid, zScroll).x < 0.012 + 0.0008 * mid) { hi = mid; } else { lo = mid; }
            }
            vec3 hp = eye + ray * hi;
            float e = 0.022;
            vec2 h0 = mapChalk(hp, zScroll);
            vec3 n = normalize(vec3(
                mapChalk(hp + vec3(e, 0.0, 0.0), zScroll).x - h0.x,
                mapChalk(hp + vec3(0.0, e, 0.0), zScroll).x - h0.x,
                mapChalk(hp + vec3(0.0, 0.0, e), zScroll).x - h0.x
            ) + vec3(1e-6));
            bestT = hi;
            col = shadeChalk(hp, n, h0.y, ray, zScroll, sunDir);
            break;
        }
        prevT = tm;
        tm += max(0.028 + 0.007 * tm, resC.x * 0.64);
    }

    if (bestT < maxDist - 1.0) {
        float fog = 1.0 - exp(-max(0.0, bestT - 14.0) * 0.014);
        float farFade = smoothstep(50.0, maxDist - 2.0, bestT);
        col = mix(col, skyCol, sat(max(fog * 0.54, farFade)));
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

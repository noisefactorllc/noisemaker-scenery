#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float aurora;
uniform float lichen;
uniform float foliage;
uniform float ripples;
uniform float stars;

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

float fbm3(vec2 p) {
    float s = 0.0;
    float a = 0.52;
    mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
    for (int i = 0; i < 3; i++) {
        s += a * noise2(p);
        p = rot * p * 2.03 + vec2(13.7, 9.3);
        a *= 0.48;
    }
    return s;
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

// Sinuous sub-arctic glacial meltwater stream carving through peat tundra hummocks
float streamCenterA(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return -1.45 + 2.35 * sin(a) + 0.68 * cos(2.0 * a + 0.6);
}

float streamCenterB(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 2.95 + 1.45 * cos(a + 0.6) - 0.42 * sin(2.0 * a - 0.3);
}

// Sculpted 3D mossy cushion tundra hummocks with ragged bank tufts and eroded meltwater margins
float tundraHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cA = streamCenterA(pzLin);
    float cB = streamCenterB(pzLin);
    // Domain-warp shoreline distance for rugged undercut peat-bank inlets and tufted edges
    float edgeWarp = (noise2Z(vec2(xz.x * 1.4, pzLin * 1.5), 36.0) - 0.5) * 0.66
                   + (noise2Z(vec2(xz.x * 3.8 + 4.1, pzLin * 3.5), 84.0) - 0.5) * 0.28;
    float dA = abs(xz.x - cA) + edgeWarp;
    float dB = abs(xz.x - cB) + edgeWarp * 0.85;

    float wA = 0.96 + 0.34 * sin(pzLin * (TAU / PERIOD_Z) * 2.0 + 0.8);
    float wB = 0.74 + 0.28 * cos(pzLin * (TAU / PERIOD_Z) * 2.0 - 0.5);

    float chanA = 1.0 - smoothstep(wA * 0.45, wA * 1.95, dA);
    float chanB = 1.0 - smoothstep(wB * 0.42, wB * 1.88, dB);
    float channelCut = sat(chanA + chanB * 1.12);

    // Distinct 3D rounded cushion hummock mounds and close clumped moss/lichen rosettes along banks
    float hummock = noise2Z(vec2(xz.x * 0.75, pzLin * 0.75), 18.0) * 0.68
                  + noise2Z(vec2(xz.x * 1.65 + 7.1, pzLin * 1.5), 36.0) * 0.32;
    float cushion = pow(max(1e-4, noise2Z(vec2(xz.x * 2.5 + hummock * 1.1, pzLin * 2.5), 60.0)), 1.35);
    float rosette = noise2Z(vec2(xz.x * 6.5, pzLin * 6.0), 144.0);
    float bankRagged = smoothstep(0.08, 0.52, 1.0 - channelCut) * (1.0 - smoothstep(0.52, 0.92, 1.0 - channelCut));
    float swell = 0.28 * sin(xz.x * 0.16 + 0.6) * smoothstep(4.0, 18.0, abs(xz.x));

    float landH = 0.04 + 0.28 * hummock + 0.22 * cushion + 0.075 * rosette * (0.45 + 0.85 * bankRagged) + max(0.0, swell);
    return mix(landH, -0.16, smoothstep(0.08, 0.92, channelCut));
}

// Sub-arctic blue-hour twilight sky with warm peach valley afterglow, sweeping aurora, stars, and snow-dusted glacial peaks
vec3 evalTundraSky(vec3 rd, float t, bool includePeaks) {
    float aBoost = sat(aurora);
    float stBoost = sat(stars);
    float up = sat(rd.y);
    float az = atan(rd.x, max(rd.z, 0.001));

    // Left-center warm peach-amber arctic twilight afterglow contrasting deep slate-indigo polar dusk
    float glowAz = exp(-sq((az + 0.36) * 1.55));
    float notchAz = exp(-sq((az + 0.14) * 3.2));
    vec3 zenCol = vec3(0.024, 0.044, 0.092);
    vec3 midCol = mix(vec3(0.068, 0.088, 0.145), vec3(0.18, 0.14, 0.18), glowAz * 0.55);
    vec3 horWarm = mix(vec3(0.14, 0.16, 0.22), vec3(0.76, 0.46, 0.28), sat(glowAz * 0.85 + notchAz * 0.45));
    vec3 sky = mix(horWarm, midCol, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenCol, smoothstep(0.18, 0.62, up));
    sky += vec3(0.55, 0.30, 0.14) * notchAz * exp(-up * 11.0) * 0.55;

    // Crisp spherical polar twilight starfield above horizon glow
    if (stBoost > 0.01 && rd.y > 0.04) {
        float elev = asin(up);
        vec2 sph = vec2(az * max(0.24, cos(elev)), elev);
        vec2 sUV1 = sph * 72.0;
        vec2 sC1 = floor(sUV1);
        vec2 sF1 = fract(sUV1) - vec2(0.5);
        float sh1 = hash21(sC1 + vec2(17.0, 41.0));
        if (sh1 > 0.86) {
            vec2 j1 = (vec2(hash21(sC1 + 3.1), hash21(sC1 + 9.7)) - 0.5) * 0.66;
            float starDot1 = exp(-dot(sF1 - j1, sF1 - j1) * 340.0);
            float twink1 = 0.68 + 0.32 * sin(2.0 * t + sh1 * 42.0);
            sky += vec3(0.76, 0.88, 1.0) * starDot1 * twink1 * stBoost * smoothstep(0.05, 0.24, rd.y) * 1.15;
        }
        vec2 sUV2 = sph * 30.0 + vec2(5.1, -2.7);
        vec2 sC2 = floor(sUV2);
        vec2 sF2 = fract(sUV2) - vec2(0.5);
        float sh2 = hash21(sC2 + vec2(61.0, 19.0));
        if (sh2 > 0.925) {
            vec2 j2 = (vec2(hash21(sC2 + 4.3), hash21(sC2 + 8.1)) - 0.5) * 0.60;
            float starDot2 = exp(-dot(sF2 - j2, sF2 - j2) * 260.0);
            float twink2 = 0.74 + 0.26 * cos(t + sh2 * 35.0);
            sky += vec3(0.92, 0.94, 1.0) * starDot2 * twink2 * stBoost * smoothstep(0.07, 0.28, rd.y) * 1.45;
        }
    }

    // Organic twisting emerald-mint and violet-cyan aurora veil curtains drifting above the peaks
    if (aBoost > 0.01 && rd.y > 0.04) {
        vec2 aUV = rd.xz / (rd.y + 0.20);
        vec3 aurAcc = vec3(0.0);
        for (int k = 0; k < 2; k++) {
            float fk = float(k);
            float warpA = fbm3(vec2(aUV.x * 0.72 + 0.18 * sin(t + fk * 1.7), aUV.y * 0.62 + fk * 2.4));
            float warpB = noise2(vec2(aUV.x * 1.85 - 0.14 * cos(t) + warpA * 1.9, aUV.y * 1.25 + fk * 3.7));
            float twist = (warpA - 0.5) * 2.5 + (warpB - 0.5) * 1.15;
            float phaseT = (k == 0) ? t : -t;
            float baseElev = 0.22 + fk * 0.125 + 0.085 * sin(aUV.x * 1.15 + twist + phaseT);
            float upDist = rd.y - baseElev;
            float curtainEnv = smoothstep(-0.025, 0.018, upDist) * exp(-max(0.0, upDist) * (6.6 - fk * 1.4));
            float rayCoord = aUV.x * 3.8 + twist * 2.6 + upDist * 3.2;
            float veilA = fbm3(vec2(rayCoord * 1.45 + 0.22 * sin(t + fk), upDist * 2.4 + fk * 4.3));
            float veilB = noise2(vec2(rayCoord * 3.8 - 0.18 * cos(t) + veilA * 1.4, upDist * 1.8 - fk * 2.7));
            float striations = smoothstep(0.28, 0.82, veilA * 0.58 + veilB * 0.42);
            float brightKnot = smoothstep(0.50, 0.88, warpB);
            float arcMask = exp(-sq((az - 0.05 - fk * 0.22) * 0.98)) * smoothstep(0.05, 0.16, rd.y);
            vec3 aurCol = mix(vec3(0.12, 0.92, 0.48), vec3(0.22, 0.58, 0.84), sat(upDist * 6.5));
            aurCol = mix(aurCol, vec3(0.46, 0.24, 0.68), smoothstep(0.11, 0.24, upDist) * 0.42);
            aurAcc += aurCol * curtainEnv * (0.28 + 0.95 * striations) * (0.68 + 0.55 * brightKnot) * arcMask * (0.64 - fk * 0.14);
        }
        sky += aurAcc * aBoost * 0.95;
    }

    if (!includePeaks) { return sky; }

    // Distant sharp serrated sub-arctic peaks framing the broad U-shaped glacial valley notch
    float valleyNotch = 1.0 - 0.80 * exp(-sq((az + 0.14) * 3.0));
    float leftMtn = 0.13 * exp(-abs(az + 0.62) * 3.6) + 0.10 * exp(-abs(az + 0.38) * 5.2);
    float rightHero = 0.185 * exp(-abs(az - 0.24) * 4.4) + 0.16 * exp(-abs(az - 0.62) * 3.4);
    float farPass = 0.072 * exp(-abs(az + 0.06) * 6.5);
    float crag = 0.032 * abs(fbm4(vec2(az * 10.5 + 1.2, 3.4)) - 0.48) + 0.014 * abs(fbm4(vec2(az * 26.0 - 0.7, 7.1)) - 0.50);
    float mtnH = max(farPass, (0.018 + leftMtn + rightHero + crag) * (0.26 + 0.74 * valleyNotch));

    // Gentle glacial valley flank aprons descending cleanly into the wide tundra plain
    float flankH = max(0.0, (abs(az + 0.10) - 0.52)) * 0.12 + 0.008 * sin(az * 9.0);
    float ridgeTop = max(mtnH, flankH);

    if (rd.y < ridgeTop) {
        float edgeAA = 1.0 - smoothstep(ridgeTop - 0.0025, ridgeTop, rd.y);
        float hFrac = sat(rd.y / max(0.05, ridgeTop));
        // Natural faceted Arctic granite peaks and wind-drifted snow gullies via domain-warped fbm derivatives
        float warp = fbm4(vec2(az * 12.0, rd.y * 16.0));
        float hL = fbm4(vec2((az - 0.009) * 24.0 + warp * 1.5, rd.y * 30.0 - warp));
        float hR = fbm4(vec2((az + 0.009) * 24.0 + warp * 1.5, rd.y * 30.0 - warp));
        float cragFine = fbm4(vec2(az * 56.0 + warp * 2.1, rd.y * 64.0));
        float slopeSun = smoothstep(-0.09, 0.11, (hL - hR) + (cragFine - 0.5) * 0.14);
        float gully = smoothstep(0.56, 0.82, 1.0 - abs(hR - hL) * 4.2) * smoothstep(0.46, 0.78, cragFine);
        float snowCap = smoothstep(0.42, 0.86, hFrac + (cragFine - 0.5) * 0.25);
        float snowMask = sat(gully * smoothstep(0.22, 0.72, hFrac) * 0.70 + snowCap * 0.45);

        vec3 basaltDark = vec3(0.022, 0.028, 0.044);
        vec3 basaltLit = vec3(0.095, 0.092, 0.116);
        vec3 snowTint = mix(vec3(0.24, 0.31, 0.44), vec3(0.56, 0.42, 0.35), glowAz * 0.55);
        vec3 mtnCol = mix(basaltDark, basaltLit, sat(slopeSun * 0.78 + cragFine * 0.22));
        mtnCol = mix(mtnCol, snowTint, snowMask * 0.72);

        float valleyMist = exp(-sq(max(0.0, rd.y) * 24.0)) * (0.50 + 0.50 * notchAz);
        vec3 mistCol = mix(vec3(0.11, 0.13, 0.19), vec3(0.42, 0.28, 0.22), glowAz * 0.65);
        mtnCol = mix(mtnCol, mistCol, sat(valleyMist * 0.72));
        sky = mix(sky, mtnCol, edgeAA);
    }

    return sky;
}

// Trace tundra hummock heightfield out to the valley horizon
float traceTundra(vec3 eye, vec3 ray, float maxDist, float zScroll) {
    if (ray.y > 0.12) { return maxDist; }
    float tm = 0.25;
    float lastT = tm;
    for (int i = 0; i < 56; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        float h = tundraHeight(p.xz, zScroll);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= tundraHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.045, (p.y - h) * 0.62 + 0.042 * tm);
    }
    return maxDist;
}

// Shade crimson bearberry, burnt-copper heather, olive moss, and pale coral reindeer-lichen hummocks
vec3 shadeTundraGround(vec3 p, vec3 eye, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float lAmt = sat(lichen);
    float fAmt = sat(foliage);
    float aBoost = sat(aurora);
    float dist = length(p - eye);
    float distAtten = exp(-dist * 0.045);

    float e = 0.055;
    float hL = tundraHeight(p.xz - vec2(e, 0.0), zScroll);
    float hR = tundraHeight(p.xz + vec2(e, 0.0), zScroll);
    float hD = tundraHeight(p.xz - vec2(0.0, e), zScroll);
    float hU = tundraHeight(p.xz + vec2(0.0, e), zScroll);
    vec3 nBase = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    // Tactile multi-scale botanical cushions, branching coral lichen rosettes, and crisp bearberry foliage tips
    float zoneA = fbm3Z(vec2(p.x * 0.95, pzLin * 0.75), 18.0);
    float zoneB = fbm3Z(vec2(p.x * 2.15 + 3.4, pzLin * 2.0), 48.0);
    float tuftA = noise2Z(vec2(p.x * 9.5, pzLin * 9.0), 216.0);
    float tuftB = noise2Z(vec2(p.x * 24.0 + tuftA * 1.6, pzLin * 24.0), 576.0);
    float tuftC = noise2Z(vec2(p.x * 52.0 - tuftB * 1.8, pzLin * 52.0), 1248.0);
    float micro = mix(0.5, tuftA * 0.45 + tuftB * 0.35 + tuftC * 0.20, distAtten);

    // Identifiable pale silver-mint reindeer lichen rosettes & bright crimson-scarlet bearberry leaf tips on 3D mounds
    float dryHummock = smoothstep(0.05, 0.26, p.y);
    float rosetteShape = smoothstep(0.42, 0.78, tuftB * 0.62 + tuftC * 0.38);
    float lichenPatch = smoothstep(0.42 - 0.16 * lAmt, 0.68 - 0.12 * lAmt, zoneB * 0.62 + tuftA * 0.38) * dryHummock * lAmt;
    float crimsonPatch = smoothstep(0.40 - 0.14 * fAmt, 0.66 - 0.10 * fAmt, (1.0 - zoneA) * 0.58 + zoneB * 0.42) * dryHummock * fAmt;
    float heatherPatch = smoothstep(0.30, 0.64, zoneA * 0.55 + tuftA * 0.45) * fAmt;
    float gravelShore = (1.0 - smoothstep(0.0, 0.08, p.y)) * smoothstep(-0.02, 0.02, p.y);
    float wetBank = 1.0 - smoothstep(0.0, 0.14, p.y);

    vec3 darkPeat = vec3(0.018, 0.015, 0.013);
    vec3 oliveMoss = vec3(0.048, 0.078, 0.024);
    vec3 rustHeather = vec3(0.32, 0.095, 0.024);
    vec3 crimsonBerry = mix(vec3(0.38, 0.028, 0.028), vec3(0.68, 0.085, 0.055), smoothstep(0.45, 0.85, tuftC));
    vec3 paleLichen = mix(vec3(0.38, 0.45, 0.36), vec3(0.76, 0.82, 0.68), rosetteShape);
    vec3 wetGravel = mix(vec3(0.075, 0.082, 0.088), vec3(0.18, 0.175, 0.165), tuftC);

    vec3 albedo = mix(darkPeat, oliveMoss, sat(micro * 0.78 + 0.22));
    albedo = mix(albedo, rustHeather, heatherPatch * (0.45 + 0.55 * micro) * 0.88);
    albedo = mix(albedo, crimsonBerry, crimsonPatch * (0.42 + 0.58 * rosetteShape) * 0.95);
    albedo = mix(albedo, paleLichen, lichenPatch * (0.35 + 0.65 * rosetteShape) * 0.94);
    albedo = mix(albedo, wetGravel, gravelShore * 0.72);
    albedo *= mix(1.0, 0.52, wetBank * (1.0 - gravelShore * 0.65));

    // Crisp multi-scale botanical micro-normal relief catching grazing sunset & aurora dew glints
    vec3 n = normalize(nBase + vec3((tuftB - 0.5) * 0.58 + (tuftC - 0.5) * 0.32, 0.0, (tuftA - 0.5) * 0.54 + (tuftC - 0.5) * 0.30) * distAtten);
    vec3 warmSkyDir = normalize(vec3(-0.36, 0.24, 0.90));
    vec3 aurDir = normalize(vec3(0.22, 0.68, 0.70));

    float warmNdl = sat(dot(n, warmSkyDir));
    float aurNdl = sat(dot(n, aurDir));
    vec3 hVec = normalize(warmSkyDir - ray);
    float dewCatch = pow(max(1e-4, sat(dot(n, hVec))), 36.0) * (0.35 + 0.65 * tuftC) * distAtten;
    float rim = pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 2.8) * dryHummock;

    vec3 skyAmb = mix(vec3(0.08, 0.11, 0.18), vec3(0.22, 0.24, 0.32), sat(n.y * 0.5 + 0.5));
    vec3 warmFill = vec3(0.92, 0.54, 0.34) * warmNdl * 0.84;
    vec3 aurFill = vec3(0.14, 0.56, 0.36) * aurNdl * aBoost * 0.48;
    vec3 col = albedo * (skyAmb + warmFill + aurFill) + vec3(0.86, 0.62, 0.44) * (rim * 0.18 + dewCatch * 0.38);
    return col;
}

// Glassy Arctic meltwater stream mirroring warm twilight sky, jagged peaks, and emerald aurora
vec3 shadeMeltwater(vec3 p, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float ripAmp = 0.008 + 0.036 * sat(ripples);

    float w1 = sin(pzLin * (TAU / 4.0) - t * 2.0 + p.x * 2.2) * 0.5;
    float w2 = noise2Z(vec2(p.x * 3.5 + 0.18 * sin(t), pzLin * 5.0), 120.0) - 0.5;
    float w3 = noise2Z(vec2(p.x * 9.0 - 0.22 * cos(t), pzLin * 11.0), 264.0) - 0.5;
    vec3 wn = normalize(vec3((w2 * 0.55 + w3 * 0.45) * ripAmp * 0.8, 1.0, (w1 * 0.45 + w2 * 0.55 + w3 * 0.45) * ripAmp * 1.4));

    vec3 reflRay = reflect(ray, wn);
    reflRay.y = max(0.005, reflRay.y);
    reflRay = normalize(reflRay);

    vec3 skyRefl = evalTundraSky(reflRay, t, true);

    // Subtle dark shoreline bank reflection near stream margins
    float bankDist = min(abs(p.x - streamCenterA(pzLin)), abs(p.x - streamCenterB(pzLin)));
    float bankShade = smoothstep(0.18, 0.72, bankDist);
    vec3 reflCol = mix(vec3(0.025, 0.022, 0.020), skyRefl, 0.42 + 0.58 * bankShade);

    vec3 waterDeep = vec3(0.012, 0.018, 0.024);
    float fres = mix(0.24, 0.92, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 2.8));
    return mix(waterDeep, reflCol, fres);
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.65 + 0.14 * sin(t);
    float baseH = max(0.15, tundraHeight(vec2(0.35 + swayX, 0.0), zScroll));
    vec3 eye = vec3(0.35 + swayX, baseH + 0.95 + (sat(altitude) - 0.5) * 0.75 + 0.025 * cos(2.0 * t), 0.0);
    vec3 lookAt = vec3(0.15 + swayX * 0.28, baseH + 1.05 + (sat(altitude) - 0.5) * 0.25, 14.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.82 + right * uv.x + up * uv.y);

    float maxDist = 155.0;
    vec3 col = vec3(0.0);
    float bestT = maxDist;

    float gT = traceTundra(eye, ray, maxDist, zScroll);
    float waterT = maxDist;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    if (waterT < gT && waterT < maxDist) {
        bestT = waterT;
        col = shadeMeltwater(eye + ray * waterT, ray, zScroll, t);
    } else if (gT < maxDist) {
        bestT = gT;
        col = shadeTundraGround(eye + ray * gT, eye, ray, zScroll, t);
    } else {
        col = evalTundraSky(ray, t, true);
    }

    // Crisp cold valley mist smoothly dissolving distant tundra into exact horizon twilight sky
    if (bestT < maxDist - 0.5) {
        float az = atan(ray.x, max(ray.z, 0.001));
        float glowAz = exp(-sq((az + 0.32) * 1.8));
        float fog = 1.0 - exp(-max(0.0, bestT - 10.0) * 0.018);
        float farDissolve = smoothstep(68.0, 148.0, bestT);
        vec3 mistCol = mix(vec3(0.10, 0.13, 0.19), vec3(0.42, 0.30, 0.24), glowAz * 0.58);
        vec3 targetCol = mistCol;
        if (farDissolve > 0.005) {
            vec3 skyCol = evalTundraSky(ray, t, true);
            targetCol = mix(mistCol, skyCol, sat(0.28 + 0.72 * farDissolve));
        }
        col = mix(col, targetCol, sat(max(fog * 0.65, farDissolve)));
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

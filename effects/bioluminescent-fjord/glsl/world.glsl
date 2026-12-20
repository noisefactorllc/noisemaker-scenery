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
uniform float biolum;
uniform float snow;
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

float ridge1D(float x, float seed) {
    float n0 = 1.0 - abs(noise2(vec2(x, seed)) * 2.0 - 1.0);
    float n1 = 1.0 - abs(noise2(vec2(x * 2.15 + 3.7, seed + 5.1)) * 2.0 - 1.0);
    float n2 = 1.0 - abs(noise2(vec2(x * 4.6 - 1.9, seed + 11.3)) * 2.0 - 1.0);
    return n0 * 0.58 + n1 * 0.28 + n2 * 0.14;
}

// Irregular jagged headwall peak silhouettes closing the fjord vanishing notch
float farPeakHeight(float az) {
    float notch = 1.0 - 0.52 * exp(-sq((az + 0.055) * 6.5));
    float crag = ridge1D(az * 7.5 + 2.1, 1.7);
    float spire = 0.045 * exp(-sq((az + 0.015) * 14.0)) + 0.038 * exp(-sq((az - 0.14) * 9.5));
    return (0.065 + 0.115 * crag) * notch + spire;
}

float midPeakHeight(float az) {
    float valley = smoothstep(0.015, 0.24, abs(az + 0.025));
    float asym = smoothstep(-0.08, 0.28, az) * 0.085 + (1.0 - smoothstep(-0.34, 0.02, az)) * 0.045;
    float crag = ridge1D(az * 9.2 - 3.4, 7.3);
    float shoulder = 0.068 * exp(-sq((az - 0.15) * 7.5)) + 0.052 * exp(-sq((az - 0.30) * 6.5));
    return 0.018 + (0.045 + 0.105 * crag) * valley + asym + shoulder;
}

// Starry Arctic sky, thin curling aurora borealis ribbons, and sculpted alpine peaks
vec3 evalArcticSky(vec3 rd, float t, bool withPeaks) {
    float auAmt = sat(aurora);
    float stAmt = sat(stars);
    float snAmt = sat(snow);

    float up = sat(rd.y);
    float az = atan(rd.x, max(rd.z, 0.001));

    vec3 horCol = vec3(0.024, 0.044, 0.082);
    vec3 zenCol = vec3(0.006, 0.013, 0.034);
    vec3 sky = mix(horCol, zenCol, smoothstep(0.0, 0.58, up));

    // Crisp starfield above horizon
    if (rd.y > 0.02 && stAmt > 0.01) {
        vec2 sUV = vec2(az * 78.0, rd.y * 78.0);
        vec2 sCell = floor(sUV);
        vec2 sF = fract(sUV) - vec2(0.5);
        float sh = hash21(sCell + vec2(13.7, 29.3));
        if (sh > 0.86) {
            vec2 j = (vec2(hash21(sCell + 2.1), hash21(sCell + 7.7)) - 0.5) * 0.65;
            float star = exp(-dot(sF - j, sF - j) * 300.0) * (0.58 + 0.42 * sin(t * 2.0 + sh * 40.0));
            vec3 starCol = mix(vec3(0.76, 0.88, 1.15), vec3(1.10, 0.96, 0.80), fract(sh * 17.0));
            sky += starCol * star * stAmt * smoothstep(0.02, 0.14, rd.y) * 1.40;
        }
    }

    // Thin curling S-folded aurora borealis curtain ribbons with luminous lower rim and vertical magnetic rays
    if (rd.y > 0.03 && auAmt > 0.01) {
        vec2 pSky = rd.xz / max(0.15, rd.y + 0.06);
        vec3 auAcc = vec3(0.0);
        for (int k = 0; k < 3; k++) {
            float fk = float(k);
            float phase = t + fk * 2.094;
            float curl = 0.54 * sin(pSky.x * (1.25 + 0.30 * fk) + phase)
                       + 0.30 * sin(pSky.x * (2.65 + 0.35 * fk) - t + fk * 1.7)
                       + 0.14 * cos(pSky.x * 4.4 + phase * 1.0);
            float ribCenter = (1.65 + fk * 0.88) + curl;
            float signedD = pSky.y - ribCenter;
            // Sharp bright lower edge tapering smoothly upward into tall magnetic ray curtains
            float sharpEdge = signedD < 0.0 ? exp(signedD * (7.2 - 1.1 * fk)) : exp(-signedD * (1.65 - 0.18 * fk));
            float rimGlow = exp(-sq(signedD * (4.2 - 0.5 * fk)));
            float rayFine = pow(sat(0.5 + 0.5 * sin(pSky.x * (20.0 + fk * 7.0) + curl * 4.8 + 0.65 * sin(t + fk))), 2.1);
            float rayCluster = noise2(vec2(pSky.x * 5.2 + 0.25 * sin(t), fk * 7.3 + pSky.y * 0.45));
            float rayProfile = (0.28 + 0.72 * rayFine) * (0.45 + 0.55 * rayCluster);
            float elevMask = smoothstep(0.04, 0.19, rd.y) * (1.0 - smoothstep(0.58, 0.90, rd.y));

            float vGrad = sat((rd.y - (0.12 + 0.05 * fk)) / 0.34);
            vec3 lowerGreen = vec3(0.18, 1.55, 0.68);
            vec3 midMint = vec3(0.14, 1.05, 0.82);
            vec3 upperViolet = vec3(0.68, 0.22, 0.86);
            vec3 ribCol = mix(lowerGreen, midMint, smoothstep(0.0, 0.42, vGrad));
            ribCol = mix(ribCol, upperViolet, smoothstep(0.32, 0.92, vGrad));
            ribCol += vec3(0.24, 0.68, 0.34) * rimGlow * 0.55;

            auAcc += ribCol * (sharpEdge * 0.78 + rimGlow * 0.42) * rayProfile * elevMask * (0.52 - 0.11 * fk);
        }
        // Soft overhead aurora atmospheric veil keeping midnight blue sky visible
        float veil = exp(-sq((az - 0.05) * 1.6)) * smoothstep(0.08, 0.34, rd.y) * (1.0 - smoothstep(0.42, 0.78, rd.y));
        auAcc += mix(vec3(0.03, 0.20, 0.14), vec3(0.16, 0.06, 0.22), smoothstep(0.18, 0.48, rd.y)) * veil * 0.28;
        sky += auAcc * auAmt * 1.08;
    }

    // Distant sculpted alpine headwall peaks with ridged rock couloirs and moonlit snow faces
    if (withPeaks) {
        float p0 = farPeakHeight(az);
        if (rd.y < p0) {
            float dAz0 = (farPeakHeight(az + 0.008) - farPeakHeight(az - 0.008)) * 32.0;
            float relY0 = sat((p0 - rd.y) / max(0.02, p0));
            float couloir0 = fbm4(vec2(az * 34.0 + relY0 * 3.2, rd.y * 58.0));
            float gully0 = 1.0 - abs(noise2(vec2(az * 46.0 - relY0 * 4.5, rd.y * 42.0)) * 2.0 - 1.0);
            float litFace0 = sat(0.48 - dAz0 * 0.45 + (couloir0 - 0.5) * 0.55);
            float snowC0 = smoothstep(0.34, 0.68, litFace0 * 0.72 + gully0 * 0.28 + (0.20 - relY0 * 0.18)) * snAmt;
            vec3 rock0 = mix(vec3(0.018, 0.028, 0.044), vec3(0.062, 0.078, 0.102), couloir0);
            vec3 snowCol0 = mix(vec3(0.16, 0.23, 0.31), vec3(0.44, 0.54, 0.64), litFace0);
            vec3 mCol = mix(rock0, snowCol0, snowC0);
            mCol += vec3(0.03, 0.15, 0.11) * auAmt * (0.18 + 0.35 * litFace0);
            // Deep shadowed mist at fjord base so distant slopes sink cleanly into horizon depth
            float baseMist0 = 1.0 - smoothstep(0.0, 0.055, rd.y);
            mCol = mix(mCol, vec3(0.020, 0.034, 0.054), baseMist0 * 0.78);
            sky = mix(sky, mCol, 1.0 - smoothstep(p0 - 0.003, p0, rd.y));
        }

        float p1 = midPeakHeight(az);
        if (rd.y < p1) {
            float dAz1 = (midPeakHeight(az + 0.007) - midPeakHeight(az - 0.007)) * 30.0;
            float relY1 = sat((p1 - rd.y) / max(0.02, p1));
            float crag1 = fbm4(vec2(az * 42.0 - relY1 * 2.8, rd.y * 74.0));
            float ledge1 = 1.0 - abs(noise2(vec2(az * 58.0 + crag1 * 2.0, rd.y * 85.0)) * 2.0 - 1.0);
            float litFace1 = sat(0.42 - dAz1 * 0.42 + (crag1 - 0.48) * 0.62);
            float snowL1 = smoothstep(0.42, 0.72, litFace1 * 0.68 + ledge1 * 0.34 - relY1 * 0.12) * snAmt;
            vec3 rock1 = mix(vec3(0.010, 0.016, 0.026), vec3(0.048, 0.060, 0.078), crag1);
            vec3 snowCol1 = mix(vec3(0.13, 0.19, 0.26), vec3(0.38, 0.47, 0.56), litFace1);
            vec3 nearM = mix(rock1, snowCol1, snowL1);
            nearM += vec3(0.02, 0.12, 0.09) * auAmt * (0.15 + 0.30 * litFace1);
            // Deep shadowy fjord trough along the vanishing water line
            float troughShadow = 1.0 - smoothstep(0.0, 0.038, rd.y);
            nearM = mix(nearM, vec3(0.010, 0.018, 0.030), troughShadow * 0.85);
            sky = mix(sky, nearM, 1.0 - smoothstep(p1 - 0.0025, p1, rd.y));
        }
    }
    return sky;
}

// Gently curving narrow Norwegian fjord channel centerline
float fjordCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

// Steep glacial granite fjord cliff wall heightfield with bounded Lipschitz slope
float evalFjordHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float lx = abs(xz.x - fjordCenterX(pzLin));
    float wallDist = max(0.0, lx - 4.95);
    float talus = smoothstep(0.0, 2.3, wallDist) * 1.10;
    float steepClimb = pow(max(0.0, wallDist - 0.48), 1.18) * 1.68;
    float buttress = (0.78 * sin(pzLin * (TAU / 12.0) + 0.5) + 0.42 * cos(pzLin * (TAU / 6.0) - 0.8)) * smoothstep(0.7, 3.8, wallDist);
    float ledge = 0.44 * sin(wallDist * 2.1 + 0.8 * sin(pzLin * (TAU / 12.0))) * smoothstep(0.4, 3.4, wallDist);
    float crag = (noise2Z(vec2(xz.x * 0.5, pzLin * 0.5), 12.0) - 0.44) * 2.15 * smoothstep(0.2, 2.2, wallDist);
    float fineCrag = (noise2Z(vec2(xz.x * 1.5, pzLin * 1.5), 36.0) - 0.5) * 0.52 * smoothstep(0.15, 1.4, wallDist);
    return -0.24 + talus + steepClimb + buttress + ledge + crag + fineCrag;
}

// Safe Lipschitz-bounded heightfield raymarch with fast open-channel advance
float traceCliffs(vec3 eye, vec3 ray, float maxDist, float zScroll, bool isRefl) {
    if (ray.y > 0.68) {
        return maxDist;
    }
    float tm = isRefl ? 0.45 : 0.75;
    float lastT = tm;
    int maxS = isRefl ? 28 : 42;
    for (int i = 0; i < 42; i++) {
        if (i >= maxS || tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        if (tm > 14.0 && p.y > 22.0 && ray.y > 0.14) { break; }
        float pzLin = p.z + zScroll;
        float lx = abs(p.x - fjordCenterX(pzLin));
        float h = evalFjordHeight(p.xz, zScroll);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= evalFjordHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        if (lx < 4.55) {
            // Inside open fjord water channel: safe distance to nearest bank wall
            float toBank = max(0.20, (4.75 - lx) * (isRefl ? 0.48 : 0.65));
            float hGap = max(0.12, (p.y - h) * (isRefl ? 0.28 : 0.35));
            tm += max(toBank, hGap) + 0.022 * tm;
        } else {
            float stepScale = isRefl ? 0.22 : 0.22;
            float stepMin = isRefl ? 0.09 : 0.08;
            tm += max(stepMin, (p.y - h) * stepScale + 0.018 * tm);
        }
    }
    return maxDist;
}

// Faceted dark charcoal-slate Norwegian granite cliff faces, crisp snow-lined ledges and cascading waterfalls
vec3 shadeCliff(vec3 p, vec3 ray, float zScroll, float t, bool isRefl) {
    float pzLin = p.z + zScroll;
    float auAmt = sat(aurora);
    float snAmt = sat(snow);

    float e = isRefl ? 0.15 : 0.07;
    float hL = evalFjordHeight(p.xz - vec2(e, 0.0), zScroll);
    float hR = evalFjordHeight(p.xz + vec2(e, 0.0), zScroll);
    float hD = evalFjordHeight(p.xz - vec2(0.0, e), zScroll);
    float hU = evalFjordHeight(p.xz + vec2(0.0, e), zScroll);
    vec3 nGeom = normalize(vec3(hL - hR, 2.0 * e, hD - hU));
    vec3 n = nGeom;

    // Multi-octave stratified metamorphic rock bands, angular chipped facets and fine scree grit
    float warp = isRefl ? 0.5 : fbm3Z(vec2(p.y * 0.85 + p.x * 0.30, pzLin * 0.5), 12.0);
    float strata = isRefl ? noise2Z(vec2(p.y * 2.4, pzLin * 1.0), 24.0) : fbm3Z(vec2(p.y * 2.8 - p.x * 0.55 + warp * 1.4, pzLin * 1.5), 36.0);
    float fissure = isRefl ? 0.5 : fbm3Z(vec2(p.y * 1.2 + p.x * 0.9, pzLin * 3.0), 72.0);
    float grit = isRefl ? 0.5 : noise2Z(vec2(p.y * 9.5 + p.x * 5.0, pzLin * 6.0), 144.0);
    float microGrit = isRefl ? 0.5 : noise2Z(vec2(p.y * 19.0 - p.x * 7.5, pzLin * 12.0), 288.0);
    // Fine angular chipped granite octave creating crisp sharp rock planes and discontinuous snow pockets
    float chipRaw = isRefl ? 0.5 : noise2Z(vec2(p.y * 32.0 + p.x * 18.0 + strata * 2.5, pzLin * 18.0), 432.0);
    float chipFacet = abs(chipRaw * 2.0 - 1.0);
    float sharpBreak = smoothstep(0.28, 0.72, chipFacet);

    float crackMask = smoothstep(0.18, 0.44, strata) * smoothstep(0.16, 0.42, fissure);
    if (!isRefl) {
        float dStrata = (strata - 0.5) * 0.74;
        float dFiss = (fissure - 0.5) * 0.62;
        float dChip = (chipRaw - 0.5) * 0.52 + (sharpBreak - 0.5) * 0.36;
        float dGrit = (grit - 0.5) * 0.32 + (microGrit - 0.5) * 0.24;
        n = normalize(n + vec3(dFiss + dChip * 0.75 + dGrit * 0.6, dStrata + dChip * 0.65 + dGrit * 0.5, (warp - 0.5) * 0.38 + dChip * 0.55 + dGrit));
    }

    // Deep dark charcoal-slate Norwegian gneiss with crisp angular mineral facets and edge wear
    float rockTone = sat(strata * 0.34 + fissure * 0.20 + grit * 0.16 + microGrit * 0.14 + sharpBreak * 0.16);
    float edgeWear = smoothstep(0.55, 0.84, sharpBreak * 0.55 + strata * 0.45) * smoothstep(0.18, 0.68, abs(n.x));
    vec3 darkBasalt = vec3(0.007, 0.010, 0.014);
    vec3 slateRock = vec3(0.072, 0.080, 0.090);
    vec3 granite = mix(darkBasalt, slateRock, rockTone) * (0.34 + 0.66 * crackMask);
    granite += vec3(0.048, 0.054, 0.064) * edgeWear;

    // Discontinuous granular white snow catching angular ledges and rocky scree clefts
    float snowBreak = smoothstep(0.30, 0.62, chipFacet * 0.52 + microGrit * 0.48);
    float shelfSnow = smoothstep(0.47, 0.58, nGeom.y + (strata - 0.50) * 0.28 + (chipRaw - 0.5) * 0.22) * (0.35 + 0.65 * snowBreak) * snAmt;
    float screeSnow = (1.0 - smoothstep(0.12, 2.7, p.y)) * smoothstep(0.30, 0.48, nGeom.y + (grit - 0.48) * 0.24) * smoothstep(0.38, 0.60, warp * 0.45 + microGrit * 0.30 + chipFacet * 0.25) * snAmt * 0.90;
    float highDust = smoothstep(7.5, 13.5, p.y) * smoothstep(0.34, 0.52, nGeom.y + (strata - 0.48) * 0.25) * snowBreak * snAmt * 0.72;
    float snowMask = sat(max(max(shelfSnow, screeSnow), highDust));
    vec3 snowCol = mix(vec3(0.32, 0.40, 0.48), vec3(0.68, 0.75, 0.82), sat(0.35 + 0.65 * sharpBreak));
    vec3 baseCol = mix(granite, snowCol, snowMask);

    // Slender cascading moonlit silver waterfalls pouring vertically down periodic cliff chutes
    float wfZ = wrapMod(pzLin - 9.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    float wfWidth = 0.22 + 0.08 * sin(p.y * 0.9 + warp * 4.5);
    float wfMask = exp(-sq(wfZ / max(0.09, wfWidth))) * smoothstep(0.0, 0.65, p.y) * (1.0 - smoothstep(10.0, 14.0, p.y));
    float wfStream = 0.55 + 0.45 * sin(p.y * 6.2 + t * 2.0 + grit * 6.0);
    vec3 wfCol = vec3(0.48, 0.58, 0.68) * wfStream + vec3(0.06, 0.24, 0.18) * auAmt;
    baseCol = mix(baseCol, wfCol, sat(wfMask * 0.88));

    // Directional Arctic moonlight, subtle emerald-violet aurora fill and soft cyan waterline bounce
    vec3 moonDir = normalize(vec3(-0.32, 0.76, 0.56));
    float diff = sat(dot(n, moonDir));
    float rim = pow(1.0 - sat(dot(n, -ray)), 3.8) * (0.25 + 0.75 * sat(n.y + 0.35));
    vec3 moonKey = vec3(0.32, 0.39, 0.49) * diff * (0.48 + 0.52 * crackMask);
    vec3 starAmb = vec3(0.09, 0.13, 0.21) * (0.22 + 0.78 * sat(n.y * 0.5 + 0.5)) * (0.48 + 0.52 * crackMask);
    vec3 auLight = mix(vec3(0.04, 0.28, 0.19), vec3(0.16, 0.10, 0.28), sat(p.y / 14.0)) * (0.20 + 0.80 * sat(n.y * 0.5 + 0.5)) * auAmt;
    float waterBounce = exp(-max(0.0, p.y) * 0.95) * sat(biolum);
    vec3 bioBounce = vec3(0.02, 0.28, 0.44) * waterBounce * 0.26;

    vec3 lit = baseCol * (moonKey + starAmb + auLight + bioBounce);
    lit += vec3(0.04, 0.08, 0.11) * rim * (0.35 + 0.65 * auAmt) * (1.0 - snowMask * 0.6);
    return lit;
}

// Glassy midnight fjord water reflecting aurora and winding electric-cyan bioluminescent ribbon
vec3 shadeFjordWater(vec3 p, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float nearBoost = 1.0 + 0.85 * exp(-p.z * 0.14);
    float ripAmp = (0.014 + 0.036 * sat(ripples)) * nearBoost;
    float bioAmt = sat(biolum);
    float cx = fjordCenterX(pzLin);

    float w1 = sin(pzLin * (TAU / 4.0) - t * 2.0 + sin(p.x * 1.1)) * 0.45;
    float w2 = noise2Z(vec2(p.x * 2.0 + 0.22 * cos(t), pzLin * 2.0), 48.0) - 0.5;
    float w3 = noise2Z(vec2(p.x * 5.2 - 0.28 * sin(t), pzLin * 4.0), 96.0) - 0.5;
    float w4 = noise2Z(vec2(p.x * 11.0 + 0.18 * sin(t), pzLin * 8.0), 192.0) - 0.5;
    vec3 wn = normalize(vec3((w2 * 0.42 + w3 * 0.36 + w4 * 0.22) * ripAmp * 0.78, 1.0, (w1 * 0.40 + w2 * 0.52 + w3 * 0.45 + w4 * 0.32) * ripAmp * 1.50));

    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.012, bounce.y);
    bounce = normalize(bounce);

    vec3 skyRefl = evalArcticSky(bounce, t, true);
    vec3 reflCol = skyRefl;
    float rT = traceCliffs(p + vec3(0.0, 0.02, 0.0), bounce, 44.0, zScroll, true);
    if (rT < 44.0) {
        vec3 hitP = p + bounce * rT;
        vec3 cliffRefl = shadeCliff(hitP, bounce, zScroll, t, true);
        // Smooth hit-confidence fade near grazing cliff crests and trace limit eliminates hard reflection shards
        float hAbove = evalFjordHeight(hitP.xz + bounce.xz * 0.45, zScroll) - (hitP.y + bounce.y * 0.45);
        float crestSoft = smoothstep(-0.35, 1.15, hAbove);
        float distFade = 1.0 - smoothstep(22.0, 41.0, rT);
        float slopeRough = 1.0 - sat((abs(wn.x) + abs(wn.z)) * 3.8);
        float reflConf = sat(crestSoft * distFade * (0.45 + 0.55 * slopeRough));
        reflCol = mix(skyRefl * 0.82, cliffRefl, reflConf);
    }

    vec3 deepAbyss = vec3(0.004, 0.010, 0.018);
    float fres = mix(0.20, 0.94, pow(1.0 - sat(dot(wn, -ray)), 2.5));
    vec3 col = mix(deepAbyss, reflCol * 0.92, fres);

    if (bioAmt > 0.01) {
        float wakeCurve = cx + 0.72 * sin(pzLin * (TAU / PERIOD_Z) * 2.0 + 0.8) + 0.28 * cos(pzLin * (TAU / 8.0));
        float dWake = abs(p.x - wakeCurve);
        float swirl1 = fbm3Z(vec2((p.x - wakeCurve) * 2.4 + 0.32 * sin(t), pzLin * 1.5), 36.0);
        float swirl2 = noise2Z(vec2(p.x * 6.0 + swirl1 * 2.6, pzLin * 4.0), 96.0);
        float filament = pow(1.0 - sat(abs(swirl1 - 0.50) * 4.8), 3.4) * (0.45 + 0.55 * swirl2);
        float wakeEnv = exp(-sq(dWake / (0.44 + 0.025 * p.z))) * exp(-p.z * 0.028);
        float shoreDist = abs(abs(p.x - cx) - 4.75);
        float shoreGlow = exp(-shoreDist * 3.4) * pow(sat(swirl2), 3.2) * exp(-p.z * 0.045) * 0.35;
        float microSpark = smoothstep(0.80, 0.96, noise2Z(vec2(p.x * 16.0 + 0.25 * cos(t), pzLin * 14.0), 336.0)) * wakeEnv;

        float bioIntensity = (wakeEnv * (0.06 + 1.45 * filament) + shoreGlow + microSpark * 0.95) * bioAmt;
        vec3 bioCol = mix(vec3(0.02, 0.52, 1.25), vec3(0.24, 1.55, 2.20), sat(filament + microSpark));
        col += bioCol * bioIntensity * 0.95;
    }

    return col;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float dShift = (sat(drift) - 0.5) * 1.6 + 0.14 * sin(t);
    vec3 eye = vec3(fjordCenterX(zScroll) * 0.35 + dShift, 1.05 + (sat(altitude) - 0.5) * 0.65 + 0.04 * cos(2.0 * t), 0.0);
    vec3 lookAt = vec3(fjordCenterX(zScroll + 16.0) * 0.30 + dShift * 0.25, 2.35 + (sat(altitude) - 0.5) * 0.35, 20.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    float waterT = 66.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    float maxT = min(waterT + 0.1, 58.0);
    float cliffT = traceCliffs(eye, ray, maxT, zScroll, false);

    vec3 skyCol = evalArcticSky(ray, t, true);
    vec3 col = skyCol;
    float depth = 66.0;

    if (cliffT < maxT && cliffT < waterT) {
        depth = cliffT;
        vec3 cliffCol = shadeCliff(eye + ray * cliffT, ray, zScroll, t, false);
        float haze = 1.0 - exp(-max(0.0, depth - 10.0) * 0.020);
        vec3 hazeCol = vec3(0.016, 0.036, 0.060) + vec3(0.014, 0.060, 0.050) * sat(aurora);
        cliffCol = mix(cliffCol, hazeCol, haze * 0.62);
        // Smooth distance dissolve into sky and alpine backdrop before trace ceiling
        float farFade = smoothstep(42.0, 57.5, cliffT);
        col = mix(cliffCol, skyCol, farFade);
    } else if (waterT < 58.0) {
        depth = waterT;
        vec3 watCol = shadeFjordWater(eye + ray * waterT, ray, zScroll, t);
        float haze = 1.0 - exp(-max(0.0, depth - 12.0) * 0.022);
        vec3 hazeCol = vec3(0.014, 0.030, 0.052) + vec3(0.010, 0.048, 0.042) * sat(aurora);
        watCol = mix(watCol, hazeCol, haze * 0.68);
        float farWatFade = smoothstep(46.0, 57.8, waterT);
        col = mix(watCol, skyCol, farWatFade);
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float sunlight;
uniform float clouds;
uniform float wind;
uniform float lichen;
uniform float haze;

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

float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// Low windswept steppe ridge height running gently along the megalith alignment.
float steppeHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float ridgeX = 2.0 + 0.55 * sin(a);
    float ridge = 1.05 * exp(-sq((xz.x - ridgeX) * 0.14));
    float roll = 0.22 * sin(a + xz.x * 0.12) + 0.12 * cos(2.0 * a - xz.x * 0.20);
    return ridge + roll;
}

// Dramatic golden-hour Eurasian steppe sky with brooding slate cumulus clouds and controlled low sunset
vec3 evalSteppeSky(vec3 rd, vec3 sunDir, float t) {
    float sBoost = 0.55 + 0.60 * sat(sunlight);
    float cAmt = sat(clouds);
    float up = sat(rd.y);
    float sunDot = sat(dot(rd, sunDir));

    vec3 zenCol = vec3(0.028, 0.072, 0.185);
    vec3 midCol = mix(vec3(0.11, 0.18, 0.30), vec3(0.42, 0.28, 0.15) * sBoost, pow(sunDot, 2.0));
    vec3 horCol = mix(vec3(0.24, 0.25, 0.28), vec3(0.60, 0.37, 0.16) * sBoost, pow(sunDot, 1.55));
    vec3 sky = mix(horCol, midCol, smoothstep(0.01, 0.22, up));
    sky = mix(sky, zenCol, smoothstep(0.18, 0.65, up));

    // Crisp low golden-hour sunset orb and subtle horizon sunburst
    sky += vec3(0.46, 0.25, 0.08) * pow(sunDot, 16.0) * 0.24 * sBoost;
    sky += vec3(0.95, 0.58, 0.22) * pow(sunDot, 110.0) * 0.45 * sBoost;
    float sunDisc = smoothstep(0.99945, 0.99985, dot(rd, sunDir));
    sky += vec3(2.10, 1.55, 0.80) * sunDisc * sBoost;

    // Dramatic billowing multi-bank storm cumulus clouds backlit gold around the sunset break
    if (rd.y > 0.01 && cAmt > 0.01) {
        vec2 cUV = rd.xz / (rd.y + 0.115);
        vec2 cDrift = vec2(0.14 * sin(t), 0.09 * cos(t));
        float warp = fbm4(cUV * vec2(0.32, 0.40) + cDrift * 0.5 + vec2(3.1, -1.7));
        float c1 = fbm4(cUV * vec2(0.54, 0.72) + cDrift + vec2(warp * 1.5, -warp * 1.2));
        float c2 = fbm4(cUV * vec2(1.55, 1.95) - cDrift * 0.8 + vec2(c1 * 1.7, -c1 * 1.3));
        float c3 = noise2(cUV * 4.8 + vec2(c2 * 2.6, c1 * 2.0));
        // Directional cloud density offset toward sunset gives sculpted 3D storm cumulus billows.
        float cLit = fbm4(cUV * vec2(0.54, 0.72) + cDrift + vec2(warp * 1.5 - 0.18, -warp * 1.2 - 0.08));
        float lobeShade = sat(0.50 + (c1 - cLit) * 3.8 + (c2 - 0.5) * 0.65);
        float bankShape = c1 * 0.50 + c2 * 0.34 + c3 * 0.16;
        float sunClear = exp(-sq((rd.x - sunDir.x) * 3.5)) * (1.0 - smoothstep(0.02, 0.19, rd.y));
        float cMask = smoothstep(0.30, 0.56, bankShape - sunClear * 0.42) * smoothstep(0.01, 0.075, rd.y) * cAmt;
        float billowTop = smoothstep(0.26, 0.76, lobeShade * 0.65 + c2 * 0.25 + c3 * 0.10);
        float thinEdge = 1.0 - smoothstep(0.32, 0.62, c1);
        float edgeRim = sat(pow(sunDot, 2.2) * (0.28 + 0.95 * thinEdge) + pow(sunDot, 3.6) * billowTop * 0.72);
        vec3 stormBelly = vec3(0.018, 0.028, 0.058);
        vec3 stormMid = vec3(0.115, 0.135, 0.195);
        vec3 stormCore = mix(stormBelly, stormMid, billowTop);
        vec3 goldEdge = mix(vec3(0.76, 0.38, 0.14), vec3(1.08, 0.72, 0.34), thinEdge) * sBoost;
        vec3 cloudCol = mix(stormCore, goldEdge, sat(edgeRim * 0.88));
        sky = mix(sky, cloudCol, cMask * 0.97);
    }

    // Subtle distant undulating Eurasian steppe horizon hills
    float az = atan(rd.x, max(rd.z, 0.001));
    float farRidge = 0.022 + 0.012 * sin(az * 4.5 + 0.8) + 0.007 * noise2(vec2(az * 14.0, 2.3));
    if (rd.y < farRidge) {
        vec3 hillCol = mix(vec3(0.09, 0.11, 0.15), vec3(0.28, 0.20, 0.13) * sBoost, pow(sunDot, 2.0) * 0.65);
        sky = mix(sky, hillCol, 1.0 - smoothstep(farRidge - 0.004, farRidge, rd.y));
    }
    return sky;
}

// Weathered rough pale-granite megalithic trilithon archway and receding standing stone menhirs.
float mapMonoliths(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float ridgeX = 2.0 + 0.55 * sin(a);
    float gY = steppeHeight(vec2(ridgeX, p.z), zScroll);

    // Quick horizontal corridor bound around the megalith alignment.
    float dx = p.x - ridgeX;
    if (abs(dx) > 4.2 || p.y > gY + 6.4) { return max(abs(dx) - 3.6, p.y - (gY + 5.8)); }

    // Seamless periodic monolith bay offset so the hero trilithon frames cleanly in the foreground third
    float bayStep = 6.0;
    float pzBay = pzLin - 2.6;
    float bIdx = floor(pzBay / bayStep);
    float bMod = wrapMod(bIdx, 4.0);
    float bz = wrapMod(pzBay, bayStep) - 0.5 * bayStep;

    // Weathered glacial-eroded granite boulders: rounded shoulders, asymmetric taper, chipped flanks and gnarled rocky feet
    float erCoarse = fbm3Z(vec2(p.y * 1.1 + p.x * 0.75, pzLin * 0.75), 18.0) - 0.5;
    float erChip = fbm3Z(vec2(p.y * 2.8 - p.x * 1.9, pzLin * 2.0), 48.0) - 0.5;
    float rockCrag = 0.24 * erCoarse + 0.11 * erChip;

    if (bMod < 0.5) {
        // Hero weathered granite trilithon archway with organic tapered irregular orthostats and eroded keystone lintel
        float py = p.y - gY;
        float footFlare = 0.16 * exp(-max(0.0, py) * 1.8);
        float topRoundL = 0.14 * sq(sat((py - 2.6) / 1.4));
        float topRoundR = 0.16 * sq(sat((py - 2.7) / 1.4));
        float leanL = 0.055 * py + 0.06 * sin(py * 1.3 + 0.4);
        float leanR = -0.045 * py + 0.05 * cos(py * 1.15 - 0.6);

        vec3 qL = vec3(dx + 1.14 - leanL, py - 1.88, bz - 0.14);
        vec3 qR = vec3(dx - 1.14 - leanR, py - 1.98, bz + 0.14);
        float wL = max(0.24, 0.46 + footFlare - 0.08 * sat(py / 4.0) - topRoundL);
        float wR = max(0.28, 0.54 + footFlare - 0.09 * sat(py / 4.2) - topRoundR);
        float dLeft = (sdBox(qL, vec3(wL, 1.88, wL * 0.90)) - 0.18 + rockCrag) * 0.85;
        float dRight = (sdBox(qR, vec3(wR, 1.94, wR * 0.92)) - 0.20 + rockCrag) * 0.85;

        // Massive rough-hewn weathered granite lintel slab welded solidly atop both uprights
        float archTilt = -dx * 0.08 - 0.04 * sq(dx * 0.5);
        vec3 qTop = vec3(dx - 0.02, py - 4.14 + archTilt, bz);
        float lintelPinch = 0.07 * sq(sat(abs(dx) / 1.85));
        float dLintel = (sdBox(qTop, vec3(1.86, 0.40 - lintelPinch, 0.52)) - 0.19 + rockCrag * 0.92) * 0.85;
        return min(min(dLeft, dRight), dLintel);
    }

    // Receding row of eroded standing stone menhirs with independent shoulder bevels, leans, and flared rocky bases
    float hHash = hash21(vec2(bMod * 7.3 + 2.0, 19.1));
    float wHash = hash21(vec2(bMod * 11.7 + 5.0, 31.4));
    float sHash = hash21(vec2(bMod * 17.3 + 9.0, 43.7));
    float stoneH = 2.55 + 1.35 * hHash;
    float stoneX = (wHash - 0.5) * 1.45;
    float py = p.y - gY;
    float leanM = (sHash - 0.5) * 0.14 * py;
    float footFlare = 0.14 * exp(-max(0.0, py) * 1.9);
    float crownRatio = sat(py / stoneH);
    float crownTaper = 0.12 * sq(crownRatio);
    vec3 qM = vec3(dx - stoneX - leanM, py - stoneH * 0.48, bz);
    float radX = max(0.28, (0.38 + 0.15 * wHash) + footFlare - crownTaper);
    float radZ = max(0.26, (0.34 + 0.14 * hHash) + footFlare - crownTaper * 0.85);
    float crownErode = rockCrag * (1.0 - 0.55 * sq(crownRatio));
    return (sdBox(qM, vec3(radX, stoneH * 0.46, radZ)) - 0.18 + crownErode) * 0.85;
}

// Soft analytic shadow cast rightward onto the steppe grass by the standing stone alignment.
float evalMonolithShadow(vec3 p, vec3 sunDir, float zScroll) {
    if (p.z < -2.0 || p.z > 32.0) { return 1.0; }
    float pzLin = p.z + zScroll;
    float ridgeX = 2.0 + 0.55 * sin(pzLin * (TAU / PERIOD_Z));
    // Project point back along low sunset ray toward the monolith line at x = ridgeX.
    if (p.x < ridgeX - 0.5) { return 1.0; }
    float st = (p.x - ridgeX) / max(0.20, -sunDir.x);
    if (st < 0.0 || st > 12.0) { return 1.0; }
    vec3 sp = p + sunDir * st;
    float d = mapMonoliths(sp, zScroll);
    return smoothstep(-0.15, 0.75, d);
}

// Shade rugged lichen-crusted pale granite monoliths catching warm golden sunset rim light.
vec3 shadeMonolith(vec3 p, vec3 nIn, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float sBoost = 0.55 + 0.75 * sat(sunlight);
    float lAmt = sat(lichen);

    // Crisp rotated multi-octave triplanar granite grain, fissures, and crustose steppe lichen
    float baySeed = wrapMod(floor((pzLin - 2.6) / 6.0), 4.0);
    vec2 uvSide = vec2(wrapMod(pzLin, 6.0) * 1.85 + baySeed * 4.3, p.y * 1.85);
    vec2 uvFront = vec2(p.x * 1.85 + baySeed * 5.7, p.y * 1.85 + 2.1);
    vec2 uvTop = vec2(p.x * 1.85 + baySeed * 3.1, wrapMod(pzLin, 6.0) * 1.85 + 1.3);
    vec3 bw = abs(nIn);
    bw = pow(bw, vec3(4.0));
    bw /= max(1e-4, bw.x + bw.y + bw.z);

    float baseGrain = fbm4(uvSide * 1.2) * bw.x + fbm4(uvTop * 1.2) * bw.y + fbm4(uvFront * 1.2) * bw.z;
    float midGrain = fbm4(uvSide * 4.2 + vec2(baseGrain * 1.4, -baseGrain)) * bw.x
                   + fbm4(uvTop * 4.2 + vec2(baseGrain, baseGrain * 1.4)) * bw.y
                   + fbm4(uvFront * 4.2 + vec2(baseGrain * 1.4, -baseGrain)) * bw.z;
    float microGrit = noise2(uvSide * 18.0) * bw.x + noise2(uvTop * 18.0) * bw.y + noise2(uvFront * 18.0) * bw.z;
    float fissure = pow(1.0 - abs(midGrain * 2.0 - 1.0), 4.0);

    vec3 n = normalize(nIn + vec3((midGrain - 0.5) * 0.42 + (microGrit - 0.5) * 0.22,
                                  (baseGrain - 0.5) * 0.34 - fissure * 0.18,
                                  (midGrain - 0.5) * 0.38 + (microGrit - 0.5) * 0.20));

    vec3 graniteDark = vec3(0.068, 0.064, 0.060);
    vec3 graniteMid = vec3(0.205, 0.192, 0.172);
    vec3 granitePale = vec3(0.355, 0.325, 0.278);
    vec3 rockCol = mix(graniteDark, graniteMid, sat(baseGrain * 0.55 + midGrain * 0.45));
    rockCol = mix(rockCol, granitePale, smoothstep(0.55, 0.88, midGrain * 0.65 + microGrit * 0.35) * 0.58);
    rockCol *= (1.0 - fissure * 0.32) * (0.86 + 0.28 * microGrit);

    // Sharp irregular crusty pale sage-green and warm golden-ochre steppe lichen patches
    float lichenField = fbm4(uvFront * 2.4 + vec2(baseGrain * 1.8, midGrain)) * bw.z
                      + fbm4(uvSide * 2.4 + vec2(midGrain, -baseGrain * 1.6)) * (1.0 - bw.z);
    float sageMask = smoothstep(0.50, 0.64, lichenField + (microGrit - 0.5) * 0.16) * lAmt;
    float goldMask = smoothstep(0.58, 0.72, midGrain * 0.62 + lichenField * 0.38) * lAmt;
    rockCol = mix(rockCol, vec3(0.165, 0.235, 0.135), sageMask * 0.78);
    rockCol = mix(rockCol, vec3(0.42, 0.28, 0.092), goldMask * 0.68);

    // Dark grounded soil base occlusion near steppe roots
    float gY = steppeHeight(p.xz, zScroll);
    float baseAO = smoothstep(-0.05, 0.65, p.y - gY);
    rockCol *= (0.36 + 0.64 * baseAO);

    float ndl = sat(dot(n, sunDir));
    float rim = pow(1.0 - sat(dot(n, -ray)), 3.0) * smoothstep(-0.1, 0.8, dot(ray, sunDir) + 0.35);
    vec3 skyAmb = mix(vec3(0.055, 0.082, 0.148), vec3(0.18, 0.19, 0.24), sat(n.y * 0.5 + 0.5));
    vec3 sunLit = vec3(2.45, 1.38, 0.50) * pow(ndl, 0.85) * sBoost;
    return rockCol * (skyAmb + sunLit) + vec3(1.15, 0.68, 0.28) * rim * sBoost * 0.32;
}

// Trace undulating steppe ground and wind-rippled backlit golden feather grass.
float traceSteppe(vec3 eye, vec3 ray, float maxDist, float zScroll) {
    if (ray.y > 0.14) { return maxDist; }
    float tm = 0.35;
    float lastT = tm;
    for (int i = 0; i < 56; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        float h = steppeHeight(p.xz, zScroll);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 3; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= steppeHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.08, (p.y - h) * 0.65 + 0.048 * tm);
    }
    return maxDist;
}

vec3 shadeSteppe(vec3 p, vec3 eye, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float sBoost = 0.55 + 0.75 * sat(sunlight);
    float wAmp = 0.35 + 0.85 * sat(wind);
    float dist = length(p - eye);
    float distAtten = exp(-dist * 0.048);

    float e = 0.08;
    float hL = steppeHeight(p.xz - vec2(e, 0.0), zScroll);
    float hR = steppeHeight(p.xz + vec2(e, 0.0), zScroll);
    float hD = steppeHeight(p.xz - vec2(0.0, e), zScroll);
    float hU = steppeHeight(p.xz + vec2(0.0, e), zScroll);
    vec3 n = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    // Wind-combed anisotropic feather-grass waves with smooth distance anti-aliasing
    float gust = 0.5 + 0.5 * sin(p.x * 0.55 + pzLin * (TAU / 12.0) - t * 2.0 + 0.75 * sin(pzLin * (TAU / 24.0)));
    float streakA = noise2Z(vec2(p.x * 1.8 - gust * wAmp * 0.55, pzLin * 4.0), 96.0);
    float streakB = noise2Z(vec2(p.x * 4.5 - gust * wAmp * 0.85, pzLin * 10.0), 240.0);
    float clump = fbm3Z(vec2(p.x * 1.2, pzLin * 1.5), 36.0);
    float detail = mix(0.5, streakA * 0.55 + streakB * 0.45, distAtten);

    // Rich deep olive-umber shadow turf beneath sweeping honey-gold and backlit amber Stipa waves
    vec3 shadowTurf = vec3(0.026, 0.036, 0.014);
    vec3 oliveGrass = vec3(0.105, 0.108, 0.036);
    vec3 honeyPlume = vec3(0.46, 0.34, 0.145) * (0.65 + 0.45 * sBoost);
    float plumeMask = smoothstep(0.28, 0.74, detail * 0.72 + clump * 0.28) * (0.45 + 0.55 * gust);

    vec3 albedo = mix(shadowTurf, oliveGrass, sat(clump * 0.58 + detail * 0.42));
    albedo = mix(albedo, honeyPlume, plumeMask * 0.68);

    float sh = evalMonolithShadow(p, sunDir, zScroll);
    float ndl = sat(dot(n, sunDir));
    float backLit = pow(sat(dot(ray, sunDir)), 2.8) * plumeMask * sh;
    vec3 skyAmb = vec3(0.095, 0.125, 0.185) * (0.45 + 0.55 * sat(n.y));
    vec3 sunLit = vec3(1.38, 0.82, 0.34) * ndl * sh * sBoost;
    return albedo * (skyAmb + sunLit) + vec3(0.95, 0.62, 0.26) * backLit * sBoost * 0.64;
}

// Dense wind-bent golden Stipa feather-grass meadow with per-tuft phase, curvature, and grounded root shadow
vec3 applyForegroundPlumes(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t, vec3 sunDir) {
    if (ray.y > 0.08 || ray.z < 0.15) { return col; }
    float sBoost = 0.55 + 0.60 * sat(sunlight);
    float wAmp = 0.35 + 0.85 * sat(wind);
    vec3 outCol = col;

    float layerStep = 0.6666667;
    float pz0 = eye.z + zScroll;
    float k0 = floor(pz0 / layerStep);
    for (int k = 17; k >= 0; k--) {
        float bIdx = k0 + float(k);
        float bMod = wrapMod(bIdx, 36.0);
        float zJit = (hash21(vec2(bMod * 5.3, 19.7)) - 0.5) * 0.34;
        float lz = (bIdx + 0.5) * layerStep + zJit - zScroll;
        float lt = (lz - eye.z) / ray.z;
        if (lt <= 0.65 || lt >= depth || lt > 12.6) { continue; }
        float rangeFade = smoothstep(0.75, 1.85, lt) * (1.0 - smoothstep(8.0, 12.2, lt));
        if (rangeFade <= 0.002) { continue; }

        vec3 lp = eye + ray * lt;
        float gY = steppeHeight(lp.xz, zScroll);
        float hAbove = lp.y - gY;
        if (hAbove < -0.04 || hAbove > 0.86) { continue; }

        // Smooth continuous wind-gust and bend variation across X (avoids vertical shear seams)
        float ch = 0.5 + 0.5 * sin(lp.x * 1.65 + bMod * 1.9 + 0.7 * cos(lp.x * 0.85 - bMod * 1.1));
        float gustPhase = t * 2.0 + bMod * (TAU / 18.0) + lp.x * 0.42 + ch * 1.6;
        float curvePow = 1.60 + 0.55 * ch;
        float bend = wAmp * (0.58 + 0.42 * sin(gustPhase)) * (0.78 + 0.42 * ch) * pow(sat(hAbove / 0.78), curvePow);
        float sx = lp.x - bend;
        float tuftIdx = floor(sx * 3.1 + bMod * 0.61);
        float tuftF = fract(sx * 3.1 + bMod * 0.61) - 0.5;
        float th = hash21(vec2(tuftIdx, bMod * 7.0 + 3.0));
        if (th < 0.14) { continue; }
        float stalkH = 0.24 + 0.52 * th;
        if (hAbove > stalkH) { continue; }

        float uH = sat(hAbove / max(0.14, stalkH));
        // Finer grass filaments with richer olive-umber roots, dark irregular tufts, and localized tip glow.
        float tuftDark = smoothstep(0.24, 0.78, noise2Z(vec2(lp.x * 1.35, (lz + zScroll) * 1.25), 30.0));
        float rootShade = smoothstep(0.0, 0.42, uH);
        float archEnv = smoothstep(0.0, 0.06, uH) * (1.0 - smoothstep(0.82, 1.0, uH));
        float fanW = mix(0.18, 0.42, uH);
        float inFan = 1.0 - smoothstep(fanW * 0.42, fanW, abs(tuftF));
        float bladeA = smoothstep(0.34, 0.84, 0.5 + 0.5 * sin(sx * 76.0 - hAbove * 28.0 + th * 19.0));
        float bladeB = smoothstep(0.28, 0.80, 0.5 + 0.5 * sin(tuftF * 48.0 + uH * 14.0 - th * 11.0));
        float filaments = max(bladeA, bladeB * 0.82);
        float alpha = inFan * archEnv * filaments * rangeFade * 0.88;
        if (alpha > 0.01) {
            float sh = evalMonolithShadow(lp, sunDir, zScroll);
            float gustLit = smoothstep(0.25, 0.82, 0.5 + 0.5 * sin(gustPhase)) * (0.35 + 0.65 * tuftDark);
            float sunGlint = pow(sat(dot(ray, sunDir)), 3.2) * smoothstep(0.52, 0.96, uH) * sh * gustLit;
            vec3 rootShadow = vec3(0.010, 0.015, 0.006);
            vec3 umberStalk = vec3(0.075, 0.064, 0.022) * (0.38 + 0.62 * tuftDark) * (0.45 + 0.55 * sh);
            vec3 midStraw = vec3(0.185, 0.145, 0.052) * (0.35 + 0.65 * gustLit) * (0.45 + 0.55 * sh);
            vec3 goldTip = vec3(0.96, 0.66, 0.28) * sBoost * (0.35 + 0.65 * sh);
            vec3 bladeCol = mix(rootShadow, umberStalk, smoothstep(0.0, 0.32, uH));
            bladeCol = mix(bladeCol, midStraw, smoothstep(0.28, 0.72, uH));
            bladeCol = mix(bladeCol, goldTip, sat(sunGlint * 1.15 + smoothstep(0.68, 0.98, uH) * 0.28 * gustLit * sh));
            outCol = mix(outCol, bladeCol, alpha);
        }
    }
    return outCol;
}

vec3 applySteppeHaze(vec3 baseCol, float dist, vec3 ray, vec3 skyCol, vec3 sunDir, float hAmt) {
    if (dist >= 159.0) { return baseCol; }
    float fog = 1.0 - exp(-max(0.0, dist - 12.0) * (0.012 + 0.022 * hAmt));
    float farDissolve = smoothstep(72.0, 152.0, dist);
    vec3 hazeCol = mix(vec3(0.18, 0.20, 0.26), vec3(0.54, 0.36, 0.18) * (0.55 + 0.60 * sat(sunlight)), pow(sat(dot(ray, sunDir)), 1.6) * 0.76);
    vec3 blendTarget = mix(hazeCol, skyCol, sat(0.35 + 0.65 * farDissolve));
    return mix(baseCol, blendTarget, sat(max(fog * 0.68, farDissolve)));
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.35 + 0.14 * sin(t);
    float eyeZ = 0.0;
    float baseG = steppeHeight(vec2(-1.6 + swayX, eyeZ), zScroll);
    vec3 eye = vec3(-1.6 + swayX, baseG + 1.30 + (sat(altitude) - 0.5) * 0.72 + 0.03 * cos(2.0 * t), eyeZ);
    vec3 lookAt = vec3(0.42 + swayX * 0.25, baseG + 2.48 + (sat(altitude) - 0.5) * 0.30, 14.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.78 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(-0.34, 0.155, 0.927));
    float hAmt = sat(haze);

    float bestT = 160.0;
    vec3 skyCol = evalSteppeSky(ray, sunDir, t);
    vec3 col = skyCol;

    float gT = traceSteppe(eye, ray, bestT, zScroll);
    if (gT < bestT) {
        bestT = gT;
        col = shadeSteppe(eye + ray * gT, eye, ray, zScroll, t, sunDir);
    }
    col = applySteppeHaze(col, bestT, ray, skyCol, sunDir, hAmt);

    // Raymarch weathered granite monolith archway and receding standing stones with bracketed refinement.
    float tm = 0.65;
    float prevT = tm;
    float monoMax = min(bestT, 62.0);
    float fgDepth = bestT;
    for (int i = 0; i < 104; i++) {
        if (tm >= monoMax) { break; }
        vec3 p = eye + ray * tm;
        float d = mapMonoliths(p, zScroll);
        float hitEps = 0.012 + 0.0005 * tm;
        if (d < hitEps) {
            float lo = prevT;
            float hi = tm;
            for (int b = 0; b < 5; b++) {
                float mid = 0.5 * (lo + hi);
                if (mapMonoliths(eye + ray * mid, zScroll) < 0.012 + 0.0005 * mid) { hi = mid; } else { lo = mid; }
            }
            vec3 hp = eye + ray * hi;
            float d0 = mapMonoliths(hp, zScroll);
            float e = 0.018;
            vec3 n = normalize(vec3(
                mapMonoliths(hp + vec3(e, 0.0, 0.0), zScroll) - d0,
                mapMonoliths(hp + vec3(0.0, e, 0.0), zScroll) - d0,
                mapMonoliths(hp + vec3(0.0, 0.0, e), zScroll) - d0
            ) + vec3(1e-6));
            float mFade = 1.0 - smoothstep(48.0, 60.5, hi);
            if (mFade > 0.01) {
                vec3 mCol = shadeMonolith(hp, n, ray, zScroll, sunDir);
                mCol = applySteppeHaze(mCol, hi, ray, skyCol, sunDir, hAmt);
                col = mix(col, mCol, mFade);
                fgDepth = min(fgDepth, hi);
            }
            break;
        }
        prevT = tm;
        float stepFloor = min(0.016 + 0.0006 * tm, hitEps * 1.1);
        tm += max(stepFloor, d * 0.72);
    }

    col = applyForegroundPlumes(eye, ray, col, fgDepth, zScroll, t, sunDir);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

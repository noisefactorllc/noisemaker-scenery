#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float swell;
uniform float squall;
uniform float horizonBreak;
uniform float spray;
uniform float basalt;
uniform float drift;
uniform float exposure;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 36.0;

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

// Integer-periodic noise along Y for seamless sea-channel traversal.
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

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

// Channel centerline winding gently between flanking columnar basalt headlands.
float channelCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.65 * sin(a) - 0.25 * cos(2.0 * a + 0.5);
}

// Columnar basalt cliff walls, stepped tidal ledges, and vaulted sea-stack arches.
float mapBasalt(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float cx = channelCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);
    float bSharp = 0.55 + 0.65 * sat(basalt);

    // Independent asymmetric flanking columnar basalt headlands with periodic coastal retreats opening the horizon.
    float sideSign = (dx < 0.0) ? -1.0 : 1.0;
    float sidePhase = (dx < 0.0) ? 0.45 : 2.35;
    float cliffW = 7.45 + 1.95 * sin(a + sidePhase) + 1.20 * cos(2.0 * a - sidePhase * 1.35);
    // Stepped coastal basalt bench widens irregularly near sea level creating dark terraced wave platforms.
    float ledgeStep = (1.0 - smoothstep(-1.6, 0.75, p.y)) * (1.45 + 0.45 * sin(a * 2.0 + sideSign * 1.4));
    float crag = (noise2Z(vec2(p.y * 0.62 + p.x * 0.44 + sideSign * 3.1, pzLin * 0.50), 18.0) * 0.68
                + noise2Z(vec2(p.y * 1.40 + p.x * 0.95, pzLin * 1.25), 45.0) * 0.32 - 0.5) * 1.15;
    float microStep = (noise2Z(vec2(p.x * 1.65 + p.y * 0.40, pzLin * 1.50), 54.0) - 0.5) * 0.34 * bSharp;
    float cliffTop = 6.6 + 2.4 * sin(a + sidePhase * 0.9 + dx * 0.14) + 1.3 * cos(2.0 * a - dx * 0.22);
    float dCliffSide = (cliffW - ledgeStep - crag - microStep) - ax;
    float dCliff = max(dCliffSide, p.y - cliffTop);

    // Recurring asymmetric tapered basalt sea-stack arches alternating left and right along the channel.
    float bayStep = 18.0;
    float pzBay = pzLin - 9.0;
    float bIdx = floor(pzBay / bayStep);
    float bMod = wrapMod(bIdx, 2.0);
    float bz = wrapMod(pzBay, bayStep) - 0.5 * bayStep;
    float archSide = (bMod < 0.5) ? -1.0 : 1.0;

    float dStacks = 20.0;
    if (abs(bz) < 4.8 && p.y < 8.5) {
        // Primary canted & sharply tapered volcanic sea-stack arch with jagged pinnacle crown.
        float sxBase = dx - archSide * (4.95 + 0.45 * bMod);
        float cantX = (p.y + 1.4) * (0.14 + 0.08 * bMod) * archSide;
        float sx = sxBase - cantX;
        float spireCrown = 2.05 * exp(-sq((sx + archSide * 0.85) * 1.35)) + 1.15 * exp(-sq((sx - archSide * 0.65) * 1.55));
        float archH = 4.25 + spireCrown;
        float hFrac = sat((p.y + 1.6) / max(1.0, archH + 1.2));
        float finHalfX = mix(2.25, 0.52, pow(max(1e-4, hFrac), 1.10));
        float finHalfZ = mix(1.32, 0.36, pow(max(1e-4, hFrac), 1.05));
        float dFin = sdBox(vec3(sx, p.y - (archH * 0.5 - 1.6), bz), vec3(finHalfX, archH * 0.5 + 1.35, finHalfZ)) - 0.16 - crag * 0.46;
        // Eroded angular wave-carved sea arch mouth with rugged vaulted shoulders.
        float archShift = sx + archSide * (0.30 - 0.16 * sat((p.y + 1.4) * 0.45));
        float mouthW = 0.96 + 0.24 * (1.0 - smoothstep(-1.4, 0.8, p.y));
        vec2 holeUV = vec2(archShift / mouthW, (p.y + 0.38) / 1.58);
        float holeRough = (noise2Z(vec2(sx * 2.8 + p.y * 2.2, pzLin * 2.0), 72.0) - 0.5) * 0.36;
        float dHole = (length(holeUV) - 1.0) * 0.98 + holeRough;
        dFin = max(dFin, -dHole);

        // Secondary detached canted basalt spire rising on the opposite side of the channel.
        float ox = dx + archSide * (5.35 - 0.35 * bMod) + archSide * (p.y + 1.2) * 0.11;
        float oz = bz - 3.4;
        float pH = 4.1 + 0.85 * bMod;
        float pFrac = sat((p.y + 1.6) / max(1.0, pH + 1.0));
        float pinW = mix(1.12, 0.22, pow(max(1e-4, pFrac), 1.15));
        float pinZ = mix(1.02, 0.24, pow(max(1e-4, pFrac), 1.10));
        float dPin = sdBox(vec3(ox, p.y - (pH * 0.5 - 1.6), oz), vec3(pinW, pH * 0.5 + 1.2, pinZ)) - 0.16 - crag * 0.36;
        dStacks = min(dFin, dPin);
    }

    return smin(dCliff, dStacks, 0.38) * 0.78;
}

// Multi-directional periodic North Atlantic ocean swell strictly seamless along PERIOD_Z and time.
float waveHeight(vec2 xz, float zScroll, float t) {
    float pzLin = xz.y + zScroll;
    float sAmp = 0.48 + 0.78 * sat(swell);
    float kz1 = TAU / 9.0;
    float kz2 = TAU / 6.0;
    float kz3 = TAU / 3.0;

    float w1 = sin(pzLin * kz1 + xz.x * 0.36 + t * 2.0);
    float w2 = sin(pzLin * kz2 - xz.x * 0.58 + t * 3.0 + 1.1);
    float w3 = sin(pzLin * kz3 + xz.x * 0.95 - t * 4.0 + 2.4);
    float w4 = cos(pzLin * (TAU / 12.0) + xz.x * 0.22 - t + 0.7);
    // Sharpened ocean swell crests with broad dark troughs.
    float ridge1 = 1.0 - abs(w1);
    float ridge2 = 1.0 - abs(w2);
    float chop = (noise2Z(vec2(xz.x * 1.4 + 0.3 * sin(t), pzLin * 1.5), 54.0) - 0.5) * 0.32;
    return -1.62 + sAmp * (0.28 * (ridge1 * ridge1 - 0.45) + 0.16 * (ridge2 * ridge2 - 0.42) + 0.08 * w3 + 0.12 * w4 + chop);
}

// Brooding North Atlantic storm clouds, golden sunset horizon break, and falling rain squall curtains.
vec3 evalSquallSky(vec3 rd, vec3 breakDir, float t) {
    float sqAmt = sat(squall);
    float hbAmt = 0.35 + 1.05 * sat(horizonBreak);
    float up = sat(rd.y);
    float az = atan(rd.x, max(rd.z, 0.001));

    // Storm zenith descending into misty slate and a dramatic golden sunset cloud break at the channel mouth.
    vec3 zenCol = vec3(0.052, 0.068, 0.095);
    vec3 midCol = vec3(0.145, 0.175, 0.215);
    vec3 horCool = vec3(0.24, 0.27, 0.30);
    vec3 sky = mix(horCool, midCol, smoothstep(0.0, 0.26, up));
    sky = mix(sky, zenCol, smoothstep(0.20, 0.72, up));

    // Golden-apricot horizon break glowing under the storm cloud deck.
    float breakGlow = exp(-sq((az - 0.04) * 2.4)) * exp(-sq(max(0.0, up - 0.025) * 9.5));
    float breakCore = exp(-sq((az - 0.04) * 4.8)) * exp(-sq(max(0.0, up - 0.018) * 16.0));
    sky += vec3(0.84, 0.62, 0.36) * breakGlow * hbAmt * 0.46;
    sky += vec3(0.88, 0.70, 0.46) * breakCore * hbAmt * 0.24;

    // Distant open North Atlantic storm sea horizon below rd.y = 0.
    if (rd.y < 0.004) {
        float seaT = 1.0 - smoothstep(-0.05, 0.004, rd.y);
        vec3 farSea = mix(vec3(0.07, 0.11, 0.14), vec3(0.22, 0.24, 0.23) + vec3(0.32, 0.25, 0.15) * breakGlow * hbAmt, exp(-seaT * 3.0));
        sky = mix(sky, farSea, seaT);
    }

    // Heavy billowing slate-indigo storm cumulus deck overhead.
    if (rd.y > 0.005) {
        vec2 cUV = rd.xz / (rd.y + 0.13);
        vec2 driftC = vec2(0.16 * sin(t), 0.10 * cos(t));
        float c1 = fbm4(cUV * vec2(0.42, 0.55) + driftC);
        float c2 = fbm4(cUV * vec2(1.15, 1.45) - driftC * 0.7 + vec2(c1 * 1.4, -c1 * 1.1));
        float cloudDens = smoothstep(0.26 - 0.12 * sqAmt, 0.74, c1 * 0.58 + c2 * 0.42);
        // Carve an opening right over the golden horizon break.
        float gap = breakGlow * 0.58;
        float deckMask = sat(cloudDens - gap) * smoothstep(0.008, 0.09, up);
        vec3 cloudBase = mix(vec3(0.042, 0.054, 0.075), vec3(0.18, 0.21, 0.25), smoothstep(0.30, 0.78, c2));
        vec3 underLit = vec3(0.76, 0.56, 0.34) * breakGlow * hbAmt * (1.0 - smoothstep(0.35, 0.78, c1));
        sky = mix(sky, cloudBase + underLit * 0.65, deckMask * 0.92);

        // Translucent falling diagonal rain squall curtains (virga) beneath the storm deck.
        if (sqAmt > 0.02) {
            float rainX = az * 14.0 + up * 4.5 + 0.18 * sin(t);
            float streaks = fbm4(vec2(rainX * 1.6, up * 2.2 - 0.15 * cos(t)));
            float rainBand = exp(-sq((az + 0.10) * 3.2)) * smoothstep(0.0, 0.03, up) * (1.0 - smoothstep(0.12, 0.26, up));
            float virga = smoothstep(0.36, 0.76, streaks) * rainBand * sqAmt;
            vec3 virgaCol = mix(vec3(0.11, 0.14, 0.18), vec3(0.32, 0.30, 0.27), breakGlow * 0.45);
            sky = mix(sky, virgaCol, virga * 0.58);
        }
    }

    return sky;
}

// Trace ocean wave heightfield with bracketed bisection for sharp storm swells.
float traceOcean(vec3 eye, vec3 ray, float maxDist, float zScroll, float t) {
    if (ray.y > 0.06) { return maxDist; }
    float tm = 0.45;
    float lastT = tm;
    for (int i = 0; i < 44; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        float h = waveHeight(p.xz, zScroll, t);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= waveHeight(pm.xz, zScroll, t)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.08, (p.y - h) * 0.58 + 0.045 * tm);
    }
    return maxDist;
}

// Shade wet dark columnar volcanic basalt cliffs with mineral fractures, salt ledges, and cliff-top turf.
vec3 shadeBasalt(vec3 p, vec3 nIn, vec3 ray, float zScroll, vec3 breakDir) {
    float pzLin = p.z + zScroll;
    float bSharp = 0.55 + 0.65 * sat(basalt);
    float hbAmt = 0.35 + 1.05 * sat(horizonBreak);

    // Triplanar volcanic rock micro-fractures and vertical cooling joints.
    vec3 bw = pow(abs(nIn), vec3(4.0));
    bw /= max(1e-4, bw.x + bw.y + bw.z);
    float gSide = fbm3Z(vec2(p.y * 1.8, pzLin * 1.5), 54.0);
    float gFront = fbm4(vec2(p.x * 1.8, p.y * 1.8));
    float gTop = fbm3Z(vec2(p.x * 1.5, pzLin * 1.5), 54.0);
    float grain = gSide * bw.x + gTop * bw.y + gFront * bw.z;
    float fine = noise2Z(vec2((p.x + p.y) * 5.0, pzLin * 4.0), 144.0);
    // Strictly vertical fine columnar basalt joints and rough angular volcanic mineral facets
    float faceZ = smoothstep(0.45, 0.68, abs(nIn.z));
    float uZ = pzLin * (48.0 / PERIOD_Z);
    float uX = p.x * 1.45;
    float fZ = fract(uZ);
    float fX = fract(uX);
    float mZ = wrapMod(floor(uZ), 48.0);
    float mX = floor(uX);
    float hZ = hash21(vec2(mZ * 7.3, floor(p.y * 0.45) * 11.1 + 3.7));
    float hX = hash21(vec2(mX * 7.3 + 5.1, floor(p.y * 0.45) * 11.1 + 3.7));
    float colH = mix(hZ, hX, faceZ);
    float colH2 = mix(hash21(vec2(mZ * 13.1, 19.7)), hash21(vec2(mX * 13.1 + 3.1, 19.7)), faceZ);
    float microFacet = noise2Z(vec2(p.x * 7.5 + p.y * 6.5, pzLin * 7.0), 252.0);
    float vJointZ = 1.0 - smoothstep(0.015, 0.075, min(fZ, 1.0 - fZ));
    float vJointX = 1.0 - smoothstep(0.015, 0.075, min(fX, 1.0 - fX));
    float vJoint = mix(vJointZ, vJointX, faceZ) * smoothstep(0.22, 0.82, microFacet);
    float facetSign = mix((fZ < 0.5) ? -1.0 : 1.0, (fX < 0.5) ? -1.0 : 1.0, faceZ);
    float colStepFreq = 0.42 + 0.35 * colH;
    float hStepFrac = fract(p.y * colStepFreq + colH2 * 4.7);
    float hCrack = (1.0 - smoothstep(0.010, 0.048, min(hStepFrac, 1.0 - hStepFrac))) * smoothstep(0.38, 0.85, colH);
    float colTone = mix(0.82, 1.20, colH * 0.55 + microFacet * 0.45);
    float localRough = sat(0.34 + 0.44 * grain + 0.28 * fine + 0.22 * microFacet - 0.14 * vJoint);

    vec3 n = normalize(nIn + vec3(
        (grain - 0.5) * 0.46 + (microFacet - 0.5) * 0.38 + facetSign * 0.16 * bSharp,
        (fine - 0.5) * 0.32 + (microFacet - 0.5) * 0.22 - hCrack * 0.20,
        (grain - 0.5) * 0.42 + (colH2 - 0.5) * 0.28 * bSharp
    ));

    // Fractured wet dark North Atlantic basalt with rough angular mineral slate facets and subtle spray moss
    float wetBand = 1.0 - smoothstep(-1.4, 1.15, p.y);
    vec3 dryRock = mix(vec3(0.052, 0.060, 0.072), vec3(0.18, 0.188, 0.192), sat(grain * 0.48 + fine * 0.32 + microFacet * 0.20)) * colTone;
    vec3 wetRock = mix(vec3(0.024, 0.032, 0.042), vec3(0.084, 0.098, 0.110), sat(grain * 0.45 + fine * 0.35 + microFacet * 0.20)) * colTone;
    vec3 albedo = mix(dryRock, wetRock, wetBand);
    albedo *= (1.0 - sat(vJoint * 0.34 + hCrack * 0.22) * bSharp);

    // Subtle wind-scoured olive sea-moss perched on upper cliff shelves.
    float cliffMoss = smoothstep(0.45, 0.80, n.y) * smoothstep(2.0, 4.8, p.y) * smoothstep(0.36, 0.74, grain);
    albedo = mix(albedo, vec3(0.068, 0.092, 0.042), cliffMoss * 0.78);

    // Lacy sea-spray residue along lower wave-battered basalt ledges.
    float tideFoam = (1.0 - smoothstep(-1.75, -1.15, p.y)) * smoothstep(0.48, 0.82, fine * 0.65 + grain * 0.35) * (0.40 + 0.65 * sat(spray));
    albedo = mix(albedo, vec3(0.54, 0.60, 0.64), tideFoam * 0.52);

    float ndl = sat(dot(n, breakDir));
    float skyDiff = 0.38 + 0.62 * sat(n.y * 0.5 + 0.5);
    float seaBounce = sat(-n.y * 0.5 + 0.5) * (1.0 - smoothstep(-1.5, 4.5, p.y));
    vec3 hVec = normalize(breakDir - ray);
    float specExp = mix(18.0, 58.0, wetBand * (1.0 - localRough * 0.55));
    float wetSpec = pow(max(1e-4, sat(dot(n, hVec))), specExp) * mix(0.03, 0.24, wetBand) * (1.0 - localRough * 0.45) * bSharp;
    float fres = pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.8) * mix(0.05, 0.18, wetBand) * (1.0 - localRough * 0.4);

    vec3 skyAmb = vec3(0.28, 0.35, 0.44) * skyDiff + vec3(0.06, 0.16, 0.17) * seaBounce * 0.55;
    vec3 warmBreak = vec3(0.95, 0.72, 0.44) * ndl * hbAmt * 0.76;
    vec3 col = albedo * (skyAmb + warmBreak);
    col += vec3(0.62, 0.60, 0.56) * wetSpec * hbAmt;
    col += vec3(0.26, 0.34, 0.42) * fres;
    return col;
}

// Shade boiling emerald-indigo North Atlantic ocean swell with lacy surf foam and golden sky glint.
vec3 shadeOcean(vec3 p, vec3 ray, float zScroll, float t, vec3 breakDir) {
    float pzLin = p.z + zScroll;
    float hbAmt = 0.35 + 1.05 * sat(horizonBreak);
    float spAmt = sat(spray);

    float e = 0.07;
    float hC = waveHeight(p.xz, zScroll, t);
    float hL = waveHeight(p.xz - vec2(e, 0.0), zScroll, t);
    float hR = waveHeight(p.xz + vec2(e, 0.0), zScroll, t);
    float hD = waveHeight(p.xz - vec2(0.0, e), zScroll, t);
    float hU = waveHeight(p.xz + vec2(0.0, e), zScroll, t);
    vec3 n = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    // Fine wind-driven capillary ripples across the swell faces.
    float ripA = noise2Z(vec2(p.x * 5.2 + 0.25 * sin(t), pzLin * 6.0), 216.0) - 0.5;
    float ripB = noise2Z(vec2(p.x * 11.5 - 0.20 * cos(t), pzLin * 12.0), 432.0) - 0.5;
    n = normalize(n + vec3(ripA * 0.16 + ripB * 0.08, 0.0, ripA * 0.14 - ripB * 0.09));

    // Deep slate-indigo ocean troughs with glowing translucent emerald-teal wave crests.
    float crestH = sat((hC + 1.68) * 1.75);
    vec3 deepWater = vec3(0.012, 0.036, 0.052);
    vec3 emeraldSSS = vec3(0.042, 0.195, 0.178);
    float sss = pow(max(1e-4, crestH), 1.5) * (0.45 + 0.55 * pow(max(1e-4, sat(dot(ray, breakDir))), 1.6));
    vec3 waterBody = mix(deepWater, emeraldSSS, sat(sss * 0.85 + crestH * 0.22));

    // Sky reflection and golden sunset horizon shimmer along the swell facets.
    vec3 reflDir = reflect(ray, n);
    reflDir.y = max(0.015, reflDir.y);
    vec3 reflSky = evalSquallSky(normalize(reflDir), breakDir, t);
    float fres = mix(0.06, 0.88, pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.4));
    vec3 col = mix(waterBody, reflSky * 0.86, fres);

    vec3 hVec = normalize(breakDir - ray);
    float glint = pow(max(1e-4, sat(dot(n, hVec))), 48.0) * hbAmt * 0.88;
    col += vec3(1.10, 0.88, 0.56) * glint;

    // Lacy whitecaps on wave crests and perforated frothy surf webs hugging basalt sea stacks and cliffs.
    float rockDist = mapBasalt(p, zScroll);
    float rockFoam = (1.0 - smoothstep(0.04, 1.95, rockDist));
    float laceA = fbm3Z(vec2(p.x * 2.4 + 0.22 * sin(t), pzLin * 2.5), 90.0);
    float laceB = noise2Z(vec2(p.x * 7.2 + laceA * 2.8, pzLin * 7.5 - laceA * 2.4), 270.0);
    float cavities = smoothstep(0.30, 0.76, noise2Z(vec2(p.x * 13.5 - laceB * 2.0, pzLin * 13.0), 468.0));
    float foamWeb = smoothstep(0.38, 0.76, laceA * 0.44 + laceB * 0.56) * (0.28 + 0.72 * cavities);
    float shoreEdge = smoothstep(0.84, 0.99, rockFoam) * (0.35 + 0.65 * cavities);
    float shoreFoam = sat(rockFoam * foamWeb * 1.15 + shoreEdge * 0.68);
    float crestFoam = smoothstep(0.62, 0.94, crestH + (laceB - 0.5) * 0.34) * (0.45 + 0.58 * spAmt) * (0.40 + 0.60 * cavities);
    float driftRibbons = smoothstep(0.68, 0.88, laceA * 0.42 + laceB * 0.58) * 0.30 * (0.45 + 0.68 * spAmt) * cavities;
    float foamMask = sat(max(shoreFoam, max(crestFoam, driftRibbons)));

    vec3 foamCol = mix(vec3(0.44, 0.54, 0.58), vec3(0.84, 0.86, 0.85) + vec3(0.16, 0.11, 0.05) * hbAmt, sat(crestH * 0.55 + 0.45));
    col = mix(col, foamCol, foamMask * 0.88);
    return col;
}

// Rising sea-spray mist plumes at arch bases and salt-haze atmospheric perspective.
vec3 applySquallAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t, vec3 breakDir) {
    float sqAmt = sat(squall);
    float spAmt = sat(spray);
    vec3 skyCol = evalSquallSky(ray, breakDir, t);
    vec3 outCol = col;

    if (depth < 84.0) {
        float fog = 1.0 - exp(-max(0.0, depth - 8.5) * (0.014 + 0.016 * sqAmt));
        float farFade = smoothstep(56.0, 82.0, depth);
        vec3 slateMist = mix(vec3(0.095, 0.125, 0.165), vec3(0.22, 0.26, 0.31), sat(ray.y * 1.8 + 0.32));
        outCol = mix(col, slateMist, sat(fog * 0.64));
        outCol = mix(outCol, skyCol, farFade);
    }

    // Billowing white sea-spray clouds bursting where swells crash into the sea-stack arch bases.
    if (spAmt > 0.02 && ray.z > 0.12) {
        float bayStep = 18.0;
        float baseIdx = floor((eye.z + zScroll - 9.0) / bayStep);
        vec3 sprayAcc = vec3(0.0);
        for (int b = 0; b < 4; b++) {
            float bIdx = baseIdx + float(b);
            float archZ = bIdx * bayStep + 9.0 - zScroll;
            float st = (archZ - eye.z) / ray.z;
            if (st <= 2.0 || st >= depth || st > 44.0) { continue; }
            vec3 sp = eye + ray * st;
            if (sp.y < -2.2 || sp.y > 2.8) { continue; }
            float cx = channelCenterX(archZ + zScroll);
            float sideDist = min(abs(sp.x - (cx - 4.2)), abs(sp.x - (cx + 4.2)));
            float plumeEnv = exp(-sq(sideDist * 0.62)) * exp(-sq((sp.y + 0.85) * 0.88));
            float puff = fbm4(vec2(sp.x * 1.1 + 0.25 * sin(t), sp.y * 1.3 - 0.35 * cos(t)));
            float feather = smoothstep(0.0, 1.4, depth - st) * smoothstep(2.0, 6.0, st) * (1.0 - smoothstep(28.0, 42.0, st));
            float dens = plumeEnv * smoothstep(0.32, 0.78, puff) * feather * spAmt;
            sprayAcc += vec3(0.56, 0.62, 0.66) * dens * 0.40;
        }
        outCol += sprayAcc;
    }

    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.45 + 0.16 * sin(t);
    float bobY = 0.10 * sin(2.0 * t);
    vec3 eye = vec3(channelCenterX(zScroll) + swayX, 1.85 + bobY, 0.0);
    vec3 lookAt = vec3(channelCenterX(zScroll + 16.0) + swayX * 0.22, 0.85, 16.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.78 + right * uv.x + up * uv.y);

    vec3 breakDir = normalize(vec3(0.06, 0.16, 0.985));

    float bestT = 85.0;
    vec3 col = evalSquallSky(ray, breakDir, t);

    // Trace boiling ocean surface first to bound cliff raymarch cleanly.
    float seaT = traceOcean(eye, ray, 84.0, zScroll, t);
    if (seaT < 83.5) {
        bestT = seaT;
        col = shadeOcean(eye + ray * seaT, ray, zScroll, t, breakDir);
    }

    // Raymarch flanking columnar basalt cliffs and vaulted sea-stack arches.
    float tm = 0.55;
    float prevT = tm;
    float rockMax = min(bestT, 72.0);
    for (int i = 0; i < 64; i++) {
        if (tm >= rockMax) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 12.0 && ray.y > 0.0) { break; }
        float d = mapBasalt(p, zScroll);
        float eps = 0.012 + 0.0006 * tm;
        if (d < eps) {
            float lo = prevT;
            float hi = tm;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                if (mapBasalt(eye + ray * mid, zScroll) < 0.012 + 0.0006 * mid) { hi = mid; } else { lo = mid; }
            }
            vec3 hp = eye + ray * hi;
            float e = 0.022;
            float d0 = mapBasalt(hp, zScroll);
            vec3 n = normalize(vec3(
                mapBasalt(hp + vec3(e, 0.0, 0.0), zScroll) - d0,
                mapBasalt(hp + vec3(0.0, e, 0.0), zScroll) - d0,
                mapBasalt(hp + vec3(0.0, 0.0, e), zScroll) - d0
            ) + vec3(1e-6));
            bestT = hi;
            col = shadeBasalt(hp, n, ray, zScroll, breakDir);
            break;
        }
        prevT = tm;
        tm += max(0.036 + 0.010 * tm, d * 0.78);
    }

    col = applySquallAtmosphere(eye, ray, col, bestT, zScroll, t, breakDir);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

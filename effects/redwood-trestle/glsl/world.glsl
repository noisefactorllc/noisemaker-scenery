#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float sunbeams;
uniform float mist;
uniform float foliage;
uniform float water;
uniform float warmth;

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

// Integer-periodic noise along Y for seamless creek traversal.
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

float sdSegment(vec3 p, vec3 a, vec3 b, float r) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - r;
}

// Gently meandering coastal redwood ravine creek centerline.
float creekCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

// Ravine terrain height: shallow pebble creek bed, protruding mossy river stones, and steep fern banks.
float ravineHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cx = creekCenterX(pzLin);
    float lx = abs(xz.x - cx);
    float bed = -0.22 * (1.0 - smoothstep(1.35, 2.35, lx));
    float bank = smoothstep(2.15, 5.4, lx) * 2.35 + smoothstep(4.8, 10.5, lx) * 3.10;
    float boulder = (noise2Z(vec2(xz.x * 0.75, pzLin * 0.75), 18.0) - 0.38) * 0.82 * smoothstep(1.3, 2.8, lx);
    float crag = (noise2Z(vec2(xz.x * 2.5, pzLin * 2.5), 60.0) - 0.5) * 0.34 * smoothstep(1.1, 2.4, lx);

    // Scattered rounded mossy river cobbles and bank stones breaking above the shallow waterline.
    float stoneBump = 0.0;
    if (lx > 0.55 && lx < 3.55) {
        vec2 sc = vec2(xz.x - cx, pzLin) / vec2(0.95, 1.50);
        vec2 ci = floor(sc);
        vec2 cf = fract(sc) - vec2(0.5);
        float czMod = wrapMod(ci.y, 16.0);
        float sh1 = hash21(vec2(ci.x * 7.1 + 13.0, czMod * 11.3 + 5.0));
        if (sh1 > 0.38) {
            float sh2 = hash21(vec2(ci.x * 13.7 + 3.0, czMod * 5.9 + 19.0));
            float sh3 = hash21(vec2(ci.x * 19.3 + 9.0, czMod * 17.1 + 2.0));
            vec2 off = (vec2(sh2, sh3) - 0.5) * 0.42;
            vec2 d = (cf - off) * vec2(0.95, 1.50);
            float rad = 0.24 + 0.28 * sh1;
            float r2 = dot(d, d) / (rad * rad);
            if (r2 < 1.0) {
                float dome = sqrt(1.0 - r2);
                float edgeMask = smoothstep(0.55, 1.10, lx) * (1.0 - smoothstep(2.55, 3.55, lx));
                stoneBump = dome * (0.24 + 0.28 * sh3) * edgeMask;
            }
        }
    }
    return bed + bank + boulder + crag + stoneBump;
}

// Sunlit coastal redwood canopy backdrop with balanced morning sky clearing and crisp conifer needles
vec3 evalCanopySky(vec3 rd, vec3 sunDir, float t) {
    float wAmt = 0.55 + 0.55 * sat(warmth);
    float fBoost = 0.55 + 0.85 * sat(foliage);
    float sunDot = sat(dot(rd, sunDir));
    vec3 skyCool = vec3(0.24, 0.40, 0.48);
    vec3 skyWarm = vec3(0.76, 0.70, 0.54) * wAmt;
    vec3 clearSky = mix(skyCool, skyWarm, pow(sunDot, 1.45));
    clearSky += vec3(0.58, 0.46, 0.26) * pow(sunDot, 18.0) * wAmt * 0.34;

    if (rd.y > -0.18) {
        vec2 cuv = rd.xz / max(0.20, max(rd.y, -0.02) + 0.24);
        float sway = 0.05 * sin(t + cuv.x * 0.6);
        float bough = fbm4(cuv * 2.6 + vec2(sway, 0.0));
        float needleA = noise2(cuv * 18.0 + vec2(bough * 2.4, -bough * 1.8));
        float needleB = noise2(cuv * 40.0 - vec2(needleA * 1.8, bough * 2.2));
        float feathery = sat(needleA * 0.55 + needleB * 0.45);
        float clearGap = exp(-sq((rd.x + 0.06) * 3.8)) * smoothstep(0.08, 0.46, rd.y) * (1.0 - smoothstep(0.46, 0.72, rd.y) * 0.45);
        float sideMass = smoothstep(0.04, 0.34, abs(rd.x + 0.05) + (bough - 0.5) * 0.30);
        float crispSprays = smoothstep(0.32, 0.60, feathery * 0.62 + bough * 0.52);
        float leafMask = sat((sideMass * 0.96 + crispSprays * 0.84) * (1.0 - clearGap * 0.58));
        vec3 deepRedwood = vec3(0.010, 0.030, 0.012) * fBoost;
        vec3 litConifer = vec3(0.105, 0.195, 0.045) * fBoost * wAmt;
        vec3 leafCol = mix(deepRedwood, litConifer, sat(feathery * 0.55 + pow(sunDot, 2.0) * 0.48));
        clearSky = mix(clearSky, leafCol, leafMask * 0.96);
    }
    // Velvety misty forest floor bank near horizon eliminates distant creek-end picket cutoff
    float lowMist = 1.0 - smoothstep(-0.02, 0.14, rd.y);
    vec3 creekMistCol = mix(vec3(0.13, 0.18, 0.13), vec3(0.38, 0.36, 0.26) * wAmt, pow(sunDot, 1.5) * 0.65);
    clearSky = mix(clearSky, creekMistCol, lowMist * 0.88);
    return clearSky;
}

// Weathered timber railroad trestle bridge SDF centered around brZ = 0.
// Returns vec2(dist, matId): 1 = weathered timber beams/braces/ties, 2 = concrete pier footing, 3 = steel rail.
vec2 mapTrestle(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float brZ = wrapMod(pzLin - 13.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    // Rotate trestle obliquely across the creek canyon.
    float cs = 0.91;
    float sn = 0.41;
    vec3 q = vec3(cs * p.x - sn * brZ, p.y, sn * p.x + cs * brZ);

    // Quick bounding slab around the trestle span.
    float dBound = max(abs(q.z) - 2.1, max(-0.8 - q.y, q.y - 8.4));
    if (dBound > 0.6) { return vec2(dBound, 1.0); }

    float deckY = 6.35;
    // Main longitudinal timber deck stringers.
    float dStringers = sdBox(vec3(q.x, q.y - (deckY - 0.16), abs(q.z) - 0.58), vec3(14.0, 0.22, 0.14));
    // Rhythmic wooden railroad crossties along the span.
    float tieX = wrapMod(q.x, 0.48) - 0.24;
    float dTies = sdBox(vec3(tieX, q.y - (deckY + 0.10), q.z), vec3(0.11, 0.08, 1.05));
    // Timber guard rails and steel running rails on top of the ties.
    float dGuard = sdBox(vec3(q.x, q.y - (deckY + 0.22), abs(q.z) - 0.86), vec3(14.0, 0.07, 0.07));
    float dRails = sdBox(vec3(q.x, q.y - (deckY + 0.25), abs(q.z) - 0.54), vec3(14.0, 0.07, 0.045));

    // Towering multi-story timber trestle bents flanking the creek opening.
    float bxAbs = abs(q.x);
    float bentDistX = abs(bxAbs - 3.65);
    float outerBentX = abs(bxAbs - 7.85);
    float dBentLocX = min(bentDistX, outerBentX);
    float dTimber = min(dStringers, min(dTies, dGuard));

    // Horizontal cap beam and mid-story girts tying all bents together.
    float dCap = sdBox(vec3(q.x, q.y - (deckY - 0.42), q.z), vec3(14.0, 0.14, 1.08));
    float dGirtHi = sdBox(vec3(q.x, q.y - 4.35, abs(q.z) - 0.82), vec3(14.0, 0.11, 0.11));
    float dGirtLo = sdBox(vec3(q.x, q.y - 2.35, abs(q.z) - 1.02), vec3(14.0, 0.11, 0.11));
    // Clear the central creek span below the upper Howe-truss chord.
    float inMainSpan = step(bxAbs, 3.45);
    float dGirtSpan = mix(min(dGirtHi, dGirtLo), dGirtHi, inMainSpan);
    dTimber = min(dTimber, min(dCap, dGirtSpan));

    // Vertical and battered bent support posts plus X-bracing inside each bent tower.
    if (dBentLocX < 1.35 && q.y > 0.1 && q.y < deckY) {
        float bCenterX = (bentDistX < outerBentX) ? 3.65 : 7.85;
        float lx = bxAbs - bCenterX;
        float batterZ = 0.62 + 0.55 * sat((deckY - q.y) / deckY);
        float dPostOuter = sdBox(vec3(abs(lx) - 0.58, q.y - deckY * 0.5, abs(q.z) - batterZ), vec3(0.11, deckY * 0.5, 0.11));
        float dPostInner = sdBox(vec3(abs(lx) - 0.58, q.y - deckY * 0.5, abs(q.z) - 0.34), vec3(0.10, deckY * 0.5, 0.10));
        // Continuous explicit multi-story diagonal X-sway braces across front and back faces of each bent tower.
        vec3 pBr = vec3(abs(lx), q.y, abs(q.z));
        float b1 = sdSegment(pBr, vec3(0.0, 1.35, batterZ), vec3(0.58, 0.35, batterZ), 0.085);
        float b2 = sdSegment(pBr, vec3(0.0, 1.35, batterZ), vec3(0.58, 2.35, batterZ), 0.085);
        float b3 = sdSegment(pBr, vec3(0.0, 3.35, batterZ), vec3(0.58, 2.35, batterZ), 0.085);
        float b4 = sdSegment(pBr, vec3(0.0, 3.35, batterZ), vec3(0.58, 4.35, batterZ), 0.085);
        float b5 = sdSegment(pBr, vec3(0.0, 5.25, batterZ), vec3(0.58, 4.35, batterZ), 0.085);
        float b6 = sdSegment(pBr, vec3(0.0, 5.25, batterZ), vec3(0.58, 6.10, batterZ), 0.085);
        float dXBrace = min(min(min(b1, b2), min(b3, b4)), min(b5, b6));
        dTimber = min(dTimber, min(min(dPostOuter, dPostInner), dXBrace));
    }

    // Center-span timber truss diagonals above the creek channel.
    if (bxAbs < 3.65 && q.y > 4.25 && q.y < deckY) {
        vec3 pSpan = vec3(bxAbs, q.y, abs(q.z));
        float dTruss1 = sdSegment(pSpan, vec3(0.0, 6.10, 0.78), vec3(1.85, 4.35, 0.78), 0.11);
        float dTruss2 = sdSegment(pSpan, vec3(1.85, 6.10, 0.78), vec3(3.60, 4.35, 0.78), 0.11);
        float dTruss3 = sdSegment(pSpan, vec3(1.85, 6.10, 0.78), vec3(1.85, 4.35, 0.78), 0.095);
        dTimber = min(dTimber, min(dTruss1, min(dTruss2, dTruss3)));
    }

    // Concrete stone pier footings grounding the creek-bank bents.
    float dPier = sdBox(vec3(bentDistX, q.y - 0.22, q.z), vec3(0.85, 0.42, 1.42));

    vec2 best = vec2(dTimber, 1.0);
    if (dPier < best.x) { best = vec2(dPier, 2.0); }
    if (dRails < best.x) { best = vec2(dRails, 3.0); }
    return best;
}

// Trace weathered timber trestle span and return distance, normal, and shaded color.
bool traceTrestle(vec3 eye, vec3 ray, float tMax, float zScroll, vec3 sunDir, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    float tm = 0.55;
    float prevTm = tm;
    float wAmt = 0.55 + 0.65 * sat(warmth);
    for (int i = 0; i < 64; i++) {
        if (tm >= tMax) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 8.6 && ray.y > 0.0) { break; }
        vec2 res = mapTrestle(p, zScroll);
        float hitEps = 0.008 + 0.0006 * tm;
        if (res.x < hitEps) {
            float lo = prevTm;
            float hi = tm;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                vec2 mRes = mapTrestle(eye + ray * mid, zScroll);
                if (mRes.x < 0.008 + 0.0006 * mid) { hi = mid; } else { lo = mid; }
            }
            tm = hi;
            p = eye + ray * tm;
            res = mapTrestle(p, zScroll);
            float e = 0.014;
            float d0 = res.x;
            vec3 n = normalize(vec3(
                mapTrestle(p + vec3(e, 0.0, 0.0), zScroll).x - d0,
                mapTrestle(p + vec3(0.0, e, 0.0), zScroll).x - d0,
                mapTrestle(p + vec3(0.0, 0.0, e), zScroll).x - d0
            ) + vec3(1e-6));
            float pzLin = p.z + zScroll;
            float grain = fbm3Z(vec2((p.x + p.y) * 5.0, pzLin * 2.0), 48.0);
            float moss = smoothstep(0.32, 0.78, n.y) * smoothstep(0.38, 0.78, noise2Z(vec2(p.x * 4.0, pzLin * 4.0), 96.0));

            vec3 albedo;
            if (res.y < 1.5) {
                albedo = mix(vec3(0.068, 0.056, 0.044), vec3(0.165, 0.140, 0.108), grain);
                albedo = mix(albedo, vec3(0.045, 0.095, 0.028) * (0.55 + 0.85 * sat(foliage)), moss * 0.52);
            } else if (res.y < 2.5) {
                albedo = mix(vec3(0.09, 0.092, 0.086), vec3(0.19, 0.195, 0.182), grain);
                albedo = mix(albedo, vec3(0.040, 0.105, 0.025), sat(moss * 0.85 + (1.0 - smoothstep(0.0, 0.55, p.y)) * 0.45));
            } else {
                albedo = vec3(0.16, 0.17, 0.18);
            }

            float ndl = sat(dot(n, sunDir));
            float rim = pow(1.0 - sat(dot(n, -ray)), 3.4) * smoothstep(0.1, 0.85, dot(ray, sunDir) + 0.30);
            vec3 amb = mix(vec3(0.075, 0.105, 0.072), vec3(0.22, 0.26, 0.18), sat(n.y * 0.5 + 0.5));
            vec3 sunLit = vec3(1.55, 1.18, 0.68) * ndl * wAmt * 0.95;
            vec3 col = albedo * (amb + sunLit) + vec3(0.68, 0.52, 0.26) * rim * wAmt * 0.11;
            outT = tm;
            outCol = col;
            return true;
        }
        prevTm = tm;
        tm += max(0.016, res.x * 0.58);
    }
    return false;
}

// Trace towering furrowed coastal redwood trunks flanking the ravine.
bool traceRedwoods(vec3 eye, vec3 ray, float tMax, float zScroll, vec3 sunDir, bool isRefl, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    if (ray.z < 0.04) { return false; }

    float wAmt = 0.55 + 0.70 * sat(warmth);
    float fBoost = 0.55 + 0.85 * sat(foliage);
    float rowStep = 4.0;
    float pzStart = eye.z + zScroll;
    float r0 = floor(pzStart / rowStep);
    int maxRows = isRefl ? 5 : 9;
    bool hit = false;

    for (int rk = 0; rk < 9; rk++) {
        if (rk >= maxRows) { break; }
        float rIdx = r0 + float(rk);
        float rowZ = (rIdx + 0.5) * rowStep - zScroll;
        if (rowZ < eye.z - 1.2 || rowZ > eye.z + 34.0) { continue; }
        float approxT = (rowZ - eye.z) / ray.z;
        if (approxT >= outT) { break; }

        float rMod = wrapMod(rIdx, 6.0);
        float rpz = rowZ + zScroll;
        float cx = creekCenterX(rpz);
        vec3 approxP = eye + ray * approxT;
        float side = (approxP.x - cx < 0.0) ? -1.0 : 1.0;

        for (int ci = 0; ci < 2; ci++) {
            if (isRefl && ci > 0) { break; }
            float fc = float(ci);
            float h1 = hash21(vec2(rMod * 7.3 + fc * 3.1, side * 19.0 + 5.0));
            float h2 = hash21(vec2(rMod * 11.7 + fc * 5.9, side * 29.0 + 13.0));
            float h3 = hash21(vec2(rMod * 17.1 + fc * 9.3, side * 37.0 + 7.0));

            float tx = cx + side * (4.15 + fc * 2.55 + 1.15 * (h1 - 0.5));
            float tz = rowZ + (h2 - 0.5) * 2.1;
            if (tz < eye.z - 0.4) { continue; }

            // Avoid colliding directly with the trestle deck zone.
            float brZ = wrapMod(tz + zScroll - 13.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
            if (abs(brZ) < 1.55) { continue; }

            float rad = 0.44 + 0.34 * h3;
            float radBound = isRefl ? rad : rad * 1.62;
            vec2 oc = eye.xz - vec2(tx, tz);
            float qa = dot(ray.xz, ray.xz);
            if (qa < 1e-5) { continue; }
            float qb = dot(oc, ray.xz);
            float qc = dot(oc, oc) - radBound * radBound;
            float disc = qb * qb - qa * qc;
            if (disc < 0.0) { continue; }
            float sDisc = sqrt(disc);
            float tNear = max(0.25, (-qb - sDisc) / qa);
            float tFar = min(outT, (-qb + sDisc) / qa);
            if (tNear >= tFar) { continue; }

            float ht = -1.0;
            float leanSlope = (h2 - 0.5) * 0.042;
            float leanZ = (h1 - 0.5) * 0.024;
            if (isRefl) {
                ht = tNear;
            } else {
                // Refine intersection against organically leaning, buttress-flared coastal redwood trunk.
                float stepT = tNear;
                float prevS = stepT;
                for (int k = 0; k < 8; k++) {
                    if (stepT > tFar) { break; }
                    vec3 sp = eye + ray * stepT;
                    float py = max(0.0, sp.y - 0.15);
                    vec2 center = vec2(tx + leanSlope * py + 0.06 * sin(py * 0.65 + h1 * 8.0), tz + leanZ * py);
                    vec2 rel = sp.xz - center;
                    float angS = atan(rel.y, rel.x);
                    float flare = 0.56 * exp(-py * 0.85) * (0.64 + 0.36 * cos(angS * 5.0 + h1 * 14.0));
                    float flute = 0.045 * sin(angS * 9.0 + py * 0.5 + h3 * 10.0);
                    float rEff = rad * (1.0 + flare + flute - 0.018 * min(py, 10.0));
                    float dCyl = length(rel) - rEff;
                    if (dCyl <= 0.015) {
                        float lo = prevS;
                        float hi = stepT;
                        for (int b = 0; b < 3; b++) {
                            float mid = 0.5 * (lo + hi);
                            vec3 mp = eye + ray * mid;
                            float mpy = max(0.0, mp.y - 0.15);
                            vec2 mc = vec2(tx + leanSlope * mpy + 0.06 * sin(mpy * 0.65 + h1 * 8.0), tz + leanZ * mpy);
                            vec2 mrel = mp.xz - mc;
                            float mang = atan(mrel.y, mrel.x);
                            float mfl = 0.56 * exp(-mpy * 0.85) * (0.64 + 0.36 * cos(mang * 5.0 + h1 * 14.0));
                            float mft = 0.045 * sin(mang * 9.0 + mpy * 0.5 + h3 * 10.0);
                            if (length(mrel) - rad * (1.0 + mfl + mft - 0.018 * min(mpy, 10.0)) <= 0.0) { hi = mid; } else { lo = mid; }
                        }
                        ht = hi;
                        break;
                    }
                    prevS = stepT;
                    stepT += max(0.08, dCyl * 0.85);
                }
            }
            if (ht <= 0.25 || ht >= outT) { continue; }

            vec3 hp = eye + ray * ht;
            if (hp.y < -0.5 || hp.y > 28.0) { continue; }

            float hpy = max(0.0, hp.y - 0.15);
            vec2 hCenter = vec2(tx + leanSlope * hpy + 0.06 * sin(hpy * 0.65 + h1 * 8.0), tz + leanZ * hpy);
            float buttressSlope = 0.48 * rad * exp(-hpy * 0.85);
            vec3 n = normalize(vec3(hp.x - hCenter.x, buttressSlope, hp.z - hCenter.y));
            float ang = atan(n.z, n.x);
            // Deep vertical fibrous redwood bark ridges and warm cinnamon furrows.
            float furrow = fbm4(vec2(ang * 14.0 + h1 * 9.0, hp.y * 0.95));
            float fineBark = noise2(vec2(ang * 34.0, hp.y * 3.8));
            float ridge = smoothstep(0.24, 0.74, furrow * 0.68 + fineBark * 0.32);
            vec3 nBump = normalize(n + vec3(-n.z, 0.0, n.x) * (furrow - 0.5) * 0.55);

            vec3 barkDark = vec3(0.042, 0.022, 0.014);
            vec3 barkCinn = vec3(0.205, 0.108, 0.062);
            vec3 barkCol = mix(barkDark, barkCinn, ridge);
            float baseMoss = (1.0 - smoothstep(0.4, 2.8, hp.y)) * smoothstep(0.38, 0.76, fineBark);
            barkCol = mix(barkCol, vec3(0.036, 0.095, 0.022) * fBoost, baseMoss * 0.72);

            float ndl = sat(dot(nBump, sunDir));
            float rim = pow(1.0 - sat(dot(nBump, -ray)), 2.5) * smoothstep(-0.1, 0.9, dot(ray, sunDir) + 0.3);
            vec3 amb = vec3(0.09, 0.13, 0.08) * (0.45 + 0.55 * smoothstep(0.0, 5.0, hp.y));
            vec3 sunLit = vec3(1.85, 1.24, 0.62) * ndl * wAmt * (0.45 + 0.55 * smoothstep(1.0, 6.0, hp.y));
            vec3 col = barkCol * (amb + sunLit) + vec3(0.85, 0.54, 0.24) * rim * wAmt * 0.28;

            outT = ht;
            outCol = col;
            hit = true;
        }
    }
    return hit;
}

// Trace rocky fern ravine banks and creek bed.
float traceRavine(vec3 eye, vec3 ray, float maxDist, float zScroll) {
    if (ray.y > 0.24) { return maxDist; }
    float tm = 0.35;
    float lastT = tm;
    for (int i = 0; i < 38; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        float h = ravineHeight(p.xz, zScroll);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 3; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= ravineHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.07, (p.y - h) * 0.65 + 0.032 * tm);
    }
    return maxDist;
}

vec3 shadeRavine(vec3 p, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float cx = creekCenterX(pzLin);
    float lx = abs(p.x - cx);
    float fBoost = 0.55 + 0.85 * sat(foliage);
    float wAmt = 0.55 + 0.70 * sat(warmth);

    float e = 0.05;
    float hL = ravineHeight(p.xz - vec2(e, 0.0), zScroll);
    float hR = ravineHeight(p.xz + vec2(e, 0.0), zScroll);
    float hD = ravineHeight(p.xz - vec2(0.0, e), zScroll);
    float hU = ravineHeight(p.xz + vec2(0.0, e), zScroll);
    vec3 n = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    float rockTex = fbm3Z(vec2(p.x * 2.5, pzLin * 2.5), 60.0);
    float cobble = noise2Z(vec2(p.x * 11.0, pzLin * 11.0), 264.0);
    float fineGrit = noise2Z(vec2(p.x * 22.0, pzLin * 22.0), 528.0);
    float fernPatch = noise2Z(vec2(p.x * 4.5, pzLin * 4.5), 108.0);
    float fernPinnae = 0.5 + 0.5 * sin((p.x - cx) * 28.0 + sin(pzLin * (23.0 * TAU / PERIOD_Z)) * 3.2) * cos(pzLin * (34.0 * TAU / PERIOD_Z) + p.x * 5.0);
    float fernMask = smoothstep(1.95, 3.15, lx) * smoothstep(0.24, 0.72, fernPatch * 0.55 + fernPinnae * 0.55);

    n = normalize(n + vec3((cobble - 0.5) * 0.38, (fineGrit - 0.5) * 0.26, (rockTex - 0.5) * 0.36));

    // Multi-tone river cobblestones, dark mossy granite boulders, rich damp cedar duff and layered sword ferns
    float boulderPatch = smoothstep(0.46, 0.76, rockTex) * (1.0 - smoothstep(1.8, 4.4, lx));
    float stoneTint = noise2Z(vec2(p.x * 8.0 + 3.1, pzLin * 8.0), 192.0);
    vec3 gravelA = vec3(0.038, 0.036, 0.034);
    vec3 gravelB = vec3(0.145, 0.132, 0.108);
    vec3 gravel = mix(gravelA, gravelB, sat(cobble * 0.50 + fineGrit * 0.28 + stoneTint * 0.22));
    vec3 darkGranite = mix(vec3(0.020, 0.024, 0.022), vec3(0.068, 0.072, 0.066), sat(cobble * 0.5 + fineGrit * 0.5));
    vec3 mossyBoulder = mix(darkGranite, vec3(0.042, 0.102, 0.020) * fBoost, smoothstep(0.32, 0.74, n.y) * smoothstep(0.34, 0.72, rockTex * 0.6 + fineGrit * 0.4));
    vec3 duff = mix(vec3(0.026, 0.016, 0.010), vec3(0.068, 0.044, 0.022), rockTex * 0.62 + fineGrit * 0.38);
    vec3 slopeCol = mix(duff, mossyBoulder, sat(smoothstep(0.32, 0.72, rockTex) * 0.75 + boulderPatch * 0.65));
    vec3 fernCol = mix(vec3(0.022, 0.075, 0.014), vec3(0.095, 0.195, 0.032), sat(fernPinnae * 0.68 + fineGrit * 0.32)) * fBoost;
    slopeCol = mix(slopeCol, fernCol, fernMask * 0.85 * (1.0 - boulderPatch * 0.65));
    vec3 albedo = mix(gravel, slopeCol, smoothstep(1.55, 2.55, lx));
    albedo = mix(albedo, mossyBoulder, boulderPatch * smoothstep(1.15, 2.15, lx) * 0.78);

    // Darken wet stones right along the creek waterline.
    float wetEdge = 1.0 - smoothstep(-0.05, 0.35, p.y);
    albedo *= mix(1.0, 0.52, wetEdge);

    // Dappled sunlight spots filtering through the redwood canopy.
    float dapple = smoothstep(0.38, 0.82, noise2Z(vec2(p.x * 1.25, pzLin * 1.25), 30.0));
    float ndl = sat(dot(n, sunDir));
    vec3 amb = vec3(0.12, 0.16, 0.11) * (0.45 + 0.55 * sat(n.y));
    vec3 sunLit = vec3(1.55, 1.18, 0.65) * ndl * (0.35 + 0.85 * dapple) * wAmt;
    return albedo * (amb + sunLit);
}

// Shallow rippling amber-brown redwood creek reflecting canopy light and trestle structure.
vec3 shadeCreekWater(vec3 p, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float wClear = sat(water);
    float wAmt = 0.55 + 0.70 * sat(warmth);

    // Gentle downstream riffles strictly periodic along Z.
    float w1 = sin(pzLin * (TAU / 3.0) + t * 2.0 + sin(p.x * 2.4)) * 0.5;
    float w2 = noise2Z(vec2(p.x * 4.0 + 0.20 * sin(t), pzLin * 6.0), 144.0) - 0.5;
    float w3 = noise2Z(vec2(p.x * 9.0, pzLin * 12.0), 288.0) - 0.5;
    vec3 wn = normalize(vec3((w2 * 0.6 + w3 * 0.4) * 0.065, 1.0, (w1 * 0.45 + w2 * 0.55 + w3 * 0.45) * 0.095));

    // Submerged river cobbles seen through shallow tannin-clear creek water.
    float bedY = ravineHeight(p.xz, zScroll);
    float depthW = clamp(-bedY, 0.03, 0.45);
    float cobble = noise2Z(vec2(p.x * 10.0 + wn.x * 0.8, pzLin * 10.0 + wn.z * 0.8), 240.0);
    vec3 bedCol = mix(vec3(0.032, 0.028, 0.018), vec3(0.115, 0.098, 0.068), cobble) * vec3(0.85, 0.92, 0.72);
    vec3 creekFloor = mix(vec3(0.018, 0.024, 0.016), bedCol, exp(-depthW * mix(5.5, 2.2, wClear)));

    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.02, bounce.y);
    bounce = normalize(bounce);

    vec3 reflCol = evalCanopySky(bounce, sunDir, t);
    float rT = 26.0;
    float trT;
    vec3 trCol;
    if (traceRedwoods(p + vec3(0.0, 0.02, 0.0), bounce, rT, zScroll, sunDir, true, trT, trCol)) {
        rT = trT;
        reflCol = trCol;
    }
    float bT;
    vec3 bCol;
    if (traceTrestle(p + vec3(0.0, 0.02, 0.0), bounce, min(rT, 22.0), zScroll, sunDir, bT, bCol)) {
        reflCol = bCol;
    }

    float fres = mix(0.12, 0.86, pow(1.0 - sat(dot(wn, -ray)), 2.8));
    vec3 col = mix(creekFloor, reflCol * 0.82, fres);
    float glint = pow(sat(dot(bounce, sunDir)), 64.0) * 1.15 * wAmt;
    col += vec3(1.35, 1.05, 0.62) * glint;
    return col;
}

// Trace multi-depth shaded arching Pacific sword-fern rosettes along both mossy creek banks.
vec3 overlayBankFerns(vec3 eye, vec3 ray, vec3 baseCol, inout float bestT, float zScroll, float t, vec3 sunDir) {
    if (ray.z < 0.10 || ray.y > 0.22) { return baseCol; }
    float fBoost = 0.55 + 0.85 * sat(foliage);
    float wAmt = 0.55 + 0.70 * sat(warmth);
    float rowStep = 1.0;
    float pzStart = eye.z + zScroll;
    float r0 = floor(pzStart / rowStep) + 1.0;

    vec3 outCol = baseCol;
    float cov = 0.0;
    float firstT = bestT;

    for (int k = 0; k < 15; k++) {
        if (cov > 0.94) { break; }
        float rIdx = r0 + float(k);
        float rowZ = rIdx * rowStep - zScroll;
        float pzLin = rowZ + zScroll;
        // Skip entire fern rosette when root sits in the trestle pier/timber footprint.
        float brZ = wrapMod(pzLin - 13.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
        if (abs(brZ) < 2.35) { continue; }

        float stBase = (rowZ - eye.z) / ray.z;
        if (stBase <= 1.0 || stBase >= bestT + 0.35 || stBase > 14.8) { continue; }

        vec3 spBase = eye + ray * stBase;
        float cx = creekCenterX(pzLin);
        float dx = spBase.x - cx;
        float lx = abs(dx);
        if (lx < 1.35 || lx > 5.0) { continue; }

        float approxBankY = -0.12 + smoothstep(2.05, 5.2, lx) * 2.25;
        if (spBase.y < approxBankY - 0.55 || spBase.y > approxBankY + 1.45) { continue; }

        float side = (dx < 0.0) ? -1.0 : 1.0;
        float rMod = wrapMod(rIdx, 24.0);
        float h1 = hash21(vec2(rMod * 7.3 + 2.1, side * 19.0 + 7.0));
        float h2 = hash21(vec2(rMod * 11.9 + 5.7, side * 29.0 + 13.0));
        float h3 = hash21(vec2(rMod * 17.3 + 9.1, side * 37.0 + 23.0));
        if (h1 < 0.14) { continue; }

        float clumpX = cx + side * (2.20 + 1.45 * h2);
        float cY = ravineHeight(vec2(clumpX, rowZ), zScroll) - 0.08;
        if (abs(spBase.x - clumpX) > 1.45 || spBase.y - cY < -0.15 || spBase.y - cY > 1.30) { continue; }

        // Five arching pinnate fronds distributed across staggered Z-depth planes for real 3D parallax.
        float frondHit = 0.0;
        float frondTip = 0.0;
        float frondRib = 0.0;
        float frondVar = 0.0;
        float frondT = stBase;
        float sway = 0.04 * sin(t + rMod * 0.75);
        for (int fi = 0; fi < 5; fi++) {
            float u = (float(fi) - 2.0) * 0.50;
            float zOff = (float(fi) - 2.0) * 0.13 + (h3 - 0.5) * 0.10;
            float fZ = rowZ + zOff;
            float st = (fZ - eye.z) / ray.z;
            if (st <= 1.0 || st >= bestT || st > 14.6) { continue; }
            vec3 sp = eye + ray * st;
            float fx = sp.x - clumpX;
            float fy = sp.y - cY;
            if (abs(fx) > 1.30 || fy < -0.10 || fy > 1.25) { continue; }

            float reachX = (u * 0.80 - side * 0.28) * (0.76 + 0.44 * h3) + sway;
            float archH = (0.48 + 0.36 * h1 - 0.10 * abs(u)) * (0.85 + 0.28 * h2);
            float safeReach = (abs(reachX) > 0.14) ? reachX : (reachX >= 0.0 ? 0.14 : -0.14);
            float s = sat(fx / safeReach);
            if (abs(reachX) < 0.14) { s = sat(fy / max(0.24, archH)); }
            float stemX = reachX * s;
            float stemY = archH * (1.86 * s - 1.24 * s * s);
            vec2 rel = vec2(fx - stemX, fy - stemY);
            float dist = length(rel);

            // Tapered pinnae narrowing cleanly toward the frond tip with monotonic smoothstep edges.
            float sinS = max(0.0, sin(s * PI));
            float tipTaper = 1.0 - 0.52 * s;
            float pinnaPhase = s * 36.0 + float(fi) * 1.9;
            float leaflet = smoothstep(0.22, 0.74, abs(sin(pinnaPhase)));
            float bladeW = (0.105 + 0.028 * h2) * pow(sinS, 0.72) * tipTaper * (0.24 + 0.76 * leaflet);
            float mBlade = (1.0 - smoothstep(max(0.004, bladeW - 0.015), bladeW + 0.015, dist)) * smoothstep(0.05, 0.16, s);
            float mStem = (1.0 - smoothstep(0.005, 0.016, dist)) * smoothstep(0.0, 0.08, s) * (1.0 - smoothstep(0.86, 0.99, s));
            float m = max(mBlade, mStem);
            if (m > frondHit) {
                frondHit = m;
                frondTip = s;
                frondRib = sat(1.0 - dist / max(0.02, bladeW));
                frondVar = hash21(vec2(rMod + float(fi) * 3.7, side * 11.0));
                frondT = st;
            }
        }
        if (frondHit > 0.05) {
            // Smooth fade-out before the 15-row window boundary prevents row-advance pop.
            float rowFade = (1.0 - smoothstep(10.5, 14.4, frondT)) * smoothstep(0.0, 0.45, bestT - frondT);
            float alpha = frondHit * rowFade * (1.0 - cov);
            float dapple = smoothstep(0.32, 0.80, noise2Z(vec2(spBase.x * 1.5, pzLin * 1.5), 36.0));
            float rootAO = smoothstep(0.05, 0.48, frondTip);
            vec3 crownShade = vec3(0.004, 0.016, 0.004) * fBoost;
            vec3 deepFern = vec3(0.018, 0.056, 0.010) * fBoost;
            vec3 sunlitTip = vec3(0.068, 0.135, 0.020) * fBoost * wAmt;
            float backLit = pow(sat(dot(ray, sunDir)), 2.5) * rootAO * (0.35 + 0.65 * dapple);
            vec3 fCol = mix(crownShade, deepFern, sat(rootAO * 0.78 + 0.22 * frondVar));
            fCol = mix(fCol, sunlitTip, sat((0.35 + 0.65 * dapple) * smoothstep(0.28, 0.92, frondTip) * (0.55 + 0.45 * frondRib)));
            fCol *= mix(0.72, 1.06, 1.0 - frondRib * 0.38);
            fCol += vec3(0.075, 0.115, 0.022) * backLit * fBoost * wAmt * 0.62;
            outCol = mix(outCol, fCol, alpha);
            cov += alpha;
            if (cov > 0.35 && frondT < firstT) { firstT = frondT; }
        }
    }
    if (cov > 0.45) { bestT = firstT; }
    return outCol;
}

// Diagonal morning volumetric sunbeams pouring through the trestle bents and forest mist.
vec3 applyForestAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t, vec3 sunDir) {
    float mAmt = sat(mist);
    float sb = sat(sunbeams);
    float wAmt = 0.55 + 0.70 * sat(warmth);

    vec3 fogCol = mix(vec3(0.14, 0.19, 0.14), vec3(0.44, 0.40, 0.28) * wAmt, pow(sat(dot(ray, sunDir)), 1.6) * 0.65);
    vec3 outCol = col;
    if (depth < 35.5) {
        float fog = 1.0 - exp(-max(0.0, min(depth, 34.0) - 4.0) * (0.018 + 0.030 * mAmt));
        float farHorizon = smoothstep(22.5, 31.8, depth);
        vec3 skyFade = mix(fogCol, evalCanopySky(ray, sunDir, t), smoothstep(0.02, 0.28, ray.y) * 0.68);
        outCol = mix(col, skyFade, sat(max(fog * 0.78, farHorizon)));
    }

    // Seamless periodic two-span volumetric golden morning sunbeams through trestle framing
    if (sb > 0.02 && ray.z > 0.12) {
        vec3 shaftAcc = vec3(0.0);
        float baseSpan = floor((eye.z + zScroll - 13.5) / PERIOD_Z);
        for (int b = 0; b < 2; b++) {
            float brCenterZ = (baseSpan + float(b)) * PERIOD_Z + 13.5 - zScroll;
            if (brCenterZ < eye.z - 2.0 || brCenterZ > eye.z + 29.0) { continue; }
            for (int k = 0; k < 4; k++) {
                float sz = brCenterZ - 1.2 + float(k) * 1.5;
                float st = (sz - eye.z) / ray.z;
                if (st <= 1.5 || st >= depth || st > 28.0) { continue; }
                float rangeFade = smoothstep(2.0, 5.5, st) * (1.0 - smoothstep(21.0, 27.5, st)) * smoothstep(0.0, 0.55, depth - st);
                vec3 sp = eye + ray * st;
                if (sp.y < 0.0 || sp.y > 9.0) { continue; }
                float beamX = -1.15 + (6.5 - sp.y) * 0.38;
                float env = exp(-sq((sp.x - beamX) * 0.42)) * smoothstep(0.0, 1.4, sp.y) * (1.0 - smoothstep(6.8, 9.0, sp.y));
                float rayCoord = (sp.x - beamX) * 2.8 - (6.5 - sp.y) * 0.35 + 0.16 * sin(t + float(k) * 1.1);
                float gobo = pow(sat(0.5 + 0.5 * sin(rayCoord * 3.4) * cos(rayCoord * 1.6 + float(k) * 0.7)), 1.7);
                float dust = 0.65 + 0.35 * noise2(vec2(sp.x * 0.8 + 0.18 * sin(t), sp.y * 0.65 - 0.14 * cos(t)));
                shaftAcc += vec3(0.92, 0.74, 0.44) * wAmt * env * (0.24 + 0.76 * gobo) * dust * rangeFade * 0.12;
            }
        }
        outCol += shaftAcc * sb * (0.45 + 0.75 * mAmt);
    }
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.45 + 0.14 * sin(t);
    float altY = 1.45 + (sat(altitude) - 0.5) * 0.75 + 0.04 * cos(2.0 * t);
    vec3 eye = vec3(creekCenterX(zScroll) + swayX, altY, 0.0);
    vec3 lookAt = vec3(creekCenterX(zScroll + 14.0) + swayX * 0.25, 2.85 + (sat(altitude) - 0.5) * 0.35, 16.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.86 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(-0.28, 0.54, 0.79));

    float bestT = 36.0;
    vec3 col = evalCanopySky(ray, sunDir, t);

    float waterT = 40.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    float rT = traceRavine(eye, ray, min(waterT + 0.4, 34.0), zScroll);
    if (rT < 34.0 && rT < bestT) {
        bestT = rT;
        col = shadeRavine(eye + ray * rT, ray, zScroll, sunDir);
    }

    if (waterT < bestT && waterT < 34.0) {
        vec3 wp = eye + ray * waterT;
        if (ravineHeight(wp.xz, zScroll) <= 0.02) {
            bestT = waterT;
            col = shadeCreekWater(wp, ray, zScroll, t, sunDir);
        }
    }

    float rwT;
    vec3 rwCol;
    if (traceRedwoods(eye, ray, min(bestT, 34.0), zScroll, sunDir, false, rwT, rwCol)) {
        bestT = rwT;
        col = rwCol;
    }

    float trT;
    vec3 trCol;
    if (traceTrestle(eye, ray, min(bestT, 34.0), zScroll, sunDir, trT, trCol)) {
        bestT = trT;
        col = trCol;
    }

    col = overlayBankFerns(eye, ray, col, bestT, zScroll, t, sunDir);
    col = applyForestAtmosphere(eye, ray, col, bestT, zScroll, t, sunDir);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

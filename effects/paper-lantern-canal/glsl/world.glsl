#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float sway;
uniform float altitude;
uniform float lanterns;
uniform float twilight;
uniform float ripples;
uniform float mist;
uniform float windows;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float BAY_Z = 6.0;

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

// Seamless integer-periodic Y noise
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

// Powdery Cobalt Blue-Hour Jiangnan Twilight Sky & Soft Evening Clouds
vec3 evalBlueHourSky(vec3 rd, float t) {
    float tw = 0.55 + 0.75 * sat(twilight);
    float up = sat(rd.y);
    // Deep blue-hour cobalt-cerulean evening twilight sky.
    vec3 horCol = vec3(0.16, 0.32, 0.62) * tw;
    vec3 midCol = vec3(0.065, 0.165, 0.42) * tw;
    vec3 zenCol = vec3(0.020, 0.052, 0.165) * tw;
    vec3 sky = mix(horCol, midCol, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenCol, smoothstep(0.20, 0.70, up));

    if (rd.y > 0.01) {
        vec2 cUV = rd.xz / (rd.y + 0.20);
        vec2 drift = vec2(0.10 * sin(t), 0.14 * cos(t));
        float c1 = fbm4(cUV * vec2(0.45, 0.55) + drift);
        float c2 = fbm4(cUV * vec2(1.15, 1.35) - drift * 0.8 + vec2(c1 * 1.1, -c1 * 0.8));
        float mask = smoothstep(0.30, 0.76, c1 * 0.62 + c2 * 0.38) * smoothstep(0.01, 0.14, rd.y);
        vec3 cloudCol = mix(vec3(0.04, 0.09, 0.24), vec3(0.18, 0.32, 0.58), c2) * tw;
        sky = mix(sky, cloudCol, mask * 0.62);
    }
    float corridorGlow = exp(-sq(rd.x * 5.2)) * exp(-max(0.0, rd.y) * 11.0);
    sky += vec3(0.22, 0.10, 0.05) * corridorGlow * (0.35 + 0.65 * sat(lanterns));
    return sky;
}

// Warm Crimson & Golden Paper Lantern Illumination Along Canal Facades & Stone Bridges
vec3 evalLanternLights(vec3 p, vec3 n, float zScroll, float t) {
    float lBoost = 0.35 + 1.05 * sat(lanterns);
    float pzLin = p.z + zScroll;
    float lStep = 3.0;
    float k0 = floor(pzLin / lStep);
    vec3 acc = vec3(0.0);

    for (int k = -1; k <= 1; k++) {
        float idx = k0 + float(k);
        float lz = (idx + 0.5) * lStep - zScroll;
        float idMod = wrapMod(idx, 8.0);
        for (int s = 0; s < 2; s++) {
            float side = (s == 0) ? -1.0 : 1.0;
            vec3 lp = vec3(side * 3.45, 3.45, lz);
            vec3 toL = lp - p;
            float d2 = dot(toL, toL);
            vec3 lDir = toL / max(0.08, sqrt(d2));
            float diff = 0.20 + 0.80 * sat(dot(n, lDir));
            float flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 1.9 + side * 1.3);
            vec3 lCol = mix(vec3(2.35, 0.24, 0.05), vec3(2.05, 0.62, 0.12), fract(idMod * 0.37 + float(s) * 0.5));
            float distFade = 1.0 - smoothstep(3.0, 4.4, abs(lz - p.z));
            acc += lCol * lBoost * flick * diff * distFade / (1.35 + 0.62 * d2);
        }
    }

    // Warm golden uplight under each humpback stone arch bridge (at zMod = 16.5m).
    float bMod = wrapMod(pzLin - 16.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    vec3 toBridgeL = vec3(0.0, 1.1, p.z - bMod) - p;
    float bd2 = dot(toBridgeL, toBridgeL);
    float bDiff = 0.25 + 0.75 * sat(dot(n, toBridgeL / max(0.1, sqrt(bd2))));
    acc += vec3(1.85, 1.05, 0.38) * lBoost * bDiff / (2.4 + 0.38 * bd2);
    return acc;
}

// SDF for Jiangnan Canal Shophouses, Stone Quays, Overhanging Carved Eaves, Gables & Humpback Stone Arch Bridge
// Returns vec2(dist, matId):
// 1 = weathered limestone quay/bridge stone, 2 = dark carved timber/veranda/pilings, 3 = whitewashed plaster gable, 4 = dark ribbed clay roof tiles
vec2 mapCanal(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float ax = abs(p.x);
    float side = (p.x >= 0.0) ? 1.0 : -1.0;
    float bayIdx = floor(pzLin / BAY_Z);
    float bMod = wrapMod(bayIdx, 4.0);
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float bayHash = hash21(vec2(bMod + side * 5.0, 13.0));

    // Distance to nearest humpback stone bridge center
    float brZ = wrapMod(pzLin - 16.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    float inBridgeZone = 1.0 - smoothstep(2.4, 3.6, abs(brZ));

    // Dressed limestone quay wall along both canal banks with smooth recessed water-landing steps.
    float stepMask = (1.0 - smoothstep(1.05, 1.38, abs(bz))) * (1.0 - smoothstep(0.05, 0.25, abs(bMod - 1.0)));
    float stepX = 4.25 + 0.42 * stepMask * sat(p.y / 1.35);
    float dQuay = max(stepX - ax, p.y - 1.68);

    // Overhanging dark timber waterside shophouse facades and carved veranda balustrades.
    float wallX = 4.02 + 0.16 * (bayHash - 0.5) + 0.18 * inBridgeZone;
    float dFacade = min(max(wallX - ax, max(1.25 - p.y, p.y - 4.50)), max(4.95 - ax, max(-0.4 - p.y, p.y - 4.50)));
    // Timber veranda support pilings & recessed lower arcade posts (|x| ~ 3.88m, spaced every 2.0m).
    float postZ = wrapMod(pzLin, 2.0) - 1.0;
    float dPosts = sdBox(vec3(ax - 3.85, p.y - 2.35, postZ), vec3(0.09, 2.40, 0.09));
    // Horizontal dark wood veranda railing at y = 2.05m.
    float dRail = max(abs(ax - 3.85) - 0.07, abs(p.y - 2.02) - 0.36);
    float dTimber = min(dFacade, min(dPosts, dRail));

    // Curved Dark-Tile Overhanging Eaves jutting cleanly out over the canal at y ~ 4.35m.
    float eaveSlope = 4.35 + (ax - 3.35) * 0.44 + 0.14 * sq(max(0.0, 3.75 - ax));
    float dLowerEave = max(3.32 - ax, max(p.y - eaveSlope, (eaveSlope - 0.22) - p.y));

    // Stepped Second-Story Whitewashed Jiangnan Plaster Walls & Iconic Upturned Horse-Head Gables (y in [4.35, 8.2m]).
    float upperX = 4.55 + 0.38 * bayHash;
    float gablePeak = 6.65 + 1.35 * bayHash - abs(bz) * 0.42;
    float dPlaster = max(upperX - ax, max(4.35 - p.y, p.y - gablePeak));
    // Upper upturned clay-tile ridge eaves crowning every horse-head gable.
    float upEaveH = gablePeak + 0.18 + 0.32 * sq(sat((abs(bz) - 1.5) / 1.5));
    float dUpperTile = max(upperX - 0.45 - ax, max(p.y - upEaveH, (upEaveH - 0.24) - p.y));

    // Iconic Semicircular Jiangnan Humpback Stone Arch Bridge (brZ centered at 0, half-width 1.45m).
    float archCenterY = 0.05;
    float archInnerR = 3.55;
    float archOuterR = 4.22;
    float rBridge = length(vec2(p.x, max(0.0, p.y - archCenterY)));
    // Humpback roadway arch profile + raised stone parapet walls on front/back edges.
    float roadH = 4.32 - 0.085 * p.x * p.x;
    float paraWall = (abs(brZ) > 1.08) ? 0.56 : 0.0;
    float dBridgeBody = max(abs(brZ) - 1.38, max(p.y - (roadH + paraWall), -p.y - 0.4));
    // Carve smooth circular stone arch vault tunnel underneath.
    float dArchTunnel = archInnerR - length(vec2(p.x, p.y - archCenterY));
    float dBridge = max(dBridgeBody, dArchTunnel);
    // Raised projecting stone voussoir arch-ring molding framing both sides of the bridge.
    float dArchRing = max(abs(brZ) - 1.48, max(abs(rBridge - 3.78) - 0.26, 0.0 - p.y));
    dBridge = min(dBridge, dArchRing);

    float dStone = min(dQuay, dBridge);
    float dTile = min(dLowerEave, dUpperTile);

    vec2 best = vec2(dStone, 1.0);
    if (dTimber < best.x) { best = vec2(dTimber, 2.0); }
    if (dPlaster < best.x) { best = vec2(dPlaster, 3.0); }
    if (dTile < best.x) { best = vec2(dTile, 4.0); }
    return best;
}

// Foreground Dark Weathered Wooden Canal-Boat Prow Bobbing Gently At Bottom-Center Of Lens
float mapBoatProw(vec3 pLocal) {
    // Boat prow extending forward along z in [0.6, 2.65], tapering cleanly toward a squared Jiangnan bow tip.
    float u = sat((pLocal.z - 0.6) / 2.05);
    float halfW = mix(1.08, 0.62, u);
    float deckY = -1.02 + 0.14 * u * u;
    float dDeck = sdBox(pLocal - vec3(0.0, deckY - 0.12, 1.62), vec3(halfW, 0.10, 1.06));
    // Twin raised side gunwale rails framing the wooden bow deck
    float dRail = sdBox(vec3(abs(pLocal.x) - (halfW - 0.07), pLocal.y - (deckY + 0.06), pLocal.z - 1.62), vec3(0.065, 0.10, 1.05));
    // Crossbow plank beam at the front edge of the prow
    float dCross = sdBox(pLocal - vec3(0.0, deckY + 0.04, 2.58), vec3(halfW + 0.02, 0.08, 0.08));
    return min(dDeck, min(dRail, dCross));
}

// Analytic Glowing Ribbed Crimson & Golden Silk Paper Lantern Strings & Vertical Balcony Columns
bool traceLanterns(vec3 eye, vec3 ray, float tMax, float zScroll, float t, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    if (ray.z < 0.04) { return false; }

    float lBoost = 0.35 + 1.15 * sat(lanterns);
    float pzStart = eye.z + zScroll;
    float lStep = 1.50;
    float k0 = floor(pzStart / lStep);
    bool hit = false;

    for (int k = 0; k < 24; k++) {
        float idx = k0 + float(k);
        float lz = (idx + 0.5) * lStep - zScroll;
        if (lz < eye.z + 0.45 || lz > 34.5) { continue; }
        float approxT = (lz - eye.z) / ray.z;
        if (approxT >= outT) { break; }

        float idMod = wrapMod(idx, 16.0);
        float pzLin = lz + zScroll;
        float brZ = wrapMod(pzLin - 16.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
        if (abs(brZ) < 1.65) { continue; } // Keep bridge span clear

        for (int s = 0; s < 2; s++) {
            float side = (s == 0) ? -1.0 : 1.0;
            float swayX = 0.035 * sin(t + idMod * 1.3 + side * 1.1);
            // Lower eave row plus vertical tiered upper balcony cascades on alternating bays.
            int tiers = (wrapMod(idMod + float(s) * 2.0, 4.0) < 0.5) ? 3 : 1;
            for (int tr = 0; tr < 3; tr++) {
                if (tr >= tiers) { break; }
                float lx = side * (tr == 0 ? 3.52 : 3.92) + swayX;
                float ly = (tr == 0) ? (3.55 - 0.08 * sin(idMod * 0.9)) : (4.35 + float(tr) * 0.54);
                vec3 c = vec3(lx, ly, lz);

                // Oblate silk paper lantern ellipsoid
                vec3 scale = (tr == 0) ? vec3(0.175, 0.145, 0.175) : vec3(0.135, 0.120, 0.135);
                vec3 oc = (eye - c) / scale;
                vec3 rdS = ray / scale;
                float qa = dot(rdS, rdS);
                float qb = dot(oc, rdS);
                float qc = dot(oc, oc) - 1.0;
                float disc = qb * qb - qa * qc;
                if (disc < 0.0) { continue; }
                float ht = (-qb - sqrt(disc)) / qa;
                if (ht <= 0.4 || ht >= outT) { continue; }

                vec3 hp = eye + ray * ht;
                vec3 loc = (hp - c) / scale;
                vec3 n = normalize(loc / scale);
                float ribAng = atan(loc.z, loc.x);
                float ribs = 0.74 + 0.26 * smoothstep(-0.2, 0.7, cos(ribAng * 12.0));
                float cap = step(0.80, abs(loc.y));
                float core = pow(sat(dot(n, -ray)), 0.75);
                float flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 1.9 + float(tr) * 1.4);

                // Deep ruby-crimson outer silk with glowing ember-gold candle heart
                float isGold = step(0.86, hash21(vec2(idMod + float(tr) * 7.0, side * 11.0)));
                vec3 crimson = mix(vec3(2.45, 0.045, 0.015), vec3(4.15, 0.34, 0.035), core * 0.72);
                vec3 golden = mix(vec3(2.65, 0.68, 0.06), vec3(4.0, 1.65, 0.28), core * 0.78);
                vec3 silk = mix(crimson, golden, isGold) * ribs * lBoost * flick;
                silk = mix(silk, vec3(0.04, 0.018, 0.008), cap);

                outT = ht;
                outCol = silk;
                hit = true;
            }
        }
    }
    return hit;
}

// Shade Jiangnan Stone Quays, Carved Timber Shophouses, Glowing Lattice Windows, Whitewashed Plaster & Clay Tiles
vec3 shadeCanalSurface(vec3 p, vec3 n, float matId, vec3 ray, float zScroll, float t, bool isRefl) {
    float pzLin = p.z + zScroll;
    float tw = 0.55 + 0.75 * sat(twilight);
    float wGlow = sat(windows);
    float tex = isRefl ? noise2Z(vec2(p.y * 2.0, pzLin * 2.0), 48.0) : fbm3Z(vec2((p.x + p.y) * 2.0, pzLin * 2.0), 48.0);

    vec3 albedo = vec3(0.12);
    vec3 emissive = vec3(0.0);

    if (matId < 1.5) {
        // Dressed Jiangnan weathered limestone masonry
        float courseY = fract(p.y * 3.2);
        float rowId = floor(p.y * 3.2);
        float blockZ = fract((pzLin + p.x) * 1.5 + rowId * 0.5);
        float mortar = (1.0 - smoothstep(0.02, 0.07, min(courseY, 1.0 - courseY))) + (1.0 - smoothstep(0.02, 0.06, min(blockZ, 1.0 - blockZ)));
        vec3 stone = mix(vec3(0.085, 0.082, 0.080), vec3(0.195, 0.185, 0.172), sat(tex * 0.7 + 0.2));
        stone *= (1.0 - 0.55 * sat(mortar));
        float damp = 1.0 - smoothstep(0.0, 0.75, p.y);
        stone = mix(stone, vec3(0.018, 0.026, 0.022), damp * 0.78);
        float underEaveAO = 1.0 - 0.78 * smoothstep(1.20, 1.68, p.y) * smoothstep(3.85, 4.20, abs(p.x));
        albedo = stone * 0.65 * underEaveAO;
    } else if (matId < 2.5) {
        // Dark carved cedar shophouse timber and warm amber-lit Chinese lattice windows.
        float plank = noise2Z(vec2(p.y * 12.0, pzLin * 3.0), 72.0);
        albedo = mix(vec3(0.024, 0.016, 0.011), vec3(0.062, 0.042, 0.028), plank);
        float bz = wrapMod(pzLin, BAY_Z);
        float winZ = abs(fract(bz * 0.5) - 0.5);
        float inWin = step(2.45, p.y) * step(p.y, 3.60) * step(winZ, 0.28) * step(3.92, abs(p.x));
        if (inWin > 0.5) {
            float mZ = abs(fract(pzLin * 4.5) - 0.5);
            float mY = abs(fract(p.y * 4.5) - 0.5);
            float mullion = step(mZ, 0.10) + step(mY, 0.10);
            float roomLit = step(0.62, hash21(vec2(wrapMod(floor(pzLin / 3.0), 8.0), sign(p.x) * 7.0)));
            if (mullion < 0.5 && roomLit > 0.5) {
                emissive = vec3(0.85, 0.44, 0.14) * wGlow * (0.65 + 0.35 * tex);
            }
        }
    } else if (matId < 3.5) {
        // Weathered whitewashed Jiangnan lime-plaster gables with dark slate-blue twilight patina and rain streaks.
        float stain = noise2Z(vec2(p.y * 1.5, pzLin * 2.0), 48.0);
        albedo = mix(vec3(0.11, 0.125, 0.155), vec3(0.28, 0.30, 0.34), sat(tex * 0.55 + stain * 0.45));
    } else {
        // Dark charcoal ribbed Jiangnan curved clay roof tiles.
        float tileRib = 0.5 + 0.5 * sin(pzLin * (TAU * 54.0 / PERIOD_Z));
        albedo = mix(vec3(0.025, 0.030, 0.038), vec3(0.078, 0.088, 0.105), tileRib * 0.72 + tex * 0.28);
    }

    vec3 skyAmb = mix(vec3(0.06, 0.12, 0.24), vec3(0.20, 0.34, 0.56), sat(n.y * 0.5 + 0.5)) * tw;
    vec3 lLit = evalLanternLights(p, n, zScroll, t);
    return albedo * (skyAmb + lLit) + emissive;
}

// Trace Canal World (Buildings, Bridges, Glowing Paper Lanterns, Dusk Sky)
vec3 traceCanalWorld(vec3 eye, vec3 ray, float maxT, float zScroll, float t, bool isRefl, out float hitDist) {
    hitDist = maxT;
    float tm = isRefl ? 0.18 : 0.30;
    int maxSteps = isRefl ? 26 : 52;
    bool hitSolid = false;
    vec3 hp = eye;
    float matId = 1.0;

    for (int i = 0; i < 52; i++) {
        if (i >= maxSteps || tm >= maxT) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 8.6 && ray.y > 0.0) { break; }
        vec2 res = mapCanal(p, zScroll);
        if (res.x < 0.015) {
            hitDist = tm;
            hp = p;
            matId = res.y;
            hitSolid = true;
            break;
        }
        tm += max(0.032, res.x * 0.84);
    }

    vec3 col = evalBlueHourSky(ray, t);
    if (hitSolid) {
        float e = isRefl ? 0.03 : 0.018;
        float d0 = mapCanal(hp, zScroll).x;
        vec3 n = normalize(vec3(
            mapCanal(hp + vec3(e, 0.0, 0.0), zScroll).x - d0,
            mapCanal(hp + vec3(0.0, e, 0.0), zScroll).x - d0,
            mapCanal(hp + vec3(0.0, 0.0, e), zScroll).x - d0
        ) + vec3(1e-6));
        col = shadeCanalSurface(hp, n, matId, ray, zScroll, t, isRefl);
    }

    float lT;
    vec3 lCol;
    if (traceLanterns(eye, ray, hitDist, zScroll, t, lT, lCol)) {
        hitDist = lT;
        col = lCol;
    }
    return col;
}

// Liquid Rippled Blue-Hour Canal Water With Shimmering Crimson/Gold Lantern Reflections
vec3 shadeCanalWater(vec3 p, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float ripAmp = 0.020 + 0.055 * sat(ripples);
    float lBoost = 0.35 + 1.15 * sat(lanterns);

    // Gentle elongated horizontal water swells + boat-wake ripples
    float w1 = sin(pzLin * (TAU / 3.0) - t * 2.0 + sin(p.x * 1.4)) * 0.5;
    float w2 = noise2Z(vec2(p.x * 2.2 + 0.25 * cos(t), pzLin * 4.0), 96.0) - 0.5;
    float w3 = noise2Z(vec2(p.x * 5.5 - 0.30 * sin(t), pzLin * 8.0), 192.0) - 0.5;
    vec3 wn = normalize(vec3((w2 * 0.55 + w3 * 0.45) * ripAmp * 0.85, 1.0, (w1 * 0.45 + w2 * 0.65 + w3 * 0.55) * ripAmp * 1.45));

    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);

    float rDist;
    vec3 reflCol = traceCanalWorld(p + vec3(0.0, 0.02, 0.0), bounce, 36.0, zScroll, t, true, rDist);

    // Shimmering stretched vertical ribbons of molten red & gold lantern glints dancing across the dark ripples.
    float specAcc = 0.0;
    vec3 glintCol = vec3(0.0);
    float k0 = floor(pzLin / 3.0);
    for (int k = 0; k <= 4; k++) {
        float idx = k0 + float(k);
        float lz = (idx + 0.5) * 3.0 - zScroll;
        float dz = lz - p.z;
        if (dz <= 0.2 || dz > 14.5) { continue; }
        float gFade = smoothstep(0.2, 1.6, dz) * (1.0 - smoothstep(10.0, 14.2, dz));
        float idMod = wrapMod(idx, 8.0);
        for (int s = 0; s < 2; s++) {
            float side = (s == 0) ? -1.0 : 1.0;
            vec3 toL = normalize(vec3(side * 3.52, 3.55, lz) - p);
            float g = pow(sat(dot(bounce, toL)), 76.0) * gFade / (1.0 + 0.032 * sq(dz));
            vec3 lc = mix(vec3(3.4, 0.14, 0.025), vec3(3.2, 0.92, 0.14), fract(idMod * 0.37 + float(s) * 0.5));
            glintCol += lc * g;
            specAcc += g;
        }
    }
    reflCol = reflCol * 0.58 + glintCol * lBoost * 0.62;

    vec3 deepWater = vec3(0.004, 0.012, 0.024) * (0.55 + 0.60 * sat(twilight));
    float fres = mix(0.14, 0.78, pow(1.0 - sat(dot(wn, -ray)), 3.0));
    return mix(deepWater, reflCol, fres);
}

// Soft Evening Canal Mist & Warm Crimson Lantern Halos
vec3 applyCanalAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t) {
    float mAmt = sat(mist);
    float lBoost = 0.35 + 1.15 * sat(lanterns);
    float tw = 0.55 + 0.75 * sat(twilight);

    float fog = 1.0 - exp(-max(0.0, min(depth, 48.0) - 6.0) * (0.014 + 0.028 * mAmt));
    float farHorizon = smoothstep(25.5, 33.0, depth);
    vec3 fogCol = mix(vec3(0.045, 0.095, 0.205) * tw, vec3(0.20, 0.11, 0.08) * lBoost, exp(-sq(ray.x * 2.8)) * 0.30);
    vec3 outCol = mix(col, fogCol, sat(max(fog * 0.78, farHorizon)));

    // Delicate glowing crimson-amber atmospheric halos around near silk lanterns.
    if (ray.z > 0.12) {
        float k0 = floor((eye.z + zScroll) / 3.0);
        for (int k = 0; k < 9; k++) {
            float idx = k0 + float(k);
            float lz = (idx + 0.5) * 3.0 - zScroll;
            float dz = lz - eye.z;
            if (dz <= 0.6 || dz > 24.0) { continue; }
            float brZ = wrapMod(lz + zScroll - 16.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
            if (abs(brZ) < 1.65) { continue; }
            float hFade = smoothstep(0.6, 2.0, dz) * (1.0 - smoothstep(17.5, 23.5, dz));
            for (int s = 0; s < 2; s++) {
                float side = (s == 0) ? -1.0 : 1.0;
                vec3 toL = vec3(side * 3.52, 3.55, lz) - eye;
                float lDist = length(toL);
                if (lDist > depth + 0.4) { continue; }
                float angDist = length(ray - toL / max(0.01, lDist)) * lDist;
                float vis = smoothstep(lDist - 0.55, lDist + 0.15, depth);
                float halo = exp(-angDist * 3.8) * 0.26 + exp(-angDist * 1.3) * 0.06;
                outCol += vec3(2.95, 0.34, 0.07) * lBoost * halo * vis * hFade * (0.45 + 0.65 * mAmt) / (1.0 + 0.025 * lDist * lDist);
            }
        }
    }
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(sway) - 0.5) * 1.35 + 0.10 * sin(t);
    float bobY = 0.035 * sin(2.0 * t);
    vec3 eye = vec3(swayX, 1.38 + (sat(altitude) - 0.5) * 0.45 + bobY, 0.0);
    vec3 lookAt = vec3(swayX * 0.30, 1.72 + (sat(altitude) - 0.5) * 0.22, 18.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.88 + right * uv.x + up * uv.y);

    float waterT = 56.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    float worldDist;
    vec3 col = traceCanalWorld(eye, ray, min(waterT + 0.05, 52.0), zScroll, t, false, worldDist);
    float depth = worldDist;

    if (waterT < worldDist && waterT < 52.0) {
        depth = waterT;
        col = shadeCanalWater(eye + ray * waterT, ray, zScroll, t);
    }

    col = applyCanalAtmosphere(eye, ray, col, depth, zScroll, t);

    // Foreground wooden canal-boat prow gently rocking at the bottom center of the frame.
    if (uv.y < -0.14 && abs(uv.x) < 0.65) {
        float bt = 0.65;
        for (int i = 0; i < 20; i++) {
            if (bt > 2.95 || bt >= depth) { break; }
            vec3 bp = ray * bt;
            float roll = 0.022 * sin(t + 0.5);
            vec3 bLoc = vec3(bp.x * cos(roll) - bp.y * sin(roll), bp.x * sin(roll) + bp.y * cos(roll) - bobY * 0.6, bp.z);
            float db = mapBoatProw(bLoc);
            if (db < 0.008) {
                float e = 0.006;
                vec3 bn = normalize(vec3(
                    mapBoatProw(bLoc + vec3(e, 0.0, 0.0)) - db,
                    mapBoatProw(bLoc + vec3(0.0, e, 0.0)) - db,
                    mapBoatProw(bLoc + vec3(0.0, 0.0, e)) - db
                ) + vec3(1e-6));
                float grain = fbm4(vec2(bLoc.x * 16.0, bLoc.z * 3.8));
                float plankSeam = 1.0 - smoothstep(0.02, 0.08, abs(fract(bLoc.x * 4.5) - 0.5));
                vec3 cedar = mix(vec3(0.032, 0.020, 0.012), vec3(0.095, 0.062, 0.038), grain) * (1.0 - 0.55 * plankSeam);
                vec3 skyA = mix(vec3(0.06, 0.12, 0.24), vec3(0.22, 0.36, 0.58), sat(bn.y * 0.5 + 0.5)) * (0.55 + 0.75 * sat(twilight));
                vec3 lLit = evalLanternLights(eye + bp, bn, zScroll, t) * 0.75;
                float wetSheen = pow(sat(dot(reflect(ray, bn), vec3(0.0, 1.0, 0.0))), 16.0) * 0.18;
                col = cedar * (skyA + lLit) + vec3(0.32, 0.42, 0.58) * wetSheen;
                break;
            }
            bt += max(0.018, db * 0.86);
        }
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

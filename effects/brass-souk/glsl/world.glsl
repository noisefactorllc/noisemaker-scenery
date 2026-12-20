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
uniform float sunbeams;
uniform float brass;
uniform float incense;
uniform float glaze;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float BAY_Z = 4.0;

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

// Warm hanging brass lantern point lights along the vaulted souk corridor
vec3 evalSoukLights(vec3 p, vec3 n, float zScroll, float t) {
    float lBoost = 0.35 + 1.15 * sat(lanterns);
    float pzLin = p.z + zScroll;
    float lStep = 4.0;
    float k0 = floor(pzLin / lStep);
    vec3 acc = vec3(0.0);
    float sideSign = (p.x >= 0.0) ? 1.0 : -1.0;

    for (int k = -1; k <= 1; k++) {
        float idx = k0 + float(k);
        float lz = (idx + 0.5) * lStep - zScroll;
        float idMod = wrapMod(idx, 6.0);
        float flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 1.7);
        float dFade = 1.0 - smoothstep(4.2, 5.8, abs(lz - p.z));

        vec3 toC = vec3(0.0, 3.60, lz) - p;
        float d2 = dot(toC, toC);
        float diff = 0.22 + 0.78 * sat(dot(n, toC / max(0.08, sqrt(d2))));
        acc += vec3(2.35, 1.44, 0.48) * lBoost * flick * diff * dFade / (1.55 + 0.55 * d2);

        vec3 toS = vec3(sideSign * 3.55, 2.20, lz) - p;
        float sd2 = dot(toS, toS);
        float sDiff = 0.20 + 0.80 * sat(dot(n, toS / max(0.08, sqrt(sd2))));
        acc += vec3(1.85, 0.96, 0.30) * lBoost * sDiff * dFade / (2.0 + 0.50 * sd2);
    }
    return acc;
}

// Marrakech cedar-slat moucharabieh skylight roof with dark rafters and warm golden sky grill
vec3 evalSkylightRoof(vec3 p, float zScroll) {
    float sb = 0.45 + 0.85 * sat(sunbeams);
    float pzLin = p.z + zScroll;
    float ax = abs(p.x);
    float beamZ = abs(wrapMod(pzLin, 0.80) - 0.40);
    float crossBeam = 1.0 - smoothstep(0.055, 0.085, beamZ);
    float sideTimber = smoothstep(0.95, 1.24, ax);
    float slatSide = 1.0 - smoothstep(0.02, 0.05, abs(fract(pzLin * 6.0) - 0.5));

    float lat1 = abs(fract((p.x + pzLin) * 3.0) - 0.5);
    float lat2 = abs(fract((p.x - pzLin) * 3.0) - 0.5);
    float grill = max(1.0 - smoothstep(0.06, 0.17, lat1), 1.0 - smoothstep(0.06, 0.17, lat2));

    float woodMask = sat(max(max(crossBeam, sideTimber), grill * 0.88));
    float plank = noise2Z(vec2(p.x * 6.0, pzLin * 2.0), 48.0);
    vec3 cedar = mix(vec3(0.028, 0.016, 0.009), vec3(0.088, 0.052, 0.028), plank) * (1.0 - sideTimber * slatSide * 0.35);
    vec3 brightSky = vec3(1.18, 1.05, 0.82) * sb;
    return mix(brightSky, cedar, woodMask);
}

// Vaulted Marrakech souk SDF: pointed rose-terracotta arches, shop alcoves, shelves, and hammered brass platters
// matId: 1 = weathered terracotta plaster, 2 = dark cedar roof and alcove shelving, 3 = antique hammered brassware
vec2 mapSouk(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float ax = abs(p.x);
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;

    // Deep shadowed bazaar alcoves behind pointed Moorish arches
    float dOuterWall = 4.38 - ax;
    float dPierWall = 2.74 - ax;

    float archBaseY = 2.58;
    float archW = 1.38;
    float dy = max(0.0, p.y - archBaseY);
    float archHalfW = archW * sqrt(max(0.0, 1.0 - sq(dy / 1.56))) - 0.12 * sq(sat(dy / 1.56));
    float inArch = max(abs(bz) - max(0.02, archHalfW), p.y - 4.18);
    float dArcade = max(dPierWall, -inArch);
    // Molded plaster pier plinth cornice and arch intrados step
    float dPlinth = max(2.60 - ax, max(abs(bz) - 2.0, max(p.y - 0.50, 1.40 - abs(bz))));
    float dCornice = max(2.64 - ax, max(abs(p.y - 2.56) - 0.06, 1.36 - abs(bz)));
    float dPlaster = min(min(min(dOuterWall, dArcade), dPlinth), dCornice);

    // Overhead cedar ceiling and evenly spaced recessed bazaar shelves at y = 0.72, 1.44, 2.16, 2.88
    float dRoof = 5.38 - p.y;
    float dShutter = max(4.22 - ax, max(0.30 - p.y, p.y - 4.05));
    float shelfStep = 0.72;
    float shelfIdx = floor((p.y - 0.36) / shelfStep);
    float shelfTop = (shelfIdx + 1.0) * shelfStep;
    float shelfSlab = abs(p.y - (shelfTop - 0.03)) - 0.03;
    float dShelves = max(max(3.48 - ax, ax - 4.20), max(shelfSlab, max(0.64 - p.y, p.y - 2.94)));
    float dWood = min(min(dRoof, dShutter), dShelves);

    // Sculpted domed hammered brass platters, floor-grounded leaning trays, and shelf-seated varied ewers and urns
    float dBrass = 1e4;
    if (ax > 2.30 && ax < 4.22 && p.y > 0.0 && p.y < 3.45) {
        if (abs(bz) > 1.12 && ax < 3.10) {
            float tz = abs(bz) - 1.58;
            float trayRow = floor((p.y - 0.72) / 0.56);
            float ty = (p.y - 0.72) - (trayRow + 0.5) * 0.56;
            if (trayRow >= 0.0 && trayRow <= 2.0) {
                float bId = wrapMod(floor(pzLin / BAY_Z), 6.0);
                float hR = hash21(vec2(bId * 3.0 + trayRow, 13.7));
                float radTray = 0.17 + 0.06 * hR;
                float r2d = length(vec2(tz + (hR - 0.5) * 0.10, ty));
                float uR = sat(r2d / max(0.05, radTray));
                // Concave dished platter center with raised rolled outer rim profile
                float profileX = 2.69 - 0.036 * (1.0 - sq(uR)) - 0.024 * exp(-sq((uR - 0.88) * 9.0));
                float dDisc = max(abs(ax - profileX) - 0.020, r2d - radTray);
                dBrass = min(dBrass, dDisc);
            }
            // Large hammered brass tray resting cleanly on the floor leaning against the pier plinth
            float lr2d = length(vec2(tz, p.y - 0.34));
            float luR = sat(lr2d / 0.32);
            float leanX = 2.52 + 0.055 * (p.y - 0.34) - 0.040 * (1.0 - sq(luR)) - 0.022 * exp(-sq((luR - 0.90) * 9.0));
            float dLean = max(abs(ax - leanX) - 0.024, lr2d - 0.32);
            dBrass = min(dBrass, dLean);
        }
        // Varied brass urns, teapots and amphorae seated directly on top of each recessed shop shelf
        if (ax > 3.35 && abs(bz) < 1.18 && p.y > 0.70 && p.y < 3.42) {
            float uCellZ = floor(pzLin * 2.0);
            float uz = fract(pzLin * 2.0) - 0.5;
            float uShelf = floor((p.y - 0.72) / shelfStep);
            float uBaseY = 0.72 + uShelf * shelfStep;
            float uy = p.y - uBaseY;
            if (uShelf >= 0.0 && uShelf <= 3.0 && uy >= 0.0 && uy < 0.62) {
                float uHash = hash21(vec2(wrapMod(uCellZ, 48.0), uShelf * 7.1 + 19.0));
                float urnH = 0.30 + 0.22 * uHash;
                float uFrac = sat(uy / urnH);
                // Lathe-turned amphora silhouette: footed base, wide belly, slender neck and flared lip
                float belly = sin(uFrac * PI) * (0.095 + 0.045 * uHash);
                float neck = exp(-sq((uFrac - 0.78) * 5.0)) * 0.032 + smoothstep(0.84, 1.0, uFrac) * 0.042;
                float urnR = max(0.032, 0.038 + belly - neck * 0.4 + smoothstep(0.88, 1.0, uFrac) * 0.028);
                float uAx = 3.74 + (uHash - 0.5) * 0.22;
                float dUrn = max(length(vec2(ax - uAx, uz * 0.48)) - urnR, max(-uy, uy - urnH));
                dBrass = min(dBrass, dUrn);
            }
        }
    }

    vec2 best = vec2(dPlaster, 1.0);
    if (dWood < best.x) { best = vec2(dWood, 2.0); }
    if (dBrass < best.x) { best = vec2(dBrass, 3.0); }
    return best;
}

// Hanging antique pierced-bronze Moroccan globe, hexagonal and Moravian star lanterns
bool traceSoukLanterns(vec3 eye, vec3 ray, float tMax, float zScroll, float t, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    if (ray.z < 0.05) { return false; }

    float lBoost = 0.40 + 1.20 * sat(lanterns);
    float bPolish = 0.50 + 0.85 * sat(brass);
    float lStep = 2.0;
    float pzStart = eye.z + zScroll;
    float k0 = floor(pzStart / lStep);
    bool hit = false;

    for (int k = 0; k < 14; k++) {
        float idx = k0 + float(k);
        float lz = (idx + 0.5) * lStep - zScroll;
        float dz = lz - eye.z;
        if (dz < 0.9 || dz > 28.0) { continue; }
        float approxT = dz / ray.z;
        if (approxT >= outT) { break; }

        float idMod = wrapMod(idx, 12.0);
        float isEven = step(0.5, fract(idMod * 0.5 + 0.25));

        for (int s = -1; s <= 1; s++) {
            if (s == 0 && isEven < 0.5) { continue; }
            float fs = float(s);
            float h1 = hash21(vec2(idMod * 5.3 + fs * 7.1, 17.3));
            float swayX = 0.028 * sin(t + idMod * 1.1 + fs * 1.7);
            float lx = fs * (1.16 + 0.62 * isEven) + swayX;
            float ly = (s == 0) ? (3.55 + 0.16 * sin(idMod * 1.3)) : (3.85 + 0.34 * (h1 - 0.5) + 0.18 * isEven);
            vec3 c = vec3(lx, ly, lz);

            // Thin iron hanging chain connecting each lantern to ceiling
            vec2 ocChain = eye.xz - c.xz;
            float qaC = dot(ray.xz, ray.xz);
            if (qaC > 1e-5) {
                float tC = -dot(ocChain, ray.xz) / qaC;
                if (tC > 0.8 && tC < outT) {
                    vec3 hc = eye + ray * tC;
                    if (hc.y > ly + 0.18 && hc.y < 5.38 && length(hc.xz - c.xz) < 0.015) {
                        outT = tC;
                        outCol = vec3(0.028, 0.020, 0.014);
                        hit = true;
                    }
                }
            }

            bool isStar = (s != 0 && isEven > 0.5);
            vec3 scale = (s == 0) ? vec3(0.19, 0.32, 0.19) : (isStar ? vec3(0.27, 0.27, 0.27) : vec3(0.22, 0.23, 0.22));
            vec3 oc = (eye - c) / scale;
            vec3 rdS = ray / scale;
            float qa = dot(rdS, rdS);
            float tMid = -dot(oc, rdS) / qa;
            if (tMid <= 0.4) { continue; }
            vec3 perp = oc + rdS * tMid;
            float r2Perp = dot(perp, perp);
            if (r2Perp >= 1.0) { continue; }
            float ht = tMid - sqrt(1.0 - r2Perp) / sqrt(qa);
            if (ht <= 0.8 || ht >= outT) { continue; }

            vec3 hp = eye + ray * ht;
            vec3 loc = (hp - c) / scale;
            vec3 n = normalize(loc / scale);

            if (isStar) {
                float r2 = length(loc.xy);
                vec2 uxy = loc.xy / max(r2, 1e-4);
                float c2 = uxy.x * uxy.x - uxy.y * uxy.y;
                float s2 = 2.0 * uxy.x * uxy.y;
                float c4 = c2 * c2 - s2 * s2;
                float spike = 0.42 + 0.58 * pow(abs(c4), 2.2);
                if (r2 > spike) { continue; }
            }

            // Algebraic harmonic azimuth avoids backend atan precision drift on high-frequency filigree
            float rxz = length(loc.xz);
            vec2 uxz = (rxz > 1e-4) ? (loc.xz / rxz) : vec2(1.0, 0.0);
            float c1 = uxz.x;
            float s1 = uxz.y;
            float c3 = c1 * (4.0 * c1 * c1 - 3.0);
            float s3 = s1 * (3.0 - 4.0 * s1 * s1);
            float c6 = c3 * c3 - s3 * s3;
            float s6 = 2.0 * s3 * c3;
            float s12 = 2.0 * s6 * c6;

            float flick = 0.94 + 0.06 * sin(2.0 * t + idMod * 1.9 + fs * 1.3);
            float core = pow(sat(dot(n, -ray)), 0.85);
            // Antique dark hammered bronze casing with recessed ornamental bands and crisp filigree pinholes
            float p1 = s12 * sin(loc.y * 16.0);
            float p2 = c6 * cos(loc.y * 9.0) - s6 * sin(loc.y * 9.0);
            float holes = smoothstep(0.46, 0.80, abs(p1) * 0.62 + abs(p2) * 0.44);
            float cap = smoothstep(0.56, 0.72, abs(loc.y));
            float eqBand = 1.0 - smoothstep(0.05, 0.14, abs(loc.y));
            float metalMask = sat(max(cap, eqBand * 0.85));
            vec3 warmGlow = mix(vec3(1.15, 0.48, 0.08), vec3(1.85, 1.20, 0.42), core) * lBoost * flick;
            vec3 darkBronze = mix(vec3(0.032, 0.020, 0.008), vec3(0.18, 0.115, 0.036), sat(core * 0.65 + 0.20)) * bPolish;
            vec3 rimMetal = vec3(0.32, 0.20, 0.06) * pow(1.0 - core, 2.2) * bPolish;
            vec3 lCol = mix(darkBronze + rimMetal, warmGlow, holes * (1.0 - metalMask));
            if (s == 0 && abs(loc.y) < 0.56) {
                float rib = smoothstep(0.45, 0.78, abs(c3));
                float frameBand = max(rib, 1.0 - smoothstep(0.04, 0.10, abs(abs(loc.y) - 0.28)));
                lCol = mix(warmGlow * 0.88, darkBronze * 0.75 + rimMetal, frameBand);
            }

            outT = ht;
            outCol = lCol;
            hit = true;
        }
    }
    return hit;
}

// Weathered terracotta tadelakt arches, dark cedar shelving and chased antique brassware
vec3 shadeSoukSurface(vec3 p, vec3 n, float matId, vec3 ray, float zScroll, float t, bool isRefl) {
    float pzLin = p.z + zScroll;
    float sb = 0.45 + 0.85 * sat(sunbeams);
    float bPolish = 0.50 + 0.85 * sat(brass);

    if (matId > 1.5 && matId < 2.5 && p.y > 5.15) {
        return evalSkylightRoof(p, zScroll);
    }

    float tex = isRefl ? noise2Z(vec2(p.y * 2.0, pzLin * 2.0), 48.0) : fbm3Z(vec2((p.x + p.y) * 2.5, pzLin * 2.5), 60.0);
    float fine = isRefl ? 0.5 : noise2Z(vec2(p.y * 12.0 + p.x * 8.0, pzLin * 10.0), 240.0);
    float grit = isRefl ? 0.5 : noise2Z(vec2(p.y * 24.0, pzLin * 16.0), 384.0);

    vec3 albedo;
    float specAmt = 0.06;
    if (matId < 1.5) {
        // Aged rose-terracotta Marrakech tadelakt plaster with flaking sandy limestone patches and alcove AO
        vec3 terraDark = vec3(0.14, 0.062, 0.044);
        vec3 terraWarm = vec3(0.32, 0.148, 0.098);
        vec3 terra = mix(terraDark, terraWarm, sat(tex * 0.65 + fine * 0.35));
        float peel = smoothstep(0.62, 0.80, tex);
        terra = mix(terra, vec3(0.28, 0.21, 0.15), peel * 0.52);
        // Deep shadowed recessed interior alcove walls for crisp bazaar depth contrast
        float alcoveAO = 1.0 - smoothstep(2.78, 3.85, abs(p.x)) * 0.72;
        albedo = terra * alcoveAO * (0.82 + 0.32 * grit);
    } else if (matId < 2.5) {
        float slat = 0.5 + 0.5 * sin(p.y * 42.0);
        albedo = mix(vec3(0.014, 0.008, 0.005), vec3(0.048, 0.028, 0.015), slat * 0.55 + tex * 0.45);
    } else {
        // Chased antique patinated Moroccan brass, hammered copper and dark bronze metalwork
        float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
        float bId = wrapMod(floor(pzLin / BAY_Z), 6.0);
        float tz = abs(bz) - 1.58;
        float trayRow = floor((p.y - 0.72) / 0.56);
        float ty = (p.y - 0.72) - (trayRow + 0.5) * 0.56;
        if (p.y < 0.72) { ty = p.y - 0.34; }
        float patSeed = hash21(vec2(bId * 3.0 + max(0.0, trayRow), floor(abs(p.x) * 2.0) + 13.7));
        float rT = length(vec2(tz, ty));
        vec2 ut = (rT > 1e-4) ? (vec2(tz, ty) / rT) : vec2(1.0, 0.0);
        float tc3 = ut.x * (4.0 * ut.x * ut.x - 3.0);
        float ts3 = ut.y * (3.0 - 4.0 * ut.y * ut.y);
        float tc6 = tc3 * tc3 - ts3 * ts3;
        float ts6 = 2.0 * ts3 * tc3;
        float tc12 = tc6 * tc6 - ts6 * ts6;
        float ts12 = 2.0 * ts6 * tc6;
        float chased = 0.5 + 0.5 * sin(rT * 42.0 + ts12 * 1.2) * tc12;
        float rimBevel = smoothstep(0.14, 0.24, rT);
        vec3 darkPatina = mix(vec3(0.075, 0.045, 0.016), vec3(0.125, 0.052, 0.022), patSeed);
        vec3 burnishedGold = mix(vec3(0.48, 0.33, 0.095), vec3(0.52, 0.24, 0.088), smoothstep(0.45, 0.85, patSeed));
        albedo = mix(darkPatina, burnishedGold, sat(0.20 + 0.38 * chased + 0.22 * fine + 0.24 * rimBevel)) * bPolish;
        specAmt = (0.95 + 0.35 * rimBevel) * bPolish;
    }

    // Crisp diagonal sunlit lattice patches splashing across the left terracotta piers
    float slatPat = smoothstep(0.32, 0.72, sin(pzLin * (20.0 * TAU / PERIOD_Z) + p.y * 3.2) * cos(pzLin * (15.0 * TAU / PERIOD_Z) - p.y * 1.8));
    float leftSun = (1.0 - smoothstep(-3.0, -2.4, p.x)) * smoothstep(0.6, 3.8, p.y) * sat(dot(n, normalize(vec3(0.72, 0.62, -0.32)))) * slatPat;
    vec3 directSun = vec3(2.25, 1.62, 0.88) * leftSun * sb * 0.95;

    vec3 amb = vec3(0.11, 0.075, 0.052) * (0.42 + 0.58 * sat(n.y * 0.5 + 0.5));
    vec3 lLit = evalSoukLights(p, n, zScroll, t);
    vec3 col = albedo * (amb + lLit + directSun);

    if (!isRefl && specAmt > 0.1) {
        vec3 refl = reflect(ray, n);
        float sp1 = pow(sat(dot(refl, normalize(vec3(0.18, 0.88, -0.42)))), 30.0) * specAmt;
        float sp2 = pow(sat(dot(refl, normalize(vec3(-0.32, 0.65, -0.68)))), 18.0) * specAmt * 0.72;
        float skySheen = pow(sat(refl.y), 3.0) * specAmt * 0.28;
        col += vec3(1.65, 1.15, 0.42) * (sp1 + sp2) * (0.45 + 0.65 * sat(lanterns)) + vec3(0.95, 0.84, 0.62) * skySheen * sb;
    }
    return col;
}

vec3 traceSoukWorld(vec3 eye, vec3 ray, float maxT, float zScroll, float t, bool isRefl, out float hitDist) {
    hitDist = maxT;
    float tm = isRefl ? 0.16 : 0.28;
    int maxSteps = isRefl ? 24 : 52;
    bool hitSolid = false;
    vec3 hp = eye;
    float matId = 1.0;

    for (int i = 0; i < 52; i++) {
        if (i >= maxSteps || tm >= maxT) { break; }
        vec3 p = eye + ray * tm;
        vec2 res = mapSouk(p, zScroll);
        if (res.x < 0.012 + 0.0012 * tm) {
            hitDist = tm;
            hp = p;
            matId = res.y;
            hitSolid = true;
            break;
        }
        tm += max(0.028, res.x * 0.78);
    }

    vec3 col = vec3(0.055, 0.038, 0.028);
    if (hitSolid) {
        float e = isRefl ? 0.028 : 0.016;
        float d0 = mapSouk(hp, zScroll).x;
        vec3 n = normalize(vec3(
            mapSouk(hp + vec3(e, 0.0, 0.0), zScroll).x - d0,
            mapSouk(hp + vec3(0.0, e, 0.0), zScroll).x - d0,
            mapSouk(hp + vec3(0.0, 0.0, e), zScroll).x - d0
        ) + vec3(1e-6));
        col = shadeSoukSurface(hp, n, matId, ray, zScroll, t, isRefl);
    }

    float lT;
    vec3 lCol;
    if (traceSoukLanterns(eye, ray, hitDist, zScroll, t, lT, lCol)) {
        hitDist = lT;
        col = lCol;
    }
    return col;
}

// Hand-cut glossy turquoise and ochre Moroccan zellige mosaic floor reflecting warm brass lanterns
vec3 shadeZelligeFloor(vec3 p, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float glz = sat(glaze);
    float sb = 0.45 + 0.85 * sat(sunbeams);
    float lBoost = 0.40 + 1.20 * sat(lanterns);

    vec2 tileUV = vec2(p.x * 4.0, pzLin * 4.0);
    vec2 tCell = vec2(floor(tileUV.x), wrapMod(floor(tileUV.y), 96.0));
    vec2 tFrac = fract(tileUV);
    float hTile = hash21(tCell + vec2(11.3, 29.7));
    float hTilt = hash21(tCell + vec2(37.1, 7.3));
    float grout = (1.0 - smoothstep(0.025, 0.085, min(tFrac.x, 1.0 - tFrac.x))) + (1.0 - smoothstep(0.025, 0.085, min(tFrac.y, 1.0 - tFrac.y)));

    vec3 tealTile = mix(vec3(0.036, 0.125, 0.132), vec3(0.105, 0.255, 0.232), hTile);
    vec3 ochreTile = mix(vec3(0.22, 0.155, 0.095), vec3(0.30, 0.215, 0.125), hTilt);
    float isOchre = smoothstep(0.72, 0.80, hash21(tCell + vec2(53.0, 19.0)));
    vec3 tileCol = mix(tealTile, ochreTile, isOchre);
    tileCol = mix(tileCol, vec3(0.038, 0.032, 0.026), sat(grout * 0.82));

    vec3 wn = normalize(vec3((hTile - 0.5) * 0.11 * glz, 1.0, (hTilt - 0.5) * 0.11 * glz));
    vec3 amb = vec3(0.13, 0.10, 0.080);
    vec3 lLit = evalSoukLights(p, wn, zScroll, t);

    float slatSpot = smoothstep(0.30, 0.78, sin(pzLin * (12.0 * TAU / PERIOD_Z) + p.x * 1.4)) * exp(-sq((p.x + 0.65) * 0.85));
    vec3 sunPatch = vec3(2.05, 1.52, 0.85) * slatSpot * sb * 0.68;
    vec3 col = tileCol * (amb + lLit + sunPatch);

    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.02, bounce.y);
    bounce = normalize(bounce);

    float rDist;
    vec3 reflCol = traceSoukWorld(p + vec3(0.0, 0.02, 0.0), bounce, 24.0, zScroll, t, true, rDist);

    float k0 = floor(pzLin / 4.0);
    vec3 glint = vec3(0.0);
    for (int k = 0; k <= 3; k++) {
        float idx = k0 + float(k);
        float lz = (idx + 0.5) * 4.0 - zScroll;
        float dz = lz - p.z;
        if (dz <= 0.3 || dz > 15.5) { continue; }
        float gFade = smoothstep(0.3, 1.8, dz) * (1.0 - smoothstep(10.5, 15.0, dz));
        vec3 toL = normalize(vec3(0.0, 3.55, lz) - p);
        float g = pow(sat(dot(bounce, toL)), 42.0) * gFade / (1.0 + 0.045 * sq(dz));
        glint += vec3(3.0, 1.88, 0.58) * g;
    }
    reflCol = reflCol * 0.52 + glint * lBoost * 0.68;

    float fres = mix(0.10, 0.68, pow(1.0 - sat(dot(wn, -ray)), 2.8)) * (0.35 + 0.65 * glz) * (1.0 - sat(grout * 0.75));
    return mix(col, reflCol, fres);
}

// Warm Marrakech incense haze and slanting diagonal afternoon sunlight shafts
vec3 applySoukAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t) {
    float sb = sat(sunbeams);
    float inc = sat(incense);

    float fog = 1.0 - exp(-max(0.0, min(depth, 30.0) - 4.5) * (0.024 + 0.040 * inc));
    float farHorizon = smoothstep(21.5, 28.5, depth);
    vec3 hazeCol = mix(vec3(0.13, 0.082, 0.048), vec3(0.35, 0.22, 0.11), 0.45 + 0.45 * sb);
    vec3 outCol = mix(col, hazeCol, sat(max(fog * 0.76, farHorizon)));

    if (sb > 0.02 && ray.z > 0.12) {
        vec3 shaftAcc = vec3(0.0);
        float bStep = 4.0;
        float k0 = floor((eye.z + zScroll) / bStep);
        for (int k = 0; k < 6; k++) {
            float idx = k0 + float(k);
            float sz = (idx + 0.45) * bStep - zScroll;
            float st = (sz - eye.z) / ray.z;
            if (st <= 1.2 || st >= depth || st > 23.0) { continue; }
            float rangeFade = smoothstep(1.4, 4.2, st) * (1.0 - smoothstep(16.5, 22.5, st));
            vec3 sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 5.35) { continue; }
            float beamX = 0.25 - (5.35 - sp.y) * 0.46;
            float env = exp(-sq((sp.x - beamX) * 0.92)) * smoothstep(0.0, 0.85, sp.y) * (1.0 - smoothstep(4.5, 5.35, sp.y));
            float slatCoord = (sp.x - beamX) * 3.8 + (5.35 - sp.y) * 0.35;
            float stripes = 0.35 + 0.65 * pow(sat(0.5 + 0.5 * sin(slatCoord * 2.8) * cos(slatCoord * 1.3 + wrapMod(idx, 6.0))), 1.5);
            float wisp = 0.65 + 0.35 * noise2(vec2(sp.x * 1.1 + 0.28 * sin(t), sp.y * 0.85 - 0.22 * cos(t)));
            shaftAcc += vec3(1.55, 1.12, 0.56) * env * stripes * wisp * rangeFade * 0.145;
        }
        outCol += shaftAcc * sb * (0.45 + 0.75 * inc);
    }
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(sway) - 0.5) * 1.25 + 0.10 * sin(t);
    float bobY = 0.025 * sin(2.0 * t);
    vec3 eye = vec3(swayX, 1.62 + (sat(altitude) - 0.5) * 0.65 + bobY, 0.0);
    vec3 lookAt = vec3(swayX * 0.25, 2.08 + (sat(altitude) - 0.5) * 0.25, 18.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    float floorT = 36.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        floorT = -eye.y / ray.y;
    }

    float worldDist;
    vec3 col = traceSoukWorld(eye, ray, min(floorT + 0.05, 32.0), zScroll, t, false, worldDist);
    float depth = worldDist;

    if (floorT < worldDist && floorT < 32.0) {
        depth = floorT;
        col = shadeZelligeFloor(eye + ray * floorT, ray, zScroll, t);
    }

    col = applySoukAtmosphere(eye, ray, col, depth, zScroll, t);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

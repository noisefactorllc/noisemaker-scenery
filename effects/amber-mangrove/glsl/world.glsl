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
uniform float canopy;
uniform float ripples;
uniform float mist;
uniform float tannin;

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

float sdSegment(vec3 p, vec3 a, vec3 b, float ra, float rb) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

// Winding mangrove lagoon centerline periodic over PERIOD_Z
float lagoonCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.82 * sin(a) - 0.30 * cos(2.0 * a + 0.5);
}

// Lacy sunlit mangrove canopy sky with warm golden-cream morning sky break (natural forest greens)
vec3 evalMangroveSky(vec3 rd, vec3 sunDir, float t) {
    float sb = 0.52 + 0.65 * sat(sunbeams);
    float cBoost = 0.55 + 0.85 * sat(canopy);
    float sunDot = sat(dot(rd, sunDir));

    vec3 skyCool = vec3(0.32, 0.40, 0.42);
    vec3 skyGold = vec3(0.84, 0.72, 0.46) * sb;
    vec3 tunnelGlow = mix(skyCool, skyGold, pow(max(1e-4, sunDot), 1.35));
    tunnelGlow += vec3(0.68, 0.52, 0.24) * pow(max(1e-4, sunDot), 20.0) * sb * 0.28;

    // Isotropic multi-scale lacy mangrove leaf clusters avoiding low-angle radial streaking
    vec2 cuv = rd.xz / (sat(rd.y) * 0.72 + 0.34);
    float sway = 0.045 * sin(t + cuv.x * 0.7);
    float bough = fbm4(cuv * 2.4 + vec2(sway, 0.0));
    vec2 rotUV = vec2(cuv.x * 0.80 - cuv.y * 0.60, cuv.x * 0.60 + cuv.y * 0.80);
    float leafA = noise2(cuv * 15.0 + vec2(bough * 2.0, -bough * 1.6));
    float leafB = noise2(rotUV * 31.0 - vec2(leafA * 1.5, bough * 2.1));
    float leafC = noise2(cuv * 54.0 + vec2(leafB * 1.8, -leafA * 1.4));
    float foliageTex = sat(leafA * 0.46 + leafB * 0.36 + leafC * 0.18);

    float archOpening = exp(-sq(rd.x * 4.0)) * smoothstep(-0.02, 0.36, rd.y);
    float sideWall = smoothstep(0.03, 0.30, abs(rd.x) + (bough - 0.5) * 0.30);
    float lacySprays = smoothstep(0.28, 0.58, foliageTex * 0.72 + bough * 0.42);
    float leafMask = sat((sideWall * 0.92 + lacySprays * 0.90) * (1.0 - archOpening * 0.48));

    vec3 deepLeaf = vec3(0.011, 0.028, 0.009) * cBoost;
    vec3 midLeaf = vec3(0.068, 0.138, 0.024) * cBoost;
    vec3 backlitGold = vec3(0.42, 0.46, 0.12) * cBoost * sb;
    vec3 canopyCol = mix(deepLeaf, midLeaf, sat(foliageTex * 0.72 + 0.18));
    canopyCol = mix(canopyCol, backlitGold, sat(pow(max(1e-4, sunDot), 1.55) * (0.28 + 0.72 * smoothstep(0.35, 0.82, foliageTex)) + archOpening * 0.38));
    vec3 skyOut = mix(tunnelGlow, canopyCol, leafMask * 0.94);
    float lowMist = 1.0 - smoothstep(0.01, 0.16, rd.y);
    vec3 horFog = mix(vec3(0.075, 0.088, 0.042), vec3(0.58, 0.46, 0.24) * (0.50 + 0.54 * sb), pow(max(1e-4, sunDot), 1.45) * 0.72);
    return mix(skyOut, horFog, lowMist * 0.88);
}

// Gnarled arching mangrove prop-root basketry, leaning trunks, twisted boughs and recessed dark bank
// matId: 1 = weathered gnarled mangrove bark and prop roots, 2 = recessed mangrove foliage wall
vec2 mapMangrove(vec3 p, float zScroll, bool isRefl) {
    float pzLin = p.z + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float cx = lagoonCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);
    float side = (dx >= 0.0) ? 1.0 : -1.0;

    float bayStep = 4.0;
    float bIdx = floor(pzLin / bayStep);
    float bMod = wrapMod(bIdx, 6.0);
    float bz = wrapMod(pzLin, bayStep) - 0.5 * bayStep;
    float h1 = hash21(vec2(bMod * 7.0 + side * 3.0, 11.0));
    float h2 = hash21(vec2(bMod * 13.0 - side * 5.0, 23.0));

    // Soft undulating mossy mangrove bank behind the tangled prop-root arches
    float bankWave = 0.24 * sin(a * 4.0 + p.y * 1.4 + side * 2.1) + 0.14 * cos(a * 7.0 - p.y * 2.2);
    float bankR = 3.92 + 0.34 * sin(a * 3.0 + side * 1.2) + 0.20 * cos(a * 6.0 - p.y * 1.4) + bankWave;
    float dBank = (bankR - ax) * 0.96;

    // Monotonic sky-gap opening + inward-only foliage scalloping (guarded by height bound to avoid lower-half noise cost)
    float dCanopy = 1.90 - p.y;
    if (p.y > 1.35) {
        float leafCarve = noise2Z(vec2(ax * 2.4 + 0.4 * sin(p.y * 2.2), pzLin * 2.0), 48.0) * 0.44;
        float leafPocket = isRefl ? 0.14 : noise2Z(vec2(p.y * 3.1 - 0.5 * cos(ax * 2.6), pzLin * 3.0), 72.0) * 0.28;
        float inwardCarve = max(0.0, leafCarve + leafPocket - 0.24);
        float skyRim = 0.96 + 0.34 * sin(a * 3.0 + side * 1.45) + 0.22 * sin(a * 5.0 - side * 0.8)
                     + 0.14 * cos(a * 7.0 + p.y * 0.55 + side * 2.1);
        float skyGap = skyRim - ax;
        float clumpWave = 0.28 * sin(a * 5.0 + dx * 1.7) + 0.18 * cos(a * 9.0 - p.y * 2.1);
        float tunnelR = 2.95 + 0.24 * sin(a * 3.0 + side * 0.7) + clumpWave * 0.45;
        float vaultDist = length(vec2(dx * 0.76, (p.y - 1.32) * 0.90));
        dCanopy = max(tunnelR - vaultDist + inwardCarve * 0.72, 2.06 - p.y + clumpWave * 0.32 + inwardCarve * 0.52);
        dCanopy = max(dCanopy, skyGap + inwardCarve * 0.35);
    }

    // Gnarled leaning main mangrove trunk grounded deep into the lagoon floor with tapering boughs tucked into foliage
    vec3 pLoc = vec3(ax, p.y, bz);
    float bendX = 0.24 * sin(p.y * 1.15 + bMod * 1.7);
    float bendZ = 0.18 * cos(p.y * 0.95 - bMod * 2.1);
    vec3 pGnarl = pLoc + vec3(bendX, 0.0, bendZ);
    float trunkBaseX = 3.22 + 0.34 * (h1 - 0.5);
    float trunkZ = (h2 - 0.5) * 0.92;
    float leanIn = 1.32 + 0.34 * h1;
    vec3 tA = vec3(trunkBaseX, 1.12, trunkZ);
    vec3 tB = vec3(trunkBaseX - leanIn, 5.85, trunkZ + 0.32 * (h1 - 0.5));
    float dTrunk = sdSegment(pGnarl, tA, tB, 0.195, 0.105);
    float dStem = sdSegment(pGnarl, vec3(trunkBaseX + 0.18, -0.72, trunkZ), tA, 0.155, 0.185);
    float dWood = min(dTrunk, dStem);
    if (p.y > 1.95) {
        vec3 boughA = mix(tA, tB, 0.36);
        vec3 boughMid = vec3(1.78 + 0.24 * h1, 3.40 + 0.22 * h2, clamp(trunkZ + 0.32 * (h1 - 0.5), -1.45, 1.45));
        vec3 boughB = vec3(1.22 + 0.24 * h2, 4.38 + 0.26 * h1, clamp(trunkZ + 0.64 * (h1 - 0.5), -1.52, 1.52));
        vec3 boughFork = vec3(1.38 + 0.26 * h1, 4.92 + 0.22 * h2, clamp(trunkZ - 0.50 * (h2 - 0.45), -1.52, 1.52));
        dWood = min(dWood, sdSegment(pGnarl, boughA, boughMid, 0.114, 0.068));
        dWood = min(dWood, sdSegment(pGnarl, boughMid, boughB, 0.066, 0.016));
        if (!isRefl) {
            dWood = min(dWood, sdSegment(pGnarl, boughMid, boughFork, 0.058, 0.015));
            vec3 upperA = mix(tA, tB, 0.64);
            vec3 upperB = vec3(1.26 + 0.28 * h1, 5.38 + 0.22 * h2, clamp(trunkZ - 0.36 * (h1 - 0.5), -1.52, 1.52));
            dWood = min(dWood, sdSegment(pGnarl, upperA, upperB, 0.062, 0.016));
            // Asymmetric overarching sky-bridge boughs breaking the central bright canopy gap on alternating bays
            if (p.y > 3.15 && fract(bMod * 0.5 + (side > 0.0 ? 0.25 : 0.75)) > 0.45) {
                vec3 spanA = vec3(1.52 + 0.22 * h1, 3.65 + 0.35 * h2, clamp(trunkZ + 0.24 * (h2 - 0.5), -1.48, 1.48));
                vec3 spanMid = vec3(0.52 + 0.28 * h2, 4.55 + 0.32 * h1, clamp(trunkZ - 0.30 * (h1 - 0.5), -1.48, 1.48));
                vec3 spanTip = vec3(-0.22 + 0.36 * h1, 4.92 + 0.26 * h2, clamp(trunkZ - 0.55 * (h2 - 0.5), -1.52, 1.52));
                dWood = min(dWood, sdSegment(pGnarl, spanA, spanMid, 0.064, 0.036));
                dWood = min(dWood, sdSegment(pGnarl, spanMid, spanTip, 0.035, 0.014));
            }
        }
    }

    // Secondary upright leaning outer trunk plunging cleanly into the water
    if (ax > 2.45) {
        float dTrunk2 = sdSegment(pGnarl, vec3(trunkBaseX + 0.65, -0.72, clamp(trunkZ - 0.90, -1.55, 1.55)), vec3(trunkBaseX + 0.12, 5.85, clamp(trunkZ - 0.68, -1.55, 1.55)), 0.165, 0.095);
        dWood = min(dWood, dTrunk2);
    }

    // Tangled woven basketry of arching mangrove prop roots + fine twining lower rootlets
    if (ax > 1.24 && ax < 4.25 && p.y < 2.15 && p.y > -0.60) {
        for (int r = 0; r < 6; r++) {
            float fr = float(r);
            float rh = hash21(vec2(bMod * 11.0 + fr * 5.3, side * 17.0 + 3.0));
            float zOff = (fr - 2.5) * 0.48 + (rh - 0.5) * 0.24;
            float footZ = clamp(trunkZ + zOff, -1.66, 1.66);
            float topY = 1.12 + 0.64 * rh;
            float topFrac = sat((topY - 1.12) / (5.85 - 1.12));
            float topTrunkX = mix(trunkBaseX, trunkBaseX - leanIn, topFrac) - 0.24 * sin(topY * 1.15 + bMod * 1.7);
            float topTrunkZ = clamp(mix(trunkZ, trunkZ + 0.32 * (h1 - 0.5), topFrac) - 0.18 * cos(topY * 0.95 - bMod * 2.1), -1.60, 1.60);
            float footX = 1.92 + 0.96 * fract(rh * 4.3 + fr * 0.27);
            float u = sat((topY - p.y) / max(0.25, topY + 0.55));
            float uSafe = max(1e-4, u);
            float uCurveX = sqrt(uSafe);
            float uCurveZ = uSafe * (1.32 - 0.32 * uSafe);
            float archX = mix(topTrunkX, footX, uCurveX) + 0.08 * sin(u * PI * 2.0 + fr * 1.4);
            float archZ = clamp(mix(topTrunkZ, footZ, uCurveZ) + 0.05 * cos(u * PI * 2.0 + rh * 5.0), -1.72, 1.72);
            float rRad = mix(0.054, 0.032, u);
            float dRoot = length(vec2(ax - archX, bz - archZ)) - rRad;
            dRoot = max(dRoot, max(p.y - topY, -0.72 - p.y));
            dWood = min(dWood, dRoot);

            // Fine twining secondary aerial rootlets splitting from the lower half of alternating prop roots
            if (!isRefl && r < 3 && p.y < 1.18) {
                float splitY = 0.58 + 0.44 * fract(rh * 7.1 + 0.2);
                float uSplit = sat((topY - splitY) / max(0.25, topY + 0.55));
                float sx = mix(topTrunkX, footX, sqrt(max(1e-4, uSplit))) + 0.08 * sin(uSplit * PI * 2.0 + fr * 1.4);
                float sz = clamp(mix(topTrunkZ, footZ, uSplit * (1.32 - 0.32 * uSplit)) + 0.05 * cos(uSplit * PI * 2.0 + rh * 5.0), -1.68, 1.68);
                float subU = sat((splitY - p.y) / max(0.22, splitY + 0.52));
                float subFootX = max(1.56, footX - 0.36 - 0.22 * fract(rh * 5.7));
                float subFootZ = clamp(footZ + (fract(rh * 9.3) - 0.5) * 0.62, -1.72, 1.72);
                float subX = mix(sx, subFootX, sqrt(max(1e-4, subU))) + 0.045 * sin(subU * PI * 2.6 + fr * 2.3);
                float subZ = clamp(mix(sz, subFootZ, subU) + 0.045 * cos(subU * PI * 2.2 - rh * 6.0), -1.74, 1.74);
                float dSub = length(vec2(ax - subX, bz - subZ)) - mix(0.029, 0.017, subU);
                dSub = max(dSub, max(p.y - splitY, -0.72 - p.y));
                dWood = min(dWood, dSub);
            }
        }
    }

    float dFoliage = min(dBank, dCanopy);
    if (dWood < dFoliage) { return vec2(dWood, 1.0); }
    return vec2(dFoliage, 2.0);
}

// Weathered gnarly mangrove bark with dark tide-line staining and lacy dappled mangrove foliage
vec3 shadeMangroveSurface(vec3 p, vec3 n, float matId, vec3 ray, float zScroll, vec3 sunDir, bool isRefl) {
    float pzLin = p.z + zScroll;
    float sb = 0.52 + 0.65 * sat(sunbeams);
    float cBoost = 0.55 + 0.85 * sat(canopy);
    float tex = isRefl ? noise2Z(vec2(p.y * 3.0, pzLin * 2.0), 48.0) : fbm3Z(vec2((p.x + p.y) * 3.2, pzLin * 2.0), 48.0);

    if (matId < 1.5) {
        // Deep longitudinal bark flutes, weathered lenticel ridges, pale moss-lichen flecks, and glossy wet tide collar
        float grain = noise2Z(vec2(p.y * 9.5 + p.x * 6.5, pzLin * 5.0), 120.0);
        float ridge = noise2Z(vec2(p.y * 26.0 + p.x * 20.0, pzLin * 12.0), 288.0);
        float flutePh = (p.x * 26.0 + pzLin * (TAU * 5.0 / PERIOD_Z)) + grain * 4.6 + sin(p.y * 3.8) * 0.65;
        float flute = 0.5 + 0.5 * sin(flutePh);
        float fluteSharp = smoothstep(0.16, 0.78, flute);
        float fluteSlope = cos(flutePh);
        float barkTone = sat(tex * 0.38 + grain * 0.28 + ridge * 0.16 + fluteSharp * 0.24);
        vec3 bark = mix(vec3(0.026, 0.019, 0.012), vec3(0.185, 0.132, 0.084), barkTone);
        bark *= mix(0.58, 1.08, fluteSharp);
        float wetLine = 1.0 - smoothstep(0.0, 0.52, p.y);
        bark *= mix(1.0, 0.30, wetLine);
        float lichen = smoothstep(0.64, 0.85, grain) * smoothstep(0.85, 3.0, p.y);
        bark = mix(bark, vec3(0.11, 0.15, 0.08), lichen * 0.44);

        vec3 nb = normalize(n + vec3(fluteSlope * 0.36 + (grain - 0.5) * 0.22, (ridge - 0.5) * 0.16, fluteSlope * 0.32 + (tex - 0.5) * 0.20));
        float ndl = sat(dot(nb, sunDir));
        float rim = pow(max(1e-4, 1.0 - sat(dot(nb, -ray))), 2.8) * smoothstep(-0.1, 0.8, dot(ray, sunDir) + 0.35);
        vec3 hVec = normalize(sunDir - ray);
        float wetSpec = pow(max(1e-4, sat(dot(nb, hVec))), 34.0) * wetLine * 0.42 * sb;
        vec3 amb = mix(vec3(0.048, 0.072, 0.032), vec3(0.155, 0.205, 0.088), sat(nb.y * 0.5 + 0.5)) * mix(0.72, 1.0, fluteSharp);
        vec3 sunLit = vec3(1.50, 1.24, 0.68) * ndl * sb * (0.32 + 0.68 * smoothstep(0.2, 3.6, p.y));
        return bark * (amb + sunLit) + vec3(0.78, 0.64, 0.28) * (rim * 0.24 * sb + wetSpec);
    }

    // Crisp non-streaked isotropic mangrove leaf clusters with dark inner shadow pockets and glowing sunlit tips
    float leafA = isRefl ? tex : noise2Z(vec2(p.x * 8.5 + 1.8 * sin(p.y * 3.4), pzLin * 6.0), 144.0);
    float leafB = isRefl ? 0.5 : noise2Z(vec2(p.y * 14.0 - 2.2 * cos(p.x * 4.5), pzLin * 11.0), 264.0);
    float leafMicro = isRefl ? 0.5 : noise2Z(vec2(p.x * 23.0 + p.y * 9.0, pzLin * 16.0), 384.0);
    float leafCluster = sat(tex * 0.32 + leafA * 0.34 + leafB * 0.22 + leafMicro * 0.12);
    float shadowPocket = smoothstep(0.22, 0.68, leafCluster);

    vec3 deepShadow = vec3(0.008, 0.022, 0.007) * cBoost;
    vec3 forestLeaf = vec3(0.056, 0.132, 0.022) * cBoost;
    vec3 sunlitGold = vec3(0.38, 0.44, 0.10) * cBoost * sb;

    float heightSun = smoothstep(0.6, 4.2, p.y);
    vec3 albedo = mix(deepShadow, forestLeaf, shadowPocket);
    albedo = mix(albedo, sunlitGold, sat(heightSun * smoothstep(0.50, 0.82, leafA * 0.45 + leafB * 0.35 + leafMicro * 0.20) * (0.38 + 0.62 * sat(dot(n, sunDir) * 0.5 + 0.5))));
    vec3 amb = vec3(0.09, 0.13, 0.055) * (0.38 + 0.62 * heightSun);
    vec3 sunLit = vec3(1.38, 1.16, 0.62) * (0.20 + 0.80 * sat(dot(n, sunDir))) * heightSun * sb;
    float leafBacklit = pow(max(1e-4, sat(dot(ray, sunDir) * 0.5 + 0.5)), 2.2) * heightSun * smoothstep(0.45, 0.84, leafB * 0.6 + leafMicro * 0.4) * sb;
    return albedo * (amb + sunLit) + vec3(0.46, 0.50, 0.12) * leafBacklit * 0.26;
}

vec3 traceMangroveWorld(vec3 eye, vec3 ray, float maxT, float zScroll, float t, vec3 sunDir, bool isRefl, out float hitDist) {
    hitDist = maxT;
    float tm = isRefl ? 0.14 : 0.08;
    int maxSteps = isRefl ? 16 : 38;
    bool hitSolid = false;
    vec3 hp = eye;
    float matId = 2.0;

    for (int i = 0; i < 44; i++) {
        if (i >= maxSteps || tm >= maxT) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 5.8 && ray.y > 0.0) { break; }
        vec2 res = mapMangrove(p, zScroll, isRefl);
        if (res.x < 0.011 + 0.0014 * tm) {
            hitDist = tm;
            hp = p;
            matId = res.y;
            hitSolid = true;
            break;
        }
        tm += max(0.024, res.x * 0.78);
    }

    vec3 col = evalMangroveSky(ray, sunDir, t);
    if (hitSolid) {
        float e = isRefl ? 0.032 : 0.018;
        float d0 = mapMangrove(hp, zScroll, isRefl).x;
        vec3 n = normalize(vec3(
            mapMangrove(hp + vec3(e, 0.0, 0.0), zScroll, isRefl).x - d0,
            mapMangrove(hp + vec3(0.0, e, 0.0), zScroll, isRefl).x - d0,
            mapMangrove(hp + vec3(0.0, 0.0, e), zScroll, isRefl).x - d0
        ) + vec3(1e-6));
        col = shadeMangroveSurface(hp, n, matId, ray, zScroll, sunDir, isRefl);
    }
    return col;
}

// Glassy mirror-dark tannin-amber lagoon reflecting the arched root tunnel and sunlit canopy
vec3 shadeLagoonWater(vec3 p, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float ripAmp = 0.014 + 0.042 * sat(ripples);
    float tanRich = sat(tannin);
    float sb = 0.52 + 0.65 * sat(sunbeams);

    float ax = abs(p.x - lagoonCenterX(pzLin));
    float rootZone = smoothstep(1.25, 2.45, ax);
    float rootWake = rootZone * sin(ax * 14.0 - t * 2.0 + sin(pzLin * (TAU / 4.0)) * 2.2) * 0.55;
    float rootCap = rootZone * (noise2Z(vec2(p.x * 16.5 - 0.28 * sin(t), pzLin * 16.0), 384.0) - 0.5) * 0.72;
    float w1 = sin(pzLin * (TAU / 3.0) - t * 2.0 + sin(p.x * 2.2) * 1.35) * 0.52;
    float wCross = sin(p.x * 3.8 + pzLin * (TAU / 4.0) + t) * 0.40;
    float w2 = noise2Z(vec2(p.x * 2.8 + 0.22 * cos(t), pzLin * 5.0), 120.0) - 0.5;
    float w3 = noise2Z(vec2(p.x * 7.5 - 0.25 * sin(t), pzLin * 11.0), 264.0) - 0.5;
    float ripBreak = 1.0 + 0.62 * rootZone;
    vec3 wn = normalize(vec3((wCross * 0.35 + w2 * 0.60 + w3 * 0.55 + rootWake * 0.48 + rootCap * 0.52) * ripAmp * 1.05 * ripBreak, 1.0, (w1 * 0.55 + w2 * 0.68 + w3 * 0.55 + rootWake * 0.38 + rootCap * 0.48) * ripAmp * 1.75 * ripBreak));

    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);

    float rDist;
    vec3 reflCol = traceMangroveWorld(p + vec3(0.0, 0.02, 0.0), bounce, 28.0, zScroll, t, sunDir, true, rDist);
    float rFog = 1.0 - exp(-max(0.0, min(rDist, 28.0) - 2.2) * (0.036 + 0.044 * sat(mist)));
    float rFar = smoothstep(11.5, 22.0, min(rDist, 28.0)) * (1.0 - smoothstep(0.14, 0.38, bounce.y));
    vec3 rFogCol = mix(vec3(0.075, 0.088, 0.042), vec3(0.58, 0.46, 0.24) * (0.50 + 0.54 * sat(sunbeams)), pow(max(1e-4, sat(dot(bounce, sunDir))), 1.45) * 0.72);
    reflCol = mix(reflCol, rFogCol, sat(max(rFog * 0.78, rFar)));

    vec3 tanninDeep = mix(vec3(0.010, 0.008, 0.005), vec3(0.044, 0.024, 0.007), tanRich);
    float fres = mix(0.10, 0.78, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 3.0));
    vec3 col = mix(tanninDeep, reflCol * vec3(0.74, 0.58, 0.36), fres);

    vec2 leafCell = vec2(floor(p.x * 2.2), wrapMod(floor(pzLin * 2.0), 48.0));
    float lh = hash21(leafCell + vec2(31.0, 17.0));
    if (lh > 0.86) {
        vec2 lf = vec2(fract(p.x * 2.2), fract(pzLin * 2.0)) - vec2(0.5);
        vec2 j = (vec2(hash21(leafCell + 3.0), hash21(leafCell + 9.0)) - 0.5) * 0.55;
        vec2 ld = lf - j;
        float leafSpot = 1.0 - smoothstep(0.03, 0.065, length(vec2(ld.x * 1.8, ld.y * 0.9)));
        col = mix(col, vec3(0.28, 0.21, 0.045) * sb, leafSpot * 0.85);
    }

    float glint = pow(max(1e-4, sat(dot(bounce, sunDir))), 84.0) * 0.78 * sb;
    col += vec3(1.00, 0.84, 0.46) * glint;
    return col;
}

// Morning crepuscular sunbeams slicing diagonally down through the mangrove tunnel and humid mist
vec3 applyLagoonAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t, vec3 sunDir) {
    float sb = sat(sunbeams);
    float mAmt = sat(mist);

    vec3 fogCol = mix(vec3(0.075, 0.088, 0.042), vec3(0.58, 0.46, 0.24) * (0.50 + 0.54 * sb), pow(max(1e-4, sat(dot(ray, sunDir))), 1.45) * 0.72);
    float dClamped = min(depth, 30.0);
    float fog = 1.0 - exp(-max(0.0, dClamped - 3.5) * (0.026 + 0.036 * mAmt));
    float farHorizon = smoothstep(13.5, 22.0, dClamped) * (1.0 - smoothstep(0.14, 0.36, ray.y));
    vec3 outCol = mix(col, fogCol, sat(max(fog * 0.76 * (1.0 - smoothstep(0.28, 0.56, ray.y) * smoothstep(26.0, 29.8, dClamped)), farHorizon)));

    if (sb > 0.02 && ray.z > 0.12) {
        vec3 shaftAcc = vec3(0.0);
        float layerStep = 8.0;
        float pz0 = eye.z + zScroll;
        float k0 = floor(pz0 / layerStep);
        for (int k = 0; k < 3; k++) {
            float bIdx = k0 + float(k);
            float sz = (bIdx + 0.55) * layerStep - zScroll;
            float st = (sz - eye.z) / ray.z;
            if (st <= 1.2 || st >= depth || st > 24.0) { continue; }
            float rangeFade = smoothstep(1.8, 5.0, st) * (1.0 - smoothstep(16.5, 22.5, st));
            vec3 sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 5.4) { continue; }
            float cx = lagoonCenterX(sz + zScroll);
            float bMod = wrapMod(bIdx, 3.0);
            float tilt = (bMod < 1.5) ? 0.36 : -0.34;
            float beamX = cx + (4.5 - sp.y) * tilt;
            float env = exp(-sq((sp.x - beamX) * 0.75)) * smoothstep(0.0, 0.9, sp.y) * (1.0 - smoothstep(4.2, 5.4, sp.y));
            float stripes = 0.50 + 0.50 * sin((sp.x - beamX) * 6.5 + 0.25 * sin(t + bMod * 2.1));
            shaftAcc += vec3(1.10, 1.02, 0.54) * env * (0.35 + 0.65 * stripes) * rangeFade * 0.155;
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

    float swayX = (sat(drift) - 0.5) * 0.80 + 0.075 * sin(t);
    float eyeY = 0.72 + (sat(altitude) - 0.5) * 0.42 + 0.024 * cos(2.0 * t);
    vec3 eye = vec3(lagoonCenterX(zScroll) + swayX, eyeY, 0.0);
    vec3 lookAt = vec3(lagoonCenterX(zScroll + 12.0) + swayX * 0.25, 1.38 + (sat(altitude) - 0.5) * 0.20, 14.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.86 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(0.18, 0.48, 0.86));

    float waterT = 36.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    float worldDist;
    vec3 col = traceMangroveWorld(eye, ray, min(waterT + 0.05, 30.0), zScroll, t, sunDir, false, worldDist);
    float depth = worldDist;

    if (waterT < worldDist && waterT < 30.0) {
        depth = waterT;
        col = shadeLagoonWater(eye + ray * waterT, ray, zScroll, t, sunDir);
    }

    col = applyLagoonAtmosphere(eye, ray, col, depth, zScroll, t, sunDir);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

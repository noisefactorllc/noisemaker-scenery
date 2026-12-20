#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float blossom;
uniform float sunbeams;
uniform float breeze;
uniform float moss;
uniform float petals;
uniform float drift;
uniform float warmth;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float BAY_Z = 3.0;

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

float sdSegment(vec3 p, vec3 a, vec3 b, float ra, float rb) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

// Winding Japanese botanical garden footpath centerline periodic over PERIOD_Z
float pathCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.78 * sin(a) - 0.26 * cos(2.0 * a + 0.45);
}

// Sunlit golden spring garden canopy and filtered foliage sky beyond the wisteria tunnel
vec3 evalGardenSky(vec3 rd, vec3 sunDir) {
    float sb = 0.55 + 0.65 * sat(sunbeams);
    float up = sat(rd.y);
    float sunDot = sat(dot(rd, sunDir));
    float az = atan(rd.x, max(rd.z, 0.001));

    vec3 skyPale = vec3(0.42, 0.56, 0.64);
    vec3 skyGold = vec3(0.88, 0.80, 0.54) * sb;
    vec3 sky = mix(skyGold, skyPale, smoothstep(0.06, 0.55, up));
    sky += vec3(0.68, 0.58, 0.34) * pow(max(1e-4, sunDot), 10.0) * 0.38 * sb;

    // Distant layered Japanese botanical garden trees glowing chartreuse, emerald, and warm sun-dappled gold
    float treeLineFar = 0.36 + 0.14 * fbm4(vec2(az * 5.8 + 1.1, 2.4)) + 0.04 * fbm4(vec2(az * 19.0, 5.1));
    if (rd.y < treeLineFar) {
        float leafA = fbm4(vec2(az * 28.0, rd.y * 32.0));
        float leafB = fbm4(vec2(az * 68.0 + leafA * 1.8, rd.y * 74.0));
        float canTex = sat(leafA * 0.58 + leafB * 0.42);
        vec3 deepTree = vec3(0.036, 0.075, 0.022);
        vec3 midTree = vec3(0.14, 0.24, 0.055);
        vec3 sunlitTree = vec3(0.46, 0.54, 0.19) * sb;
        vec3 treeCol = mix(deepTree, midTree, smoothstep(0.24, 0.65, canTex));
        treeCol = mix(treeCol, sunlitTree, sat(smoothstep(0.55, 0.88, canTex) * (0.45 + 0.55 * pow(max(1e-4, sunDot), 1.6))));
        treeCol = mix(treeCol, vec3(0.62, 0.60, 0.38) * sb, (1.0 - smoothstep(0.0, 0.22, max(0.0, rd.y))) * 0.48);
        sky = mix(sky, treeCol, 1.0 - smoothstep(treeLineFar - 0.008, treeLineFar, rd.y));
    }

    // Dense vaulted overhead wisteria foliage canopy sealing steep upward rays with filtered leaf chinks
    if (rd.y > 0.18) {
        vec2 cUV = rd.xz / (rd.y + 0.12);
        float cLeafA = fbm4(cUV * 3.4 + vec2(2.1, -1.7));
        float cLeafB = fbm4(cUV * 8.2 + vec2(cLeafA * 1.6, -cLeafA * 1.3));
        float canCov = smoothstep(0.18, 0.46, rd.y);
        float leafDens = smoothstep(0.16, 0.58, cLeafA * 0.56 + cLeafB * 0.44);
        vec3 deepLeaf = vec3(0.022, 0.062, 0.015);
        vec3 midLeaf = vec3(0.11, 0.21, 0.042);
        vec3 wispLilac = vec3(0.32, 0.20, 0.48);
        vec3 overCol = mix(deepLeaf, midLeaf, sat(cLeafB * 0.72 + 0.18));
        overCol = mix(overCol, wispLilac, smoothstep(0.56, 0.86, cLeafA) * 0.55 * sat(blossom));
        float chink = smoothstep(0.84, 0.96, 1.0 - (cLeafA * 0.6 + cLeafB * 0.4));
        sky = mix(sky, overCol, sat(canCov * (0.78 + 0.22 * leafDens) * (1.0 - chink * 0.52)));
    }
    return sky;
}

// Mossy garden terrain height: flat recessed path, cut stone curbs, gently mounded velvet moss flanks
float gardenGroundY(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cx = pathCenterX(pzLin);
    float ax = abs(xz.x - cx);
    float bankRise = smoothstep(1.32, 2.65, ax) * 0.22 + smoothstep(2.65, 5.6, ax) * 0.34;
    float hummock = (noise2Z(vec2(xz.x * 1.4, pzLin * 1.0), 24.0) - 0.45) * 0.085 * smoothstep(1.25, 2.4, ax);
    return bankRise + hummock;
}

// Timber pergola architecture and mossy stone garden curbs
// matId: 1 = garden ground (stepping stones / gravel / moss banks), 2 = mossy cut-stone path curb, 3 = weathered cedar timber
vec2 mapPergola(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float cx = pathCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float pierZ = abs(abs(bz) - 0.5 * BAY_Z);

    float gY = gardenGroundY(p.xz, zScroll);
    float dGround = p.y - gY;
    vec2 best = vec2(dGround, 1.0);

    // Cut-stone mossy garden curb lining both edges of the stepping-stone path
    float curbBump = 0.015 * sin(pzLin * (40.0 * TAU / PERIOD_Z));
    float dCurb = sdBox(vec3(ax - 1.26, p.y - 0.10, bz), vec3(0.11, 0.12 + curbBump, BAY_Z * 0.52)) - 0.025;
    if (dCurb < best.x) { best = vec2(dCurb, 2.0); }

    // Weathered cedar timber pergola corridor bound
    if (ax < 3.6 && p.y < 3.65) {
        // Vertical round cedar posts seated firmly into the moss banks
        float postX = 2.18;
        float dPost = max(length(vec2(ax - postX, pierZ)) - 0.115, max(-0.2 - p.y, p.y - 3.16));

        // Diagonal cedar timber knee braces supporting the overhead beam
        vec3 pSym = vec3(ax, p.y, pierZ);
        float dBrace = sdSegment(pSym, vec3(postX, 2.02, 0.0), vec3(1.12, 3.04, 0.0), 0.072, 0.068);

        // Overhead horizontal crossbeam at each bay and longitudinal trellis rafters
        float dCrossBeam = sdBox(vec3(ax - 1.20, p.y - 3.08, pierZ), vec3(1.22, 0.095, 0.085));
        float dTopLongOut = sdBox(vec3(ax - postX, p.y - 3.16, bz), vec3(0.085, 0.085, BAY_Z * 0.52));
        float dTopLongMid = sdBox(vec3(ax - 1.08, p.y - 3.22, bz), vec3(0.055, 0.060, BAY_Z * 0.52));
        float dTopLongCtr = sdBox(vec3(ax, p.y - 3.22, bz), vec3(0.055, 0.060, BAY_Z * 0.52));
        float dRoofRafter = min(min(dTopLongOut, dTopLongMid), dTopLongCtr);

        // Dual horizontal wooden side fence rails carrying side wisteria vines
        float dRailLo = max(length(vec2(ax - (postX + 0.05), p.y - 0.88)) - 0.055, -1.0);
        float dRailHi = max(length(vec2(ax - (postX + 0.05), p.y - 1.82)) - 0.055, -1.0);

        // Helical gnarled woody wisteria vines coiling up cedar posts and twining along both side rails
        float postAng = p.y * 4.4 + (dx > 0.0 ? 0.0 : 2.1);
        vec2 postCoil = vec2(ax - postX - 0.145 * cos(postAng), pierZ - 0.145 * sin(postAng));
        float dPostVine = max(length(postCoil) - (0.042 + 0.010 * sin(p.y * 9.0)), max(-0.15 - p.y, p.y - 3.22));
        float railAng = pzLin * (12.0 * TAU / PERIOD_Z);
        float dRailVineHi = length(vec2(ax - (postX + 0.05 + 0.085 * cos(railAng)), p.y - (1.82 + 0.085 * sin(railAng)))) - 0.036;
        float dRailVineLo = length(vec2(ax - (postX + 0.05 + 0.080 * cos(railAng * 1.5 + 1.2)), p.y - (0.88 + 0.080 * sin(railAng * 1.5 + 1.2)))) - 0.034;
        float dVine = min(dPostVine, min(dRailVineHi, dRailVineLo));

        float dWood = min(min(dPost, dBrace), min(min(dCrossBeam, dRoofRafter), min(dRailLo, dRailHi)));
        if (dWood < best.x) { best = vec2(dWood, 3.0); }
        if (dVine < best.x) { best = vec2(dVine, 4.0); }
    }
    return best;
}

// Shade stepping stones, fallen lavender petal drifts, velvet moss banks, stone curbs, and mossy cedar beams
vec3 shadePergola(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float cx = pathCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);
    float mBoost = 0.45 + 0.85 * sat(moss);
    float pBoost = sat(petals);
    float sb = 0.55 + 0.65 * sat(sunbeams);

    // Filtered dappled sunlight falling through the overhead wisteria trellis onto path and beams
    float dap = fbm3Z(vec2((p.x - p.y * 0.55) * 1.9, (pzLin - p.y * 0.35) * 1.25), 30.0);
    float sunPatch = smoothstep(0.38, 0.72, dap) * (0.45 + 0.55 * smoothstep(0.2, 2.2, ax));

    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float pierZ = abs(abs(bz) - 0.5 * BAY_Z);
    float postAO = 1.0 - 0.62 * exp(-sq(length(vec2(ax - 2.18, pierZ)) * 2.4)) * (1.0 - smoothstep(0.0, 0.72, p.y));
    float curbAO = 1.0 - 0.44 * exp(-sq((ax - 1.26) * 4.8)) * (1.0 - smoothstep(0.0, 0.34, p.y));
    float ao = min(postAO, curbAO);

    vec3 n = nIn;
    vec3 albedo = vec3(0.2);

    if (matId < 1.5) {
        float grit = fbm3Z(vec2(p.x * 4.5, pzLin * 3.0), 72.0);
        float fine = noise2Z(vec2(p.x * 22.0, pzLin * 20.0), 480.0);

        // Staggered irregular chipped Japanese granite flagstones with mossy joints
        float warpX = (grit - 0.5) * 0.24 + (fine - 0.5) * 0.06;
        float warpZ = (noise2Z(vec2(p.x * 3.2 + 4.1, pzLin * 2.5), 60.0) - 0.5) * 0.22;
        float rowScale = 24.0 / PERIOD_Z;
        float rCoord = (pzLin + warpZ) * rowScale;
        float rIdx = floor(rCoord);
        float rMod = wrapMod(rIdx, 24.0);
        float rFrac = fract(rCoord) - 0.5;
        float colOff = wrapMod(rIdx, 2.0) * 0.48 + (hash21(vec2(rMod * 5.3, 13.7)) - 0.5) * 0.18;
        float cCoord = (dx + warpX) * 1.18 + colOff;
        float cIdx = floor(cCoord);
        float cFrac = fract(cCoord) - 0.5;
        float slabHash = hash21(vec2(cIdx * 17.3 + 2.1, rMod * 11.9 + 7.4));
        float slabW = 0.42 + 0.05 * hash21(vec2(cIdx * 9.1, rMod * 19.3));
        float slabL = 0.41 + 0.05 * hash21(vec2(cIdx * 13.7, rMod * 4.7));
        float cornerCut = (abs(cFrac) + abs(rFrac)) * 0.72;
        float slabSDF = max(max(abs(cFrac) - slabW, abs(rFrac) - slabL), cornerCut - 0.62) + (fine - 0.5) * 0.035;
        float inPath = 1.0 - smoothstep(0.96, 1.15, ax + (grit - 0.5) * 0.12);
        float onStone = (1.0 - smoothstep(-0.045, 0.015, slabSDF)) * inPath;
        float jointDark = smoothstep(-0.06, 0.02, slabSDF) * inPath;

        vec3 stoneBase = mix(vec3(0.15, 0.145, 0.135), vec3(0.32, 0.30, 0.265), sat(slabHash * 0.45 + grit * 0.35 + fine * 0.20));
        vec3 stoneCol = stoneBase * (1.0 - jointDark * 0.34);
        vec3 dirtCol = mix(vec3(0.068, 0.062, 0.048), vec3(0.14, 0.12, 0.095), sat(grit * 0.5 + fine * 0.5));
        vec3 mossCol = mix(vec3(0.028, 0.088, 0.016), vec3(0.155, 0.25, 0.036), sat(grit * 0.6 + fine * 0.4)) * mBoost;

        float mossMask = sat(smoothstep(1.16, 1.52, ax) + (1.0 - onStone) * smoothstep(0.38, 0.76, grit) * 0.72 * sat(moss));
        albedo = mix(dirtCol, stoneCol, onStone);
        albedo = mix(albedo, mossCol, mossMask);

        // Drifted organic fallen lavender-lilac wisteria petal clusters along path curb margins and moss hollows
        if (pBoost > 0.02) {
            float driftPatch = fbm3Z(vec2(p.x * 2.8 + 1.7, pzLin * 2.0), 48.0);
            float curbBand = exp(-sq((ax - 0.96) * 2.8)) * 0.85 + exp(-sq((ax - 1.68) * 1.9)) * 0.45;
            float cluster = sat(curbBand * (0.45 + 0.75 * driftPatch) * pBoost);
            float petFineA = noise2Z(vec2(p.x * 26.0 + driftPatch * 2.2, pzLin * 24.0), 576.0);
            float petFineB = noise2Z(vec2(p.x * 52.0 - driftPatch * 1.8, pzLin * 48.0), 1152.0);
            float petMask = smoothstep(0.74 - 0.42 * cluster, 0.86 - 0.34 * cluster, petFineA * 0.55 + petFineB * 0.45);
            vec3 petCol = mix(vec3(0.42, 0.28, 0.58), vec3(0.80, 0.68, 0.86), petFineB);
            albedo = mix(albedo, petCol, sat(petMask * (0.35 + 0.65 * cluster) * 0.92));
        }
        n = normalize(nIn + vec3((fine - 0.5) * 0.24 + (slabHash - 0.5) * 0.10 * onStone, 0.0, (grit - 0.5) * 0.22));
    } else if (matId < 2.5) {
        // Mossy hand-hewn garden curb stones with vertical joints
        float jZ = fract(pzLin * (48.0 / PERIOD_Z));
        float joint = 1.0 - smoothstep(0.02, 0.08, min(jZ, 1.0 - jZ));
        float sTex = fbm3Z(vec2(p.y * 6.0 + p.x * 4.0, pzLin * 4.0), 96.0);
        vec3 stone = mix(vec3(0.14, 0.135, 0.12), vec3(0.28, 0.26, 0.22), sTex);
        float topMoss = smoothstep(0.45, 0.85, nIn.y) * smoothstep(0.38, 0.72, sTex) * sat(moss);
        albedo = mix(stone, vec3(0.08, 0.17, 0.028) * mBoost, topMoss * 0.78);
        albedo *= (1.0 - joint * 0.45);
        n = normalize(nIn + vec3((sTex - 0.5) * 0.24, 0.0, (sTex - 0.5) * 0.20));
    } else if (matId < 3.5) {
        // Weathered dark Japanese cedar pergola posts and crossbeams with bark grain and green moss patches
        float bark = fbm3Z(vec2(p.y * 5.0 + p.x * 3.0, pzLin * 2.5), 60.0);
        float grain = noise2Z(vec2(p.y * 24.0 + p.x * 16.0, pzLin * 10.0), 240.0);
        vec3 cedarDark = vec3(0.052, 0.042, 0.028);
        vec3 cedarMid = vec3(0.165, 0.132, 0.084);
        albedo = mix(cedarDark, cedarMid, sat(bark * 0.55 + grain * 0.45));
        float postMoss = smoothstep(0.42, 0.76, bark) * (1.0 - smoothstep(0.1, 2.2, p.y)) * sat(moss);
        albedo = mix(albedo, vec3(0.075, 0.145, 0.028) * mBoost, postMoss * 0.65);
        n = normalize(nIn + vec3((grain - 0.5) * 0.26, (bark - 0.5) * 0.18, (grain - 0.5) * 0.24));
    } else {
        // Gnarled climbing woody wisteria vines twisting around posts and fence rails
        float vBark = fbm3Z(vec2(p.y * 8.0 + p.x * 6.0, pzLin * 4.5), 108.0);
        vec3 vineDark = vec3(0.042, 0.038, 0.026);
        vec3 vinePale = vec3(0.135, 0.118, 0.088);
        albedo = mix(vineDark, vinePale, vBark);
        float vineMoss = smoothstep(0.45, 0.78, vBark) * sat(moss);
        albedo = mix(albedo, vec3(0.055, 0.135, 0.026) * mBoost, vineMoss * 0.58);
        n = normalize(nIn + vec3((vBark - 0.5) * 0.30, (vBark - 0.5) * 0.22, (vBark - 0.5) * 0.28));
    }

    float ndl = sat(dot(n, sunDir));
    vec3 amb = mix(vec3(0.08, 0.09, 0.10), vec3(0.22, 0.21, 0.24), sat(n.y * 0.5 + 0.5)) * ao;
    vec3 sunLit = vec3(1.42, 1.24, 0.82) * ndl * (0.28 + 0.72 * sunPatch) * sb * (0.45 + 0.55 * ao);
    return albedo * (amb + sunLit);
}

// Shared warm garden distance fog for both solid architecture and 2.5D hanging wisteria curtains
vec3 applyGardenFog(vec3 col, float depth, vec3 ray, vec3 sunDir, vec3 skyCol) {
    float sb = 0.55 + 0.65 * sat(sunbeams);
    float fog = 1.0 - exp(-max(0.0, depth - 5.0) * 0.064);
    float farFade = smoothstep(16.0, 34.0, depth);
    vec3 fogCol = mix(vec3(0.16, 0.22, 0.12), vec3(0.64, 0.60, 0.40) * sb, sat(pow(max(1e-4, sat(dot(ray, sunDir))), 1.5) * 0.65 + 0.22));
    vec3 target = mix(fogCol, skyCol, smoothstep(18.0, 35.0, depth));
    return mix(col, target, sat(max(fog * 0.74, farFade)));
}

// Front-to-back depth-tested curtains of cascading pendulous lavender wisteria racemes and vine foliage
vec3 compositeWisteria(vec3 eye, vec3 ray, vec3 bgCol, vec3 skyCol, float depth, float zScroll, float t, vec3 sunDir) {
    float blAmt = 0.35 + 0.90 * sat(blossom);
    float brAmt = 0.025 + 0.115 * sat(breeze);
    float sb = 0.55 + 0.65 * sat(sunbeams);
    if (ray.z <= 0.08) { return bgCol; }

    vec3 accCol = vec3(0.0);
    float trans = 1.0;
    float cStep = 2.0;
    float k0 = floor((eye.z + zScroll) / cStep);

    for (int k = 0; k < 11; k++) {
        if (trans < 0.04) { break; }
        float idx = k0 + float(k);
        float cMod = wrapMod(idx, 12.0);
        float zJit = (hash21(vec2(cMod * 7.3, 11.7)) - 0.5) * 0.72;
        float cz = (idx + 0.5) * cStep + zJit - zScroll;
        float ct = (cz - eye.z) / ray.z;
        if (ct <= 2.15 || ct >= depth - 0.04 || ct > 22.0) { continue; }
        vec3 cp = eye + ray * ct;
        if (cp.y < 0.05 || cp.y > 4.45) { continue; }
        float cx = pathCenterX(cz + zScroll);
        float dx = cp.x - cx;
        float ax = abs(dx);
        if (ax > 2.85) { continue; }

        bool onSideRail = ax >= 2.28;
        float topY = onSideRail ? 1.86 : 3.06;
        float hangFrom = topY - cp.y;
        if (hangFrom < -1.15) { continue; }

        // Keep overhead drapes cleanly inside cedar posts (ax < 1.96) and side drapes strictly outside rails (ax > 2.30)
        float roofEdgeFade = 1.0 - smoothstep(1.66, 1.96, ax);
        float sideEdgeFade = 1.0 - smoothstep(2.55, 2.85, ax);
        float sideBandMask = smoothstep(2.30, 2.46, ax) * sideEdgeFade;
        float horizFade = onSideRail ? sideBandMask : roofEdgeFade;

        float alpha = 0.0;
        vec3 wCol = vec3(0.0);

        // Smooth organic overhead vine foliage mantle hiding raceme roots under trellis beams
        float rootClumpH = 0.24 + 0.20 * noise2(vec2(dx * 2.8 + cMod * 2.1, cMod * 5.7)) + 0.10 * sin(dx * 4.2 + cMod * 1.9);
        bool inRoofCanopy = (!onSideRail && hangFrom < (0.44 + rootClumpH) && hangFrom > -1.15);
        bool inSideLeaf = (onSideRail && cp.y > 0.45 && cp.y < 2.20);
        if (inRoofCanopy || inSideLeaf) {
            float lfA = noise2(vec2(dx * 6.5 + cMod * 3.1, cp.y * 7.5));
            float lfB = noise2(vec2(dx * 15.0 - cMod * 2.3 + lfA * 1.4, cp.y * 16.0));
            float vertBand = onSideRail
                ? ((exp(-sq((cp.y - 1.80) * 2.8)) + exp(-sq((cp.y - 0.88) * 3.0)) * 0.85) * sideBandMask)
                : ((1.0 - smoothstep(rootClumpH * 0.35, 0.44 + rootClumpH, hangFrom)) * smoothstep(-1.15, -0.05, hangFrom) * roofEdgeFade);
            float lfMask = smoothstep(0.24, 0.64, lfA * 0.56 + lfB * 0.44) * sat(vertBand);
            if (lfMask > 0.04) {
                float leafLit = sat(lfB * 0.52 + 0.34 * smoothstep(-1.5, 2.0, dx));
                wCol = mix(vec3(0.024, 0.068, 0.016), vec3(0.20, 0.32, 0.058) * sb, leafLit);
                alpha = sat(lfMask * 0.90);
            }
        }

        // Evaluate nearest neighbor raceme columns (dc=-1..1) so swaying/forked panicles NEVER clip at cell boundaries
        float racW = 0.28;
        float baseCellX = floor((dx + 0.16 * sin(cMod * 2.7)) / racW);
        float sideDrop = smoothstep(0.24, 1.90, ax);
        float racTop = onSideRail ? 0.0 : (rootClumpH * 0.34);

        if (hangFrom >= racTop) {
            float bestRacA = 0.0;
            vec3 bestRacCol = vec3(0.0);
            float floretA = noise2(vec2(dx * 24.0 + cMod * 5.3, cp.y * 28.0));
            float floretB = noise2(vec2(dx * 54.0 - cMod * 3.7, cp.y * 58.0));
            for (int dc = -1; dc <= 1; dc++) {
                float cellX = baseCellX + float(dc);
                float h1 = hash21(vec2(cellX * 9.7 + 1.3, cMod * 13.1 + 5.9));
                float bunchWave = 0.5 + 0.5 * sin(cellX * 1.15 + cMod * 2.3) * cos(cellX * 0.48 - cMod * 1.4);
                float gapCut = mix(0.46, 0.08, sat(bunchWave * 0.78 + 0.25 * sat(blossom)));
                if (h1 <= gapCut) { continue; }
                float h2 = hash21(vec2(cellX * 5.3 + 17.1, cMod * 7.9 + 2.3));
                float h3 = hash21(vec2(cellX * 15.7 + 4.1, cMod * 19.3 + 8.1));
                float lenRand = pow(max(1e-4, h1), 1.35);
                float maxLen = (0.42 + 1.48 * lenRand + 0.68 * sideDrop + 0.38 * bunchWave) * blAmt;
                if (onSideRail) { maxLen = (0.68 + 1.18 * lenRand) * blAmt; }
                if (hangFrom > maxLen) { continue; }

                float centerX = (cellX + 0.5 + (h2 - 0.5) * 0.68) * racW - 0.16 * sin(cMod * 2.7);
                float u = sat(hangFrom / max(0.25, maxLen));
                float lean = (h3 - 0.5) * 0.18 * sq(u);
                float sway = lean + sin(t + cMod * 1.35 + h2 * TAU) * brAmt * sq(u) + cos(2.0 * t + h1 * TAU) * brAmt * 0.35 * u;
                float lx = dx - (centerX + sway);
                if (abs(lx) > 0.24) { continue; }

                float budWaveX = 0.014 * sin(hangFrom * 12.0 + h3 * TAU);
                float scalloped = 0.90 + 0.16 * sin(hangFrom * 32.0 + h2 * TAU) + 0.08 * cos(hangFrom * 56.0 + h3 * 6.0);
                float floretBead = smoothstep(0.26, 0.76, noise2(vec2(lx * 38.0 + h2 * 7.0, hangFrom * 44.0 + cMod * 3.1)));
                float floretTex = sat(floretA * 0.40 + floretB * 0.34 + floretBead * 0.26);
                float taper = pow(max(1e-4, 1.0 - u), 0.78);
                float halfW = (0.118 + 0.042 * h3) * (0.18 + 0.82 * taper) * scalloped;
                float dMain = abs(lx - budWaveX) / max(0.024, halfW);
                float subLen = maxLen * (0.62 + 0.22 * h2);
                float subU = sat(hangFrom / max(0.22, subLen));
                float subShift = ((h3 > 0.5) ? 0.068 : -0.068) * (1.0 - 0.38 * subU);
                float subHalfW = halfW * 0.74 * (0.25 + 0.75 * (1.0 - subU));
                float dSub = (hangFrom <= subLen) ? (abs(lx - subShift) / max(0.020, subHalfW)) : 3.0;
                float envD = min(dMain, dSub);
                // Solid plush floral cluster core with scalloped individual floret petal edges (no hollow holes)
                float edgeBumps = (0.48 - floretBead) * 0.28 + (0.50 - floretTex) * 0.22;
                float racAlpha = (1.0 - smoothstep(0.68, 1.06, envD + edgeBumps))
                               * smoothstep(racTop, racTop + 0.07, hangFrom)
                               * (1.0 - smoothstep(maxLen - 0.14 - 0.06 * floretBead, maxLen, hangFrom))
                               * horizFade;

                if (racAlpha > bestRacA) {
                    float sideSun = smoothstep(-0.65, 0.75, (lx / max(0.045, halfW)) * 0.72 + 0.28 * (dx / 2.2));
                    float backLit = smoothstep(0.16, 0.94, u) * (0.35 + 0.65 * floretTex) * sb;
                    vec3 indigoShade = vec3(0.11, 0.068, 0.24);
                    vec3 violetMid = vec3(0.40, 0.24, 0.60);
                    vec3 lilacTip = vec3(0.84, 0.66, 0.88);
                    vec3 fCol = mix(indigoShade, violetMid, sat(floretTex * 0.50 + sideSun * 0.50));
                    fCol = mix(fCol, lilacTip, sat(backLit * 0.54 + smoothstep(0.54, 0.88, floretTex) * 0.46));
                    fCol += vec3(0.46, 0.35, 0.22) * sb * smoothstep(0.32, 0.92, sideSun) * (0.42 + 0.58 * u) * 0.48;
                    bestRacA = racAlpha;
                    bestRacCol = fCol;
                }
            }
            if (bestRacA >= alpha && bestRacA > 0.03) {
                wCol = bestRacCol;
                alpha = bestRacA;
            }
        }

        if (alpha > 0.02) {
            float rangeFade = smoothstep(2.15, 3.4, ct) * (1.0 - smoothstep(16.5, 22.0, ct));
            float aEff = sat(alpha * rangeFade);
            vec3 fogged = applyGardenFog(wCol, ct, ray, sunDir, skyCol);
            accCol += fogged * aEff * trans;
            trans *= (1.0 - aEff);
        }
    }
    return accCol + bgCol * trans;
}

// Diagonal golden morning sunbeams and gently drifting airborne lilac wisteria petals
vec3 applyGardenAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t) {
    float sb = sat(sunbeams);
    float pAmt = sat(petals);
    float br = sat(breeze);
    vec3 outCol = col;

    // Diagonal golden morning sunshafts slanting down-left from upper-right through the pergola beams
    if (sb > 0.02 && ray.z > 0.12) {
        vec3 beamAcc = vec3(0.0);
        float bStep = 4.0;
        float k0 = floor((eye.z + zScroll) / bStep);
        for (int k = 0; k < 5; k++) {
            float idx = k0 + float(k);
            float bMod = wrapMod(idx, 6.0);
            float sz = (idx + 0.55) * bStep - zScroll;
            float st = (sz - eye.z) / ray.z;
            if (st <= 1.8 || st >= depth || st > 21.0) { continue; }
            vec3 sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 3.25) { continue; }
            float cx = pathCenterX(sz + zScroll);
            float beamX = cx + 1.35 - (3.15 - sp.y) * 0.72 + 0.30 * sin(bMod * 2.1);
            float env = exp(-sq((sp.x - beamX) * 1.15)) * smoothstep(0.0, 0.75, sp.y) * (1.0 - smoothstep(2.45, 3.25, sp.y));
            float stripe = 0.45 + 0.55 * sin((sp.x - beamX) * 5.8 + 0.22 * sin(t + bMod * 1.7));
            float rangeFade = smoothstep(2.0, 4.8, st) * (1.0 - smoothstep(14.0, 20.5, st));
            beamAcc += vec3(1.05, 0.88, 0.48) * env * stripe * rangeFade * 0.16;
        }
        outCol += beamAcc * sb;
    }

    // Gently drifting airborne pale lilac petals floating lazily across the sunlit tunnel
    if (pAmt > 0.02 && ray.z > 0.15) {
        float pStep = 3.0;
        float k0 = floor((eye.z + zScroll) / pStep);
        for (int k = 0; k < 5; k++) {
            float idx = k0 + float(k);
            float pMod = wrapMod(idx, 8.0);
            float pz = (idx + 0.45) * pStep - zScroll;
            float pt = (pz - eye.z) / ray.z;
            if (pt <= 1.2 || pt >= depth || pt > 15.0) { continue; }
            vec3 pp = eye + ray * pt;
            if (pp.y < 0.15 || pp.y > 3.05) { continue; }
            float cx = pathCenterX(pz + zScroll);
            vec2 loc = vec2(pp.x - cx + (0.28 + 0.35 * br) * sin(t + pMod * 1.5), pp.y + 0.25 * cos(t + pMod)) * 2.2;
            vec2 cell = floor(loc);
            vec2 cf = fract(loc) - 0.5;
            float ph = hash21(cell + vec2(pMod * 11.0, 23.0));
            if (ph > 0.90 - 0.10 * pAmt) {
                vec2 jc = (vec2(hash21(cell + 4.3), hash21(cell + 8.9)) - 0.5) * 0.55;
                vec2 q = cf - jc;
                float a = t + ph * TAU;
                float ca = cos(a);
                float sa = sin(a);
                vec2 qr = vec2(q.x * ca - q.y * sa, q.x * sa + q.y * ca);
                float pet = exp(-sq(qr.x * 16.0) - sq(qr.y * 32.0));
                if (pet > 0.08) {
                    float rangeFade = smoothstep(1.3, 2.8, pt) * (1.0 - smoothstep(10.5, 14.5, pt));
                    vec3 petCol = mix(vec3(0.68, 0.52, 0.82), vec3(0.96, 0.84, 0.94), sat(sb * 0.6 + 0.3));
                    outCol = mix(outCol, petCol, sat(pet * rangeFade * 0.92 * pAmt));
                }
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

    float swayX = (sat(drift) - 0.5) * 0.72 + 0.055 * sin(t);
    float eyeY = 1.48 + 0.032 * cos(2.0 * t);
    vec3 eye = vec3(pathCenterX(zScroll) + swayX, eyeY, 0.0);
    vec3 lookAt = vec3(pathCenterX(zScroll + 10.0) + swayX * 0.20, 1.54, 11.5);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.82 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(0.68, 0.54, 0.49));

    float maxDist = 38.0;
    vec3 skyCol = evalGardenSky(ray, sunDir);
    vec3 col = skyCol;
    float bestT = maxDist;
    bool hit = false;
    vec3 hp = eye;
    float matId = 1.0;

    float tm = 0.24;
    for (int i = 0; i < 84; i++) {
        if (tm >= maxDist) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 4.2 && ray.y > 0.0) { break; }
        vec2 resP = mapPergola(p, zScroll);
        if (resP.x < 0.008 + 0.0014 * tm) {
            bestT = tm;
            hp = p;
            matId = resP.y;
            hit = true;
            break;
        }
        tm += max(0.018, resP.x * 0.62);
    }

    // Analytic ground-plane fallback eliminates distant horizontal sky slivers on grazing grass banks
    if (!hit && ray.y < -0.002) {
        float gPlaneT = (0.52 - eye.y) / ray.y;
        if (gPlaneT > 0.5 && gPlaneT < maxDist) {
            float gt = gPlaneT;
            for (int r = 0; r < 3; r++) {
                vec3 gp = eye + ray * gt;
                float gh = gardenGroundY(gp.xz, zScroll);
                gt += (gh - gp.y) / min(-0.02, ray.y);
            }
            if (gt > 0.5 && gt < maxDist) {
                bestT = gt;
                hp = eye + ray * gt;
                matId = 1.0;
                hit = true;
            }
        }
    }

    if (hit) {
        float e = 0.015;
        float d0 = mapPergola(hp, zScroll).x;
        vec3 n = normalize(vec3(
            mapPergola(hp + vec3(e, 0.0, 0.0), zScroll).x - d0,
            mapPergola(hp + vec3(0.0, e, 0.0), zScroll).x - d0,
            mapPergola(hp + vec3(0.0, 0.0, e), zScroll).x - d0
        ) + vec3(1e-6));
        col = shadePergola(hp, n, matId, ray, zScroll, sunDir);
        col = applyGardenFog(col, bestT, ray, sunDir, skyCol);
    }

    col = compositeWisteria(eye, ray, col, skyCol, bestT, zScroll, t, sunDir);
    col = applyGardenAtmosphere(eye, ray, col, bestT, zScroll, t);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float rapids;
uniform float maple;
uniform float mist;
uniform float sunbeams;
uniform float leaves;
uniform float warmth;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 36.0;
const float BAY_Z = 36.0;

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

float gorgeCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.35);
}

float riverBedY(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cx = gorgeCenterX(pzLin);
    float ax = abs(xz.x - cx);
    float channel = -0.36 + 0.10 * sin(pzLin * (6.0 * TAU / PERIOD_Z));
    float bank = smoothstep(1.55, 3.25, ax) * 0.72;
    float cobble = (noise2Z(vec2(xz.x * 2.6, pzLin * 2.5), 90.0) - 0.5) * 0.14;
    return channel + bank + cobble;
}

// Sunlit golden autumn morning sky framed by overhanging crimson, tangerine, and gold Japanese maple canopies
vec3 evalAutumnSky(vec3 rd, vec3 sunDir) {
    float sb = 0.55 + 0.65 * sat(sunbeams);
    float mAmt = sat(maple);
    float up = sat(rd.y);
    float az = atan(rd.x, max(rd.z, 0.001));
    float sunDot = sat(dot(rd, sunDir));

    vec3 skyGold = vec3(0.92, 0.80, 0.56) * sb;
    vec3 skyPale = vec3(0.56, 0.66, 0.70);
    vec3 sky = mix(skyGold, skyPale, smoothstep(0.08, 0.55, up));
    sky += vec3(0.84, 0.68, 0.38) * pow(max(1e-4, sunDot), 9.0) * 0.44 * sb;

    // Distant sunlit amber-crimson forested mountain gorge opening
    float farHills = 0.24 + 0.16 * smoothstep(0.06, 0.48, abs(az)) + 0.04 * fbm4(vec2(az * 12.0, 2.5));
    if (rd.y < farHills) {
        float aaH = 1.0 - smoothstep(farHills - 0.004, farHills, rd.y);
        float fTex = fbm4(vec2(az * 24.0, rd.y * 28.0));
        vec3 amberTree = vec3(0.38, 0.24, 0.06) * sb;
        vec3 crimsonTree = vec3(0.46, 0.10, 0.045) * (0.45 + 0.75 * mAmt);
        vec3 deepPine = vec3(0.055, 0.075, 0.032);
        vec3 hillCol = mix(deepPine, amberTree, smoothstep(0.24, 0.65, fTex));
        hillCol = mix(hillCol, crimsonTree, smoothstep(0.55, 0.85, fTex) * 0.72);
        float mistBand = exp(-sq(max(0.0, rd.y) * 14.0)) * (0.45 + 0.55 * sat(mist));
        hillCol = mix(hillCol, vec3(0.76, 0.66, 0.50) * sb, sat(mistBand * 0.70));
        sky = mix(sky, hillCol, aaH);
    }

    // Overarching crimson crimson, vermilion, and golden-amber maple boughs framing upper gorge walls
    float archOpen = 0.28 - 0.16 * exp(-sq(az * 3.6));
    if (rd.y > archOpen) {
        vec2 cUV = rd.xz / (rd.y + 0.15);
        float l1 = fbm4(cUV * 3.6 + vec2(1.7, -1.1));
        float l2 = fbm4(cUV * 9.5 + vec2(l1 * 1.5, -l1 * 1.3));
        float leafDens = smoothstep(0.20, 0.64, l1 * 0.54 + l2 * 0.46);
        float archCov = sat(smoothstep(archOpen, archOpen + 0.20, rd.y) * (0.50 + 0.50 * smoothstep(0.08, 0.46, abs(az))));
        vec3 darkBranch = vec3(0.045, 0.032, 0.022);
        vec3 deepCrimson = vec3(0.36, 0.036, 0.022);
        vec3 brightVermil = vec3(0.78, 0.14, 0.038) * (0.45 + 0.75 * mAmt);
        vec3 goldMaple = vec3(0.86, 0.46, 0.075) * sb;
        vec3 canCol = mix(deepCrimson, brightVermil, smoothstep(0.25, 0.62, l2));
        canCol = mix(canCol, goldMaple, smoothstep(0.58, 0.88, l1 * 0.55 + l2 * 0.45) * (0.55 + 0.45 * pow(max(1e-4, sunDot), 1.6)));
        canCol = mix(darkBranch, canCol, smoothstep(0.16, 0.42, l2));
        float chink = smoothstep(0.76, 0.94, 1.0 - (l1 * 0.56 + l2 * 0.44));
        sky = mix(sky, canCol, sat(archCov * (0.74 + 0.26 * leafDens) * (1.0 - chink * 0.56)));
    }
    return sky;
}

// Gorge fractured basalt walls, mossy rapids boulders, drooping Japanese maples & single signature arched footbridge
// matId: 1 = fractured basalt rock & mossy boulders, 2 = vermilion lacquer footbridge, 3 = stone abutments & bronze finials, 4 = maple foliage, 5 = gnarled maple bark
vec2 mapAutumnGorge(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float cx = gorgeCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);
    // Single signature Kyoto footbridge per 36m vista (iconic 10.5m centerpiece at t000, open misty gorge at t050)
    float bz = wrapMod(pzLin - 28.5, BAY_Z) - 0.5 * BAY_Z;

    float bY = (p.y < 1.1) ? riverBedY(p.xz, zScroll) : 0.45;
    vec2 best = vec2(p.y - bY, 1.0);

    // Sharp faceted angular fractured basalt river boulders creating whitewater rapids chutes
    if (ax < 3.2 && p.y < 1.40) {
        float bStep = 6.0;
        float kIdx = floor(pzLin / bStep);
        float kMod = wrapMod(kIdx, 6.0);
        float kz = wrapMod(pzLin, bStep) - 0.5 * bStep;
        for (int k = 0; k < 2; k++) {
            float fk = float(k);
            float h1 = hash21(vec2(kMod * 11.7 + fk * 7.3, 5.1));
            float h2 = hash21(vec2(kMod * 17.1 + fk * 3.9, 19.7));
            float bx = (h1 - 0.5) * 3.4;
            float bzPos = (h2 - 0.5) * 3.8;
            float rad = 0.54 + 0.32 * hash21(vec2(kMod * 5.9 + fk * 13.1, 11.3));
            vec3 q = vec3(dx - bx, (p.y + 0.16) * 1.38, kz - bzPos);
            float ang = (h1 + h2) * 3.1;
            float ca = cos(ang); float sa = sin(ang);
            vec3 qr = vec3(q.x * ca - q.z * sa, q.y, q.x * sa + q.z * ca);
            float cutA = abs(qr.x * 0.78 + qr.y * 0.56) - rad * 0.72;
            float cutB = abs(qr.z * 0.78 - qr.x * 0.42 + qr.y * 0.44) - rad * 0.74;
            float cutC = qr.y - rad * 0.66 - 0.12 * sin(qr.x * 4.5 + qr.z * 3.8);
            float bump = (1.0 - abs(noise2Z(vec2(p.x * 4.2, pzLin * 4.0), 144.0) * 2.0 - 1.0) - 0.5) * 0.16;
            float dB = (max(length(qr) - rad, max(cutA, max(cutB, cutC))) + bump) * 0.76;
            if (dB < best.x) { best = vec2(dB, 1.0); }
        }
    }

    // Broken angular cleaved basalt gorge walls with blocky stepped cliff faces & sharp overhang ledges
    float wallW = 3.05 + 0.56 * smoothstep(0.0, 3.8, p.y) + 0.36 * sin(pzLin * (3.0 * TAU / PERIOD_Z) + (dx > 0.0 ? 0.6 : -0.9));
    float wallGap = wallW - ax;
    float dCliff = (wallGap - 0.72) * 0.66;
    if (wallGap < 1.45) {
        // Sharp blocky basalt cleavage steps (vertical columnar ribs + horizontal stepped shelf breaks)
        float colCell = fract(pzLin * 0.5 + 0.35 * sin(p.y * 0.9 + (dx > 0.0 ? 1.2 : -0.8)));
        float colBlock = (smoothstep(0.06, 0.24, colCell) - smoothstep(0.76, 0.94, colCell) - 0.5) * 0.34;
        float ySt = (p.y + 0.25) * 1.15 + 0.22 * sin(pzLin * (TAU / 9.0));
        float rockStep = (floor(ySt) + smoothstep(0.06, 0.26, fract(ySt)) - 0.5) * 0.28;
        float ridgeCrag = (1.0 - abs(noise2Z(vec2(p.y * 1.35 + p.x * 0.85, pzLin * 1.0), 36.0) * 2.0 - 1.0) - 0.5) * 0.62;
        float ridgeCrag2 = (1.0 - abs(noise2Z(vec2(p.y * 3.8 - p.x * 2.6, pzLin * 3.0), 108.0) * 2.0 - 1.0) - 0.5) * 0.28;
        float crag = (noise2Z(vec2(p.y * 0.85 + p.x * 0.55, pzLin * 0.75), 27.0) - 0.5) * 0.48 + ridgeCrag + ridgeCrag2;
        dCliff = (wallGap + colBlock + crag + rockStep * 0.32) * 0.64;
    }
    if (dCliff < best.x) { best = vec2(dCliff, 1.0); }

    // Gnarled dark-bark Japanese maple trunks & gracefully drooping layered Acer palmatum weeping bough sprays
    float dMapleBound = max(0.75 - ax, max(0.75 - p.y, p.y - 5.25));
    if (dMapleBound < 0.36) {
        float tStep = 6.0;
        float tIdx = floor(pzLin / tStep);
        float tMod = wrapMod(tIdx, 6.0);
        float tz = wrapMod(pzLin, tStep) - 0.5 * tStep;
        float side = (dx >= 0.0) ? 1.0 : -1.0;
        float th1 = hash21(vec2(tMod * 9.7 + side * 4.1, 7.3));
        float th2 = hash21(vec2(tMod * 13.3 - side * 6.7, 17.9));
        float treeZ = (th1 - 0.5) * 1.05;
        float baseX = 3.55 + 0.30 * th2;
        float crownY = 3.45 + 0.70 * th1;
        float crownX = 1.65 + 0.52 * th2;

        vec3 pTree = vec3(ax, p.y, tz);
        vec3 trA = vec3(baseX + 1.65, 0.80, treeZ);
        vec3 trMid = vec3(baseX - 0.18, 2.55 + 0.30 * th2, clamp(treeZ + (th2 - 0.5) * 0.30, -1.55, 1.55));
        float zTip1 = clamp(treeZ + (th1 - 0.5) * 0.55, -1.50, 1.50);
        float zTip2 = clamp(treeZ - (th2 - 0.5) * 0.85, -1.50, 1.50);
        float zTip3 = clamp(treeZ + (th2 - 0.5) * 0.85, -1.50, 1.50);
        vec3 trTip = vec3(crownX - 0.12, crownY + 0.14, zTip1);
        vec3 br2Tip = vec3(crownX + 0.58, crownY + 0.68, zTip2);
        vec3 br3Tip = vec3(crownX + 0.22, crownY - 0.26, zTip3);
        // Solid graceful forked lower dark-bark branch silhouettes threading under the weeping maple sprays
        vec3 br4Mid = vec3(crownX + 0.72, crownY - 0.24, clamp(treeZ + (th1 - 0.5) * 0.42, -1.50, 1.50));
        vec3 br4Tip = vec3(crownX - 0.10, crownY - 0.42, clamp(zTip1 + 0.24, -1.55, 1.55));
        vec3 br5Tip = vec3(crownX + 0.20, crownY - 0.62, clamp(zTip3 - 0.20, -1.55, 1.55));
        float dTrunk = min(sdSegment(pTree, trA, trMid, 0.15, 0.088),
                           min(sdSegment(pTree, trMid, trTip, 0.082, 0.032),
                               min(sdSegment(pTree, trMid, br2Tip, 0.072, 0.030),
                                   min(sdSegment(pTree, trMid, br3Tip, 0.064, 0.028),
                                       min(sdSegment(pTree, trMid, br4Mid, 0.060, 0.040),
                                           min(sdSegment(pTree, br4Mid, br4Tip, 0.040, 0.026),
                                               sdSegment(pTree, br4Mid, br5Tip, 0.038, 0.025)))))));
        if (dTrunk < best.x) { best = vec2(dTrunk, 5.0); }

        // Drooping thin arched horizontal-fanning maple sprays curving softly down over the gorge
        if (p.y > 2.10) {
            float droop1 = 0.22 * sq(max(0.0, (crownX + 0.65) - ax));
            vec3 pDroop = vec3(ax, p.y + droop1, tz);
            vec3 c1 = vec3(crownX - 0.06, crownY + 0.20, zTip1);
            vec3 c2 = vec3(crownX + 0.58, crownY + 0.72, zTip2);
            vec3 c3 = vec3(crownX + 0.26, crownY - 0.12, zTip3);
            float dFan1 = (length((pDroop - c1) / vec3(1.12, 0.26, 1.18)) - 1.0) * 0.36;
            float dFan2 = (length((pDroop - c2) / vec3(1.18, 0.30, 1.22)) - 1.0) * 0.38;
            float dFan3 = (length((pDroop - c3) / vec3(0.96, 0.24, 1.02)) - 1.0) * 0.34;
            float dRaw = min(min(dFan1, dFan2), dFan3);
            float dCrown = dRaw * 0.58;
            if (dRaw < 0.22) {
                // Inward-only laciniate foliage carving so noise scallops edges without spawning detached floating blobs
                float leafCoarse = noise2Z(vec2((ax - p.y * 0.75) * 2.8, pzLin * 2.0), 72.0) * 0.16;
                float leafLace = (1.0 - abs(noise2Z(vec2((ax + p.y * 1.2) * 8.2, pzLin * 6.0), 216.0) * 2.0 - 1.0)) * 0.13;
                float leafCut = max(0.0, leafCoarse + leafLace - 0.06);
                dCrown = min(min(dFan1 + leafCut, dFan2 + leafCut * 0.92), dFan3 + leafCut * 0.88) * 0.58;
            }
            dCrown = max(dCrown, 0.58 - ax);
            if (dCrown < best.x) { best = vec2(dCrown, 4.0); }
        }
    } else if (dMapleBound < best.x) {
        best = vec2(dMapleBound, 4.0);
    }

    // Single signature Kyoto arched vermilion wooden bridge with giboshi post finials & coursed stone abutments
    float dBridgeBox = max(abs(bz) - 0.92, max(ax - 3.95, max(0.0 - p.y, p.y - 3.65)));
    if (dBridgeBox < 0.45) {
        float archY = 2.48 - 0.052 * dx * dx;
        float dDeck = sdBox(vec3(dx, p.y - archY, bz), vec3(3.65, 0.13, 0.64));
        float dGirder = sdBox(vec3(dx, p.y - (archY - 0.15), abs(bz) - 0.52), vec3(3.65, 0.09, 0.08));
        float dRailTop = sdBox(vec3(dx, p.y - (archY + 0.60), abs(bz) - 0.56), vec3(3.65, 0.058, 0.058));
        float dRailMid = sdBox(vec3(dx, p.y - (archY + 0.33), abs(bz) - 0.56), vec3(3.65, 0.042, 0.044));
        float postCell = abs(fract(dx * 1.65 + 0.5) - 0.5) / 1.65;
        float dBalust = sdBox(vec3(postCell, p.y - (archY + 0.31), abs(bz) - 0.56), vec3(0.045, 0.31, 0.045));
        dBalust = max(dBalust, ax - 3.55);
        float dNewel = sdBox(vec3(abs(dx) - 0.02, p.y - (archY + 0.44), abs(bz) - 0.56), vec3(0.082, 0.40, 0.082));
        float dBridge = min(min(dDeck, dGirder), min(min(dRailTop, dRailMid), min(dBalust, dNewel))) * 0.68;
        if (dBridge < best.x) { best = vec2(dBridge, 2.0); }

        // Tapered bronze giboshi finial crowning the central arched newel posts
        vec3 gq = vec3(abs(dx) - 0.02, p.y - (archY + 0.90), abs(bz) - 0.56);
        float dFinial = (length(vec3(gq.x, gq.y * 0.72, gq.z)) - 0.072) * 0.78;
        float dPier = sdBox(vec3(ax - 3.15, p.y - 1.05, bz), vec3(0.45, 1.25, 0.72));
        float dStone = min(dPier, dFinial);
        if (dStone < best.x) { best = vec2(dStone, 3.0); }
    } else if (dBridgeBox < best.x) {
        best = vec2(dBridgeBox, 2.0);
    }

    return best;
}

// Surface obstacle proximity for rapids foam: exposed boulders and rocky canyon banks only (never submerged riverbed)
float riverObstacleDist(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float cx = gorgeCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);

    float crag = (noise2Z(vec2(p.y * 0.85 + p.x * 0.55, pzLin * 0.75), 27.0) * 0.65
                + noise2Z(vec2(p.y * 2.1 + p.x * 1.4, pzLin * 2.0), 72.0) * 0.35 - 0.5) * 0.86;
    float wallW = 3.05 + 0.56 * smoothstep(0.0, 3.8, p.y) + 0.36 * sin(pzLin * (3.0 * TAU / PERIOD_Z) + (dx > 0.0 ? 0.6 : -0.9));
    float dObs = ((wallW - ax) + crag) * 0.76;

    if (ax < 3.2) {
        float bStep = 6.0;
        float kIdx = floor(pzLin / bStep);
        float kMod = wrapMod(kIdx, 6.0);
        float kz = wrapMod(pzLin, bStep) - 0.5 * bStep;
        for (int k = 0; k < 2; k++) {
            float fk = float(k);
            float h1 = hash21(vec2(kMod * 11.7 + fk * 7.3, 5.1));
            float h2 = hash21(vec2(kMod * 17.1 + fk * 3.9, 19.7));
            float bx = (h1 - 0.5) * 3.4;
            float bzPos = (h2 - 0.5) * 3.8;
            float rad = 0.54 + 0.32 * hash21(vec2(kMod * 5.9 + fk * 13.1, 11.3));
            vec3 q = vec3(dx - bx, (p.y + 0.16) * 1.38, kz - bzPos);
            float bump = (noise2Z(vec2(p.x * 3.0, pzLin * 3.0), 108.0) - 0.5) * 0.16;
            dObs = min(dObs, (length(q) - rad + bump) * 0.78);
        }
    }
    return dObs;
}

// Shade fractured broken basalt cliffs, velvet moss margins, backlit maple foliage, lacquer bridge & bronze finials
vec3 shadeAutumnSolid(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float mAmt = sat(maple);
    float lfAmt = sat(leaves);
    float sb = 0.55 + 0.65 * sat(sunbeams);

    float tex = fbm3Z(vec2((p.x + p.y) * 1.9, pzLin * 1.5), 54.0);
    float fine = noise2Z(vec2(p.x * 11.0 + p.y * 9.0, pzLin * 10.0), 360.0);
    float faultA = 1.0 - abs(noise2Z(vec2(p.y * 4.2 + p.x * 3.2, pzLin * 3.5), 126.0) * 2.0 - 1.0);
    float faultB = 1.0 - abs(noise2Z(vec2(p.y * 10.5 - p.x * 7.2, pzLin * 8.0), 288.0) * 2.0 - 1.0);
    float rockAO = smoothstep(0.06, 0.50, faultA) * mix(0.50, 1.0, smoothstep(0.08, 0.56, faultB));
    vec3 n = normalize(nIn + vec3((fine - 0.5) * 0.46 + (faultB - 0.5) * 0.56, (tex - 0.5) * 0.28 + (faultA - 0.5) * 0.40, (fine - 0.5) * 0.46));
    vec3 albedo = vec3(0.2);
    float roughness = 0.86;
    float sssLeaf = 0.0;
    float cavAO = 1.0;

    if (matId < 1.5) {
        // Broken fractured dark basalt at dry/wet waterline & moss margins (sharp crystalline facets + dark fissures)
        float wetBand = 1.0 - smoothstep(-0.10, 0.54, p.y);
        float cleave = smoothstep(0.18, 0.64, abs(fract(p.y * 2.4 + faultA * 0.85) - 0.5) * 2.0);
        float fissureDark = 1.0 - smoothstep(0.04, 0.22, min(faultA, faultB));
        vec3 basaltDark = vec3(0.015, 0.018, 0.022);
        vec3 basaltWarm = vec3(0.155, 0.152, 0.138);
        vec3 rock = mix(basaltDark, basaltWarm, sat(tex * 0.34 + cleave * 0.28 + faultA * 0.38));
        rock *= mix(0.32, 1.08, rockAO) * (1.0 - fissureDark * 0.55);
        rock = mix(rock, rock * 0.38, wetBand);
        // Velvety dark-emerald moss with crisp exposed dark basalt seams along steep rock breaks
        float mossEdge = smoothstep(0.42, 0.80, n.y + (tex - 0.48) * 0.34 - (1.0 - rockAO) * 0.52 - fissureDark * 0.45);
        float mossMask = mossEdge * smoothstep(0.10, 0.44, p.y) * (0.42 + 0.58 * fine);
        float mossRimBreak = exp(-sq((mossEdge - 0.26) * 5.8)) * smoothstep(0.08, 0.36, p.y);
        vec3 mossCol = mix(vec3(0.020, 0.072, 0.010), vec3(0.175, 0.275, 0.028), sat(fine * 0.58 + tex * 0.42));
        albedo = mix(rock, mossCol, sat(mossMask * 0.88)) * (1.0 - mossRimBreak * 0.46);
        roughness = mix(mix(0.76, 0.94, mossMask), 0.14, wetBand * (1.0 - mossMask * 0.72));
        cavAO = mix(0.48, 1.0, rockAO) * (1.0 - fissureDark * 0.32);

        // Crisp fallen crimson maple leaves resting naturally on upward-facing mossy boulder tops & ledges
        if (lfAmt > 0.02) {
            float leafPatch = fbm3Z(vec2(p.x * 2.8 + 1.4, pzLin * 2.5), 90.0);
            float leafDot = noise2Z(vec2(p.x * 28.0 + leafPatch * 2.0, pzLin * 28.0), 1008.0);
            float leafDot2 = noise2Z(vec2(p.x * 58.0 - leafPatch * 1.6, pzLin * 56.0), 2016.0);
            float onFlatTop = smoothstep(0.60, 0.86, nIn.y) * smoothstep(0.04, 0.24, p.y) * (1.0 - smoothstep(1.30, 2.2, p.y));
            float leafMask = smoothstep(0.83 - 0.18 * lfAmt, 0.91 - 0.14 * lfAmt, leafDot * 0.42 + leafDot2 * 0.58) * onFlatTop;
            vec3 leafCol = mix(vec3(0.56, 0.044, 0.020), vec3(0.90, 0.22, 0.034), leafDot2) * (0.55 + 0.65 * mAmt);
            albedo = mix(albedo, leafCol, sat(leafMask * 0.94));
        }
    } else if (matId < 2.5) {
        // Weathered vermilion lacquer Japanese arched wooden footbridge with cedar grain & satin sheen
        float grain = noise2Z(vec2(p.x * 20.0, p.y * 8.0 + pzLin * 4.0), 144.0);
        vec3 vermDark = vec3(0.22, 0.040, 0.028);
        vec3 vermMid = vec3(0.60, 0.125, 0.072);
        albedo = mix(vermDark, vermMid, sat(tex * 0.46 + grain * 0.54));
        albedo *= (0.76 + 0.28 * sat(nIn.y * 0.5 + 0.5));
        n = normalize(nIn + vec3((grain - 0.5) * 0.16, 0.0, (grain - 0.5) * 0.16));
        roughness = 0.44;
    } else if (matId < 3.5) {
        if (p.y > 2.8) {
            // Patinated dark bronze giboshi finial crowning the central arched newel posts
            albedo = mix(vec3(0.06, 0.07, 0.055), vec3(0.24, 0.19, 0.11), sat(fine * 0.6 + 0.2));
            roughness = 0.26;
        } else {
            // Dressed granite bridge abutment masonry blocks with horizontal mortar seams & mossy shoulder
            float courseY = fract(p.y * 4.5);
            float mortar = 1.0 - smoothstep(0.04, 0.14, min(courseY, 1.0 - courseY));
            vec3 stone = mix(vec3(0.075, 0.075, 0.070), vec3(0.22, 0.20, 0.18), sat(tex * 0.58 + fine * 0.42)) * (1.0 - mortar * 0.36);
            albedo = mix(stone, vec3(0.045, 0.12, 0.020), smoothstep(0.45, 0.82, tex) * 0.52);
            cavAO = 1.0 - mortar * 0.32;
        }
    } else if (matId < 4.5) {
        // Translucent sunlit fiery crimson, scarlet, and golden-amber Japanese maple foliage sprays
        float axM = abs(p.x - gorgeCenterX(pzLin));
        float leafA = fbm3Z(vec2((axM - p.y) * 2.6, pzLin * 2.5), 90.0);
        float leafB = noise2Z(vec2((axM - p.y * 1.3) * 9.5, pzLin * 9.0), 324.0);
        float leafC = noise2Z(vec2(p.y * 18.0 - axM * 14.0, pzLin * 17.0), 612.0);
        vec3 deepCrim = vec3(0.12, 0.010, 0.008);
        vec3 scarlet = vec3(0.78, 0.052, 0.020) * (0.60 + 0.65 * mAmt);
        vec3 goldLeaf = vec3(0.94, 0.44, 0.052) * sb;
        albedo = mix(deepCrim, scarlet, smoothstep(0.16, 0.62, leafA * 0.54 + leafB * 0.46));
        albedo = mix(albedo, goldLeaf, smoothstep(0.60, 0.88, leafB * 0.46 + leafC * 0.54) * 0.62);
        n = normalize(nIn + vec3((leafC - 0.5) * 0.60, (leafB - 0.5) * 0.48, (leafA - 0.5) * 0.56));
        sssLeaf = (0.35 + 0.65 * leafC) * pow(max(1e-4, sat(dot(ray, sunDir) * 0.5 + 0.5)), 1.8) * sb;
        roughness = 0.70;
    } else {
        // Dark furrowed gnarled Japanese maple bark & mossy upper branch crust
        float barkRidge = 1.0 - abs(noise2Z(vec2(p.y * 14.0 + p.x * 8.0, pzLin * 8.0), 288.0) * 2.0 - 1.0);
        albedo = mix(vec3(0.022, 0.016, 0.012), vec3(0.090, 0.068, 0.050), sat(tex * 0.45 + barkRidge * 0.55));
        albedo = mix(albedo, vec3(0.036, 0.084, 0.018), smoothstep(0.46, 0.84, nIn.y + barkRidge * 0.35) * 0.50);
        n = normalize(nIn + vec3((barkRidge - 0.5) * 0.38, 0.0, (fine - 0.5) * 0.32));
        roughness = 0.90;
    }

    float dap = fbm3Z(vec2((p.x - p.y * 0.4) * 1.5, pzLin * 1.25), 45.0);
    float sunPatch = smoothstep(0.34, 0.72, dap);
    float ndl = sat(dot(n, sunDir));
    vec3 hVec = normalize(sunDir - ray);
    float specPow = mix(54.0, 8.0, roughness);
    float spec = pow(max(1e-4, sat(dot(n, hVec))), specPow) * sq(1.0 - roughness) * 0.62 * sb;
    vec3 amb = mix(vec3(0.072, 0.068, 0.064), vec3(0.24, 0.20, 0.14), sat(n.y * 0.5 + 0.5)) * cavAO;
    vec3 sunLit = vec3(1.52, 1.20, 0.72) * ndl * (0.28 + 0.72 * sunPatch) * sb * mix(0.62, 1.0, cavAO);
    vec3 leafGlow = vec3(0.94, 0.20, 0.04) * sssLeaf * 0.48 * (0.58 + 0.62 * mAmt);
    return albedo * (amb + sunLit) + leafGlow + vec3(0.95, 0.84, 0.62) * spec;
}

// Foaming turquoise-amber mountain rapids with crisp upstream boulder spill micro-normals & maple reflections
vec3 shadeRapids(vec3 p, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float rapAmt = sat(rapids);
    float sb = 0.55 + 0.65 * sat(sunbeams);

    // Obstacle distance & asymmetric upstream-face surge (current flows toward camera: +z -> -z, so upstream face is p.z + delta)
    float rockDist = riverObstacleDist(vec3(p.x, 0.04, p.z), zScroll);
    float upDist1 = riverObstacleDist(vec3(p.x, 0.04, p.z + 0.65), zScroll);
    float upDist2 = riverObstacleDist(vec3(p.x, 0.04, p.z + 1.45), zScroll);
    float downDist = riverObstacleDist(vec3(p.x, 0.04, p.z - 0.55), zScroll);
    float rockChurn = 1.0 - smoothstep(0.0, 0.38, rockDist);
    float upstreamSurge = (1.0 - smoothstep(0.0, 0.32, downDist)) * smoothstep(0.02, 0.42, rockDist);
    float wakeTrail = sat((1.0 - smoothstep(0.0, 0.36, upDist1)) * 0.72 + (1.0 - smoothstep(0.0, 0.30, upDist2)) * 0.46);

    float rA = sin(pzLin * (9.0 * TAU / PERIOD_Z) - t * 3.0 + sin(p.x * 2.6) * 1.1) * 0.42;
    float rB = noise2Z(vec2(p.x * 4.8 + 0.25 * sin(t), pzLin * 5.0 - 0.4 * sin(t)), 180.0) - 0.5;
    float rC = noise2Z(vec2(p.x * 14.5 - 0.22 * cos(t), pzLin * 12.0), 432.0) - 0.5;
    // High-frequency crisp upstream-face pillow boil & spillover micro-normals
    float microBoil = (noise2Z(vec2(p.x * 26.0 + 0.35 * sin(t), pzLin * 20.0), 720.0) - 0.5) * (0.45 + 1.15 * sat(rockChurn + upstreamSurge));
    float amp = 0.065 + 0.11 * rapAmt;
    vec3 wn = normalize(vec3(
        (rA * 0.25 + rB * 0.62 + rC * 0.44 + microBoil * 0.55) * amp,
        1.0,
        (rA * 0.42 - rB * 0.55 + rC * 0.46 + microBoil * 0.65) * amp + upstreamSurge * 0.14
    ));

    vec3 deepRiver = vec3(0.009, 0.048, 0.044);
    vec3 shallowAmber = vec3(0.068, 0.070, 0.032);
    vec3 waterBody = mix(deepRiver, shallowAmber, sat(rockChurn * 0.55 + (rB + 0.5) * 0.22));

    vec3 reflDir = reflect(ray, wn);
    reflDir.y = max(0.015, reflDir.y);
    vec3 reflSky = evalAutumnSky(normalize(reflDir), sunDir);
    float bankShade = smoothstep(0.10, 0.65, reflDir.y);
    vec3 reflCol = mix(vec3(0.024, 0.040, 0.020), reflSky * 0.62, bankShade);
    float fres = mix(0.10, 0.80, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 3.2));
    vec3 col = mix(waterBody, reflCol, fres);

    vec3 hVec = normalize(sunDir - ray);
    float glint = pow(max(1e-4, sat(dot(wn, hVec))), 62.0) * 0.84 * sb;
    col += vec3(1.08, 0.88, 0.52) * glint;

    float laceA = fbm3Z(vec2(p.x * 4.4 + 0.22 * sin(t), pzLin * 2.5), 90.0);
    float laceB = noise2Z(vec2(p.x * 16.5 + laceA * 2.6, pzLin * 6.0), 216.0);
    float laceC = noise2Z(vec2(p.x * 31.0 - laceA * 3.0 + 0.30 * sin(t), pzLin * 11.0), 396.0);
    float fleckTex = smoothstep(0.36, 0.84, laceB * 0.52 + laceC * 0.48);
    float tightRibbon = pow(max(1e-4, smoothstep(0.46, 0.88, laceB * 0.58 + laceC * 0.42)), 1.45);
    float boulderFoam = sat(rockChurn + upstreamSurge * 0.90) * (0.22 + 0.88 * fleckTex) * (0.64 + 0.48 * rapAmt);
    float trailStreak = wakeTrail * tightRibbon * (0.58 + 0.56 * rapAmt);
    float fineCurrent = pow(max(1e-4, smoothstep(0.76 - 0.08 * rapAmt, 0.95 - 0.04 * rapAmt, laceC * 0.52 + laceB * 0.36 + laceA * 0.12 + rA * 0.12)), 1.35) * (0.26 + 0.38 * rapAmt);
    float foamMask = sat(max(max(boulderFoam * 1.12, trailStreak * 0.88), fineCurrent * 0.58));
    vec3 foamCol = mix(vec3(0.56, 0.64, 0.62), vec3(0.95, 0.93, 0.87), sat(sb * 0.55 + 0.35 + upstreamSurge * 0.24));
    col = mix(col, foamCol, foamMask * 0.88);
    return col;
}

// Sunlit golden gorge mist drifting under bridges, sunbeams, and drifting crimson maple leaves
vec3 applyAutumnAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t) {
    float mAmt = sat(mist);
    float sb = sat(sunbeams);
    float lfAmt = sat(leaves);
    vec3 outCol = col;
    if (ray.z <= 0.12) { return outCol; }

    // Swirling sunlit river mist hugging the gorge water & drifting under the vermilion footbridges
    if (mAmt > 0.02 || sb > 0.02) {
        vec3 mistAcc = vec3(0.0);
        float sStep = 6.0;
        float k0 = floor((eye.z + zScroll) / sStep);
        for (int k = 0; k < 4; k++) {
            float idx = k0 + float(k);
            float mMod = wrapMod(idx, 6.0);
            float sz = (idx + 0.5) * sStep - zScroll;
            float st = (sz - eye.z) / ray.z;
            if (st <= 2.2 || st >= depth || st > 28.0) { continue; }
            vec3 sp = eye + ray * st;
            if (sp.y < -0.1 || sp.y > 4.6) { continue; }
            float cx = gorgeCenterX(sz + zScroll);
            float rangeFade = smoothstep(2.4, 6.2, st) * (1.0 - smoothstep(18.0, 27.0, st));

            if (mAmt > 0.02 && sp.y < 2.6) {
                float wisp = fbm4(vec2((sp.x - cx) * 0.95 + 0.25 * sin(t + mMod), sp.y * 1.35 - 0.20 * cos(t)));
                float mEnv = exp(-sq((sp.x - cx) * 0.42)) * exp(-sq((sp.y - 0.75) * 0.95));
                mistAcc += vec3(0.86, 0.74, 0.52) * mEnv * smoothstep(0.32, 0.78, wisp) * rangeFade * mAmt * 0.22;
            }
            if (sb > 0.02) {
                float beamX = cx + 0.55 - (4.4 - sp.y) * 0.52 + 0.30 * sin(mMod * 2.1);
                float bEnv = exp(-sq((sp.x - beamX) * 0.92)) * smoothstep(0.0, 0.85, sp.y) * (1.0 - smoothstep(3.2, 4.5, sp.y));
                float rayStripe = 0.45 + 0.55 * sin((sp.x - beamX) * 5.2 + 0.22 * sin(t + mMod * 1.6));
                mistAcc += vec3(1.04, 0.82, 0.46) * bEnv * rayStripe * rangeFade * sb * 0.14;
            }
        }
        outCol += mistAcc;
    }

    // Gently drifting crimson-orange autumn maple leaves floating down through the sunlit gorge
    if (lfAmt > 0.02) {
        float lStep = 4.0;
        float k0 = floor((eye.z + zScroll) / lStep);
        for (int k = 0; k < 4; k++) {
            float idx = k0 + float(k);
            float lMod = wrapMod(idx, 9.0);
            float lz = (idx + 0.45) * lStep - zScroll;
            float lt = (lz - eye.z) / ray.z;
            if (lt <= 1.4 || lt >= depth || lt > 16.0) { continue; }
            vec3 lp = eye + ray * lt;
            if (lp.y < 0.15 || lp.y > 3.6) { continue; }
            float cx = gorgeCenterX(lz + zScroll);
            vec2 loc = vec2(lp.x - cx + 0.32 * sin(t + lMod * 1.4), lp.y + 0.28 * cos(t + lMod)) * 2.0;
            vec2 cell = floor(loc);
            vec2 cf = fract(loc) - 0.5;
            float lh = hash21(cell + vec2(lMod * 13.0, 29.0));
            if (lh > 0.90 - 0.09 * lfAmt) {
                vec2 jc = (vec2(hash21(cell + 3.7), hash21(cell + 8.3)) - 0.5) * 0.55;
                vec2 q = cf - jc;
                float a = t + lh * TAU;
                vec2 qr = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
                float leafDot = exp(-sq(qr.x * 16.0) - sq(qr.y * 24.0));
                if (leafDot > 0.08) {
                    float rangeFade = smoothstep(1.5, 3.0, lt) * (1.0 - smoothstep(11.0, 15.5, lt));
                    vec3 lCol = mix(vec3(0.76, 0.12, 0.04), vec3(0.96, 0.48, 0.08), hash21(cell + 15.1));
                    outCol = mix(outCol, lCol, sat(leafDot * rangeFade * 0.92 * lfAmt));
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

    float swayX = (sat(drift) - 0.5) * 1.25 + 0.10 * sin(t);
    float eyeX = gorgeCenterX(zScroll) + swayX;
    float eyeY = 1.22 + 0.025 * cos(2.0 * t);
    vec3 eye = vec3(eyeX, eyeY, 0.0);
    vec3 lookAt = vec3(gorgeCenterX(zScroll + 12.0) + swayX * 0.22, 1.48, 12.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(0.32, 0.64, 0.70));

    float maxDist = 42.0;
    vec3 skyCol = evalAutumnSky(ray, sunDir);
    vec3 col = skyCol;
    float bestT = maxDist;

    float waterT = maxDist;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    float tm = 0.24;
    float prevT = tm;
    bool hitSolid = false;
    vec3 hp = eye;
    float matId = 1.0;
    float solidMax = min(maxDist - 1.0, 38.0);
    for (int i = 0; i < 42; i++) {
        if (tm >= solidMax) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 5.8 && ray.y > 0.0) { break; }
        vec2 m = mapAutumnGorge(p, zScroll);
        float eps = 0.012 + 0.0013 * tm;
        if (m.x < eps) {
            float lo = prevT;
            float hi = tm;
            for (int b = 0; b < 2; b++) {
                float mid = 0.5 * (lo + hi);
                if (mapAutumnGorge(eye + ray * mid, zScroll).x < 0.012 + 0.0013 * mid) { hi = mid; } else { lo = mid; }
            }
            hp = eye + ray * hi;
            matId = mapAutumnGorge(hp, zScroll).y;
            bestT = hi;
            hitSolid = true;
            break;
        }
        prevT = tm;
        tm += max(0.035 + 0.013 * tm, m.x * 0.82);
    }

    if (waterT < bestT && waterT < maxDist - 1.0) {
        bestT = waterT;
        col = shadeRapids(eye + ray * waterT, ray, zScroll, t, sunDir);
    } else if (hitSolid) {
        float e = 0.018;
        float d0 = mapAutumnGorge(hp, zScroll).x;
        vec3 n = normalize(vec3(
            mapAutumnGorge(hp + vec3(e, 0.0, 0.0), zScroll).x - d0,
            mapAutumnGorge(hp + vec3(0.0, e, 0.0), zScroll).x - d0,
            mapAutumnGorge(hp + vec3(0.0, 0.0, e), zScroll).x - d0
        ) + vec3(1e-6));
        col = shadeAutumnSolid(hp, n, matId, ray, zScroll, sunDir);
    }

    if (bestT < maxDist - 0.5) {
        float mistAmt = sat(mist);
        float fog = 1.0 - exp(-max(0.0, bestT - 6.0) * (0.024 + 0.032 * mistAmt));
        float farFade = smoothstep(19.5, 31.5, bestT);
        vec3 hazeCol = mix(vec3(0.24, 0.22, 0.18), vec3(0.70, 0.58, 0.42), sat(sunbeams * 0.65 + 0.25));
        col = mix(col, hazeCol, sat(fog * 0.62));
        col = mix(col, skyCol, farFade);
    }

    col = applyAutumnAtmosphere(eye, ray, col, bestT, zScroll, t);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

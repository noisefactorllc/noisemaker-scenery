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
const float PERIOD_Z = 24.0;
const float BAY_Z = 12.0;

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
    float channel = -0.36 + 0.10 * sin(pzLin * (4.0 * TAU / PERIOD_Z));
    float bank = smoothstep(1.55, 3.25, ax) * 0.72;
    float cobble = (noise2Z(vec2(xz.x * 2.6, pzLin * 2.5), 60.0) - 0.5) * 0.14;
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

// Gorge rocky walls, mossy rapids boulders, and recurring vermilion arched Japanese wooden footbridges
// matId: 1 = gorge rock & mossy boulders, 2 = weathered vermilion arched wooden footbridge, 3 = stone bridge abutments
vec2 mapAutumnGorge(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float cx = gorgeCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float bMod = wrapMod(floor(pzLin / BAY_Z), 2.0);

    float bY = (p.y < 1.1) ? riverBedY(p.xz, zScroll) : 0.45;
    vec2 best = vec2(p.y - bY, 1.0);

    // Moss-draped angular river boulders creating whitewater rapids chutes
    if (ax < 3.1 && p.y < 1.35) {
        float bStep = 6.0;
        float kIdx = floor(pzLin / bStep);
        float kMod = wrapMod(kIdx, 4.0);
        float kz = wrapMod(pzLin, bStep) - 0.5 * bStep;
        for (int k = 0; k < 2; k++) {
            float fk = float(k);
            float h1 = hash21(vec2(kMod * 11.7 + fk * 7.3, 5.1));
            float h2 = hash21(vec2(kMod * 17.1 + fk * 3.9, 19.7));
            float bx = (h1 - 0.5) * 3.4;
            float bzPos = (h2 - 0.5) * 3.8;
            float rad = 0.52 + 0.30 * hash21(vec2(kMod * 5.9 + fk * 13.1, 11.3));
            vec3 q = vec3(dx - bx, (p.y + 0.16) * 1.42, kz - bzPos);
            float ang = (h1 + h2) * 3.1;
            float ca = cos(ang); float sa = sin(ang);
            vec3 qr = vec3(q.x * ca - q.z * sa, q.y, q.x * sa + q.z * ca);
            float cutA = abs(qr.x * 0.74 + qr.y * 0.62) - rad * 0.78;
            float cutB = abs(qr.z * 0.76 - qr.x * 0.40 + qr.y * 0.46) - rad * 0.80;
            float bump = (1.0 - abs(noise2Z(vec2(p.x * 4.2, pzLin * 4.0), 96.0) * 2.0 - 1.0) - 0.5) * 0.14;
            float dB = (max(length(qr) - rad, max(cutA, cutB)) + bump) * 0.76;
            if (dB < best.x) { best = vec2(dB, 1.0); }
        }
    }

    // Steep fractured mossy granite river gorge cliffs with sharp stepped rock ledges
    float wallW = 3.05 + 0.54 * smoothstep(0.0, 3.6, p.y) + 0.34 * sin(pzLin * (2.0 * TAU / PERIOD_Z) + (dx > 0.0 ? 0.6 : -0.9));
    float wallGap = wallW - ax;
    float dCliff = (wallGap - 0.64) * 0.66;
    if (wallGap < 1.35) {
        float ySt = (p.y + 0.2) * 1.15;
        float rockStep = (floor(ySt) + smoothstep(0.12, 0.88, fract(ySt)) - 0.5) * 0.24;
        float ridgeCrag = (1.0 - abs(noise2Z(vec2(p.y * 1.15 + p.x * 0.75, pzLin * 1.0), 24.0) * 2.0 - 1.0) - 0.5) * 0.68;
        float ridgeCrag2 = (1.0 - abs(noise2Z(vec2(p.y * 3.4 - p.x * 2.2, pzLin * 3.0), 72.0) * 2.0 - 1.0) - 0.5) * 0.26;
        float crag = (noise2Z(vec2(p.y * 0.85 + p.x * 0.55, pzLin * 0.75), 18.0) - 0.5) * 0.62 + ridgeCrag + ridgeCrag2;
        dCliff = (wallGap + crag + rockStep * 0.28) * 0.66;
    }
    if (dCliff < best.x) { best = vec2(dCliff, 1.0); }

    // Gnarled dark-bark Japanese maple trunks rooted deep in cliff rock + layered fanning Acer palmatum bough sprays
    float dMapleBound = max(0.85 - ax, max(0.75 - p.y, p.y - 5.15));
    if (dMapleBound < 0.38) {
        float tStep = 6.0;
        float tIdx = floor(pzLin / tStep);
        float tMod = wrapMod(tIdx, 4.0);
        float tz = wrapMod(pzLin, tStep) - 0.5 * tStep;
        float side = (dx >= 0.0) ? 1.0 : -1.0;
        float th1 = hash21(vec2(tMod * 9.7 + side * 4.1, 7.3));
        float th2 = hash21(vec2(tMod * 13.3 - side * 6.7, 17.9));
        float treeZ = (th1 - 0.5) * 1.05;
        float baseX = 3.50 + 0.32 * th2;
        float crownY = 3.55 + 0.72 * th1;
        float crownX = 1.72 + 0.56 * th2;

        vec3 pTree = vec3(ax, p.y, tz);
        // Root trunk deeply inside canyon rock (baseX + 1.65, y = 0.80) and clamp all tips well inside cell bounds
        vec3 trA = vec3(baseX + 1.65, 0.80, treeZ);
        vec3 trMid = vec3(baseX - 0.15, 2.48 + 0.32 * th2, clamp(treeZ + (th2 - 0.5) * 0.30, -1.55, 1.55));
        float zTip1 = clamp(treeZ + (th1 - 0.5) * 0.52, -1.50, 1.50);
        float zTip2 = clamp(treeZ - (th2 - 0.5) * 0.85, -1.50, 1.50);
        float zTip3 = clamp(treeZ + (th2 - 0.5) * 0.85, -1.50, 1.50);
        vec3 trTip = vec3(crownX - 0.05, crownY + 0.12, zTip1);
        vec3 br2Tip = vec3(crownX + 0.65, crownY + 0.68, zTip2);
        vec3 br3Tip = vec3(crownX + 0.30, crownY - 0.18, zTip3);
        float dTrunk = min(sdSegment(pTree, trA, trMid, 0.16, 0.095),
                           min(sdSegment(pTree, trMid, trTip, 0.088, 0.032),
                               min(sdSegment(pTree, trMid, br2Tip, 0.078, 0.028),
                                   sdSegment(pTree, trMid, br3Tip, 0.068, 0.024))));
        if (dTrunk < best.x) { best = vec2(dTrunk, 5.0); }

        // Layered thin horizontal-fanning maple foliage sprays deeply carved with lacy multi-scale leaf cutouts
        if (p.y > 2.35) {
            vec3 c1 = vec3(crownX - 0.05, crownY + 0.16, zTip1);
            vec3 c2 = vec3(crownX + 0.62, crownY + 0.70, zTip2);
            vec3 c3 = vec3(crownX + 0.32, crownY - 0.12, zTip3);
            float dFan1 = (length((pTree - c1) / vec3(1.08, 0.38, 1.16)) - 1.0) * 0.42;
            float dFan2 = (length((pTree - c2) / vec3(1.18, 0.42, 1.24)) - 1.0) * 0.44;
            float dFan3 = (length((pTree - c3) / vec3(0.92, 0.34, 1.02)) - 1.0) * 0.38;
            float dRaw = min(min(dFan1, dFan2), dFan3);
            float dCrown = (dRaw - 0.32) * 0.48;
            if (dRaw < 0.42) {
                float leafCoarse = (noise2Z(vec2((ax - p.y * 0.75) * 2.4, pzLin * 2.0), 48.0) - 0.5) * 0.38;
                float leafLace = (1.0 - abs(noise2Z(vec2((ax + p.y * 1.2) * 7.2, pzLin * 6.0), 144.0) * 2.0 - 1.0) - 0.5) * 0.22;
                float leafCut = leafCoarse + leafLace;
                dCrown = min(min(dFan1 + leafCut, dFan2 + leafCut * 0.92), dFan3 + leafCut * 0.88) * 0.48;
            }
            if (dCrown < best.x) { best = vec2(dCrown, 4.0); }
        }
    } else if (dMapleBound < best.x) {
        best = vec2(dMapleBound, 4.0);
    }

    // Conservative bound prevents raymarch overstepping into the slender arched bridge handrails
    float dBridgeBox = max(abs(bz) - 0.86, max(ax - 3.85, max(0.0 - p.y, p.y - 3.55)));
    if (dBridgeBox < 0.45) {
        float archY = 2.48 - 0.052 * dx * dx;
        float dDeck = sdBox(vec3(dx, p.y - archY, bz), vec3(3.65, 0.13, 0.64));
        float dGirder = sdBox(vec3(dx, p.y - (archY - 0.15), abs(bz) - 0.52), vec3(3.65, 0.09, 0.08));
        float dRailTop = sdBox(vec3(dx, p.y - (archY + 0.60), abs(bz) - 0.56), vec3(3.65, 0.062, 0.060));
        float dRailMid = sdBox(vec3(dx, p.y - (archY + 0.33), abs(bz) - 0.56), vec3(3.65, 0.044, 0.046));
        float postCell = abs(fract(dx * 1.65 + 0.5) - 0.5) / 1.65;
        float dBalust = sdBox(vec3(postCell, p.y - (archY + 0.31), abs(bz) - 0.56), vec3(0.048, 0.31, 0.048));
        dBalust = max(dBalust, ax - 3.55);
        float dNewel = sdBox(vec3(abs(dx) - 0.02, p.y - (archY + 0.44), abs(bz) - 0.56), vec3(0.085, 0.42, 0.085));
        float dBridge = min(min(dDeck, dGirder), min(min(dRailTop, dRailMid), min(dBalust, dNewel))) * 0.68;
        if (dBridge < best.x) { best = vec2(dBridge, 2.0); }

        float dPier = sdBox(vec3(ax - 3.15, p.y - 1.05, bz), vec3(0.45, 1.25, 0.72));
        if (dPier < best.x) { best = vec2(dPier, 3.0); }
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

    float crag = (noise2Z(vec2(p.y * 0.85 + p.x * 0.55, pzLin * 0.75), 18.0) * 0.65
                + noise2Z(vec2(p.y * 2.1 + p.x * 1.4, pzLin * 2.0), 48.0) * 0.35 - 0.5) * 0.86;
    float wallW = 3.05 + 0.52 * smoothstep(0.0, 3.6, p.y) + 0.34 * sin(pzLin * (2.0 * TAU / PERIOD_Z) + (dx > 0.0 ? 0.6 : -0.9));
    float dObs = ((wallW - ax) + crag) * 0.76;

    if (ax < 3.1) {
        float bStep = 6.0;
        float kIdx = floor(pzLin / bStep);
        float kMod = wrapMod(kIdx, 4.0);
        float kz = wrapMod(pzLin, bStep) - 0.5 * bStep;
        for (int k = 0; k < 2; k++) {
            float fk = float(k);
            float h1 = hash21(vec2(kMod * 11.7 + fk * 7.3, 5.1));
            float h2 = hash21(vec2(kMod * 17.1 + fk * 3.9, 19.7));
            float bx = (h1 - 0.5) * 3.4;
            float bzPos = (h2 - 0.5) * 3.8;
            float rad = 0.52 + 0.30 * hash21(vec2(kMod * 5.9 + fk * 13.1, 11.3));
            vec3 q = vec3(dx - bx, (p.y + 0.16) * 1.42, kz - bzPos);
            float bump = (noise2Z(vec2(p.x * 3.0, pzLin * 3.0), 72.0) - 0.5) * 0.14;
            dObs = min(dObs, (length(q) - rad + bump) * 0.78);
        }
    }
    return dObs;
}

// Shade fractured mossy granite cliffs, backlit maple foliage, vermilion lacquer bridge & wet river boulders
vec3 shadeAutumnSolid(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float mAmt = sat(maple);
    float lfAmt = sat(leaves);
    float sb = 0.55 + 0.65 * sat(sunbeams);

    float tex = fbm3Z(vec2((p.x + p.y) * 1.9, pzLin * 1.5), 36.0);
    float fine = noise2Z(vec2(p.x * 11.0 + p.y * 9.0, pzLin * 10.0), 240.0);
    float faultA = 1.0 - abs(noise2Z(vec2(p.y * 3.8 + p.x * 2.8, pzLin * 3.5), 84.0) * 2.0 - 1.0);
    float faultB = 1.0 - abs(noise2Z(vec2(p.y * 9.5 - p.x * 6.5, pzLin * 8.0), 192.0) * 2.0 - 1.0);
    float rockAO = smoothstep(0.08, 0.54, faultA) * mix(0.58, 1.0, smoothstep(0.10, 0.58, faultB));
    vec3 n = normalize(nIn + vec3((fine - 0.5) * 0.44 + (faultB - 0.5) * 0.50, (tex - 0.5) * 0.30 + (faultA - 0.5) * 0.36, (fine - 0.5) * 0.44));
    vec3 albedo = vec3(0.2);
    float roughness = 0.86;
    float sssLeaf = 0.0;
    float cavAO = 1.0;

    if (matId < 1.5) {
        float wetBand = 1.0 - smoothstep(-0.12, 0.44, p.y);
        float strata = 0.5 + 0.5 * sin(p.y * 10.0 + tex * 4.0);
        vec3 rock = mix(vec3(0.038, 0.042, 0.042), vec3(0.21, 0.20, 0.175), sat(tex * 0.42 + strata * 0.22 + faultA * 0.36));
        rock *= mix(0.50, 1.08, rockAO);
        rock = mix(rock, rock * 0.50, wetBand);
        float mossMask = smoothstep(0.32, 0.80, n.y + (tex - 0.46) * 0.40) * smoothstep(0.06, 0.40, p.y) * (0.42 + 0.58 * fine);
        vec3 mossCol = mix(vec3(0.026, 0.082, 0.014), vec3(0.19, 0.29, 0.032), sat(fine * 0.6 + tex * 0.4));
        albedo = mix(rock, mossCol, sat(mossMask * 0.86));
        roughness = mix(mix(0.84, 0.92, mossMask), 0.20, wetBand * (1.0 - mossMask * 0.6));
        cavAO = mix(0.68, 1.0, rockAO);

        // Crisp fallen crimson maple leaves resting naturally on upward-facing mossy boulder tops & ledges
        if (lfAmt > 0.02) {
            float leafPatch = fbm3Z(vec2(p.x * 2.8 + 1.4, pzLin * 2.5), 60.0);
            float leafDot = noise2Z(vec2(p.x * 28.0 + leafPatch * 2.0, pzLin * 28.0), 672.0);
            float leafDot2 = noise2Z(vec2(p.x * 58.0 - leafPatch * 1.6, pzLin * 56.0), 1344.0);
            float onFlatTop = smoothstep(0.62, 0.88, nIn.y) * smoothstep(0.04, 0.24, p.y) * (1.0 - smoothstep(1.25, 2.2, p.y));
            float leafMask = smoothstep(0.84 - 0.18 * lfAmt, 0.92 - 0.14 * lfAmt, leafDot * 0.42 + leafDot2 * 0.58) * onFlatTop;
            vec3 leafCol = mix(vec3(0.56, 0.048, 0.022), vec3(0.88, 0.24, 0.038), leafDot2) * (0.55 + 0.65 * mAmt);
            albedo = mix(albedo, leafCol, sat(leafMask * 0.92));
        }
    } else if (matId < 2.5) {
        // Weathered vermilion lacquer Japanese arched wooden footbridge with fine grain and satin sheen
        float grain = noise2Z(vec2(p.x * 20.0, p.y * 8.0 + pzLin * 4.0), 96.0);
        vec3 vermDark = vec3(0.24, 0.044, 0.030);
        vec3 vermMid = vec3(0.58, 0.125, 0.076);
        albedo = mix(vermDark, vermMid, sat(tex * 0.48 + grain * 0.52));
        albedo *= (0.76 + 0.28 * sat(nIn.y * 0.5 + 0.5));
        n = normalize(nIn + vec3((grain - 0.5) * 0.16, 0.0, (grain - 0.5) * 0.16));
        roughness = 0.48;
    } else if (matId < 3.5) {
        // Dressed granite bridge abutment masonry blocks with horizontal mortar seams
        float courseY = fract(p.y * 4.5);
        float mortar = 1.0 - smoothstep(0.04, 0.14, min(courseY, 1.0 - courseY));
        vec3 stone = mix(vec3(0.08, 0.08, 0.074), vec3(0.24, 0.22, 0.19), sat(tex * 0.58 + fine * 0.42)) * (1.0 - mortar * 0.34);
        albedo = mix(stone, vec3(0.05, 0.13, 0.022), smoothstep(0.45, 0.82, tex) * 0.52);
        cavAO = 1.0 - mortar * 0.30;
    } else if (matId < 4.5) {
        // Translucent sunlit fiery crimson, scarlet, and golden-amber Japanese maple foliage sprays
        float axM = abs(p.x - gorgeCenterX(pzLin));
        float leafA = fbm3Z(vec2((axM - p.y) * 2.6, pzLin * 2.5), 60.0);
        float leafB = noise2Z(vec2((axM - p.y * 1.3) * 9.5, pzLin * 9.0), 216.0);
        float leafC = noise2Z(vec2(p.y * 18.0 - axM * 14.0, pzLin * 17.0), 408.0);
        vec3 deepCrim = vec3(0.14, 0.012, 0.010);
        vec3 scarlet = vec3(0.76, 0.055, 0.022) * (0.60 + 0.65 * mAmt);
        vec3 goldLeaf = vec3(0.92, 0.44, 0.055) * sb;
        albedo = mix(deepCrim, scarlet, smoothstep(0.16, 0.62, leafA * 0.54 + leafB * 0.46));
        albedo = mix(albedo, goldLeaf, smoothstep(0.60, 0.88, leafB * 0.46 + leafC * 0.54) * 0.62);
        n = normalize(nIn + vec3((leafC - 0.5) * 0.58, (leafB - 0.5) * 0.46, (leafA - 0.5) * 0.54));
        // Strong stained-glass crimson-amber sunlit leaf translucency
        sssLeaf = (0.35 + 0.65 * leafC) * pow(max(1e-4, sat(dot(ray, sunDir) * 0.5 + 0.5)), 1.8) * sb;
        roughness = 0.72;
    } else {
        // Dark furrowed gnarled Japanese maple bark & mossy upper branch crust
        float barkRidge = 1.0 - abs(noise2Z(vec2(p.y * 14.0 + p.x * 8.0, pzLin * 8.0), 192.0) * 2.0 - 1.0);
        albedo = mix(vec3(0.024, 0.018, 0.014), vec3(0.095, 0.072, 0.054), sat(tex * 0.45 + barkRidge * 0.55));
        albedo = mix(albedo, vec3(0.036, 0.084, 0.018), smoothstep(0.46, 0.84, nIn.y + barkRidge * 0.35) * 0.50);
        n = normalize(nIn + vec3((barkRidge - 0.5) * 0.38, 0.0, (fine - 0.5) * 0.32));
        roughness = 0.90;
    }

    float dap = fbm3Z(vec2((p.x - p.y * 0.4) * 1.5, pzLin * 1.25), 30.0);
    float sunPatch = smoothstep(0.34, 0.72, dap);
    float ndl = sat(dot(n, sunDir));
    vec3 hVec = normalize(sunDir - ray);
    float specPow = mix(46.0, 8.0, roughness);
    float spec = pow(max(1e-4, sat(dot(n, hVec))), specPow) * sq(1.0 - roughness) * 0.55 * sb;
    vec3 amb = mix(vec3(0.075, 0.070, 0.066), vec3(0.24, 0.20, 0.14), sat(n.y * 0.5 + 0.5)) * cavAO;
    vec3 sunLit = vec3(1.52, 1.20, 0.72) * ndl * (0.28 + 0.72 * sunPatch) * sb * mix(0.65, 1.0, cavAO);
    vec3 leafGlow = vec3(0.94, 0.20, 0.04) * sssLeaf * 0.46 * (0.58 + 0.62 * mAmt);
    return albedo * (amb + sunLit) + leafGlow + vec3(0.95, 0.84, 0.62) * spec;
}

// Foaming turquoise-amber mountain rapids rushing over boulders with whitewater cascades & autumn maple reflections
vec3 shadeRapids(vec3 p, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float rapAmt = sat(rapids);
    float sb = 0.55 + 0.65 * sat(sunbeams);

    float rA = sin(pzLin * (6.0 * TAU / PERIOD_Z) - t * 3.0 + sin(p.x * 2.6) * 1.1) * 0.42;
    float rB = noise2Z(vec2(p.x * 4.8 + 0.25 * sin(t), pzLin * 5.0 - 0.4 * sin(t)), 120.0) - 0.5;
    float rC = noise2Z(vec2(p.x * 12.5 - 0.22 * cos(t), pzLin * 12.0), 288.0) - 0.5;
    float amp = 0.06 + 0.10 * rapAmt;
    vec3 wn = normalize(vec3((rA * 0.25 + rB * 0.62 + rC * 0.38) * amp, 1.0, (rA * 0.42 - rB * 0.55 + rC * 0.42) * amp));

    // Obstacle distance strictly from exposed boulders & canyon banks, plus trailing downstream wake
    float rockDist = riverObstacleDist(vec3(p.x, 0.04, p.z), zScroll);
    float upDist1 = riverObstacleDist(vec3(p.x, 0.04, p.z + 0.75), zScroll);
    float upDist2 = riverObstacleDist(vec3(p.x, 0.04, p.z + 1.55), zScroll);
    float rockChurn = 1.0 - smoothstep(0.0, 0.52, rockDist);
    float wakeTrail = sat((1.0 - smoothstep(0.0, 0.46, upDist1)) * 0.72 + (1.0 - smoothstep(0.0, 0.40, upDist2)) * 0.48);

    // Clear deep forest-emerald & amber-tea mountain river reflecting gorge cliffs and autumn maples
    vec3 deepRiver = vec3(0.010, 0.050, 0.046);
    vec3 shallowAmber = vec3(0.068, 0.070, 0.034);
    vec3 waterBody = mix(deepRiver, shallowAmber, sat(rockChurn * 0.55 + (rB + 0.5) * 0.22));

    vec3 reflDir = reflect(ray, wn);
    reflDir.y = max(0.015, reflDir.y);
    vec3 reflSky = evalAutumnSky(normalize(reflDir), sunDir);
    float bankShade = smoothstep(0.10, 0.65, reflDir.y);
    vec3 reflCol = mix(vec3(0.025, 0.042, 0.022), reflSky * 0.62, bankShade);
    float fres = mix(0.10, 0.78, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 3.2));
    vec3 col = mix(waterBody, reflCol, fres);

    vec3 hVec = normalize(sunDir - ray);
    float glint = pow(max(1e-4, sat(dot(wn, hVec))), 54.0) * 0.76 * sb;
    col += vec3(1.08, 0.86, 0.50) * glint;

    // Crisp aerated whitewater collars around exposed boulders/banks + sleek trailing downstream chutes
    float laceA = fbm3Z(vec2(p.x * 3.8 + 0.22 * sin(t), pzLin * 2.5), 60.0);
    float laceB = noise2Z(vec2(p.x * 13.0 + laceA * 2.4, pzLin * 6.0), 144.0);
    float boulderFoam = rockChurn * smoothstep(0.28, 0.70, laceA * 0.48 + laceB * 0.52) * (0.62 + 0.52 * rapAmt);
    float trailStreak = wakeTrail * smoothstep(0.50, 0.86, laceB * 0.62 + laceA * 0.38) * (0.48 + 0.62 * rapAmt);
    float fineCurrent = smoothstep(0.78 - 0.10 * rapAmt, 0.94 - 0.06 * rapAmt, laceB * 0.66 + laceA * 0.34 + rA * 0.14) * (0.22 + 0.36 * rapAmt);
    float foamMask = sat(max(max(boulderFoam * 1.15, trailStreak * 0.84), fineCurrent * 0.52));
    vec3 foamCol = mix(vec3(0.54, 0.62, 0.60), vec3(0.92, 0.90, 0.84), sat(sb * 0.55 + 0.35));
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
            float mMod = wrapMod(idx, 4.0);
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
            float lMod = wrapMod(idx, 6.0);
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
    for (int i = 0; i < 48; i++) {
        if (tm >= solidMax) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 5.8 && ray.y > 0.0) { break; }
        vec2 m = mapAutumnGorge(p, zScroll);
        float eps = 0.012 + 0.0012 * tm;
        if (m.x < eps) {
            float lo = prevT;
            float hi = tm;
            for (int b = 0; b < 2; b++) {
                float mid = 0.5 * (lo + hi);
                if (mapAutumnGorge(eye + ray * mid, zScroll).x < 0.012 + 0.0012 * mid) { hi = mid; } else { lo = mid; }
            }
            hp = eye + ray * hi;
            matId = mapAutumnGorge(hp, zScroll).y;
            bestT = hi;
            hitSolid = true;
            break;
        }
        prevT = tm;
        tm += max(0.030 + 0.011 * tm, m.x * 0.80);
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

    if (bestT < maxDist - 1.2) {
        float mistAmt = sat(mist);
        float fog = 1.0 - exp(-max(0.0, bestT - 6.5) * (0.020 + 0.028 * mistAmt));
        float farFade = smoothstep(24.0, 38.0, bestT);
        vec3 hazeCol = mix(vec3(0.24, 0.22, 0.18), vec3(0.70, 0.58, 0.42), sat(sunbeams * 0.65 + 0.25));
        col = mix(col, hazeCol, sat(fog * 0.58));
        col = mix(col, skyCol, farFade);
    }

    col = applyAutumnAtmosphere(eye, ray, col, bestT, zScroll, t);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

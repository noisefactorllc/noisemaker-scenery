#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float cascades;
uniform float emerald;
uniform float sunbeams;
uniform float moss;
uniform float mist;
uniform float warmth;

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

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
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

float gorgeCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.68 * sin(a) - 0.28 * cos(2.0 * a + 0.5);
}

float sdSegment(vec3 p, vec3 a, vec3 b, float ra, float rb) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

// Shallow pebbled riverbed dipping cleanly under the turquoise-jade plunge pools
float bedHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cx = gorgeCenterX(pzLin);
    float ax = abs(xz.x - cx);
    float deepPool = -0.46 + 0.14 * sin(pzLin * (3.0 * TAU / PERIOD_Z));
    float bankRise = smoothstep(1.35, 3.05, ax) * 0.72;
    float pebble = (noise2Z(vec2(xz.x * 2.4, pzLin * 2.5), 60.0) - 0.5) * 0.14;
    return deepPool + bankRise + pebble;
}

// Sunlit tropical jungle canopy opening and distant tiered bridal-veil waterfall amphitheater
vec3 evalJungleSky(vec3 rd, vec3 sunDir, float t) {
    float sb = 0.55 + 0.65 * sat(sunbeams);
    float casAmt = sat(cascades);
    float up = sat(rd.y);
    float az = atan(rd.x, max(rd.z, 0.001));
    float sunDot = sat(dot(rd, sunDir));

    // Warm sunlit jungle canopy break without blowing out the far gorge into flat white
    vec3 skyWarm = vec3(0.62, 0.68, 0.48) * sb;
    vec3 skyPale = vec3(0.36, 0.56, 0.56);
    vec3 sky = mix(skyWarm, skyPale, smoothstep(0.10, 0.62, up));
    sky += vec3(0.74, 0.68, 0.38) * pow(max(1e-4, sunDot), 10.0) * 0.36 * sb;

    // Distant steep mossy karst amphitheater with clearly readable dark wet ledges and tiered cascades
    float cliffLine = 0.31 + 0.17 * smoothstep(0.08, 0.52, abs(az + 0.04)) + 0.04 * fbm4(vec2(az * 14.0, 2.3));
    if (rd.y < cliffLine) {
        float aaC = 1.0 - smoothstep(cliffLine - 0.004, cliffLine, rd.y);
        float cTex = fbm4(vec2(az * 26.0, rd.y * 30.0));
        float stepShelf = 0.5 + 0.5 * sin(rd.y * 54.0 + cTex * 3.4 + smoothstep(0.02, 0.22, az) * 2.4);
        float ledgeDark = smoothstep(0.18, 0.72, stepShelf);
        vec3 rockDark = vec3(0.020, 0.030, 0.022);
        vec3 rockWarm = vec3(0.115, 0.102, 0.074);
        vec3 mossMid = vec3(0.058, 0.145, 0.034);
        vec3 cliffCol = mix(rockDark, mix(rockWarm, mossMid, smoothstep(0.34, 0.76, cTex)), sat(cTex * 0.45 + ledgeDark * 0.55));

        // Crisp multi-tier cascades framed by dark karst steps: upper central cataract -> lower pool spill + tiered RHS veil
        float flowTex = fbm4(vec2(az * 84.0, rd.y * 34.0 + 0.45 * sin(t) + 0.26 * cos(2.0 * t)));
        float wfMainHi = exp(-sq((az + 0.045) * 38.0)) * smoothstep(0.10, 0.14, rd.y) * (1.0 - smoothstep(0.25, 0.30, rd.y));
        float wfMainLo = exp(-sq((az + 0.022) * 30.0)) * smoothstep(0.0, 0.025, rd.y) * (1.0 - smoothstep(0.072, 0.102, rd.y));
        float wfRightHi = exp(-sq((az - 0.150) * 34.0)) * smoothstep(0.16, 0.20, rd.y) * (1.0 - smoothstep(0.29, 0.34, rd.y));
        float wfRightFan = exp(-sq((az - 0.120 + rd.y * 0.14) * (20.0 + rd.y * 46.0))) * smoothstep(0.0, 0.025, rd.y) * (1.0 - smoothstep(0.145, 0.185, rd.y));
        float ledgeBreak = 0.48 + 0.52 * ledgeDark;
        float wfRaw = wfMainHi * 0.92 + wfMainLo * 0.88 + wfRightHi * 0.86 + wfRightFan * 0.84 * ledgeBreak;
        float wfMask = sat(wfRaw * (0.42 + 0.58 * flowTex) * (0.35 + 0.78 * casAmt));
        vec3 wfCol = mix(vec3(0.36, 0.48, 0.48), vec3(0.76, 0.80, 0.76), sat(flowTex * 0.56 + sb * 0.36));
        cliffCol = mix(cliffCol, wfCol, wfMask * 0.90);

        // Soft warm backlit plunge mist confined tightly near the pool waterline (preserves crisp rock contrast above)
        float splashBase = exp(-sq(max(0.0, rd.y - 0.012) * 20.0)) * exp(-sq((az - 0.05) * 5.2));
        float gorgeMist = (exp(-sq(max(0.0, rd.y) * 22.0)) * 0.32 + splashBase * 0.62) * (0.35 + 0.65 * sat(mist));
        vec3 mistCol = mix(vec3(0.32, 0.46, 0.42), vec3(0.68, 0.66, 0.52), sat(splashBase * 0.70 + sb * 0.30));
        cliffCol = mix(cliffCol, mistCol * sb, sat(gorgeMist * 0.48));
        sky = mix(sky, cliffCol, aaC);
    }

    // Lush overarching backlit tropical jungle canopy framing top and upper sides
    float canOpen = 0.34 - 0.18 * exp(-sq((az + 0.06) * 3.4));
    if (rd.y > canOpen) {
        vec2 cUV = rd.xz / (rd.y + 0.14);
        float lfA = fbm4(cUV * 3.2 + vec2(1.4, -0.8));
        float lfB = fbm4(cUV * 8.4 + vec2(lfA * 1.6, -lfA * 1.4));
        float leafDens = smoothstep(0.24, 0.68, lfA * 0.54 + lfB * 0.46);
        float frameMask = sat(smoothstep(canOpen, canOpen + 0.18, rd.y) * (0.52 + 0.48 * smoothstep(0.10, 0.48, abs(az + 0.06))));
        vec3 deepLeaf = vec3(0.022, 0.065, 0.016);
        vec3 brightLeaf = vec3(0.32, 0.46, 0.095) * sb;
        vec3 canCol = mix(deepLeaf, brightLeaf, sat(lfB * 0.62 + pow(max(1e-4, sunDot), 1.8) * 0.48));
        float chink = smoothstep(0.76, 0.94, 1.0 - (lfA * 0.58 + lfB * 0.42));
        sky = mix(sky, canCol, sat(frameMask * (0.72 + 0.28 * leafDens) * (1.0 - chink * 0.58)));
    }
    return sky;
}

// Tiered wet mossy limestone canyon cliffs and smooth protruding river boulders
// matId: 1 = mossy stepped limestone cliff, 2 = smooth river boulders and pebbled bed
vec2 mapGorge(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float cx = gorgeCenterX(pzLin);
    float dx = p.x - cx;
    float ax = abs(dx);
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float bMod = wrapMod(floor(pzLin / BAY_Z), 4.0);

    float bY = (p.y < 0.95) ? bedHeight(p.xz, zScroll) : 0.35;
    float dBed = p.y - bY;
    vec2 best = vec2(dBed, 2.0);

    // Faceted angular basalt river boulders protruding organically along the emerald plunge pool
    if (ax < 2.6 && p.y < 1.15) {
        for (int k = 0; k < 2; k++) {
            float fk = float(k);
            float h1 = hash21(vec2(bMod * 11.3 + fk * 7.1, 5.9));
            float h2 = hash21(vec2(bMod * 17.7 + fk * 4.3, 19.3));
            float bx = (h1 - 0.5) * 3.1;
            float bzPos = (h2 - 0.5) * 4.2;
            float rad = 0.48 + 0.28 * hash21(vec2(bMod * 5.1 + fk * 13.7, 9.1));
            vec3 q = vec3(dx - bx, (p.y + 0.20) * 1.42, bz - bzPos);
            float ang = (h1 + h2) * 3.1;
            float ca = cos(ang); float sa = sin(ang);
            vec3 qr = vec3(q.x * ca - q.z * sa, q.y, q.x * sa + q.z * ca);
            float cutA = abs(qr.x * 0.72 + qr.y * 0.65) - rad * 0.74;
            float cutB = abs(qr.z * 0.76 - qr.x * 0.42 + qr.y * 0.48) - rad * 0.76;
            float cutC = qr.y - rad * 0.72;
            float cragB = (1.0 - abs(noise2Z(vec2(p.x * 5.2, pzLin * 5.0), 120.0) * 2.0 - 1.0) - 0.5) * 0.14;
            float dB = (max(length(qr) - rad, max(cutA, max(cutB, cutC))) + cragB) * 0.76;
            if (dB < best.x) { best = vec2(dB, 2.0); }
        }
    }

    // Steep fractured karst limestone gorge walls with horizontal stepped ledges & projecting waterfall spouts
    float wallW = 3.22 + 0.52 * smoothstep(0.0, 4.0, p.y) + 0.28 * sin(pzLin * (3.0 * TAU / PERIOD_Z) + (dx > 0.0 ? 0.8 : -0.4));
    float fallSide = (wrapMod(floor(pzLin / BAY_Z), 2.0) < 0.5) ? 1.0 : -1.0;
    float spoutMatch = (dx * fallSide > 0.0) ? 1.0 : 0.0;
    float spoutLip = spoutMatch * exp(-sq((bz - 0.12) * 1.35)) * exp(-sq((p.y - 3.72) * 2.1)) * 0.58;
    float wallGap = wallW - spoutLip - ax;
    float dCliff = (wallGap - 0.55) * 0.76;
    if (wallGap < 1.35) {
        float ySt = (p.y + 0.3) * 1.35;
        float tierStep = (floor(ySt) + smoothstep(0.18, 0.82, fract(ySt)) - 0.5) * 0.42;
        float strata = sin(p.y * 5.2 + 0.35 * sin(pzLin * (TAU / 8.0))) * 0.16;
        float angCut = (1.0 - abs(noise2Z(vec2(p.y * 0.9 + ax * 1.4, pzLin * 1.0), 24.0) * 2.0 - 1.0) - 0.5) * 0.48;
        float blockCrag = (fbm3Z(vec2((ax - p.y * 0.30) * 0.85, pzLin * 0.75), 18.0) - 0.48) * 0.44;
        dCliff = (wallGap + tierStep * 0.46 + strata + angCut + blockCrag) * 0.74;
    }
    if (dCliff < best.x) { best = vec2(dCliff, 1.0); }

    // Asymmetric ragged rainforest tree-crown clusters with skyline bite-outs and dangling lianas
    float sideSign = (dx >= 0.0) ? 1.0 : -1.0;
    float crownPhase = pzLin * (TAU / 4.0) + sideSign * 1.45;
    float asymBite = max(0.0, sin(pzLin * (TAU / 6.0) + sideSign * 2.1) - 0.10) * 0.78
                   + max(0.0, cos(pzLin * (TAU / 3.0) - sideSign * 0.9) - 0.22) * 0.44;
    float crownSwayX = 0.68 * sin(crownPhase) + 0.38 * cos(pzLin * (TAU / 2.4) - sideSign * 0.8);
    float crownSwayY = 0.58 * cos(crownPhase * 0.5 + sideSign * 0.9) + 0.34 * sin(pzLin * (TAU / 3.0));
    float cxCrown = wallW + 0.38 + sideSign * 0.22 + crownSwayX * 0.55 + asymBite * 0.62;
    float cyCrown = 4.65 - sideSign * 0.30 + crownSwayY * 0.52 + asymBite * 0.45;
    vec2 cDelta = vec2(max(0.0, cxCrown - ax), max(0.0, cyCrown - p.y) * 0.80);
    float cRad = 1.62 + 0.46 * sin(pzLin * (TAU / 4.0) - sideSign * 0.7) + 0.26 * cos(pzLin * (TAU / 2.0) + p.y * 0.85) - asymBite * 0.42;
    float dCanBound = length(cDelta) - cRad;
    if (dCanBound < 0.76) {
        float crownCarve = max(0.0, fbm3Z(vec2((ax - p.y * 0.45) * 1.95, pzLin * 1.5), 36.0) - 0.30) * 0.86;
        float frondCarve = max(0.0, (1.0 - abs(noise2Z(vec2(ax * 6.2 + p.y * 5.0, pzLin * 6.0), 144.0) * 2.0 - 1.0)) - 0.38) * 0.36;
        float dCanopy = (dCanBound + crownCarve + frondCarve) * 0.68;
        if (dCanopy < best.x) { best = vec2(dCanopy, 3.0); }
    }
    // Dangling slender liana vines hanging asymmetrically from the overhanging rainforest boughs
    if (p.y > 1.75 && p.y < 5.15 && abs(ax - (wallW - 0.58)) < 0.82) {
        float vStep = 2.0;
        float vIdx = floor(pzLin / vStep);
        float vMod = wrapMod(vIdx, 12.0);
        float vh = hash21(vec2(vMod * 7.3 + sideSign * 4.1, 13.7));
        if (vh > 0.36) {
            float vz = wrapMod(pzLin, vStep) - 0.5 * vStep;
            float vineZ = (vh - 0.5) * 1.1 + 0.08 * sin(p.y * 1.7 + vMod * 2.1);
            float vineX = wallW - 0.42 - 0.58 * fract(vh * 5.3) + 0.10 * cos(p.y * 1.4 - vMod * 1.7);
            float vineBot = 2.05 + 1.35 * fract(vh * 8.9);
            float dVine = length(vec2(ax - vineX, vz - vineZ)) - (0.024 + 0.010 * sin(p.y * 5.5 + vMod));
            dVine = max(dVine, vineBot - p.y);
            if (dVine < best.x) { best = vec2(dVine, 3.0); }
        }
    }
    return best;
}

// Shade weathered karst limestone canyon ledges, matte flecked basalt boulders, and deep shadowed jungle foliage
vec3 shadeGorgeRock(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float ax = abs(p.x - gorgeCenterX(pzLin));
    float mAmt = 0.45 + 0.85 * sat(moss);
    float sb = 0.55 + 0.65 * sat(sunbeams);

    float tex = fbm3Z(vec2((ax - p.y * 0.5) * 1.8, pzLin * 1.5), 36.0);
    float fine = noise2Z(vec2(ax * 11.0 + p.y * 8.0, pzLin * 10.0), 240.0);
    float micro = noise2Z(vec2(ax * 26.0 - p.y * 22.0, pzLin * 24.0), 576.0);

    // Warped irregular karst limestone bedding seams & vertical blocky clefts (no uniform barcode stripes)
    float warpN = fbm3Z(vec2(ax * 0.55 + p.y * 0.28, pzLin * 0.5), 12.0);
    float yWarp = p.y + (warpN - 0.5) * 0.90 + 0.26 * sin(pzLin * (TAU / 12.0) + ax * 0.45);
    float bedW = sin(yWarp * 2.45 + 0.95 * sin(yWarp * 0.85) + 0.40 * cos(yWarp * 4.8));
    float bedJoint = 1.0 - smoothstep(0.76, 0.96, abs(bedW)) * (0.45 + 0.55 * fine);
    float vertJoint = smoothstep(0.08, 0.48, 1.0 - abs(noise2Z(vec2(p.y * 1.4 + ax * 2.2, pzLin * 2.5), 60.0) * 2.0 - 1.0));
    float blockAO = mix(0.46, 1.04, bedJoint * mix(0.62, 1.0, vertJoint));

    float wetBand = 1.0 - smoothstep(-0.15, 0.68, p.y);
    float splashWet = smoothstep(0.42, 0.82, tex) * (1.0 - smoothstep(0.6, 3.6, p.y)) * 0.52;
    float wetTot = sat(max(wetBand, splashWet));

    float ledgeBump = cos(yWarp * 2.45 + 0.95 * sin(yWarp * 0.85)) * 0.24;
    vec3 n = normalize(nIn + vec3((fine - 0.5) * 0.40 + (micro - 0.5) * 0.20, (tex - 0.5) * 0.24 + ledgeBump, (fine - 0.5) * 0.40));

    vec3 limeDark = vec3(0.038, 0.036, 0.030);
    vec3 limeWarm = vec3(0.28, 0.24, 0.175);
    vec3 limestone = mix(limeDark, limeWarm, sat(tex * 0.46 + fine * 0.34 + micro * 0.20));
    limestone *= blockAO;
    limestone = mix(limestone, limestone * 0.48, wetBand);

    // Velvety dark-emerald moss pillows hugging horizontal karst shelf tops while exposing warm limestone faces
    float mossUp = smoothstep(0.34, 0.78, n.y + (tex - 0.48) * 0.36 + (1.0 - bedJoint) * 0.20);
    float mossHeight = smoothstep(0.10, 0.42, p.y);
    float mossMask = sat(mossUp * mossHeight * (0.38 + 0.62 * fine) * sat(moss) * 1.15);
    vec3 mossCol = mix(vec3(0.014, 0.056, 0.010), vec3(0.12, 0.22, 0.028), sat(fine * 0.54 + micro * 0.46)) * mAmt;

    // Structured arching pinnate crevice fern sprays with serrated leaflet silhouette & dark recessed underside
    float fCellZ = wrapMod(pzLin, 1.5) - 0.75;
    float fStemY = fract(p.y * 0.85 + 0.35 * sin(pzLin * (TAU / 6.0))) - 0.5;
    float fArch = fStemY + 0.32 * sq(fCellZ);
    float fLeaf = sin(fCellZ * 26.0 - abs(fArch) * 22.0) * 0.5 + 0.5;
    float fernBlade = exp(-sq(fArch * 4.2)) * smoothstep(0.28, 0.78, fLeaf) * (1.0 - smoothstep(0.32, 0.68, abs(fCellZ)));
    float fernFrond = sat(fernBlade * 0.78 + smoothstep(0.52, 0.86, noise2Z(vec2(p.y * 16.0 - ax * 8.0, pzLin * 14.0), 336.0)) * 0.42);
    float fernZone = smoothstep(0.85, 2.4, p.y) * smoothstep(0.26, 0.68, tex * 0.50 + fernFrond * 0.50) * sat(moss);
    vec3 fernCol = mix(vec3(0.010, 0.044, 0.010), vec3(0.15, 0.28, 0.036), sat(fernBlade * 0.72 + fine * 0.28));

    vec3 albedo = mix(limestone, mossCol, mossMask * 0.88);
    float isBoulder = (matId > 1.5 && matId < 2.5) ? 1.0 : 0.0;
    float isFrond = (matId > 2.5) ? 1.0 : 0.0;
    if (isFrond > 0.5) {
        // Deep shadowed rainforest jungle canopy with dark inner cavities and crisp backlit emerald tips
        float leafA = fbm3Z(vec2(ax * 5.2 + p.y * 4.0, pzLin * 4.5), 108.0);
        float leafB = noise2Z(vec2(ax * 19.0 - p.y * 15.0, pzLin * 18.0), 432.0);
        float leafPocket = smoothstep(0.24, 0.76, leafA * 0.56 + leafB * 0.44);
        vec3 frondVoid = vec3(0.006, 0.020, 0.006);
        vec3 frondMid = vec3(0.042, 0.115, 0.018);
        vec3 frondTip = vec3(0.24, 0.38, 0.052) * sb;
        vec3 goldFleckCol = vec3(0.76, 0.68, 0.16) * sb;
        albedo = mix(frondVoid, frondMid, leafPocket);
        albedo = mix(albedo, frondTip, smoothstep(0.60, 0.88, leafA * 0.42 + leafB * 0.58) * (0.40 + 0.60 * sat(nIn.y * 0.5 + 0.5))) * mAmt;
        float goldFleck = smoothstep(0.76, 0.94, leafB) * smoothstep(0.42, 0.82, leafA);
        albedo = mix(albedo, goldFleckCol, goldFleck * 0.58);
        n = normalize(nIn + vec3((leafB - 0.5) * 0.62, (leafA - 0.5) * 0.48, (leafB - 0.5) * 0.58));
        blockAO = mix(0.28, 1.0, leafPocket);
    } else if (matId < 1.5) {
        albedo = mix(albedo, fernCol, fernZone * 0.82);
        n = normalize(n + vec3((fernBlade - 0.35) * 0.32, (fernFrond - 0.5) * 0.28, (fLeaf - 0.5) * 0.28) * fernZone);
        blockAO *= (1.0 - fernZone * 0.22 * (1.0 - fernBlade));
    } else {
        // Gritty fractured dark basalt river slabs with recessed mineral clefts and crystalline flecks
        float bCleftA = 1.0 - abs(noise2Z(vec2(p.x * 7.5 + p.y * 9.0, pzLin * 7.5), 180.0) * 2.0 - 1.0);
        float bCleftB = 1.0 - abs(noise2Z(vec2(p.x * 16.0 - p.y * 14.0, pzLin * 16.0), 384.0) * 2.0 - 1.0);
        float cleftAO = smoothstep(0.08, 0.44, bCleftA) * mix(0.62, 1.0, smoothstep(0.10, 0.48, bCleftB));
        float grit = noise2Z(vec2(p.x * 38.0 + p.y * 28.0, pzLin * 36.0), 864.0);
        float fleck = smoothstep(0.78, 0.94, grit);
        albedo = mix(albedo * 0.56, albedo * 1.12, sat(cleftAO * 0.72 + grit * 0.28));
        albedo = mix(albedo, vec3(0.52, 0.50, 0.42), fleck * 0.62 * (1.0 - mossMask * 0.7));
        n = normalize(n + vec3((bCleftA - 0.5) * 0.44 + (grit - 0.5) * 0.28, (bCleftB - 0.5) * 0.36, (bCleftA - 0.5) * 0.40));
        blockAO *= mix(0.42, 1.05, cleftAO);
    }

    float dap = fbm3Z(vec2((ax - p.y * 0.45) * 1.4, pzLin * 1.25), 30.0);
    float sunPatch = smoothstep(0.34, 0.72, dap);
    float ndl = sat(dot(n, sunDir));
    vec3 hVec = normalize(sunDir - ray);
    float specAmt = mix(0.40, 0.12, isBoulder) * (1.0 - isFrond * 0.85) * (1.0 - mossMask * 0.65);
    float wetSpec = pow(max(1e-4, sat(dot(n, hVec))), mix(34.0, 18.0, isBoulder)) * wetTot * specAmt;
    float wetRim = pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.2) * wetTot * smoothstep(0.15, 0.85, n.y * 0.5 + 0.5) * mix(0.16, 0.05, isBoulder) * (1.0 - isFrond);
    float frondSSS = isFrond * pow(max(1e-4, sat(dot(ray, sunDir) * 0.5 + 0.5)), 2.2) * blockAO * 0.14 * sb;
    vec3 amb = mix(vec3(0.056, 0.092, 0.078), vec3(0.19, 0.26, 0.18), sat(n.y * 0.5 + 0.5)) * mix(0.55, 1.0, blockAO);
    vec3 sunLit = vec3(1.38, 1.24, 0.80) * ndl * (0.26 + 0.74 * sunPatch) * sb * mix(0.50, 1.0, blockAO);
    return albedo * (amb + sunLit) + vec3(0.32, 0.48, 0.08) * frondSSS + vec3(0.84, 0.92, 0.86) * (wetSpec + wetRim);
}

// Rounded Voronoi submerged river cobbles and gravel visible through clear foreground jade water
vec3 shadeSubmergedRiverbed(vec2 xz, float wDepth, float t, float sb) {
    vec2 g = xz * 3.0;
    vec2 ip = floor(g);
    vec2 fp = fract(g);
    float d1 = 8.0;
    float d2 = 8.0;
    vec2 bestId = vec2(0.0);
    vec2 bestVec = vec2(0.0);
    for (int jy = -1; jy <= 1; jy++) {
        for (int jx = -1; jx <= 1; jx++) {
            vec2 off = vec2(float(jx), float(jy));
            vec2 cell = vec2(ip.x + off.x, wrapMod(ip.y + off.y, 72.0));
            vec2 r = off + 0.14 + 0.72 * hash22(cell) - fp;
            float dd = dot(r, r);
            if (dd < d1) {
                d2 = d1; d1 = dd; bestId = cell; bestVec = r;
            } else if (dd < d2) {
                d2 = dd;
            }
        }
    }
    float hTone = hash21(bestId + vec2(17.0, 29.0));
    float hWarm = hash21(bestId + vec2(43.0, 11.0));
    float stoneRad = 0.38 + 0.22 * hash21(bestId + vec2(5.0, 61.0));
    float pebTex = noise2Z(vec2(xz.x * 12.0, xz.y * 12.0), 288.0);
    float rDist = length(bestVec) + (pebTex - 0.5) * 0.07;
    float rGap = sqrt(d2) - sqrt(d1);
    float cobMask = (1.0 - smoothstep(stoneRad - 0.05, stoneRad + 0.03, rDist)) * smoothstep(0.015, 0.072, rGap);
    float domeH = sqrt(max(0.05, 1.0 - sat(sq(rDist / max(0.10, stoneRad)))));
    vec3 cobN = normalize(vec3(-bestVec.x / max(0.10, stoneRad), domeH * 1.15, -bestVec.y / max(0.10, stoneRad)));
    float lit = 0.36 + 0.68 * sat(dot(cobN, normalize(vec3(-0.34, 0.80, 0.48))));

    vec3 siltCol = mix(vec3(0.016, 0.034, 0.024), vec3(0.052, 0.074, 0.048), pebTex);
    vec3 stoneDark = vec3(0.028, 0.044, 0.034);
    vec3 stoneWarm = vec3(0.155, 0.142, 0.095);
    vec3 stonePale = vec3(0.21, 0.22, 0.17);
    vec3 stoneCol = mix(stoneDark, stoneWarm, hTone);
    stoneCol = mix(stoneCol, stonePale, smoothstep(0.68, 0.94, hWarm) * 0.65) * (0.72 + 0.34 * pebTex) * lit;
    vec3 bed = mix(siltCol, stoneCol, cobMask * 0.92);

    float cA = noise2Z(vec2(xz.x * 4.5 + 0.22 * sin(t), xz.y * 4.5), 108.0);
    float cB = noise2Z(vec2(xz.x * 8.2 - 0.18 * cos(t), xz.y * 8.0), 192.0);
    float caust = 0.84 + 0.58 * pow(max(1e-4, 1.0 - abs(cA - cB)), 3.2) * sb;
    return bed * (0.58 + 0.52 * sb) * caust * exp(-wDepth * 0.55);
}

// Luminous emerald-jade waterfall plunge pool with clear foreground cobbles, mirrored dark canyon walls & splash ripples
vec3 shadeJadeWater(vec3 p, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float emAmt = sat(emerald);
    float casAmt = sat(cascades);
    float sb = 0.55 + 0.65 * sat(sunbeams);

    float bY = bedHeight(p.xz, zScroll);
    float wDepth = max(0.0, -bY);
    float rockProx = mapGorge(vec3(p.x, 0.02, p.z), zScroll).x;

    // Concentric pressure ripples radiating outward from waterfall plunges and boulder contacts
    float bIdxW = floor(pzLin / BAY_Z);
    float bModW = wrapMod(bIdxW, 4.0);
    float h1W = hash21(vec2(bModW * 11.7, 7.3));
    float sideW = (wrapMod(bIdxW, 2.0) < 0.5) ? 1.0 : -1.0;
    float wzPlunge = (bIdxW + 0.52) * BAY_Z;
    float fxPlunge = gorgeCenterX(wzPlunge) + sideW * (2.30 + 0.28 * h1W);
    vec2 toPlunge = vec2(p.x - fxPlunge, pzLin - wzPlunge);
    float dPlunge = length(toPlunge);
    float plungeWave = (sin(dPlunge * 15.0 - t * 4.0) + 0.35 * sin(dPlunge * 30.0 - t * 8.0)) * exp(-dPlunge * 0.68) * casAmt;
    vec2 pDir = toPlunge / max(0.08, dPlunge);
    float boulderWave = (sin(rockProx * 28.0 - t * 3.0) + 0.30 * sin(rockProx * 56.0 - t * 6.0)) * exp(-max(0.0, rockProx) * 3.1);

    float rFlow = sin(p.x * 5.2 + pzLin * (5.0 * TAU / PERIOD_Z) + t * 2.0) * 0.34;
    float rFineA = noise2Z(vec2(p.x * 6.2 + 0.22 * sin(t), pzLin * 6.5), 156.0) - 0.5;
    float rFineB = noise2Z(vec2(p.x * 16.5 - 0.18 * cos(t), pzLin * 16.0), 384.0) - 0.5;
    vec3 wn = normalize(vec3(
        (rFlow * 0.28 + rFineA * 0.62 + rFineB * 0.52) * 0.112 + pDir.x * plungeWave * 0.142 + boulderWave * 0.082,
        1.0,
        (rFlow * 0.35 - rFineA * 0.55 + rFineB * 0.54) * 0.112 + pDir.y * plungeWave * 0.142 + boulderWave * 0.082
    ));

    // Clear shallow foreground river cobbles transitioning into jewel-emerald turquoise plunge lagoon
    vec2 refrBed = vec2(p.x, pzLin) + wn.xz * (0.28 + 0.45 * wDepth);
    vec3 bedCol;
    if (p.z < 10.5) {
        bedCol = shadeSubmergedRiverbed(refrBed, wDepth, t, sb);
    } else {
        float peb = noise2Z(vec2(p.x * 8.5, pzLin * 8.0), 192.0);
        bedCol = mix(vec3(0.022, 0.044, 0.030), vec3(0.095, 0.125, 0.078), peb) * (0.45 + 0.55 * sb);
    }
    vec3 shallowJade = mix(vec3(0.016, 0.19, 0.14), vec3(0.040, 0.36, 0.27), emAmt);
    vec3 deepJade = mix(vec3(0.005, 0.072, 0.076), vec3(0.016, 0.175, 0.160), emAmt);
    float shallowClear = 1.0 - smoothstep(1.8, 10.2, p.z);
    float absorb = 1.0 - exp(-wDepth * mix(3.8 + 3.2 * emAmt, 0.92 + 0.72 * emAmt, shallowClear));
    vec3 waterBody = mix(bedCol * 1.38, mix(shallowJade, deepJade, smoothstep(0.14, 0.48, wDepth)), sat(absorb));

    float sunGlowPool = exp(-sq((p.x - gorgeCenterX(pzLin) - 0.22) * 0.56)) * smoothstep(4.2, 12.0, p.z) * sb;
    waterBody += vec3(0.038, 0.22, 0.165) * sunGlowPool * emAmt * 0.52;

    // Continuous transmittance-weighted reflection integration against mirrored canyon walls (eliminates probe argmax discontinuities)
    vec3 reflDir = reflect(ray, wn);
    reflDir.y = max(0.02, reflDir.y);
    reflDir = normalize(reflDir);
    vec3 reflCol = evalJungleSky(reflDir, sunDir, t) * 0.62;
    float wSum = 0.0;
    float yAcc = 0.0;
    float zAcc = 0.0;
    float transW = 1.0;
    for (int r = 0; r < 6; r++) {
        float rt = 0.55 + float(r) * (0.68 + 0.28 * float(r));
        vec3 rp = p + reflDir * rt;
        float rPz = rp.z + zScroll;
        float rAx = abs(rp.x - gorgeCenterX(rPz));
        float rWallW = 3.22 + 0.52 * smoothstep(0.0, 4.0, rp.y);
        float gap = rWallW - rAx;
        float hFade = 1.0 - smoothstep(2.9, 4.4, rp.y);
        float cov = (1.0 - smoothstep(-0.35, 1.05, gap)) * hFade;
        float w = cov * transW;
        wSum += w;
        yAcc += rp.y * w;
        zAcc += rPz * w;
        transW *= (1.0 - cov * 0.52);
    }
    float wallCover = sat(1.0 - transW);
    if (wallCover > 0.005 && wSum > 1e-4) {
        float wallHitY = yAcc / wSum;
        float wallHitZ = zAcc / wSum;
        float rTex = noise2Z(vec2(wallHitY * 2.4, wallHitZ * 2.0), 48.0);
        float rFern = noise2Z(vec2(wallHitY * 6.5, wallHitZ * 6.0), 144.0);
        vec3 wallReflCol = mix(vec3(0.009, 0.030, 0.014), vec3(0.056, 0.116, 0.036), sat(rTex * 0.65 + rFern * 0.35)) * (0.55 + 0.45 * sb);
        reflCol = mix(reflCol, wallReflCol, wallCover * 0.90);
    }

    float fres = mix(0.08, 0.80, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 3.2));
    vec3 col = mix(waterBody, reflCol, fres);

    vec3 hVec = normalize(sunDir - ray);
    float glint = pow(max(1e-4, sat(dot(wn, hVec))), 72.0) * 0.92 * sb;
    col += vec3(1.02, 0.96, 0.74) * glint;

    // Delicate lacy splash foam rings specifically around waterfall plunges and boulder contacts
    float foamLace = smoothstep(0.46, 0.86, (rFineA + 0.5) * 0.45 + (rFineB + 0.5) * 0.55);
    float plungeFoam = exp(-sq(dPlunge * 1.65)) * foamLace * casAmt;
    float edgeFoam = (1.0 - smoothstep(0.01, 0.16, rockProx)) * foamLace;
    float ringCrest = smoothstep(0.72, 0.96, plungeWave) * exp(-dPlunge * 0.82) * 0.34;
    float foamMask = sat(max(max(plungeFoam * 0.68, edgeFoam * 0.54), ringCrest));
    col = mix(col, vec3(0.74, 0.84, 0.82), foamMask * 0.52);
    return col;
}

// Falling lacy multi-rate downward waterfalls anchored to projecting spouts, splash plumes, and diagonal sunbeams
vec3 compositeWaterfalls(vec3 eye, vec3 ray, vec3 bgCol, float depth, float zScroll, float t, vec3 sunDir) {
    float casAmt = sat(cascades);
    float mistAmt = sat(mist);
    float sb = sat(sunbeams);
    if (ray.z <= 0.10) { return bgCol; }

    vec3 accCol = vec3(0.0);
    float trans = 1.0;
    float tFrac = fract(time);

    // Stepped cascading white lacy waterfalls descending continuously every BAY_Z from projecting cliff spouts
    if (casAmt > 0.02) {
        float k0 = floor((eye.z + zScroll) / BAY_Z);
        for (int k = 0; k < 5; k++) {
            float idx = k0 + float(k);
            float bMod = wrapMod(idx, 4.0);
            float h1 = hash21(vec2(bMod * 11.7, 7.3));
            float side = (wrapMod(idx, 2.0) < 0.5) ? 1.0 : -1.0;
            float wz = (idx + 0.52) * BAY_Z - zScroll;
            float wt = (wz - eye.z) / ray.z;
            if (wt <= 1.6 || wt >= depth + 0.5 || wt > 32.0) { continue; }
            vec3 wp = eye + ray * wt;
            if (wp.y < -0.15 || wp.y > 4.2) { continue; }
            float cx = gorgeCenterX(wz + zScroll);
            float fallX = cx + side * (2.68 + 0.24 * h1);
            float fallW = 0.17 + 0.11 * h1 + (1.0 - sat(wp.y / 3.8)) * 0.18;
            float lx = (wp.x - fallX) / fallW;
            if (abs(lx) > 2.4) { continue; }

            // Integer-period continuous downward scroll (positive time scroll in Y = strictly downward flow, exact wrap)
            float yFast = wp.y * 2.0 + tFrac * 8.0;
            float yMed = wp.y * 3.5 + tFrac * 14.0;
            float yFine = wp.y * 5.0 + tFrac * 20.0;
            float coreThread = noise2Z(vec2(lx * 6.5 + bMod * 2.3, yFast), 8.0);
            float thinThread = noise2Z(vec2(lx * 15.0 + coreThread * 1.2 - bMod * 1.7, yMed), 14.0);
            float microDrops = noise2Z(vec2(lx * 28.0 + thinThread * 1.5, yFine), 20.0);

            float headCut = 1.0 - smoothstep(3.45, 3.82, wp.y);
            float envW = exp(-sq(lx * 1.55)) * smoothstep(-0.08, 0.24, wp.y) * headCut;
            float ribbons = smoothstep(0.32, 0.78, coreThread * 0.52 + thinThread * 0.48);
            float filaments = pow(max(1e-4, sat(thinThread * 0.55 + microDrops * 0.45)), 2.2) * 1.35;
            float veil = envW * sat(ribbons * 0.72 + filaments * 0.58) * casAmt;

            // Luminous rising splash mist halo right at the plunge base (y ~ 0..1.2)
            float splashEnv = exp(-sq(lx * 0.78)) * exp(-sq((wp.y - 0.32) * 1.35));
            float splashPuff = noise2Z(vec2(wp.x * 2.2 + bMod, wp.y * 2.0 - tFrac * 4.0), 4.0);
            float splash = splashEnv * smoothstep(0.28, 0.78, splashPuff) * (0.35 + 0.65 * mistAmt) * casAmt * 0.48;

            float rangeFade = smoothstep(1.8, 4.2, wt) * (1.0 - smoothstep(22.0, 31.0, wt));
            float depthFade = smoothstep(-0.4, 0.4, depth - wt);
            float aVeil = sat((veil * 0.66 + splash * 0.72) * rangeFade * depthFade);
            if (aVeil > 0.015) {
                vec3 veilCol = mix(vec3(0.42, 0.54, 0.54), vec3(0.84, 0.86, 0.82), sat(filaments * 0.62 + sb * 0.32));
                accCol += veilCol * aVeil * trans;
                trans *= (1.0 - aVeil);
            }
        }
    }

    vec3 outCol = bgCol * trans + accCol;

    // Smoothly station-feathered diagonal morning jungle sunbeams streaming from upper-left canopy break
    if (sb > 0.02) {
        vec3 beamAcc = vec3(0.0);
        float sStep = 4.8;
        float uOrig = (eye.z + zScroll) / sStep;
        float k0 = floor(uOrig);
        float kFrac = fract(uOrig);
        for (int k = 1; k <= 5; k++) {
            float idx = k0 + float(k);
            float bMod = wrapMod(idx, 5.0);
            float sz = idx * sStep - zScroll;
            float st = (sz - eye.z) / ray.z;
            if (st <= 2.2 || st >= depth || st > 28.0) { continue; }
            vec3 sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 4.9) { continue; }
            float stationFade = (k == 1) ? (1.0 - kFrac) : ((k == 5) ? kFrac : 1.0);
            float cx = gorgeCenterX(sz + zScroll);
            float beamX = cx - 0.95 + (4.6 - sp.y) * 0.56 + 0.28 * sin(bMod * 1.9);
            float dxB = sp.x - beamX;
            float env = exp(-sq(dxB * 0.78)) * smoothstep(0.0, 0.75, sp.y) * (1.0 - smoothstep(3.6, 4.85, sp.y));
            float rayA = smoothstep(0.18, 0.88, 0.5 + 0.5 * sin(dxB * 5.8 + 0.22 * sin(t + bMod * 1.4)));
            float rayB = smoothstep(0.28, 0.92, 0.5 + 0.5 * sin(dxB * 11.4 - 0.18 * cos(t - bMod * 1.1) + 1.3));
            float rays = 0.24 + 0.56 * rayA + 0.42 * rayB;
            float rangeFade = smoothstep(2.4, 6.2, st) * (1.0 - smoothstep(18.5, 27.5, st)) * stationFade;
            beamAcc += vec3(1.04, 0.95, 0.62) * env * rays * rangeFade * 0.155;
        }
        outCol += beamAcc * sb;
    }

    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.15 + 0.10 * sin(t);
    float eyeX = gorgeCenterX(zScroll) + swayX;
    float eyeY = 1.18 + 0.025 * cos(2.0 * t);
    vec3 eye = vec3(eyeX, eyeY, 0.0);
    vec3 lookAt = vec3(gorgeCenterX(zScroll + 12.0) + swayX * 0.22, 1.38, 12.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.86 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(-0.34, 0.72, 0.60));

    float maxDist = 40.0;
    vec3 col = vec3(0.0);
    float bestT = maxDist;

    float waterT = maxDist;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    float tm = 0.24;
    float prevT = tm;
    bool hitRock = false;
    vec3 hp = eye;
    float matId = 1.0;
    float rockMax = 36.0;
    for (int i = 0; i < 40; i++) {
        if (tm >= rockMax) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 6.2 && ray.y > 0.0) { break; }
        vec2 m = mapGorge(p, zScroll);
        float eps = 0.012 + 0.0014 * tm;
        if (m.x < eps) {
            float lo = prevT;
            float hi = tm;
            for (int b = 0; b < 2; b++) {
                float mid = 0.5 * (lo + hi);
                if (mapGorge(eye + ray * mid, zScroll).x < 0.012 + 0.0014 * mid) { hi = mid; } else { lo = mid; }
            }
            hp = eye + ray * hi;
            matId = mapGorge(hp, zScroll).y;
            bestT = hi;
            hitRock = true;
            break;
        }
        prevT = tm;
        tm += max(0.036 + 0.015 * tm, m.x * 0.82);
    }

    bool hitSurface = false;
    if (waterT < bestT && waterT < maxDist - 0.5) {
        bestT = waterT;
        hitSurface = true;
        col = shadeJadeWater(eye + ray * waterT, ray, zScroll, t, sunDir);
    } else if (hitRock) {
        hitSurface = true;
        float e = 0.020;
        float d0 = mapGorge(hp, zScroll).x;
        vec3 n = normalize(vec3(
            mapGorge(hp + vec3(e, 0.0, 0.0), zScroll).x - d0,
            mapGorge(hp + vec3(0.0, e, 0.0), zScroll).x - d0,
            mapGorge(hp + vec3(0.0, 0.0, e), zScroll).x - d0
        ) + vec3(1e-6));
        col = shadeGorgeRock(hp, n, matId, ray, zScroll, sunDir);
    } else {
        col = evalJungleSky(ray, sunDir, t);
    }

    if (hitSurface) {
        float mistAmt = sat(mist);
        float fog = 1.0 - exp(-max(0.0, bestT - 6.5) * (0.020 + 0.028 * mistAmt));
        float farFade = smoothstep(22.0, 34.0, bestT);
        vec3 gorgeMist = mix(vec3(0.16, 0.24, 0.20), vec3(0.54, 0.62, 0.50), sat(sunbeams * 0.65 + 0.25));
        col = mix(col, gorgeMist, sat(fog * 0.56));
        if (farFade > 0.005) {
            vec3 skyCol = evalJungleSky(ray, sunDir, t);
            col = mix(col, skyCol, farFade);
        }
    }

    col = compositeWaterfalls(eye, ray, col, bestT, zScroll, t, sunDir);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

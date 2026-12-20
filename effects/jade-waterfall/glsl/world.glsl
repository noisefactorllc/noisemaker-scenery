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

    // Bright golden-chartreuse jungle canopy break centered slightly left-of-center overhead
    vec3 skyWarm = vec3(0.86, 0.84, 0.64) * sb;
    vec3 skyPale = vec3(0.46, 0.64, 0.62);
    vec3 sky = mix(skyWarm, skyPale, smoothstep(0.10, 0.62, up));
    sky += vec3(0.82, 0.76, 0.46) * pow(max(1e-4, sunDot), 10.0) * 0.42 * sb;

    // Distant steep mossy gorge headwall rising at the far end of the emerald lagoon
    float cliffLine = 0.28 + 0.18 * smoothstep(0.08, 0.52, abs(az + 0.04)) + 0.04 * fbm4(vec2(az * 14.0, 2.3));
    if (rd.y < cliffLine) {
        float aaC = 1.0 - smoothstep(cliffLine - 0.004, cliffLine, rd.y);
        float cTex = fbm4(vec2(az * 24.0, rd.y * 28.0));
        float strata = 0.5 + 0.5 * sin(rd.y * 74.0 + cTex * 4.5);
        vec3 rockDark = vec3(0.032, 0.052, 0.036);
        vec3 mossMid = vec3(0.095, 0.19, 0.055);
        vec3 cliffCol = mix(rockDark, mossMid, sat(cTex * 0.62 + strata * 0.38));

        // Distant twin bridal-veil waterfalls cascading down the headwall into sunlit mist
        float wf1 = exp(-sq((az + 0.03) * 30.0)) * smoothstep(0.0, 0.03, rd.y) * (1.0 - smoothstep(0.22, 0.27, rd.y));
        float wf2 = exp(-sq((az - 0.14) * 26.0)) * smoothstep(0.0, 0.03, rd.y) * (1.0 - smoothstep(0.27, 0.33, rd.y));
        float flowTex = fbm4(vec2(az * 72.0, rd.y * 28.0 + 0.42 * sin(t) + 0.28 * cos(2.0 * t)));
        float wfMask = sat((wf1 + wf2 * 0.92) * (0.45 + 0.55 * flowTex) * (0.35 + 0.85 * casAmt));
        vec3 wfCol = mix(vec3(0.56, 0.68, 0.68), vec3(0.92, 0.92, 0.86), sat(flowTex * 0.6 + sb * 0.4));
        cliffCol = mix(cliffCol, wfCol, wfMask * 0.92);

        float gorgeMist = exp(-sq(max(0.0, rd.y) * 14.0)) * (0.45 + 0.55 * sat(mist));
        cliffCol = mix(cliffCol, vec3(0.58, 0.66, 0.56) * sb, sat(gorgeMist * 0.64));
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

    // Steep tiered limestone gorge walls with stepped mossy rock shelves & projecting waterfall spout ledges
    float wallW = 2.68 + 0.36 * smoothstep(0.0, 3.8, p.y) + 0.32 * sin(pzLin * (3.0 * TAU / PERIOD_Z) + (dx > 0.0 ? 0.8 : -0.4));
    float fallSide = (wrapMod(floor(pzLin / BAY_Z), 2.0) < 0.5) ? 1.0 : -1.0;
    float spoutMatch = (dx * fallSide > 0.0) ? 1.0 : 0.0;
    float spoutLip = spoutMatch * exp(-sq((bz - 0.12) * 1.35)) * exp(-sq((p.y - 3.72) * 2.1)) * 0.56;
    float wallGap = wallW - spoutLip - ax;
    float dCliff = (wallGap - 0.55) * 0.74;
    if (wallGap < 1.35) {
        float strata = sin(p.y * 3.8 + 0.35 * sin(pzLin * (TAU / 8.0))) * 0.22;
        float ySt = (p.y + 0.4) * 1.25; float tierStep = (floor(ySt) + smoothstep(0.14, 0.86, fract(ySt)) - 0.5) * 0.28;
        float crag = (fbm3Z(vec2((ax - p.y * 0.45) * 0.82, pzLin * 0.75), 18.0) - 0.5) * 0.68;
        dCliff = (wallGap + strata * 0.48 + tierStep * 0.28 + crag) * 0.74;
    }
    if (dCliff < best.x) { best = vec2(dCliff, 1.0); }

    // Cliff-anchored overhanging tropical rainforest canopy & sculpted mid-wall hanging fern sprays
    float dRimBound = max((wallW - 0.95) - ax, 3.55 - p.y);
    if (dRimBound < 0.60) {
        float crownLobe = (fbm3Z(vec2((ax - p.y * 0.55) * 1.85, pzLin * 1.5), 36.0) - 0.46) * 0.88;
        float leafFrond = (1.0 - abs(noise2Z(vec2(ax * 6.5 + p.y * 5.2, pzLin * 6.0), 144.0) * 2.0 - 1.0) - 0.5) * 0.34;
        float rimOverhang = smoothstep(3.60, 5.20, p.y) * (0.58 + 0.42 * sin(pzLin * (4.0 * TAU / PERIOD_Z) + (dx > 0.0 ? 1.1 : -0.7)));
        float dCanopy = (((wallW + 0.18 - rimOverhang * 1.12) - ax) + crownLobe + leafFrond) * 0.58;
        dCanopy = max(dCanopy, (3.72 - p.y) + crownLobe * 0.62);
        if (dCanopy < best.x) { best = vec2(dCanopy, 3.0); }
    } else if (dRimBound < best.x) {
        best = vec2(dRimBound, 3.0);
    }

    // Protruding 3D cliff-rooted overhanging fern frond sprays cascading delicately off wet limestone ledges
    float dFernBand = max((wallW - 0.58) - ax, max(1.00 - p.y, p.y - 3.65));
    if (dFernBand < 0.22) {
        float fStep = 2.4;
        float fIdx = floor(pzLin / fStep);
        float fMod = wrapMod(fIdx, 10.0);
        float fz = wrapMod(pzLin, fStep) - 0.5 * fStep;
        float fSide = (dx >= 0.0) ? 1.0 : -1.0;
        float fh1 = hash21(vec2(fMod * 9.3 + fSide * 4.7, 13.1));
        float fh2 = hash21(vec2(fMod * 15.7 - fSide * 6.1, 21.7));
        float fy0 = 1.35 + 1.95 * fh1;
        float fz0 = (fh2 - 0.5) * 0.95;
        float fx0 = wallW + 0.32;
        float outDist = max(0.0, fx0 - ax);
        float span = 0.72 + 0.28 * fh2;
        float archY = fy0 + 0.16 * outDist - 0.42 * sq(outDist);
        float bladeY = p.y - archY;
        float bladeZ = fz - fz0;
        float wTaper = (0.30 + 0.14 * fh1) * (1.0 - smoothstep(0.35 * span, span, outDist));
        float notch = 0.036 * sin(outDist * 26.0 + fh1 * 6.0) * cos(bladeZ * 18.0);
        float dLeaf = max(abs(bladeY) - (0.056 + 0.025 * (1.0 - sat(outDist / span))), abs(bladeZ) - wTaper) + notch;
        dLeaf = max(dLeaf, max(ax - (fx0 + 0.12), (fx0 - span) - ax));
        float dFern = dLeaf * 0.76;
        if (dFern < best.x) { best = vec2(dFern, 3.0); }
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

    vec3 limeDark = vec3(0.036, 0.044, 0.038);
    vec3 limeWarm = vec3(0.22, 0.20, 0.155);
    vec3 limestone = mix(limeDark, limeWarm, sat(tex * 0.46 + fine * 0.34 + micro * 0.20));
    limestone *= blockAO;
    limestone = mix(limestone, limestone * 0.50, wetBand);

    // Rich dark-velvet emerald moss pillows hugging karst ledges
    float mossUp = smoothstep(0.18, 0.72, n.y + (tex - 0.45) * 0.44 + (1.0 - bedJoint) * 0.22);
    float mossHeight = smoothstep(0.08, 0.40, p.y);
    float mossMask = sat(mossUp * mossHeight * (0.38 + 0.62 * fine) * sat(moss) * 1.25);
    vec3 mossCol = mix(vec3(0.016, 0.064, 0.012), vec3(0.14, 0.25, 0.032), sat(fine * 0.54 + micro * 0.46)) * mAmt;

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
        vec3 frondTip = vec3(0.22, 0.36, 0.048) * sb;
        albedo = mix(frondVoid, frondMid, leafPocket);
        albedo = mix(albedo, frondTip, smoothstep(0.64, 0.90, leafA * 0.42 + leafB * 0.58) * (0.40 + 0.60 * sat(nIn.y * 0.5 + 0.5))) * mAmt;
        n = normalize(nIn + vec3((leafB - 0.5) * 0.62, (leafA - 0.5) * 0.48, (leafB - 0.5) * 0.58));
        blockAO = mix(0.28, 1.0, leafPocket);
    } else if (matId < 1.5) {
        albedo = mix(albedo, fernCol, fernZone * 0.82);
        n = normalize(n + vec3((fernBlade - 0.35) * 0.32, (fernFrond - 0.5) * 0.28, (fLeaf - 0.5) * 0.28) * fernZone);
        blockAO *= (1.0 - fernZone * 0.22 * (1.0 - fernBlade));
    } else {
        // Matte granular basalt river boulders with quartz mineral flecks
        float fleck = smoothstep(0.83, 0.96, noise2Z(vec2(p.x * 28.0 + p.y * 19.0, pzLin * 26.0), 624.0));
        albedo = mix(albedo, vec3(0.46, 0.47, 0.42), fleck * 0.52 * (1.0 - mossMask * 0.7));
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

// Luminous emerald-jade waterfall plunge pool with mirrored dark canyon walls & concentric splash ripples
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
    float fxPlunge = gorgeCenterX(wzPlunge) + sideW * (2.05 + 0.30 * h1W);
    vec2 toPlunge = vec2(p.x - fxPlunge, pzLin - wzPlunge);
    float dPlunge = length(toPlunge);
    float plungeWave = (sin(dPlunge * 15.0 - t * 4.0) + 0.35 * sin(dPlunge * 30.0 - t * 8.0)) * exp(-dPlunge * 0.68) * casAmt;
    vec2 pDir = toPlunge / max(0.08, dPlunge);
    float boulderWave = (sin(rockProx * 28.0 - t * 3.0) + 0.30 * sin(rockProx * 56.0 - t * 6.0)) * exp(-max(0.0, rockProx) * 3.1);

    float rFlow = sin(p.x * 5.2 + pzLin * (5.0 * TAU / PERIOD_Z) + t * 2.0) * 0.34;
    float rFineA = noise2Z(vec2(p.x * 6.2 + 0.22 * sin(t), pzLin * 6.5), 156.0) - 0.5;
    float rFineB = noise2Z(vec2(p.x * 16.5 - 0.18 * cos(t), pzLin * 16.0), 384.0) - 0.5;
    vec3 wn = normalize(vec3(
        (rFlow * 0.28 + rFineA * 0.62 + rFineB * 0.52) * 0.118 + pDir.x * plungeWave * 0.148 + boulderWave * 0.082,
        1.0,
        (rFlow * 0.35 - rFineA * 0.55 + rFineB * 0.54) * 0.118 + pDir.y * plungeWave * 0.148 + boulderWave * 0.082
    ));

    // Rich glassy emerald-jade plunge pool with clear dark canyon reflections
    float peb = noise2Z(vec2(p.x * 8.5, pzLin * 8.0), 192.0);
    vec3 bedCol = mix(vec3(0.022, 0.044, 0.030), vec3(0.095, 0.125, 0.078), peb) * (0.45 + 0.55 * sb);
    vec3 shallowJade = mix(vec3(0.018, 0.19, 0.14), vec3(0.036, 0.34, 0.24), emAmt);
    vec3 deepJade = mix(vec3(0.005, 0.058, 0.062), vec3(0.012, 0.145, 0.135), emAmt);
    float absorb = 1.0 - exp(-wDepth * (5.2 + 4.2 * emAmt));
    vec3 waterBody = mix(bedCol, mix(shallowJade, deepJade, smoothstep(0.12, 0.46, wDepth)), sat(absorb));

    float sunGlowPool = exp(-sq((p.x - gorgeCenterX(pzLin) - 0.15) * 0.62)) * sb;
    waterBody += vec3(0.026, 0.15, 0.11) * sunGlowPool * emAmt * 0.42;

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
        float rWallW = 2.68 + 0.36 * smoothstep(0.0, 3.8, rp.y);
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
    float foamLace = smoothstep(0.38, 0.82, (rFineA + 0.5) * 0.45 + (rFineB + 0.5) * 0.55);
    float plungeFoam = exp(-sq(dPlunge * 1.45)) * foamLace * casAmt;
    float edgeFoam = (1.0 - smoothstep(0.01, 0.24, rockProx)) * foamLace;
    float ringCrest = smoothstep(0.68, 0.95, plungeWave) * exp(-dPlunge * 0.72) * 0.40;
    float foamMask = sat(max(max(plungeFoam * 0.85, edgeFoam * 0.72), ringCrest));
    col = mix(col, vec3(0.78, 0.88, 0.86), foamMask * 0.76);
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
            float fallX = cx + side * (2.05 + 0.30 * h1);
            float fallW = 0.28 + 0.16 * h1 + (1.0 - sat(wp.y / 3.8)) * 0.26;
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
            float aVeil = sat((veil * 0.90 + splash) * rangeFade * depthFade);
            if (aVeil > 0.015) {
                vec3 veilCol = mix(vec3(0.46, 0.60, 0.60), vec3(0.94, 0.95, 0.90), sat(filaments * 0.65 + sb * 0.35));
                accCol += veilCol * aVeil * trans;
                trans *= (1.0 - aVeil);
            }
        }
    }

    vec3 outCol = bgCol * trans + accCol;

    // Diagonal golden morning jungle sunbeams slanting down-right from upper-left canopy break
    if (sb > 0.02) {
        vec3 beamAcc = vec3(0.0);
        float sStep = 6.0;
        float k0 = floor((eye.z + zScroll) / sStep);
        for (int k = 0; k < 4; k++) {
            float idx = k0 + float(k);
            float bMod = wrapMod(idx, 4.0);
            float sz = (idx + 0.45) * sStep - zScroll;
            float st = (sz - eye.z) / ray.z;
            if (st <= 2.2 || st >= depth || st > 28.0) { continue; }
            vec3 sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 4.8) { continue; }
            float cx = gorgeCenterX(sz + zScroll);
            float beamX = cx - 0.85 + (4.5 - sp.y) * 0.55 + 0.35 * sin(bMod * 2.2);
            float env = exp(-sq((sp.x - beamX) * 0.95)) * smoothstep(0.0, 0.85, sp.y) * (1.0 - smoothstep(3.4, 4.7, sp.y));
            float rays = 0.45 + 0.55 * sin((sp.x - beamX) * 5.2 + 0.25 * sin(t + bMod * 1.5));
            float rangeFade = smoothstep(2.4, 6.0, st) * (1.0 - smoothstep(18.0, 27.0, st));
            beamAcc += vec3(1.02, 0.92, 0.56) * env * rays * rangeFade * 0.14;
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
    vec3 ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(-0.34, 0.72, 0.60));

    float maxDist = 42.0;
    vec3 skyCol = evalJungleSky(ray, sunDir, t);
    vec3 col = skyCol;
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
    float rockMax = min(maxDist - 1.0, 38.0);
    for (int i = 0; i < 50; i++) {
        if (tm >= rockMax) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 6.2 && ray.y > 0.0) { break; }
        vec2 m = mapGorge(p, zScroll);
        float eps = 0.012 + 0.0012 * tm;
        if (m.x < eps) {
            float lo = prevT;
            float hi = tm;
            for (int b = 0; b < 2; b++) {
                float mid = 0.5 * (lo + hi);
                if (mapGorge(eye + ray * mid, zScroll).x < 0.012 + 0.0012 * mid) { hi = mid; } else { lo = mid; }
            }
            hp = eye + ray * hi;
            matId = mapGorge(hp, zScroll).y;
            bestT = hi;
            hitRock = true;
            break;
        }
        prevT = tm;
        tm += max(0.028 + 0.010 * tm, m.x * 0.78);
    }

    if (waterT < bestT && waterT < maxDist - 1.0) {
        bestT = waterT;
        col = shadeJadeWater(eye + ray * waterT, ray, zScroll, t, sunDir);
    } else if (hitRock) {
        float e = 0.020;
        float d0 = mapGorge(hp, zScroll).x;
        vec3 n = normalize(vec3(
            mapGorge(hp + vec3(e, 0.0, 0.0), zScroll).x - d0,
            mapGorge(hp + vec3(0.0, e, 0.0), zScroll).x - d0,
            mapGorge(hp + vec3(0.0, 0.0, e), zScroll).x - d0
        ) + vec3(1e-6));
        col = shadeGorgeRock(hp, n, matId, ray, zScroll, sunDir);
    }

    if (bestT < maxDist - 1.2) {
        float mistAmt = sat(mist);
        float fog = 1.0 - exp(-max(0.0, bestT - 6.5) * (0.020 + 0.028 * mistAmt));
        float farFade = smoothstep(24.0, 38.0, bestT);
        vec3 gorgeMist = mix(vec3(0.16, 0.24, 0.20), vec3(0.54, 0.62, 0.50), sat(sunbeams * 0.65 + 0.25));
        col = mix(col, gorgeMist, sat(fog * 0.58));
        col = mix(col, skyCol, farFade);
    }

    col = compositeWaterfalls(eye, ray, col, bestT, zScroll, t, sunDir);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

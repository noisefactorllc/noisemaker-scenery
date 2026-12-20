#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float drift;
uniform float altitude;
uniform float sunbeam;
uniform float clarity;
uniform float caustics;
uniform float ripples;
uniform float foliage;
uniform float mist;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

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

// Sharp animated Voronoi-style underwater caustic lattice
float evalCausticWeb(vec2 p, float t) {
    vec2 a1 = vec2(0.45 * cos(t), 0.45 * sin(t));
    vec2 a2 = vec2(-0.38 * sin(t), 0.42 * cos(t));
    float n1 = noise2(p * 1.95 + a1);
    float n2 = noise2(p * 2.65 + a2 + vec2(n1 * 1.45, -n1 * 1.15));
    float ridge1 = pow(1.0 - sat(abs(n1 - 0.5) * 2.2), 4.2);
    float ridge2 = pow(1.0 - sat(abs(n2 - 0.5) * 2.2), 4.8);
    return sat(ridge1 * 0.62 + ridge2 * 0.88);
}

// Sunlit tropical Yucatan jungle canopy opening overhead
vec3 evalJungleSkylight(vec3 rd, float t) {
    float fBoost = 0.55 + 0.85 * sat(foliage);
    float sBoost = 0.55 + 0.85 * sat(sunbeam);
    vec2 skyUV = rd.xz / max(0.22, rd.y);
    float sway = 0.065 * sin(t + skyUV.x * 0.9);

    // Bright white-gold tropical midday zenith sun breaking through the center opening.
    float sunRad = length(skyUV - vec2(0.04, 0.24));
    vec3 skyCol = mix(vec3(0.76, 0.96, 1.02), vec3(2.45, 2.55, 2.30), exp(-sunRad * 1.55)) * sBoost;

    // Arching dark jungle tree boughs & dense backlit emerald-lime tropical foliage framing the rim.
    float bough1 = exp(-sq((skyUV.x - 0.34 + 0.14 * sin(skyUV.y * 3.5)) * 11.0));
    float bough2 = exp(-sq((skyUV.x + 0.38 - 0.12 * cos(skyUV.y * 3.2)) * 12.0));
    float leafMacro = fbm4(skyUV * 2.9 + vec2(sway, 0.0));
    float leafFine = fbm4(skyUV * 9.5 - vec2(sway * 1.5, leafMacro * 1.3));
    float leafStip = noise2(skyUV * 26.0 + vec2(leafFine * 2.2, -leafMacro * 1.8));
    float canopyEdge = smoothstep(0.16, 0.72, sunRad + (leafMacro - 0.48) * 0.68);
    float foliageMask = sat(canopyEdge * smoothstep(0.22, 0.70, leafFine * 0.70 + leafStip * 0.42) + (bough1 + bough2) * 0.75 * smoothstep(0.18, 0.55, sunRad));

    vec3 darkTrunk = vec3(0.020, 0.046, 0.014) * fBoost;
    vec3 midCanopy = vec3(0.085, 0.22, 0.045) * fBoost;
    vec3 backlitLime = vec3(0.42, 0.68, 0.15) * fBoost * sBoost;
    vec3 leafCol = mix(darkTrunk, midCanopy, sat(leafStip * 0.7 + 0.25));
    leafCol = mix(leafCol, backlitLime, sat(pow(1.0 - sat(sunRad * 1.15), 1.5) * (0.45 + 0.55 * leafFine)));
    leafCol = mix(leafCol, vec3(0.025, 0.022, 0.016), sat((bough1 + bough2) * 0.85));

    return mix(skyCol, leafCol, sat(foliageMask * 0.94));
}

// Rugged Fractured Karst Limestone Cenote Cavern, Thick Overhanging Rim, Clustered Stalactites & Stepped Left Ledge
// Pure analytic + trig rock architecture
float mapCenote(vec3 p) {
    vec3 q = p - vec3(0.0, 2.0, 1.3);
    float ang = atan(q.z, q.x);

    // Multi-scale irregular fractured karst limestone dome & stepped cliff strata
    float ribMacro = 0.65 * sin(ang * 3.0 + 0.4) + 0.42 * cos(ang * 5.0 - 0.8 + p.y * 0.25)
                   + 0.26 * sin(ang * 9.0 + p.y * 0.55);
    float ledgeStep = 0.24 * sin(p.y * 1.9 + 1.1 * sin(ang * 4.0))
                    + 0.14 * cos(p.y * 4.7 + 1.4 * cos(ang * 6.0 - p.y * 0.4))
                    + 0.08 * sin(p.x * 2.1 + p.z * 1.8) * cos(p.y * 3.2 - p.x * 1.3);

    float domeR = 11.4 + ribMacro + ledgeStep;
    float domeH = 6.75 + 0.42 * sin(ang * 3.0 - 0.6) + 0.22 * cos(ang * 7.0 + 0.5);
    vec3 el = vec3(q.x / domeR, max(0.0, q.y) / domeH, q.z / (domeR * 0.95));
    // Solid enclosed vertical karst cliff below y = 2 so no sky leaks behind rock walls.
    float rWall = length(vec2(q.x / domeR, q.z / (domeR * 0.95)));
    float dShell = (q.y >= 0.0) ? ((1.0 - length(el)) * 6.2) : ((1.0 - rWall) * 6.2);

    // Organic craggy overhanging karst sinkhole skylight carved cleanly with thick beveled rocky rim.
    vec2 holeP = p.xz - vec2(0.05, 1.85);
    float hAng = atan(holeP.y, holeP.x);
    float holeR = 3.95 + 0.68 * sin(hAng * 3.0 + 0.6) + 0.44 * cos(hAng * 5.0 - 1.1) + 0.22 * sin(hAng * 8.0 + 0.3);
    // Funnel widens slightly at the top for thick rugged rock rim overhang
    float funnelR = holeR + 0.28 * sat((p.y - 4.6) / 2.6) - 0.16 * sin(p.y * 2.8 + hAng * 4.0);
    float dHole = smax(length(holeP) - funnelR, 4.35 - p.y, 0.55);
    float dCavern = smax(dShell, -dHole, 0.72);

    // Clustered jagged karst stalactites fused strictly onto solid thick ceiling overhang
    float rimDist = length(holeP) - holeR;
    if (p.y > 4.6 && rimDist > 0.92 && rimDist < 3.4) {
        float rimBand = smoothstep(0.92, 1.78, rimDist) * (1.0 - smoothstep(2.05, 3.3, rimDist));
        float fang1 = max(0.0, sin(hAng * 14.0 + 0.6) * cos(rimDist * 3.0 + 0.4) - 0.24);
        float fang2 = max(0.0, sin(hAng * 23.0 - 1.2) * sin(rimDist * 4.8 - 0.8) - 0.32);
        float stalDrop = (fang1 * 0.95 + fang2 * 0.52) * rimBand * smoothstep(4.7, 6.2, p.y);
        dCavern -= stalDrop * 0.34;
    }

    // Craggy vertical flowstone drapery buttresses clinging to left & right cavern walls.
    float wallProx = smoothstep(5.5, 9.5, length(q.xz));
    if (wallProx > 0.05 && p.y > 0.2 && p.y < 5.8) {
        float drape = max(0.0, sin(ang * 16.0 + 0.3 * sin(p.y * 1.6)) * cos(ang * 7.0 - 0.9) - 0.28);
        dCavern -= drape * 0.46 * wallProx * smoothstep(0.2, 2.2, p.y) * (1.0 - smoothstep(4.6, 5.8, p.y));
    }

    // Stepped flat-topped mossy Yucatan limestone shoreline ledges and craggy boulders on the bottom-left foreground.
    if (p.x < -1.5 && p.y < 1.8 && p.z < 0.4) {
        float rockCrag = 0.11 * sin(p.x * 4.4 + p.z * 3.6) + 0.065 * cos(p.x * 9.2 - p.z * 7.8)
                       + 0.042 * (abs(sin(p.x * 6.5 - p.z * 5.2 + p.y * 4.0)) - 0.5)
                       + 0.038 * sin(p.y * 9.5 + p.x * 3.0);
        vec3 b1 = abs(p - vec3(-5.95, 0.18, -3.25)) - vec3(2.35, 0.44, 2.15);
        float dShelf1 = length(max(b1, vec3(0.0))) + min(max(b1.x, max(b1.y, b1.z)), 0.0) - 0.10 + rockCrag;
        vec3 b2 = abs(p - vec3(-3.92, -0.02, -1.68)) - vec3(1.18, 0.22, 1.08);
        float dShelf2 = length(max(b2, vec3(0.0))) + min(max(b2.x, max(b2.y, b2.z)), 0.0) - 0.08 + rockCrag * 0.85;
        vec3 b3 = abs(p - vec3(-4.72, 0.52, -2.52)) - vec3(0.84, 0.24, 0.76);
        float dShelf3 = length(max(b3, vec3(0.0))) + min(max(b3.x, max(b3.y, b3.z)), 0.0) - 0.08 + rockCrag * 0.90;
        vec3 b4 = abs(p - vec3(-3.18, 0.10, -2.55)) - vec3(0.56, 0.16, 0.52);
        float dShelf4 = length(max(b4, vec3(0.0))) + min(max(b4.x, max(b4.y, b4.z)), 0.0) - 0.06 + rockCrag * 0.75;
        float dBank = smin(smin(dShelf1, dShelf2, 0.14), smin(dShelf3, dShelf4, 0.12), 0.16);
        dCavern = smin(dCavern, dBank, 0.28);
    }

    return dCavern;
}

// Continuous hanging aerial liana roots anchored behind the karst rim with draped fern fronds.
bool traceLianaRoots(vec3 eye, vec3 ray, float tMax, float t, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    float fBoost = 0.55 + 0.85 * sat(foliage);
    float sBoost = 0.55 + 0.85 * sat(sunbeam);
    bool hit = false;

    for (int i = 0; i < 16; i++) {
        float fi = float(i);
        float h1 = hash21(vec2(fi * 7.3 + 2.1, 13.7));
        float h2 = hash21(vec2(fi * 11.9 + 5.4, 29.3));
        float h3 = hash21(vec2(fi * 17.1 + 9.2, 41.9));

        vec2 rootXZ;
        float bottomY;
        float rimDirX;
        if (i < 5) {
            rootXZ = vec2(-2.62 + (h1 - 0.5) * 0.82, 0.45 + (h2 - 0.5) * 1.15);
            bottomY = (i < 2) ? 0.06 : (1.15 + 2.15 * h3);
            rimDirX = -1.0;
        } else if (i < 11) {
            rootXZ = vec2(1.92 + (h1 - 0.5) * 0.75, 1.38 + (h2 - 0.5) * 1.05);
            bottomY = (i < 9) ? -0.02 : (0.90 + 1.85 * h3);
            rimDirX = 1.0;
        } else {
            rootXZ = vec2(3.02 + (h1 - 0.5) * 0.65, 0.18 + (h2 - 0.5) * 0.85);
            bottomY = (i < 14) ? -0.02 : (1.15 + 1.65 * h3);
            rimDirX = 1.0;
        }

        float a = dot(ray.xz, ray.xz);
        if (a < 1e-5) { continue; }
        float tHit = -dot(eye.xz - rootXZ, ray.xz) / a;
        if (tHit <= 0.7 || tHit >= outT) { continue; }

        // Newton refinement along gracefully arching aerial roots that flare smoothly into the karst rim overhead.
        vec3 hp0 = eye + ray * tHit;
        float uRim0 = max(0.0, (hp0.y - 3.9) / 2.9);
        float rimArch0 = uRim0 * uRim0 * (1.85 + 0.65 * h3);
        float sway0 = 0.055 * sin(t + fi * 1.45) * sat((7.0 - hp0.y) / 6.4);
        vec2 cPos = rootXZ + vec2(
            sway0 + rimDirX * rimArch0 + 0.11 * sin(hp0.y * 0.62 + fi * 2.1) + 0.042 * cos(hp0.y * 1.45 - fi * 1.3),
            0.08 * cos(hp0.y * 0.58 - fi * 1.7) + rimArch0 * 0.20 * (h2 - 0.4)
        );
        tHit = -dot(eye.xz - cPos, ray.xz) / a;
        if (tHit <= 0.7 || tHit >= outT) { continue; }

        vec3 hp = eye + ray * tHit;
        if (hp.y < bottomY || hp.y > 14.5) { continue; }
        float uRim = max(0.0, (hp.y - 3.9) / 2.9);
        float rimArch = uRim * uRim * (1.85 + 0.65 * h3);
        float sway = 0.055 * sin(t + fi * 1.45) * sat((7.0 - hp.y) / 6.4);
        cPos = rootXZ + vec2(
            sway + rimDirX * rimArch + 0.11 * sin(hp.y * 0.62 + fi * 2.1) + 0.042 * cos(hp.y * 1.45 - fi * 1.3),
            0.08 * cos(hp.y * 0.58 - fi * 1.7) + rimArch * 0.20 * (h2 - 0.4)
        );

        vec2 dVec = hp.xz - cPos;
        float dRoot = length(dVec);
        float thick = (0.017 + 0.023 * h2) * (0.68 + 0.68 * sat((hp.y - 0.6) / 6.4));

        // Feathered asymmetric draping fern fronds clinging along the upper roots (pointed drooping leaflets, no boxy knots).
        float frondZone = smoothstep(3.2, 5.2, hp.y) * (1.0 - smoothstep(7.8, 9.6, hp.y));
        float fSide = (h1 > 0.5) ? 1.0 : -1.0;
        float lat = (dVec.x * fSide + dVec.y * 0.35 * fSide);
        float droopCoord = hp.y + 1.65 * max(0.0, lat) * max(0.0, lat);
        float frondBand = fract(droopCoord * 1.35 + h3 * 5.0);
        float frondPresence = step(0.45, hash21(vec2(floor(droopCoord * 1.35 + h3 * 5.0), fi * 9.0 + 3.0))) * frondZone;
        float frondLen = (0.14 + 0.18 * h3) * smoothstep(0.05, 0.35, frondBand) * (1.0 - smoothstep(0.42, 0.92, frondBand));
        float pinnae = 0.55 + 0.45 * sin(lat * 68.0 - hp.y * 22.0);
        float inFrond = frondPresence * step(0.0, lat) * step(lat, frondLen * pinnae) * step(abs(dVec.y), 0.065);

        bool hitStalk = (dRoot < thick);
        bool hitLeaf = (inFrond > 0.5);
        if (hitStalk || hitLeaf) {
            float barkGrain = noise2(vec2(fi * 5.0, hp.y * 12.0));
            vec3 col;
            if (hitStalk) {
                float rim = smoothstep(0.35, 1.0, dRoot / max(0.004, thick));
                vec3 bark = mix(vec3(0.020, 0.015, 0.010), vec3(0.084, 0.062, 0.036), barkGrain * 0.65 + 0.35 * sat(hp.y / 7.2));
                float beamTouch = exp(-length(hp.xz - vec2(0.05, 1.45)) * 0.32);
                vec3 rimLit = mix(vec3(0.14, 0.32, 0.24), vec3(0.56, 0.60, 0.26), sat(hp.y / 6.5)) * rim * (0.35 + 0.65 * beamTouch) * sBoost;
                col = bark + rimLit * 0.52;
            } else {
                float tipFade = sat(lat / max(0.04, frondLen));
                vec3 darkFern = vec3(0.022, 0.072, 0.014) * fBoost;
                vec3 backlitFern = vec3(0.18, 0.38, 0.065) * fBoost * sBoost;
                col = mix(darkFern, backlitFern, sat(0.28 + 0.58 * tipFade + 0.24 * pinnae));
            }
            outT = tHit;
            outCol = col;
            hit = true;
        }
    }
    return hit;
}

// Shade Fractured Yucatan Karst Limestone Cavern, Mossy Ledges & Shimmering Turquoise Water-Bounce
vec3 shadeKarst(vec3 p, vec3 nIn, vec3 ray, float t, bool isRefl) {
    float sBoost = 0.55 + 0.85 * sat(sunbeam);
    float fBoost = 0.55 + 0.85 * sat(foliage);
    float cBoost = 0.45 + 0.90 * sat(caustics);

    float ang = atan(p.z - 1.3, p.x);
    vec2 wallUV = vec2(ang * 5.8, p.y * 1.85);
    vec2 topUV = p.xz * 0.72;
    float roofMix = smoothstep(0.30, 0.78, abs(nIn.y));

    // Clean unwarped warm Yucatan travertine karst strata + fractured limestone blocks
    float macroStrat = isRefl ? noise2(vec2(ang * 4.5, p.y * 3.2)) : fbm4(vec2(ang * 5.0, p.y * 3.4));
    float vertFissure = isRefl ? 0.5 : fbm4(vec2(ang * 14.0, p.y * 1.1));
    float fineGrain = isRefl ? 0.5 : noise2(mix(wallUV * 12.0, topUV * 16.0, roofMix));
    float microPore = isRefl ? 0.5 : noise2(mix(wallUV * 32.0, topUV * 42.0, roofMix));
    float isShore = (1.0 - smoothstep(0.0, 2.4, p.y)) * (1.0 - smoothstep(-3.4, -1.5, p.x));
    float shoreGrit = isRefl ? 0.5 : noise2(p.xz * 22.0 + vec2(p.y * 14.0, fineGrain * 2.4));
    float shoreCrack = isRefl ? 0.5 : smoothstep(0.16, 0.42, abs(noise2(p.xz * 5.8 + vec2(p.y * 3.2)) - 0.5) * 2.0);
    float crevice = smoothstep(0.20, 0.72, macroStrat * 0.45 + vertFissure * 0.55) * mix(1.0, 0.35 + 0.65 * shoreCrack, isShore);

    vec3 n = nIn;
    if (!isRefl) {
        vec3 bump = vec3(
            (vertFissure - 0.5) * 0.30 + (fineGrain - 0.5) * 0.18 + (shoreGrit - 0.5) * 0.34 * isShore,
            (macroStrat - 0.5) * 0.28 + (microPore - 0.5) * 0.16 + (shoreCrack - 0.5) * 0.24 * isShore,
            (fineGrain - 0.5) * 0.26 - (vertFissure - 0.5) * 0.18 + (microPore - 0.5) * 0.30 * isShore
        );
        n = normalize(nIn + bump);
    }

    // Authentic warm-ochre and weathered travertine-umber Yucatan karst limestone palette.
    vec3 darkCrevice = vec3(0.026, 0.022, 0.015);
    vec3 warmKarst = mix(vec3(0.155, 0.124, 0.082), vec3(0.335, 0.278, 0.195), sat(fineGrain * 0.45 + macroStrat * 0.25 + microPore * 0.18 + shoreGrit * 0.22 * isShore));
    vec3 rockCol = mix(darkCrevice, warmKarst, sat(0.22 + 0.78 * crevice));

    // Rich mossy emerald ledges on upward-facing rock shelves, shoreline boulders and damp skylight ferns.
    float mossPatch = smoothstep(0.28, 0.76, n.y) * smoothstep(0.32, 0.72, vertFissure * 0.52 + fineGrain * 0.30 + shoreGrit * 0.28 * isShore);
    float fernRim = smoothstep(3.9, 5.6, p.y) * (1.0 - smoothstep(3.4, 5.6, length(p.xz - vec2(0.05, 1.85)))) * smoothstep(0.38, 0.76, fineGrain * 0.6 + vertFissure * 0.4);
    rockCol = mix(rockCol, vec3(0.036, 0.098, 0.022) * fBoost, sat(mossPatch * (0.68 + 0.22 * isShore)));
    rockCol = mix(rockCol, vec3(0.068, 0.195, 0.032) * fBoost, sat(fernRim * 0.85));

    // Dark wet damp stain right along the cenote waterline (y < 0.75m).
    float wetLine = 1.0 - smoothstep(0.0, 0.82, p.y);
    rockCol *= mix(1.0, 0.44, wetLine);

    // Overhead Tropical Daylight pouring down from the skylight opening.
    vec3 toSky = vec3(0.05, 7.6, 1.85) - p;
    float skyDist = length(toSky);
    vec3 skyDir = toSky / max(0.1, skyDist);
    float ndlSky = sat(dot(n, skyDir));
    float rimSun = smoothstep(0.2, 1.0, sat(dot(n, normalize(vec3(0.22, 0.92, -0.32)))));
    float openFactor = 1.0 / (1.0 + 0.042 * skyDist * skyDist);
    // Bright direct midday sun hitting the left foreground rock shelf & skylight rim edge.
    float shoreSun = exp(-length(p.xz - vec2(-3.2, -1.6)) * 0.48) * smoothstep(-0.2, 0.7, n.y) * (1.0 - smoothstep(0.0, 1.6, p.y));
    vec3 directSky = vec3(1.85, 1.98, 1.72) * (ndlSky * openFactor * 2.25 + shoreSun * 1.45 * rimSun) * sBoost;

    // Shimmering Turquoise Water-Caustic Bounce Light illuminating cavern ceiling & walls from below.
    float poolBounceDist = length(p.xz - vec2(-0.6, 0.8));
    float upCaust = isRefl ? 0.35 : evalCausticWeb(p.xz * 0.38 + vec2(p.y * 0.16), t);
    float bounceAtten = (0.35 + 0.65 * sat(-n.y * 0.5 + 0.5)) / (1.0 + 0.055 * poolBounceDist * poolBounceDist + 0.06 * p.y * p.y);
    vec3 waterBounce = vec3(0.075, 0.42, 0.40) * (0.42 + 0.75 * upCaust * cBoost) * bounceAtten * sBoost;

    // Deep damp cave crevice occlusion
    float ao = 0.24 + 0.76 * crevice;
    vec3 col = rockCol * ao * (vec3(0.032, 0.048, 0.046) + directSky + waterBounce);

    // Subtle wet limestone specular sheen on damp waterline & mossy foreground ledges.
    if (!isRefl) {
        vec3 refl = reflect(ray, n);
        float wetSpec = pow(sat(dot(refl, skyDir)), 24.0) * (0.08 + 0.34 * wetLine + 0.14 * mossPatch) * openFactor;
        col += vec3(0.45, 0.78, 0.74) * wetSpec * sBoost;
    }
    return col;
}

// Trace Karst Cenote Cavern + Continuous Aerial Liana Roots + Overhead Jungle Skylight
vec3 traceCavern(vec3 eye, vec3 ray, float maxT, float t, bool isRefl, out float hitDist) {
    hitDist = maxT;
    float tm = isRefl ? 0.18 : 0.25;
    int maxSteps = isRefl ? 18 : 44;
    bool hitRock = false;
    vec3 hp = eye;

    for (int i = 0; i < 44; i++) {
        if (i >= maxSteps || tm >= maxT) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 7.9 && ray.y > 0.0) { break; }
        float d = mapCenote(p);
        if (d < 0.022) {
            hitDist = tm;
            hp = p;
            hitRock = true;
            break;
        }
        tm += max(0.042, d * 0.80);
    }

    // Seal grazing wall-step exhaustion: any ray below the skylight roof that ran out of steps belongs to the solid cliff, NEVER bright sky.
    if (!hitRock && tm < maxT) {
        vec3 pEnd = eye + ray * tm;
        if (pEnd.y < 5.6 || length(pEnd.xz - vec2(0.05, 1.85)) > 5.2) {
            hitRock = true;
            hitDist = tm;
            hp = pEnd;
        }
    }

    vec3 col = evalJungleSkylight(ray, t);
    if (hitRock) {
        float e = isRefl ? 0.05 : 0.028;
        float d0 = mapCenote(hp);
        vec3 n = normalize(vec3(
            mapCenote(hp + vec3(e, 0.0, 0.0)) - d0,
            mapCenote(hp + vec3(0.0, e, 0.0)) - d0,
            mapCenote(hp + vec3(0.0, 0.0, e)) - d0
        ) + vec3(1e-6));
        col = shadeKarst(hp, n, ray, t, isRefl);
    }

    if (!isRefl) {
        float rT;
        vec3 rCol;
        if (traceLianaRoots(eye, ray, hitDist, t, rT, rCol)) {
            hitDist = rT;
            col = rCol;
        }
    }
    return col;
}

// Crystal-Clear Turquoise Cenote Pool: Shallow Sunlit Left Limestone Shelves -> Deep Shadowy Right Pool
vec3 shadeCenotePool(vec3 p, vec3 ray, float t) {
    float sBoost = 0.55 + 0.85 * sat(sunbeam);
    float cBoost = sat(caustics);
    float clar = sat(clarity);
    float ripAmp = 0.008 + 0.030 * sat(ripples);

    vec2 adv1 = vec2(0.24 * cos(t), 0.20 * sin(t));
    vec2 adv2 = vec2(-0.19 * sin(t), 0.26 * cos(t));
    float w1 = noise2(p.xz * 2.1 + adv1);
    float w2 = noise2(p.xz * 4.8 + adv2);
    float dCenter = length(p.xz - vec2(-0.6, 0.6));
    float dripRing = sin(dCenter * 8.0 - t * 2.0) * exp(-dCenter * 0.55) * 0.016 * sat(ripples);
    vec3 wn = normalize(vec3((w1 - 0.5) * ripAmp + dripRing, 1.0, (w2 - 0.5) * ripAmp + dripRing));

    // Refracted submerged karst limestone bed: shallow stepped boulders on left, deep sapphire abyss on right.
    vec3 refractDir = normalize(vec3(ray.x * 0.75, min(-0.22, ray.y * 0.90), ray.z * 0.75));
    float shallowShelf = 1.0 - smoothstep(-3.5, 1.5, p.x + 0.75 * sin(p.z * 0.68));
    float shelfMacro = fbm4(p.xz * 0.62);
    float bedDepth = mix(4.9, 0.48, shallowShelf) - 0.45 * shelfMacro;
    bedDepth = clamp(bedDepth, 0.34, 5.4);
    float subT = bedDepth / max(0.22, -refractDir.y);
    vec2 bedXZ = p.xz + refractDir.xz * subT;

    // Rough stepped submerged limestone slabs, dark boulder drop-offs and dappled underwater shadows.
    float bedStep = fbm4(bedXZ * 1.15);
    float bedCrack = noise2(bedXZ * 4.6 + vec2(bedStep * 1.8, -bedStep * 1.4));
    float bedGrit = noise2(bedXZ * 14.5 + vec2(bedCrack * 1.2, -bedStep * 1.5));
    float slabTop = smoothstep(0.34, 0.68, bedStep + (bedCrack - 0.5) * 0.22);
    float dropCrevice = smoothstep(0.14, 0.42, abs(bedStep - 0.48) * 3.2 + bedCrack * 0.35);
    vec3 darkAbyssRock = vec3(0.018, 0.036, 0.032);
    vec3 sunlitLimestone = vec3(0.28, 0.33, 0.23) * (0.72 + 0.44 * bedGrit);
    vec3 mossyBoulder = vec3(0.065, 0.125, 0.058);
    vec3 bedRock = mix(darkAbyssRock, sunlitLimestone, slabTop * dropCrevice);
    bedRock = mix(bedRock, mossyBoulder, smoothstep(0.52, 0.84, bedCrack) * slabTop * 0.55);

    // Dappled canopy shadow zones breaking up the sunlit pool so caustics sit firmly on submerged stone.
    float beamPool = exp(-sq(length((p.xz - vec2(-1.20, -0.35)) * vec2(0.33, 0.35))));
    float shadowDapple = smoothstep(0.26, 0.74, noise2(bedXZ * 0.85 + vec2(0.15 * sin(t), -0.12 * cos(t))));
    float sunZone = beamPool * (0.28 + 0.72 * shadowDapple) * (0.35 + 0.65 * slabTop);
    float causticNet = evalCausticWeb(bedXZ * 0.84, t) * (0.14 + 1.18 * sunZone) * dropCrevice * cBoost;
    vec3 bedLit = bedRock * (vec3(0.035, 0.14, 0.17) + vec3(0.85, 1.32, 1.12) * sunZone * sBoost)
                + vec3(0.42, 1.32, 1.18) * causticNet * (0.45 + 0.72 * clar) * sBoost;

    // Beer-Lambert turquoise-emerald absorption with clearer contrast over rough shallow limestone slabs.
    vec3 absorb = mix(vec3(0.58, 0.14, 0.11), vec3(0.32, 0.062, 0.052), clar);
    vec3 trans = exp(-absorb * subT * 1.02);
    vec3 deepTeal = mix(vec3(0.004, 0.036, 0.056), vec3(0.012, 0.122, 0.152), beamPool * 0.70 + 0.12) * (0.55 + 0.55 * sBoost);
    vec3 underwater = mix(deepTeal, bedLit, trans);

    // Mirror reflection of the overhead jungle skylight, cavern vault and hanging roots.
    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);
    float rDist;
    vec3 reflCol = traceCavern(p + vec3(0.0, 0.02, 0.0), bounce, 34.0, t, true, rDist);

    float fres = mix(0.06, 0.86, pow(1.0 - sat(dot(wn, -ray)), 3.2));
    vec3 col = mix(underwater, reflCol * 0.82, fres);

    // Crisp sparkling midday sun-glints and fine surface wave highlights breaking up the water surface.
    vec3 sunDir = normalize(vec3(0.22, 0.92, -0.32));
    float rippleCrest = smoothstep(0.62, 0.92, w1 * 0.55 + w2 * 0.45);
    float glint = pow(sat(dot(bounce, sunDir)), 72.0) * (0.35 + 1.15 * beamPool) * sBoost * (1.10 + 0.75 * rippleCrest);
    float sheen = pow(sat(dot(bounce, sunDir)), 18.0) * rippleCrest * beamPool * 0.18 * sat(ripples) * sBoost;
    col += vec3(0.92, 1.0, 0.96) * (glint + sheen);
    return col;
}

// Crisp Volumetric Turquoise-Emerald Crepuscular Sunbeams Pouring Down From the Jungle Skylight
vec3 applySunbeams(vec3 eye, vec3 ray, vec3 col, float depth, float t) {
    float sBoost = sat(sunbeam);
    float mBoost = 0.35 + 0.95 * sat(mist);

    // Subtle cool damp cavern depth atmosphere
    float fog = 1.0 - exp(-max(0.0, min(depth, 28.0) - 6.0) * (0.010 + 0.016 * sat(mist)));
    vec3 fogCol = vec3(0.022, 0.068, 0.074) * (0.50 + 0.50 * sBoost);
    vec3 outCol = mix(col, fogCol, fog * 0.42);

    // crisp slanted volumetric god-ray slices piercing diagonally down-left from the jungle skylight to the pool.
    if (sBoost > 0.02 && ray.z > 0.10) {
        vec3 shaftAcc = vec3(0.0);
        for (int k = 0; k < 5; k++) {
            float sz = -0.5 + float(k) * 1.35;
            float st = (sz - eye.z) / ray.z;
            if (st <= 1.0 || st >= depth) { continue; }
            vec3 sp = eye + ray * st;
            if (sp.y < 0.0 || sp.y > 7.6) { continue; }
            // Slanted ray column leaning gently down-left from skylight (0.28, 7.4, 1.8) into sunlit left-center pool (-1.15, 0.0, 0.4).
            vec2 beamCenter = vec2(0.28 - (7.4 - sp.y) * 0.20, 1.80 - (7.4 - sp.y) * 0.18);
            float dBeam = length(sp.xz - beamCenter);
            float coneR = mix(1.95, 3.15, sat((7.4 - sp.y) / 7.4));
            float env = exp(-sq(dBeam / max(0.45, coneR * 0.62)));
            // Distinct sharp jungle-canopy gobo ray fingers swaying softly in the breeze.
            float rayCoord = (sp.x - beamCenter.x) * 2.45 + (7.4 - sp.y) * 0.12 + 0.18 * sin(t + float(k) * 0.85);
            float gobo = pow(sat(0.5 + 0.5 * sin(rayCoord * 3.2) * cos(rayCoord * 1.55 + float(k) * 0.7)), 1.75);
            float wisp = 0.68 + 0.32 * noise2(vec2(sp.x * 0.65 + 0.22 * sin(t), sp.y * 0.50 - 0.16 * cos(t)));
            float heightFade = smoothstep(0.0, 1.1, sp.y) * (1.0 - smoothstep(6.7, 7.6, sp.y));
            vec3 shaftCol = mix(vec3(0.18, 0.82, 0.74), vec3(0.86, 1.05, 0.88), sat(sp.y / 6.8));
            shaftAcc += shaftCol * env * (0.22 + 0.78 * gobo) * wisp * heightFade * 0.115;
        }
        outCol += shaftAcc * sBoost * mBoost;
    }
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;

    float dSweep = (sat(drift) - 0.5) * 3.4;
    float altShift = (sat(altitude) - 0.5) * 1.1;
    vec3 eye = vec3(
        dSweep + 0.18 * sin(t),
        1.48 + altShift + 0.05 * cos(t),
        -7.6
    );
    vec3 lookAt = vec3(
        -0.12 + dSweep * 0.25,
        2.35 + altShift * 0.30,
        2.5
    );
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.82 + right * uv.x + up * uv.y);

    float poolT = 40.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        poolT = -eye.y / ray.y;
    }

    float caveDist;
    vec3 col = traceCavern(eye, ray, min(poolT + 0.05, 36.0), t, false, caveDist);
    float depth = caveDist;

    if (poolT < caveDist && poolT < 36.0) {
        depth = poolT;
        col = shadeCenotePool(eye + ray * poolT, ray, t);
    }

    col = applySunbeams(eye, ray, col, depth, t);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

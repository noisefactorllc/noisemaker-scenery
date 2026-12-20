#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float sunlight;
uniform float sunAngle;
uniform float cypress;
uniform float patina;
uniform float warmth;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float BAY_Z = 4.2;
const float PERIOD_Z = 25.2;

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

float sdSeg(vec3 p, vec3 a, vec3 b, float ra, float rb) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = sat(dot(pa, ba) / max(1e-5, dot(ba, ba)));
    return length(pa - ba * h) - mix(ra, rb, h);
}

// Golden late-afternoon Tuscan sky with soft hazy hillside cypress silhouettes beyond the cloister courtyard
vec3 evalTuscanSky(vec3 rd, vec3 sunDir) {
    float sBoost = 0.55 + 0.60 * sat(sunlight);
    float up = sat(rd.y);
    float sunDot = sat(dot(rd, sunDir));
    float az = atan(rd.x, max(rd.z, 0.001));

    vec3 zenCol = vec3(0.22, 0.42, 0.68);
    vec3 midCol = vec3(0.52, 0.64, 0.78);
    vec3 horCol = vec3(0.92, 0.80, 0.58) * sBoost;
    vec3 sky = mix(horCol, midCol, smoothstep(0.02, 0.28, up));
    sky = mix(sky, zenCol, smoothstep(0.24, 0.76, up));
    sky += vec3(0.88, 0.72, 0.42) * pow(max(1e-4, sunDot), 10.0) * 0.36 * sBoost;

    // Distant warm misty Tuscan hillside dotted with irregular slender cypress silhouettes
    float hillBase = 0.115 + 0.055 * sin(az * 3.2 - 0.6) + 0.024 * cos(az * 7.5 + 0.8);
    float azW = az + 0.028 * (fbm4(vec2(az * 9.0, 1.7)) - 0.5);
    float cypSpires = 0.036 * pow(max(0.0, noise2(vec2(azW * 42.0, 3.1)) - 0.48) * 1.92, 1.8) * sat(cypress);
    float ridgeH = hillBase + cypSpires;
    if (rd.y < ridgeH) {
        float hillTex = fbm4(vec2(az * 24.0, rd.y * 32.0));
        vec3 hillCol = mix(vec3(0.18, 0.25, 0.16), vec3(0.48, 0.43, 0.30), sat(hillTex * 0.6 + 0.35));
        hillCol = mix(hillCol, vec3(0.76, 0.68, 0.52) * sBoost, 0.48);
        sky = mix(sky, hillCol, 1.0 - smoothstep(ridgeH - 0.004, ridgeH, rd.y));
    }

    // Soft distant opposite courtyard tiled roofline blending naturally into valley sunlight
    if (rd.y < 0.092) {
        float wallMix = (1.0 - smoothstep(0.084, 0.092, rd.y)) * smoothstep(0.06, 0.28, az);
        vec3 roofCol = (rd.y > 0.068) ? vec3(0.36, 0.18, 0.11) : vec3(0.46, 0.38, 0.28);
        roofCol = mix(roofCol, vec3(0.70, 0.62, 0.48) * sBoost, 0.38);
        sky = mix(sky, roofCol, wallMix * 0.82);
    }
    return sky;
}

// Renaissance Tuscan groin-vaulted stone cloister, travertine columns, arches, left-wall doors/windows, and forked courtyard garden
// matId: 1=terracotta floor, 2=warm lime plaster wall/vault, 3=travertine column/parapet/arch/sill,
//        4=courtyard grass/boxwood, 5=dark emerald cypress spire, 6=silvery olive canopy/bark, 7=terracotta planter, 8=dark walnut timber door
vec2 mapCloister(vec3 p, float zScroll, bool forShadow) {
    float pzLin = p.z + zScroll;
    float bIdx = floor(pzLin / BAY_Z);
    float bMod = wrapMod(bIdx, 6.0);
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float pierZ = abs(abs(bz) - 0.5 * BAY_Z);

    // Gallery floor (y = 0) and slight drop into sunlit courtyard lawn (x > 2.45)
    float floorY = (p.x < 2.45) ? 0.0 : -0.06;
    float dFloor = p.y - floorY;
    vec2 best = vec2(dFloor, (p.x < 2.45) ? 1.0 : 4.0);

    // Cloister architecture region (x < 2.85)
    if (p.x < 2.85) {
        // Left monastery plaster wall at x = -2.20 with recessed monastic timber doorways & arched window alcoves
        float dWallL = p.x + 2.20;
        float isDoorBay = step(0.5, wrapMod(bMod, 2.0));
        float dDoorCut = sdBox(vec3(p.x + 2.22, p.y - 1.18, bz), vec3(0.30, 1.18, 0.58));
        float dWinCut = max(
            sdBox(vec3(p.x + 2.22, p.y - 1.65, bz), vec3(0.28, 0.62, 0.44)),
            length(vec2(bz, max(0.0, p.y - 2.02))) - 0.44
        );
        float dOpeningCut = (isDoorBay > 0.5) ? dDoorCut : dWinCut;
        dWallL = max(dWallL, -dOpeningCut);
        // Back face of recessed timber doorway or shadowed monastery niche
        float dRecessBack = max(p.x + 2.46, dOpeningCut - 0.04);

        // Travertine door lintel/jamb surround or projecting carved window sill + wall pilaster corbel
        float dCorbel = sdBox(vec3(p.x + 2.06, p.y - 3.05, pierZ), vec3(0.18, 0.24, 0.18));
        float dPilaster = sdBox(vec3(p.x + 2.15, p.y - 1.50, pierZ), vec3(0.07, 1.55, 0.16));
        float dLeft = min(dWallL, min(dCorbel, dPilaster));

        float dTrim;
        if (isDoorBay > 0.5) {
            float dLintel = sdBox(vec3(p.x + 2.16, p.y - 2.42, bz), vec3(0.12, 0.10, 0.72));
            float dJamb = sdBox(vec3(p.x + 2.18, p.y - 1.18, abs(bz) - 0.62), vec3(0.10, 1.22, 0.08));
            dTrim = min(dLintel, dJamb);
        } else {
            dTrim = sdBox(vec3(p.x + 2.12, p.y - 1.00, bz), vec3(0.16, 0.06, 0.54));
        }

        // Sculpted intersecting semicircular groin-vault ceiling spanning [-2.2, +2.2]
        float dVaultLong = 2.24 - length(vec2(p.x, max(0.0, p.y - 3.05)));
        float dVaultCross = 2.24 - length(vec2(bz, max(0.0, p.y - 3.05)));
        float dVault = max(dVaultLong, dVaultCross);
        dVault = max(dVault, max(-2.30 - p.x, p.x - 2.38));
        float dPlaster = min(dLeft, dVault);
        if (dPlaster < best.x) { best = vec2(dPlaster, 2.0); }
        if (!forShadow && dRecessBack < best.x) { best = vec2(dRecessBack, 8.0); }

        // Right colonnade: dressed travertine dwarf parapet wall + top coping slab
        float dParapet = sdBox(vec3(p.x - 2.15, p.y - 0.44, bz), vec3(0.24, 0.45, BAY_Z * 0.52));
        float dCoping = sdBox(vec3(p.x - 2.15, p.y - 0.92, bz), vec3(0.30, 0.06, BAY_Z * 0.52));

        // Classical tapered travertine columns standing atop parapet at every bay pier
        float colH = p.y - 0.98;
        float colR = mix(0.205, 0.168, sat(colH / 2.05));
        float dShaft = max(length(vec2(p.x - 2.15, pierZ)) - colR, max(-colH, colH - 1.98));
        float dBase = sdBox(vec3(p.x - 2.15, p.y - 1.04, pierZ), vec3(0.25, 0.08, 0.25));
        float capBell = max(length(vec2(p.x - 2.15, pierZ)) - mix(0.17, 0.27, sat((p.y - 2.86) / 0.26)), abs(p.y - 2.99) - 0.13);
        float capAbacus = sdBox(vec3(p.x - 2.15, p.y - 3.16, pierZ), vec3(0.30, 0.06, 0.30));

        // Romanesque semicircular arcade arch & spandrel masonry wall above column capitals
        float dSpandrelBox = sdBox(vec3(p.x - 2.15, p.y - 4.35, bz), vec3(0.24, 1.25, BAY_Z * 0.52));
        float archCut = length(vec2(bz, max(0.0, p.y - 3.22))) - 1.80;
        float dArcade = max(dSpandrelBox, -archCut);

        float dStone = min(min(dTrim, min(dParapet, dCoping)), min(min(dShaft, dBase), min(min(capBell, capAbacus), dArcade)));
        if (dStone < best.x) { best = vec2(dStone, 3.0); }
    }

    // Sunlit Tuscan courtyard garden outside the arches (x > 2.55)
    if (!forShadow && p.x > 2.55 && p.x < 18.0) {
        // Irregular weathered low dark boxwood garden borders
        float hBump = 0.035 * sin(p.x * 9.0 + pzLin * 6.0) * cos(p.y * 8.0 - pzLin * 5.0);
        float dHedge1 = sdBox(vec3(p.x - 3.85, p.y - 0.32, bz), vec3(0.30, 0.32, 1.65)) - 0.05 + hBump;
        float dHedge2 = sdBox(vec3(p.x - 7.80, p.y - 0.38, bz), vec3(0.36, 0.38, 1.80)) - 0.05 + hBump;
        float dHedge = min(dHedge1, dHedge2);
        if (dHedge < best.x) { best = vec2(dHedge, 4.0); }

        // Handmade terracotta garden urn planters resting beside the boxwood borders on alternate bays
        if (wrapMod(bMod, 2.0) < 0.5) {
            vec3 qP = vec3(p.x - 4.85, p.y - 0.34, bz - 0.45);
            float potR = mix(0.22, 0.34, sat((qP.y + 0.34) / 0.68));
            float dPot = max(length(qP.xz) - potR, abs(qP.y) - 0.34);
            if (dPot < best.x) { best = vec2(dPot, 7.0); }
        }

        // Organic Italian cypress spires & forked multi-limb Mediterranean olive trees with varied placement
        float cBoost = sat(cypress);
        if (cBoost > 0.05) {
            float h1 = hash21(vec2(bMod * 7.1 + 3.0, 17.3));
            float h2 = hash21(vec2(bMod * 11.3 + 5.0, 29.7));
            float h3 = hash21(vec2(bMod * 17.9 + 9.0, 41.1));

            // Tall slender organic cypress with slight sway lean and vertical tuft crevices (no uniform sine rings)
            float cypX = 6.4 + 4.2 * h1;
            float cypZ = (h2 - 0.5) * 2.5;
            float cypH = (5.6 + 2.8 * h3) * (0.55 + 0.45 * cBoost);
            vec3 qC = vec3(p.x - cypX - 0.14 * sin(p.y * 0.5 + h1 * 5.0), p.y - 0.45, bz - cypZ);
            float uC = sat(qC.y / max(1.0, cypH));
            float cAng = atan(qC.z, qC.x);
            float cypRad = (0.56 * sin(uC * PI * 0.86 + 0.16) * (1.0 - 0.78 * sq(uC))) * (0.72 + 0.28 * cBoost);
            float tuft = 0.048 * sin(cAng * 7.0 + qC.y * 3.8 + h2 * 5.0) + 0.032 * cos(cAng * 13.0 - qC.y * 9.5);
            float dCyp = max(length(qC.xz) - (cypRad + tuft * (1.0 - 0.5 * uC)), max(-qC.y, qC.y - cypH)) * 0.72;
            if (dCyp < best.x) { best = vec2(dCyp, 5.0); }

            // Forked gnarled Mediterranean olive tree (only on 4 of 6 bays for natural courtyard breathing room)
            if (h3 > 0.22) {
                float oliX = 4.35 + 1.95 * h2;
                float oliZ = (0.5 - h1) * 2.2;
                vec3 pO = vec3(p.x - oliX, p.y, bz - oliZ);
                float dBnd = length(pO - vec3(0.0, 2.0, 0.0)) - 2.35;
                if (dBnd < best.x) {
                    // Twisted trunk forking into three spreading woody boughs
                    vec3 forkPt = vec3(0.08 * (h1 - 0.5), 1.38, 0.08 * (h2 - 0.5));
                    float dTr = sdSeg(pO, vec3(0.0, -0.1, 0.0), forkPt, 0.145, 0.105);
                    float dBr1 = sdSeg(pO, forkPt, vec3(-0.62, 2.22, 0.44), 0.085, 0.042);
                    float dBr2 = sdSeg(pO, forkPt, vec3(0.58, 2.15, -0.48), 0.082, 0.040);
                    float dBr3 = sdSeg(pO, forkPt, vec3(0.08, 2.48, 0.16), 0.078, 0.038);
                    float dWoodO = min(min(dTr, dBr1), min(dBr2, dBr3));

                    // Six asymmetric leafy foliage bough clouds perched on the forked limbs
                    float leafJit = 0.048 * sin(pO.x * 11.0 + pO.z * 9.0) * cos(pO.y * 12.0 - pO.x * 7.0);
                    float dC1 = length((pO - vec3(-0.68, 2.46, 0.48)) * vec3(0.85, 1.25, 0.85)) - (0.58 + 0.14 * h1);
                    float dC2 = length((pO - vec3(0.64, 2.38, -0.52)) * vec3(0.88, 1.22, 0.88)) - (0.56 + 0.14 * h2);
                    float dC3 = length((pO - vec3(0.06, 2.78, 0.12)) * vec3(0.95, 1.30, 0.95)) - (0.54 + 0.12 * h3);
                    float dC4 = length((pO - vec3(-0.22, 2.16, -0.46)) * vec3(0.92, 1.25, 0.92)) - (0.48 + 0.10 * h1);
                    float dC5 = length((pO - vec3(0.32, 2.62, 0.46)) * vec3(0.90, 1.28, 0.90)) - (0.46 + 0.12 * h2);
                    float dCrown = (min(min(dC1, dC2), min(dC3, min(dC4, dC5))) + leafJit) * 0.72;
                    float dOlive = min(dWoodO, dCrown);
                    if (dOlive < best.x) {
                        best = vec2(dOlive, (dWoodO < dCrown) ? 8.0 : 6.0);
                    }
                }
            }
        }
    }

    return best;
}

// Architectural shadow march casting crisp diagonal late-afternoon arch & column sunbars across the gallery floor
float evalCloisterShadow(vec3 p, vec3 sunDir, float zScroll) {
    float sh = 1.0;
    float st = 0.08;
    for (int i = 0; i < 24; i++) {
        vec3 sp = p + sunDir * st;
        if (sp.x > 2.75 || sp.y > 5.4) { break; }
        float d = mapCloister(sp, zScroll, true).x;
        if (d < 0.005) { return 0.0; }
        sh = min(sh, smoothstep(0.0, 0.065 + 0.014 * st, d));
        st += max(0.045, d * 0.62);
    }
    return sh;
}

// Shade weathered terracotta herringbone tiles, ochre lime-plaster groin vaults, travertine columns, and sunlit foliage
vec3 shadeCloister(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float sBoost = 0.55 + 0.70 * sat(sunlight);
    float patAmt = sat(patina);
    float warmAmt = 0.55 + 0.70 * sat(warmth);

    float sh = 1.0;
    if (matId < 3.5 && p.x < 2.45) {
        sh = evalCloisterShadow(p + nIn * 0.03, sunDir, zScroll);
    }

    vec3 n = nIn;
    vec3 albedo = vec3(0.5);
    float spec = 0.0;

    if (matId < 1.5) {
        // Weathered Tuscan herringbone terracotta brick tiles (strictly periodic over PERIOD_Z)
        vec2 tUV = vec2(p.x * 2.8, pzLin * (68.0 / PERIOD_Z));
        vec2 cell = floor(tUV);
        vec2 f = fract(tUV);
        float parity = wrapMod(cell.x + cell.y, 2.0);
        vec2 bUV = (parity < 0.5) ? vec2(f.x * 2.0, f.y) : vec2(f.y * 2.0, f.x);
        vec2 bf = fract(bUV);
        float edgeDist = min(min(bf.x, 1.0 - bf.x), min(bf.y, 1.0 - bf.y));
        float grout = 1.0 - smoothstep(0.018, 0.070, edgeDist);
        float bevel = smoothstep(0.05, 0.14, edgeDist) * (1.0 - smoothstep(0.14, 0.24, edgeDist));
        vec2 bId = vec2(cell.x * 2.0 + floor(bUV.x), wrapMod(cell.y, 68.0));
        float bh = hash21(bId + vec2(11.0, 29.0));
        float wear = fbm3Z(vec2(p.x * 1.4, pzLin * (18.0 / PERIOD_Z)), 18.0);
        float fine = noise2Z(vec2(p.x * 14.0, pzLin * (252.0 / PERIOD_Z)), 252.0);

        vec3 tileWarm = vec3(0.48, 0.25, 0.15);
        vec3 tilePale = vec3(0.58, 0.37, 0.25);
        vec3 tileDark = vec3(0.28, 0.14, 0.088);
        albedo = mix(tileDark, tileWarm, sat(bh * 0.62 + wear * 0.38));
        albedo = mix(albedo, tilePale, smoothstep(0.46, 0.86, wear) * 0.48 * patAmt);
        albedo = mix(albedo, vec3(0.11, 0.085, 0.068), grout * 0.64);
        n = normalize(nIn + vec3((fine - 0.5) * 0.16 + (bevel - grout) * 0.18, 0.0, (bh - 0.5) * 0.12 + (bevel - grout) * 0.14));
        vec3 hVec = normalize(sunDir - ray);
        spec = (pow(max(1e-4, sat(dot(n, hVec))), 42.0) * 0.42 + pow(max(1e-4, sat(dot(n, hVec))), 12.0) * 0.16) * sh * (1.0 - grout) * (0.65 + 0.55 * wear);
    } else if (matId < 2.5) {
        // Warm aged ochre-cream monastery lime plaster with trowel marks & warm fresco patina on groin vaults
        float blotch = fbm3Z(vec2((p.x + p.y) * 1.1, pzLin * (12.0 / PERIOD_Z)), 12.0);
        float trowel = fbm3Z(vec2(p.y * 4.5 + p.x * 3.8, pzLin * (54.0 / PERIOD_Z)), 54.0);
        float grain = noise2Z(vec2(p.y * 10.0 + p.x * 8.0, pzLin * (150.0 / PERIOD_Z)), 150.0);
        vec3 plasterLight = vec3(0.52, 0.43, 0.31);
        vec3 plasterAged = vec3(0.28, 0.21, 0.145);
        albedo = mix(plasterLight, plasterAged, sat((blotch * 0.55 + trowel * 0.28 + grain * 0.17) * (0.42 + 0.58 * patAmt)));
        float vaultAO = mix(0.76, 1.0, 1.0 - smoothstep(2.4, 5.1, p.y));
        albedo *= vaultAO;
        n = normalize(nIn + vec3((trowel - 0.5) * 0.22 + (grain - 0.5) * 0.12, (blotch - 0.5) * 0.18, (trowel - 0.5) * 0.20));
    } else if (matId < 3.5) {
        // Dressed Roman travertine limestone columns, arches, and parapet with fine stone pores and block joints
        float courseY = fract(p.y * 2.4);
        float courseJoint = (1.0 - smoothstep(0.015, 0.055, min(courseY, 1.0 - courseY))) * (1.0 - smoothstep(0.85, 2.9, p.y));
        float pore = fbm3Z(vec2(p.y * 3.2 + p.x * 2.0, pzLin * (50.0 / PERIOD_Z)), 50.0);
        float fine = noise2Z(vec2(p.y * 16.0, pzLin * (300.0 / PERIOD_Z)), 300.0);
        vec3 travPale = vec3(0.56, 0.49, 0.38);
        vec3 travWeath = vec3(0.32, 0.27, 0.20);
        albedo = mix(travWeath, travPale, sat(0.45 + 0.45 * pore + 0.15 * fine - 0.35 * patAmt * (1.0 - pore)));
        albedo *= (1.0 - courseJoint * 0.35);
        n = normalize(nIn + vec3((fine - 0.5) * 0.20, (pore - 0.5) * 0.18, (fine - 0.5) * 0.18));
    } else if (matId < 4.5) {
        // Sunlit Tuscan courtyard lawn and clipped boxwood hedges
        float gTex = fbm3Z(vec2(p.x * 3.5, pzLin * (60.0 / PERIOD_Z)), 60.0);
        float leaf = noise2Z(vec2(p.x * 16.0, pzLin * (300.0 / PERIOD_Z)), 300.0);
        bool isHedge = p.y > 0.04;
        albedo = isHedge
            ? mix(vec3(0.032, 0.088, 0.028), vec3(0.11, 0.20, 0.052), sat(gTex * 0.5 + leaf * 0.5))
            : mix(vec3(0.09, 0.16, 0.042), vec3(0.28, 0.34, 0.10), sat(gTex * 0.6 + leaf * 0.4));
    } else if (matId < 5.5) {
        // Tall dark-emerald Mediterranean Italian cypress needle foliage
        float cMacro = fbm3Z(vec2(p.y * 4.0 + p.x * 4.0, pzLin * (80.0 / PERIOD_Z)), 80.0);
        float cTex = noise2Z(vec2(p.y * 18.0 + p.x * 14.0, pzLin * (360.0 / PERIOD_Z)), 360.0);
        albedo = mix(vec3(0.015, 0.046, 0.019), vec3(0.088, 0.155, 0.048), sat(cMacro * 0.45 + cTex * 0.55));
        n = normalize(nIn + vec3((cTex - 0.5) * 0.38, (cMacro - 0.5) * 0.32, (cTex - 0.5) * 0.38));
    } else if (matId < 6.5) {
        // Silvery-sage sunlit Mediterranean olive tree foliage with backlit sunlit tips
        float oMacro = fbm3Z(vec2(p.y * 4.0 + p.x * 3.5, pzLin * (90.0 / PERIOD_Z)), 90.0);
        float oLeaf = noise2Z(vec2(p.y * 26.0 + p.x * 22.0, pzLin * (500.0 / PERIOD_Z)), 500.0);
        float oTex = sat(oMacro * 0.42 + oLeaf * 0.58);
        albedo = mix(vec3(0.062, 0.105, 0.052), vec3(0.36, 0.42, 0.25), oTex);
        n = normalize(nIn + vec3((oLeaf - 0.5) * 0.48, (oMacro - 0.5) * 0.40, (oLeaf - 0.5) * 0.48));
    } else if (matId < 7.5) {
        // Warm handmade Tuscan Impruneta terracotta garden urn
        float potTex = noise2Z(vec2(p.y * 10.0, pzLin * (200.0 / PERIOD_Z)), 200.0);
        albedo = mix(vec3(0.42, 0.18, 0.10), vec3(0.56, 0.28, 0.16), potTex);
    } else {
        // Dark weathered chestnut monastery doorway planks and gnarled olive wood bark
        float wGrain = noise2Z(vec2(p.y * 20.0 + p.x * 12.0, pzLin * (240.0 / PERIOD_Z)), 240.0);
        float plank = 1.0 - smoothstep(0.02, 0.07, abs(fract(pzLin * (60.0 / PERIOD_Z)) - 0.5));
        albedo = mix(vec3(0.055, 0.038, 0.026), vec3(0.145, 0.105, 0.072), wGrain) * (1.0 - plank * 0.25);
        n = normalize(nIn + vec3(0.0, (wGrain - 0.5) * 0.16, (wGrain - 0.5) * 0.20));
    }

    float ndl = sat(dot(n, sunDir));
    // Rich warm golden terracotta floor bounce bathing the shaded plaster groin vaults and left cloister wall
    float inCorridor = 1.0 - smoothstep(-1.8, 3.0, p.x);
    float floorBounce = (0.35 + 0.65 * sat(-n.y * 0.55 + 0.45)) * (1.0 - smoothstep(0.2, 5.4, p.y)) * inCorridor;
    vec3 skyAmb = mix(vec3(0.12, 0.13, 0.16), vec3(0.26, 0.27, 0.30), sat(n.y * 0.5 + 0.5));
    vec3 warmBounce = vec3(0.76, 0.46, 0.22) * floorBounce * 0.78 * warmAmt * sBoost;
    vec3 sunCol = vec3(1.50, 1.12, 0.68) * warmAmt * sBoost;

    return albedo * (skyAmb + warmBounce + sunCol * ndl * sh) + vec3(1.10, 0.84, 0.50) * spec * sBoost;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 0.85 + 0.055 * sin(t);
    float altY = 1.68 + (sat(altitude) - 0.5) * 0.62 + 0.025 * cos(2.0 * t);
    vec3 eye = vec3(-0.35 + swayX, altY, 0.0);
    vec3 lookAt = vec3(0.55 + swayX * 0.25, 1.92 + (sat(altitude) - 0.5) * 0.28, 12.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    // Late-afternoon golden Tuscan sun shining diagonally through the right colonnade arches
    float sAng = mix(0.28, 0.68, sat(sunAngle));
    vec3 sunDir = normalize(vec3(0.84, sAng, 0.32));

    float maxDist = 48.0;
    vec3 col = evalTuscanSky(ray, sunDir);
    float bestT = maxDist;
    bool hit = false;
    vec3 hp = eye;
    float matId = 2.0;

    float tm = 0.22;
    for (int i = 0; i < 84; i++) {
        if (tm >= maxDist) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 8.6 && ray.y > 0.0) { break; }
        vec2 resC = mapCloister(p, zScroll, false);
        if (resC.x < 0.008 + 0.0012 * tm) {
            bestT = tm;
            hp = p;
            matId = resC.y;
            hit = true;
            break;
        }
        tm += max(0.018, resC.x * 0.78);
    }

    if (hit) {
        float e = 0.014;
        float d0 = mapCloister(hp, zScroll, false).x;
        vec3 n = normalize(vec3(
            mapCloister(hp + vec3(e, 0.0, 0.0), zScroll, false).x - d0,
            mapCloister(hp + vec3(0.0, e, 0.0), zScroll, false).x - d0,
            mapCloister(hp + vec3(0.0, 0.0, e), zScroll, false).x - d0
        ) + vec3(1e-6));
        col = shadeCloister(hp, n, matId, ray, zScroll, sunDir);

        // Smooth corridor depth haze terminating into shaded sanctuary shadow vs warm sunlit courtyard haze
        float fog = 1.0 - exp(-max(0.0, bestT - 7.5) * 0.036);
        float farFade = smoothstep(30.0, 46.5, bestT);
        vec3 hallEndCol = vec3(0.072, 0.058, 0.046) * (0.65 + 0.45 * sat(warmth));
        vec3 yardHaze = vec3(0.72, 0.65, 0.50) * (0.55 + 0.55 * sat(sunlight));
        vec3 hazeCol = mix(hallEndCol, yardHaze, smoothstep(2.15, 2.75, hp.x));
        col = mix(col, hazeCol, sat(max(fog * 0.62, farFade)));
    } else {
        // Close rays traveling straight down the shaded gallery corridor cleanly into deep recessed sanctuary shadow
        vec3 pEnd = eye + ray * maxDist;
        float inHallEnd = (1.0 - smoothstep(1.95, 2.45, pEnd.x)) * (1.0 - smoothstep(5.1, 5.9, pEnd.y)) * smoothstep(0.15, 0.65, ray.z);
        vec3 hallEndCol = vec3(0.072, 0.058, 0.046) * (0.65 + 0.45 * sat(warmth));
        col = mix(col, hallEndCol, sat(inHallEnd));
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

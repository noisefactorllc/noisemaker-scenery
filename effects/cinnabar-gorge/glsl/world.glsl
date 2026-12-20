#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float sway;
uniform float altitude;
uniform float sunbeam;
uniform float bounce;
uniform float strata;
uniform float dust;
uniform float shadows;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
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

// Sinuous Navajo slot canyon centerline periodic over PERIOD_Z
float slotCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 1.48 * sin(a) + 0.52 * cos(2.0 * a + 0.7);
}

// Gently undulating desert sand canyon floor with wind-blown margins
float floorHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cx = slotCenterX(pzLin);
    float lx = abs(xz.x - cx);
    float a = pzLin * (TAU / PERIOD_Z);
    float dune = 0.050 * sin(a * 3.0 + xz.x * 1.4) + 0.028 * cos(a * 5.0 - xz.x * 2.2);
    float wallSlope = 0.14 * sq(max(0.0, lx - 0.90));
    return dune + wallSlope;
}

// Sculpted flood-carved Navajo sandstone slot canyon SDF (matId: 1 = sand floor, 2 = sandstone wall)
vec2 mapSlot(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float cx = slotCenterX(pzLin);

    float leanWave = 0.56 * sin(p.y * 0.48 + a + 0.5) + 0.25 * cos(p.y * 0.92 - a * 2.0);
    float sx = p.x - (cx + leanWave);

    float leftWave = 0.54 * sin(p.y * 0.72 + a * 2.0 + 0.4) + 0.28 * cos(p.y * 1.48 - a * 3.0) + 0.13 * sin(p.y * 2.8 + a * 2.0);
    float rightWave = 0.56 * cos(p.y * 0.68 - a * 2.0 + 1.1) + 0.26 * sin(p.y * 1.56 + a * 3.0) + 0.13 * cos(p.y * 2.6 - a * 2.0);

    // Wind-scoured horizontal undercuts with wider carved canyon channel and bold overhead midday sky slit
    float undercut = 0.13 * sin(p.y * 3.8 + a * 2.0 + 0.75 * sin(p.y * 1.4)) * smoothstep(0.6, 3.8, p.y) * (1.0 - smoothstep(6.2, 8.8, p.y));
    float baseHalfW = mix(1.62, 1.04, smoothstep(1.2, 6.2, p.y))
                    + (0.78 + 0.36 * sin(a + 0.4)) * smoothstep(6.0, 9.2, p.y)
                    + 0.34 * sin(p.y * 0.55 + 0.4) * smoothstep(0.4, 3.0, p.y);
    float wLeft = max(0.58, baseHalfW + (leftWave + undercut) * smoothstep(0.0, 1.8, p.y));
    float wRight = max(0.58, baseHalfW + (rightWave - undercut) * smoothstep(0.0, 1.8, p.y));

    float dWallL = sx + wLeft;
    float dWallR = wRight - sx;
    float dWalls = min(dWallL, dWallR) * 0.72;

    float dFloor = p.y - floorHeight(p.xz, zScroll);
    float dSmooth = smin(dFloor, dWalls, 0.20);
    float matId = (dFloor < dWalls) ? 1.0 : 2.0;
    return vec2(dSmooth, matId);
}

// Luminous warm midday desert skylight slit high overhead over deep shadowed canyon bend
vec3 evalCanyonSlitSky(vec3 rd, float sBoost, float bBoost) {
    float az = atan(rd.x, max(rd.z, 0.001));
    float bendStrata = 0.5 + 0.5 * sin(rd.y * 34.0 + sin(az * 11.0) * 1.8) * (0.65 + 0.35 * sin(rd.y * 72.0 - az * 6.0));
    vec3 shadowDark = vec3(0.032, 0.009, 0.008);
    vec3 shadowWarm = vec3(0.145, 0.038, 0.015) * (0.60 + 0.45 * bBoost);
    vec3 canyonShadow = mix(shadowDark, shadowWarm, sat(bendStrata * 0.48 + smoothstep(-0.06, 0.34, rd.y) * 0.56));
    vec3 warmRim = vec3(1.25, 0.72, 0.36) * (0.65 + 0.55 * sBoost);
    vec3 brightSlit = vec3(2.25, 1.95, 1.48) * (0.65 + 0.55 * sBoost);
    vec3 sky = mix(canyonShadow, warmRim, smoothstep(0.38, 0.54, rd.y));
    sky = mix(sky, brightSlit, smoothstep(0.50, 0.74, rd.y));
    return sky;
}

// Natural cross-bedded Navajo sandstone with subtle sienna/terracotta/plum strata and crisp desert sand
vec3 shadeSlotSurface(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float sBoost = sat(sunbeam);
    float bBoost = 0.45 + 0.95 * sat(bounce);
    float stAmp = 0.45 + 0.85 * sat(strata);
    float shDeep = 0.50 + 0.85 * sat(shadows);

    // Midday sunbeam center descending diagonally onto the canyon floor every PERIOD_Z
    float beamZMod = wrapMod(pzLin - 10.5 + 0.5 * PERIOD_Z, PERIOD_Z) - 0.5 * PERIOD_Z;
    float beamPz = p.z - beamZMod;
    float beamCenterX = slotCenterX(beamPz + zScroll) + 0.32 - (9.2 - p.y) * 0.10;
    float beamDistXZ = length(vec2(p.x - beamCenterX, beamZMod));
    float floorSpot = exp(-sq(beamDistXZ * 1.25)) * (1.0 - smoothstep(0.22, 1.5, p.y)) * sBoost;

    if (matId < 1.5) {
        // Fine rippled desert floor sand with subtle dimples and quartz sparkle
        float ripPhase = pzLin * (20.0 * TAU / PERIOD_Z) + sin(p.x * 2.6) * 1.3;
        float sandRip = sin(ripPhase) * 0.5 + 0.5;
        float dimple = fbm3Z(vec2(p.x * 4.5, pzLin * 4.0), 96.0);
        float fineGrain = noise2Z(vec2(p.x * 26.0, pzLin * 22.0), 528.0);
        vec3 n = normalize(nIn + vec3((dimple - 0.5) * 0.24 + (fineGrain - 0.5) * 0.14, 0.0, (sandRip - 0.5) * 0.20 + (fineGrain - 0.5) * 0.12));

        vec3 sandDark = vec3(0.24, 0.135, 0.088);
        vec3 sandWarm = vec3(0.54, 0.34, 0.22);
        vec3 sandBase = mix(sandDark, sandWarm, sat(sandRip * 0.32 + dimple * 0.44 + fineGrain * 0.24));
        float shadowGrad = sat(0.40 + 0.60 * exp(-abs(beamZMod) * 0.16));
        vec3 canyonBounce = mix(vec3(0.11, 0.068, 0.095) * shDeep, vec3(0.68, 0.34, 0.18) * bBoost, shadowGrad);
        vec3 spotLight = vec3(3.1, 2.35, 1.45) * floorSpot * 1.65;
        float wallBounce = exp(-abs(beamZMod) * 0.24) * 0.42 * bBoost;
        return sandBase * (canyonBounce + vec3(0.75, 0.38, 0.18) * wallBounce + spotLight);
    }

    // Authentic natural Navajo sandstone cross-bedding via multi-octave domain-warped sediment layers
    float a = pzLin * (TAU / PERIOD_Z);
    float macroWarp = 0.46 * sin(a * 2.0 + p.x * 0.75) + 0.22 * cos(a * 3.0 - p.y * 0.48)
                    + 0.42 * fbm3Z(vec2(p.y * 1.15, pzLin * 1.0), 24.0);
    float bedY = p.y * 2.25 + macroWarp * 1.55;

    float fbmLayer = fbm3Z(vec2(bedY * 1.35, pzLin * 0.5), 12.0);
    float fineBed = fbm3Z(vec2(bedY * 4.8 + p.x * 0.4, pzLin * 1.5), 36.0);
    float rockGrain = noise2Z(vec2(p.y * 12.0 + p.x * 5.0, pzLin * 8.0), 192.0);
    float microGrit = noise2Z(vec2(p.y * 26.0 - p.x * 8.0, pzLin * 16.0), 384.0);

    // Subtle dark iron-oxide mineral seams, directional bedding micro-fissures, and fine horizontal bedding planes
    float ironSeam = pow(1.0 - abs(fract(bedY * 1.45 + fbmLayer * 0.65) * 2.0 - 1.0), 5.0);
    float beddingFissure = pow(sat(1.0 - abs(sin(bedY * 9.5 + fineBed * 2.8))), 6.0) * smoothstep(0.35, 0.82, rockGrain);
    float fineLines = 0.5 + 0.5 * sin(bedY * 11.5 + fineBed * 3.2);
    float bandVal = sat(fbmLayer * 0.52 + fineBed * 0.34 + fineLines * 0.14);

    vec3 n = normalize(nIn + vec3((rockGrain - 0.5) * 0.16, (fineBed - 0.5) * 0.30 * stAmp + (fineLines - 0.5) * 0.14 * stAmp - beddingFissure * 0.14, (microGrit - 0.5) * 0.14));

    // Earthy photographic Antelope Canyon sandstone palette: shadowed umber-plum, warm rose-terracotta, burnt sienna, sandy ochre
    vec3 deepUmber = vec3(0.14, 0.068, 0.058);
    vec3 roseTerracotta = vec3(0.42, 0.185, 0.118);
    vec3 burntSienna = vec3(0.64, 0.31, 0.165);
    vec3 paleSandstone = vec3(0.78, 0.54, 0.36);

    vec3 rockAlbedo = mix(deepUmber, roseTerracotta, smoothstep(0.18, 0.56, bandVal));
    rockAlbedo = mix(rockAlbedo, burntSienna, smoothstep(0.46, 0.78, bandVal) * stAmp);
    rockAlbedo = mix(rockAlbedo, paleSandstone, smoothstep(0.74, 0.94, fineBed * 0.65 + fineLines * 0.35) * 0.42 * stAmp);
    rockAlbedo *= (1.0 - ironSeam * 0.38 * stAmp - beddingFissure * 0.24) * (0.76 + 0.36 * rockGrain * 0.6 + 0.16 * microGrit);

    // Dramatic multi-bounce canyon radiosity with cool lavender-violet shadow crevices
    float hFrac = sat(p.y / 9.2);
    float upFace = sat(n.y * 0.58 + 0.42);
    float sideBounce = sat(abs(n.x) * 0.75 + 0.25);
    float slitLight = pow(hFrac, 1.45) * (0.35 + 0.65 * upFace) * (0.55 + 0.75 * sBoost);
    float midRadiosity = exp(-sq((hFrac - 0.50) * 2.2)) * sideBounce * (0.38 + 0.62 * upFace) * bBoost;
    float spotBounce = exp(-length(p - vec3(beamCenterX, 0.18, beamPz)) * 0.36) * (0.30 + 0.70 * sat(-n.y * 0.55 + 0.45)) * sBoost;

    // Deep mauve-violet shadows inside overhanging recesses contrasting warm burnt-sienna bounce
    float alcoveShadow = sat((1.0 - upFace) * 0.76 + (1.0 - hFrac) * 0.46);
    vec3 violetShadow = vec3(0.072, 0.052, 0.125) * (0.48 + 0.85 * alcoveShadow) * shDeep;
    vec3 warmRadiosity = vec3(0.95, 0.38, 0.16) * midRadiosity * 0.88
                       + vec3(2.10, 1.18, 0.58) * slitLight * 1.10
                       + vec3(1.85, 0.82, 0.28) * spotBounce * 1.05;

    float fres = pow(1.0 - sat(dot(n, -ray)), 3.2) * (0.20 + 0.80 * hFrac);
    vec3 col = rockAlbedo * (violetShadow + warmRadiosity) + vec3(0.72, 0.38, 0.20) * fres * bBoost * 0.12;
    return col;
}

// Volumetric midday sunbeam shaft (seamless periodic two-shaft loop), dust motes, and guarded canyon haze
vec3 applySlotAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t, vec2 uv) {
    float sBoost = sat(sunbeam);
    float dAmt = sat(dust);
    float bBoost = 0.45 + 0.95 * sat(bounce);

    vec3 outCol = col;
    // Apply canyon depth haze strictly to solid canyon hits so overhead midday sky slit stays luminous
    if (depth < 39.5) {
        float fog = 1.0 - exp(-max(0.0, depth - 5.0) * 0.032);
        float farFade = smoothstep(26.5, 38.8, depth);
        vec3 fogCol = mix(vec3(0.032, 0.009, 0.008), vec3(0.165, 0.046, 0.018) * bBoost, sat(ray.y * 0.75 + 0.35));
        outCol = mix(col, fogCol, sat(max(fog * 0.56, farFade)));
    }

    // Seamless periodic midday sunbeam column loop (no modulo wrap pop)
    if (sBoost > 0.02 && ray.z > 0.08) {
        float baseIdx = floor((eye.z + zScroll - 10.5) / PERIOD_Z);
        vec3 shaftAcc = vec3(0.0);
        for (int b = 0; b < 2; b++) {
            float beamCenterZ = (baseIdx + float(b)) * PERIOD_Z + 10.5 - zScroll;
            if (beamCenterZ < eye.z - 0.5 || beamCenterZ > eye.z + 25.5) { continue; }
            for (int k = 0; k < 4; k++) {
                float sz = beamCenterZ - 0.54 + float(k) * 0.36;
                float st = (sz - eye.z) / ray.z;
                if (st <= 1.2 || st >= depth || st > 24.5) { continue; }
                float rangeFade = smoothstep(1.8, 4.5, st) * (1.0 - smoothstep(18.0, 24.0, st));
                vec3 sp = eye + ray * st;
                if (sp.y < 0.0 || sp.y > 9.8) { continue; }
                float cx = slotCenterX(sz + zScroll);
                float beamX = cx + 0.32 - (9.2 - sp.y) * 0.10;
                float coneR = mix(0.48, 0.98, sat((9.2 - sp.y) / 9.2));
                float env = exp(-sq((sp.x - beamX) / max(0.24, coneR)));
                float streak = 0.55 + 0.45 * sin((sp.x - beamX) * 8.5 + sp.y * 0.6 + 0.35 * sin(t + float(k)));
                float swirl = 0.62 + 0.38 * noise2(vec2(sp.x * 2.2 + 0.25 * sin(t), sp.y * 1.4 - 0.28 * cos(t)));
                float hFade = smoothstep(0.0, 0.75, sp.y) * (1.0 - smoothstep(8.2, 9.8, sp.y)) * smoothstep(0.0, 0.54, depth - st);
                vec3 beamCol = mix(vec3(1.55, 0.94, 0.46), vec3(2.15, 1.80, 1.28), sat(sp.y / 8.5));
                shaftAcc += beamCol * env * streak * swirl * hFade * rangeFade * 0.14;
            }
        }
        outCol += shaftAcc * sBoost * (0.45 + 0.75 * dAmt);
    }

    // Floating sunlit sandstone dust motes
    if (dAmt > 0.02) {
        vec2 mUV = uv * 24.0 + vec2(0.14 * sin(t), 0.18 * cos(t));
        vec2 mC = floor(mUV);
        vec2 mF = fract(mUV) - vec2(0.5);
        float mH = hash21(mC + vec2(13.0, 37.0));
        if (mH > 0.88) {
            vec2 j = (vec2(hash21(mC + 2.7), hash21(mC + 8.3)) - 0.5) * 0.65;
            float mote = exp(-dot(mF - j, mF - j) * 560.0) * (0.45 + 0.55 * sin(2.0 * t + mH * 30.0));
            outCol += vec3(1.45, 0.96, 0.48) * mote * dAmt * (0.45 + 0.55 * sBoost) * 0.34;
        }
    }
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(sway) - 0.5) * 0.58 + 0.055 * sin(t);
    float altY = 1.62 + (sat(altitude) - 0.5) * 0.82 + 0.03 * cos(2.0 * t);
    vec3 eye = vec3(slotCenterX(zScroll) + swayX, altY, 0.0);
    vec3 lookAt = vec3(slotCenterX(zScroll + 9.0) + swayX * 0.25, 2.58 + (sat(altitude) - 0.5) * 0.35, 11.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.82 + right * uv.x + up * uv.y);

    float tm = 0.24;
    float prevT = tm;
    float bestT = 40.0;
    bool hit = false;
    vec3 hp = eye;
    float matId = 2.0;

    // Progressive step floor with bracketed bisection prevents grazing exhaustion and contour banding
    for (int i = 0; i < 112; i++) {
        if (tm >= 40.0) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 9.8 && ray.y > 0.0) { break; }
        vec2 resS = mapSlot(p, zScroll);
        float hitEps = 0.002 + 0.0004 * tm;
        if (resS.x < hitEps) {
            float lo = prevT;
            float hi = tm;
            for (int b = 0; b < 6; b++) {
                float mid = 0.5 * (lo + hi);
                vec2 mRes = mapSlot(eye + ray * mid, zScroll);
                if (mRes.x < 0.002 + 0.0004 * mid) { hi = mid; } else { lo = mid; }
            }
            bestT = hi;
            hp = eye + ray * hi;
            matId = mapSlot(hp, zScroll).y;
            hit = true;
            break;
        }
        prevT = tm;
        tm += max(0.055 + 0.028 * tm, resS.x * 0.78);
    }

    vec3 col = evalCanyonSlitSky(ray, sat(sunbeam), 0.45 + 0.95 * sat(bounce));
    if (hit) {
        float e = 0.015;
        float d0 = mapSlot(hp, zScroll).x;
        vec3 n = normalize(vec3(
            mapSlot(hp + vec3(e, 0.0, 0.0), zScroll).x - d0,
            mapSlot(hp + vec3(0.0, e, 0.0), zScroll).x - d0,
            mapSlot(hp + vec3(0.0, 0.0, e), zScroll).x - d0
        ) + vec3(1e-6));
        col = shadeSlotSurface(hp, n, matId, ray, zScroll, t);
    }

    col = applySlotAtmosphere(eye, ray, col, bestT, zScroll, t, uv);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

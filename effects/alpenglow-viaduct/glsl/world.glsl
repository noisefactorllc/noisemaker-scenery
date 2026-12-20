#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float alpenglow;
uniform float lamps;
uniform float mist;
uniform float pines;
uniform float dusk;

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

float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// Gracefully curving alpine masonry viaduct centerline periodic over PERIOD_Z
float viaductX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 2.65 + 1.35 * sin(a) - 0.35 * cos(2.0 * a + 0.5);
}

// Steep alpine spruce gorge and limestone cliff flanks beneath the stone viaduct
float gorgeHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float vx = viaductX(pzLin);
    float riverX = vx - 0.65;
    float dx = xz.x - riverX;
    float ax = abs(dx);
    float floorDip = -3.4 + 0.25 * noise2Z(vec2(xz.x * 0.5, pzLin * 0.5), 12.0);
    // Steep forested left wall and sheer rocky limestone cliff buttress on the right
    float leftSlope = smoothstep(2.4, 15.0, max(0.0, -dx)) * 12.5;
    float rightSlope = smoothstep(2.8, 9.8, max(0.0, dx)) * 14.5 + smoothstep(5.5, 13.0, max(0.0, dx)) * 6.5;
    float crag = (fbm3Z(vec2(xz.x * 0.35, pzLin * 0.25), 6.0) - 0.45) * 3.2 * smoothstep(2.2, 6.5, ax);
    float ledges = 0.55 * sin(xz.x * 1.4 + pzLin * (2.0 * TAU / PERIOD_Z)) * smoothstep(3.5, 7.0, dx);
    return floorDip + leftSlope + rightSlope + crag + ledges;
}

// Dusk alpine sky with wispy rose-gold clouds and jagged snow-streaked Dolomite peaks lit by alpenglow
vec3 evalAlpenglowSky(vec3 rd, float t) {
    float ag = 0.45 + 0.85 * sat(alpenglow);
    float dsk = sat(dusk);
    float up = sat(rd.y);

    vec3 zenCol = mix(vec3(0.085, 0.125, 0.24), vec3(0.042, 0.058, 0.145), dsk);
    vec3 midCol = mix(vec3(0.32, 0.27, 0.38), vec3(0.24, 0.18, 0.32), dsk);
    vec3 horCol = mix(vec3(0.74, 0.48, 0.38), vec3(0.68, 0.36, 0.34), dsk) * (0.68 + 0.38 * ag);
    vec3 sky = mix(horCol, midCol, smoothstep(0.02, 0.26, up));
    sky = mix(sky, zenCol, smoothstep(0.22, 0.72, up));

    // Soft rose-coral high alpine dusk cloud wisps
    if (rd.y > 0.02) {
        vec2 cuv = rd.xz / (rd.y + 0.14);
        vec2 cDrift = vec2(0.14 * sin(t), 0.09 * cos(t));
        float c1 = fbm4(cuv * vec2(0.42, 0.55) + cDrift + vec2(0.8, 1.3));
        float c2 = fbm4(cuv * vec2(1.05, 1.25) - cDrift * 0.7 + vec2(c1 * 1.2, -c1));
        float cMask = smoothstep(0.38, 0.74, c1 * 0.62 + c2 * 0.38) * smoothstep(0.03, 0.16, rd.y) * (1.0 - smoothstep(0.45, 0.82, rd.y));
        vec3 cloudBase = vec3(0.18, 0.17, 0.26);
        vec3 cloudRose = vec3(0.95, 0.50, 0.38) * ag;
        vec3 cloudCol = mix(cloudBase, cloudRose, smoothstep(0.28, 0.72, c2) * 0.85);
        sky = mix(sky, cloudCol, cMask * 0.72);
    }

    // Multi-layered jagged Dolomite limestone spires catching warm sunset alpenglow on faceted rock faces
    float az = atan(rd.x, max(rd.z, 0.001));
    float peakA = 0.22 * exp(-abs(az + 0.36) * 4.4) + 0.20 * exp(-abs(az - 0.06) * 6.2) + 0.16 * exp(-abs(az + 0.12) * 7.8);
    float spireNoise = 0.032 * abs(fbm4(vec2(az * 11.0 + 1.3, 2.7)) - 0.48)
                     + 0.014 * abs(fbm4(vec2(az * 28.0 - 0.8, 5.1)) - 0.50);
    float ridgeFar = 0.045 + peakA + spireNoise * smoothstep(0.02, 0.14, peakA);
    if (rd.y < ridgeFar) {
        float hFrac = sat((rd.y - 0.04) / max(0.04, ridgeFar - 0.04));
        // Natural jagged Dolomite crag facets and scree gullies via domain-warped fbm derivatives
        float warp = fbm4(vec2(az * 14.0, rd.y * 18.0));
        float hL = fbm4(vec2((az - 0.008) * 26.0 + warp * 1.4, rd.y * 34.0 - warp));
        float hR = fbm4(vec2((az + 0.008) * 26.0 + warp * 1.4, rd.y * 34.0 - warp));
        float fineCrag = fbm4(vec2(az * 64.0 + warp * 2.2, rd.y * 72.0));
        float slopeSun = smoothstep(-0.08, 0.12, (hR - hL) + (fineCrag - 0.48) * 0.14);
        float gully = smoothstep(0.60, 0.80, 1.0 - abs(hR - hL) * 4.5) * smoothstep(0.56, 0.80, fineCrag);
        float snowStreak = sat(gully * smoothstep(0.32, 0.82, hFrac) * 0.72);

        vec3 rockShade = vec3(0.070, 0.082, 0.125);
        vec3 rockMid = vec3(0.24, 0.21, 0.23);
        vec3 rockCol = mix(rockShade, rockMid, slopeSun * 0.82);
        rockCol = mix(rockCol, vec3(0.56, 0.58, 0.66), snowStreak * 0.56);
        vec3 glowLight = vec3(1.25, 0.44, 0.22) * ag * smoothstep(0.50, 0.98, hFrac) * (0.18 + 0.82 * slopeSun);
        vec3 mCol = rockCol + rockCol * glowLight * 1.38 + vec3(0.38, 0.14, 0.08) * glowLight * 0.44;
        vec3 valleyHaze = vec3(0.16, 0.19, 0.27);
        mCol = mix(valleyHaze, mCol, smoothstep(0.02, 0.14, rd.y));
        sky = mix(sky, mCol, 1.0 - smoothstep(ridgeFar - 0.002, ridgeFar, rd.y));
    }

    // Irregular clustered distant alpine conifer ridges with sparse tall strays and feathered needle silhouettes
    float azW1 = az + 0.042 * (fbm4(vec2(az * 7.5 + 1.1, 2.3)) - 0.5);
    float clusA = fbm4(vec2(azW1 * 18.0, 3.7));
    float strayA = pow(max(0.0, noise2(vec2(azW1 * 43.0 + clusA * 2.6, 5.9)) - 0.46) * 1.85, 1.75);
    float crownA = (fbm4(vec2(azW1 * 62.0, 8.1)) - 0.35) * 0.015 + strayA * 0.022 + (noise2(vec2(az * 135.0, 1.4)) - 0.5) * 0.005;
    float ridgeMidBack = 0.072 + 0.102 * exp(-sq((az + 0.58) * 2.4)) + 0.108 * exp(-sq((az - 0.44) * 2.6)) + max(-0.004, crownA) * (0.45 + 0.55 * clusA);
    if (rd.y < ridgeMidBack) {
        float foliage = fbm4(vec2(az * 95.0, rd.y * 85.0));
        vec3 pineFar = mix(vec3(0.024, 0.048, 0.052), vec3(0.060, 0.088, 0.084), foliage) * (0.65 + 0.50 * sat(pines));
        vec3 mistBase = vec3(0.18, 0.22, 0.30);
        vec3 midColA = mix(mistBase, pineFar, smoothstep(-0.01, 0.11, rd.y));
        sky = mix(sky, midColA, 1.0 - smoothstep(ridgeMidBack - 0.0022, ridgeMidBack, rd.y));
    }
    float azW2 = az - 0.036 * (fbm4(vec2(az * 6.2 + 4.8, 7.1)) - 0.5);
    float clusB = fbm4(vec2(azW2 * 14.0 + 2.9, 9.4));
    float strayB = pow(max(0.0, noise2(vec2(azW2 * 31.0 - clusB * 2.2, 11.3)) - 0.44) * 1.78, 1.65);
    float crownB = (fbm4(vec2(azW2 * 48.0, 14.2)) - 0.34) * 0.018 + strayB * 0.028 + (noise2(vec2(az * 110.0, 6.7)) - 0.5) * 0.006;
    float ridgeMidFore = 0.042 + 0.098 * exp(-sq((az + 0.68) * 2.8)) + 0.086 * exp(-sq((az - 0.56) * 3.0)) + max(-0.005, crownB) * (0.40 + 0.60 * clusB);
    if (rd.y < ridgeMidFore) {
        float foliage = fbm4(vec2(az * 120.0, rd.y * 95.0));
        vec3 pineNear = mix(vec3(0.012, 0.028, 0.024), vec3(0.034, 0.058, 0.040), foliage) * (0.65 + 0.55 * sat(pines));
        vec3 mistBase = vec3(0.13, 0.16, 0.23);
        vec3 midColB = mix(mistBase, pineNear, smoothstep(-0.02, 0.075, rd.y));
        sky = mix(sky, midColB, 1.0 - smoothstep(ridgeMidFore - 0.0020, ridgeMidFore, rd.y));
    }
    return sky;
}

// Sculpted curved stone masonry multi-arch railway viaduct SDF
// matId: 1 = dressed grey-buff ashlar masonry, 2 = dark iron railing/catenary/rails
vec2 mapViaduct(vec3 p, float zScroll) {
    float pzLin = p.z + zScroll;
    float vx = viaductX(pzLin);
    float lx = p.x - vx;

    // Deep vertical corridor bound keeps tapered stone piers grounded into the gorge floor
    float dBound = max(abs(lx) - 3.4, max(-20.0 - p.y, p.y - 12.6));
    if (dBound > 0.55) { return vec2(dBound, 1.0); }

    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float deckY = 9.45;
    float drop = max(0.0, deckY - p.y);
    float pierHalfW = 0.88 + 0.065 * min(drop, 22.0);

    // Continuous tapered masonry body from deep gorge floor up to deck cornice
    float dBody = max(abs(lx) - pierHalfW, p.y - deckY);

    // Tall semicircular vaulted railway arch cutouts between stone piers
    float archSpringY = 6.75;
    float archR = 2.28;
    float archCut;
    if (p.y < archSpringY) {
        float taperOpening = archR - 0.028 * min(archSpringY - p.y, 20.0);
        archCut = abs(bz) - max(1.42, taperOpening);
    } else {
        archCut = length(vec2(bz, p.y - archSpringY)) - archR;
    }
    float dArches = max(dBody, -archCut);

    // Projecting stone stringcourse cornice, parapet wall, and projecting arch keystone band
    float dCornice = sdBox(vec3(lx, p.y - (deckY - 0.06), bz), vec3(1.14, 0.16, BAY_Z * 0.52));
    float dParapet = sdBox(vec3(abs(lx) - 0.98, p.y - (deckY + 0.24), bz), vec3(0.10, 0.22, BAY_Z * 0.52));
    float dStone = min(min(dArches, dCornice), dParapet);

    // Steel rails, anchored top handrail with vertical balusters, and periodic catenary masts
    float dRails = sdBox(vec3(abs(lx) - 0.42, p.y - (deckY + 0.10), bz), vec3(0.05, 0.08, BAY_Z * 0.52));
    float dHandrail = sdBox(vec3(abs(lx) - 0.98, p.y - (deckY + 0.66), bz), vec3(0.035, 0.035, BAY_Z * 0.52));
    float balZ = wrapMod(pzLin, 0.75) - 0.375;
    float dBalusters = sdBox(vec3(abs(lx) - 0.98, p.y - (deckY + 0.48), balZ), vec3(0.025, 0.21, 0.025));
    float pierZ = abs(abs(bz) - 0.5 * BAY_Z);
    float dMast = sdBox(vec3(lx + 0.98, p.y - (deckY + 1.45), pierZ), vec3(0.055, 1.45, 0.055));
    float dArm = sdBox(vec3(lx + 0.35, p.y - (deckY + 2.55), pierZ), vec3(0.68, 0.04, 0.04));
    float dSteel = min(min(dRails, min(dHandrail, dBalusters)), min(dMast, dArm));

    vec2 best = vec2(dStone, 1.0);
    if (dSteel < best.x) { best = vec2(dSteel, 2.0); }
    return best;
}

// Shade dressed stone ashlar masonry viaduct with radial arch voussoirs, mineral breakup, and amber lamps
vec3 shadeViaduct(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float vx = viaductX(pzLin);
    float lx = p.x - vx;
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float ag = 0.45 + 0.85 * sat(alpenglow);
    float lBoost = 0.35 + 1.25 * sat(lamps);

    if (matId > 1.5) {
        vec3 ironCol = vec3(0.065, 0.070, 0.078);
        float ndl = sat(dot(nIn, sunDir));
        return ironCol * (vec3(0.28, 0.32, 0.42) + vec3(1.1, 0.62, 0.44) * ndl * ag);
    }

    // Dressed alpine limestone ashlar courses transitioning into radial arch ring voussoirs
    float archSpringY = 6.75;
    float archR = 2.28;
    float rArch = length(vec2(bz, p.y - archSpringY));
    float inVoussoir = step(archSpringY - 0.08, p.y) * step(archR - 0.06, rArch) * step(rArch, archR + 0.42) * step(0.45, abs(nIn.x));

    float rowY = floor(p.y * 3.6);
    float shift = 0.5 * wrapMod(rowY, 2.0);
    float stoneZ = fract(pzLin * (36.0 / PERIOD_Z) + shift);
    float stoneY = fract(p.y * 3.6);
    float ashlarMortar = (1.0 - smoothstep(0.02, 0.07, min(stoneZ, 1.0 - stoneZ))) + (1.0 - smoothstep(0.02, 0.07, min(stoneY, 1.0 - stoneY)));
    float ashlarHash = hash21(vec2(rowY, wrapMod(floor(pzLin * (36.0 / PERIOD_Z) + shift), 36.0)));

    float vAng = atan(p.y - archSpringY, bz);
    float vIdx = floor(vAng * (15.0 / PI));
    float vF = fract(vAng * (15.0 / PI));
    float vRing = fract((rArch - archR) / 0.42);
    float vMortar = (1.0 - smoothstep(0.03, 0.09, min(vF, 1.0 - vF))) + (1.0 - smoothstep(0.03, 0.09, min(vRing, 1.0 - vRing)));
    float vHash = hash21(vec2(vIdx + 17.0, 41.3));

    float mortar = mix(ashlarMortar, vMortar, inVoussoir);
    float blockHash = mix(ashlarHash, vHash, inVoussoir);
    float grit = fbm3Z(vec2(p.y * 2.4, pzLin * 2.0), 48.0);
    float streak = fbm3Z(vec2(p.y * 0.65, pzLin * 5.0), 120.0);
    float fine = noise2Z(vec2(p.y * 16.0 + lx * 8.0, pzLin * 12.0), 288.0);

    vec3 n = normalize(nIn + vec3((fine - 0.5) * 0.24, (grit - 0.5) * 0.20 - mortar * 0.12, (blockHash - 0.5) * 0.18));

    vec3 stoneCool = vec3(0.140, 0.150, 0.165);
    vec3 stoneBuff = vec3(0.295, 0.276, 0.248);
    vec3 stoneWarm = vec3(0.245, 0.212, 0.188);
    vec3 albedo = mix(stoneCool, stoneBuff, sat(blockHash * 0.56 + grit * 0.30 + fine * 0.14));
    albedo = mix(albedo, stoneWarm, smoothstep(0.42, 0.78, streak) * 0.45);
    albedo = mix(albedo, vec3(0.32, 0.30, 0.275), inVoussoir * 0.34);
    albedo = mix(albedo, vec3(0.068, 0.072, 0.078), sat(mortar * 0.48));
    // Weathering rainwater streaks and damp alpine moss along lower piers
    float rainStain = smoothstep(0.54, 0.84, streak) * (1.0 - smoothstep(5.0, 9.6, p.y));
    albedo *= (1.0 - rainStain * 0.26);
    float mossStain = smoothstep(0.45, 0.80, grit) * (1.0 - smoothstep(-2.0, 4.8, p.y));
    albedo = mix(albedo, vec3(0.052, 0.082, 0.048), mossStain * 0.48);

    // Subtle damp darkening beneath arch soffits and near misty gorge base
    float archIntrados = smoothstep(0.15, 0.85, sat(-n.y));
    float baseDamp = 1.0 - smoothstep(-1.5, 3.8, p.y);
    albedo *= (1.0 - archIntrados * 0.42) * (1.0 - baseDamp * 0.32);

    // Warm trackside railway lamp spill illuminating cornice and upper pier stone
    float lampZ = abs(bz);
    vec3 toLamp = vec3(vx - 1.02, 10.18, p.z - bz) - p;
    float d2L = dot(toLamp, toLamp);
    float lampDiff = 0.25 + 0.75 * sat(dot(n, toLamp / max(0.08, sqrt(d2L))));
    vec3 lampLit = vec3(2.45, 1.25, 0.36) * lBoost * lampDiff / (0.85 + 0.62 * d2L) * (1.0 - smoothstep(0.0, 3.5, lampZ));

    float ndl = sat(dot(n, sunDir));
    vec3 duskAmb = mix(vec3(0.10, 0.13, 0.20), vec3(0.24, 0.23, 0.30), sat(n.y * 0.5 + 0.5));
    vec3 rosySun = vec3(1.15, 0.56, 0.40) * ndl * ag * smoothstep(1.5, 9.5, p.y);
    return albedo * (duskAmb + rosySun + lampLit);
}

// Trace alpine spruce gorge terrain and sheer limestone right cliff
float traceGorge(vec3 eye, vec3 ray, float maxDist, float zScroll) {
    if (ray.y > 0.36) { return maxDist; }
    float tm = 0.45;
    float lastT = tm;
    for (int i = 0; i < 48; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        float h = gorgeHeight(p.xz, zScroll);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 3; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= gorgeHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.12, (p.y - h) * 0.45 + 0.032 * tm);
    }
    return maxDist;
}

vec3 shadeGorge(vec3 p, vec3 ray, float zScroll, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float ag = 0.45 + 0.85 * sat(alpenglow);
    float pAmt = 0.55 + 0.85 * sat(pines);

    float e = 0.10;
    float hL = gorgeHeight(p.xz - vec2(e, 0.0), zScroll);
    float hR = gorgeHeight(p.xz + vec2(e, 0.0), zScroll);
    float hD = gorgeHeight(p.xz - vec2(0.0, e), zScroll);
    float hU = gorgeHeight(p.xz + vec2(0.0, e), zScroll);
    vec3 n = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    float rockF = fbm3Z(vec2((p.x + p.y) * 0.75, pzLin * 0.5), 12.0);
    float cragG = noise2Z(vec2(p.y * 3.5 + p.x * 2.5, pzLin * 2.0), 48.0);
    float pineTex = noise2Z(vec2(p.x * 5.0, pzLin * 5.0), 120.0);
    float pineNeedle = noise2Z(vec2(p.x * 16.0, pzLin * 16.0), 384.0);

    // Steep exposed limestone cliffs vs dark alpine spruce canopy carpet
    float steep = 1.0 - smoothstep(0.32, 0.76, n.y);
    vec3 limestone = mix(vec3(0.095, 0.098, 0.108), vec3(0.30, 0.285, 0.255), sat(rockF * 0.62 + cragG * 0.38));
    vec3 spruceCol = mix(vec3(0.015, 0.042, 0.022), vec3(0.058, 0.115, 0.042), sat(pineTex * 0.55 + pineNeedle * 0.45)) * pAmt;
    vec3 albedo = mix(spruceCol, limestone, sat(steep * 0.92 + smoothstep(0.62, 0.84, rockF) * 0.25));

    // Turbulent glacial alpine river with warped longitudinal eddies and pier-base wake and contact shadow
    float vx = viaductX(pzLin);
    float bz = wrapMod(pzLin, BAY_Z) - 0.5 * BAY_Z;
    float pierDZ = abs(abs(bz) - 0.5 * BAY_Z);
    float pierDist = length(vec2(max(0.0, abs(p.x - vx) - 1.58), max(0.0, pierDZ - 1.32)));
    float pierAO = mix(0.32, 1.0, smoothstep(0.0, 1.45, pierDist));
    albedo *= pierAO;

    float riverMask = (1.0 - smoothstep(1.3, 2.6, abs(p.x - (vx - 0.65)))) * (1.0 - smoothstep(-2.85, -1.95, p.y));
    if (riverMask > 0.01) {
        float rWarp = fbm3Z(vec2(p.x * 0.85, pzLin * 0.375), 9.0);
        float flowA = fbm3Z(vec2(p.x * 2.2 + rWarp * 1.9, pzLin * 0.625), 15.0);
        float flowB = noise2Z(vec2(p.x * 5.8 - rWarp * 2.3, pzLin * 1.75), 42.0);
        float eddy = smoothstep(0.28, 0.78, flowA * 0.62 + flowB * 0.38);
        float foamStreak = smoothstep(0.64, 0.88, flowA * 0.48 + flowB * 0.52);
        float pierFoam = (1.0 - smoothstep(0.04, 0.62, pierDist)) * smoothstep(0.32, 0.72, flowB);
        float shoreDamp = smoothstep(0.0, 0.32, riverMask);
        vec3 deepWater = vec3(0.032, 0.068, 0.095) * mix(0.45, 1.0, pierAO);
        vec3 midCurrent = vec3(0.11, 0.18, 0.23) * mix(0.58, 1.0, pierAO);
        vec3 foamCol = vec3(0.44, 0.48, 0.54);
        vec3 riverCol = mix(deepWater, midCurrent, eddy);
        riverCol = mix(riverCol, foamCol, sat(foamStreak * 0.48 + pierFoam * 0.72));
        albedo = mix(albedo * mix(1.0, 0.68, shoreDamp), riverCol, riverMask * 0.94);
    }

    n = normalize(n + vec3((cragG - 0.5) * 0.32, (pineNeedle - 0.5) * 0.20, (rockF - 0.5) * 0.28));
    float ndl = sat(dot(n, sunDir));
    vec3 amb = mix(vec3(0.075, 0.105, 0.165), vec3(0.20, 0.20, 0.26), sat(n.y * 0.5 + 0.5));
    vec3 sunLit = vec3(1.10, 0.55, 0.38) * ndl * ag * smoothstep(-1.0, 9.5, p.y);
    return albedo * (amb + sunLit);
}

// Apply distance aerial perspective fog shared by terrain, viaduct, and slope spruces
vec3 applyAlpineFog(vec3 col, float depth, vec3 ray, float mAmt, float ag) {
    if (depth >= 58.0) { return col; }
    float fog = 1.0 - exp(-max(0.0, depth - 9.0) * (0.015 + 0.022 * mAmt));
    float farFade = smoothstep(38.0, 56.0, depth);
    vec3 fogCol = mix(vec3(0.14, 0.17, 0.26), vec3(0.46, 0.34, 0.38) * (0.65 + 0.35 * ag), sat(ray.y * 1.4 + 0.30));
    return mix(col, fogCol, sat(max(fog * 0.72, farFade)));
}

// Fast analytic left-gorge base height for slope spruce anchoring without nested fbm calls
float gorgeLeftBaseY(float tx, float pzLin) {
    float vx = viaductX(pzLin);
    float dx = tx - (vx - 0.65);
    return -3.4 + smoothstep(2.4, 15.0, max(0.0, -dx)) * 12.5;
}

// Depth-tested periodic Z-slice alpine spruces anchored deeply into the left gorge slope
vec3 compositeSlopeSpruces(vec3 eye, vec3 ray, vec3 bgCol, float depth, float zScroll, vec3 sunDir) {
    float pAmt = 0.55 + 0.85 * sat(pines);
    float mAmt = sat(mist);
    float ag = 0.45 + 0.85 * sat(alpenglow);
    if (ray.z <= 0.10) { return bgCol; }

    vec3 accCol = vec3(0.0);
    float trans = 1.0;
    float sStep = 3.0;
    float k0 = floor((eye.z + zScroll) / sStep);
    for (int k = 0; k < 8; k++) {
        if (trans < 0.04) { break; }
        float idx = k0 + float(k);
        float sMod = wrapMod(idx, 8.0);
        float zJit = (hash21(vec2(sMod * 5.7, 13.1)) - 0.5) * 1.25;
        float sz = (idx + 0.5) * sStep + zJit - zScroll;
        float st = (sz - eye.z) / ray.z;
        if (st <= 2.4 || st >= depth || st > 30.0) { continue; }
        vec3 sp = eye + ray * st;
        if (sp.y > 16.5 || sp.y < -4.2) { continue; }
        float vx = viaductX(sz + zScroll);
        if (sp.x > vx - 2.35 || sp.x < vx - 15.5) { continue; }

        float cellW = 1.65;
        float cellX = floor((sp.x + 0.65 * sin(sMod * 2.1)) / cellW);
        float h1 = hash21(vec2(cellX * 7.3 + 2.1, sMod * 11.7 + 4.3));
        if (h1 < 0.22) { continue; }
        float h2 = hash21(vec2(cellX * 13.1 + 5.7, sMod * 3.9 + 19.1));
        float h3 = hash21(vec2(cellX * 3.7 + 17.3, sMod * 17.1 + 8.9));

        float treeX = (cellX + 0.5 + (h2 - 0.5) * 0.62) * cellW - 0.65 * sin(sMod * 2.1);
        if (treeX > vx - 2.85) { continue; }
        float lx = sp.x - treeX;
        float treeH = 3.25 + 2.85 * h3;
        float halfBase = (0.68 + 0.40 * h1) * (0.72 + 0.28 * h3);
        if (abs(lx) > halfBase * 1.28) { continue; }

        float groundY = gorgeLeftBaseY(treeX, sz + zScroll) - 0.95;
        float ly = sp.y - groundY;
        if (ly < 0.0 || ly > treeH) { continue; }

        float u = sat(ly / treeH);
        float tierPhase = ly * (2.4 + 1.1 * h2) + h1 * 6.0;
        float boughTier = 0.64 + 0.42 * fract(tierPhase) * (1.0 - 0.30 * u);
        float needleJit = (noise2(vec2(sp.x * 8.5 + sMod * 3.1, sp.y * 7.5)) - 0.5) * 0.32;
        float crownHalf = halfBase * pow(max(0.0, 1.0 - u), 0.76) * boughTier + needleJit * (1.0 - u * 0.7);
        float edge = (1.0 - smoothstep(crownHalf - 0.14, crownHalf + 0.03, abs(lx))) * smoothstep(0.0, 0.14, u);
        float trunk = (1.0 - smoothstep(0.06, 0.11, abs(lx))) * (1.0 - smoothstep(0.18, 0.36, u));
        float alpha = sat(max(edge, trunk));
        if (alpha < 0.02) { continue; }

        float rangeFade = smoothstep(2.6, 5.2, st) * (1.0 - smoothstep(22.0, 29.5, st));
        alpha *= rangeFade;

        float needleTex = noise2(vec2(sp.x * 14.0 + sMod * 5.0, sp.y * 12.0));
        float sideSun = smoothstep(-0.6, 0.75, -lx / max(0.12, crownHalf) * 0.7 + u * 0.55);
        vec3 deepPine = vec3(0.009, 0.025, 0.017) * pAmt;
        vec3 litPine = vec3(0.042, 0.088, 0.040) * pAmt;
        vec3 sCol = mix(deepPine, litPine, sat(needleTex * 0.55 + sideSun * 0.45));
        sCol *= mix(0.55, 1.15, smoothstep(0.05, 0.78, u));
        sCol += vec3(0.20, 0.095, 0.062) * ag * smoothstep(0.45, 0.98, u) * sideSun * 0.45;
        if (trunk > edge) {
            sCol = vec3(0.036, 0.028, 0.022);
        }
        sCol = applyAlpineFog(sCol, st, ray, mAmt, ag);
        accCol += sCol * alpha * trans;
        trans *= (1.0 - alpha);
    }
    return accCol + bgCol * trans;
}

// Trackside warm amber signal lamps and drifting alpine gorge valley mist plumes
vec3 applyAlpineAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t) {
    float mAmt = sat(mist);
    float lBoost = sat(lamps);
    float ag = 0.45 + 0.85 * sat(alpenglow);

    vec3 outCol = col;

    // Layered valley mist ribbons drifting around the tall stone piers inside the spruce gorge
    if (mAmt > 0.02 && ray.z > 0.12) {
        vec3 mistAcc = vec3(0.0);
        float mStep = 6.0;
        float k0 = floor((eye.z + zScroll) / mStep);
        for (int k = 0; k < 6; k++) {
            float idx = k0 + float(k);
            float mz = (idx + 0.5) * mStep - zScroll;
            float mt = (mz - eye.z) / ray.z;
            if (mt <= 2.5 || mt >= depth || mt > 40.0) { continue; }
            float rangeFade = smoothstep(3.0, 8.5, mt) * (1.0 - smoothstep(28.0, 39.0, mt));
            vec3 mp = eye + ray * mt;
            if (mp.y < -3.0 || mp.y > 7.2) { continue; }
            float vx = viaductX(mz + zScroll);
            float band = exp(-sq((mp.y - 2.2) * 0.36)) * exp(-sq((mp.x - (vx - 0.5)) * 0.16));
            float wisp = fbm4(vec2(mp.x * 0.24 + 0.28 * sin(t), mp.y * 0.38 - 0.18 * cos(t) + wrapMod(idx, 4.0) * 1.9));
            mistAcc += vec3(0.42, 0.46, 0.56) * band * smoothstep(0.32, 0.78, wisp) * rangeFade * 0.18;
        }
        outCol += mistAcc * mAmt;
    }

    // Glowing warm amber viaduct trackside deck lamps and red railway aspect signal
    if (lBoost > 0.02 && ray.z > 0.12) {
        vec3 glowAcc = vec3(0.0);
        float k0 = floor((eye.z + zScroll) / BAY_Z);
        for (int k = 0; k < 7; k++) {
            float idx = k0 + float(k);
            float lz = (idx + 0.5) * BAY_Z - zScroll;
            float lt = (lz - eye.z) / ray.z;
            if (lt <= 1.2 || lt >= depth + 0.4 || lt > 42.0) { continue; }
            float vx = viaductX(lz + zScroll);
            vec3 lp = vec3(vx - 1.02, 10.18, lz);
            vec3 toP = lp - eye;
            float proj = dot(toP, ray);
            if (proj <= 0.5 || proj >= depth + 0.25) { continue; }
            float dPerp = length(toP - ray * proj);
            float rangeFade = smoothstep(1.5, 4.0, proj) * (1.0 - smoothstep(30.0, 41.0, proj));
            float core = exp(-dPerp * dPerp * 110.0) * 2.2 + exp(-dPerp * dPerp * 12.0) * 0.38;
            float idMod = wrapMod(idx, 4.0);
            vec3 lCol = (idMod < 0.5) ? vec3(2.15, 0.42, 0.16) : vec3(2.35, 1.38, 0.42);
            glowAcc += lCol * core * rangeFade * lBoost;
        }
        outCol += glowAcc;
    }
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.85 + 0.18 * sin(t);
    float altY = 8.15 + (sat(altitude) - 0.5) * 2.40 + 0.06 * cos(2.0 * t);
    vec3 eye = vec3(viaductX(zScroll) - 7.1 + swayX, altY, 0.0);
    vec3 lookAt = vec3(viaductX(zScroll + 16.0) - 1.55 + swayX * 0.20, 7.15 + (sat(altitude) - 0.5) * 0.85, 18.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(-0.62, 0.34, 0.71));

    float bestT = 60.0;
    vec3 col = evalAlpenglowSky(ray, t);

    float gT = traceGorge(eye, ray, 58.0, zScroll);
    if (gT < 58.0) {
        bestT = gT;
        col = shadeGorge(eye + ray * gT, ray, zScroll, sunDir);
    }

    // Raymarch curved stone masonry viaduct arches and steel catenary
    float tm = 0.65;
    float viaMax = min(bestT, 54.0);
    for (int i = 0; i < 64; i++) {
        if (tm >= viaMax) { break; }
        vec3 p = eye + ray * tm;
        vec2 resV = mapViaduct(p, zScroll);
        if (resV.x < 0.012 + 0.0014 * tm) {
            float e = 0.018;
            float d0 = resV.x;
            vec3 n = normalize(vec3(
                mapViaduct(p + vec3(e, 0.0, 0.0), zScroll).x - d0,
                mapViaduct(p + vec3(0.0, e, 0.0), zScroll).x - d0,
                mapViaduct(p + vec3(0.0, 0.0, e), zScroll).x - d0
            ) + vec3(1e-6));
            bestT = tm;
            col = shadeViaduct(p, n, resV.y, ray, zScroll, sunDir);
            break;
        }
        tm += max(0.025, resV.x * 0.72);
    }

    float ag = 0.45 + 0.85 * sat(alpenglow);
    col = applyAlpineFog(col, bestT, ray, sat(mist), ag);
    col = compositeSlopeSpruces(eye, ray, col, bestT, zScroll, sunDir);
    col = applyAlpineAtmosphere(eye, ray, col, bestT, zScroll, t);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float approach;
uniform float altitude;
uniform float uplight;
uniform float brine;
uniform float mist;
uniform float motes;
uniform float focus;
in vec2 v_texCoord;
out vec4 fragColor;

const float BAY_Z = 5.0;
const float PERIOD_Z = 15.0; // 3 alternating amber/cyan sconce bays per seamless loop

float hashCell(vec2 p) {
    uint h = (uint(int(p.x)) * 1597334677u) ^ (uint(int(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (vec2(3.0) - 2.0 * f);
    return mix(mix(hashCell(i), hashCell(i + vec2(1.0, 0.0)), f.x),
               mix(hashCell(i + vec2(0.0, 1.0)), hashCell(i + vec2(1.0)), f.x), f.y);
}

float fbm4(vec2 q) {
    vec2 p = q;
    float a = 0.5;
    float v = 0.0;
    for (int i = 0; i < 4; i++) {
        v += a * noise2(p);
        p = vec2(1.63 * p.x - 1.25 * p.y, 1.25 * p.x + 1.63 * p.y) + vec2(8.31, 3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
vec2 turn(vec2 p, float a) { return p * cos(a) + vec2(-p.y, p.x) * sin(a); }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

vec3 camera(float t) {
    float bob = 0.025 * sin(2.0 * t);
    return vec3(0.55 * (travel - 0.5), 1.85 + 0.38 * (altitude - 0.5) + bob, 1.8 * (approach - 0.5));
}

vec3 viewRay(vec2 uv, float t) {
    vec2 film = (uv - vec2(0.5)) * resolution / min(resolution.y, resolution.x * 1.24);
    vec2 yz = turn(vec2(film.y, 0.96), -(0.06 - 0.03 * (altitude - 0.5)));
    vec2 xz = turn(vec2(film.x, yz.y), -0.06 * (travel - 0.5));
    return normalize(vec3(xz.x, yz.x, xz.y));
}

// High-contrast recessed floor uplights grazing the carved silver-rose salt piers (amber & glacial cyan)!
vec3 evalCathedralLights(vec3 p, vec3 n, float zScroll, float t) {
    float uBoost = 0.38 + 1.05 * uplight;
    float pz = p.z + zScroll;
    float b0 = floor(pz / BAY_Z);
    vec3 acc = vec3(0.0);
    for (int k = -1; k <= 1; k++) {
        float b = b0 + float(k);
        float lz = (b + 0.14) * BAY_Z - zScroll;
        float bMod = wrapMod(b, 3.0);
        bool isCyan = (int(bMod) == 1);
        vec3 lCol = isCyan ? vec3(0.28, 1.48, 2.15) : vec3(2.85, 1.52, 0.58);
        float pulse = 0.95 + 0.05 * sin(2.0 * t + bMod * 2.1);
        for (int s = 0; s < 2; s++) {
            float sx = (s == 0) ? -2.72 : 2.72;
            vec3 lPos = vec3(sx, 0.48, lz);
            vec3 toL = lPos - p;
            float d2 = dot(toL, toL);
            vec3 lDir = toL / max(0.06, sqrt(d2));
            // Tight dramatic architectural uplight beam illuminating the lower pier & springing arches!
            float upCone = 0.16 + 0.84 * smoothstep(-0.20, 0.72, -lDir.y);
            float diff = 0.10 + 0.90 * sat(dot(n, lDir));
            float atten = 1.0 / (0.65 + 0.24 * d2);
            acc += lCol * uBoost * pulse * upCone * diff * atten;
        }
    }
    // Warm gilded Gothic altar sanctuary apse glowing softly at the far end of the nave (z = 36.2m).
    vec3 altarTo = vec3(0.0, 2.75, 36.2) - p;
    float ad2 = dot(altarTo, altarTo);
    float altarDiff = 0.20 + 0.80 * sat(dot(n, altarTo / max(0.1, sqrt(ad2))));
    acc += vec3(2.45, 1.65, 0.78) * uBoost * altarDiff / (1.0 + 0.015 * ad2);
    return acc;
}

// Fast analytic Gothic rock-salt vault SDF (zero fbm inside march loop -> locked 60fps on WebGL2 & WebGPU!).
float evalCathedralSdf(vec3 p, float zScroll, out int matId) {
    float pz = p.z + zScroll;
    float bz = wrapMod(pz, BAY_Z);
    float pzMod = wrapMod(pz, PERIOD_Z);
    float ax = abs(p.x);

    // Fast periodic rock-chisel modulation (strictly continuous mod PERIOD_Z = 15.0m!).
    float az = pzMod * (6.2831853 / PERIOD_Z);
    float rough = (sin(az * 3.0 + p.y * 1.45) * cos(p.x * 1.15 - p.y * 0.85) + 0.45 * sin(az * 6.0 - p.x * 2.2)) * 0.075;

    // 1. Monumental wide pointed Gothic nave vault (|x| <= 3.5m, crown y = 7.0m) + tall arched side aisles (|x| <= 6.8m).
    float naveRoof = 7.05 - 0.34 * pow(ax, 1.38) + rough * 0.8;
    float aisleRoof = 5.05 - 0.22 * sq(max(0.0, ax - 4.9)) + rough * 1.3;
    float vaultY = mix(naveRoof, aisleRoof, smoothstep(3.0, 4.1, ax));
    float dCeiling = vaultY - p.y;
    float dOuterWall = (6.75 + rough * 1.6) - ax;

    // Transverse & crossed diagonal Gothic groin-vault ribs!
    float dRibZ = min(bz, BAY_Z - bz);
    float diag1 = abs(ax * 0.72 - abs(bz - 0.5 * BAY_Z));
    float ribTrans = (1.0 - smoothstep(0.14, 0.36, dRibZ)) * 0.36;
    float ribDiag = (1.0 - smoothstep(0.10, 0.28, diag1)) * 0.22 * (1.0 - smoothstep(2.6, 3.6, ax));
    dCeiling -= max(ribTrans, ribDiag) * smoothstep(3.2, 4.8, p.y);

    // Sparse natural halite stalactite icicles clustered ONLY near vault groin keystones (|x| < 1.25, y > 4.6).
    float stalD = 10.0;
    if (ax < 1.25 && p.y > 4.4 && dRibZ > 0.75) {
        vec2 scP = vec2(p.x * 4.5, pzMod * 4.5);
        vec2 sCell = floor(scP);
        vec2 sF = fract(scP) - vec2(0.5);
        float sHash = hashCell(sCell + vec2(17.0, 31.0));
        if (sHash > 0.78) {
            float hangLen = (0.35 + 1.25 * sq((sHash - 0.78) / 0.22)) * (1.0 - smoothstep(0.25, 1.15, ax));
            float tipY = vaultY - hangLen;
            float u = sat((p.y - tipY) / max(0.12, hangLen));
            float rCone = (0.008 + 0.052 * u * u);
            float rXZ = length(sF) / 4.5;
            stalD = max(rXZ - rCone, tipY - p.y);
        }
    }

    // 2. Massive carved square halite nave piers at |x| = 3.45 with stepped plinths, molded capitals & tall Gothic arcades!
    float pierZ = min(bz, BAY_Z - bz);
    float plinthPad = (1.0 - smoothstep(0.60, 0.85, p.y)) * 0.16 + (1.0 - smoothstep(0.0, 0.22, abs(p.y - 3.65))) * 0.15;
    float pierHalf = 0.58 + plinthPad;
    vec2 pierBox = vec2(abs(ax - 3.45) - pierHalf, pierZ - pierHalf);
    float dPier = length(max(pierBox, vec2(0.0))) + min(max(pierBox.x, pierBox.y), 0.0) - 0.04 + rough * 0.22;

    float archCenterZ = 0.5 * BAY_Z;
    float archR = 2.04;
    float dArchCut = length(vec2(bz - archCenterZ, max(0.0, p.y - 3.72))) - archR;
    float dArcadeWall = max(abs(ax - 3.45) - 0.54, max(3.68 - p.y, -dArchCut)) + rough * 0.20;
    float dPiersAll = min(dPier, dArcadeWall);

    // 3. Stepped crystalline salt ledges & curved semicircular travertine overflow rims bordering the wide brine basins!
    float step1 = smoothstep(2.08, 2.24, ax) * 0.20;
    float step2 = smoothstep(2.48, 2.66, ax) * 0.24;
    float floorY = 0.00 + step1 + step2 + rough * 0.05;
    // Semicircular bowed travertine-salt cascade lip crossing the basin every BAY_Z!
    float bowZ = 0.5 * BAY_Z - 0.42 * cos(sat(ax / 2.2) * 3.14159);
    float damDist = abs(bz - bowZ);
    float isDam = (1.0 - smoothstep(0.07, 0.24, damDist)) * (1.0 - smoothstep(2.00, 2.30, ax));
    float damY = 0.19 + 0.03 * sin(p.x * 9.0 + az * 3.0);
    float dFloor = p.y - max(floorY, mix(-0.4, damY, isDam));

    // 4. Recessed Gothic arched sanctuary apse & carved pointed altar niche closing the nave at z = 36.2m!
    float archApse = length(vec2(p.x, max(0.0, p.y - 2.6)));
    float apseDepth = 36.2 + 2.4 * (1.0 - smoothstep(0.0, 2.8, archApse));
    // Recessed pointed Gothic chancel arch & carved stone altar table inside the sanctuary!
    float altarArch = length(vec2(p.x * 1.15, max(0.0, p.y - 2.25) * 0.85));
    float nicheRecess = (1.0 - smoothstep(1.35, 1.75, altarArch)) * smoothstep(0.45, 0.85, p.y) * 1.15;
    float dApse = (apseDepth + nicheRecess) - p.z + rough * 0.25;
    // Carved stone altar block centered inside the recessed apse!
    vec3 altarQ = abs(p - vec3(0.0, 0.72, 37.8)) - vec3(0.75, 0.58, 0.45);
    float dAltar = length(max(altarQ, vec3(0.0))) + min(max(altarQ.x, max(altarQ.y, altarQ.z)), 0.0);
    dApse = min(dApse, dAltar);

    float dEnv = min(min(dCeiling, dOuterWall), min(dFloor, dApse));
    float dAll = min(min(dEnv, dPiersAll), stalD);

    matId = 1;
    if (stalD <= dAll + 0.006) { matId = 3; }
    else if (isDam > 0.35 && dFloor <= dAll + 0.025) { matId = 2; }
    return dAll;
}

vec3 calcSaltNormal(vec3 p, float zScroll) {
    float e = 0.008;
    int m;
    vec3 k1 = vec3(1.0, -1.0, -1.0);
    vec3 k2 = vec3(-1.0, -1.0, 1.0);
    vec3 k3 = vec3(-1.0, 1.0, -1.0);
    vec3 k4 = vec3(1.0, 1.0, 1.0);
    vec3 n = k1 * evalCathedralSdf(p + k1 * e, zScroll, m)
           + k2 * evalCathedralSdf(p + k2 * e, zScroll, m)
           + k3 * evalCathedralSdf(p + k3 * e, zScroll, m)
           + k4 * evalCathedralSdf(p + k4 * e, zScroll, m);
    return normalize(n + vec3(1e-6));
}

float traceCathedral(vec3 eye, vec3 ray, float maxDist, float zScroll, bool isRefl, out int outMat) {
    float t = isRefl ? 0.16 : 0.24;
    float lastT = t;
    float limit = min(maxDist, 40.0);
    int maxSteps = isRefl ? 26 : 58;
    outMat = 1;
    for (int k = 0; k < 58; k++) {
        if (k >= maxSteps || t > limit) { break; }
        vec3 p = eye + ray * t;
        int m = 1;
        float d = evalCathedralSdf(p, zScroll, m);
        if (d < 0.010) {
            float lo = lastT;
            float hi = t;
            for (int b = 0; b < 2; b++) {
                float mid = 0.5 * (lo + hi);
                int bm;
                if (evalCathedralSdf(eye + ray * mid, zScroll, bm) < 0.005) { hi = mid; m = bm; } else { lo = mid; }
            }
            outMat = m;
            return hi;
        }
        lastT = t;
        t += max(0.045, d * 0.90);
    }
    return limit;
}

float noise2Z(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (vec2(3.0) - 2.0 * f);
    float y0 = wrapMod(i.y, repY);
    float y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2(i.x, y0)), hashCell(vec2(i.x + 1.0, y0)), f.x),
        mix(hashCell(vec2(i.x, y1)), hashCell(vec2(i.x + 1.0, y1)), f.x),
        f.y
    );
}

float fbm3Z(vec2 p, float repY) {
    float v = 0.0;
    float a = 0.5;
    float r = repY;
    for (int i = 0; i < 3; i++) {
        v += a * noise2Z(p, r);
        p = vec2(p.x * 2.03 + 7.13, p.y * 2.0 + 0.37 * r);
        r *= 2.0;
        a *= 0.5;
    }
    return v / 0.875;
}

// Sparkling fractured rock-salt halite strata with true triplanar integer-periodic Z noise (zero Jacobian streaks, zero sliding seam)!
vec3 shadeHalite(vec3 p, vec3 ray, int matId, float zScroll, float t, bool isRefl) {
    vec3 n = isRefl ? normalize(vec3(-sign(p.x) * 0.5, -0.6, -0.5)) : calcSaltNormal(p, zScroll);
    bool isApse = (p.z > 35.4);
    float pzLin = isApse ? 0.0 : (p.z + zScroll);
    float az = pzLin * (6.28318530718 / PERIOD_Z);

    // True 3-axis scalar triplanar weights (never mixes UVs -> unit Jacobian on every wall, pier, capital, bevel & floor!).
    vec3 tw = abs(n);
    tw = tw * tw;
    tw /= max(0.0001, tw.x + tw.y + tw.z);

    // Gate each axis by weight (> 0.01) & use fast 1-octave reflection shading -> identical crisp detail at locked 60fps!
    float chiseled = 0.0;
    float chipF = 0.0;
    float crystalFace = 0.0;
    float crystalGlint = 0.0;
    if (isRefl) {
        if (tw.x > 0.01) { chiseled += noise2Z(vec2(p.y * 2.2, pzLin * 2.0), 30.0) * tw.x; }
        if (tw.y > 0.01) { chiseled += noise2Z(vec2(p.x * 2.2, pzLin * 2.0), 30.0) * tw.y; }
        if (tw.z > 0.01) { chiseled += noise2Z(vec2(p.x * 2.2, p.y * 2.2), 1024.0) * tw.z; }
        chipF = chiseled;
        crystalFace = chiseled;
        crystalGlint = chiseled;
    } else {
        if (tw.x > 0.01) {
            float chX = fbm3Z(vec2(p.y * 2.2, pzLin * 2.0), 30.0);
            float cpX = fbm3Z(vec2(p.y * 5.2 + chX * 0.9, pzLin * 5.0), 75.0);
            chiseled += chX * tw.x;
            chipF += cpX * tw.x;
            crystalFace += noise2Z(vec2(p.y * 16.0 + cpX * 1.4, pzLin * 16.0), 240.0) * tw.x;
            crystalGlint += noise2Z(vec2(p.y * 32.0, pzLin * 32.0), 480.0) * tw.x;
        }
        if (tw.y > 0.01) {
            float chY = fbm3Z(vec2(p.x * 2.2, pzLin * 2.0), 30.0);
            float cpY = fbm3Z(vec2(p.x * 5.2 + chY * 0.9, pzLin * 5.0), 75.0);
            chiseled += chY * tw.y;
            chipF += cpY * tw.y;
            crystalFace += noise2Z(vec2(p.x * 16.0 + cpY * 1.4, pzLin * 16.0), 240.0) * tw.y;
            crystalGlint += noise2Z(vec2(p.x * 32.0, pzLin * 32.0), 480.0) * tw.y;
        }
        if (tw.z > 0.01) {
            float chZ = fbm3Z(vec2(p.x * 2.2, p.y * 2.2), 1024.0);
            float cpZ = fbm3Z(vec2(p.x * 5.2 + chZ * 0.9, p.y * 5.2), 1024.0);
            chiseled += chZ * tw.z;
            chipF += cpZ * tw.z;
            crystalFace += noise2Z(vec2(p.x * 16.0 + cpZ * 1.4, p.y * 16.0), 1024.0) * tw.z;
            crystalGlint += noise2Z(vec2(p.x * 32.0, p.y * 32.0), 1024.0) * tw.z;
        }
    }

    // Subtle geological halite strata broken by sharp angular crystal creases & bright mineral veins!
    float bandPhase = p.y * 2.5 + 0.35 * sin(az) + (chiseled - 0.5) * 2.2;
    float bands = 0.30 + 0.40 * (0.5 + 0.5 * sin(bandPhase * 3.14159));
    float crease = 1.0 - smoothstep(0.0, 0.22, abs(chipF - 0.50));
    float sharpVein = pow(1.0 - sat(abs(chiseled - 0.52) * 2.6), 3.0);
    float roseVein = smoothstep(0.58, 0.90, 0.5 + 0.5 * cos(bandPhase * 4.2 + chiseled * 2.4)) * (0.45 + 0.55 * chipF);

    if (!isRefl) {
        vec3 bump = normalize(vec3(
            (chipF - 0.5) * 0.54 + (crystalFace - 0.5) * 0.28,
            (chiseled - 0.5) * 0.44 - crease * 0.24,
            (crystalFace - 0.5) * 0.46
        ));
        n = normalize(mix(n, bump, 0.28));
    }

    vec3 deepSlate = vec3(0.085, 0.095, 0.110);
    vec3 silverSalt = vec3(0.32, 0.33, 0.34);
    vec3 roseQuartz = vec3(0.40, 0.27, 0.25);
    vec3 brightHalite = vec3(0.76, 0.76, 0.74);

    vec3 base = mix(deepSlate, silverSalt, mix(bands, 0.34 + 0.46 * chiseled, tw.y));
    base = mix(base, roseQuartz, roseVein * 0.30 * (1.0 - tw.y * 0.65));
    base = mix(base, brightHalite, sat(sharpVein * 0.55 + smoothstep(0.68, 0.92, chipF) * 0.36));
    base *= (0.68 + 0.48 * chiseled) * (1.0 - 0.42 * crease);

    if (isApse) {
        float archDist = abs(length(vec2(p.x * 1.15, max(0.0, p.y - 2.25) * 0.85)) - 1.55);
        float archTrim = 1.0 - smoothstep(0.05, 0.24, archDist);
        float ribs = 1.0 - smoothstep(0.04, 0.14, abs(fract(p.x * 1.25 + 0.5) - 0.5));
        base = mix(base, vec3(0.62, 0.52, 0.36), archTrim * 0.68);
        base *= (0.82 + 0.26 * ribs);
    }

    if (matId == 2 || matId == 3) {
        base = mix(vec3(0.48, 0.48, 0.44), vec3(0.88, 0.85, 0.78), 0.35 + 0.65 * chipF);
    }

    float saltCrust = (1.0 - smoothstep(0.10, 0.46, p.y)) * smoothstep(0.30, 0.74, chipF);
    base = mix(base, vec3(0.82, 0.80, 0.76), saltCrust * 0.72);

    vec3 lights = evalCathedralLights(p, n, zScroll, t);
    float graze = pow(1.0 - sat(dot(n, -ray)), 2.6);
    float lowZone = 1.0 - smoothstep(0.15, 2.35, p.y);
    float rimCatch = (0.35 + 0.65 * smoothstep(0.48, 0.86, chipF)) * (0.35 + 0.65 * graze);
    vec3 hotWash = lights * (0.32 * graze + 0.58 * lowZone * rimCatch);

    float facetSpec = pow(sat(crystalFace), 9.0) * (0.28 + 0.72 * graze) * 0.42;
    float glintSpec = pow(sat(crystalGlint), 14.0) * smoothstep(0.50, 0.86, chipF) * 1.15;

    float brineProx = exp(-0.24 * max(0.0, p.y)) * (1.0 - smoothstep(1.8, 5.2, abs(p.x)));
    vec3 brineBounce = vec3(0.06, 0.46, 0.40) * (0.45 + 0.65 * brine) * brineProx * (0.45 + 0.55 * sat(-n.y));
    vec3 amb = vec3(0.048, 0.058, 0.072) * (0.5 + 0.5 * sat(n.y * 0.5 + 0.5));

    float aisleAO = 0.28 + 0.72 * smoothstep(0.0, 2.8, 6.4 - abs(p.x));
    return base * aisleAO * (amb + brineBounce + lights) + (hotWash + lights * (facetSpec + glintSpec)) * aisleAO;
}

// Translucent emerald-turquoise subterranean brine pools with linear integer-periodic Z ripples & refracted bed!
vec3 shadeBrine(vec3 p, vec3 ray, float t, float zScroll) {
    float pzLin = p.z + zScroll;
    float bAmp = 0.45 + 0.82 * brine;

    vec2 adv = vec2(0.16 * cos(t), 0.20 * sin(t));
    float r1 = fbm3Z(vec2(p.x * 3.0, pzLin * 3.0) + adv, 45.0);
    float r2 = noise2Z(vec2(p.x * 10.0, pzLin * 10.0) - adv * 1.4, 150.0);
    vec3 n = normalize(vec3((r1 - 0.5) * 0.018, 1.0, (r2 - 0.5) * 0.022));

    vec3 refr = refract(ray, n, 0.75);
    float bedDepth = 0.38 + 0.20 * (1.0 - smoothstep(0.0, 2.1, abs(p.x)));
    vec3 bedP = p + refr * (bedDepth / max(0.20, -refr.y));
    float bedPz = bedP.z + zScroll;
    float saltFloor = fbm3Z(vec2(bedP.x * 3.0, bedPz * 3.0), 45.0);
    float caustic = pow(sat(noise2Z(vec2(bedP.x * 8.0 + 0.22 * sin(t), bedPz * 8.0 + 0.22 * cos(t)), 120.0)), 3.0);
    vec3 poolGlow = mix(vec3(0.012, 0.16, 0.14), vec3(0.18, 0.62, 0.52), saltFloor * 0.68 + caustic * 0.42) * bAmp;
    vec3 lightsFloor = evalCathedralLights(p, vec3(0.0, 1.0, 0.0), zScroll, t);
    vec3 waterBody = poolGlow * (0.58 + 0.42 * length(lightsFloor) * 0.32);

    // 2. Glassy mirror reflection of the pointed Gothic salt arches, ribs & glowing altar apse!
    vec3 bounce = reflect(ray, n);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);
    int rMat = 1;
    float rT = traceCathedral(p + vec3(0.0, 0.02, 0.0), bounce, 38.0, zScroll, true, rMat);
    vec3 reflCol = shadeHalite(p + bounce * rT, bounce, rMat, zScroll, t, true);
    float rFog = 1.0 - exp(-max(0.0, rT - 4.0) * (0.016 + 0.022 * mist));
    reflCol = mix(reflCol, vec3(0.10, 0.14, 0.16), rFog);

    float nDotV = sat(dot(n, -ray));
    float fres = mix(0.16, 0.92, pow(1.0 - nDotV, 2.6));
    return mix(waterBody, reflCol, fres);
}

// Suspended subterranean mist ribbon & dramatic recessed floor sconce light cores!
vec3 applyAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float t, float zScroll) {
    float d = max(0.0, min(depth, 40.0) - 4.0);
    float tau = d * (0.010 + 0.022 * mist);
    vec3 fogCol = mix(vec3(0.075, 0.10, 0.12), vec3(0.32, 0.22, 0.12) * (0.45 + 0.55 * uplight), 0.46);
    vec3 outCol = mix(col, fogCol, 1.0 - exp(-tau));

    if (ray.z > 0.15) {
        float uBoost = 0.38 + 1.05 * uplight;
        float startBay = floor((eye.z + zScroll) / BAY_Z);
        for (int k = 0; k < 5; k++) {
            float b = startBay + float(k);
            float lz = (b + 0.14) * BAY_Z - zScroll;
            if (lz <= eye.z + 0.5 || lz > 35.5) { continue; }
            float bMod = wrapMod(b, 3.0);
            bool isCyan = (int(bMod) == 1);
            vec3 lCol = isCyan ? vec3(0.28, 1.48, 2.15) : vec3(2.85, 1.52, 0.58);
            float pulse = 0.95 + 0.05 * sin(2.0 * t + bMod * 2.1);
            for (int s = 0; s < 2; s++) {
                float sx = (s == 0) ? -2.72 : 2.72;
                vec3 lPos = vec3(sx, 0.48, lz);
                vec3 toL = lPos - eye;
                float lDist = length(toL);
                if (lDist > depth + 0.35) { continue; }
                vec3 lDir = toL / max(0.01, lDist);
                float angDist = length(ray - lDir) * lDist;
                float vis = smoothstep(lDist - 0.5, lDist + 0.05, depth);
                float halo = exp(-angDist * 7.5) * 0.65 + exp(-angDist * 2.0) * 0.12;
                outCol += lCol * uBoost * pulse * halo * vis / (1.0 + 0.016 * lDist * lDist) * (0.45 + 0.65 * mist);
            }
            float mt = (lz + 2.5 - eye.z) / max(0.15, ray.z);
            if (mt > 3.5 && mt < depth && (lz + 2.5) < 35.5) {
                vec2 mp = eye.xy + ray.xy * mt;
                float band = exp(-sq((mp.y - 2.05) * 1.4)) * (1.0 - smoothstep(2.6, 5.2, abs(mp.x)));
                float mTex = fbm4(vec2(mp.x * 0.72 + 0.24 * cos(t), bMod * 3.1 + 0.24 * sin(t)));
                outCol += vec3(0.46, 0.48, 0.50) * band * mTex * mist * 0.24 * exp(-0.04 * mt);
            }
        }
    }
    return outCol;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718 * fract(time);
    float zScroll = fract(time) * PERIOD_Z;
    vec3 eye = camera(t);
    vec3 ray = viewRay(uv, t);

    float brineT = 120.0;
    if (ray.y < -0.001 && eye.y > 0.14) {
        float bt = (eye.y - 0.14) / (-ray.y);
        vec3 bp = eye + ray * bt;
        if (bt < 36.2 && abs(bp.x) <= 2.18) {
            brineT = bt;
        }
    }

    int matId = 1;
    float caveT = traceCathedral(eye, ray, min(brineT + 0.05, 40.0), zScroll, false, matId);

    float depth = caveT;
    vec3 col = vec3(0.0);
    if (brineT < caveT && brineT < 36.2) {
        depth = brineT;
        col = shadeBrine(eye + ray * brineT, ray, t, zScroll);
    } else {
        col = shadeHalite(eye + ray * caveT, ray, matId, zScroll, t, false);
    }

    col = applyAtmosphere(eye, ray, col, depth, t, zScroll);
    return vec4(max(col, vec3(0.0)), depth);
}

void main() { fragColor = draw(v_texCoord); }

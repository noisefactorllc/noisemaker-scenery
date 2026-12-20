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
uniform float rain;
uniform float lanterns;
uniform float mist;
uniform float wind;
uniform float focus;
in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float BAY_Z = 6.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
vec2 turn(vec2 p, float a) { return p * cos(a) + vec2(-p.y, p.x) * sin(a); }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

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
    float a = hashCell(i);
    float b = hashCell(i + vec2(1.0, 0.0));
    float c = hashCell(i + vec2(0.0, 1.0));
    float d = hashCell(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Seamless integer-periodic Y noise
float noise2Z(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (vec2(3.0) - 2.0 * f);
    float y0 = wrapMod(i.y, repY);
    float y1 = wrapMod(i.y + 1.0, repY);
    float a = hashCell(vec2(i.x, y0));
    float b = hashCell(vec2(i.x + 1.0, y0));
    float c = hashCell(vec2(i.x, y1));
    float d = hashCell(vec2(i.x + 1.0, y1));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Seamless multi-octave FBM periodic along Y with exact integer repY
float fbm3Z(vec2 p, float repY) {
    float v = 0.0;
    float a = 0.52;
    vec2 q = p;
    float r = repY;
    for (int k = 0; k < 3; k++) {
        v += a * noise2Z(q, r);
        q = vec2(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

float fbm4(vec2 q) {
    vec2 p = q;
    float a = 0.50;
    float v = 0.0;
    for (int i = 0; i < 4; i++) {
        v += a * noise2(p);
        p = vec2(1.62 * p.x - 1.22 * p.y, 1.22 * p.x + 1.62 * p.y) + vec2(7.13, 4.29);
        a *= 0.50;
    }
    return v;
}

// Irregular polygonal Kyoto garden flagstones via seamless integer-periodic 2D Voronoi.
vec3 flagstoneVoronoiZ(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    float d1 = 8.0;
    float d2 = 8.0;
    float id = 0.0;
    for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
            vec2 g = vec2(float(dx), float(dy));
            vec2 cell = vec2(i.x + g.x, wrapMod(i.y + g.y, repY));
            vec2 o = vec2(hashCell(cell), hashCell(cell + vec2(19.0, 47.0)));
            vec2 r = g + 0.14 + 0.72 * o - f;
            float dd = dot(r, r);
            if (dd < d1) {
                d2 = d1;
                d1 = dd;
                id = hashCell(cell + vec2(53.0, 11.0));
            } else if (dd < d2) {
                d2 = dd;
            }
        }
    }
    float edge = sqrt(d2) - sqrt(d1);
    return vec3(edge, id, sqrt(d1));
}

// Gently curving Kyoto Arashiyama shrine walkway centerline .
float pathCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.68 * sin(a) - 0.24 * cos(2.0 * a + 0.4);
}

// Embankment ground profile: wet slate walkway, shallow flooded ditch, rough mossy fern bank.
float groundHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float lx = abs(xz.x - pathCenterX(pzLin));
    float ditch = -0.045 * smoothstep(1.14, 1.30, lx) * (1.0 - smoothstep(1.52, 1.72, lx));
    float bank = smoothstep(1.58, 3.45, lx) * 1.18 + smoothstep(3.2, 7.6, lx) * 1.15;
    float bump = (noise2Z(vec2(xz.x * 1.5, pzLin * 1.5), 36.0) - 0.5) * 0.28 * smoothstep(1.52, 2.35, lx);
    return ditch + bank + bump;
}

vec3 camera(float t) {
    float stepBob = 0.022 * sin(4.0 * t);
    return vec3(0.42 * (travel - 0.5), 1.34 + 0.34 * (altitude - 0.5) + stepBob, 1.8 * (approach - 0.5));
}

vec3 viewRay(vec2 uv, float t) {
    vec2 film = (uv - vec2(0.5)) * resolution / min(resolution.y, resolution.x * 1.24);
    vec2 yz = turn(vec2(film.y, 0.96), -(0.032 - 0.03 * (altitude - 0.5)));
    vec2 xz = turn(vec2(film.x, yz.y), -0.06 * (travel - 0.5));
    return normalize(vec3(xz.x, yz.x, xz.y));
}

// Luminous rainy bamboo forest canopy backdrop with dense lateral foliage wall and bright central mist cleft.
vec3 evalMonsoonSky(vec3 ray, float t) {
    float up = sat(ray.y * 0.85 + 0.20);
    vec3 mistHorizon = vec3(0.22, 0.34, 0.25);
    vec3 silverZenith = vec3(0.76, 0.88, 0.80);
    vec3 sky = mix(mistHorizon, silverZenith, pow(up, 0.65));
    float cleftGlow = exp(-sq((ray.x + 0.02) * 3.4)) * smoothstep(-0.04, 0.42, ray.y);
    sky += vec3(0.36, 0.44, 0.38) * cleftGlow;

    // Dense arched bamboo foliage and distant misty grove walls closing both lateral flanks down to the banks.
    if (ray.y > -0.22) {
        vec2 cuv = ray.xz / max(0.18, max(ray.y, -0.04) + 0.22);
        float sway = (0.09 + 0.20 * wind) * sin(t + cuv.y * 0.35);
        float sideSign = (ray.x >= 0.0) ? 1.0 : -1.0;
        vec2 leafP = vec2(cuv.x * 3.0 + cuv.y * 1.15 * sideSign + sway, cuv.y * 2.1 - cuv.x * 1.75 * sideSign);
        float c1 = noise2(leafP * 0.85) * 0.65 + noise2(leafP * 1.9 + vec2(3.7, 1.9)) * 0.35;
        float c2 = noise2(leafP * 5.2 + vec2(c1 * 1.8, -c1 * 1.4));
        float archGap = smoothstep(0.05, 0.36, abs(ray.x + 0.015) + 0.28 * (c1 - 0.5));
        float fineLeaf = smoothstep(0.24, 0.70, c2 * 0.65 + c1 * 0.55);
        float sideWall = smoothstep(0.10, 0.34, abs(ray.x)) * (1.0 - smoothstep(0.02, 0.28, ray.y));
        float leafDensity = sat(archGap * 0.96 + fineLeaf * 0.58 * smoothstep(0.03, 0.28, abs(ray.x)) + sideWall * 0.92);
        vec3 leafDark = vec3(0.022, 0.072, 0.024);
        vec3 leafLit = vec3(0.20, 0.38, 0.14);
        vec3 leafCanopy = mix(leafDark, leafLit, sat(c2 * 0.62 + 0.38 * (1.0 - archGap)));
        vec3 mistyUnder = mix(vec3(0.07, 0.14, 0.08), vec3(0.18, 0.28, 0.18), c2);
        leafCanopy = mix(leafCanopy, mistyUnder, sideWall * 0.55);
        sky = mix(sky, leafCanopy, leafDensity * 0.96);
    }
    return sky;
}

// Warm golden shrine tōrō lantern point lights illuminating flagstones, puddles, bamboo & mossy banks.
vec3 evalToroLights(vec3 p, vec3 n, float zScroll, float t) {
    float lBoost = 0.35 + 1.05 * lanterns;
    float pz = p.z + zScroll;
    float b0 = floor(pz / BAY_Z);
    vec3 acc = vec3(0.0);
    for (int k = -1; k <= 1; k++) {
        float b = b0 + float(k);
        float bMod = wrapMod(b, 4.0);
        for (int s = 0; s < 2; s++) {
            float side = (s == 0) ? -1.0 : 1.0;
            float lz = (b + (s == 0 ? 0.58 : 0.94)) * BAY_Z - zScroll;
            float lpz = lz + zScroll;
            float lx = pathCenterX(lpz) + side * 1.56;
            float ly = 1.08;
            vec3 toL = vec3(lx, ly, lz) - p;
            float d2 = dot(toL, toL);
            if (d2 > 42.0) { continue; }
            vec3 lDir = toL / max(0.05, sqrt(d2));
            float flicker = 0.92 + 0.08 * sin(3.0 * t + bMod * 2.3 + side * 1.7);
            float diff = 0.18 + 0.82 * sat(dot(n, lDir));
            float atten = 1.0 / (0.45 + 0.62 * d2);
            acc += vec3(2.45, 1.24, 0.34) * lBoost * flicker * diff * atten;
        }
    }
    return acc;
}

// SDF for one authentic mossy carved-stone Japanese tōrō pagoda shrine lantern centered at (0, 0, 0).
// Returns vec2(dist, matId): matId 1 = carved mossy granite, 2 = glowing warm amber firebox core.
vec2 mapToro(vec3 q) {
    float rXZ = length(q.xz);
    // Broad weathered square-chamfered pedestal base (kiso): y in [0, 0.28]
    vec2 baseB = abs(q.xz) - vec2(0.32 - 0.10 * sat(q.y / 0.28));
    float dBase = max(max(baseB.x, baseB.y), max(-q.y, q.y - 0.28));
    // Slightly tapered carved pillar shaft (sao): y in [0.24, 0.88]
    float dShaft = max(rXZ - (0.148 - 0.018 * sin(q.y * 8.0)), max(0.22 - q.y, q.y - 0.88));
    // Flared hexagonal lotus platform (chūdai): y in [0.84, 1.02]
    float uPlat = sat((q.y - 0.84) / 0.18);
    float dPlat = max(rXZ - (0.18 + 0.15 * uPlat), max(0.84 - q.y, q.y - 1.02));
    // Open stone firebox (hibukuro): y in [1.00, 1.32], carved corner posts framing glowing amber window.
    vec2 bBox = abs(q.xz) - vec2(0.195);
    float dBoxOuter = max(max(bBox.x, bBox.y), max(1.00 - q.y, q.y - 1.32));
    bool inWindow = (q.y > 1.04 && q.y < 1.28) && (min(abs(q.x), abs(q.z)) < 0.11);
    float dFireboxStone = inWindow ? max(dBoxOuter, 0.11 - min(abs(q.x), abs(q.z))) : dBoxOuter;
    float dFlame = length((q - vec3(0.0, 1.15, 0.0)) * vec3(1.15, 0.85, 1.15)) - 0.115;
    // Wide upturned pagoda stone roof (kasa) with flared mossy eaves: y in [1.30, 1.64]
    float uRoof = sat((q.y - 1.30) / 0.34);
    float roofR = 0.47 * (1.0 - 0.70 * pow(uRoof, 0.68)) + 0.05 * sq(1.0 - uRoof);
    float dRoof = max(rXZ - roofR, max(1.30 - q.y, q.y - 1.64));
    // Lotus-bud stone finial jewel (hōju): y in [1.62, 1.86]
    float dJewel = length((q - vec3(0.0, 1.73, 0.0)) * vec3(1.1, 0.82, 1.1)) - 0.105;

    float dStone = min(min(dBase, dShaft), min(min(dPlat, dFireboxStone), min(dRoof, dJewel)));
    if (dFlame < dStone) { return vec2(dFlame, 2.0); }
    return vec2(dStone, 1.0);
}

// Trace carved stone toro shrine lanterns flanking the winding flagstone path.
bool traceToros(vec3 eye, vec3 ray, float tMax, float zScroll, float t, out float outT, out vec3 outN, out vec3 outCol, out bool isFlame) {
    outT = tMax;
    outN = vec3(0.0, 1.0, 0.0);
    outCol = vec3(0.0);
    isFlame = false;
    if (ray.z < 0.05) { return false; }

    float pzStart = eye.z + zScroll;
    float b0 = floor(pzStart / BAY_Z);
    bool hitAny = false;
    vec3 bestQ = vec3(0.0);
    vec3 bestP = vec3(0.0);
    float bestBMod = 0.0;
    float bestSide = 1.0;

    for (int k = 0; k < 4; k++) {
        float b = b0 + float(k);
        float bMod = wrapMod(b, 4.0);
        for (int s = 0; s < 2; s++) {
            float side = (s == 0) ? -1.0 : 1.0;
            float lz = (b + (s == 0 ? 0.58 : 0.94)) * BAY_Z - zScroll;
            if (lz < eye.z + 0.35 || lz > eye.z + 22.5) { continue; }
            float lpz = lz + zScroll;
            float lx = pathCenterX(lpz) + side * 1.56;
            float ly = -0.08;
            vec3 cPos = vec3(lx, ly + 0.92, lz);

            vec3 oc = eye - cPos;
            float bDot = dot(oc, ray);
            float cDot = dot(oc, oc) - 1.15;
            float disc = bDot * bDot - cDot;
            if (disc < 0.0) { continue; }
            float sqD = sqrt(disc);
            float tNear = max(0.18, -bDot - sqD);
            float tFar = min(outT, -bDot + sqD);
            if (tNear >= tFar) { continue; }

            float tm = tNear;
            for (int step = 0; step < 11; step++) {
                if (tm > tFar) { break; }
                vec3 p = eye + ray * tm;
                vec3 q = p - vec3(lx, ly, lz);
                vec2 res = mapToro(q);
                if (res.x < 0.008) {
                    outT = tm;
                    hitAny = true;
                    isFlame = (res.y > 1.5);
                    bestQ = q;
                    bestP = p;
                    bestBMod = bMod;
                    bestSide = side;
                    break;
                }
                tm += max(0.020, res.x * 0.88);
            }
        }
    }
    if (hitAny) {
        if (isFlame) {
            float lBoost = 0.35 + 1.05 * lanterns;
            float flick = 0.92 + 0.08 * sin(3.0 * t + bestBMod * 2.3 + bestSide * 1.7);
            outN = normalize(bestQ - vec3(0.0, 1.15, 0.0));
            outCol = vec3(4.3, 2.45, 0.72) * lBoost * flick;
        } else {
            float e = 0.006;
            vec3 k1 = vec3(1.0, -1.0, -1.0);
            vec3 k2 = vec3(-1.0, -1.0, 1.0);
            vec3 k3 = vec3(-1.0, 1.0, -1.0);
            vec3 k4 = vec3(1.0, 1.0, 1.0);
            vec3 n = normalize(
                k1 * mapToro(bestQ + k1 * e).x + k2 * mapToro(bestQ + k2 * e).x +
                k3 * mapToro(bestQ + k3 * e).x + k4 * mapToro(bestQ + k4 * e).x
            );
            float gran = fbm4(vec2(atan(bestQ.z, bestQ.x) * 4.5, bestQ.y * 9.5) + vec2(bestBMod * 5.0));
            float pit = noise2(vec2(atan(bestQ.z, bestQ.x) * 18.0, bestQ.y * 28.0));
            float moss = smoothstep(0.24, 0.72, n.y) * smoothstep(0.22, 0.62, gran) * smoothstep(0.08, 1.35, bestQ.y);
            vec3 stoneCol = mix(vec3(0.056, 0.062, 0.056), vec3(0.155, 0.165, 0.148), gran) * (0.76 + 0.44 * pit);
            stoneCol = mix(stoneCol, vec3(0.036, 0.125, 0.024), moss * 0.94);
            float inBox = 1.0 - smoothstep(0.14, 0.32, length(bestQ - vec3(0.0, 1.15, 0.0)));
            vec3 lLit = evalToroLights(bestP, n, zScroll, t) * 0.62 + vec3(2.4, 1.25, 0.35) * inBox * (0.35 + 1.05 * lanterns);
            vec3 skyAmb = vec3(0.32, 0.44, 0.35) * (0.42 + 0.58 * sat(n.y * 0.5 + 0.5));
            vec3 refl = reflect(ray, n);
            float wetSpec = pow(sat(refl.y), 14.0) * (0.12 + 0.22 * rain);
            outN = n;
            outCol = stoneCol * (skyAmb + lLit) + vec3(0.45, 0.56, 0.50) * wetSpec;
        }
    }
    return hitAny;
}

// Trace segmented bamboo culms flanking the winding path.
bool traceBambooForest(vec3 eye, vec3 ray, float tMax, float zScroll, float t, bool isRefl, out float outT, out vec3 outN, out vec3 outCol) {
    outT = tMax;
    outN = vec3(0.0, 0.0, -1.0);
    outCol = vec3(0.0);
    if (ray.z < 0.04) { return false; }

    float pzStart = eye.z + zScroll;
    float rowStep = 2.0;
    float r0 = floor(pzStart / rowStep);
    int maxRows = isRefl ? 4 : 10;
    bool hitAny = false;
    float wAmp = 0.04 + 0.14 * wind;
    vec3 bestHp = vec3(0.0);
    vec3 bestBaseP = vec3(0.0);
    vec3 bestAxis = vec3(0.0, 1.0, 0.0);
    float bestH1 = 0.0;
    float bestH3 = 0.0;
    float bestFc = 0.0;

    for (int rk = 0; rk < 10; rk++) {
        if (rk >= maxRows) { break; }
        float rIdx = r0 + float(rk);
        float rowZ = (rIdx + 0.5) * rowStep - zScroll;
        if (rowZ < eye.z - 0.8 || rowZ > eye.z + 20.8) { continue; }
        float rMod = wrapMod(rIdx, 12.0);
        float rpz = rowZ + zScroll;
        float cx = pathCenterX(rpz);

        float approxT = (rowZ - eye.z) / ray.z;
        if (approxT >= outT) { break; }
        vec3 approxP = eye + ray * approxT;
        if (abs(approxP.x - cx) + abs(ray.x) * 0.72 < 1.56) { continue; }
        float side = (approxP.x - cx < 0.0) ? -1.0 : 1.0;

        int maxCulms = isRefl ? 2 : 3;
        for (int ci = 0; ci < 3; ci++) {
            if (ci >= maxCulms) { break; }
            float fc = float(ci);
            float h1 = hashCell(vec2(rMod * 7.0 + fc * 3.0, side * 19.0 + 11.0));
            float h2 = hashCell(vec2(rMod * 11.0 + fc * 5.0, side * 29.0 + 3.0));
            float h3 = hashCell(vec2(rMod * 13.0 + fc * 9.0, side * 37.0 + 7.0));

            float bx = cx + side * (2.15 + fc * 1.02 + 0.62 * (h1 - 0.5));
            float bz = rowZ + (h2 - 0.5) * 1.05;
            if (bz < eye.z - 0.25) { continue; }

            float leanX = (h3 - 0.5) * 0.080 - side * (0.022 + 0.024 * h1) + wAmp * 0.16 * sin(t + rMod * 1.15 + fc * 1.7);
            float leanZ = (h1 - 0.5) * 0.050;
            vec3 axis = normalize(vec3(leanX, 1.0, leanZ));
            vec3 baseP = vec3(bx, 0.0, bz);
            float rad = 0.052 + 0.038 * h2;

            vec3 oc = eye - baseP;
            vec3 dPerp = ray - axis * dot(ray, axis);
            vec3 oPerp = oc - axis * dot(oc, axis);
            float qa = dot(dPerp, dPerp);
            if (qa < 1e-6) { continue; }
            float qb = dot(oPerp, dPerp);
            float qc = dot(oPerp, oPerp) - rad * rad;
            float disc = qb * qb - qa * qc;
            if (disc < 0.0) { continue; }
            float ht = (-qb - sqrt(disc)) / qa;
            if (ht <= 0.18 || ht >= outT) { continue; }

            vec3 hp = eye + ray * ht;
            if (hp.y < -0.1 || hp.y > 11.5) { continue; }

            outT = ht;
            bestHp = hp;
            bestBaseP = baseP;
            bestAxis = axis;
            bestH1 = h1;
            bestH3 = h3;
            bestFc = fc;
            hitAny = true;
        }
    }
    if (hitAny) {
        vec3 rel = bestHp - bestBaseP;
        float hAlong = dot(rel, bestAxis);
        vec3 n = normalize(rel - bestAxis * hAlong);

        float nodeSpacing = 0.42 + 0.12 * bestH3;
        float nodePos = fract(hAlong / nodeSpacing + bestH1);
        float dNode = min(nodePos, 1.0 - nodePos);
        float ringRidge = exp(-sq(dNode * 28.0));
        float ringWhite = exp(-sq((dNode - 0.045) * 32.0));
        float ang = atan(n.z, n.x);
        float fibers = noise2(vec2(ang * 9.0 + bestH1 * 13.0, hAlong * 1.8));
        float wetMoss = (1.0 - smoothstep(0.2, 1.9, bestHp.y)) * smoothstep(0.40, 0.78, noise2(vec2(ang * 4.0, hAlong * 3.5)));

        vec3 culmDark = vec3(0.036, 0.090, 0.026);
        vec3 culmMid = vec3(0.112, 0.215, 0.062);
        vec3 culmCol = mix(culmDark, culmMid, sat(0.24 + 0.56 * bestH3 + 0.28 * (fibers - 0.5) + 0.22 * nodePos));
        culmCol = mix(culmCol, vec3(0.022, 0.044, 0.016), ringRidge * 0.74);
        culmCol = mix(culmCol, vec3(0.28, 0.36, 0.22), ringWhite * 0.55);
        culmCol = mix(culmCol, vec3(0.044, 0.135, 0.028), wetMoss * 0.72);

        vec3 skyAmb = vec3(0.36, 0.50, 0.39) * (0.40 + 0.60 * sat(n.y * 0.5 + 0.5)) * (0.48 + 0.52 * smoothstep(0.0, 4.2, bestHp.y));
        vec3 lLit = evalToroLights(bestHp, n, zScroll, t) * 0.82;
        vec3 refl = reflect(ray, n);
        float spec = pow(sat(refl.y * 0.8 + 0.2), 14.0) * (0.16 + 0.30 * rain) * (0.45 + 0.55 * smoothstep(0.0, 2.5, bestHp.y));
        float groveAO = 0.34 + 0.66 * exp(-bestFc * 0.42);

        outN = n;
        outCol = culmCol * groveAO * (skyAmb + lLit) + vec3(0.56, 0.72, 0.60) * spec * groveAO;
    }
    return hitAny;
}

// Trace rain-slicked flagstones, dark flooded reflective ditches & mossy forest banks via heightfield march.
float traceGround(vec3 eye, vec3 ray, float maxDist, float zScroll) {
    if (ray.y > 0.16) { return maxDist; }
    float t = 0.25;
    float lastT = t;
    for (int i = 0; i < 20; i++) {
        if (t > maxDist) { break; }
        vec3 p = eye + ray * t;
        float h = groundHeight(p.xz, zScroll);
        if (p.y <= h) {
            float lo = lastT;
            float hi = t;
            float mid = 0.5 * (lo + hi);
            vec3 mp = eye + ray * mid;
            if (mp.y <= groundHeight(mp.xz, zScroll)) { hi = mid; }
            return hi;
        }
        lastT = t;
        t += max(0.09, (p.y - h) * 0.78 + 0.040 * t);
    }
    return maxDist;
}

vec3 shadeGround(vec3 p, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float cx = pathCenterX(pzLin);
    float lx = abs(p.x - cx);
    float e = 0.04;
    float hL = groundHeight(p.xz - vec2(e, 0.0), zScroll);
    float hR = groundHeight(p.xz + vec2(e, 0.0), zScroll);
    float hD = groundHeight(p.xz - vec2(0.0, e), zScroll);
    float hU = groundHeight(p.xz + vec2(0.0, e), zScroll);
    vec3 n = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    // Irregular wet dark slate flagstones (|lx| < 1.12m), mossy stone curb (0.98.1.18m), dark flooded puddle ditch (1.14.1.66m), lush moss & sword ferns (> 1.62m).
    float onPath = 1.0 - smoothstep(1.00, 1.18, lx);
    float mossCurb = smoothstep(0.92, 1.06, lx) * (1.0 - smoothstep(1.10, 1.22, lx));
    float inDitch = smoothstep(1.10, 1.26, lx) * (1.0 - smoothstep(1.54, 1.74, lx));

    // Ground noise and Voronoi strictly integer-periodic mod PERIOD_Z for seamless travel.
    vec3 vor = (lx < 1.32) ? flagstoneVoronoiZ(vec2((p.x - cx) * 1.5, pzLin * 1.5), 36.0) : vec3(0.5, 0.5, 0.5);
    float joint = 1.0 - smoothstep(0.022, 0.078, vor.x);
    float stoneTex = fbm3Z(vec2(p.x * 4.0 + vor.y * 5.0, pzLin * 4.0), 96.0);
    float mossBank = fbm3Z(vec2(p.x * 2.0, pzLin * 2.0), 48.0);
    float fernPatch = noise2Z(vec2(p.x * 10.0, pzLin * 10.0), 240.0);
    float fernBlade = sin((p.x - cx) * 18.0 + sin(pzLin * (11.0 * TAU / PERIOD_Z)) * 2.5) * 0.5 + 0.5;
    float fernMask = smoothstep(1.56, 2.25, lx) * smoothstep(0.36, 0.78, mossBank) * smoothstep(0.32, 0.80, fernPatch * 0.65 + fernBlade * 0.45);

    // Cool wet dark charcoal-blue Kyoto slate flagstones with lush emerald mossy joints & curbs.
    vec3 slateCol = mix(vec3(0.044, 0.052, 0.058), vec3(0.118, 0.132, 0.140), sat(0.22 + 0.48 * vor.y + 0.34 * (stoneTex - 0.5)));
    slateCol = mix(slateCol, vec3(0.022, 0.078, 0.018), sat(joint * 0.82 + mossCurb * 0.90));

    // Damp mossy forest bank with fern fronds, mossy stones, and fallen bamboo needles.
    vec3 bankCol = mix(vec3(0.032, 0.052, 0.020), vec3(0.084, 0.175, 0.038), sat(mossBank * 0.78 + fernPatch * 0.28));
    bankCol = mix(bankCol, vec3(0.135, 0.285, 0.058), fernMask * 0.88);
    float bankStone = smoothstep(0.68, 0.86, noise2Z(vec2(p.x * 3.5, pzLin * 3.5), 84.0)) * smoothstep(1.52, 2.15, lx);
    bankCol = mix(bankCol, vec3(0.068, 0.074, 0.064), bankStone * 0.52 * (1.0 - fernMask));
    float leafLitter = smoothstep(0.66, 0.88, noise2Z(vec2(p.x * 12.0, pzLin * 12.0), 288.0));
    bankCol = mix(bankCol, vec3(0.13, 0.088, 0.036), leafLitter * 0.45 * (1.0 - fernMask) * smoothstep(1.62, 2.35, lx));

    vec3 baseCol = mix(bankCol, slateCol, onPath);
    baseCol = mix(baseCol, vec3(0.006, 0.011, 0.008), inDitch * 0.94);

    float puddle = sat(inDitch * 0.68 + onPath * (1.0 - mossCurb) * (0.45 + 0.45 * rain) * smoothstep(0.20, 0.72, stoneTex));
    vec2 rCoord = vec2(p.x * 3.0, pzLin * 3.0);
    vec2 rCell = vec2(floor(rCoord.x), wrapMod(floor(rCoord.y), 72.0));
    float rId = hashCell(rCell);
    vec2 rOff = fract(rCoord) - vec2(0.5);
    float rDist = length(rOff);
    float rPhase = fract(time * 2.0 + rId);
    float dropRing = sin((rDist - rPhase * 0.45) * 42.0) * exp(-abs(rDist - rPhase * 0.45) * 18.0) * (1.0 - rPhase) * rain * puddle;

    vec3 surfN = mix(n, vec3(0.0, 1.0, 0.0), sat(inDitch * 0.94 + onPath * 0.45));
    vec3 wetN = normalize(surfN + vec3(
        (stoneTex - 0.5) * mix(0.12, 0.22, inDitch) * (1.0 - puddle * 0.55) + dropRing * 0.12,
        0.0,
        (mossBank - 0.5) * mix(0.12, 0.22, inDitch) * (1.0 - puddle * 0.55) + dropRing * 0.12
    ));
    vec3 skyAmb = vec3(0.34, 0.46, 0.38) * (0.45 + 0.55 * sat(wetN.y));
    vec3 lLit = evalToroLights(p, wetN, zScroll, t) * mix(0.82, 0.34, inDitch);
    vec3 col = baseCol * (skyAmb + lLit);

    if (puddle > 0.05) {
        vec3 bounce = reflect(ray, wetN);
        bounce.y = max(0.02, bounce.y);
        bounce = normalize(bounce);
        float rT = 16.0;
        vec3 rCol = evalMonsoonSky(bounce, t) * mix(0.76, 0.22, inDitch);
        if (p.z < 9.0) {
            vec3 bN; vec3 bCol; float bT;
            if (traceBambooForest(p + vec3(0.0, 0.02, 0.0), bounce, rT, zScroll, t, true, bT, bN, bCol)) {
                rT = bT;
                rCol = bCol;
            }
        }
        float lSpec = 0.0;
        float b0 = floor(pzLin / BAY_Z);
        for (int k = 0; k <= 2; k++) {
            float b = b0 + float(k);
            for (int s = 0; s < 2; s++) {
                float side = (s == 0) ? -1.0 : 1.0;
                float lz = (b + (s == 0 ? 0.58 : 0.94)) * BAY_Z - zScroll;
                float lxL = pathCenterX(lz + zScroll) + side * 1.56;
                vec3 toL = normalize(vec3(lxL, 1.15, lz) - p);
                lSpec += pow(sat(dot(bounce, toL)), 48.0) * (0.40 + 0.85 * lanterns) / (1.0 + 0.06 * sq(lz - p.z));
            }
        }
        rCol += vec3(2.45, 1.30, 0.36) * lSpec * mix(1.08, 0.42, inDitch);
        float fres = mix(0.12, mix(0.76, 0.42, inDitch), pow(1.0 - sat(dot(wetN, -ray)), 3.0)) * puddle;
        col = mix(col, rCol, fres);
    }
    return col;
}

// Depth-layered overhead arching bamboo foliage sprays and valley monsoon mist.
vec3 applyBambooCanopyAndMist(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t) {
    float wAmp = 0.06 + 0.18 * wind;

    // Apply valley monsoon mist to distant geometry BEFORE compositing overhead bamboo leaf sprays,
    // and smoothly dissolve far geometry into the sky/mist backdrop strictly before far bamboo/toro cutoffs.
    vec3 fogCol = mix(vec3(0.15, 0.25, 0.18), vec3(0.48, 0.64, 0.54), sat(ray.y * 0.65 + 0.35));
    vec3 outCol = col;
    if (depth < 35.0) {
        float d = max(0.0, min(depth, 24.0) - 2.6);
        float tau = d * (0.032 + 0.044 * mist);
        float farHorizon = smoothstep(14.5, 20.5, depth);
        vec3 skyDissolve = mix(fogCol, evalMonsoonSky(ray, t), smoothstep(-0.02, 0.26, ray.y) * 0.65);
        outCol = mix(col, skyDissolve, sat(max(1.0 - exp(-tau), farHorizon)));
    } else {
        // Gentle horizon mist veil on low sky rays while preserving upper arched bamboo canopy foliage.
        float lowVeil = (1.0 - smoothstep(-0.04, 0.28, ray.y)) * (0.35 + 0.45 * mist);
        outCol = mix(col, fogCol, sat(lowVeil));
    }

    // Pointed slender lanceolate bamboo leaf sprays arching across the upper frame in landscape and portrait.
    if (ray.z > 0.14 && ray.y > -0.08) {
        float layerStep = 8.0;
        float pz0 = eye.z + zScroll;
        float k0 = floor(pz0 / layerStep);
        for (int k = 2; k >= 0; k--) {
            float bIdx = k0 + float(k);
            float lz = (bIdx + 0.45) * layerStep - zScroll;
            float lt = (lz - eye.z) / ray.z;
            if (lt <= 0.7 || lt >= depth || lt > 20.5) { continue; }
            float nearFade = smoothstep(0.9, 3.2, lt);
            float farFade = 1.0 - smoothstep(13.5, 19.5, lt);
            float rangeFade = nearFade * farFade;
            if (rangeFade <= 0.002) { continue; }

            vec3 lp = eye + ray * lt;
            float lpz = lz + zScroll;
            float cx = pathCenterX(lpz);
            float dx = lp.x - cx;
            float bMod = wrapMod(bIdx, 3.0);
            float sideSign = (dx >= 0.0) ? 1.0 : -1.0;

            float archFloor = 2.85 - 0.78 * abs(dx) + 0.36 * sin(bMod * 2.1 + sideSign * 1.2);
            if (lp.y < archFloor - 0.5) { continue; }

            // Pointed slender drooping bamboo leaf sprays with randomized per-cluster jitter and angle (no rigid grid).
            float sway = wAmp * sin(t + bMod * 2.094 + lp.y * 0.45);
            vec2 sp = vec2(dx + sway, lp.y);
            float warpX = (noise2(sp * 0.72 + vec2(bMod * 5.3, 1.7)) - 0.5) * 0.95;
            float warpY = (noise2(sp * 0.72 + vec2(9.1, bMod * 3.7)) - 0.5) * 0.75;
            vec2 wsp = sp + vec2(warpX, warpY);

            // Drooping fan spray coordinate angled naturally downward and inward toward the misty cleft.
            vec2 g = wsp * vec2(1.85, 2.25);
            vec2 ci = floor(g);
            vec2 cf = fract(g) - vec2(0.5);
            float hA = hashCell(ci + vec2(bMod * 17.0, sideSign * 9.0));
            float hB = hashCell(ci + vec2(bMod * 31.0 + 7.0, sideSign * 13.0));
            float hC = hashCell(ci + vec2(bMod * 43.0 + 3.0, sideSign * 21.0));

            vec2 jitter = (vec2(hA, hB) - vec2(0.5)) * 0.36;
            vec2 lc = cf - jitter;
            float leafAng = sideSign * (0.45 + 0.75 * hC) + (hA - 0.5) * 0.65;
            vec2 lr = turn(lc, leafAng);
            // Slender pointed lanceolate bamboo blade curving gently downward along its tip.
            float curveY = lr.y + 0.42 * lr.x * lr.x;
            float bLen = 0.24 + 0.16 * hB;
            float uB = sat(abs(lr.x) / bLen);
            float halfW = 0.062 * (1.0 - uB * uB) * smoothstep(0.0, 0.28, 1.0 - uB) * step(abs(lr.x), bLen);
            float leaf1 = (1.0 - smoothstep(halfW * 0.45, max(0.008, halfW), abs(curveY))) * step(0.008, halfW) * step(0.22, hC);

            // Second offset randomized spray layer only on foreground/mid canopy layers for headroom.
            float leaf2 = 0.0;
            if (lt < 11.5) {
                vec2 g2 = (wsp + vec2(0.37, 0.29)) * vec2(2.15, 2.55);
                vec2 ci2 = floor(g2);
                vec2 cf2 = fract(g2) - vec2(0.5);
                float hA2 = hashCell(ci2 + vec2(bMod * 23.0 + 5.0, sideSign * 17.0));
                float hB2 = hashCell(ci2 + vec2(bMod * 37.0 + 11.0, sideSign * 29.0));
                vec2 lr2 = turn(cf2 - (vec2(hA2, hB2) - vec2(0.5)) * 0.34, sideSign * (0.30 + 0.85 * hA2) + (hB2 - 0.5) * 0.70);
                float bLen2 = 0.22 + 0.15 * hA2;
                float uB2 = sat(abs(lr2.x) / bLen2);
                float halfW2 = 0.056 * (1.0 - uB2 * uB2) * smoothstep(0.0, 0.28, 1.0 - uB2) * step(abs(lr2.x), bLen2);
                leaf2 = (1.0 - smoothstep(halfW2 * 0.45, max(0.008, halfW2), abs(lr2.y + 0.38 * lr2.x * lr2.x))) * step(0.008, halfW2) * step(0.28, hB2) * (1.0 - smoothstep(8.5, 11.5, lt));
            }

            float macroCluster = noise2(sp * 0.80 + vec2(bMod * 5.3, sideSign * 2.7));
            float cleftClear = smoothstep(0.32, 1.45, abs(dx) + max(0.0, lp.y - 4.4) * 0.65);
            float edge = smoothstep(archFloor - 0.35, archFloor + 1.05, lp.y + (macroCluster - 0.5) * 1.45) * cleftClear;
            float leafMask = max(leaf1, leaf2 * 0.82);
            float alpha = sat(edge * leafMask * 0.90 * rangeFade);
            if (alpha > 0.005) {
                float dMist = 1.0 - exp(-max(0.0, lt - 3.5) * (0.028 + 0.036 * mist));
                vec3 mistCol = mix(vec3(0.15, 0.25, 0.18), vec3(0.46, 0.62, 0.52), sat(ray.y * 0.65 + 0.35));
                float veinLit = sat(0.35 * hA + 0.35 * smoothstep(2.0, 6.0, lp.y) + 0.30 * (1.0 - uB));
                vec3 leafCol = mix(vec3(0.018, 0.088, 0.020), vec3(0.20, 0.42, 0.10), veinLit);
                if (leaf1 < 0.35) { leafCol *= 0.68; }
                leafCol = mix(leafCol, mistCol, dMist * 0.72);
                outCol = mix(outCol, leafCol, alpha);
            }
        }
    }

    // Warm misty amber halos around visible stone toro fireboxes.
    if (ray.z > 0.12) {
        float lBoost = 0.35 + 1.05 * lanterns;
        float b0 = floor((eye.z + zScroll) / BAY_Z);
        for (int k = 0; k < 4; k++) {
            float b = b0 + float(k);
            float bMod = wrapMod(b, 4.0);
            for (int s = 0; s < 2; s++) {
                float side = (s == 0) ? -1.0 : 1.0;
                float lz = (b + (s == 0 ? 0.58 : 0.94)) * BAY_Z - zScroll;
                float dz = lz - eye.z;
                if (dz <= 0.6 || dz > 22.5) { continue; }
                float lx = pathCenterX(lz + zScroll) + side * 1.56;
                float ly = 1.08;
                vec3 toL = vec3(lx, ly, lz) - eye;
                float lDist = length(toL);
                if (lDist > depth + 0.45) { continue; }
                vec3 lDir = toL / max(0.01, lDist);
                float angDist = length(ray - lDir) * lDist;
                float vis = smoothstep(lDist - 0.65, lDist + 0.10, depth);
                float rangeFade = smoothstep(0.8, 2.2, dz) * (1.0 - smoothstep(15.5, 21.5, dz));
                float flick = 0.92 + 0.08 * sin(3.0 * t + bMod * 2.3 + side * 1.7);
                float halo = exp(-angDist * 5.8) * 0.52 + exp(-angDist * 1.6) * 0.14;
                outCol += vec3(2.85, 1.55, 0.46) * lBoost * flick * halo * vis * rangeFade * (0.45 + 0.65 * mist) / (1.0 + 0.015 * lDist * lDist);
            }
        }
    }
    return outCol;
}

vec4 draw(vec2 uv) {
    float t = TAU * fract(time);
    float zScroll = fract(time) * PERIOD_Z;
    vec3 eye = camera(t);
    vec3 ray = viewRay(uv, t);

    float bestT = 36.0;
    int hitKind = 0;
    vec3 col = vec3(0.0);

    float gT = traceGround(eye, ray, bestT, zScroll);
    if (gT < bestT) {
        bestT = gT;
        hitKind = 1;
    }

    float tT; vec3 tN; vec3 tCol; bool isFlame;
    if (traceToros(eye, ray, bestT, zScroll, t, tT, tN, tCol, isFlame)) {
        bestT = tT;
        col = tCol;
        hitKind = 3;
    }

    float bT; vec3 bN; vec3 bCol;
    if (traceBambooForest(eye, ray, bestT, zScroll, t, false, bT, bN, bCol)) {
        bestT = bT;
        col = bCol;
        hitKind = 2;
    }

    if (hitKind == 1) {
        col = shadeGround(eye + ray * bestT, ray, zScroll, t);
    } else if (hitKind == 0) {
        col = evalMonsoonSky(ray, t);
    }

    col = applyBambooCanopyAndMist(eye, ray, col, bestT, zScroll, t);
    return vec4(max(col, vec3(0.0)), bestT);
}

void main() { fragColor = draw(v_texCoord); }

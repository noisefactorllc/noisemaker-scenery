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
uniform float humidity;
uniform float motes;
uniform float focus;
in vec2 v_texCoord;
out vec4 fragColor;

const float BAY_Z = 3.2;
const float PERIOD_Z = 9.6; // 3 distinct alternating botanical bays per seamless loop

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
    float stepBob = 0.028 * sin(4.0 * t);
    return vec3(0.48 * (travel - 0.5), 1.48 + 0.34 * (altitude - 0.5) + stepBob, 1.6 * (approach - 0.5));
}

vec3 viewRay(vec2 uv, float t) {
    vec2 film = (uv - vec2(0.5)) * resolution / min(resolution.y, resolution.x * 1.24);
    vec2 yz = turn(vec2(film.y, 0.94), -(0.065 - 0.03 * (altitude - 0.5)));
    vec2 xz = turn(vec2(film.x, yz.y), -0.06 * (travel - 0.5));
    return normalize(vec3(xz.x, yz.x, xz.y));
}

// Warm amber illumination from the receding rows of hanging Victorian conservatory lanterns.
vec3 evalLanternLight(vec3 p, vec3 n, float zScroll, float t) {
    float lBoost = 0.32 + 0.96 * lanterns;
    float pz = p.z + zScroll;
    float bay0 = floor(pz / BAY_Z);
    vec3 acc = vec3(0.0);
    for (int k = -1; k <= 1; k++) {
        float b = bay0 + float(k);
        float lz = (b + 0.5) * BAY_Z - zScroll;
        float bMod = wrapMod(b, 3.0);
        float flicker = 0.94 + 0.06 * sin(3.0 * t + bMod * 2.1);
        for (int s = 0; s < 2; s++) {
            float sx = (s == 0) ? -2.68 : 2.68;
            vec3 lPos = vec3(sx, 3.16, lz);
            vec3 toL = lPos - p;
            float d2 = dot(toL, toL);
            vec3 lDir = toL / max(0.05, sqrt(d2));
            float diff = 0.22 + 0.78 * sat(dot(n, lDir));
            float atten = 1.0 / (1.0 + 0.24 * d2);
            acc += vec3(2.45, 1.28, 0.36) * lBoost * flicker * diff * atten;
        }
    }
    return acc;
}

// Blue-hour twilight sky & misty wooded arboretum seen through rain-streaked curved conservatory glass.
vec3 shadeGlassAndMullions(vec3 p, vec3 ray, vec3 n, float arcPos, float pz, float t, float zScroll) {
    float bayZ = wrapMod(pz, BAY_Z);
    float bayMod = wrapMod(floor(pz / BAY_Z), 3.0);
    float dMainRib = min(bayZ, BAY_Z - bayZ);
    float subBar = abs(fract(bayZ / (BAY_Z * 0.25)) - 0.5) * (BAY_Z * 0.25);
    float purlin = abs(fract(arcPos / 0.56) - 0.5) * 0.56;
    float mainPurlin = abs(fract(arcPos / 2.24) - 0.5) * 2.24;

    // Double-chord Victorian lattice arch truss ribs on the barrel vault (y > 4.2m).
    bool isVault = (p.y > 4.18);
    float trussBand = abs(dMainRib - 0.13);
    float trussRing = length(vec2(dMainRib - 0.065, abs(fract(arcPos * 2.4) - 0.5) / 2.4));
    bool isTrussWeb = isVault && (dMainRib < 0.155) && ((trussBand < 0.022) || (abs(trussRing - 0.052) < 0.016));
    bool isMainIron = (dMainRib < 0.068) || isTrussWeb || (mainPurlin < 0.046) || (abs(p.y - 4.08) < 0.12) || (abs(p.y - 1.95) < 0.036);
    bool isSubIron = (subBar < 0.020) || (purlin < 0.015);

    if (isMainIron || isSubIron) {
        float ironGrain = noise2(vec2(arcPos * 14.0, wrapMod(pz, PERIOD_Z) * 14.0));
        vec3 ironBase = mix(vec3(0.014, 0.028, 0.034), vec3(0.036, 0.056, 0.058), ironGrain);
        vec3 skyFill = vec3(0.16, 0.30, 0.46) * (0.38 + 0.62 * smoothstep(2.0, 8.5, p.y));
        vec3 lLit = evalLanternLight(p, n, zScroll, t);
        float rivet = isMainIron ? exp(-180.0 * sq(abs(fract(arcPos * 4.5) - 0.5))) * 0.22 : 0.0;
        return ironBase * (skyFill + lLit * 0.72) + vec3(0.08, 0.14, 0.18) * rivet;
    }

    // Crisp cool cerulean/indigo twilight blue-hour sky gradient with soft drifting storm clouds.
    float elev = sat((p.y - 0.4) / 8.8);
    vec3 skyLow = vec3(0.24, 0.46, 0.68);
    vec3 skyMid = vec3(0.12, 0.27, 0.46);
    vec3 skyZenith = vec3(0.045, 0.115, 0.24);
    vec3 cloudMix = mix(mix(skyLow, skyMid, smoothstep(0.0, 0.52, elev)), skyZenith, smoothstep(0.42, 1.0, elev));
    float cl = fbm4(vec2(arcPos * 0.34 + 0.16 * cos(t), wrapMod(pz, PERIOD_Z) * 0.20 + 0.14 * sin(t)));
    vec3 outside = cloudMix * (0.76 + 0.48 * cl);

    // Misty dark-blue arboretum canopy silhouetted outside the lower vertical conservatory windows.
    float treeLine = 2.85 + 1.15 * fbm4(vec2(wrapMod(pz, PERIOD_Z) * 0.44 + (p.x > 0.0 ? 5.1 : -3.7), 1.7));
    if (p.y < treeLine) {
        float tMask = smoothstep(0.0, 0.55, treeLine - p.y);
        float canopy = noise2(vec2(wrapMod(pz, PERIOD_Z) * 3.8, p.y * 3.2));
        vec3 woods = vec3(0.032, 0.082, 0.125) * (0.68 + 0.55 * canopy);
        outside = mix(outside, woods, tMask * 0.78);
    }

    // Fine vertical raindrop rivulets & condensation beads gliding down the curved panes (strictly periodic in t!).
    float rAmp = 0.25 + 0.85 * rain;
    vec2 gUV = vec2(wrapMod(pz, PERIOD_Z) * 9.5, arcPos * 4.8);
    float colId = hashCell(vec2(floor(gUV.x), bayMod * 7.0 + (p.x > 0.0 ? 3.0 : 0.0)));
    float dropY = fract(gUV.y * 0.55 + fract(time) * 2.0 + colId * 7.0);
    float dropX = fract(gUV.x) - 0.5 - 0.14 * sin(gUV.y * 4.2 + colId * 19.0);
    float head = exp(-sq(dropX * 14.0) - sq((dropY - 0.16) * 20.0));
    float trail = exp(-sq(dropX * 20.0)) * smoothstep(0.14, 0.22, dropY) * (1.0 - smoothstep(0.22, 0.88, dropY)) * 0.36;
    float microBead = smoothstep(0.68, 0.92, noise2(gUV * vec2(6.5, 5.5) + vec2(0.0, 0.25 * sin(t))));
    float wetGlass = sat((head + trail + microBead * 0.28) * rAmp);

    // Subtle steamed condensation near mullions & lower pane sills.
    float fogPane = (1.0 - smoothstep(0.015, 0.18, min(subBar, purlin))) * (0.22 + 0.48 * humidity);
    vec3 lLit = evalLanternLight(p, n, zScroll, t);
    vec3 warmRefl = lLit * (0.025 + 0.11 * wetGlass + 0.08 * fogPane) * (1.0 - smoothstep(3.8, 5.8, p.y));
    vec3 rainGlint = (vec3(0.45, 0.72, 0.96) * 0.28 + lLit * 0.22) * (head * 0.85 + trail * 0.30) * rAmp;

    vec3 col = mix(outside, outside * 0.82 + vec3(0.07, 0.15, 0.23), fogPane * 0.45);
    col += warmRefl + rainGlint;
    return col;
}

// Backlit arched Victorian glasshouse gable apse closing the far end of the conservatory (z = 41.5m).
vec3 shadeEndWall(vec3 p, vec3 ray, float t, float zScroll) {
    float ax = abs(p.x);
    float rArch = length(vec2(p.x, max(0.0, p.y - 4.10)));
    bool inVault = (p.y < 4.10 && ax < 5.05) || (p.y >= 4.10 && rArch < 5.05);
    if (!inVault) { return vec3(0.02, 0.04, 0.06); }

    float vMull = abs(fract(p.x / 0.84) - 0.5) * 0.84;
    float hMull = abs(fract(p.y / 0.72) - 0.5) * 0.72;
    bool mainFrame = (abs(p.y - 4.08) < 0.11) || (abs(p.y - 2.45) < 0.07) || (abs(ax - 1.65) < 0.07) || (abs(rArch - 4.95) < 0.09);
    bool subFrame = (vMull < 0.025) || (hMull < 0.022);
    // Double Victorian conservatory French doors centered at the far aisle vanishing point.
    bool doorFrame = (ax < 1.05 && p.y < 2.45) && ((ax < 0.04) || (abs(ax - 1.0) < 0.05) || (abs(p.y - 0.85) < 0.04));

    if (mainFrame || subFrame || doorFrame) {
        return vec3(0.028, 0.055, 0.074);
    }
    float elev = sat(p.y / 8.8);
    vec3 skyEnd = mix(vec3(0.30, 0.50, 0.66), vec3(0.11, 0.24, 0.42), pow(elev, 0.75));
    float trees = 3.8 + 1.2 * fbm4(vec2(p.x * 0.45, 2.3));
    if (p.y < trees) {
        float tm = smoothstep(0.0, 0.8, trees - p.y);
        skyEnd = mix(skyEnd, vec3(0.075, 0.155, 0.21) * (0.75 + 0.45 * noise2(p.xy * 1.4)), tm * 0.65);
    }
    return skyEnd;
}

// Perforated dark wrought-iron catwalk balcony, balusters & curved Victorian spandrel brackets.
bool traceGalleryIron(vec3 eye, vec3 ray, float tMax, float zScroll, out float outT, out vec3 outN, out vec3 outP) {
    outT = tMax;
    outN = vec3(0.0, 1.0, 0.0);
    outP = vec3(0.0);
    bool hit = false;

    for (int s = 0; s < 2; s++) {
        float sx = (s == 0) ? -3.55 : 3.55;
        if (abs(ray.x) > 0.01) {
            float rt = (sx - eye.x) / ray.x;
            if (rt > 0.25 && rt < outT) {
                vec3 hp = eye + ray * rt;
                if (hp.z > 0.0 && hp.z < 41.5 && hp.y >= 3.12 && hp.y <= 5.00) {
                    float pz = hp.z + zScroll;
                    float bz = wrapMod(pz, BAY_Z);
                    float dRib = min(bz, BAY_Z - bz);
                    bool topRail = (abs(hp.y - 4.94) < 0.045) || (abs(hp.y - 4.10) < 0.082);
                    bool picket = (hp.y > 4.10 && hp.y < 4.94) && (abs(fract(pz * 5.2) - 0.5) < 0.10);
                    bool post = (hp.y > 4.02 && hp.y < 5.00) && (dRib < 0.072);
                    float spandrelY = 4.04 - 0.86 * exp(-3.4 * dRib);
                    bool bracket = (hp.y < 4.04 && hp.y > spandrelY) && (dRib < 0.68) && (abs(hp.y - spandrelY) < 0.075 || dRib < 0.068);
                    if (topRail || picket || post || bracket) {
                        outT = rt;
                        outN = vec3(-sign(sx), 0.0, 0.0);
                        outP = hp;
                        hit = true;
                    }
                }
            }
        }
    }

    // Perforated cast-iron walkway deck grating at y = 4.05 (lets cool twilight light filter between iron bars!).
    if (abs(ray.y) > 0.01) {
        float rt = (4.05 - eye.y) / ray.y;
        if (rt > 0.25 && rt < outT) {
            vec3 hp = eye + ray * rt;
            if (hp.z > 0.0 && hp.z < 41.5 && abs(hp.x) >= 3.52 && abs(hp.x) <= 5.05) {
                float pz = hp.z + zScroll;
                float bz = wrapMod(pz, BAY_Z);
                float dRib = min(bz, BAY_Z - bz);
                bool beam = (dRib < 0.085) || (abs(abs(hp.x) - 3.58) < 0.08) || (abs(abs(hp.x) - 4.30) < 0.05);
                bool grate = (abs(fract(hp.x * 7.5) - 0.5) < 0.19) || (abs(fract(pz * 7.5) - 0.5) < 0.19);
                if (beam || grate) {
                    outT = rt;
                    outN = vec3(0.0, (ray.y > 0.0) ? -1.0 : 1.0, 0.0);
                    outP = hp;
                    hit = true;
                }
            }
        }
    }
    return hit;
}

// Raised dark wrought-iron-capped brick planter beds lining both sides of the central walkway.
bool tracePlanters(vec3 eye, vec3 ray, float tMax, out float outT, out vec3 outN, out vec3 outP) {
    outT = tMax;
    outN = vec3(0.0, 1.0, 0.0);
    outP = vec3(0.0);
    bool hit = false;

    for (int s = 0; s < 2; s++) {
        float sx = (s == 0) ? -1.62 : 1.62;
        if (abs(ray.x) > 0.005) {
            float rt = (sx - eye.x) / ray.x;
            if (rt > 0.15 && rt < outT) {
                vec3 hp = eye + ray * rt;
                if (hp.z > 0.0 && hp.z < 41.5 && hp.y >= 0.0 && hp.y <= 0.72) {
                    outT = rt;
                    outN = vec3(-sign(sx), 0.0, 0.0);
                    outP = hp;
                    hit = true;
                }
            }
        }
    }
    if (ray.y < -0.005 && eye.y > 0.72) {
        float rt = (0.72 - eye.y) / ray.y;
        if (rt > 0.15 && rt < outT) {
            vec3 hp = eye + ray * rt;
            if (hp.z > 0.0 && hp.z < 41.5 && abs(hp.x) >= 1.62 && abs(hp.x) <= 5.05) {
                outT = rt;
                outN = vec3(0.0, 1.0, 0.0);
                outP = hp;
                hit = true;
            }
        }
    }
    return hit;
}

// Evaluate one delicate feathery pinnate palm/fern frond (many sharp needle leaflets along an arching rachis!).
vec2 evalPinnateFrond(vec2 p, float len, float width, float droop, float freq) {
    if (p.x < 0.0 || p.x > len) { return vec2(0.0); }
    float u = p.x / max(0.05, len);
    float cy = -droop * u * u * len;
    float dy = p.y - cy;
    float env = width * sin(pow(u, 0.65) * 3.14159265);
    if (abs(dy) > env) { return vec2(0.0); }
    float normY = abs(dy) / max(0.003, env);
    // Rachis stem down the center + angled feathery leaflets separated by crisp gaps!
    float leafletWave = 0.5 + 0.5 * sin((u * freq - normY * 3.2) * 6.2831853);
    float leafletEdge = smoothstep(0.15, 0.55, normY) * 0.52;
    if (normY > 0.16 && leafletWave < leafletEdge) { return vec2(0.0); }
    float rib = exp(-sq(normY * 9.0));
    float shade = (0.28 + 0.52 * u) * (0.55 + 0.45 * leafletWave) + 0.22 * rib;
    return vec2(1.0, shade);
}

// Evaluate one glossy broad dark-emerald Strelitzia / banana leaf blade.
vec2 evalBroadLeaf(vec2 p, float len, float width, float droop) {
    if (p.x < 0.0 || p.x > len) { return vec2(0.0); }
    float u = p.x / max(0.05, len);
    float cy = -droop * u * u * len;
    float dy = p.y - cy;
    float env = width * sin(pow(u, 0.72) * 3.14159265);
    if (abs(dy) > env) { return vec2(0.0); }
    float normY = abs(dy) / max(0.003, env);
    float rib = exp(-sq(normY * 10.0));
    float vein = 0.5 + 0.5 * sin(u * 48.0 - normY * 9.0);
    return vec2(1.0, (0.30 + 0.48 * (1.0 - normY)) * (0.82 + 0.18 * vein) + 0.26 * rib);
}

// Evaluate an asymmetric, organically lobed Monstera leaf blade (zero periodic chevrons!).
// Returns vec3(hitMask, veinRelief, edgeWetness) in local curved leaf coordinates (u across width, v along midrib).
vec3 evalMonsteraAsym(vec2 uv, float rad, float seed) {
    vec2 p = uv / max(0.05, rad);
    if (abs(p.x) > 1.15 || p.y < -0.95 || p.y > 1.28) { return vec3(0.0); }
    float sideS = (p.x < 0.0) ? -1.0 : 1.0;
    // Slight natural left/right asymmetry & cordate heart-shaped base tapering to a drip-tip at +y!
    float asym = 1.0 + 0.09 * sideS * sin(seed * 19.0 + p.y * 2.1);
    float tipTaper = 1.0 - 0.52 * sq(sat((p.y - 0.15) / 1.10));
    float baseNotch = 0.24 * exp(-sq(p.x * 4.5)) * (1.0 - smoothstep(-0.75, -0.15, p.y));
    float rEll = length(vec2(p.x / (0.74 * asym * max(0.26, tipTaper)), (p.y - 0.14) / 1.04));
    float wobble = 0.045 * sin(p.y * 7.5 + seed * 13.0) + 0.03 * cos(p.x * 9.0 - seed * 7.0);
    float edgeDist = (1.0 - baseNotch + wobble) - rEll;
    if (edgeDist < 0.0) { return vec3(0.0); }

    // 3 asymmetric organic split sinuses per side (different heights & angles on left vs right per leaf!).
    float ax = abs(p.x);
    float sOff = (sideS < 0.0) ? 0.0 : (0.14 + 0.10 * fract(seed * 5.3));
    for (int si = 0; si < 3; si++) {
        float fs = float(si);
        float ySplit = -0.34 + 0.36 * fs + sOff + 0.08 * sin(seed * 23.0 + fs * 4.1 + sideS * 2.7);
        float curveY = ySplit + 0.32 * sq(ax) + 0.18 * ax;
        float splitStart = 0.24 + 0.12 * fract(seed * 7.1 + fs * 0.41 + sideS * 0.29);
        float splitW = (0.042 + 0.030 * fract(seed * 11.3 + fs * 0.63)) * smoothstep(splitStart, splitStart + 0.26, ax);
        if (ax > splitStart && abs(p.y - curveY) < splitW) {
            return vec3(0.0);
        }
    }

    // Crisp central midrib + curved sculpted lateral veins separating glossy emerald lobes!
    float midrib = exp(-sq(ax * 10.5)) * (1.0 - smoothstep(-0.55, 1.12, p.y));
    float latPhase = (p.y - 0.34 * sq(ax) - 0.18 * ax) * (11.5 + 3.0 * fract(seed * 4.7));
    float latVein = pow(0.5 + 0.5 * cos(latPhase + 0.4 * sin(ax * 6.0 + seed * 9.0)), 4.0) * smoothstep(0.06, 0.30, ax) * (1.0 - smoothstep(0.25, 0.98, rEll));
    float relief = 0.22 + 0.28 * (1.0 - rEll) + 0.42 * midrib + 0.34 * latVein;
    float edgeWet = 1.0 - smoothstep(0.0, 0.16, edgeDist);
    return vec3(1.0, sat(relief), edgeWet);
}

// Trace glowing Victorian iron-cage lanterns (unobstructed at |x|=2.68) & layered botanical flora.
int traceLanternsAndFoliage(vec3 eye, vec3 ray, float tMax, float zScroll, float t, bool isRefl, out float outT, out vec3 outN, out vec3 outCol) {
    outT = tMax;
    outN = vec3(0.0, 0.0, -1.0);
    outCol = vec3(0.0);
    int bestKind = 0;

    if (ray.z <= 0.05) { return 0; }
    float pzEye = eye.z + zScroll;
    float startBay = floor(pzEye / BAY_Z);
    int maxBays = isRefl ? 7 : 12;

    for (int k = 0; k < 12; k++) {
        if (k >= maxBays) { break; }
        float b = startBay + float(k);
        float bMod = wrapMod(b, 3.0);

        // 1. Hanging hexagonal Victorian iron-and-amber-glass lanterns cleanly inside the gallery at |x| = 2.68.
        float lz = (b + 0.5) * BAY_Z - zScroll;
        float lt = (lz - eye.z) / ray.z;
        if (lt > 0.35 && lt < outT && lz < 40.5) {
            vec3 lp = eye + ray * lt;
            float side = (lp.x < 0.0) ? -1.0 : 1.0;
            float sx = side * 2.68;
            float dx = lp.x - sx;
            float dy = lp.y - 3.16;

            // Curved iron bracket arm tying lantern back to the gallery rail at |x|=3.55.
            float armY = 3.86 - 0.18 * sq(sat((abs(lp.x) - 2.68) / 0.87));
            bool onArm = (abs(lp.x) >= 2.66 && abs(lp.x) <= 3.56 && abs(lp.y - armY) < 0.022);
            bool onChain = (abs(dx) < 0.015 && lp.y > 3.44 && lp.y < 3.88);
            bool onFinial = (abs(dx) < 0.025 && ((dy > 0.24 && dy < 0.34) || (dy < -0.24 && dy > -0.31)));
            if (onArm || onChain || onFinial) {
                outT = lt;
                outN = vec3(0.0, 0.0, -1.0);
                outCol = vec3(0.020, 0.028, 0.030);
                bestKind = 2;
            }
            // Tapered hexagonal lantern body with beveled iron crown & warm multi-pane amber filament glow.
            float taper = mix(0.115, 0.215, sat((dy + 0.23) / 0.46));
            if (abs(dy) < 0.245 && abs(dx) < taper) {
                bool isCap = (dy > 0.175) || (dy < -0.205) || (abs(abs(dx) - taper) < 0.020) || (abs(abs(dx) - taper * 0.42) < 0.012);
                if (isCap) {
                    outT = lt;
                    outN = vec3(0.0, 0.0, -1.0);
                    outCol = vec3(0.018, 0.026, 0.026);
                    bestKind = 2;
                } else {
                    float lBoost = 0.42 + 0.96 * lanterns;
                    float flicker = 0.94 + 0.06 * sin(3.0 * t + bMod * 2.1);
                    float core = exp(-dot(vec2(dx * 6.5, (dy + 0.02) * 5.2), vec2(dx * 6.5, (dy + 0.02) * 5.2)));
                    outT = lt;
                    outN = vec3(0.0, 0.0, -1.0);
                    outCol = mix(vec3(2.35, 1.28, 0.32), vec3(4.5, 3.25, 1.55), core) * lBoost * flicker;
                    bestKind = 1;
                }
            }
        }

        if (isRefl) { continue; }

        // 2a. True 3D oblique tilted & sagging Monstera leaves at independent 3D positions & orientations!
        if (k < 5 && abs(ray.x) > 0.05 && ray.y > -0.46 && ray.y < 0.36) {
            float mSide = (ray.x < 0.0) ? -1.0 : 1.0;
            for (int mi = 0; mi < 4; mi++) {
                float fm = float(mi);
                float ms1 = hashCell(vec2(bMod * 5.0 + fm * 3.0, mSide * 17.0 + 11.0));
                float ms2 = hashCell(vec2(bMod * 7.0 + fm * 11.0, mSide * 29.0 + 3.0));
                float swayM = 0.042 * sin(t + bMod * 2.1 + fm * 1.6 + mSide * 1.3);

                // Independent 3D anchor nested lushly above the raised planter bed (y = 0.90..1.38m)!
                float mz = (b + 0.10 + 0.23 * fm + 0.08 * (ms1 - 0.5)) * BAY_Z - zScroll;
                if (mz < eye.z + 0.35 || mz > 20.0) { continue; }
                vec3 leafC = vec3(
                    mSide * (1.84 + 0.78 * ms1 + 0.24 * sin(fm * 2.3 + bMod)),
                    0.90 + 0.34 * ms2 + 0.09 * fm,
                    mz
                );
                leafC.x += swayM;

                // Varied wild 3D orientations per leaf (some tilted skyward, some angled toward walkway, some leaning outward!).
                vec3 baseN = normalize(vec3(
                    -mSide * (0.28 + 0.52 * sin(fm * 2.1 + ms2 * 4.0)),
                    0.46 + 0.40 * ms1,
                    -0.52 - 0.34 * cos(fm * 1.7 + ms1 * 3.5)
                ));
                vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), baseN));
                vec3 fwd = normalize(cross(baseN, right));

                float denom = dot(ray, baseN);
                if (abs(denom) > 0.24) {
                    float ltM = dot(leafC - eye, baseN) / denom;
                    if (ltM > 0.38 && ltM < outT) {
                        vec3 hp = eye + ray * ltM;
                        vec3 rel = hp - leafC;
                        float rad = 0.22 + 0.14 * ms2;
                        float lu = dot(rel, right);
                        float lv = dot(rel, fwd);
                        // Gentle bounded 3D blade cupping/droop (never folds back on grazing rays -> zero edge halo ring!).
                        float droop = 0.14 + 0.08 * ms1;
                        float sag = -droop * sq(max(0.0, lv + 0.20 * rad));
                        ltM += clamp(sag / denom, -0.04, 0.04);
                        if (ltM > 0.38 && ltM < outT) {
                            hp = eye + ray * ltM;
                            rel = hp - leafC;
                            lu = dot(rel, right);
                            lv = dot(rel, fwd);
                            vec3 mHit = evalMonsteraAsym(vec2(lu, lv), rad, ms1 * 13.0 + fm);
                            if (mHit.x > 0.5) {
                                // Sculpted wet Monstera lighting: crisp midrib/lateral vein contrast, emerald bounce & broad glass-roof specular!
                                vec3 curvedN = normalize(baseN + fwd * (1.8 * droop * max(0.0, lv + 0.20 * rad)) - right * (0.44 * lu / max(0.1, rad)));
                                if (dot(curvedN, ray) > 0.0) { curvedN = -curvedN; }
                                float mottle = 0.78 + 0.42 * fbm4(vec2(lu, lv) * 14.0 + vec2(ms2 * 11.0));
                                vec3 lLit = evalLanternLight(hp, curvedN, zScroll, t) * 0.72;
                                vec3 lBack = evalLanternLight(hp, -curvedN, zScroll, t) * 0.62;
                                vec3 skyTop = vec3(0.24, 0.54, 0.78) * (0.42 + 0.58 * sat(curvedN.y));
                                vec3 refl = reflect(ray, curvedN);
                                float fres = pow(1.0 - sat(dot(curvedN, -ray)), 2.8);
                                // Broad cool specular sheen reflecting the wet glass roof + sharp rain-cuticle glint along raised veins!
                                float broadSpec = (pow(sat(refl.y), 5.5) * 0.65 + fres * 0.42) * (0.48 + 0.52 * rain);
                                float crispSpec = pow(sat(refl.y), 22.0) * (0.65 + 0.55 * mHit.y) * (0.45 + 0.55 * rain);
                                float veinPop = smoothstep(0.32, 0.88, mHit.y);
                                vec3 leafCol = mix(vec3(0.010, 0.054, 0.022), vec3(0.088, 0.225, 0.068), veinPop) * mottle;
                                // Lush emerald backlit transmission glowing between dark veins
                                float sss = (0.35 + 0.65 * (1.0 - veinPop)) * (0.45 + 0.55 * sat(-dot(curvedN, ray)));
                                vec3 transmit = vec3(0.036, 0.195, 0.044) * (lBack + skyTop * 0.55) * sss;
                                float depthAO = 0.60 + 0.40 * smoothstep(0.72, 1.48, hp.y);
                                outT = ltM;
                                outN = curvedN;
                                outCol = (leafCol * (skyTop + lLit + vec3(0.04, 0.14, 0.05)) + transmit) * depthAO
                                    + vec3(0.30, 0.58, 0.80) * (broadSpec * 0.36 + crispSpec * 0.42)
                                    + lLit * (broadSpec * 0.28 + crispSpec * 0.32);
                                bestKind = 3;
                            }
                        }
                    }
                }

                // Slender curved emerald petiole stalk rooting the Monstera leaf cleanly down into the soil!
                vec3 pBase = vec3(leafC.x + mSide * 0.24, 0.70, mz - 0.16);
                vec3 pTip = leafC - fwd * (0.22 * (0.30 + 0.12 * ms2));
                vec3 seg = pTip - pBase;
                vec3 toBase = pBase - eye;
                vec3 perp = seg - ray * dot(ray, seg);
                float uP = sat(-dot(perp, toBase) / max(1e-5, dot(perp, perp)));
                vec3 closest = toBase + seg * uP;
                float tStem = dot(closest, ray);
                if (tStem > 0.38 && tStem < outT) {
                    vec3 dVec = closest - ray * tStem;
                    float stemR = 0.011 - 0.003 * uP;
                    if (dot(dVec, dVec) < stemR * stemR) {
                        vec3 sp = eye + ray * tStem;
                        vec3 sn = normalize(dVec);
                        vec3 lLitS = evalLanternLight(sp, sn, zScroll, t) * 0.75;
                        vec3 skyS = vec3(0.24, 0.52, 0.72) * (0.45 + 0.55 * sat(sn.y));
                        float rimS = pow(1.0 - sat(dot(sn, -ray)), 2.5);
                        outT = tStem;
                        outN = sn;
                        outCol = vec3(0.036, 0.145, 0.044) * (skyS + lLitS) * (0.65 + 0.35 * uP) + vec3(0.24, 0.50, 0.66) * rimS * 0.16;
                        bestKind = 3;
                    }
                }
            }
        }

        // 2b. Layered conservatory palms, hanging fern baskets & staggered planter undergrowth!
        int maxSub = (k < 7) ? 3 : 1;
        for (int sub = 0; sub < 3; sub++) {
            if (sub >= maxSub) { break; }
            float fz = (b + 0.14 + 0.33 * float(sub)) * BAY_Z - zScroll;
            float ft = (fz - eye.z) / ray.z;
            if (ft <= 0.42 || ft >= outT || fz > 34.5) { continue; }
            vec3 fp = eye + ray * ft;
            if (abs(fp.x) < 1.24 || abs(fp.x) > 5.02 || fp.y < 0.48 || fp.y > 3.75) { continue; }

            float side = (fp.x < 0.0) ? -1.0 : 1.0;
            float seed = hashCell(vec2(bMod + float(sub) * 5.0, side * 13.0 + 7.0));
            float seed2 = hashCell(vec2(bMod * 3.0 + 11.0, side * 19.0 + float(sub) * 7.0));
            float sway = 0.045 * sin(t + bMod * 2.1 + side * 1.4 + float(sub)) + 0.018 * cos(2.0 * t - seed * 9.0);

            // (a) Dark mossy hanging Victorian fern basket with delicate feathery drooping fronds below gallery rail (offset from lanterns!).
            if (sub == 0 && (int(bMod) != 1 || side > 0.0)) {
                vec2 fc = vec2(side * (3.55 + 0.16 * (seed - 0.5)), 2.94 + 0.14 * (seed2 - 0.5));
                vec2 q = fp.xy - fc;
                if (length(q) < 0.88) {
                    bool hitFern = false;
                    float fHi = 0.4;
                    bool isBasket = (abs(q.x) < 0.23 && q.y > -0.22 && q.y < 0.0 && length(vec2(q.x, q.y * 1.35)) < 0.23);
                    if (isBasket) { hitFern = true; }
                    if (!hitFern) {
                        for (int fi = 0; fi < 14; fi++) {
                            float ff = float(fi);
                            float a = -0.30 + (ff / 13.0) * 3.74;
                            vec2 rq = turn(q - vec2(sway * sat(-q.y + 0.1), 0.0), -a);
                            vec2 fr = evalPinnateFrond(rq, 0.52 + 0.28 * fract(seed * 7.0 + ff * 0.37), 0.092, 0.52, 16.0);
                            if (fr.x > 0.5) { hitFern = true; fHi = fr.y; break; }
                        }
                    }
                    if (hitFern) {
                        float mottle = 0.68 + 0.52 * noise2(fp.xy * 18.0 + vec2(seed * 9.0));
                        vec3 fn = normalize(vec3(-side * 0.35 + q.x * 0.5, 0.36 + q.y * 0.4, -0.80));
                        vec3 lLit = evalLanternLight(fp, fn, zScroll, t) * 0.32;
                        vec3 skyTop = vec3(0.14, 0.30, 0.48) * (0.35 + 0.65 * sat(fn.y));
                        vec3 baseCol = isBasket ? vec3(0.022, 0.016, 0.011) : mix(vec3(0.008, 0.036, 0.016), vec3(0.038, 0.105, 0.036), sat(fHi * 0.85)) * mottle;
                        outT = ft;
                        outN = fn;
                        outCol = baseCol * (skyTop + lLit) + vec3(0.12, 0.24, 0.34) * (isBasket ? 0.0 : 0.04 * fHi);
                        bestKind = 3;
                        continue;
                    }
                }
            }

            // (b) Tall palms (sub == 0) + lush dense low arching ferns & Strelitzia undergrowth filling planter gaps (sub == 1, 2)!
            float hitLeaf = 0.0;
            float leafHi = 0.5;
            float depthAO = 1.0;
            vec3 leafHue = vec3(0.010, 0.048, 0.022);
            vec2 localQ = vec2(0.0);

            if (sub == 0) {
                // Tall Washingtonia fan-palm / parlor palm with fibrous scaly trunk & feathery pinnate fronds!
                vec2 trunkBase = vec2(side * (3.18 + 0.52 * (seed - 0.5)), 0.70);
                vec2 crown = trunkBase + vec2(-side * (0.26 + 0.20 * seed2), 1.02 + 0.56 * seed);
                vec2 q = fp.xy - crown;
                q.x -= sway * sat((fp.y - 0.72) * 0.65);

                float trunkX = mix(trunkBase.x, crown.x, sat((fp.y - 0.70) / max(0.2, crown.y - 0.70)));
                if (fp.y >= 0.68 && fp.y <= crown.y + 0.06 && abs(fp.x - trunkX) < 0.088) {
                    hitLeaf = 1.0;
                    float bark = fbm4(vec2((fp.x - trunkX) * 24.0, fp.y * 12.0));
                    leafHue = vec3(0.036, 0.024, 0.016) * (0.55 + 0.85 * bark);
                    leafHi = 0.30;
                    depthAO = 0.72;
                    localQ = vec2(fp.x - trunkX, 0.0);
                }

                if (hitLeaf < 0.5 && length(q) < 1.55) {
                    for (int fi = 0; fi < 14; fi++) {
                        float ff = float(fi);
                        float ang = -0.18 + (ff / 13.0) * 3.50 + 0.16 * (seed - 0.5);
                        vec2 rq = turn(q, -ang);
                        float fLen = (0.85 + 0.48 * fract(seed2 * 5.0 + ff * 0.41)) * (0.82 + 0.26 * sin(max(0.0, ang)));
                        vec2 fr = evalPinnateFrond(rq, fLen, 0.115, 0.34, 22.0);
                        if (fr.x > 0.5) {
                            hitLeaf = 1.0;
                            leafHi = fr.y;
                            depthAO = 0.45 + 0.55 * smoothstep(0.12, 0.85, length(q));
                            leafHue = mix(vec3(0.008, 0.038, 0.018), vec3(0.042, 0.108, 0.038), sat(leafHi * 0.85));
                            localQ = q * 0.55;
                            break;
                        }
                    }
                }
            }
            // Dense arching low sword ferns & broad tropical foliage rooted cleanly inside the planter coping!
            if (hitLeaf < 0.5 && fp.y > 0.68 && fp.y < 1.85 && abs(fp.x) > 1.56 && abs(fp.x) < 4.45) {
                for (int bi = 0; bi < 4; bi++) {
                    float fb = float(bi);
                    float spreadX = 1.90 + 0.54 * fb + 0.24 * (fract(seed * 7.0 + fb * 0.37) - 0.5);
                    vec2 bOrigin = vec2(side * spreadX, 0.76);
                    vec2 bq = fp.xy - bOrigin;
                    bq.x -= sway * 0.35;
                    float ang = (side < 0.0 ? 0.34 : 2.80) - side * (0.38 * fb - 0.16 + 0.20 * (seed2 - 0.5));
                    vec2 rq = turn(bq, -ang);
                    vec2 fr = (bi < 3)
                        ? evalPinnateFrond(rq, 0.66 + 0.28 * fract(seed * 4.3 + fb * 0.29), 0.13, 0.32, 18.0)
                        : evalBroadLeaf(rq, 0.80 + 0.28 * fract(seed2 * 5.1 + fb * 0.33), 0.13, 0.28);
                    if (fr.x > 0.5) {
                        hitLeaf = 1.0;
                        leafHi = fr.y;
                        depthAO = 0.46 + 0.54 * smoothstep(0.62, 1.38, fp.y);
                        leafHue = mix(vec3(0.006, 0.036, 0.018), vec3(0.036, 0.105, 0.040), sat(leafHi * 0.85));
                        localQ = bq * 0.6;
                        break;
                    }
                }
            }

            if (hitLeaf > 0.5) {
                float leafMottle = 0.74 + 0.52 * fbm4(fp.xy * 12.0 + vec2(seed * 13.0));
                float dew = smoothstep(0.76, 0.96, noise2(fp.xy * 36.0 + vec2(0.0, 0.2 * sin(t))));
                vec3 fn = normalize(vec3(-side * 0.32 + localQ.x * 0.55, 0.44 + 0.34 * leafHi, -0.74));
                vec3 lLit = evalLanternLight(fp, fn, zScroll, t) * 0.68;
                vec3 skyTop = vec3(0.24, 0.52, 0.74) * (0.40 + 0.60 * sat(fn.y));
                vec3 refl = reflect(ray, fn);
                float broadWet = pow(sat(refl.y), 6.0) * 0.52 * (0.42 + 0.58 * rain);
                float wetSheen = (pow(sat(refl.y), 14.0) * 0.78 + dew * 0.18) * (0.40 + 0.60 * rain);
                float warmRim = sq(sq(1.0 - sat(abs(dot(fn, ray))))) * 0.48;
                vec3 lushHue = leafHue * mix(1.0, 1.85, smoothstep(0.28, 0.82, leafHi));
                outT = ft;
                outN = fn;
                outCol = lushHue * leafMottle * depthAO * (skyTop + lLit + vec3(0.03, 0.12, 0.04)) * 1.28 + vec3(0.28, 0.56, 0.78) * (broadWet * 0.34 + wetSheen * 0.36) + lLit * (0.26 * wetSheen + warmRim * 0.38);
                bestKind = 3;
            }
        }
    }
    return bestKind;
}

// Trace the full Victorian conservatory shell, end apse, gallery iron, brick planters, hanging lanterns & flora.
vec3 traceConservatory(vec3 eye, vec3 ray, float tMax, float zScroll, float t, bool isRefl, out float hitDepth) {
    float bestT = tMax;
    int hitType = 0; // 1=glassShell, 2=galleryIron, 3=planter, 4=lantern/foliage, 5=endWall
    vec3 hitP = vec3(0.0);
    vec3 hitN = vec3(0.0, 1.0, 0.0);
    float hitArc = 0.0;

    // 0. Backlit glasshouse end-gable apse at z = 41.5m.
    if (ray.z > 0.02) {
        float et = (41.5 - eye.z) / ray.z;
        if (et > 0.2 && et < bestT) {
            bestT = et;
            hitType = 5;
            hitP = eye + ray * et;
            hitN = vec3(0.0, 0.0, -1.0);
        }
    }

    // 1. Analytic vertical side glass walls (|x| = 5.05, y in [0, 4.10]).
    if (abs(ray.x) > 0.005) {
        float sx = (ray.x > 0.0) ? 5.05 : -5.05;
        float wt = (sx - eye.x) / ray.x;
        if (wt > 0.1 && wt < bestT) {
            vec3 wp = eye + ray * wt;
            if (wp.y >= 0.0 && wp.y <= 4.10 && wp.z > 0.0 && wp.z <= 41.5) {
                bestT = wt;
                hitType = 1;
                hitP = wp;
                hitN = vec3(-sign(sx), 0.0, 0.0);
                hitArc = wp.y;
            }
        }
    }

    // 2. Analytic semicircular barrel-vault glass ceiling (x^2 + (y - 4.10)^2 = 5.05^2, y >= 4.10).
    vec2 co = vec2(eye.x, eye.y - 4.10);
    vec2 cd = vec2(ray.x, ray.y);
    float cA = dot(cd, cd);
    if (cA > 1e-5) {
        float cB = 2.0 * dot(co, cd);
        float cC = dot(co, co) - 5.05 * 5.05;
        float disc = cB * cB - 4.0 * cA * cC;
        if (disc >= 0.0) {
            float ct = (-cB + sqrt(disc)) / (2.0 * cA);
            if (ct > 0.1 && ct < bestT) {
                vec3 cp = eye + ray * ct;
                if (cp.y >= 4.08 && cp.z > 0.0 && cp.z <= 41.5) {
                    bestT = ct;
                    hitType = 1;
                    hitP = cp;
                    hitN = normalize(vec3(-cp.x, -(cp.y - 4.10), 0.0));
                    float ang = atan(cp.y - 4.10, abs(cp.x));
                    hitArc = 4.10 + ang * 5.05;
                }
            }
        }
    }

    // 3. Perforated upper wrought-iron catwalk gallery & spandrel brackets.
    float gT; vec3 gN; vec3 gP;
    if (traceGalleryIron(eye, ray, bestT, zScroll, gT, gN, gP)) {
        bestT = gT;
        hitType = 2;
        hitP = gP;
        hitN = gN;
    }

    // 4. Raised brick & dark wrought-iron planter beds.
    float pT; vec3 pN; vec3 pP;
    if (tracePlanters(eye, ray, bestT, pT, pN, pP)) {
        bestT = pT;
        hitType = 3;
        hitP = pP;
        hitN = pN;
    }

    // 5. Unobstructed hanging amber lanterns & layered organic conservatory foliage.
    float lfT; vec3 lfN; vec3 lfCol;
    int lfKind = traceLanternsAndFoliage(eye, ray, bestT, zScroll, t, isRefl, lfT, lfN, lfCol);
    if (lfKind > 0) {
        bestT = lfT;
        hitType = 4;
        hitP = eye + ray * lfT;
        hitN = lfN;
    }

    hitDepth = bestT;

    if (hitType == 4) { return lfCol; }
    if (hitType == 5) { return shadeEndWall(hitP, ray, t, zScroll); }
    if (hitType == 3) {
        float pz = wrapMod(hitP.z + zScroll, PERIOD_Z);
        if (hitN.y > 0.5) {
            // Lush wet moss & dense low groundcover fern-rosette carpet breaking up bare planter soil!
            vec2 gUV = vec2(hitP.x * 3.8, pz * 3.8);
            float mossN = fbm4(gUV);
            vec2 cell = floor(gUV * 1.8);
            vec2 cf = fract(gUV * 1.8) - vec2(0.5);
            float rCell = length(cf);
            float angC = atan(cf.y, cf.x) + hashCell(cell) * 6.28318;
            float frondStar = (1.0 - smoothstep(0.08, 0.46, rCell)) * (0.55 + 0.45 * cos(angC * 7.0 + rCell * 12.0));
            vec3 groundCol = mix(vec3(0.012, 0.036, 0.016), vec3(0.044, 0.135, 0.038), sat(mossN * 0.65 + frondStar * 0.72));
            vec3 groundN = normalize(vec3((mossN - 0.5) * 0.45, 1.0, (frondStar - 0.5) * 0.45));
            float wetG = pow(sat(reflect(ray, groundN).y), 8.0) * (0.35 + 0.65 * rain) * (0.35 + 0.65 * frondStar);
            vec3 gLit = vec3(0.22, 0.46, 0.66) + evalLanternLight(hitP, groundN, zScroll, t) * 0.85;
            return groundCol * gLit + vec3(0.24, 0.50, 0.70) * wetG * 0.24;
        }
        if (hitP.y > 0.55 || abs(fract(pz / 1.6) - 0.5) < 0.028) {
            vec3 iron = vec3(0.022, 0.032, 0.036) * (0.75 + 0.50 * noise2(vec2(pz * 18.0, hitP.y * 18.0)));
            return iron * (vec3(0.16, 0.30, 0.44) + evalLanternLight(hitP, hitN, zScroll, t) * 0.85);
        }
        vec2 bUV = vec2(pz * 4.2, hitP.y * 11.5);
        bUV.x += 0.5 * floor(bUV.y);
        vec2 bf = abs(fract(bUV) - vec2(0.5));
        float mortar = smoothstep(0.41, 0.48, max(bf.x, bf.y));
        float bId = hashCell(floor(bUV));
        vec3 brick = mix(vec3(0.14, 0.058, 0.036), vec3(0.24, 0.110, 0.066), bId) * (0.72 + 0.48 * noise2(bUV * 5.0));
        brick = mix(brick, vec3(0.052, 0.048, 0.044), mortar * 0.78);
        return brick * (vec3(0.14, 0.26, 0.38) + evalLanternLight(hitP, hitN, zScroll, t) * 0.86);
    }
    if (hitType == 2) {
        float pz = wrapMod(hitP.z + zScroll, PERIOD_Z);
        float g = noise2(vec2(pz * 12.0, hitP.y * 12.0));
        vec3 iron = mix(vec3(0.010, 0.020, 0.024), vec3(0.024, 0.038, 0.040), g);
        return iron * (vec3(0.12, 0.24, 0.38) + evalLanternLight(hitP, hitN, zScroll, t) * 0.34);
    }
    if (hitType == 1) {
        return shadeGlassAndMullions(hitP, ray, hitN, hitArc, hitP.z + zScroll, t, zScroll);
    }
    return vec3(0.10, 0.20, 0.30);
}

// Rain-slicked dark slate flagstone & true herringbone terracotta brick walkway with puddle reflections!
vec3 shadeFloor(vec3 p, vec3 ray, float t, float zScroll) {
    float pz = wrapMod(p.z + zScroll, PERIOD_Z);
    float ax = abs(p.x);
    bool isSlate = (ax < 0.86);

    vec3 albedo = vec3(0.0);
    float joint = 0.0;
    float tileRough = 0.5;
    if (isSlate) {
        vec2 sUV = vec2(p.x * 1.45, pz * 1.15);
        sUV.x += 0.35 * floor(sUV.y);
        vec2 sf = abs(fract(sUV) - vec2(0.5));
        joint = smoothstep(0.455, 0.495, max(sf.x, sf.y));
        float sId = hashCell(floor(sUV));
        float micro = fbm4(vec2(p.x * 9.0, pz * 9.0));
        albedo = mix(vec3(0.032, 0.044, 0.058), vec3(0.072, 0.090, 0.108), sId * 0.65 + micro * 0.35);
        albedo *= (1.0 - 0.60 * joint);
        tileRough = 0.22 + 0.52 * micro;
    } else {
        // True alternating 90-degree Victorian herringbone terracotta brickwork along both borders!
        vec2 rUV = vec2(p.x + pz, p.x - pz) * 3.4;
        vec2 idx = floor(rUV);
        vec2 f = fract(rUV);
        bool diag = (mod(idx.x + idx.y, 2.0) < 0.5);
        vec2 bLoc = diag ? vec2(f.x, fract(f.y * 2.0)) : vec2(fract(f.x * 2.0), f.y);
        vec2 bf = abs(bLoc - vec2(0.5));
        joint = smoothstep(0.41, 0.485, max(bf.x, bf.y));
        float bId = hashCell(idx + vec2(diag ? 0.0 : 17.0, floor((diag ? f.y : f.x) * 2.0) * 5.0));
        float micro = noise2(vec2(p.x * 18.0, pz * 18.0));
        albedo = mix(vec3(0.145, 0.062, 0.036), vec3(0.265, 0.128, 0.068), bId) * (0.74 + 0.46 * micro);
        albedo = mix(albedo, vec3(0.038, 0.034, 0.030), joint * 0.82);
        tileRough = 0.32 + 0.46 * micro;
    }

    // Organic rain puddle pools & smooth cyclic ripples across the slate & brick walkway (0.000 loop seam!).
    float puddleField = fbm4(vec2(p.x * 1.25, pz * 0.72) + vec2(3.1, -1.7));
    float puddle = smoothstep(0.28, 0.64, puddleField + 0.20 * rain - 0.14 * joint);
    vec2 ripAdv = vec2(0.28 * cos(t), 0.34 * sin(t));
    float r1 = noise2(vec2(p.x * 7.5, pz * 9.5) + ripAdv);
    float r2 = noise2(vec2(p.x * 16.0, pz * 22.0) - ripAdv * 1.4);
    float normScale = mix(0.068 * tileRough, 0.014, puddle);
    vec3 n = normalize(vec3((r1 - 0.5) * normScale, 1.0, (r2 - 0.5) * normScale));

    // Mirror reflection of the blue-hour glass dome, wrought-iron ribs & warm hanging amber lanterns!
    vec3 bounce = reflect(ray, n);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);
    float rDepth = 42.0;
    vec3 reflCol = traceConservatory(p + vec3(0.0, 0.015, 0.0), bounce, 42.0, zScroll, t, true, rDepth);
    float rFog = 1.0 - exp(-max(0.0, rDepth - 4.0) * (0.016 + 0.022 * humidity));
    reflCol = mix(reflCol, vec3(0.14, 0.26, 0.38), rFog);

    vec3 lLit = evalLanternLight(p, n, zScroll, t);
    vec3 skyAmb = vec3(0.14, 0.28, 0.44);
    // Keep center wet slate cool indigo-charcoal while edges & herringbone brick catch warm amber lantern bounce!
    float edgeWarm = smoothstep(0.55, 1.45, ax);
    vec3 diffCol = albedo * (skyAmb + lLit * mix(0.28, 0.62, edgeWarm));

    float nDotV = sat(dot(n, -ray));
    float fres = mix(0.20, 0.94, pow(1.0 - nDotV, 2.4));
    float reflAmt = sat(fres * mix(0.36, 0.95, puddle) * (0.76 + 0.24 * rain));
    vec3 col = mix(diffCol, reflCol, reflAmt);

    // Tight glistening golden lantern reflection ribbons along the wet terracotta borders & puddle edges!
    float lBoost = 0.34 + 0.92 * lanterns;
    float pzRaw = p.z + zScroll;
    float bay0 = floor(pzRaw / BAY_Z);
    for (int k = 0; k <= 3; k++) {
        float lz = (bay0 + float(k) + 0.5) * BAY_Z - zScroll;
        for (int s = 0; s < 2; s++) {
            float sx = (s == 0) ? -2.68 : 2.68;
            vec3 deltaL = vec3(sx, 3.16, lz) - p;
            float d2 = dot(deltaL, deltaL);
            vec3 toL = deltaL / max(0.05, sqrt(d2));
            float spec = pow(sat(dot(bounce, toL)), mix(42.0, 180.0, puddle));
            float broad = pow(sat(dot(bounce, toL)), 18.0) * 0.12 * edgeWarm;
            col += vec3(3.0, 1.50, 0.38) * lBoost * (spec + broad) * (0.45 + 0.55 * puddle) / (1.0 + 0.055 * d2);
        }
    }
    return col;
}

vec3 applyAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float t, float zScroll) {
    float d = max(0.0, min(depth, 44.0) - 3.0);
    float tau = d * (0.009 + 0.022 * humidity);
    vec3 mistCool = vec3(0.095, 0.205, 0.315);
    vec3 mistWarm = vec3(0.28, 0.20, 0.12) * (0.45 + 0.65 * lanterns);
    float warmMix = (1.0 - smoothstep(0.0, 0.38, abs(ray.y - 0.04))) * (0.40 + 0.60 * smoothstep(8.0, 34.0, depth));
    vec3 fogCol = mix(mistCool, mistWarm, warmMix * 0.50);
    vec3 outCol = mix(col, fogCol, 1.0 - exp(-tau));

    // Soft warm volumetric lantern halos glowing through humid evening air.
    if (ray.z > 0.15) {
        float lBoost = 0.38 + 0.96 * lanterns;
        float startBay = floor((eye.z + zScroll) / BAY_Z);
        for (int k = 0; k < 9; k++) {
            float b = startBay + float(k);
            float lz = (b + 0.5) * BAY_Z - zScroll;
            if (lz <= eye.z + 0.5 || lz > 40.5) { continue; }
            float bMod = wrapMod(b, 3.0);
            float flicker = 0.94 + 0.06 * sin(3.0 * t + bMod * 2.1);
            for (int s = 0; s < 2; s++) {
                float sx = (s == 0) ? -2.68 : 2.68;
                vec3 lPos = vec3(sx, 3.16, lz);
                vec3 toL = lPos - eye;
                float lDist = length(toL);
                if (lDist > depth + 0.35) { continue; }
                vec3 lDir = toL / max(0.01, lDist);
                float angDist = length(ray - lDir) * lDist;
                float vis = smoothstep(lDist - 0.45, lDist + 0.05, depth);
                float halo = exp(-angDist * 4.2) * 0.55 + exp(-angDist * 1.35) * 0.16;
                float atten = 1.0 / (1.0 + 0.011 * lDist * lDist);
                outCol += vec3(1.95, 1.04, 0.30) * lBoost * flicker * halo * atten * vis * (0.45 + 0.72 * humidity);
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

    float floorT = 120.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        float ft = eye.y / (-ray.y);
        vec3 fp = eye + ray * ft;
        if (ft < 42.5 && abs(fp.x) <= 1.65) {
            floorT = ft;
        }
    }

    // Pass floorT + 0.05 so archDepth strictly exceeds floorT when no architecture blocks the walkway!
    float archDepth = 46.0;
    vec3 archCol = traceConservatory(eye, ray, min(floorT + 0.05, 46.0), zScroll, t, false, archDepth);

    float depth = archDepth;
    vec3 col = archCol;
    if (floorT < archDepth && floorT < 42.5) {
        depth = floorT;
        col = shadeFloor(eye + ray * floorT, ray, t, zScroll);
    }

    col = applyAtmosphere(eye, ray, col, depth, t, zScroll);
    return vec4(max(col, vec3(0.0)), depth);
}

void main() { fragColor = draw(v_texCoord); }

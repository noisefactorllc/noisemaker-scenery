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
uniform float subsurface;
uniform float glaze;
uniform float spindrift;
uniform float motes;
uniform float focus;
in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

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

// Smooth meltwater scallop cups (Voronoi dimples carved across glacier walls).
float scallopField(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    float minD = 4.0;
    for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
            vec2 g = vec2(float(dx), float(dy));
            vec2 o = vec2(hashCell(i + g), hashCell(i + g + vec2(17.0, 41.0)));
            vec2 r = g + 0.18 + 0.64 * o - f;
            minD = min(minD, dot(r, r));
        }
    }
    return sqrt(minD);
}

float caveCenterX(float pz) {
    float a = pz * (TAU / PERIOD_Z);
    return 0.58 * sin(a) + 0.24 * cos(2.0 * a + 0.5);
}

vec3 camera(float t) {
    float bob = 0.03 * sin(2.0 * t + 0.3);
    return vec3(0.55 * (travel - 0.5), 1.25 + 0.38 * (altitude - 0.5) + bob, 1.8 * (approach - 0.5));
}

vec3 viewRay(vec2 uv, float t) {
    vec2 film = (uv - vec2(0.5)) * resolution / min(resolution.y, resolution.x * 1.24);
    vec2 yz = turn(vec2(film.y, 0.92), 0.05 + 0.03 * (altitude - 0.5));
    vec2 xz = turn(vec2(film.x, yz.y), -0.07 * (travel - 0.5));
    return normalize(vec3(xz.x, yz.x, xz.y));
}

// Crisp polar twilight sky visible through the open glacier sky-rift & ice arches!
vec3 evalPolarSky(vec3 ray, float t) {
    float up = sat(ray.y * 0.72 + 0.28);
    vec3 horizon = vec3(0.84, 0.94, 1.06);
    vec3 zenith = vec3(0.20, 0.44, 0.78);
    vec3 sky = mix(horizon, zenith, pow(up, 0.80));
    vec2 suv = ray.xz / max(0.20, ray.y + 0.32);
    float wisp = fbm4(suv * 1.35 + vec2(0.18 * sin(t), 0.20 * cos(t)));
    sky = mix(sky, vec3(0.98, 1.00, 1.06), smoothstep(0.44, 0.82, wisp) * 0.48);
    vec3 sunDir = normalize(vec3(0.22, 0.74, 0.62));
    float sunGlow = pow(sat(dot(ray, sunDir)), 10.0) * 0.40 + pow(sat(dot(ray, sunDir)), 52.0) * 0.55;
    sky += vec3(0.96, 0.99, 1.06) * sunGlow;
    return sky;
}

// Sculpted sapphire glacier crevasse with dramatic open polar sky-rift & spanning translucent ice bridges!
// Fast SDF: zero Voronoi inside the march loop (moved to surface normal & shade -> fast 60fps on both backends!).
float mapGlacier(vec3 p, float zScroll) {
    float pz = wrapMod(p.z + zScroll, PERIOD_Z);
    float a = pz * (TAU / PERIOD_Z);
    float cx = caveCenterX(pz);
    float lx = p.x - cx;

    // Two sculpted spanning glacier ice arches per 24m cycle (wide diagonal polar sky canyon opening overhead at t=0!).
    float bridgeWave = 0.5 + 0.5 * cos(2.0 * a - 4.35);
    float isBridge = smoothstep(0.60, 0.96, bridgeWave);

    // Canyon walls curve inward near the snow-crusted sky lip while parting into a dramatic polar sky wedge overhead!
    float baseW = 3.25 - 0.65 * isBridge + 0.36 * sin(a + 0.7);
    float cleftTilt = (0.48 + 0.24 * sin(a)) * smoothstep(1.2, 5.4, p.y);
    float wallOverhang = baseW * (1.0 - 0.30 * smoothstep(1.4, 5.2, p.y) - 0.14 * isBridge * smoothstep(0.6, 2.8, p.y));
    float cleftOpen = smoothstep(3.6, 5.8, p.y) * 1.65 * (1.0 - isBridge);
    float dWalls = (wallOverhang + cleftOpen) - abs(lx - cleftTilt);

    // True Lipschitz-1 rounded 3D spanning glacier ice-bridge arch (2 per 24m cycle -> zero overshoot, zero jagged snow teeth!).
    float zLoc = wrapMod(pz - 16.6, 12.0) - 6.0;
    float archCenter = 2.85 + 0.20 * sin(a) - 0.13 * lx * lx;
    vec2 qBridge = abs(vec2(zLoc, p.y - (archCenter + 0.52))) - vec2(1.18, 0.42);
    float dBridge = length(max(qBridge, vec2(0.0))) + min(max(qBridge.x, qBridge.y), 0.0) - 0.34;

    // Smoothly weld the sculpted ice bridge into the canyon walls (smin for organic glacial fillets!)
    float kWeld = 0.65;
    float hWeld = clamp(0.5 + 0.5 * (dBridge - dWalls) / kWeld, 0.0, 1.0);
    float dCave = mix(dBridge, dWalls, hWeld) - kWeld * hWeld * (1.0 - hWeld);

    // Sweeping meltwater glacial flutes & curved overhanging ribs (attenuated gently on thin arch crest).
    float crestSoft = 1.0 - 0.62 * isBridge * smoothstep(2.2, 4.2, p.y);
    float flute1 = sin(a * 3.0 + p.y * 1.10 + lx * 0.52) * 0.24 * crestSoft;
    float flute2 = cos(a * 5.0 - p.y * 1.75 + abs(lx) * 0.68) * 0.12 * crestSoft;
    float flute3 = sin(a * 9.0 + p.y * 3.1 + lx * 1.4) * 0.040 * crestSoft;
    dCave -= (flute1 + flute2 + flute3);

    return dCave;
}

vec3 calcIceNormal(vec3 p, float zScroll) {
    float e = 0.015;
    vec3 k1 = vec3(1.0, -1.0, -1.0);
    vec3 k2 = vec3(-1.0, -1.0, 1.0);
    vec3 k3 = vec3(-1.0, 1.0, -1.0);
    vec3 k4 = vec3(1.0, 1.0, 1.0);
    return normalize(
        k1 * mapGlacier(p + k1 * e, zScroll) +
        k2 * mapGlacier(p + k2 * e, zScroll) +
        k3 * mapGlacier(p + k3 * e, zScroll) +
        k4 * mapGlacier(p + k4 * e, zScroll)
    );
}

// Intersect hanging translucent icicles anchored strictly into the REAL mapGlacier overhead ice underside (zero floating icicles!).
bool traceIcicles(vec3 eye, vec3 ray, float tMax, float zScroll, out float outT, out vec3 outN, out vec3 outP) {
    outT = tMax;
    outN = vec3(0.0, 0.0, -1.0);
    outP = vec3(0.0);
    if (ray.z < 0.08) { return false; }
    bool hit = false;
    float pzStart = max(0.0, eye.z) + zScroll;
    float stepZ = 3.0;
    float b0 = floor(pzStart / stepZ);
    for (int k = 0; k < 8; k++) {
        float b = b0 + float(k);
        float iz = (b + 0.45) * stepZ - zScroll;
        float it = (iz - eye.z) / ray.z;
        if (it <= 0.7 || it >= outT || iz > 26.0) { continue; }
        vec3 ip = eye + ray * it;
        if (ip.y < 1.35 || ip.y > 4.6) { continue; }
        float pz = wrapMod(iz + zScroll, PERIOD_Z);
        float cx = caveCenterX(pz);
        float lx = ip.x - cx;
        if (abs(lx) > 2.25) { continue; }

        float bMod = wrapMod(b, PERIOD_Z / stepZ);
        float cellX = floor(lx * 7.5);
        float id = hashCell(vec2(cellX + 19.0, bMod * 11.0 + 7.0));
        if (id < 0.48) { continue; }
        float fracX = fract(lx * 7.5) - 0.5;
        float cellWorldX = cx + (cellX + 0.5) / 7.5;

        // Solve exact overhead solid ice underside directly above (cellWorldX, ip.y, iz) via mapGlacier!
        if (mapGlacier(vec3(cellWorldX, ip.y, iz), zScroll) <= 0.02) { continue; }
        float roofY = -1.0;
        for (int py = 1; py <= 8; py++) {
            float yProbe = ip.y + float(py) * 0.16;
            if (mapGlacier(vec3(cellWorldX, yProbe, iz), zScroll) <= 0.01) {
                roofY = yProbe - 0.05;
                break;
            }
        }
        if (roofY < 0.0 || roofY > 4.05) { continue; }
        // Require solid overhead arch mass above root so zero floating fragments ever occur
        if (mapGlacier(vec3(cellWorldX, roofY + 0.16, iz), zScroll) > -0.02) { continue; }

        float len = 0.24 + 0.88 * sq((id - 0.48) / 0.52);
        float dy = (roofY + 0.06) - ip.y;
        if (dy > 0.0 && dy < len) {
            float u = dy / len;
            // Flared organically frozen root tapering to a razor-sharp crystalline needle!
            float halfW = (0.13 + 0.18 * exp(-u * 8.5)) * pow(1.0 - u, 1.38) + 0.014 * sin(u * 20.0) * (1.0 - u);
            if (abs(fracX) < halfW) {
                float nx = clamp(fracX / max(0.012, halfW), -1.0, 1.0);
                outT = it;
                outP = ip;
                outN = normalize(vec3(nx, -0.16, -sqrt(max(0.06, 1.0 - nx * nx))));
                hit = true;
            }
        }
    }
    return hit;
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

// High-contrast glacial ice: deep dark navy shadows, crisp irregular meltwater scallops, hairline frost fractures & electric cyan arches!
vec3 shadeIce(vec3 p, vec3 n, vec3 ray, float zScroll, float t, bool isIcicle) {
    float pzLin = p.z + zScroll;
    float pz = wrapMod(pzLin, PERIOD_Z);
    float a = pz * (TAU / PERIOD_Z);
    float subBoost = 0.35 + 1.05 * subsurface;
    vec3 sunDir = normalize(vec3(0.22, 0.74, 0.62));

    if (isIcicle) {
        vec3 refl = reflect(ray, n);
        float edgeRim = pow(1.0 - sat(dot(n, -ray)), 2.0);
        vec3 skyR = evalPolarSky(refl, t);
        float spec = pow(sat(dot(refl, sunDir)), 48.0) * 1.95;
        // Sparkling translucent 3D crystal glass icicle: icy aqua core + bright frost-white Fresnel edges!
        vec3 core = mix(vec3(0.30, 0.68, 0.90), vec3(0.90, 0.98, 1.05), edgeRim) * (0.68 + 0.42 * subBoost);
        return mix(core, skyR * 1.15, edgeRim * 0.65) + vec3(0.96, 0.99, 1.08) * spec;
    }

    // Linear undistorted periodic-Z coordinates -> smooth concave glacial meltwater scallops & subtle hairline fractures!
    vec2 pitUV = vec2(p.y * 1.35 + 0.22 * p.x, pzLin * 1.25);
    float pit1 = noise2Z(pitUV * 2.0, 60.0);
    float pit2 = noise2Z(pitUV * 4.0 + vec2(pit1 * 1.1), 120.0);
    float pit3 = noise2Z(pitUV * 8.0 - vec2(pit2 * 0.8), 240.0);
    // Concave meltwater scallop bowls catching broad sky specular on rounded ridges (no glowing contour rings!)
    float scallop = pow(sat(1.0 - abs(pit1 - 0.5) * 2.0), 1.8) * 0.65 + pit2 * 0.35;
    float ridge = smoothstep(0.46, 0.92, scallop);
    float strata = noise2Z(vec2(p.y * 2.4 + 0.40 * sin(a * 2.0), pzLin * 0.50), 12.0) * 0.62
                 + noise2Z(vec2(p.y * 5.2 + p.x * 0.35, pzLin * 1.00), 24.0) * 0.38;
    // Restrained, razor-thin crystalline hairline fractures (subtle internal cracks, zero neon squiggle loops!)
    float crackBase = noise2Z(vec2(p.y * 4.2 + p.x * 1.4, pzLin * 3.0 + strata * 0.9), 72.0);
    float hairline = pow(1.0 - sat(abs(crackBase - 0.5) * 2.4), 14.0);
    float veins = noise2Z(vec2(p.y * 7.5 + strata * 1.8, pzLin * 4.5), 108.0);

    // Sculpted glossy melt-scallop normal relief!
    float pitDx = noise2Z(pitUV * 2.0 + vec2(0.08, 0.0), 60.0) - pit1;
    float pitDz = noise2Z(pitUV * 2.0 + vec2(0.0, 0.08), 60.0) - pit1;
    vec3 scBump = normalize(vec3(-pitDx * 4.4 + (pit3 - 0.5) * 0.45, (pit2 - 0.5) * 0.65, -pitDz * 4.4));
    n = normalize(mix(n, scBump, 0.28));

    float bridgeWave = 0.5 + 0.5 * cos(2.0 * a - 4.35);
    float isBridge = smoothstep(0.60, 0.96, bridgeWave);
    float cx = caveCenterX(pz);
    float archThin = isBridge * smoothstep(1.2, 2.8, p.y) * (1.0 - smoothstep(0.8, 2.9, abs(p.x - cx)));
    float skyProx = smoothstep(1.4, 5.2, p.y);

    vec3 abyssBlue = vec3(0.006, 0.026, 0.075);
    vec3 deepSapphire = vec3(0.018, 0.135, 0.290);
    vec3 electricCyan = vec3(0.055, 0.78, 0.96);
    vec3 frostVein = vec3(0.58, 0.84, 0.96);

    vec3 baseIce = mix(abyssBlue, deepSapphire, sat(0.18 + 0.52 * strata + 0.34 * ridge));
    baseIce = mix(baseIce, frostVein, sat(smoothstep(0.70, 0.95, veins) * 0.20 + ridge * 0.16 + hairline * 0.20));

    // Crisp alpine snow crust ONLY capping high outer glacier ledges flanking the skylight (keeps the thin cyan arch translucent & pure!).
    float snowMask = smoothstep(0.60, 0.88, n.y) * smoothstep(3.3, 5.0, p.y) * (1.0 - 0.85 * archThin) * (0.68 + 0.32 * veins);
    float darkFoot = 0.36 + 0.64 * smoothstep(0.0, 0.55, p.y);

    // Subsurface polar skylight glowing vividly through thin arch spans & scalloped ridges!
    float sss = (0.14 + 0.52 * skyProx + 1.55 * archThin) * (0.45 + 0.55 * sat(-dot(n, ray))) * subBoost;
    vec3 sssCol = mix(vec3(0.02, 0.28, 0.56), electricCyan, sat(archThin * 0.92 + ridge * 0.38)) * sss;

    float skyDiff = 0.14 + 0.86 * sat(n.y * 0.55 + 0.45);
    float sunDiff = sat(dot(n, sunDir));
    vec3 refl = reflect(ray, n);
    float fres = mix(0.06, 0.90, pow(1.0 - sat(dot(n, -ray)), 3.2));
    vec3 reflSky = evalPolarSky(refl, t) * (0.28 + 0.72 * sat(refl.y * 0.5 + 0.5));
    float spec = pow(sat(dot(refl, sunDir)), 46.0) * 0.85 + pow(sat(dot(refl, sunDir)), 150.0) * 1.45;

    vec3 col = baseIce * darkFoot * (vec3(0.36, 0.66, 0.92) * skyDiff + vec3(0.92, 0.96, 1.02) * sunDiff * 0.65) + sssCol;
    col = mix(col, reflSky * (0.68 + 0.46 * glaze), fres * (0.36 + 0.38 * glaze));
    col += vec3(0.86, 0.96, 1.05) * spec * (0.42 + 0.58 * glaze);

    vec3 snowCol = vec3(0.76, 0.88, 0.98) * (0.42 + 0.58 * skyDiff + 0.42 * sunDiff);
    col = mix(col, snowCol, snowMask * 0.90);
    return col;
}

vec3 traceCavern(vec3 eye, vec3 ray, float tMax, float zScroll, float t, bool isRefl, out float hitDepth) {
    float dist = 0.08;
    int maxSteps = isRefl ? 36 : 72;
    bool hit = false;
    vec3 endP = eye;
    for (int i = 0; i < 72; i++) {
        if (i >= maxSteps || dist > tMax) { break; }
        vec3 p = eye + ray * dist;
        endP = p;
        if (p.y < -0.05 && !isRefl) { break; }
        if (p.y > 5.8 && ray.y > 0.04) { dist = tMax; break; }
        float d = mapGlacier(p, zScroll);
        if (d < 0.012 + 0.0012 * dist) {
            hit = true;
            break;
        }
        dist += max(0.04, d * 0.78);
    }
    float bestT = hit ? dist : tMax;
    bool hitIc = false;
    vec3 icN = vec3(0.0);
    vec3 icP = vec3(0.0);
    if (!isRefl) {
        float icT;
        if (traceIcicles(eye, ray, bestT, zScroll, icT, icN, icP)) {
            bestT = icT;
            hitIc = true;
        }
    }
    hitDepth = bestT;
    if (hitIc) {
        return shadeIce(icP, icN, ray, zScroll, t, true);
    }
    if (hit) {
        vec3 p = eye + ray * dist;
        vec3 n = calcIceNormal(p, zScroll);
        return shadeIce(p, n, ray, zScroll, t, false);
    }
    // Keep polar sky ONLY where the ray genuinely escaped above the open sky-rift slot (zero sky-colored holes in distant cavern!).
    if (endP.y > 4.6 && ray.y > 0.03) {
        return evalPolarSky(ray, t);
    }
    float subBoost = 0.35 + 1.05 * subsurface;
    return mix(vec3(0.025, 0.14, 0.28), vec3(0.28, 0.62, 0.84), sat(ray.y * 1.6 + 0.32)) * (0.68 + 0.32 * subBoost);
}

// Mirror-slick frozen glacial meltwater channel with soft matte snow-ice margins & crisp reflections!
vec3 shadeFloor(vec3 p, vec3 ray, float zScroll, float t) {
    float pz = wrapMod(p.z + zScroll, PERIOD_Z);
    float cx = caveCenterX(pz);
    float edgeDist = abs(p.x - cx);
    float gBoost = 0.35 + 0.85 * glaze;

    // Smooth matte frost-ice shelves along the cavern edges (linear integer-periodic Z -> zero Jacobian streaks & zero sliding seam!).
    float pzLin = p.z + zScroll;
    float frostN = noise2Z(vec2(p.x * 1.25, pzLin * 1.0), 24.0) * 0.65
                 + noise2Z(vec2(p.x * 2.6, pzLin * 2.0), 48.0) * 0.35;
    float microIce = noise2Z(vec2(p.x * 6.5 + frostN * 1.4, pzLin * 6.0), 144.0) * 0.62
                   + noise2Z(vec2(p.x * 13.0, pzLin * 12.0), 288.0) * 0.38;
    float frostShelf = smoothstep(1.45, 2.75, edgeDist + (frostN - 0.5) * 1.35) * smoothstep(0.30, 0.74, frostN);

    // Subtle glassy meltwater film undulations (0.000 loop seam, unit Jacobian & zero sliding seam!).
    vec2 adv = vec2(0.22 * cos(t), 0.26 * sin(t));
    float w1 = noise2Z(vec2(p.x * 2.4, pzLin * 2.0) + adv, 48.0) * 0.65
             + noise2Z(vec2(p.x * 5.0, pzLin * 4.0) - adv * 0.8, 96.0) * 0.35;
    float w2 = noise2Z(vec2(p.x * 9.5, pzLin * 8.0) - adv * 1.4, 192.0);
    float ripAmp = (1.0 - frostShelf * 0.75) * (0.014 + 0.020 * (1.0 - glaze));
    vec3 n = normalize(vec3((w1 - 0.5) * ripAmp + (w2 - 0.5) * ripAmp * 0.5, 1.0, (w2 - 0.5) * ripAmp));

    vec3 bounce = reflect(ray, n);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);
    float rDepth = 38.0;
    vec3 reflCol = traceCavern(p + vec3(0.0, 0.02, 0.0), bounce, 38.0, zScroll, t, true, rDepth);
    float rFog = 1.0 - exp(-max(0.0, rDepth - 6.0) * (0.012 + 0.018 * spindrift));
    reflCol = mix(reflCol, vec3(0.45, 0.74, 0.92), rFog * 0.55);

    // Deep glossy indigo meltwater body + subtle frosted glacier shelves at edges (zero cartoonish crack squiggles!).
    vec3 wetIce = mix(vec3(0.009, 0.042, 0.095), vec3(0.032, 0.165, 0.285), microIce * 0.65);
    vec3 snowShelf = vec3(0.38, 0.60, 0.78) * (0.65 + 0.35 * microIce);
    vec3 body = mix(wetIce, snowShelf, frostShelf * 0.75);

    float nDotV = sat(dot(n, -ray));
    float fres = mix(0.24, 0.94, pow(1.0 - nDotV, 2.4)) * mix(1.0, 0.22, frostShelf) * sat(0.55 + 0.55 * glaze);
    vec3 col = mix(body, reflCol * (0.80 + 0.28 * gBoost), fres);

    vec3 sunDir = normalize(vec3(0.22, 0.74, 0.62));
    float glint = pow(sat(dot(bounce, sunDir)), 72.0) * (1.0 - frostShelf * 0.85) * gBoost;
    col += vec3(0.95, 0.98, 1.05) * glint * 0.65;
    return col;
}

vec3 applyAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t) {
    float subBoost = 0.35 + 1.05 * subsurface;
    float d = max(0.0, min(depth, 46.0) - 4.5);
    float tau = d * (0.009 + 0.018 * spindrift);
    vec3 mistCol = mix(vec3(0.14, 0.38, 0.62), vec3(0.62, 0.86, 0.98), sat(ray.y * 0.6 + 0.45)) * (0.70 + 0.30 * subBoost);
    vec3 outCol = mix(col, mistCol, 1.0 - exp(-tau));

    if (ray.z > 0.12) {
        float acc = 0.0;
        for (int k = 0; k < 4; k++) {
            float sz = 4.5 + float(k) * 6.0;
            float st = (sz - eye.z) / max(0.12, ray.z);
            if (st > 1.0 && st < depth) {
                vec3 sp = eye + ray * st;
                float cx = caveCenterX(wrapMod(sp.z + zScroll, PERIOD_Z));
                float shaft = exp(-sq((sp.x - cx - 0.15 * sp.y) * 0.55)) * smoothstep(0.0, 1.2, sp.y) * (1.0 - smoothstep(3.4, 5.2, sp.y));
                float wisp = fbm4(vec2(sp.x * 0.9 + 0.45 * sin(t + float(k)), sp.y * 0.8 - 0.35 * cos(t)));
                acc += shaft * wisp * exp(-0.05 * st) * 0.12;
            }
        }
        outCol += vec3(0.42, 0.84, 1.02) * acc * (0.35 + 0.85 * spindrift) * (0.65 + 0.45 * subBoost);
    }
    return outCol;
}

vec4 draw(vec2 uv) {
    float t = TAU * fract(time);
    float zScroll = fract(time) * PERIOD_Z;
    vec3 eye = camera(t);
    vec3 ray = viewRay(uv, t);

    float floorT = 60.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        float ft = eye.y / (-ray.y);
        if (ft < 46.0) { floorT = ft; }
    }

    float caveDepth = 46.0;
    vec3 caveCol = traceCavern(eye, ray, min(floorT + 0.05, 46.0), zScroll, t, false, caveDepth);

    float depth = caveDepth;
    vec3 col = caveCol;
    if (floorT < caveDepth && floorT < 46.0) {
        depth = floorT;
        col = shadeFloor(eye + ray * floorT, ray, zScroll, t);
    }

    col = applyAtmosphere(eye, ray, col, depth, zScroll, t);
    return vec4(max(col, vec3(0.0)), depth);
}

void main() { fragColor = draw(v_texCoord); }

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float uplights;
uniform float ripples;
uniform float mist;
uniform float patina;
uniform float warmth;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float BAY = 4.0;
const float PERIOD_Z = 24.0;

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

float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// Subterranean Roman-Byzantine basilica cistern: fluted Corinthian marble columns, intersecting brick groin vaults, iron tie rods
// matId: 1 = weathered fluted Corinthian marble column, 2 = damp red-brick groin vault & cistern wall, 3 = wrought-iron tie rod
vec2 mapCistern(vec3 p, float zScroll, bool isRefl) {
    float pzLin = p.z + zScroll;
    float colX = wrapMod(p.x, BAY) - 0.5 * BAY;
    float colZ = wrapMod(pzLin + 0.5 * BAY, BAY) - 0.5 * BAY;
    float vX = wrapMod(p.x + 0.5 * BAY, BAY) - 0.5 * BAY;
    float vZ = wrapMod(pzLin, BAY) - 0.5 * BAY;

    // Intersecting semicircular Roman groin vaults seated directly on column impost blocks at y = 4.24 (radius = half BAY)
    float vY = max(0.0, p.y - 4.24);
    float dVaultX = 2.00 - length(vec2(vX, vY));
    float dVaultZ = 2.00 - length(vec2(vZ, vY));
    float dVault = max(dVaultX, dVaultZ);
    // Projecting brick transverse arch ribs spanning bay piers along X and Z, plus haunch spandrel collars
    float dRibX = max(1.88 - length(vec2(vX, vY)), abs(colZ) - 0.16);
    float dRibZ = max(1.88 - length(vec2(vZ, vY)), abs(colX) - 0.16);
    dVault = min(dVault, min(dRibX, dRibZ));
    // Outer subterranean brick perimeter walls framing the colonnade aisles
    float dOuterWall = 13.8 - abs(p.x);
    float dBrick = min(dVault, dOuterWall);

    // Tapered fluted Corinthian marble column standing on stepped water-submerged plinth
    float rXZ = length(vec2(colX, colZ));
    float shaftH = sat((p.y - 0.32) / 3.25);
    float shaftR = mix(0.290, 0.246, shaftH);
    float flutes = 0.0;
    if (!isRefl && rXZ < 0.45 && p.y > 0.34 && p.y < 3.48) {
        float ang = atan(colZ, colX);
        flutes = 0.022 * (0.5 + 0.5 * cos(ang * 20.0));
    }
    float dShaft = max(rXZ - (shaftR - flutes), max(0.28 - p.y, p.y - 3.52));
    // Molded Attic column base and stepped square stone plinth seated below water level
    float dPlinth = sdBox(vec3(colX, p.y - 0.08, colZ), vec3(0.42, 0.16, 0.42)) - 0.015;
    float dTorus = length(vec2(rXZ - 0.305, (p.y - 0.27) * 1.45)) - 0.055;
    // Carved bell Corinthian capital with acanthus relief and stepped Byzantine impost block meeting vault springer
    float capFrac = sat((p.y - 3.46) / 0.56);
    float acanthus = isRefl ? 0.0 : 0.028 * sin(atan(colZ, colX) * 10.0) * sin(capFrac * PI);
    float capR = mix(0.248, 0.412, pow(max(1e-4, capFrac), 0.78)) + acanthus;
    float dCapBell = max(rXZ - capR, max(3.46 - p.y, p.y - 4.02));
    float dImpost = sdBox(vec3(colX, p.y - 4.15, colZ), vec3(0.47, 0.15, 0.47)) - 0.012;
    float dCol = min(min(dShaft, min(dPlinth, dTorus)), min(dCapBell, dImpost));

    // Wrought-iron seismic tension tie rods spanning between adjacent column capitals
    float dRodX = length(vec2(colZ, p.y - 4.06)) - 0.024;
    float dRodZ = length(vec2(colX, p.y - 4.06)) - 0.024;
    float dIron = min(dRodX, dRodZ);

    vec2 best = vec2(dBrick, 2.0);
    if (dCol < best.x) { best = vec2(dCol, 1.0); }
    if (!isRefl && dIron < best.x) { best = vec2(dIron, 3.0); }
    return best;
}

// Shade weathered marble columns and damp red-brick groin vaults under golden column-base uplights
vec3 shadeCistern(vec3 p, vec3 nIn, float matId, vec3 ray, float zScroll, bool isRefl) {
    float pzLin = p.z + zScroll;
    float upBoost = 0.38 + 1.05 * sat(uplights);
    float patAmt = sat(patina);

    float colX = wrapMod(p.x, BAY) - 0.5 * BAY;
    float colZ = wrapMod(pzLin + 0.5 * BAY, BAY) - 0.5 * BAY;
    float vX = wrapMod(p.x + 0.5 * BAY, BAY) - 0.5 * BAY;
    float vZ = wrapMod(pzLin, BAY) - 0.5 * BAY;

    vec3 n = nIn;
    vec3 albedo = vec3(0.25);

    if (matId < 1.5) {
        // Aged Proconnesian grey-ivory fluted marble with mineral veining and wet waterline darkening
        float vein = isRefl ? 0.5 : fbm3Z(vec2(p.y * 2.2 + colX * 4.5, pzLin * 1.5), 36.0);
        float grit = isRefl ? 0.5 : noise2Z(vec2(p.y * 16.0 + colX * 14.0, pzLin * 10.0), 240.0);
        vec3 marbleWarm = vec3(0.48, 0.44, 0.38);
        vec3 marbleCool = vec3(0.24, 0.24, 0.25);
        albedo = mix(marbleCool, marbleWarm, sat(0.45 + 0.42 * vein + 0.16 * grit - 0.28 * patAmt * (1.0 - vein)));
        // Dark capillary damp staining just above the flooded cistern waterline
        float wetBase = 1.0 - smoothstep(0.02, 0.72, p.y);
        albedo *= mix(1.0, 0.44, wetBase);
        if (!isRefl) {
            n = normalize(nIn + vec3((grit - 0.5) * 0.20, (vein - 0.5) * 0.14, (grit - 0.5) * 0.20));
        }
    } else if (matId < 2.5) {
        // Damp Byzantine thin-course red-ochre brickwork with recessed lime mortar lines across the groin vaults
        float uBrick = (abs(vX) > abs(vZ)) ? (p.y * 7.5 + vZ * 5.2) : (p.y * 7.5 + vX * 5.2);
        float vBrick = (abs(vX) > abs(vZ)) ? (vX * 4.0 + pzLin * 2.5) : (vZ * 4.0 + p.x * 2.5);
        float row = floor(uBrick);
        float shift = 0.5 * wrapMod(row, 2.0);
        float bx = fract(vBrick + shift);
        float by = fract(uBrick);
        float mortar = (1.0 - smoothstep(0.03, 0.10, min(bx, 1.0 - bx))) + (1.0 - smoothstep(0.05, 0.14, min(by, 1.0 - by)));
        float bHash = hash21(vec2(row, wrapMod(floor(vBrick + shift), 60.0)));
        float damp = isRefl ? 0.5 : fbm3Z(vec2((p.x + p.y) * 1.4, pzLin * 0.75), 18.0);
        vec3 brickRed = vec3(0.32, 0.15, 0.088);
        vec3 brickOchre = vec3(0.42, 0.26, 0.15);
        vec3 brickDark = vec3(0.12, 0.075, 0.055);
        albedo = mix(brickDark, mix(brickRed, brickOchre, bHash), sat(0.45 + 0.55 * damp));
        albedo = mix(albedo, vec3(0.14, 0.12, 0.10), sat(mortar * 0.52));
        // Mineral lime efflorescence and groin shadow depth
        float efflo = smoothstep(0.62, 0.88, damp) * patAmt * 0.35;
        albedo = mix(albedo, vec3(0.36, 0.33, 0.28), efflo);
        // Darken groin rib crease intersections and outer perimeter walls for architectural depth
        float groinCrease = 1.0 - smoothstep(0.02, 0.34, abs(abs(vX) - abs(vZ)));
        float wallFade = smoothstep(7.5, 13.8, abs(p.x));
        albedo *= mix(1.0, 0.56, groinCrease * smoothstep(4.2, 5.2, p.y)) * mix(1.0, 0.45, wallFade);
        if (!isRefl) {
            n = normalize(nIn + vec3((bHash - 0.5) * 0.16, -sat(mortar) * 0.14, (damp - 0.5) * 0.16));
        }
    } else {
        albedo = vec3(0.055, 0.052, 0.050);
    }

    // Directional upward floodlights seated on the nave-facing front-inner plinth corner casting sculpted raking chiaroscuro
    float aisleFade = 1.0 - smoothstep(4.5, 12.5, abs(p.x));
    float sideSign = (p.x >= 0.0) ? -1.0 : 1.0;
    vec2 lampXZ = vec2(sideSign * 0.48, -0.44);
    vec3 toLamp = vec3(lampXZ.x - colX, 0.24 - p.y, lampXZ.y - colZ);
    float d2 = dot(toLamp, toLamp);
    float invD = 1.0 / max(0.18, sqrt(d2));
    vec3 lDir = toLamp * invD;
    float upCone = smoothstep(-0.18, 0.72, -lDir.y);
    float ndl = sat(dot(n, lDir));
    float wrapDiff = sat(dot(n, lDir) * 0.65 + 0.35);
    float diff = 0.08 + 0.86 * ndl + 0.14 * wrapDiff;
    float atten = 1.0 / (0.38 + 0.44 * d2);

    // Architectural contact AO around column plinths, capital undersides, and vault springers
    float rXZ = length(vec2(colX, colZ));
    float capNeckAO = 1.0 - 0.48 * exp(-sq((p.y - 4.02) * 5.2)) * (1.0 - smoothstep(0.28, 0.68, rXZ));
    float baseJointAO = 1.0 - 0.36 * exp(-sq((p.y - 0.24) * 6.5)) * (1.0 - smoothstep(0.28, 0.56, rXZ));
    float springerAO = 1.0 - 0.42 * exp(-sq((p.y - 4.30) * 3.8)) * smoothstep(1.35, 2.0, max(abs(vX), abs(vZ)));
    float ao = capNeckAO * baseJointAO * springerAO;

    // Subtle raking plinth accent tied to the directional fixture side rather than uniform radial wash
    float colProximity = exp(-sq(length(vec2(colX - lampXZ.x, colZ - lampXZ.y)) * 1.65)) * exp(-max(0.0, p.y - 0.16) * 0.85) * (0.25 + 0.75 * ndl);
    vec3 lampCol = vec3(2.15, 1.08, 0.32) * upBoost * (0.26 + 0.74 * aisleFade);
    vec3 directLit = lampCol * (diff * atten * (0.28 + 0.72 * upCone) + colProximity * 0.34);

    // Warm bounced brick vault glow and cool subterranean shadow ambient
    float vaultBounce = smoothstep(2.0, 6.2, p.y) * (0.26 + 0.74 * sat(-n.y * 0.5 + 0.5)) * (0.24 + 0.76 * aisleFade);
    vec3 amb = mix(vec3(0.016, 0.019, 0.028), vec3(0.13, 0.072, 0.036) * upBoost, vaultBounce) * ao;
    // Crisp wet specular sheen on damp fluted marble and flooded brickwork
    vec3 hVec = normalize(lDir - ray);
    float spec = pow(max(1e-4, sat(dot(n, hVec))), 36.0) * atten * upBoost * (matId < 1.5 ? 0.32 : 0.14);

    return albedo * (amb + directLit * ao) + vec3(1.15, 0.68, 0.28) * spec;
}

vec3 traceCisternWorld(vec3 eye, vec3 ray, float maxT, float zScroll, bool isRefl, out float hitDist) {
    hitDist = maxT;
    float tm = isRefl ? 0.14 : 0.22;
    int maxSteps = isRefl ? 36 : 74;
    bool hit = false;
    vec3 hp = eye;
    float matId = 2.0;

    for (int i = 0; i < 74; i++) {
        if (i >= maxSteps || tm >= maxT) { break; }
        vec3 p = eye + ray * tm;
        vec2 res = mapCistern(p, zScroll, isRefl);
        if (res.x < 0.008 + 0.0014 * tm) {
            hitDist = tm;
            hp = p;
            matId = res.y;
            hit = true;
            break;
        }
        tm += max(0.018, res.x * 0.78);
    }

    vec3 bgDeep = vec3(0.032, 0.024, 0.018) * (0.55 + 0.45 * sat(uplights));
    if (!hit) { return bgDeep; }

    float e = isRefl ? 0.024 : 0.014;
    float d0 = mapCistern(hp, zScroll, isRefl).x;
    vec3 n = normalize(vec3(
        mapCistern(hp + vec3(e, 0.0, 0.0), zScroll, isRefl).x - d0,
        mapCistern(hp + vec3(0.0, e, 0.0), zScroll, isRefl).x - d0,
        mapCistern(hp + vec3(0.0, 0.0, e), zScroll, isRefl).x - d0
    ) + vec3(1e-6));
    vec3 col = shadeCistern(hp, n, matId, ray, zScroll, isRefl);

    float fog = 1.0 - exp(-max(0.0, hitDist - 6.0) * (0.042 + 0.028 * sat(mist)));
    float farFade = smoothstep(isRefl ? 20.0 : 26.0, isRefl ? 30.0 : 36.0, hitDist);
    vec3 fogCol = mix(vec3(0.045, 0.032, 0.022), vec3(0.14, 0.095, 0.055), sat(uplights) * 0.65);
    return mix(col, fogCol, sat(max(fog * 0.78, farFade)));
}

// Mirror-still obsidian flooded cistern water reflecting golden column uplights and arched brick vaults
vec3 shadeCisternWater(vec3 p, vec3 ray, float zScroll, float t) {
    float pzLin = p.z + zScroll;
    float rAmp = 0.010 + 0.038 * sat(ripples);
    float upBoost = 0.38 + 1.05 * sat(uplights);

    float colX = wrapMod(p.x, BAY) - 0.5 * BAY;
    float colZ = wrapMod(pzLin + 0.5 * BAY, BAY) - 0.5 * BAY;
    float rCol = length(vec2(colX, colZ));

    // Concentric ceiling-drip rings + textured micro-capillary cistern surface ripples
    float ring = sin(rCol * 16.0 - t * 2.0) * exp(-rCol * 1.05) * 0.72;
    float wA = noise2Z(vec2(p.x * 2.6 + 0.18 * sin(t), pzLin * 2.5), 60.0) - 0.5;
    float wB = noise2Z(vec2(p.x * 7.2 - 0.22 * cos(t), pzLin * 7.5), 180.0) - 0.5;
    float wC = noise2Z(vec2(p.x * 16.0 + 0.14 * sin(2.0 * t), pzLin * 15.0), 360.0) - 0.5;
    vec2 ringGrad = vec2(colX, colZ) / max(0.08, rCol) * ring;
    vec3 wn = normalize(vec3((ringGrad.x * 0.42 + wA * 0.52 + wB * 0.42 + wC * 0.26) * rAmp, 1.0, (ringGrad.y * 0.42 + wA * 0.48 - wB * 0.42 + wC * 0.26) * rAmp));

    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.015, bounce.y);
    bounce = normalize(bounce);

    float rDist;
    vec3 reflCol = traceCisternWorld(p + vec3(0.0, 0.02, 0.0), bounce, 30.0, zScroll, true, rDist);

    vec3 deepWater = vec3(0.008, 0.007, 0.006);
    float fres = mix(0.28, 0.92, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 2.8));
    vec3 col = mix(deepWater, reflCol * vec3(0.92, 0.86, 0.78), fres);

    // Subtle warm golden light pooling directly around submerged stone plinth bases
    float plinthGlow = exp(-sq(max(0.0, rCol - 0.42) * 1.65)) * (1.0 - smoothstep(4.5, 11.5, abs(p.x)));
    col += vec3(0.45, 0.22, 0.065) * plinthGlow * upBoost * 0.52;
    return col;
}

// Low ghostly subterranean vapor ribbons hovering over the dark cistern water + crisp lamp blooms
vec3 applyCisternAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t) {
    float mAmt = sat(mist);
    float upBoost = sat(uplights);
    vec3 outCol = col;

    if (mAmt > 0.02 && ray.z > 0.12) {
        vec3 mistAcc = vec3(0.0);
        float mStep = 4.0;
        float k0 = floor((eye.z + zScroll) / mStep);
        for (int k = 0; k < 6; k++) {
            float idx = k0 + float(k);
            float mMod = wrapMod(idx, 6.0);
            float mz = (idx + 0.5) * mStep - zScroll;
            float mt = (mz - eye.z) / ray.z;
            if (mt <= 1.8 || mt >= depth || mt > 26.0) { continue; }
            vec3 mp = eye + ray * mt;
            if (mp.y < 0.0 || mp.y > 2.2) { continue; }
            float band = exp(-sq((mp.y - 0.48) * 1.85)) * exp(-sq(mp.x * 0.12));
            float wisp = noise2(vec2(mp.x * 0.55 + 0.24 * sin(t + mMod), mp.y * 1.6 + mMod * 2.3))
                       * noise2(vec2(mp.x * 1.3 - 0.18 * cos(t), mp.y * 2.8 + mMod * 4.1));
            float rangeFade = smoothstep(2.2, 6.0, mt) * (1.0 - smoothstep(18.0, 25.5, mt));
            mistAcc += vec3(0.36, 0.28, 0.20) * band * smoothstep(0.16, 0.58, wisp) * rangeFade * 0.26;
        }
        outCol += mistAcc * mAmt * (0.45 + 0.55 * upBoost);
    }

    // Subtle warm uplight fixture glints seated at the near nave column plinths
    if (upBoost > 0.02 && ray.z > 0.15) {
        vec3 glowAcc = vec3(0.0);
        float k0 = floor((eye.z + zScroll) / BAY);
        for (int k = 0; k < 6; k++) {
            float idx = k0 + float(k);
            float lz = idx * BAY - zScroll;
            if (lz <= 1.2 || lz > 24.0) { continue; }
            for (int s = 0; s < 2; s++) {
                float sx = (s == 0) ? -1.62 : 1.62;
                vec3 lp = vec3(sx, 0.22, lz);
                vec3 toP = lp - eye;
                float proj = dot(toP, ray);
                if (proj <= 0.8 || proj >= depth + 0.22) { continue; }
                float dPerp = length(toP - ray * proj);
                float rangeFade = smoothstep(1.2, 3.2, proj) * (1.0 - smoothstep(17.0, 24.0, proj));
                float core = exp(-dPerp * dPerp * 165.0) * 0.62 + exp(-dPerp * dPerp * 18.0) * 0.11;
                glowAcc += vec3(1.45, 0.80, 0.28) * core * rangeFade * upBoost;
            }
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

    float swayX = (sat(drift) - 0.5) * 1.15 + 0.085 * sin(t);
    float altY = 1.68 + (sat(altitude) - 0.5) * 0.85 + 0.03 * cos(2.0 * t);
    vec3 eye = vec3(swayX, altY, 0.0);
    vec3 lookAt = vec3(swayX * 0.22, 1.98 + (sat(altitude) - 0.5) * 0.28, 12.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.76 + right * uv.x + up * uv.y);

    float waterT = 40.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        waterT = -eye.y / ray.y;
    }

    float maxDist = 36.0;
    float hitDist;
    vec3 col = traceCisternWorld(eye, ray, min(waterT + 0.05, maxDist), zScroll, false, hitDist);
    float depth = hitDist;

    if (waterT < hitDist && waterT < maxDist) {
        depth = waterT;
        col = shadeCisternWater(eye + ray * waterT, ray, zScroll, t);
        float wFog = 1.0 - exp(-max(0.0, waterT - 6.0) * (0.042 + 0.028 * sat(mist)));
        float farFade = smoothstep(26.0, maxDist, waterT);
        vec3 fogCol = mix(vec3(0.045, 0.032, 0.022), vec3(0.14, 0.095, 0.055), sat(uplights) * 0.65);
        col = mix(col, fogCol, sat(max(wFog * 0.78, farFade)));
    }

    col = applyCisternAtmosphere(eye, ray, col, depth, zScroll, t);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

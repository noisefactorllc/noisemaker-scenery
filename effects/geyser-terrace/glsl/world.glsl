#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float steam;
uniform float minerals;
uniform float turquoise;
uniform float sunlight;
uniform float warmth;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float TIER_SCALE = 3.10;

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

// Gentle cascading left-to-right travertine slope with wide shallow scalloped hot-spring shelves
float macroSlope(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);
    float leftCascade = 0.96 * (1.0 - smoothstep(-6.2, 2.8, xz.x));
    float rightDrop = -0.26 * smoothstep(1.8, 7.2, xz.x);
    float lobe1 = 0.24 * sin(a + xz.x * 0.38) + 0.16 * cos(2.0 * a - xz.x * 0.56);
    float scallop = (fbm3Z(vec2(xz.x * 0.38, pzLin * 0.375), 9.0) - 0.5) * 0.68;
    float microScallop = (noise2Z(vec2(xz.x * 1.35 + scallop * 1.4, pzLin * 1.25), 30.0) - 0.5) * 0.16;
    return 0.65 + leftCascade + rightDrop + lobe1 + scallop + microScallop;
}

// Evaluate shallow stepped travertine shelves: x = rock height, y = water height, z = raised calcified rim mask
vec3 evalTerrace(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float m = macroSlope(xz, zScroll);
    float tiers = m * TIER_SCALE;
    float tid = floor(tiers);
    float f = fract(tiers);

    float stepRise = smoothstep(0.0, 0.20, f);
    float rimLip = exp(-sq((f - 0.22) * 14.0)) * 0.036 + exp(-sq((f - 0.96) * 16.0)) * 0.028;
    float fineFlute = sin(xz.x * 18.0 + pzLin * (24.0 * TAU / PERIOD_Z) + m * 12.0) * 0.011 * (1.0 - smoothstep(0.02, 0.22, f));
    float basinMask = smoothstep(0.22, 0.34, f) * (1.0 - smoothstep(0.88, 0.97, f));
    float microCrust = (noise2Z(vec2(xz.x * 5.2, pzLin * 5.0), 120.0) - 0.5) * 0.018;

    float waterH = (tid + 0.935) / TIER_SCALE;
    float rockH = (tid + stepRise * 0.95) / TIER_SCALE + rimLip + fineFlute - basinMask * 0.145 + microCrust * (1.0 - basinMask * 0.94);

    float poolZone = (1.0 - smoothstep(1.55, 1.95, waterH)) * smoothstep(-6.8, -2.5, xz.x) * (1.0 - smoothstep(6.8, 11.2, xz.x));
    float effWaterH = mix(rockH - 0.04, waterH, poolZone * smoothstep(0.20, 0.32, f));
    return vec3(rockH, effWaterH, sat(rimLip * 24.0));
}

// Golden dawn mountain valley sky with backlit pine ridges descending into a sunlit glacial notch
vec3 evalGeyserSky(vec3 rd, vec3 sunDir, bool isRefl) {
    float sunAmt = 0.55 + 0.65 * sat(sunlight);
    float up = sat(rd.y);
    float az = atan(rd.x, max(rd.z, 0.001));
    float sunDot = sat(dot(rd, sunDir));

    vec3 zenCol = vec3(0.20, 0.28, 0.44);
    vec3 midCol = vec3(0.48, 0.42, 0.46);
    vec3 horWarm = vec3(0.78, 0.60, 0.44) * sunAmt;
    vec3 sky = mix(horWarm, midCol, smoothstep(0.0, 0.24, up));
    sky = mix(sky, zenCol, smoothstep(0.18, 0.60, up));
    sky += vec3(0.54, 0.42, 0.28) * pow(max(1e-4, sunDot), 7.0) * 0.20 * sunAmt;
    sky += vec3(0.56, 0.46, 0.34) * pow(max(1e-4, sunDot), 28.0) * 0.12 * sunAmt;

    // Soft pastel dawn high-altitude cloud streaks catching golden light
    if (rd.y > 0.02) {
        vec2 cUV = rd.xz / (rd.y + 0.18);
        float c1 = fbm4(cUV * vec2(0.45, 0.75) + vec2(1.4, 0.6));
        float c2 = fbm4(cUV * vec2(1.2, 1.6) + vec2(c1 * 1.1, -0.4));
        float cloud = smoothstep(0.42, 0.78, c1 * 0.6 + c2 * 0.4) * smoothstep(0.02, 0.14, up);
        vec3 clCol = mix(vec3(0.50, 0.46, 0.50), vec3(0.84, 0.68, 0.50) * sunAmt, sat(pow(max(1e-4, sunDot), 1.8) * 0.75 + 0.20));
        sky = mix(sky, clCol, cloud * 0.42);
    }

    // Asymmetric forested mountain valley ridges with differing slopes & distant layered blue-peach pass
    float passH = 0.105 + 0.055 * sin(az * 2.4 + 0.85) + 0.028 * fbm4(vec2(az * 7.5 + 2.1, 1.7));
    if (rd.y < passH) {
        float aaFar = 1.0 - smoothstep(passH - 0.0025, passH, rd.y);
        vec3 farCol = mix(vec3(0.30, 0.32, 0.42), vec3(0.72, 0.56, 0.44) * sunAmt, sat(pow(max(1e-4, sunDot), 1.4) * 0.72 + 0.24));
        sky = mix(sky, farCol, aaFar * 0.86);
    }

    // Asymmetric layered mountain shoulders breaking the V + irregular conifer treeline
    float leftShoulder = 0.145 * exp(-sq((az + 0.62) * 1.85)) + 0.082 * exp(-sq((az + 0.22) * 3.8)) + max(0.0, -az - 0.38) * 0.08;
    float rightShoulder = 0.185 * exp(-sq((az - 0.52) * 1.75)) + 0.072 * exp(-sq((az - 0.88) * 2.6)) + max(0.0, az - 0.18) * 0.12;
    float ridgeWarp = fbm4(vec2(az * 12.0, 3.3)) * 0.028;
    float hillTop = 0.042 + max(leftShoulder, rightShoulder) + ridgeWarp;
    float aaW = isRefl ? 0.048 : 0.0032;

    if (rd.y < hillTop + aaW) {
        float aaHill = 1.0 - smoothstep(hillTop - aaW, hillTop + (isRefl ? aaW : 0.0), rd.y);
        float tex = fbm4(vec2(az * 28.0, rd.y * 36.0));
        vec3 pineDark = vec3(0.048, 0.068, 0.044);
        vec3 pineWarm = vec3(0.18, 0.16, 0.095) * sunAmt;
        vec3 hillCol = mix(pineDark, pineWarm, sat(tex * 0.75 + 0.20) * (0.35 + 0.65 * (1.0 - smoothstep(-0.6, 0.6, az))));
        float valleyHaze = exp(-sq(max(0.0, rd.y) * 12.0)) * (0.52 + 0.48 * exp(-sq(az * 2.0)));
        vec3 hazeCol = mix(vec3(0.42, 0.40, 0.42), vec3(0.80, 0.64, 0.48) * sunAmt, sat(pow(max(1e-4, sunDot), 1.3) * 0.68 + 0.30));
        hillCol = mix(hillCol, hazeCol, sat(valleyHaze * 0.74));
        sky = mix(sky, hillCol, aaHill * (isRefl ? 0.72 : 1.0));
    }

    // Near asymmetric conifer treeline silhouette on the left and far-right bench
    if (!isRefl) {
        float nearBench = 0.062 * exp(-sq((az + 0.62) * 3.0)) + 0.095 * exp(-sq((az - 0.64) * 2.5)) + 0.036 * exp(-sq((az - 0.22) * 4.6));
        float jagA = noise2(vec2(az * 46.0 + 1.3, 4.1));
        float jagB = noise2(vec2(az * 118.0 - 2.7, 9.7));
        float jagC = noise2(vec2(az * 240.0 + jagA * 3.5, 13.2));
        float nearTop = 0.010 + nearBench + (0.008 + 0.026 * jagA * (0.45 + 0.55 * jagB) + 0.008 * jagC) * smoothstep(0.012, 0.048, nearBench);
        if (rd.y < nearTop && nearBench > 0.008) {
            float aaNear = 1.0 - smoothstep(nearTop - 0.0025, nearTop, rd.y);
            float foli = fbm4(vec2(az * 54.0, rd.y * 92.0));
            float crownTip = smoothstep(nearTop - 0.028, nearTop, rd.y);
            vec3 nearPine = mix(vec3(0.022, 0.038, 0.020), vec3(0.11, 0.125, 0.058) * sunAmt, sat(foli * 0.72 + crownTip * 0.35));
            float lowMist = exp(-sq(max(0.0, rd.y) * 18.0));
            nearPine = mix(nearPine, vec3(0.58, 0.49, 0.41) * sunAmt, sat(0.18 + 0.54 * lowMist));
            sky = mix(sky, nearPine, aaNear * smoothstep(0.008, 0.024, nearBench));
        }
    }

    return sky;
}

// Trace scalloped travertine terrace and geothermal pool surface
float traceTerrace(vec3 eye, vec3 ray, float maxDist, float zScroll) {
    if (ray.y > 0.22) { return maxDist; }
    float tm = 0.25;
    float lastT = tm;
    for (int i = 0; i < 68; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 4.2 && ray.y > 0.0) { return maxDist; }
        vec3 tf = evalTerrace(p.xz, zScroll);
        float surfH = max(tf.x, tf.y);
        if (p.y <= surfH) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                vec3 tmF = evalTerrace(pm.xz, zScroll);
                if (pm.y <= max(tmF.x, tmF.y)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.020, (p.y - surfH) * 0.38 + 0.020 * tm);
    }
    return maxDist;
}

// Shade fluted ivory/ochre travertine ledges and luminous turquoise-teal geothermal pools
vec3 shadeTerrace(vec3 p, vec3 eye, vec3 ray, float zScroll, float t, vec3 sunDir) {
    float pzLin = p.z + zScroll;
    float minAmt = sat(minerals);
    float turqAmt = sat(turquoise);
    float sunAmt = 0.55 + 0.65 * sat(sunlight);
    float dist = length(p - eye);
    float distAtten = exp(-dist * 0.042);

    vec3 tf = evalTerrace(p.xz, zScroll);
    float rockH = tf.x;
    float waterH = tf.y;
    float rimMask = tf.z;
    bool isWater = waterH > rockH + 0.004;

    float e = 0.042;
    float rL = evalTerrace(p.xz - vec2(e, 0.0), zScroll).x;
    float rR = evalTerrace(p.xz + vec2(e, 0.0), zScroll).x;
    float rD = evalTerrace(p.xz - vec2(0.0, e), zScroll).x;
    float rU = evalTerrace(p.xz + vec2(0.0, e), zScroll).x;
    vec3 nRock = normalize(vec3(rL - rR, 2.0 * e, rD - rU));

    float mTex = fbm3Z(vec2(p.x * 1.4, pzLin * 1.25), 30.0);
    float fine = noise2Z(vec2(p.x * 7.5, pzLin * 7.0), 168.0);
    float micro = noise2Z(vec2(p.x * 22.0 + mTex * 2.0, pzLin * 20.0), 480.0);
    float streak = noise2Z(vec2(p.x * 18.0 + mTex * 2.6, pzLin * 6.0), 144.0);
    float dripFlute = 0.5 + 0.5 * sin(p.x * 24.0 + pzLin * (24.0 * TAU / PERIOD_Z) + mTex * 8.0);

    // Calcified ivory-white travertine rim crust vs iron-oxide amber-rust thermophilic bacterial mats
    vec3 ivoryDry = vec3(0.76, 0.72, 0.66);
    vec3 creamWet = vec3(0.46, 0.40, 0.31);
    vec3 ochreGold = vec3(0.58, 0.30, 0.075);
    vec3 rustOrange = vec3(0.46, 0.13, 0.025);
    vec3 darkSinter = vec3(0.14, 0.125, 0.11);

    float steepWall = 1.0 - smoothstep(0.42, 0.88, nRock.y);
    float mineralBand = smoothstep(0.28, 0.70, mTex * 0.55 + streak * 0.45) * minAmt;
    float rustPocket = smoothstep(0.44, 0.80, (1.0 - mTex) * 0.52 + fine * 0.48) * minAmt;
    float wetDryBand = 0.5 + 0.5 * sin(p.y * 42.0 + mTex * 4.5);
    float crustLip = sat(rimMask * (0.72 + 0.28 * micro) + smoothstep(0.58, 0.90, fine * 0.50 + micro * 0.50) * 0.44);

    vec3 rockAlb = mix(creamWet, ivoryDry, sat(crustLip + (1.0 - steepWall) * wetDryBand * 0.32));
    rockAlb = mix(rockAlb, ochreGold, sat((steepWall * 0.62 + mineralBand * 0.62) * minAmt));
    rockAlb = mix(rockAlb, rustOrange, sat(rustPocket * (0.50 + 0.50 * (1.0 - rimMask)) * (0.65 + 0.35 * wetDryBand) * 0.90));
    rockAlb *= (0.78 + 0.30 * mix(micro, dripFlute * 0.5 + wetDryBand * 0.5, steepWall));
    rockAlb = mix(rockAlb, darkSinter, smoothstep(0.64, 0.94, 1.0 - fine * 0.5 - micro * 0.5) * 0.34);

    if (!isWater) {
        vec3 n = normalize(nRock + vec3(
            (streak - 0.5) * 0.34 + (dripFlute - 0.5) * 0.18 * steepWall,
            (micro - 0.5) * 0.22 + (wetDryBand - 0.5) * 0.16,
            (fine - 0.5) * 0.32 + (micro - 0.5) * 0.24
        ) * distAtten);
        float ndl = sat(dot(n, sunDir));
        vec3 hVec = normalize(sunDir - ray);
        float wetPatch = smoothstep(0.32, 0.72, wetDryBand * 0.6 + mTex * 0.4);
        float wetSheen = pow(max(1e-4, sat(dot(n, hVec))), 44.0) * (0.10 + 0.42 * wetPatch) * sunAmt;
        vec3 skyAmb = mix(vec3(0.14, 0.17, 0.24), vec3(0.32, 0.28, 0.26), sat(n.y * 0.5 + 0.5));
        vec3 sunLit = vec3(1.42, 1.04, 0.60) * ndl * sunAmt;
        return rockAlb * (skyAmb + sunLit) + vec3(1.10, 0.84, 0.52) * wetSheen;
    }

    // Translucent wind-rippled turquoise geothermal hot-spring pools with sparkling golden sun glints
    float wDepth = max(0.0, waterH - rockH);
    float windWave = sin(p.x * 9.5 + pzLin * (8.0 * TAU / PERIOD_Z) - t * 2.0 + mTex * 2.4) * 0.42;
    float ripB = noise2Z(vec2(p.x * 7.5 + 0.28 * sin(t), pzLin * 7.0), 168.0) - 0.5;
    float ripC = noise2Z(vec2(p.x * 19.0 - 0.22 * cos(t), pzLin * 18.0), 432.0) - 0.5;
    float ripFoot = exp(-dist * 0.095);
    float ripScale = 0.018 + 0.078 * ripFoot;
    vec3 wn = normalize(vec3((windWave * 0.34 + ripB * 0.65 + ripC * 0.45 * ripFoot) * ripScale, 1.0, (windWave * 0.36 - ripB * 0.62 + ripC * 0.48 * ripFoot) * ripScale));

    // Submerged mineral floor visible in shallow pool margins, transitioning into deep turquoise-emerald core
    vec3 floorLit = mix(rockAlb, vec3(0.52, 0.30, 0.10), 0.45 * minAmt) * (0.45 + 0.55 * sunAmt);
    vec3 shallowTeal = mix(vec3(0.10, 0.42, 0.44), vec3(0.16, 0.60, 0.58), turqAmt);
    vec3 deepTurq = mix(vec3(0.035, 0.22, 0.30), vec3(0.055, 0.40, 0.46), turqAmt);
    float depthAbsorb = 1.0 - exp(-wDepth * (13.0 + 10.0 * turqAmt));
    vec3 waterBody = mix(floorLit, mix(shallowTeal, deepTurq, smoothstep(0.015, 0.08, wDepth)), sat(depthAbsorb));
    waterBody += vec3(0.08, 0.14, 0.14) * smoothstep(0.35, 0.85, windWave * 0.5 + 0.5) * 0.25;

    vec3 reflDir = reflect(ray, wn);
    reflDir.y = max(0.012, reflDir.y);
    vec3 reflSky = evalGeyserSky(normalize(reflDir), sunDir, true);
    float fres = mix(0.12, 0.86, pow(max(1e-4, 1.0 - sat(dot(wn, -ray))), 3.1));
    vec3 col = mix(waterBody, reflSky * 0.80, fres * 0.84);

    vec3 hVec = normalize(sunDir - ray);
    float glint = pow(max(1e-4, sat(dot(wn, hVec))), 68.0) * 0.34 * sunAmt;
    col += vec3(0.95, 0.78, 0.52) * glint;
    return col;
}

// Backlit rising geothermal steam plumes drifting above the hot-spring pools
vec3 applySteamPlumes(vec3 eye, vec3 ray, vec3 col, float depth, float zScroll, float t, vec3 sunDir) {
    float stAmt = sat(steam);
    float sunAmt = 0.55 + 0.65 * sat(sunlight);
    if (stAmt <= 0.02 || ray.z <= 0.12) { return col; }

    vec3 steamAcc = vec3(0.0);
    float trans = 1.0;
    float sStep = 4.0;
    float k0 = floor((eye.z + zScroll) / sStep);

    for (int k = 0; k < 7; k++) {
        float idx = k0 + float(k);
        float sMod = wrapMod(idx, 6.0);
        float sz = (idx + 0.5) * sStep - zScroll;
        float st = (sz - eye.z) / ray.z;
        if (st <= 2.4 || st >= depth || st > 32.0) { continue; }
        vec3 sp = eye + ray * st;
        if (sp.y < -0.2 || sp.y > 5.8) { continue; }

        float h1 = hash21(vec2(sMod * 11.3, 5.7));
        float h2 = hash21(vec2(sMod * 7.9, 19.1));
        float ventX = mix(-2.8, 3.4, h1) + 0.55 * sin(sMod * 2.1);
        float ventBaseY = max(0.2, evalTerrace(vec2(ventX, sz), zScroll).y);
        float riseY = sp.y - ventBaseY;
        if (riseY < -0.15 || riseY > 4.2) { continue; }

        float uRise = sat(riseY / 3.4);
        float driftX = (sp.x - ventX) - uRise * (0.55 + 0.38 * sin(t + sMod * 1.4));
        float plumeW = 0.52 + uRise * 1.35;
        float env = exp(-sq(driftX / plumeW)) * smoothstep(0.02, 0.35, riseY) * (1.0 - smoothstep(1.5, 3.3, riseY));

        float wispA = fbm4(vec2(sp.x * 1.15 + 0.25 * sin(t + h2 * TAU), riseY * 1.15 - 0.35 * sin(t + sMod)));
        float wispB = fbm4(vec2(sp.x * 2.4 - 0.22 * cos(t), riseY * 2.1 - 0.42 * cos(t + h1 * TAU) + wispA * 1.2));
        float dens = env * smoothstep(0.30, 0.74, wispA * 0.52 + wispB * 0.48);
        float rangeFade = smoothstep(2.4, 5.2, st) * (1.0 - smoothstep(22.0, 31.0, st));
        float alpha = sat(dens * rangeFade * stAmt * 0.68);

        if (alpha > 0.01) {
            float backSun = pow(max(1e-4, sat(dot(ray, sunDir))), 1.8);
            vec3 shadeSteam = vec3(0.36, 0.38, 0.44);
            vec3 litSteam = vec3(0.96, 0.78, 0.56) * sunAmt;
            vec3 pCol = mix(shadeSteam, litSteam, sat(backSun * 0.65 + wispB * 0.40 + (1.0 - uRise) * 0.18));
            steamAcc += pCol * alpha * trans;
            trans *= (1.0 - alpha);
        }
    }
    return col * trans + steamAcc;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.85 + 0.10 * sin(t);
    float eyeX = 0.45 + swayX;
    float smoothBase = macroSlope(vec2(eyeX, 0.0), zScroll);
    float eyeY = smoothBase + 1.82 + (sat(altitude) - 0.5) * 0.95 + 0.025 * cos(2.0 * t);
    vec3 eye = vec3(eyeX, eyeY, 0.0);
    vec3 lookAt = vec3(eyeX * 0.22 + 0.55, eyeY - 0.92 + (sat(altitude) - 0.5) * 0.30, 11.5);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.80 + right * uv.x + up * uv.y);

    vec3 sunDir = normalize(vec3(-0.56, 0.24, 0.79));

    float maxDist = 48.0;
    vec3 skyCol = evalGeyserSky(ray, sunDir, false);
    vec3 col = skyCol;
    float bestT = maxDist;

    float hitT = traceTerrace(eye, ray, maxDist, zScroll);
    if (hitT < maxDist - 0.1) {
        bestT = hitT;
        col = shadeTerrace(eye + ray * hitT, eye, ray, zScroll, t, sunDir);
        float fog = 1.0 - exp(-max(0.0, hitT - 9.0) * 0.026);
        float farFade = smoothstep(28.0, maxDist - 1.5, hitT);
        col = mix(col, skyCol, sat(max(fog * 0.58, farFade)));
    }

    col = applySteamPlumes(eye, ray, col, bestT, zScroll, t, sunDir);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float surge;
uniform float altitude;
uniform float sunrays;
uniform float kelpGlow;
uniform float clarity;
uniform float school;
uniform float plankton;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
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

// Seamless integer-periodic Y noise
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

float evalCaustics(vec2 xz, float t) {
    vec2 a1 = vec2(0.42 * cos(t), 0.36 * sin(t));
    vec2 a2 = vec2(-0.34 * sin(t), 0.44 * cos(t));
    float n1 = noise2Z(vec2(xz.x * 0.75 + a1.x, xz.y * 0.75 + a1.y), 18.0);
    float n2 = noise2Z(vec2(xz.x * 1.25 + a2.x, xz.y * 1.25 + a2.y), 30.0);
    float r1 = pow(1.0 - sat(abs(n1 - 0.5) * 2.2), 3.6);
    float r2 = pow(1.0 - sat(abs(n2 - 0.5) * 2.2), 4.0);
    return sat(r1 * 0.65 + r2 * 0.75);
}

// Gently winding Monterey submarine granite reef canyon floor
float reefCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.65 * sin(a) - 0.25 * cos(2.0 * a + 0.5);
}

float evalReefHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float lx = abs(xz.x - reefCenterX(pzLin));
    // Steep rugged encrusted granite canyon banks rising on left & right of a boulder-strewn channel.
    float canyon = smoothstep(1.15, 3.65, lx) * 1.95 + smoothstep(3.4, 7.8, lx) * 1.45;
    float boulderMacro = (noise2Z(vec2(xz.x * 0.5, pzLin * 0.5), 12.0) - 0.38) * 1.05 * smoothstep(0.4, 1.9, lx);
    float boulderMid = (noise2Z(vec2(xz.x * 1.5, pzLin * 1.5), 36.0) - 0.45) * 0.48;
    float crag = (noise2Z(vec2(xz.x * 3.5, pzLin * 3.5), 84.0) - 0.5) * 0.22;
    return -0.68 + canyon + boulderMacro + boulderMid + crag;
}

// Sunlit Ocean Water Column & Shimmering Overhead Snell's Window Surface
vec3 evalOceanBackdrop(vec3 eye, vec3 ray, float t, float zScroll) {
    float sr = 0.50 + 0.85 * sat(sunrays);
    float clar = sat(clarity);

    // Rich Pacific Monterey marine turquoise-emerald gradient
    vec3 deepCol = mix(vec3(0.008, 0.068, 0.095), vec3(0.015, 0.115, 0.145), clar);
    vec3 midCol = mix(vec3(0.032, 0.215, 0.245), vec3(0.055, 0.345, 0.370), clar);
    vec3 zenCol = vec3(0.24, 0.68, 0.68) * sr;
    vec3 col = mix(deepCol, midCol, smoothstep(-0.35, 0.12, ray.y));
    col = mix(col, zenCol, smoothstep(0.08, 0.65, ray.y));

    // Rippled shimmering overhead ocean surface and sunlit Snell's window glare at y = 9.4m.
    if (ray.y > 0.03) {
        float st = (9.4 - eye.y) / ray.y;
        if (st > 0.0 && st < 72.0) {
            vec3 sp = eye + ray * st;
            vec2 wUV = vec2(sp.x * 0.5, (sp.z + zScroll) * 0.5);
            float wave1 = noise2Z(wUV + vec2(0.35 * cos(t), 0.35 * sin(t)), 12.0);
            float wave2 = noise2Z(wUV * 2.0 - vec2(0.42 * sin(t), 0.32 * cos(t)), 24.0);
            float ripple = smoothstep(0.24, 0.78, wave1 * 0.55 + wave2 * 0.45);
            float snell = exp(-length((sp.xz - vec2(0.15, 11.2)) * vec2(0.095, 0.075)));
            float sunBurst = exp(-length((sp.xz - vec2(0.0, 9.8)) * vec2(0.18, 0.14)));
            vec3 surfCol = mix(vec3(0.16, 0.56, 0.60), vec3(1.85, 2.15, 2.02), sat(ripple * 0.65 + snell * 0.72)) * sr;
            surfCol += vec3(1.95, 2.25, 2.10) * sunBurst * (0.48 + 0.52 * ripple) * sr;
            float surfFade = smoothstep(0.03, 0.18, ray.y) * exp(-st * 0.018);
            col = mix(col, surfCol, surfFade * 0.92);
        }
    }
    return col;
}

// Towering swaying Macrocystis giant kelp pillars with organic draped golden-olive fronds.
bool traceKelpForest(vec3 eye, vec3 ray, float tMax, float zScroll, float t, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    if (ray.z < 0.04) { return false; }

    float sr = 0.50 + 0.85 * sat(sunrays);
    float kg = 0.45 + 0.95 * sat(kelpGlow);
    float swAmt = 0.14 + 0.34 * sat(surge);

    float pzStart = eye.z + zScroll;
    float rowStep = 2.40;
    float r0 = floor(pzStart / rowStep);
    bool hit = false;

    for (int rk = 0; rk < 12; rk++) {
        float rIdx = r0 + float(rk);
        float rowZ = (rIdx + 0.5) * rowStep - zScroll;
        if (rowZ < eye.z + 0.8 || rowZ > 28.5) { continue; }
        float approxT = (rowZ - eye.z) / ray.z;
        if (approxT >= outT) { break; }

        float rMod = wrapMod(rIdx, 10.0);
        float rpz = rowZ + zScroll;
        float cx = reefCenterX(rpz);
        vec3 approxP = eye + ray * approxT;
        float side = (approxP.x - cx < 0.0) ? -1.0 : 1.0;

        for (int ci = 0; ci < 2; ci++) {
            float fc = float(ci);
            float h1 = hash21(vec2(rMod * 7.3 + fc * 3.1, side * 19.0 + 5.0));
            float h2 = hash21(vec2(rMod * 11.7 + fc * 5.9, side * 29.0 + 13.0));
            float h3 = hash21(vec2(rMod * 17.1 + fc * 9.3, side * 37.0 + 7.0));

            float kx = cx + side * (2.35 + fc * 1.90 + 1.05 * (h1 - 0.5));
            float kz = rowZ + (h2 - 0.5) * 1.45;
            if (kz < eye.z + 1.35) { continue; }

            float kt = (kz - eye.z) / ray.z;
            if (kt <= 1.35 || kt >= outT) { continue; }
            vec3 hp = eye + ray * kt;
            if (hp.y < -0.6 || hp.y > 9.4) { continue; }

            float hFrac = sat((hp.y + 0.4) / 9.5);
            float archLean = (h3 - 0.5) * 1.25 * hFrac - side * (0.42 + 0.34 * h1) * hFrac * hFrac;
            float swellX = archLean + swAmt * (sin(t + rMod * 0.628 + hp.y * 0.35) + 0.35 * cos(t * 2.0 + fc * 2.1)) * (0.18 + 0.82 * hFrac);
            float dx = hp.x - (kx + swellX);
            float hpSurfaceFade = 1.0 - smoothstep(8.2, 9.35, hp.y);
            float colR = (0.78 + 0.52 * h3 + 0.48 * smoothstep(4.6, 8.8, hp.y)) * (0.35 + 0.65 * hpSurfaceFade);
            if (abs(dx) > colR * 1.24) { continue; }

            // Intertwined amber-brown stipes and small pneumatocyst gas bladders.
            float stipeWave = 0.085 * sin(hp.y * 1.35 + h1 * 9.0) + 0.035 * cos(hp.y * 2.8 - h2 * 7.0);
            float dStipe = min(abs(dx - stipeWave), abs(dx + stipeWave * 0.82 - 0.058));
            float stipeMask = (1.0 - smoothstep(0.018, 0.044, dStipe)) * hpSurfaceFade;
            float bladderY = fract(hp.y * 3.1 + h2);
            float bladder = (1.0 - smoothstep(0.022, 0.050, length(vec2(abs(dx) - 0.082, (bladderY - 0.5) * 0.28)))) * hpSurfaceFade;

            // Irregular organic drooping Macrocystis frond ribbons bounded inside each cell to avoid edge clipping.
            float adx = abs(dx);
            float bladeSign = (dx >= 0.0) ? 1.0 : -1.0;
            float plantVar = 0.72 + 0.56 * h1;
            float clumpWarp = 0.58 * sin(hp.y * (0.75 + 0.45 * h3) + h1 * 11.0 + bladeSign * 1.6) + 0.26 * cos(hp.y * 1.85 - h2 * 9.0);
            float swayLag = 0.22 * adx * sin(t + hp.y * 0.65 + h3 * 6.0 + bladeSign * 0.9);
            float droopY = hp.y + (0.95 + 0.62 * plantVar) * adx * adx + clumpWarp + swayLag;
            float bladeFreq = 1.55 + 0.95 * h2;
            float bIdx = floor(droopY * bladeFreq + bladeSign * 0.42);
            float bPhase = fract(droopY * bladeFreq + bladeSign * 0.42) - 0.5;
            float bHash = hash21(vec2(bIdx + rMod * 13.0, fc * 7.0 + bladeSign * 3.0));
            float bHashB = hash21(vec2(bIdx * 3.0 + rMod * 19.0, fc * 13.0 + bladeSign * 5.0));
            float bExist = step(0.20, bHash);
            float bladeLen = min(colR * 1.12, colR * (0.34 + 0.82 * bHash) * bExist);
            float uLen = sat(adx / max(0.12, bladeLen));
            float centerShift = (bHashB - 0.5) * 0.14 + 0.08 * sin(adx * 16.0 + bHash * 12.0) * sin(uLen * PI);
            float bladeHalfW = min(0.36, (0.31 + 0.06 * bHashB) * sin(pow(uLen, 0.55) * PI) * (1.0 - 0.25 * uLen)) * step(adx, bladeLen);
            float bladeMask = (1.0 - smoothstep(bladeHalfW * 0.55, max(0.01, bladeHalfW), abs(bPhase - centerShift))) * step(0.02, bladeHalfW) * hpSurfaceFade;

            // Offset draped secondary ribbon layer sweeping at a steeper downward angle for tangled canopy depth.
            float droopY2 = hp.y + (1.45 + 0.45 * h3) * adx * adx - clumpWarp * 0.72 + swayLag * 1.25;
            float bIdx2 = floor(droopY2 * (bladeFreq * 0.76) + 0.58 - bladeSign * 0.31);
            float bPhase2 = fract(droopY2 * (bladeFreq * 0.76) + 0.58 - bladeSign * 0.31) - 0.5;
            float bHash2 = hash21(vec2(bIdx2 + rMod * 23.0, fc * 11.0 - bladeSign * 5.0));
            float bladeLen2 = min(colR * 1.08, colR * (0.32 + 0.76 * bHash2) * step(0.24, bHash2));
            float uLen2 = sat(adx / max(0.12, bladeLen2));
            float centerShift2 = (bHash2 - 0.5) * 0.12 + 0.07 * cos(adx * 20.0 - bHash2 * 11.0) * sin(uLen2 * PI);
            float bladeHalfW2 = min(0.35, 0.30 * sin(pow(uLen2, 0.60) * PI)) * step(adx, bladeLen2);
            float bladeMask2 = (1.0 - smoothstep(bladeHalfW2 * 0.55, max(0.01, bladeHalfW2), abs(bPhase2 - centerShift2))) * step(0.02, bladeHalfW2) * hpSurfaceFade;

            float totalMask = max(max(stipeMask, bladder), max(bladeMask, bladeMask2 * 0.85));
            if (totalMask > 0.38) {
                float corru = 0.5 + 0.5 * sin(adx * 34.0 + droopY * 11.0 + bHash * 8.0);
                float midRib = exp(-sq((bPhase - centerShift) / max(0.03, bladeHalfW * 0.28)));
                float edgeThin = 1.0 - sat(abs(bPhase - centerShift) / max(0.05, bladeHalfW));
                float topSun = smoothstep(-0.2, 8.6, hp.y);
                float sunBacklit = sat(0.16 + 0.84 * topSun) * (0.28 + 0.72 * (1.0 - abs(dx) / max(0.2, colR) * 0.36)) * sr;
                float frondShade = 0.45 + 0.55 * bHashB;
                vec3 darkOlive = vec3(0.010, 0.022, 0.006);
                vec3 midKelp = vec3(0.145, 0.128, 0.018) * kg * frondShade;
                vec3 goldTrans = vec3(0.84, 0.60, 0.088) * kg * sr;
                vec3 col = mix(darkOlive, midKelp, sat(0.16 + 0.48 * corru + 0.36 * topSun));
                col = mix(col, goldTrans, sat(pow(edgeThin, 1.45) * sunBacklit * (0.68 + 0.25 * corru) * (1.0 - stipeMask * 0.7)));
                col = mix(col, vec3(0.038, 0.034, 0.008), midRib * 0.42 * (1.0 - stipeMask));
                col = mix(col, vec3(0.052, 0.046, 0.012), stipeMask * 0.80);
                col += vec3(0.30, 0.28, 0.06) * bladder * topSun * 0.72;
                if (bladeMask < 0.38 && stipeMask < 0.38) { col *= 0.46; }
                float caust = evalCaustics(vec2(hp.x, hp.z + zScroll), t) * topSun;
                col += vec3(0.14, 0.38, 0.32) * caust * 0.26 * sr;

                outT = kt;
                outCol = col;
                hit = true;
            }
        }
    }
    return hit;
}

// Graceful School of Flashing Silver Pacific Sardines Gliding Through the Sunlit Kelp Canyon
bool traceFishSchool(vec3 eye, vec3 ray, float tMax, float t, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    float scAmt = sat(school);
    if (scAmt < 0.02 || ray.z < 0.12) { return false; }
    bool hit = false;

    for (int i = 0; i < 34; i++) {
        float fi = float(i);
        float h1 = hash21(vec2(fi * 5.7 + 1.3, 19.1));
        float h2 = hash21(vec2(fi * 9.3 + 4.7, 31.7));
        float h3 = hash21(vec2(fi * 13.1 + 8.2, 47.3));

        // Swirling S-ribbon school of sleek Pacific jacks/sardines crossing the bright sunlit cathedral shaft.
        float fz = 6.2 + 10.5 * h1;
        float ft = (fz - eye.z) / ray.z;
        if (ft <= 2.0 || ft >= outT) { continue; }

        float ribbonX = (h2 - 0.5) * 7.8 + 1.55 * sin(t + fi * 0.34);
        float ribbonY = 2.15 + 0.55 * sin(ribbonX * 0.45 + 0.4) + (h3 - 0.5) * 1.65 + 0.32 * cos(t + h2 * TAU);
        vec3 hp = eye + ray * ft;
        vec2 d = hp.xy - vec2(ribbonX, ribbonY);
        float fLen = 0.16 + 0.10 * h3;
        float fH = 0.038 + 0.022 * h2;
        float tailWag = 0.015 * sin(t * 4.0 + fi * 2.3) * sat(-d.x / fLen);
        vec2 q = vec2(d.x / fLen, (d.y - tailWag) / fH);
        float body = length(q);
        float tail = step(0.62, -q.x) * step(-q.x, 1.35) * step(abs(q.y), 0.25 + 0.72 * (-q.x - 0.62));
        if (body < 1.0 || tail > 0.5) {
            float silverFlash = 0.35 + 0.65 * pow(sat(0.5 + 0.5 * sin(t * 2.0 + fi * 3.1)), 3.2);
            float belly = 1.0 - smoothstep(-0.7, 0.5, q.y);
            // Dark pelagic slate-blue backs contrasting crisply against bright teal light shaft + silver belly glint.
            vec3 fishCol = mix(vec3(0.012, 0.042, 0.068), vec3(0.32, 0.54, 0.60), belly * 0.58 + silverFlash * 0.32);
            outT = ft;
            outCol = fishCol * (0.45 + 0.65 * scAmt);
            hit = true;
        }
    }
    return hit;
}

// Rocky Monterey Reef Canyon Floor With Encrusted Coralline Algae & Shimmering Caustics
float traceReef(vec3 eye, vec3 ray, float maxDist, float zScroll) {
    if (ray.y > 0.20) { return maxDist; }
    float tm = 0.45;
    float lastT = tm;
    for (int i = 0; i < 36; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        float h = evalReefHeight(p.xz, zScroll);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 3; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= evalReefHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.08, (p.y - h) * 0.62 + 0.032 * tm);
    }
    return maxDist;
}

vec3 shadeReef(vec3 p, vec3 ray, float zScroll, float t) {
    float sr = 0.50 + 0.85 * sat(sunrays);
    float pzLin = p.z + zScroll;
    float e = 0.06;
    float hL = evalReefHeight(p.xz - vec2(e, 0.0), zScroll);
    float hR = evalReefHeight(p.xz + vec2(e, 0.0), zScroll);
    float hD = evalReefHeight(p.xz - vec2(0.0, e), zScroll);
    float hU = evalReefHeight(p.xz + vec2(0.0, e), zScroll);
    vec3 n = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    float rockTex = fbm3Z(vec2(p.x * 2.5, pzLin * 2.5), 60.0);
    float algaeTex = noise2Z(vec2(p.x * 6.0, pzLin * 6.0), 144.0);
    float lx = abs(p.x - reefCenterX(pzLin));

    // Rugged encrusted Monterey volcanic reef boulders, olive-amber turf algae & mossy rock crevices.
    vec3 sandCol = vec3(0.042, 0.088, 0.085);
    vec3 granite = mix(vec3(0.014, 0.022, 0.020), vec3(0.095, 0.088, 0.072), rockTex);
    granite = mix(granite, vec3(0.078, 0.088, 0.022), smoothstep(0.30, 0.76, n.y) * smoothstep(0.28, 0.72, algaeTex) * 0.85);
    // Warm coralline rose-plum & ochre kelp-holdfast crust on upper rocky reef ledges.
    granite = mix(granite, vec3(0.15, 0.072, 0.085), smoothstep(0.68, 0.88, algaeTex) * smoothstep(1.1, 2.8, lx) * 0.52);
    vec3 baseCol = mix(sandCol, granite, smoothstep(0.45, 1.55, lx));

    float caust = evalCaustics(vec2(p.x, pzLin), t) * smoothstep(0.05, 0.75, n.y);
    vec3 amb = vec3(0.032, 0.145, 0.165) * (0.28 + 0.72 * sat(n.y));
    vec3 sunLit = vec3(0.34, 0.86, 0.80) * sat(n.y) * (0.42 + 1.25 * caust) * sr;
    return baseCol * (amb + sunLit);
}

// Marine Beer-Lambert Turquoise Depth Absorption, Volumetric Ocean God-Rays & Drifting Marine Snow
vec3 applyOceanAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float t, vec2 uv) {
    float sr = sat(sunrays);
    float clar = sat(clarity);
    float pk = sat(plankton);

    // Rich aquatic Beer-Lambert exponential fog fading distant kelp pillars into glowing turquoise-emerald ocean.
    float fogRate = mix(0.085, 0.042, clar);
    float fog = 1.0 - exp(-max(0.0, min(depth, 28.0) - 1.5) * fogRate);
    float farHorizon = smoothstep(18.0, 23.2, depth);
    vec3 waterFog = mix(vec3(0.015, 0.135, 0.165), vec3(0.095, 0.425, 0.445) * (0.55 + 0.55 * sr), sat(ray.y * 0.75 + 0.35));
    vec3 outCol = mix(col, waterFog, sat(max(fog, farHorizon)));

    // Luminous diagonal crepuscular god-ray shafts fanning down from the overhead Snell's window through the central cathedral gap.
    if (sr > 0.02 && ray.z > 0.12) {
        vec3 shaftAcc = vec3(0.0);
        for (int k = 0; k < 5; k++) {
            float sz = 4.2 + float(k) * 3.4;
            float st = (sz - eye.z) / ray.z;
            if (st <= 1.2 || st >= depth) { continue; }
            vec3 sp = eye + ray * st;
            if (sp.y < -0.5 || sp.y > 9.4) { continue; }
            float beamX = (9.4 - sp.y) * (0.06 * sin(float(k) * 1.4));
            float env = exp(-sq((sp.x - beamX) * 0.30)) * smoothstep(-0.2, 2.4, sp.y) * (1.0 - smoothstep(6.8, 9.3, sp.y));
            float rayCoord = (sp.x - beamX) * 2.0 + (9.4 - sp.y) * 0.24 + 0.28 * sin(t + float(k) * 0.9);
            float stripes = pow(sat(0.5 + 0.5 * sin(rayCoord * 2.8) * cos(rayCoord * 1.4 + float(k))), 1.5);
            shaftAcc += mix(vec3(0.16, 0.72, 0.74), vec3(0.84, 1.06, 0.96), sat(sp.y / 8.5)) * env * (0.28 + 0.72 * stripes) * 0.135;
        }
        outCol += shaftAcc * sr;
    }

    // Subtle sunlit floating marine snow plankton flecks drifting lazily in the swell.
    if (pk > 0.02) {
        vec2 mUV = uv * 22.0 + vec2(0.16 * sin(t), 0.22 * cos(t));
        vec2 mC = floor(mUV);
        vec2 mF = fract(mUV) - vec2(0.5);
        float mH = hash21(mC + vec2(17.0, 43.0));
        if (mH > 0.88) {
            vec2 j = (vec2(hash21(mC + 2.3), hash21(mC + 9.7)) - 0.5) * 0.65;
            float speck = exp(-dot(mF - j, mF - j) * 520.0) * (0.45 + 0.55 * sin(2.0 * t + mH * 28.0));
            outCol += vec3(0.65, 0.98, 0.95) * speck * pk * (0.45 + 0.55 * sr) * 0.34;
        }
    }
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(surge) - 0.5) * 1.25 + 0.18 * sin(t);
    vec3 eye = vec3(swayX, 2.25 + (sat(altitude) - 0.5) * 1.2 + 0.08 * cos(t), 0.0);
    vec3 lookAt = vec3(swayX * 0.25, 3.05 + (sat(altitude) - 0.5) * 0.4, 18.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    float bestT = 34.0;
    vec3 col = evalOceanBackdrop(eye, ray, t, zScroll);

    float rT = traceReef(eye, ray, bestT, zScroll);
    if (rT < bestT) {
        bestT = rT;
        col = shadeReef(eye + ray * rT, ray, zScroll, t);
    }

    float fT;
    vec3 fCol;
    if (traceFishSchool(eye, ray, bestT, t, fT, fCol)) {
        bestT = fT;
        col = fCol;
    }

    float kT;
    vec3 kCol;
    if (traceKelpForest(eye, ray, bestT, zScroll, t, kT, kCol)) {
        bestT = kT;
        col = kCol;
    }

    col = applyOceanAtmosphere(eye, ray, col, bestT, t, uv);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float milkyway;
uniform float stars;
uniform float airglow;
uniform float ripples;
uniform float moonlight;

in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 32.0;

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

// Sinuous Sahara hero dune spine curving cleanly over PERIOD_Z
float heroCrestX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 2.35 * sin(a) + 0.78 * cos(2.0 * a + 0.55);
}

// Asymmetric knife-edge dune crest profile with bounded slope at apex
float knifeProfile(float d, float wLeft, float wRight) {
    float s = (d < 0.0) ? (-d / wLeft) : (d / wRight);
    float sSmooth = sqrt(s * s + 0.0036) - 0.06;
    return exp(-sSmooth * sSmooth * 0.45 - sSmooth * 0.62);
}

// Sculpted Sahara erg heightfield with sinuous hero spine and flanking star-dune ridges
float duneHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float a = pzLin * (TAU / PERIOD_Z);

    float cx = heroCrestX(pzLin);
    float crestAmp = 2.65 + 0.52 * sin(a + 0.9) + 0.26 * cos(2.0 * a - 0.4);
    float hHero = crestAmp * knifeProfile(xz.x - cx, 5.4, 2.35);

    // Secondary flanking parallel barchan dune chains sweeping out across left and right desert floor
    float leftCrest = -9.5 + 2.6 * cos(a + 0.4) + 1.1 * sin(2.0 * a - 0.7);
    float hLeft = (2.10 + 0.45 * cos(a - 0.5)) * knifeProfile(xz.x - leftCrest, 4.8, 2.5);

    float rightCrest = 10.2 + 2.8 * sin(a - 0.8) - 0.95 * cos(2.0 * a + 0.3);
    float hRight = (2.25 + 0.48 * sin(a + 1.4)) * knifeProfile(xz.x - rightCrest, 5.0, 2.4);

    // Repeating outer erg waves for endless starlit desert horizon depth
    float outerWave = abs(sin(xz.x * 0.14 + 0.85 * sin(a) + 0.45 * cos(xz.x * 0.06 - a)));
    float outerMask = smoothstep(7.5, 19.0, abs(xz.x - cx));
    float hOuter = (1.0 - pow(max(1e-4, outerWave), 0.68)) * 1.95 * outerMask;

    float baseUndul = 0.24 * sin(a + xz.x * 0.11) + 0.12 * cos(2.0 * a - xz.x * 0.18);
    return max(max(hHero, max(hLeft, hRight)), hOuter) + baseUndul;
}

// High-desert starry night sky with tilted Milky Way galactic core, dark dust rifts, and emerald-gold horizon airglow
vec3 evalStarlightSky(vec3 rd, float t) {
    float mwBoost = sat(milkyway);
    float stBoost = sat(stars);
    float agBoost = sat(airglow);
    float up = sat(rd.y);
    float az = atan(rd.x, max(rd.z, 0.001));

    // Deep cosmic indigo-navy night zenith warming gently into subtle sage-amber horizon airglow
    vec3 zenCol = vec3(0.008, 0.015, 0.032);
    vec3 midCol = vec3(0.018, 0.031, 0.056);
    vec3 glowLeft = vec3(0.052, 0.082, 0.068);
    vec3 glowRight = vec3(0.098, 0.074, 0.044);
    vec3 horAirglow = mix(glowLeft, glowRight, smoothstep(-0.42, 0.46, az)) * (0.38 + 0.68 * agBoost);

    vec3 sky = mix(horAirglow, midCol, smoothstep(0.0, 0.20, up));
    sky = mix(sky, zenCol, smoothstep(0.16, 0.66, up));

    // Tilted diagonal Milky Way galactic plane sweeping from upper-left down to right-center horizon
    vec2 sPos = vec2(az, up);
    vec2 gCenter = vec2(0.06, 0.26);
    vec2 rel = sPos - gCenter;
    float ang = 0.74;
    float ca = cos(ang);
    float sa = sin(ang);
    vec2 g = vec2(rel.x * ca - rel.y * sa, rel.x * sa + rel.y * ca);

    float mwMask = exp(-sq(g.y * 4.2)) * smoothstep(0.004, 0.09, up);
    if (mwBoost > 0.01 && rd.y > -0.01) {
        float bandEnv = exp(-sq(g.y * 3.4)) * smoothstep(0.004, 0.09, up);
        float innerEnv = exp(-sq(g.y * 6.8)) * smoothstep(0.008, 0.10, up);
        float coreEnv = exp(-sq(g.y * 8.4) - sq((g.x - 0.10) * 2.5)) * smoothstep(0.01, 0.11, up);

        // Domain-warped galactic star-clouds and delicate dark dust filaments
        float w1 = fbm4(g * vec2(2.8, 4.6) + vec2(1.4, -0.7));
        float w2 = fbm4(g * vec2(6.4, 9.8) + vec2(w1 * 1.4, -w1 * 1.1));
        float w3 = fbm4(g * vec2(14.0, 19.5) + vec2(w2 * 1.2, w1 * 0.9));
        float riftW = fbm4(g * vec2(4.8, 8.6) + vec2(-2.1, 1.4) + vec2(w1 * 0.85, -w2 * 0.45));
        float riftFine = fbm4(g * vec2(12.5, 18.0) + vec2(riftW * 1.3, -w1 * 0.9));

        float softCloud = 0.42 + 0.58 * (w1 * 0.45 + w2 * 0.35 + w3 * 0.20);
        float coreCloud = 0.36 + 0.64 * (w2 * 0.52 + w3 * 0.48);

        // Soft feathered dark cosmic dust rift cutting organically through the galactic bulge
        float riftCenter = (riftW - 0.5) * 0.14;
        float riftMain = exp(-sq((g.y - riftCenter) * 16.5)) * smoothstep(0.24, 0.64, riftW * 0.58 + riftFine * 0.42);
        float riftBranch = exp(-sq((g.y + 0.082 - (riftFine - 0.5) * 0.085) * 22.0)) * smoothstep(0.36, 0.74, riftFine) * 0.68;
        float riftFilament = exp(-sq((g.y - 0.068 + (w3 - 0.5) * 0.07) * 26.0)) * smoothstep(0.46, 0.80, w3) * 0.52;
        float dustAbsorb = sat(riftMain * 0.90 + riftBranch * 0.72 + riftFilament);
        float dustMask = 1.0 - dustAbsorb;

        vec3 outerSapphire = vec3(0.085, 0.145, 0.295) * bandEnv * softCloud;
        vec3 milkyHaze = vec3(0.24, 0.27, 0.38) * innerEnv * (0.45 + 0.55 * w2);
        vec3 warmBulge = vec3(0.78, 0.50, 0.28) * coreEnv * coreCloud;
        vec3 amberEdge = vec3(0.42, 0.23, 0.12) * innerEnv * dustAbsorb * smoothstep(0.32, 0.72, w2) * 0.55;
        vec3 roseNebula = vec3(0.48, 0.24, 0.54) * exp(-sq((g.x + 0.10) * 4.2) - sq((g.y + 0.02) * 9.5)) * (0.40 + 0.60 * w3);

        vec3 mwCol = (outerSapphire * 0.72 + milkyHaze * 0.62 + warmBulge * 0.96 + roseNebula * 0.46) * dustMask + amberEdge;
        sky += mwCol * mwBoost * 0.92;
    }

    // Spherical cosine-corrected multi-scale desert starfield avoiding zenith elongation
    if (stBoost > 0.01 && rd.y > 0.01) {
        float hFade = smoothstep(0.01, 0.08, up);
        float galCore = exp(-sq(g.y * 5.2)) * mwBoost;
        float elev = asin(up);
        float cosEl = max(0.22, cos(elev));
        vec2 sph = vec2(az * cosEl, elev);

        // Dense crisp micro-starfield concentrated along the galactic plane
        vec2 stUVM = sph * 210.0 + vec2(4.7, -2.3);
        vec2 cM = floor(stUVM);
        vec2 fM = fract(stUVM) - vec2(0.5);
        float hM = hash21(cM + vec2(91.0, 23.0));
        if (hM > 0.84 - galCore * 0.38) {
            vec2 jM = (vec2(hash21(cM + 1.9), hash21(cM + 7.3)) - 0.5) * 0.70;
            float dM = exp(-dot(fM - jM, fM - jM) * 480.0);
            float bM = 0.28 + 0.72 * hash21(cM + vec2(31.0, 67.0));
            vec3 sColM = mix(vec3(0.76, 0.86, 1.0), vec3(1.0, 0.90, 0.76), hash21(cM + vec2(13.0, 41.0)));
            sky += sColM * dM * bM * stBoost * hFade * (0.38 + 0.85 * galCore);
        }

        // Fine pinpoint stars across full dome
        vec2 stUV0 = sph * 124.0 + vec2(3.1, -1.9);
        vec2 c0 = floor(stUV0);
        vec2 f0 = fract(stUV0) - vec2(0.5);
        float h0 = hash21(c0 + vec2(37.0, 73.0));
        if (h0 > 0.87 - galCore * 0.26) {
            vec2 j0 = (vec2(hash21(c0 + 2.3), hash21(c0 + 6.7)) - 0.5) * 0.70;
            float d0 = exp(-dot(f0 - j0, f0 - j0) * 450.0);
            float b0 = 0.38 + 0.62 * hash21(c0 + vec2(17.0, 41.0));
            vec3 sCol0 = mix(vec3(0.72, 0.84, 1.0), vec3(1.0, 0.88, 0.72), hash21(c0 + vec2(5.0, 29.0)));
            sky += sCol0 * d0 * b0 * stBoost * hFade * (0.55 + 0.85 * galCore);
        }

        // Mid-brightness field stars with subtle twinkle
        vec2 stUV1 = sph * 62.0;
        vec2 c1 = floor(stUV1);
        vec2 f1 = fract(stUV1) - vec2(0.5);
        float h1 = hash21(c1 + vec2(11.0, 29.0));
        if (h1 > 0.89 - galCore * 0.14) {
            vec2 j1 = (vec2(hash21(c1 + 3.7), hash21(c1 + 9.1)) - 0.5) * 0.66;
            float d1 = exp(-dot(f1 - j1, f1 - j1) * 420.0);
            float tw1 = 0.72 + 0.28 * sin(2.0 * t + h1 * 55.0);
            float tintH = hash21(c1 + vec2(51.0, 17.0));
            vec3 sCol1 = mix(vec3(0.72, 0.84, 1.0), vec3(1.0, 0.86, 0.68), tintH);
            sky += sCol1 * d1 * tw1 * stBoost * hFade * 0.92;
        }

        // Prominent round guide stars with spectral tint
        vec2 stUV2 = sph * 28.0 + vec2(7.3, -3.1);
        vec2 c2 = floor(stUV2);
        vec2 f2 = fract(stUV2) - vec2(0.5);
        float h2 = hash21(c2 + vec2(71.0, 13.0));
        if (h2 > 0.946) {
            vec2 j2 = (vec2(hash21(c2 + 5.2), hash21(c2 + 8.6)) - 0.5) * 0.60;
            float d2 = exp(-dot(f2 - j2, f2 - j2) * 340.0);
            float tw2 = 0.76 + 0.24 * cos(t + h2 * 40.0);
            float tintH2 = hash21(c2 + vec2(19.0, 83.0));
            vec3 sCol2 = mix(vec3(0.78, 0.88, 1.0), vec3(1.0, 0.78, 0.52), tintH2);
            sky += sCol2 * d2 * tw2 * stBoost * smoothstep(0.02, 0.11, up) * 1.25;
        }
    }

    return sky;
}

// Trace Sahara sand dune heightfield with Lipschitz-safe step, sky early-out, and bracketed bisection
float traceDunes(vec3 eye, vec3 ray, float maxDist, float zScroll) {
    if (ray.y > 0.24) { return maxDist; }
    float tm = 0.24;
    float lastT = tm;
    for (int i = 0; i < 144; i++) {
        if (tm > maxDist) { break; }
        vec3 p = eye + ray * tm;
        if (p.y > 4.2 && ray.y > 0.0) { return maxDist; }
        float h = duneHeight(p.xz, zScroll);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 6; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= duneHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        float clearance = p.y - h;
        tm += max(0.025, clearance * 0.44 + 0.0065 * tm);
    }
    if (ray.y < 0.008) {
        return min(maxDist - 0.1, max(tm, (0.2 - eye.y) / min(-0.004, ray.y)));
    }
    return maxDist;
}

// Soft analytic horizon shadow cast rightward from the hero dune spine onto the adjacent leeward trough
float evalDuneShadow(vec3 p, vec3 moonDir, float zScroll) {
    float sh = 1.0;
    float st = 0.55;
    for (int i = 0; i < 6; i++) {
        vec3 sp = p + moonDir * st;
        float h = duneHeight(sp.xz, zScroll);
        float diff = sp.y - h;
        sh = min(sh, smoothstep(-0.08, 0.35 + 0.05 * st, diff));
        st += 0.85 + 0.35 * float(i);
    }
    return sh;
}

// Shade crisp wind-rippled Sahara sand under cool silver moonlight and warm galactic sky bounce
vec3 shadeDuneSand(vec3 p, vec3 eye, vec3 ray, float zScroll, vec3 moonDir) {
    float pzLin = p.z + zScroll;
    float ripAmt = sat(ripples);
    float mBoost = 0.45 + 0.85 * sat(moonlight);
    float mwBoost = sat(milkyway);
    float dist = length(p - eye);
    float distAtten = exp(-dist * 0.038);

    float e = 0.045;
    float hL = duneHeight(p.xz - vec2(e, 0.0), zScroll);
    float hR = duneHeight(p.xz + vec2(e, 0.0), zScroll);
    float hD = duneHeight(p.xz - vec2(0.0, e), zScroll);
    float hU = duneHeight(p.xz + vec2(0.0, e), zScroll);
    vec3 nBase = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    // Nonuniform slope-coupled high-frequency wind ripples, trough self-shadowing, and fine sand grain
    float cx = heroCrestX(pzLin);
    float slopeDot = dot(nBase, moonDir);
    float windward = smoothstep(0.04, 0.34, slopeDot);
    float slipFace = 1.0 - smoothstep(-0.32, -0.02, nBase.x);
    float ripMod = 0.62 + 0.52 * noise2Z(vec2(p.x * 0.85, pzLin * 0.625), 20.0);
    float ripWarp = noise2Z(vec2(p.x * 1.45, pzLin * 1.125), 36.0) * 3.8 + noise2Z(vec2(p.x * 3.8, pzLin * 2.75), 88.0) * 1.1;
    // Asymmetric peaked wind-ripple profile coupled to cross-slope angle
    float slopeShear = nBase.x * 5.2;
    float ph1 = p.x * 23.5 + pzLin * (92.0 * TAU / PERIOD_Z) + ripWarp + slopeShear;
    float ph2 = p.x * 41.0 + pzLin * (152.0 * TAU / PERIOD_Z) - ripWarp * 0.7;
    float ripWave = sin(ph1) + 0.34 * sin(2.0 * ph1 + 0.45) + 0.24 * sin(ph2);
    float ripDeriv = cos(ph1) + 0.68 * cos(2.0 * ph1 + 0.45) + 0.42 * cos(ph2);
    float fineGrain = noise2Z(vec2(p.x * 46.0, pzLin * 40.0), 1280.0);
    float microGrain = hash21(floor(vec2(p.x * 165.0 + sin(pzLin * (6.0 * TAU / PERIOD_Z)) * 11.0, wrapMod(pzLin, PERIOD_Z) * 165.0 + cos(p.x * 4.3) * 9.0)));

    float ripMask = windward * ripAmt * ripMod * distAtten;
    float fineFade = exp(-dist * 0.085);
    vec3 n = normalize(nBase + vec3(
        ripDeriv * 0.16 * ripMask + (fineGrain - 0.5) * 0.08 * fineFade,
        0.0,
        ripDeriv * 0.24 * ripMask + (microGrain - 0.5) * 0.05 * fineFade
    ));

    // Ripple trough self-shadowing and windward-leeward mineral contrast
    float troughAO = 1.0 - sat((-ripWave) * 0.18 * ripMask);
    vec3 sandCool = vec3(0.30, 0.29, 0.35);
    vec3 sandWarm = vec3(0.41, 0.31, 0.25);
    vec3 sandBase = mix(sandCool, sandWarm, smoothstep(-3.0, 12.0, p.x - cx) * 0.65);
    sandBase *= troughAO * (0.92 + 0.12 * (fineGrain - 0.5) * fineFade);

    float sh = evalDuneShadow(p, moonDir, zScroll);
    float ndl = sat(dot(n, moonDir));
    float ripSelfSh = smoothstep(-0.35, 0.55, ripWave + 0.35);
    float effLight = ndl * sh * mix(1.0, 0.72 + 0.34 * ripSelfSh, ripMask * 0.75);
    vec3 hVec = normalize(moonDir - ray);
    float crestSpec = pow(sat(dot(n, hVec)), 28.0) * sh * 0.18;
    // Subtle sparse crystalline quartz sand flecks catching silver moonlight
    float sparkle = pow(max(1e-4, microGrain), 30.0) * smoothstep(0.18, 0.58, ndl) * sh * fineFade * 0.24;

    // Deep velvety cobalt-indigo blue shadow depth in leeward slip faces and troughs
    float inShadow = 1.0 - sat(effLight * 2.2);
    vec3 deepShadowBlue = vec3(0.014, 0.028, 0.068);
    vec3 skyBounce = mix(deepShadowBlue, vec3(0.056, 0.074, 0.122), sat(n.y * 0.5 + 0.5));
    vec3 shadowTint = mix(skyBounce, deepShadowBlue * 0.85, slipFace * 0.45 * inShadow);
    vec3 mwFill = vec3(0.048, 0.042, 0.040) * mwBoost * sat(n.y * 0.6 + 0.4) * (0.55 + 0.45 * (1.0 - inShadow));
    vec3 moonLit = vec3(0.96, 0.97, 1.08) * effLight * mBoost * 0.94;
    return sandBase * (shadowTint + mwFill + moonLit) + vec3(0.86, 0.90, 1.0) * (crestSpec + sparkle) * mBoost;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = time * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 2.2 + 0.20 * sin(t);
    float spineX = heroCrestX(zScroll + 2.5);
    float baseH = duneHeight(vec2(spineX - 1.2 + swayX, 0.0), zScroll);
    vec3 eye = vec3(spineX - 1.2 + swayX, baseH + 1.48 + (sat(altitude) - 0.5) * 1.15 + 0.04 * cos(2.0 * t), 0.0);
    vec3 lookAt = vec3(heroCrestX(zScroll + 14.0) + swayX * 0.25, baseH + 2.45 + (sat(altitude) - 0.5) * 0.35, 16.0);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.78 + right * uv.x + up * uv.y);

    // Low crescent moon off to the upper-left carving dramatic knife-edge light/shadow contrast
    vec3 moonDir = normalize(vec3(-0.76, 0.32, 0.56));

    float maxDist = 116.0;
    vec3 skyCol = evalStarlightSky(ray, t);
    vec3 col = skyCol;
    float bestT = maxDist;

    float dT = traceDunes(eye, ray, maxDist, zScroll);
    if (dT < maxDist) {
        bestT = dT;
        col = shadeDuneSand(eye + ray * dT, eye, ray, zScroll, moonDir);
    }

    // Crisp dry desert night haze dissolving distant dune horizons seamlessly into airglow sky
    if (bestT < maxDist) {
        float fog = 1.0 - exp(-max(0.0, bestT - 16.0) * 0.015);
        float farDissolve = smoothstep(54.0, 110.0, bestT);
        vec3 targetCol = mix(vec3(0.032, 0.044, 0.052), skyCol, sat(0.45 + 0.55 * farDissolve));
        col = mix(col, targetCol, sat(max(fog * 0.58, farDissolve)));
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

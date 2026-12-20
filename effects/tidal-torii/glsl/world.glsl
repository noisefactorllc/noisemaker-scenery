#version 300 es
precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float tide;
uniform float dusk;
uniform float lanterns;
uniform float mist;
uniform float ripple;
uniform float weathering;
uniform float drift;

out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float BAY_Z = 5.4;
const float TORO_Z = 2.7;
const float PERIOD_Z = 10.8;

float sat(float x) { return clamp(x, 0.0, 1.0); }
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
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm4(vec2 p) {
    float s = 0.0;
    float a = 0.5;
    mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
    for (int i = 0; i < 4; i++) {
        s += a * noise2(p);
        p = rot * p * 2.03 + vec2(17.3, 11.7);
        a *= 0.5;
    }
    return s;
}

float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

float sdCylY(vec3 p, float r, float h) {
    vec2 d = abs(vec2(length(p.xz), p.y)) - vec2(r, h);
    return min(max(d.x, d.y), 0.0) + length(max(d, vec2(0.0)));
}

// Fast analytic twilight gradient (zero fbm calls -> used for fog, env specular & horizon merge!)
vec3 evalHazeCol(vec3 rd) {
    float dsk = sat(dusk);
    float h = sat(rd.y);
    float sunX = sat(0.45 + 0.62 * rd.x);
    vec3 zenith = mix(vec3(0.055, 0.075, 0.20), vec3(0.085, 0.095, 0.24), dsk);
    vec3 midLeft = mix(vec3(0.15, 0.14, 0.30), vec3(0.22, 0.16, 0.34), dsk);
    vec3 midRight = mix(vec3(0.42, 0.28, 0.34), vec3(0.62, 0.36, 0.32), dsk);
    vec3 horizLeft = mix(vec3(0.28, 0.22, 0.34), vec3(0.42, 0.27, 0.38), dsk);
    vec3 horizRight = mix(vec3(0.56, 0.36, 0.28), vec3(0.76, 0.45, 0.29), dsk);

    vec3 horiz = mix(horizLeft, horizRight, smoothstep(0.10, 0.90, sunX));
    vec3 mid = mix(midLeft, midRight, smoothstep(0.15, 0.94, sunX));
    vec3 col = mix(horiz, mid, smoothstep(0.01, 0.24, h));
    col = mix(col, zenith, smoothstep(0.18, 0.72, h));
    return col;
}

// Full twilight sky with streaked rose-violet dusk clouds & layered Seto Inland Sea mountain headlands
vec3 evalSky(vec3 rd, float t) {
    float dsk = sat(dusk);
    float sunX = sat(0.45 + 0.62 * rd.x);
    vec3 col = evalHazeCol(rd);

    // Warm apricot sunset afterglow strictly on the RIGHT horizon (matching reference!)
    vec3 sunDir = normalize(vec3(0.66, 0.08, 0.74));
    float sDot = sat(dot(rd, sunDir));
    col += mix(vec3(0.18, 0.10, 0.06), vec3(0.32, 0.16, 0.08), dsk) * pow(sDot, 5.0);

    // Delicate backlit twilight clouds (strictly seamless in t)
    if (rd.y > 0.005) {
        vec2 cUV = rd.xz / (rd.y + 0.19);
        vec2 driftC = vec2(0.08 * sin(t), 0.05 * cos(t));
        float w1 = fbm4(cUV * vec2(0.44, 1.45) + vec2(2.7, -1.5) + driftC);
        float w2 = noise2(cUV * vec2(1.15, 2.85) + vec2(w1 * 1.5, -w1 * 0.7));
        float cloud = smoothstep(0.40, 0.76, w1 * 0.68 + w2 * 0.32);
        cloud *= smoothstep(0.01, 0.10, rd.y) * (1.0 - smoothstep(0.45, 0.86, rd.y));
        vec3 cloudLit = mix(vec3(0.32, 0.20, 0.32), vec3(0.84, 0.46, 0.32), smoothstep(0.15, 0.88, sunX));
        vec3 cloudShade = mix(vec3(0.10, 0.10, 0.21), vec3(0.24, 0.15, 0.24), smoothstep(0.20, 0.90, sunX));
        vec3 cCol = mix(cloudShade, cloudLit, smoothstep(0.30, 0.76, w2));
        col = mix(col, cCol, cloud * 0.64);
    }

    // Layered dark indigo-violet Seto Inland Sea island headlands framing the horizon
    float az = atan(rd.x, max(rd.z, 0.001));
    float elev = rd.y;
    if (elev > -0.004 && elev < 0.14) {
        float ridgeFar = (0.022 + 0.016 * sin(az * 5.2 + 0.8) + 0.009 * sin(az * 11.4 - 1.2)) * smoothstep(0.02, 0.32, abs(az));
        float ridgeMid = (0.048 + 0.026 * sin(az * 4.1 - 0.5) + 0.014 * cos(az * 9.5 + 2.0)) * smoothstep(0.14, 0.46, abs(az));
        float ridgeNear = (0.074 + 0.028 * sin(az * 3.4 + 1.4) + 0.012 * noise2(vec2(az * 18.0, 8.2))) * smoothstep(0.32, 0.62, abs(az));

        float mFar = 1.0 - smoothstep(ridgeFar - 0.003, ridgeFar + 0.003, elev);
        float mMid = 1.0 - smoothstep(ridgeMid - 0.003, ridgeMid + 0.003, elev);
        float mNear = 1.0 - smoothstep(ridgeNear - 0.0025, ridgeNear + 0.0025, elev);
        vec3 farCol = mix(vec3(0.12, 0.12, 0.21), vec3(0.24, 0.17, 0.23), smoothstep(0.15, 0.90, sunX));
        vec3 midCol = mix(vec3(0.065, 0.08, 0.14), vec3(0.15, 0.12, 0.16), smoothstep(0.15, 0.90, sunX));
        vec3 nearCol = mix(vec3(0.032, 0.048, 0.075), vec3(0.085, 0.078, 0.10), smoothstep(0.15, 0.90, sunX));
        float pineTex = 0.80 + 0.34 * noise2(vec2(az * 95.0, elev * 180.0));
        col = mix(col, farCol, mFar * 0.84);
        col = mix(col, midCol, mMid * 0.92);
        col = mix(col, nearCol * pineTex, mNear * 0.98);
    }
    return col;
}

// ---------- Myojin Torii Gate SDF ----------
vec2 mapTorii(vec3 q, float bayMod) {
    float ax = abs(q.x);

    float hFrac = sat(q.y / 4.72);
    float pilX = mix(1.94, 1.78, hFrac);
    float pilR = mix(0.255, 0.212, hFrac);
    float dPil = sdCylY(vec3(ax - pilX, q.y - 2.34, q.z), pilR, 2.40);
    float dCollar = sdCylY(vec3(ax - 1.78, q.y - 4.56, q.z), 0.258, 0.075);
    dPil = min(dPil, dCollar);

    float nemBump = 0.018 * (sin(atan(q.z, ax - 1.94) * 7.0 + bayMod * 3.1) * cos(q.y * 19.0));
    float dNem = sdCylY(vec3(ax - 1.94, q.y - 0.16, q.z), 0.300 + 0.022 * (1.0 - sat(q.y * 2.1)) + nemBump, 0.44);

    float dNuki = sdBox(vec3(ax, q.y - 3.74, q.z), vec3(2.96, 0.145, 0.105));
    float dWedge = sdBox(vec3(abs(ax - 1.815) - 0.25, q.y - 3.74, q.z), vec3(0.065, 0.185, 0.125));

    float dStrut = sdBox(vec3(ax, q.y - 4.22, q.z), vec3(0.115, 0.42, 0.095));
    float dPlaqueFrame = sdBox(vec3(ax, q.y - 4.24, q.z), vec3(0.24, 0.32, 0.128));
    float dPlaqueFace = sdBox(vec3(ax, q.y - 4.24, abs(q.z) - 0.122), vec3(0.17, 0.25, 0.018));

    float curve = 0.044 * pow(max(0.0, ax - 0.65), 2.10);
    float tipSlopeShim = max(0.0, (q.y - 4.70 - curve) * 0.42);
    float tipSlopeKas  = max(0.0, (q.y - 4.92 - curve) * 0.55);

    float dShim = sdBox(vec3(ax, q.y - (4.70 + curve), q.z), vec3(3.38 + tipSlopeShim, 0.155, 0.185));
    float kasHalfW = 3.68 + tipSlopeKas;
    float dKas = sdBox(vec3(ax, q.y - (4.94 + curve), q.z), vec3(kasHalfW, 0.125, 0.265));
    float dKasRim = sdBox(vec3(ax, q.y - (5.05 + curve), q.z), vec3(kasHalfW + 0.06, 0.042, 0.295));
    dKas = min(dKas, dKasRim);

    float dRed = min(min(dPil, dNuki), min(dStrut, dShim));
    float dBlack = min(min(dKas, dWedge), dPlaqueFrame);

    vec2 res = vec2(dRed, 1.0);
    if (dBlack < res.x) { res = vec2(dBlack, 2.0); }
    if (dNem < res.x)   { res = vec2(dNem, 3.0); }
    if (dPlaqueFace < res.x) { res = vec2(dPlaqueFace, 4.0); }
    return res;
}

// ---------- Carved Granite Toro Stone Lantern SDF ----------
vec2 mapToro(vec3 q) {
    float dBase0 = sdBox(q - vec3(0.0, 0.09, 0.0), vec3(0.46, 0.09, 0.46)) - 0.015;
    float dBase1 = sdBox(q - vec3(0.0, 0.24, 0.0), vec3(0.36, 0.08, 0.36)) - 0.012;

    float sy = sat((q.y - 0.30) / 0.82);
    float sRad = mix(0.24, 0.165, sin(sy * PI)) + 0.03 * (1.0 - sy);
    float dShaft = sdCylY(q - vec3(0.0, 0.71, 0.0), sRad, 0.43);

    float cy = sat((q.y - 1.10) / 0.24);
    float cHalf = mix(0.22, 0.36, cy);
    float dChudai = sdBox(q - vec3(0.0, 1.22, 0.0), vec3(cHalf, 0.115, cHalf)) - 0.018;

    vec3 qf = q - vec3(0.0, 1.54, 0.0);
    float dCore = sdBox(qf, vec3(0.205, 0.195, 0.205));
    vec3 qc = vec3(abs(qf.x) - 0.22, qf.y, abs(qf.z) - 0.22);
    float dPosts = sdBox(qc, vec3(0.042, 0.215, 0.042));
    float dLatH = sdBox(vec3(qf.x, abs(qf.y) - 0.065, qf.z), vec3(0.222, 0.014, 0.222));
    float dLatV1 = sdBox(vec3(qf.x, qf.y, qf.z), vec3(0.015, 0.20, 0.222));
    float dLatV2 = sdBox(vec3(qf.x, qf.y, qf.z), vec3(0.222, 0.20, 0.015));
    float dLattice = min(dLatH, min(dLatV1, dLatV2));

    vec3 qr = q - vec3(0.0, 1.88, 0.0);
    float rh = clamp(qr.y, -0.16, 0.20);
    float rFrac = sat((rh + 0.16) / 0.36);
    float eaveCurl = 0.075 * pow(max(abs(qr.x), abs(qr.z)), 2.0);
    float roofHalf = mix(0.56, 0.15, pow(rFrac, 0.78));
    float dRoof = sdBox(vec3(qr.x, qr.y - eaveCurl, qr.z), vec3(roofHalf, 0.16, roofHalf)) - 0.022;
    float dEave = sdBox(q - vec3(0.0, 1.75, 0.0), vec3(0.32, 0.04, 0.32));

    float dFinBase = sdCylY(q - vec3(0.0, 2.07, 0.0), 0.125, 0.045);
    float dHoju = length((q - vec3(0.0, 2.20, 0.0)) * vec3(1.15, 0.78, 1.15)) - 0.11;

    float dStone = min(min(dBase0, dBase1), min(dShaft, dChudai));
    dStone = min(dStone, min(min(dPosts, dEave), min(dRoof, min(dFinBase, dHoju))));

    vec2 res = vec2(dStone, 1.0);
    if (dCore < res.x)    { res = vec2(dCore, 2.0); }
    if (dLattice < res.x) { res = vec2(dLattice, 3.0); }
    return res;
}

// ---------- Craggy Angular Volcanic Basalt Boulder Causeway Dikes ----------
float dikeHeight(vec2 xz) {
    float ax = abs(xz.x);
    float ridge = smoothstep(3.45, 4.30, ax) * (1.0 - smoothstep(5.95, 7.15, ax));
    if (ridge <= 0.001) { return -0.35; }
    float angZ = xz.y * (TAU / PERIOD_Z);
    // Sharp angular ridged basalt blocks instead of smooth sine hills!
    float r1 = 1.0 - abs(sin(angZ * 5.0 + ax * 2.4));
    float r2 = 1.0 - abs(cos(angZ * 9.0 - ax * 3.8 + r1 * 1.1));
    float r3 = 1.0 - abs(sin(angZ * 17.0 + ax * 6.2));
    float crag = 0.22 * r1 * r1 + 0.12 * r2 - 0.06 * r3;
    float localZ = abs(wrapMod(xz.y, TORO_Z) - 0.5 * TORO_Z);
    float padMask = 1.0 - smoothstep(0.45, 0.88, length(vec2(ax - 4.78, localZ)));
    float rawH = -0.18 + ridge * (0.42 + crag);
    return mix(rawH, 0.45, padMask * 0.88);
}

vec3 evalLanternLight(vec3 p, vec3 n, float zScroll, float t) {
    float lBoost = 0.24 + 1.20 * sat(lanterns);
    float pz = p.z + zScroll;
    float idx = floor(pz / TORO_Z);
    vec3 acc = vec3(0.0);
    for (int di = -1; di <= 1; di++) {
        float k = idx + float(di);
        float lz = (k + 0.5) * TORO_Z - zScroll;
        float kMod = wrapMod(k, 4.0);
        float side = (p.x >= 0.0) ? 1.0 : -1.0;
        vec3 lp = vec3(side * 4.78, 1.98, lz);
        vec3 toL = lp - p;
        float d2 = dot(toL, toL);
        float invD = inversesqrt(max(d2, 0.02));
        float ndl = max(dot(n, toL * invD), 0.14);
        float flick = 0.93 + 0.07 * sin(2.0 * t + kMod * 1.9 + side * 1.3);
        float att = 1.0 / (1.0 + 0.24 * d2);
        acc += vec3(1.65, 0.84, 0.24) * (ndl * att * lBoost * flick);
    }
    return acc;
}

// ---------- Fast Analytic Z-Bay Trace for Myojin Torii Gates ----------
bool traceToriiBays(vec3 eye, vec3 ray, float tMax, float zScroll, float t, bool isRefl, out float outT, out vec3 outN, out vec3 outCol) {
    outT = tMax;
    outN = vec3(0.0, 0.0, -1.0);
    outCol = vec3(0.0);
    if (ray.z < 0.02) { return false; }

    float pzStart = max(0.0, eye.z) + zScroll;
    float b0 = floor((pzStart - 0.5) / BAY_Z);
    int maxBays = isRefl ? 5 : 8;
    int maxSteps = isRefl ? 14 : 20;
    bool hitAny = false;
    vec3 sunDir = normalize(vec3(0.66, 0.12, 0.74));
    float wth = sat(weathering);
    float dsk = sat(dusk);

    for (int bk = 0; bk < 8; bk++) {
        if (bk >= maxBays) { break; }
        float bIdx = b0 + float(bk);
        float bayZ = (bIdx + 0.5) * BAY_Z - zScroll;
        float tEnter = max(0.15, (bayZ - 0.40 - eye.z) / ray.z);
        float tExit  = min(outT, (bayZ + 0.40 - eye.z) / ray.z);
        if (tEnter >= tExit) { continue; }

        vec3 pMid = eye + ray * (0.5 * (tEnter + tExit));
        if (abs(pMid.x) > 4.25 || pMid.y > 5.85 || pMid.y < -0.55) { continue; }

        float bMod = wrapMod(bIdx, 2.0);
        float tm = tEnter;
        for (int s = 0; s < 20; s++) {
            if (s >= maxSteps || tm >= tExit) { break; }
            vec3 p = eye + ray * tm;
            vec3 q = vec3(p.x, p.y, p.z - bayZ);
            vec2 res = mapTorii(q, bMod);
            if (res.x < 0.008) {
                outT = tm;
                hitAny = true;
                float e = 0.005;
                vec3 k1 = vec3(1.0, -1.0, -1.0);
                vec3 k2 = vec3(-1.0, -1.0, 1.0);
                vec3 k3 = vec3(-1.0, 1.0, -1.0);
                vec3 k4 = vec3(1.0, 1.0, 1.0);
                vec3 n = normalize(
                    k1 * mapTorii(q + k1 * e, bMod).x + k2 * mapTorii(q + k2 * e, bMod).x +
                    k3 * mapTorii(q + k3 * e, bMod).x + k4 * mapTorii(q + k4 * e, bMod).x
                );

                float grain = fbm4(vec2(q.x * 11.5 + bMod * 4.1, q.y * 1.4 + q.z * 3.0));
                float peel = smoothstep(0.54, 0.84, noise2(vec2(q.x * 9.5 + q.z * 5.2, q.y * 3.2 + bMod * 7.0)));
                float wetRim = 1.0 - smoothstep(0.08, 0.80, q.y);
                float jointShade = 1.0 - 0.36 * smoothstep(3.45, 3.80, q.y) * (1.0 - smoothstep(3.80, 4.02, q.y));
                jointShade *= 1.0 - 0.32 * smoothstep(4.42, 4.74, q.y) * (1.0 - smoothstep(4.74, 4.92, q.y));

                vec3 albedo = vec3(0.46, 0.078, 0.036);
                float rough = 0.42;
                if (res.y < 1.5) {
                    vec3 freshRed = vec3(0.54, 0.088, 0.038);
                    vec3 agedTimber = vec3(0.18, 0.055, 0.030);
                    albedo = mix(freshRed * (0.84 + 0.24 * grain), agedTimber, peel * (0.14 + 0.42 * wth));
                    albedo = mix(albedo, vec3(0.06, 0.025, 0.016), wetRim * 0.70);
                    albedo *= jointShade;
                    rough = mix(0.45, 0.18, wetRim);
                } else if (res.y < 2.5) {
                    albedo = mix(vec3(0.028, 0.030, 0.038), vec3(0.075, 0.072, 0.082), grain);
                    rough = 0.30;
                } else if (res.y < 3.5) {
                    float barn = fbm4(vec2(atan(q.z, abs(q.x) - 1.94) * 9.0, q.y * 16.0 + bMod * 3.0));
                    albedo = mix(vec3(0.018, 0.020, 0.024), vec3(0.11, 0.115, 0.078), smoothstep(0.44, 0.76, barn) * (0.45 + 0.55 * wth));
                    albedo = mix(albedo, vec3(0.025, 0.065, 0.022), smoothstep(0.55, 0.85, grain) * wetRim * 0.75);
                    rough = 0.22;
                } else {
                    float stroke = smoothstep(0.62, 0.86, noise2(vec2(q.x * 26.0, q.y * 12.0)));
                    float centerMask = (1.0 - smoothstep(0.03, 0.11, abs(q.x))) * (1.0 - smoothstep(0.04, 0.19, abs(q.y - 4.24)));
                    albedo = mix(vec3(0.022, 0.018, 0.016), vec3(0.58, 0.40, 0.14), stroke * centerMask);
                    rough = 0.28;
                }

                float ndl = sat(dot(n, sunDir));
                vec3 sunCol = mix(vec3(0.72, 0.40, 0.26), vec3(1.06, 0.56, 0.30), dsk);
                vec3 skyAmb = mix(vec3(0.10, 0.12, 0.24), vec3(0.32, 0.20, 0.26), sat(n.x * 0.5 + 0.5)) * (0.42 + 0.58 * sat(n.y * 0.5 + 0.5));
                vec3 waterBounce = mix(vec3(0.18, 0.14, 0.18), vec3(0.38, 0.24, 0.18), dsk) * sat(-n.y * 0.65 + 0.35) * (0.38 + 0.62 * exp(-q.y * 0.45));
                vec3 lanLit = evalLanternLight(p, n, zScroll, t) * 0.40;

                vec3 hVec = normalize(sunDir - ray);
                float spec = pow(sat(dot(n, hVec)), mix(28.0, 10.0, rough)) * (0.32 - 0.20 * rough);
                float fres = pow(1.0 - sat(dot(n, -ray)), 4.0) * 0.20;
                vec3 envSpec = evalHazeCol(reflect(ray, n)) * fres * (1.0 - rough * 0.6);

                outN = n;
                outCol = albedo * (skyAmb + sunCol * ndl * 0.88 + waterBounce + lanLit) + sunCol * spec + envSpec;
                break;
            }
            tm += max(0.016, res.x * 0.90);
        }
        if (hitAny) { break; }
    }
    return hitAny;
}

// ---------- Fast Analytic Z-Bay Trace for Carved Stone Toro Lanterns ----------
bool traceToroBays(vec3 eye, vec3 ray, float tMax, float zScroll, float t, bool isRefl, out float outT, out vec3 outN, out vec3 outCol) {
    outT = tMax;
    outN = vec3(0.0, 0.0, -1.0);
    outCol = vec3(0.0);
    if (ray.z < 0.02 || (abs(eye.x) < 3.0 && abs(ray.x) < 0.13)) { return false; }

    float pzStart = max(0.0, eye.z) + zScroll;
    float k0 = floor((pzStart - 0.65) / TORO_Z);
    int maxBays = isRefl ? 6 : 10;
    int maxSteps = isRefl ? 12 : 18;
    bool hitAny = false;
    vec3 sunDir = normalize(vec3(0.66, 0.12, 0.74));
    float dsk = sat(dusk);
    float lBoost = 0.28 + 1.22 * sat(lanterns);

    for (int kk = 0; kk < 10; kk++) {
        if (kk >= maxBays) { break; }
        float kIdx = k0 + float(kk);
        float bayZ = (kIdx + 0.5) * TORO_Z - zScroll;
        float tEnter = max(0.15, (bayZ - 0.65 - eye.z) / ray.z);
        float tExit  = min(outT, (bayZ + 0.65 - eye.z) / ray.z);
        if (tEnter >= tExit) { continue; }

        vec3 pMid = eye + ray * (0.5 * (tEnter + tExit));
        float side = (pMid.x >= 0.0) ? 1.0 : -1.0;
        if (abs(abs(pMid.x) - 4.78) > 0.76 || pMid.y < 0.36 || pMid.y > 2.86) { continue; }

        float kMod = wrapMod(kIdx, 4.0);
        float tm = tEnter;
        for (int s = 0; s < 18; s++) {
            if (s >= maxSteps || tm >= tExit) { break; }
            vec3 p = eye + ray * tm;
            vec3 q = p - vec3(side * 4.78, 0.44, bayZ);
            vec2 res = mapToro(q);
            if (res.x < 0.008) {
                outT = tm;
                hitAny = true;
                if (res.y > 1.5 && res.y < 2.5) {
                    float flick = 0.93 + 0.07 * sin(2.0 * t + kMod * 1.9 + side * 1.3);
                    float coreGlow = 1.0 - smoothstep(0.04, 0.24, length(q.xy - vec2(0.0, 1.52)));
                    outN = normalize(q - vec3(0.0, 1.54, 0.0));
                    outCol = mix(vec3(1.85, 0.88, 0.20), vec3(3.30, 2.15, 0.82), coreGlow) * lBoost * flick;
                } else {
                    float e = 0.005;
                    vec3 k1 = vec3(1.0, -1.0, -1.0);
                    vec3 k2 = vec3(-1.0, -1.0, 1.0);
                    vec3 k3 = vec3(-1.0, 1.0, -1.0);
                    vec3 k4 = vec3(1.0, 1.0, 1.0);
                    vec3 n = normalize(
                        k1 * mapToro(q + k1 * e).x + k2 * mapToro(q + k2 * e).x +
                        k3 * mapToro(q + k3 * e).x + k4 * mapToro(q + k4 * e).x
                    );
                    if (res.y > 2.5) {
                        outN = n;
                        outCol = vec3(0.032, 0.020, 0.012) + vec3(0.24, 0.11, 0.025) * lBoost * 0.25;
                    } else {
                        float gran = fbm4(vec2(atan(q.z, q.x) * 4.2 + kMod * 3.0, q.y * 8.5));
                        float pit = noise2(vec2(atan(q.z, q.x) * 16.0, q.y * 24.0));
                        float moss = smoothstep(0.35, 0.78, n.y) * smoothstep(0.45, 0.75, gran) * (0.35 + 0.65 * sat(weathering));
                        vec3 stone = mix(vec3(0.09, 0.095, 0.105), vec3(0.24, 0.23, 0.225), gran) * (0.74 + 0.44 * pit);
                        stone = mix(stone, vec3(0.055, 0.105, 0.042), moss * 0.78);

                        float inBox = 1.0 - smoothstep(0.18, 0.48, length(q - vec3(0.0, 1.54, 0.0)));
                        float flick = 0.93 + 0.07 * sin(2.0 * t + kMod * 1.9 + side * 1.3);
                        float ndl = sat(dot(n, sunDir));
                        vec3 sunCol = mix(vec3(0.68, 0.40, 0.26), vec3(0.98, 0.54, 0.30), dsk);
                        vec3 skyAmb = mix(vec3(0.11, 0.13, 0.25), vec3(0.30, 0.20, 0.26), sat(n.x * 0.5 + 0.5)) * (0.42 + 0.58 * sat(n.y * 0.5 + 0.5));
                        vec3 innerWarm = vec3(2.2, 1.12, 0.30) * inBox * lBoost * flick * (0.35 + 0.65 * sat(-n.y + 0.5));
                        outN = n;
                        outCol = stone * (skyAmb + sunCol * ndl * 0.72 + innerWarm);
                    }
                }
                break;
            }
            tm += max(0.014, res.x * 0.90);
        }
        if (hitAny) { break; }
    }
    return hitAny;
}

// ---------- Fast Craggy Volcanic Basalt Rock Dikes ----------
bool traceDikes(vec3 eye, vec3 ray, float tMax, float zScroll, float t, bool isRefl, out float outT, out vec3 outN, out vec3 outCol) {
    outT = tMax;
    outN = vec3(0.0, 1.0, 0.0);
    outCol = vec3(0.0);
    if (ray.z < 0.02 || (abs(eye.x) < 3.0 && abs(ray.x) < 0.11)) { return false; }

    float tA = 0.25;
    float tB = min(tMax, isRefl ? 18.0 : 32.0);
    if (abs(ray.y) > 0.0001) {
        float ty0 = (-0.18 - eye.y) / ray.y;
        float ty1 = (0.72 - eye.y) / ray.y;
        tA = max(tA, min(ty0, ty1));
        tB = min(tB, max(ty0, ty1));
    } else if (eye.y < -0.18 || eye.y > 0.72) {
        return false;
    }
    if (tA >= tB) { return false; }

    float tm = tA;
    int maxSteps = isRefl ? 10 : 18;
    bool hitAny = false;
    for (int i = 0; i < 18; i++) {
        if (i >= maxSteps || tm >= tB) { break; }
        vec3 p = eye + ray * tm;
        float ax = abs(p.x);
        if (ax < 3.35 || ax > 7.20) {
            tm += 0.42;
            continue;
        }
        float h = dikeHeight(vec2(p.x, p.z + zScroll));
        float d = p.y - h;
        if (d < 0.020) {
            tm -= max(0.0, 0.020 - d) * 0.5;
            p = eye + ray * tm;
            float e = 0.035;
            vec2 wp = vec2(p.x, p.z + zScroll);
            float hx = dikeHeight(wp + vec2(e, 0.0)) - dikeHeight(wp - vec2(e, 0.0));
            float hz = dikeHeight(wp + vec2(0.0, e)) - dikeHeight(wp - vec2(0.0, e));
            vec3 n = normalize(vec3(-hx, 2.0 * e, -hz));

            float azD = wp.y * (TAU / PERIOD_Z);
            vec2 wpPer = vec2(wp.x * 2.4 + 2.6 * cos(azD), 2.6 * sin(azD) + wp.x * 0.7);
            float crag = fbm4(wpPer);
            float grit = noise2(wpPer * 4.5);
            n = normalize(n + vec3((grit - 0.5) * 0.42, 0.0, (crag - 0.5) * 0.42));

            float wet = 1.0 - smoothstep(0.02, 0.28, p.y);
            float moss = smoothstep(0.48, 0.84, n.y) * smoothstep(0.44, 0.76, crag) * smoothstep(0.10, 0.36, p.y);
            // Dark wet charcoal volcanic basalt with olive moss caps
            vec3 rock = mix(vec3(0.016, 0.019, 0.024), vec3(0.068, 0.066, 0.072), crag) * (0.65 + 0.55 * grit);
            rock = mix(rock, vec3(0.024, 0.062, 0.018), moss * (0.45 + 0.55 * sat(weathering)));
            rock *= mix(1.0, 0.48, wet);

            vec3 sunDir = normalize(vec3(0.66, 0.12, 0.74));
            float ndl = sat(dot(n, sunDir));
            vec3 sunCol = mix(vec3(0.68, 0.40, 0.26), vec3(0.98, 0.54, 0.30), sat(dusk));
            vec3 skyAmb = vec3(0.11, 0.12, 0.20) * (0.42 + 0.58 * sat(n.y));
            vec3 lanLit = evalLanternLight(p, n, zScroll, t) * 0.72;
            vec3 refl = reflect(ray, n);
            float wetSpec = pow(sat(dot(refl, sunDir)), 20.0) * (0.14 + 0.44 * wet);
            vec3 envWet = evalHazeCol(refl) * pow(1.0 - sat(dot(n, -ray)), 4.0) * (0.08 + 0.26 * wet);

            outT = tm;
            outN = n;
            outCol = rock * (skyAmb + sunCol * ndl * 0.62 + lanLit) + sunCol * wetSpec + envWet;
            hitAny = true;
            break;
        }
        tm += max(0.075, d * 0.68);
    }
    return hitAny;
}

vec3 traceWorld(vec3 eye, vec3 ray, float zScroll, float t, bool isRefl, out float hitDist) {
    float bestT = 90.0;
    vec3 col = evalSky(ray, t);
    vec3 tmpN;
    vec3 tmpCol;
    float tmpT;

    if (traceToriiBays(eye, ray, bestT, zScroll, t, isRefl, tmpT, tmpN, tmpCol)) {
        bestT = tmpT;
        col = tmpCol;
    }
    if (traceToroBays(eye, ray, bestT, zScroll, t, isRefl, tmpT, tmpN, tmpCol)) {
        bestT = tmpT;
        col = tmpCol;
    }
    if (traceDikes(eye, ray, bestT, zScroll, t, isRefl, tmpT, tmpN, tmpCol)) {
        bestT = tmpT;
        col = tmpCol;
    }

    hitDist = bestT;
    if (bestT < 89.0) {
        vec3 pHit = eye + ray * bestT;
        vec3 hazeCol = evalHazeCol(normalize(vec3(ray.x, max(ray.y, 0.03), ray.z)));
        float distFog = 1.0 - exp(-bestT * mix(0.010, 0.022, sat(mist)));
        col = mix(col, hazeCol, distFog * 0.62);

        if (!isRefl) {
            float lowY = 1.0 - smoothstep(0.05, 1.25, max(0.0, pHit.y));
            float dikeBand = smoothstep(2.2, 4.4, abs(pHit.x)) * (1.0 - smoothstep(5.4, 7.6, abs(pHit.x)));
            float farCorridor = smoothstep(14.0, 34.0, bestT) * (1.0 - smoothstep(1.6, 3.6, abs(pHit.x)));
            float azM = (pHit.z + zScroll) * (TAU / PERIOD_Z);
            float mTex = noise2(vec2(pHit.x * 0.55 + 0.65 * cos(azM) + 0.15 * sin(t), 0.65 * sin(azM) + 0.12 * cos(t)));
            float mistAmt = lowY * max(dikeBand * 0.34, farCorridor * 0.55) * smoothstep(0.28, 0.82, mTex) * sat(mist);
            vec3 mistCol = mix(vec3(0.28, 0.25, 0.34), vec3(0.56, 0.40, 0.36), sat(0.45 + 0.55 * ray.x));
            col = mix(col, mistCol, sat(mistAmt));
        }
    }
    return col;
}

vec3 evalWaterNormal(vec2 wp, float zScroll, float t) {
    float rAmp = (0.0045 + 0.0125 * sat(ripple)) * (0.78 + 0.44 * sat(tide));
    float kz1 = TAU / PERIOD_Z;
    float p1 = wp.x * 1.4 + wp.y * (kz1 * 6.0) - t * 1.0;
    float p2 = wp.x * -2.2 + wp.y * (kz1 * 11.0) + t * 2.0;
    float p3 = wp.x * 3.6 + wp.y * (kz1 * 19.0) - t * 2.0;
    float p4 = wp.x * -5.4 + wp.y * (kz1 * 30.0) + t * 3.0;

    float gx = rAmp * (
        0.55 * 1.4 * cos(p1) +
        0.38 * -2.2 * cos(p2) +
        0.24 * 3.6 * cos(p3) +
        0.14 * -5.4 * cos(p4)
    );
    float gz = rAmp * (
        0.55 * (kz1 * 6.0) * cos(p1) +
        0.38 * (kz1 * 11.0) * cos(p2) +
        0.24 * (kz1 * 19.0) * cos(p3) +
        0.14 * (kz1 * 30.0) * cos(p4)
    );

    float localZ = wrapMod(wp.y, BAY_Z) - 0.5 * BAY_Z;
    vec2 dPil = vec2(abs(wp.x) - 1.94, localZ);
    float rPil = length(dPil);
    if (rPil > 0.24 && rPil < 1.80) {
        float ringEnv = (1.0 - smoothstep(0.28, 1.80, rPil)) * smoothstep(0.24, 0.34, rPil);
        float ringSlope = cos(rPil * 18.0 - t * 2.0) * ringEnv * (0.012 + 0.016 * sat(tide));
        vec2 dir = dPil / max(rPil, 0.001);
        gx += sign(wp.x) * dir.x * ringSlope;
        gz += dir.y * ringSlope;
    }

    return normalize(vec3(-gx, 1.0, -gz));
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (gl_FragCoord.xy - 0.5 * res) / min(res.y, res.x * 1.24);
    float t = time * TAU;

    float zScroll = travel * PERIOD_Z;
    float waterY = -0.04 + 0.10 * sat(tide);

    // Camera framed cleanly back from the foreground gate so its curved black kasagi cap sits inside the top third!
    float dr = sat(drift) - 0.5;
    vec3 eye = vec3(
        0.24 * dr,
        1.72 + 0.08 * sin(t) + 0.05 * sat(tide),
        -4.15
    );
    vec3 lookAt = vec3(
        -0.06 * dr,
        1.92 + 0.04 * cos(t),
        14.0
    );
    vec3 fwd = normalize(lookAt - eye);
    // Right-handed camera basis: +right = +X (screen right), +up = +Y (screen up) -> warm sunset sits cleanly on RIGHT!
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    float fov = 0.96;
    vec3 ray = normalize(fwd * fov + right * uv.x + up * uv.y);

    float worldT;
    vec3 worldCol = traceWorld(eye, ray, zScroll, t, false, worldT);

    vec3 finalCol = worldCol;
    if (ray.y < -0.001) {
        float tWater = (waterY - eye.y) / ray.y;
        if (tWater > 0.15 && tWater < worldT) {
            vec3 pw = eye + ray * tWater;
            vec2 wp = vec2(pw.x, pw.z + zScroll);

            float distFade = 1.0 / (1.0 + 0.026 * tWater);
            vec3 wnRaw = evalWaterNormal(wp, zScroll, t);
            vec3 wn = normalize(mix(vec3(0.0, 1.0, 0.0), wnRaw, 0.35 + 0.65 * distFade));

            vec3 reflRay = reflect(ray, wn);
            reflRay.y = max(reflRay.y, 0.002);
            reflRay = normalize(reflRay);

            float reflDist;
            vec3 reflCol = traceWorld(pw + vec3(0.0, 0.02, 0.0), reflRay, zScroll, t, true, reflDist);
            vec3 lanGlow = evalLanternLight(pw, wn, zScroll, t) * 0.24;

            float cosTheta = sat(dot(-ray, wn));
            float fres = 0.06 + 0.90 * pow(1.0 - cosTheta, 3.8);
            float localZ = wrapMod(wp.y, BAY_Z) - 0.5 * BAY_Z;
            float nearSolid = max(
                1.0 - smoothstep(0.28, 1.35, length(vec2(abs(pw.x) - 1.94, localZ))),
                smoothstep(2.95, 3.85, abs(pw.x))
            );
            vec3 waterBody = mix(vec3(0.012, 0.018, 0.032), vec3(0.032, 0.028, 0.026), nearSolid);
            float azW = wp.y * (TAU / PERIOD_Z);
            float foam = nearSolid * smoothstep(0.46, 0.80, noise2(vec2(wp.x * 4.2 + 3.2 * cos(azW), 3.2 * sin(azW) - 0.4 * sin(t)))) * 0.12;
            waterBody += vec3(0.24, 0.22, 0.26) * foam;

            vec3 waterCol = mix(waterBody + lanGlow * 0.45, reflCol * 0.90 + lanGlow * 0.26, sat(fres * 1.15));

            float dikeMist = smoothstep(2.2, 4.4, abs(pw.x)) * (1.0 - smoothstep(5.5, 7.8, abs(pw.x)));
            float corridorMist = smoothstep(14.0, 36.0, tWater) * (1.0 - smoothstep(1.8, 4.0, abs(pw.x)));
            float mNoise = noise2(vec2(pw.x * 0.50 + 0.65 * cos(azW) + 0.12 * sin(t), 0.65 * sin(azW) - 0.10 * cos(t)));
            float mFac = max(dikeMist * 0.34, corridorMist * 0.56) * smoothstep(0.28, 0.82, mNoise) * sat(mist);
            vec3 mistCol = mix(vec3(0.28, 0.25, 0.34), vec3(0.56, 0.40, 0.36), sat(0.45 + 0.55 * ray.x));
            waterCol = mix(waterCol, mistCol, sat(mFac));

            float farWater = smoothstep(28.0, 78.0, tWater);
            vec3 horizCol = evalHazeCol(normalize(vec3(ray.x, 0.008, ray.z)));
            waterCol = mix(waterCol, horizCol, farWater * 0.82);

            finalCol = waterCol;
        }
    }

    fragColor = vec4(max(finalCol, vec3(0.0)), 1.0);
}

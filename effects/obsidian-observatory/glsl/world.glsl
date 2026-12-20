#version 300 es
precision highp float;

uniform vec2 resolution;
uniform float time;
uniform float orbit;
uniform float track;
uniform float altitude;
uniform float starlight;
uniform float lamps;
uniform float brass;
uniform float polish;
uniform float motes;

out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float ROOM_R = 8.4;
const float DOME_Y = 4.65;
const float SLIT_AZ = 0.56;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

vec2 rot2(vec2 p, float a) {
    float c = cos(a);
    float s = sin(a);
    return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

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

// ---------- Deep Midnight Sky & Luminous Milky Way Core ----------
vec3 evalMilkyWay(vec3 rd, float t) {
    float sBoost = 0.38 + 1.15 * sat(starlight);
    float elev = sat(rd.y);
    vec3 sky = mix(vec3(0.018, 0.032, 0.072), vec3(0.004, 0.009, 0.025), pow(elev, 0.72));

    float az = atan(rd.x, max(rd.z, 0.001));
    float el = asin(clamp(rd.y, -1.0, 1.0));
    // Tilt galactic band gracefully along the exact rotated meridian dome slit (slitAz = 0.56)
    vec2 gUV = rot2(vec2(az - 0.48, el - 0.56), -0.36);

    float band = exp(-sq((gUV.x + 0.10 * sin(gUV.y * 2.8)) * 4.4));
    float c1 = fbm4(gUV * vec2(5.4, 3.8) + vec2(1.9, -0.6));
    float c2 = fbm4(gUV * vec2(13.5, 9.2) + vec2(c1 * 1.9, -c1 * 1.3));
    float rift = smoothstep(0.32, 0.72, c2) * exp(-sq(gUV.x * 7.8));

    // Deep midnight sapphire Milky Way band with subtle dusty rose-amber core (never washed out white!)
    float coreMask = exp(-dot(vec2(gUV.x * 3.4, (gUV.y + 0.16) * 2.6), vec2(gUV.x * 3.4, (gUV.y + 0.16) * 2.6)));
    vec3 dustCol = mix(vec3(0.08, 0.15, 0.30), vec3(0.24, 0.19, 0.22), sat(coreMask * 1.15 + smoothstep(0.48, 0.86, c1) * 0.45));
    sky += dustCol * band * (0.28 + 0.85 * c1) * (1.0 - 0.76 * rift) * sBoost * 0.72;
    sky += vec3(0.28, 0.20, 0.18) * coreMask * (0.40 + 0.65 * c1) * (1.0 - 0.60 * rift) * 0.36 * sBoost;

    // Three crisp pinpoint star layers (zero blurry blobs!)
    vec2 s1 = vec2(az * 54.0, el * 54.0);
    vec2 i1 = floor(s1);
    vec2 f1 = fract(s1) - 0.5;
    float h1 = hash21(i1);
    if (h1 > 0.72) {
        vec2 j1 = (vec2(hash21(i1 + 3.7), hash21(i1 + 9.2)) - 0.5) * 0.68;
        float tw = 0.78 + 0.22 * sin(t * 2.0 + h1 * 47.0);
        float st = exp(-dot(f1 - j1, f1 - j1) * 165.0) * smoothstep(0.72, 0.995, h1) * tw;
        vec3 stCol = mix(vec3(0.76, 0.88, 1.18), vec3(1.18, 0.95, 0.74), fract(h1 * 19.0));
        sky += stCol * st * 2.5 * sBoost;
    }

    vec2 s2 = vec2(az * 124.0, el * 124.0);
    vec2 i2 = floor(s2);
    vec2 f2 = fract(s2) - 0.5;
    float h2 = hash21(i2 + vec2(41.0, 17.0));
    if (h2 > 0.70) {
        vec2 j2 = (vec2(hash21(i2 + 5.1), hash21(i2 + 12.8)) - 0.5) * 0.64;
        float st2 = exp(-dot(f2 - j2, f2 - j2) * 145.0) * smoothstep(0.70, 0.99, h2) * (0.35 + 0.95 * band);
        sky += vec3(0.84, 0.90, 1.06) * st2 * 1.45 * sBoost;
    }

    vec2 s3 = vec2(az * 235.0, el * 235.0);
    vec2 i3 = floor(s3);
    vec2 f3 = fract(s3) - 0.5;
    float h3 = hash21(i3 + vec2(83.0, 29.0));
    if (h3 > 0.76) {
        float st3 = exp(-dot(f3, f3) * 110.0) * smoothstep(0.76, 0.99, h3) * (0.20 + 1.15 * band);
        sky += vec3(0.78, 0.85, 1.02) * st3 * 0.85 * sBoost;
    }
    return sky;
}

// ---------- Warm Tungsten Pilaster Sconce Ring + Cool Starlight Slit Illumination ----------
// 12 pilasters sit at ang = (k + 0.5) * (TAU / 12.0), centered cleanly between each alcove!
vec3 evalRotundaLights(vec3 p, vec3 n) {
    float lBoost = 0.25 + 1.18 * sat(lamps);
    float sBoost = 0.35 + 0.95 * sat(starlight);
    float ang = atan(p.x, p.z);
    float bayStep = TAU / 12.0;
    float pierIdx = floor(ang / bayStep);
    vec3 acc = vec3(0.0);
    for (int di = -1; di <= 1; di++) {
        float aL = (pierIdx + float(di) + 0.5) * bayStep;
        vec3 lp = vec3(sin(aL) * 7.88, 2.48, cos(aL) * 7.88);
        vec3 toL = lp - p;
        float d2 = dot(toL, toL);
        float invD = inversesqrt(max(d2, 0.06));
        float ndl = max(dot(n, toL * invD), 0.10);
        float att = 1.0 / (1.0 + 0.11 * d2);
        acc += vec3(1.95, 1.10, 0.40) * (ndl * att * lBoost);
    }
    // Warm recessed cove uplights around the mezzanine ring (r = 7.65m, y = 4.65m)
    float aMez = (pierIdx + 0.5) * bayStep;
    vec3 mp = vec3(sin(aMez) * 7.65, 4.68, cos(aMez) * 7.65);
    vec3 toM = mp - p;
    float dm2 = dot(toM, toM);
    float ndm = max(dot(n, toM * inversesqrt(max(dm2, 0.12))), 0.05);
    acc += vec3(1.15, 0.62, 0.22) * (ndm / (1.0 + 0.16 * dm2)) * lBoost * 0.65;

    // Cool indigo-silver starlight streaming down from the open observatory dome slit
    vec3 slitDir = normalize(vec3(0.16, 0.88, 0.44));
    float nds = sat(dot(n, slitDir) * 0.65 + 0.35);
    acc += vec3(0.14, 0.25, 0.50) * sBoost * nds;
    return acc;
}

// ---------- Metallic Specular Helper for Burnished Brass & Dark Cast Iron ----------
vec3 evalRotundaSpec(vec3 p, vec3 n, vec3 v, float roughPow, float bBoost) {
    float lBoost = 0.25 + 1.18 * sat(lamps);
    float sBoost = 0.35 + 0.95 * sat(starlight);
    float ang = atan(p.x, p.z);
    float bayStep = TAU / 12.0;
    float pierIdx = floor(ang / bayStep);
    vec3 spec = vec3(0.0);
    for (int di = -1; di <= 1; di++) {
        float aL = (pierIdx + float(di) + 0.5) * bayStep;
        vec3 lp = vec3(sin(aL) * 7.88, 2.48, cos(aL) * 7.88);
        vec3 toL = lp - p;
        float d2 = dot(toL, toL);
        vec3 lDir = toL * inversesqrt(max(d2, 0.06));
        vec3 h = normalize(lDir + v);
        float sp = pow(sat(dot(n, h)), roughPow);
        spec += vec3(1.95, 1.24, 0.54) * (sp / (1.0 + 0.045 * d2)) * lBoost;
    }
    // Crisp cool starlight specular ribbon along the curved upper surfaces!
    vec3 slitDir = normalize(vec3(0.18, 0.86, 0.47));
    vec3 hs = normalize(slitDir + v);
    float spSky = pow(sat(dot(n, hs)), roughPow * 0.85);
    spec += vec3(0.75, 0.90, 1.25) * spSky * sBoost * 1.15;
    return spec * bBoost;
}

// ---------- Central Ornate Cast-Iron Pier & Brass/Gunmetal Equatorial Refractor Telescope ----------
// Returns vec2(dist, matId): 1.0 = fluted riveted cast-iron pier, 2.0 = burnished engraved brass, 3.0 = dark blued-gunmetal optical tube
vec2 mapTelescope(vec3 p, float domeYaw, float elAng) {
    // 1. Stepped octagonal molded cast-iron pier pedestal with carved recessed fluted panels & bolt flanges (y = 0..3.88m)
    float oct = max(max(abs(p.x), abs(p.z)), (abs(p.x) + abs(p.z)) * 0.7071);
    float dPlinth0 = max(oct - 1.08, abs(p.y - 0.10) - 0.10) - 0.018;
    float dPlinth1 = max(oct - 0.88, abs(p.y - 0.30) - 0.12) - 0.022;
    float dPlinth2 = max(oct - 0.72, abs(p.y - 0.52) - 0.12) - 0.020;

    float pierW = mix(0.60, 0.43, sat((p.y - 0.58) / 3.05));
    float dCol = max(oct - pierW, abs(p.y - 2.12) - 1.56) - 0.018;
    // Actually carve recessed framed vertical fluted panels into all 4 cardinal faces of the cast-iron pier!
    float fluteZ = 0.012 * cos(p.x * 54.0);
    float fluteX = 0.012 * cos(p.z * 54.0);
    float recZ = max(max(abs(p.x) - 0.22, abs(p.y - 2.12) - 1.12), (pierW - 0.075 + fluteZ) - abs(p.z));
    float recX = max(max(abs(p.z) - 0.22, abs(p.y - 2.12) - 1.12), (pierW - 0.075 + fluteX) - abs(p.x));
    dCol = max(dCol, -min(recZ, recX));

    // Raised octagonal flange bolt heads around the lower plinth & upper cornice collar!
    float bAng = wrapMod(atan(p.x, p.z) + PI / 8.0, TAU / 8.0) - PI / 8.0;
    float bR = length(p.xz);
    vec2 bLoc = vec2(bR * cos(bAng), bR * sin(bAng));
    float dBoltsLo = length(vec3(bLoc.x - 0.96, p.y - 0.21, bLoc.y)) - 0.042;
    float dBoltsHi = length(vec3(bLoc.x - 0.57, p.y - 3.74, bLoc.y)) - 0.032;

    float dCap0 = max(oct - 0.56, abs(p.y - 3.68) - 0.09) - 0.015;
    float dCap1 = max(oct - 0.64, abs(p.y - 3.85) - 0.08) - 0.018;
    float dPier = min(min(min(dPlinth0, dPlinth1), min(dPlinth2, dCol)), min(min(dCap0, dCap1), min(dBoltsLo, dBoltsHi)));

    // Open cast-iron twin-cheek equatorial fork cradle & exposed tilted polar axle (y = 3.92..4.90m)!
    vec3 pEq = p - vec3(0.0, 4.38, 0.0);
    pEq.xz = rot2(pEq.xz, -domeYaw);
    // Rotate cradle into the exact slit azimuth plane so the fork straddles the optical tube cleanly!
    pEq.xz = rot2(pEq.xz, SLIT_AZ);
    // Twin curved iron side cheeks leaving the central pivot open to reveal the polar shaft & brass worm gear!
    float dCheekL = sdBox(pEq - vec3(-0.30, 0.06, 0.0), vec3(0.09, 0.44, 0.34)) - 0.03;
    float dCheekR = sdBox(pEq - vec3(0.30, 0.06, 0.0), vec3(0.09, 0.44, 0.34)) - 0.03;
    float dBasePlate = sdBox(pEq - vec3(0.0, -0.34, 0.0), vec3(0.42, 0.11, 0.38)) - 0.025;
    float dFork = min(min(dCheekL, dCheekR), dBasePlate);

    // Exposed tilted cylindrical cast-iron polar axis housing + trunnion cross-bar!
    vec3 polarAxis = normalize(vec3(0.0, 0.72, -0.69));
    vec3 pOff = pEq - vec3(0.0, 0.14, 0.0);
    float pAlong = dot(pOff, polarAxis);
    float pRad = length(pOff - polarAxis * pAlong);
    float dPolar = max(pRad - 0.21, abs(pAlong) - 0.58) - 0.018;
    float dTrunnion = max(length(pEq.yz - vec2(0.40, 0.0)) - 0.13, abs(pEq.x) - 0.56);
    float dIron = min(min(dPier, dFork), min(dPolar, dTrunnion));

    // 2. Optical Tube Assembly pivoted at (0, 4.82, 0), aimed STRICTLY through the center of the open dome slit (SLIT_AZ)!
    vec3 q = p - vec3(0.0, 4.82, 0.0);
    q.xz = rot2(q.xz, -domeYaw);
    q.xz = rot2(q.xz, SLIT_AZ);
    // In slit-local frame, tube points strictly along (0, sin(elAng), cos(elAng)) -> slit_local.x == 0.000 at dome sphere for ALL track!
    vec3 tubeAxis = vec3(0.0, sin(elAng), cos(elAng));
    vec3 tubeUp = vec3(0.0, cos(elAng), -sin(elAng));

    float along = dot(q, tubeAxis);
    float rTube = length(q - tubeAxis * along);

    // Sleek tapered dark blued-gunmetal optical barrel (along in -2.25 .. +2.58)
    float barrelR = mix(0.24, 0.34, sat((along + 2.25) / 4.83));
    float dBarrel = max(rTube - barrelR, abs(along - 0.16) - 2.42);

    // Stepped machined brass objective cell & flared dew shield (along in 2.52 .. 3.48)
    float dewR = mix(0.355, 0.375, sat((along - 2.52) / 0.96));
    float dDew = max(rTube - dewR, abs(along - 3.00) - 0.48);
    // Stepped brass tailpiece, rack-and-pinion focuser drawtube & eyepiece (along in -3.35 .. -2.20)
    float dTail0 = max(rTube - mix(0.16, 0.245, sat((along + 2.75) / 0.55)), abs(along + 2.48) - 0.28);
    float dTail1 = max(rTube - 0.105, abs(along + 3.02) - 0.30);
    float dEyepiece = max(rTube - 0.068, abs(along + 3.38) - 0.14);
    // 5 crisp machined brass stiffening rings + central saddle cradle bands
    float ringZ = wrapMod(along + 2.15, 1.08) - 0.54;
    float dRings = max(rTube - (barrelR + 0.030), max(abs(ringZ) - 0.052, abs(along - 0.15) - 2.44));

    // Brass piggyback finder telescope mounted firmly with TWO vertical brass strut rings!
    vec3 qFind = q - tubeUp * 0.42;
    float fAlong = dot(qFind, tubeAxis);
    float fRad = length(qFind - tubeAxis * fAlong);
    float dFinder = max(fRad - 0.075, abs(fAlong + 1.10) - 1.08);
    vec3 qStrut = q - tubeUp * 0.24;
    float sAlong = dot(qStrut, tubeAxis);
    float sH = dot(qStrut, tubeUp);
    float sSide = abs(qStrut.x);
    float dStrut1 = max(max(abs(sAlong + 1.72) - 0.035, abs(sH) - 0.22), sSide - 0.035);
    float dStrut2 = max(max(abs(sAlong + 0.48) - 0.035, abs(sH) - 0.22), sSide - 0.035);

    // Declination counterweight rod + twin heavy stepped antique brass counterweight discs!
    vec3 cwAxis = normalize(vec3(0.32, -cos(elAng), -sin(elAng) * 0.72));
    float cwAlong = dot(q, cwAxis);
    float cwRad = length(q - cwAxis * cwAlong);
    float dCwRod = max(cwRad - 0.048, abs(cwAlong - 1.18) - 1.18);
    float dCwDisc1 = max(cwRad - 0.36, abs(cwAlong - 1.72) - 0.13) - 0.015;
    float dCwDisc2 = max(cwRad - 0.34, abs(cwAlong - 2.00) - 0.11) - 0.015;

    // Large engraved machined brass clockwork altitude setting-circle wheel on the open fork cheek (6 spokes + hub)!
    vec3 qWh = pEq - vec3(-0.46, 0.34, -0.04);
    float rWh = length(qWh.yz);
    float whAng = atan(qWh.y, qWh.z);
    float spokes = abs(sin(whAng * 3.0)) * rWh - 0.026;
    float dWheelRim = max(abs(rWh - 0.48) - 0.042, abs(qWh.x) - 0.042) - 0.008;
    float dWheelIn = max(abs(rWh - 0.36) - 0.018, abs(qWh.x) - 0.032);
    float dWheelSpk = max(max(spokes, rWh - 0.48), abs(qWh.x) - 0.024);
    float dWheelHub = max(rWh - 0.11, abs(qWh.x) - 0.068);
    float dWheel = min(min(min(dWheelRim, dWheelIn), dWheelSpk), dWheelHub);

    // Twin front pier cast-brass clockwork drive wheels & governor shaft inside the front fluted recess (z = -0.52)!
    vec3 qDial1 = p - vec3(0.0, 1.32, -0.53);
    float rDial1 = length(qDial1.xy);
    float dPierDial1 = min(max(abs(rDial1 - 0.22) - 0.028, abs(qDial1.z) - 0.045), max(rDial1 - 0.075, abs(qDial1.z) - 0.065));
    vec3 qDial2 = p - vec3(0.0, 1.88, -0.49);
    float rDial2 = length(qDial2.xy);
    float dPierDial2 = max(abs(rDial2 - 0.14) - 0.024, abs(qDial2.z) - 0.040);
    float dGovRod = max(length(p.xz - vec2(0.0, -0.50)) - 0.022, abs(p.y - 2.35) - 1.10);

    float dBrass = min(min(dDew, min(dTail0, min(dTail1, dEyepiece))), min(dRings, dFinder));
    dBrass = min(dBrass, min(min(dStrut1, dStrut2), min(dCwRod, min(dCwDisc1, dCwDisc2))));
    dBrass = min(dBrass, min(dWheel, min(min(dPierDial1, dPierDial2), dGovRod)));

    vec2 res = vec2(dIron, 1.0);
    if (dBrass < res.x)  { res = vec2(dBrass, 2.0); }
    if (dBarrel < res.x) { res = vec2(dBarrel, 3.0); }
    return res;
}

// ---------- Analytical + Bounded-Sphere Scene Trace (primary rays & obsidian marble reflections) ----------
vec3 traceRoom(vec3 eye, vec3 ray, float domeYaw, float elAng, float t, bool isRefl, out float outDist) {
    float bestT = 60.0;
    vec3 bestCol = evalMilkyWay(ray, t);
    float bBoost = 0.50 + 0.80 * sat(brass);
    float lBoost = 0.25 + 1.18 * sat(lamps);
    float sBoost = 0.35 + 0.95 * sat(starlight);

    // 1. Hemispherical Riveted Steel & Patinated Bronze Observatory Dome (center (0, DOME_Y, 0), radius ROOM_R)
    vec3 oc = eye - vec3(0.0, DOME_Y, 0.0);
    float b = dot(oc, ray);
    float c = dot(oc, oc) - ROOM_R * ROOM_R;
    float disc = b * b - c;
    if (disc > 0.0) {
        float tSph = -b + sqrt(disc);
        if (tSph > 0.1 && tSph < bestT) {
            vec3 hp = eye + ray * tSph;
            if (hp.y >= DOME_Y - 0.05) {
                vec3 loc = hp - vec3(0.0, DOME_Y, 0.0);
                loc.xz = rot2(loc.xz, -domeYaw);
                // Rotate meridian shutter slit plane by +SLIT_AZ so optical axis passes dead-center (slitLoc.x == 0.000) for ALL track!
                vec3 slitLoc = loc;
                slitLoc.xz = rot2(loc.xz, SLIT_AZ);
                float slitHalfW = 1.32;
                bool inSlit = (abs(slitLoc.x) < slitHalfW && slitLoc.z > -0.95 && slitLoc.y > 0.12);
                if (!inSlit) {
                    bestT = tSph;
                    vec3 nLoc = normalize(-slitLoc);
                    float azD = atan(slitLoc.x, slitLoc.z);
                    float elD = asin(clamp(slitLoc.y / ROOM_R, 0.0, 1.0));

                    // Raised radial I-beam ribs (20 ribs) + horizontal riveted purlin rings (7 rings)
                    float ribU = fract(azD * 20.0 / TAU) - 0.5;
                    float ringU = fract(elD * 7.0 / (0.5 * PI)) - 0.5;
                    float ribMask = 1.0 - smoothstep(0.035, 0.075, abs(ribU));
                    float ribEdge = smoothstep(0.035, 0.085, abs(ribU)) * (1.0 - smoothstep(0.085, 0.14, abs(ribU)));
                    float ringMask = 1.0 - smoothstep(0.028, 0.062, abs(ringU));
                    float girderDist = abs(abs(slitLoc.x) - (slitHalfW + 0.18));
                    bool isGirder = (girderDist < 0.22 && slitLoc.z > -1.4);

                    // Subtle analytic bump on normal for crisp metallic specular catching the ribs & girder flanges!
                    vec3 tanAz = normalize(vec3(cos(azD), 0.0, -sin(azD)));
                    vec3 tanEl = normalize(cross(tanAz, nLoc));
                    float bumpAz = clamp(ribU * 14.0, -1.0, 1.0) * ribEdge * 0.38;
                    float bumpEl = clamp(ringU * 16.0, -1.0, 1.0) * ringMask * 0.28;
                    vec3 n = normalize(nLoc + tanAz * bumpAz + tanEl * bumpEl);
                    n.xz = rot2(n.xz, domeYaw - SLIT_AZ);

                    float plateN = fbm4(vec2(azD * 8.0, elD * 12.0));
                    float panelVar = hash21(vec2(floor(azD * 20.0 / TAU), floor(elD * 7.0 / (0.5 * PI))));
                    vec3 patSteel = mix(vec3(0.038, 0.030, 0.025), vec3(0.115, 0.088, 0.068), plateN * 0.72 + panelVar * 0.28);
                    vec3 ribCol = vec3(0.032, 0.028, 0.026);
                    vec3 domeCol = mix(patSteel, ribCol, max(ribMask, ringMask) * 0.65);
                    if (isGirder) {
                        float flange = 1.0 - smoothstep(0.02, 0.06, abs(girderDist - 0.12));
                        domeCol = mix(vec3(0.075, 0.085, 0.105), vec3(0.16, 0.18, 0.22), flange * 0.65 + plateN * 0.35);
                    }
                    float baseBounce = exp(-max(0.0, hp.y - DOME_Y) * 0.55);
                    vec3 lit = evalRotundaLights(hp, n) * (0.72 + 0.55 * baseBounce) + vec3(0.022, 0.028, 0.048);
                    vec3 sp = evalRotundaSpec(hp, n, -ray, isGirder ? 32.0 : 18.0, isGirder ? 0.55 : 0.28);
                    float slitRim = exp(-abs(abs(slitLoc.x) - slitHalfW) * 2.8) * sBoost;
                    bestCol = domeCol * lit + sp + vec3(0.24, 0.36, 0.62) * slitRim * (isGirder ? 0.65 : 0.22);
                }
            }
        }
    }

    // 2. Circular Lower Classical Stone Rotunda Wall, Deep Shadowed Arches, Bookshelves & Single Centered Pilaster Sconces
    float aCyl = dot(ray.xz, ray.xz);
    if (aCyl > 1e-5) {
        float bCyl = dot(eye.xz, ray.xz);
        float cCyl = dot(eye.xz, eye.xz) - ROOM_R * ROOM_R;
        float dCyl = bCyl * bCyl - aCyl * cCyl;
        if (dCyl > 0.0) {
            float tWall = (-bCyl + sqrt(dCyl)) / aCyl;
            if (tWall > 0.1 && tWall < bestT) {
                vec3 hp = eye + ray * tWall;
                if (hp.y >= 0.0 && hp.y <= DOME_Y + 0.05) {
                    bestT = tWall;
                    vec3 n = normalize(vec3(-hp.x, 0.0, -hp.z));
                    float ang = atan(hp.x, hp.z);
                    float bayStep = TAU / 12.0;
                    // Bay center at k * bayStep, stone pilaster centered at (k + 0.5) * bayStep!
                    float bayU = wrapMod(ang + 0.5 * bayStep, bayStep) - 0.5 * bayStep;
                    float bayX = bayU * ROOM_R; // roughly -2.2 .. +2.2m
                    float bayIdx = floor((ang + 0.5 * bayStep) / bayStep);

                    // Classical semicircular arched alcove recessed between broad carved stone pilasters
                    float archR = length(vec2(bayX / 1.38, max(0.0, hp.y - 2.38) / 1.32));
                    bool inArch = (archR < 1.0 && hp.y > 0.10);
                    float archMolding = 1.0 - smoothstep(0.0, 0.085, abs(archR - 1.02));

                    float stoneN = fbm4(vec2(ang * 16.0, hp.y * 2.8));
                    vec3 col = mix(vec3(0.068, 0.060, 0.052), vec3(0.145, 0.128, 0.108), stoneN);

                    if (inArch) {
                        // Deep recessed shadow gradient inside the alcove so arches feel genuinely 3D!
                        float recessAO = 0.28 + 0.72 * smoothstep(0.0, 0.45, 1.0 - archR);
                        float topShadow = 1.0 - smoothstep(2.25, 3.75, hp.y);
                        if (hp.y < 1.28) {
                            // Rich dark paneled mahogany library cabinets along base of every alcove
                            float panelU = fract(bayX * 1.45) - 0.5;
                            float panelEdge = 1.0 - smoothstep(0.34, 0.44, abs(panelU));
                            float panelTrim = 1.0 - smoothstep(0.02, 0.06, abs(hp.y - 1.24));
                            col = vec3(0.062, 0.032, 0.016) * (0.72 + 0.35 * stoneN) * (0.72 + 0.28 * panelEdge);
                            col += vec3(0.05, 0.028, 0.014) * panelTrim;
                        } else if (mod(bayIdx, 2.0) < 0.5) {
                            // Star-chart alcove: deep indigo-charcoal celestial vault lunette + shadowed framed antique chart
                            bool inFrame = (abs(bayX) < 0.88 && hp.y > 1.48 && hp.y < 2.52);
                            if (inFrame) {
                                bool border = (abs(bayX) > 0.81 || hp.y < 1.55 || hp.y > 2.45);
                                if (border) {
                                    col = vec3(0.18, 0.12, 0.05) * bBoost;
                                } else {
                                    // Alternate dark celestial map and shadowed parchment atlas (NOT bright glowing yellow!)
                                    bool isDarkMap = (mod(bayIdx, 4.0) < 1.5);
                                    vec2 cUV = vec2(bayX, hp.y - 2.00);
                                    float cr = length(cUV);
                                    float cRings = 1.0 - smoothstep(0.0, 0.016, min(abs(cr - 0.38), abs(cr - 0.22)));
                                    float cCross = 1.0 - smoothstep(0.0, 0.014, min(abs(cUV.x), abs(cUV.y)));
                                    float pTex = fbm4(cUV * 12.0);
                                    if (isDarkMap) {
                                        col = mix(vec3(0.022, 0.030, 0.048), vec3(0.048, 0.058, 0.082), pTex);
                                        col += vec3(0.28, 0.22, 0.11) * max(cRings, cCross * 0.65);
                                    } else {
                                        col = mix(vec3(0.12, 0.095, 0.065), vec3(0.20, 0.16, 0.11), pTex);
                                        col *= (1.0 - 0.35 * max(cRings, cCross * 0.6));
                                    }
                                    // Soft directional pool from tiny brass gallery picture-light above top frame!
                                    float picPool = exp(-dot(vec2(bayX * 1.4, (hp.y - 2.45) * 1.6), vec2(bayX * 1.4, (hp.y - 2.45) * 1.6)));
                                    col *= (0.45 + 0.95 * picPool);
                                }
                            } else {
                                // Deep shadowy dark-slate astronomical lunette behind the framed map
                                float wallStars = smoothstep(0.94, 0.99, hash21(floor(vec2(bayX * 26.0, hp.y * 26.0))));
                                col = vec3(0.018, 0.022, 0.032) * (0.7 + 0.4 * stoneN) + vec3(0.16, 0.14, 0.09) * wallStars * 0.55;
                            }
                        } else {
                            // Deep recessed timber observatory bookshelves with varied book spines & shadowy niches
                            float shelfU = fract((hp.y - 1.28) * 2.25);
                            float shelfBar = 1.0 - smoothstep(0.0, 0.09, min(shelfU, 1.0 - shelfU));
                            float bColIdx = floor(bayX * 13.0);
                            float bRowIdx = floor((hp.y - 1.28) * 2.25);
                            float bh = hash21(vec2(bColIdx, bRowIdx));
                            float bHLim = 0.62 + 0.26 * hash21(vec2(bColIdx + 7.1, bRowIdx + 3.3));
                            bool hasBook = (shelfU > 0.08 && shelfU < bHLim && bh > 0.22);
                            vec3 spine = mix(vec3(0.045, 0.020, 0.012), vec3(0.14, 0.075, 0.038), fract(bh * 7.3));
                            // Dark shadow inside empty shelf space, crisp horizontal oak shelf bars
                            col = hasBook ? spine : vec3(0.014, 0.010, 0.008);
                            col = mix(col, vec3(0.042, 0.022, 0.011), shelfBar);
                            col *= (0.35 + 0.65 * topShadow);
                        }
                        col *= (0.55 + 0.45 * recessAO);
                    } else {
                        // Carved classical stone pilasters, horizontal ashlar mortar & bevel trim
                        float course = 1.0 - smoothstep(0.0, 0.028, abs(fract(hp.y * 2.1) - 0.5));
                        float capTrim = 1.0 - smoothstep(0.0, 0.08, abs(hp.y - 3.92));
                        col *= (1.0 - 0.22 * course) * (1.0 + 0.25 * archMolding + 0.28 * capTrim);
                    }

                    vec3 lit = evalRotundaLights(hp, n);
                    bestCol = col * (lit + vec3(0.018, 0.022, 0.034));

                    // SINGLE centered warm frosted-glass globe sconce mounted on each stone pilaster (at |bayU| == 0.5*bayStep)!
                    float pierU = wrapMod(ang, bayStep) - 0.5 * bayStep;
                    float pierX = pierU * ROOM_R;
                    float scDist = length(vec2(pierX, hp.y - 2.48));
                    if (scDist < 0.42) {
                        float globe = 1.0 - smoothstep(0.06, 0.145, scDist);
                        float halo = exp(-scDist * 7.8) * 0.62;
                        bestCol += vec3(2.8, 1.55, 0.55) * halo * lBoost;
                        bestCol = mix(bestCol, vec3(4.2, 2.75, 1.25) * lBoost, globe);
                    }
                    // Subtle sleek brass gallery picture-light bar above star-chart frames (no bright floating oval pill!)
                    if (inArch && mod(bayIdx, 2.0) < 0.5) {
                        if (abs(bayX) < 0.24 && abs(hp.y - 2.57) < 0.022) {
                            bestCol = vec3(0.26, 0.19, 0.08) * bBoost;
                        }
                        float plDist = length(vec2(bayX * 0.85, (hp.y - 2.53) * 2.2));
                        if (plDist < 0.34 && hp.y < 2.56) {
                            bestCol += vec3(0.85, 0.56, 0.22) * exp(-plDist * 7.5) * 0.34 * lBoost;
                        }
                    }
                }
            }
        }

        // 3. Cantilevered Dark-Oak Mezzanine Gallery Fascia + Fine Wrought-Iron Balustrade (r = 7.30m, y = 4.24..5.38m)
        float cRail = dot(eye.xz, eye.xz) - 7.30 * 7.30;
        float dRail = bCyl * bCyl - aCyl * cRail;
        if (dRail > 0.0) {
            float tRail = (-bCyl + sqrt(dRail)) / aCyl;
            if (tRail > 0.1 && tRail < bestT) {
                vec3 hp = eye + ray * tRail;
                if (hp.y >= 4.22 && hp.y <= 5.40) {
                    float ang = atan(hp.x, hp.z);
                    bool isFascia = (hp.y < 4.54);
                    bool isTopRail = (hp.y > 5.30);
                    bool isMidRail = (hp.y > 5.14 && hp.y < 5.20);
                    // Crisp thin wrought-iron balusters (180 vertical pickets!) + 12 heavy newel posts
                    bool isPicket = (abs(fract(ang * 180.0 / TAU) - 0.5) < 0.10);
                    bool isPost = (abs(fract(ang * 12.0 / TAU) - 0.5) < 0.025);
                    if (isFascia || isTopRail || isMidRail || isPicket || isPost) {
                        bestT = tRail;
                        vec3 n = normalize(vec3(-hp.x, 0.0, -hp.z));
                        vec3 matCol = isFascia ? vec3(0.068, 0.044, 0.026) : vec3(0.020, 0.020, 0.022);
                        if (isFascia) {
                            float mold = 1.0 - smoothstep(0.0, 0.028, abs(hp.y - 4.46));
                            matCol *= (0.85 + 0.35 * mold);
                        }
                        vec3 lit = evalRotundaLights(hp, n) * 0.72 + vec3(0.03, 0.038, 0.062);
                        vec3 sp = evalRotundaSpec(hp, n, -ray, 28.0, isFascia ? 0.18 : 0.42);
                        bestCol = matCol * lit + sp + (isTopRail ? vec3(0.18, 0.13, 0.07) * bBoost * 0.28 : vec3(0.0));
                    }
                }
            }
        }
    }

    // Mezzanine dark-oak soffit underside with iron corbel ribs (y = 4.22m, r in 7.30..8.40m)
    if (ray.y > 0.01) {
        float tMez = (4.22 - eye.y) / ray.y;
        if (tMez > 0.1 && tMez < bestT) {
            vec3 hp = eye + ray * tMez;
            float rH = length(hp.xz);
            if (rH >= 7.28 && rH <= ROOM_R) {
                bestT = tMez;
                float ang = atan(hp.x, hp.z);
                float corbel = 1.0 - smoothstep(0.02, 0.06, abs(fract(ang * 24.0 / TAU) - 0.5));
                vec3 lit = evalRotundaLights(hp, vec3(0.0, -1.0, 0.0));
                bestCol = mix(vec3(0.055, 0.032, 0.016), vec3(0.024, 0.022, 0.024), corbel) * (lit + vec3(0.02, 0.02, 0.03));
            }
        }
    }

    // 4. Colossal Cast-Iron Pier & Burnished Antique Brass/Gunmetal Equatorial Refractor Telescope (bounded sphere cull!)
    vec3 ocT = eye - vec3(0.0, 3.85, 0.0);
    float bT = dot(ocT, ray);
    float cT = dot(ocT, ocT) - 4.75 * 4.75;
    float dT = bT * bT - cT;
    if (dT > 0.0) {
        float sqD = sqrt(dT);
        float t0 = max(0.15, -bT - sqD);
        float t1 = min(bestT, -bT + sqD);
        if (t0 < t1) {
            float tm = t0;
            int maxS = isRefl ? 22 : 44;
            for (int i = 0; i < 44; i++) {
                if (i >= maxS || tm >= t1) { break; }
                vec3 p = eye + ray * tm;
                vec2 resT = mapTelescope(p, domeYaw, elAng);
                if (resT.x < 0.006) {
                    bestT = tm;
                    float e = 0.0045;
                    vec3 k1 = vec3(1.0, -1.0, -1.0);
                    vec3 k2 = vec3(-1.0, -1.0, 1.0);
                    vec3 k3 = vec3(-1.0, 1.0, -1.0);
                    vec3 k4 = vec3(1.0, 1.0, 1.0);
                    vec3 n = normalize(
                        k1 * mapTelescope(p + k1 * e, domeYaw, elAng).x +
                        k2 * mapTelescope(p + k2 * e, domeYaw, elAng).x +
                        k3 * mapTelescope(p + k3 * e, domeYaw, elAng).x +
                        k4 * mapTelescope(p + k4 * e, domeYaw, elAng).x
                    );

                    vec3 v = -ray;
                    vec3 lit = evalRotundaLights(p, n);
                    vec3 refl = reflect(ray, n);
                    float fres = pow(1.0 - sat(dot(n, v)), 3.4);
                    float pat = fbm4(vec2(atan(p.z, p.x) * 5.0, p.y * 4.6));
                    float tarnish = fbm4(vec2(p.x * 9.5 + pat * 1.4, p.y * 8.5 - p.z * 7.0));
                    vec3 envRefl = mix(vec3(0.42, 0.25, 0.10) * lBoost, vec3(0.32, 0.48, 0.85) * sBoost, smoothstep(-0.15, 0.65, refl.y));

                    if (resT.y < 1.5) {
                        // Mottled tarnished charcoal cast-iron pier with antique bronze edge rub & subtle verdigris patina
                        float rivet = smoothstep(0.72, 0.95, sin(p.y * 28.0) * sin(atan(p.z, p.x) * 32.0));
                        vec3 iron = mix(vec3(0.010, 0.011, 0.012), vec3(0.038, 0.032, 0.024), pat * 0.62 + tarnish * 0.28 + rivet * 0.16);
                        iron = mix(iron, vec3(0.024, 0.034, 0.028), smoothstep(0.62, 0.90, tarnish) * 0.38);
                        vec3 sp = evalRotundaSpec(p, n, v, 38.0, 0.24 * (0.55 + 0.65 * pat));
                        bestCol = iron * (lit * 0.76 + vec3(0.018, 0.022, 0.032)) + sp * vec3(0.75, 0.70, 0.62) + envRefl * fres * 0.22;
                    } else if (resT.y < 2.5) {
                        // Engraved oxidized antique brass with fine clockwork degree tick engraving on setting circles & tarnish mottling!
                        float degTick = 0.5 + 0.5 * sin(atan(p.y - 4.72, p.z) * 72.0);
                        float engrave = (p.y > 4.0 && p.y < 5.3) ? (0.80 + 0.20 * degTick) : 1.0;
                        vec3 brassBase = mix(vec3(0.036, 0.025, 0.009), vec3(0.145, 0.100, 0.032), pat * 0.68 + (1.0 - tarnish) * 0.32) * engrave * bBoost;
                        vec3 brassF0 = mix(vec3(0.72, 0.52, 0.18), vec3(1.12, 0.85, 0.35), pat) * engrave * bBoost;
                        vec3 spBroad = evalRotundaSpec(p, n, v, 18.0, 0.48 * (0.65 + 0.35 * (1.0 - tarnish)));
                        vec3 spSharp = evalRotundaSpec(p, n, v, 86.0, 1.70);
                        bestCol = brassBase * (lit * 0.76 + vec3(0.028, 0.022, 0.010))
                            + brassF0 * (spBroad * 0.42 + spSharp * 0.88)
                            + brassF0 * envRefl * (0.18 + 0.75 * fres);
                    } else {
                        // Sleek dark blued-gunmetal optical barrel with crisp silver-blue starlight & warm sconce metallic ribbons!
                        vec3 gunmetal = mix(vec3(0.012, 0.015, 0.022), vec3(0.038, 0.042, 0.052), pat);
                        vec3 spSharp = evalRotundaSpec(p, n, v, 64.0, 1.15);
                        vec3 spBroad = evalRotundaSpec(p, n, v, 16.0, 0.32);
                        bestCol = gunmetal * (lit * 0.82 + vec3(0.025, 0.035, 0.058))
                            + vec3(0.85, 0.92, 1.08) * (spSharp * 0.72 + spBroad * 0.26)
                            + envRefl * (0.14 + 0.72 * fres);
                    }
                    break;
                }
                tm += max(0.012, resT.x * 0.86);
            }
        }
    }

    outDist = bestT;
    return bestCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (gl_FragCoord.xy - 0.5 * res) / min(res.y, res.x * 1.24);
    float t = time * TAU;

    // Gentle orbital camera sweep inside the circular observatory rotunda
    float camYaw = (sat(orbit) - 0.5) * 0.78;
    float alt = sat(altitude) - 0.5;
    float camR = 6.55;
    vec3 eye = vec3(
        sin(camYaw) * camR,
        2.28 + 0.55 * alt + 0.05 * sin(t),
        -cos(camYaw) * camR
    );
    vec3 lookAt = vec3(
        0.0,
        3.62 + 0.30 * alt,
        0.0
    );
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.78 + right * uv.x + up * uv.y);

    float domeYaw = (sat(track) - 0.5) * 0.55;
    float elAng = 0.68 + 0.16 * (sat(track) - 0.5);

    float roomDist;
    vec3 col = traceRoom(eye, ray, domeYaw, elAng, t, false, roomDist);

    // Mirror-polished dark obsidian marble & inlaid antique brass compass-rose floor (y = 0.0)!
    if (ray.y < -0.001) {
        float tFl = -eye.y / ray.y;
        if (tFl > 0.1 && tFl < roomDist) {
            vec3 pw = eye + ray * tFl;
            float r = length(pw.xz);
            if (r <= ROOM_R + 0.05) {
                float ang = atan(pw.x, pw.z);
                float marble = fbm4(pw.xz * 0.82);
                float vein1 = pow(1.0 - sat(abs(fbm4(pw.xz * 2.15 + vec2(marble * 1.8, -marble * 1.1)) - 0.5) * 3.4), 5.0);
                float vein2 = pow(1.0 - sat(abs(fbm4(pw.xz * 4.4 - vec2(marble * 1.4, marble * 1.6)) - 0.5) * 3.8), 6.0);

                // Inlaid burnished brass 16-point compass-rose star & concentric astronomical meridian rings!
                float r1 = abs(r - 1.28);
                float r2 = abs(r - 2.68);
                float r3 = abs(r - 3.35);
                float r4 = abs(r - 5.45);
                float ringMask = 1.0 - smoothstep(0.018, 0.045, min(min(r1, r2), min(r3, r4)));

                float starAng8 = wrapMod(ang + PI / 8.0, TAU / 8.0) - PI / 8.0;
                float starEdge8 = 2.68 - abs(starAng8) * 5.0;
                float inStar8 = (r > 1.28 && r < starEdge8) ? 1.0 : 0.0;
                // Alternating light/dark faceted half-points on each compass star ray!
                float starFacet = (starAng8 > 0.0) ? 0.95 : 0.48;
                float starOutline = (1.0 - smoothstep(0.0, 0.038, abs(r - starEdge8))) * step(1.28, r);
                float radTicks = (r > 2.68 && r < 3.35 && abs(fract(ang * 48.0 / TAU) - 0.5) < 0.035) ? 1.0 : 0.0;
                float brassMask = sat(max(max(ringMask, starOutline * 0.9), max(inStar8 * starFacet * 0.72, radTicks * 0.65)));

                vec3 obsidian = mix(vec3(0.010, 0.013, 0.018), vec3(0.038, 0.042, 0.050), marble * 0.55)
                    + vec3(0.14, 0.14, 0.15) * (vein1 * 0.58 + vein2 * 0.30);
                vec3 inlay = vec3(0.38, 0.27, 0.10) * (0.50 + 0.80 * sat(brass));
                vec3 floorCol = mix(obsidian, inlay, brassMask);

                // Real-time planar mirror reflection of the golden sconces, rotunda arches, telescope pier & Milky Way!
                vec3 fn = normalize(vec3((marble - 0.5) * 0.014, 1.0, (vein1 - 0.5) * 0.014));
                vec3 rRay = reflect(ray, fn);
                float rDist;
                vec3 reflCol = traceRoom(pw + vec3(0.0, 0.02, 0.0), rRay, domeYaw, elAng, t, true, rDist);

                vec3 lit = evalRotundaLights(pw, fn);
                // Crisp vertical glossy warm golden reflection streaks from every pilaster sconce across the obsidian floor!
                vec3 floorSpec = evalRotundaSpec(pw, fn, -ray, mix(36.0, 18.0, brassMask), mix(0.85, 0.55, brassMask));
                float fres = 0.09 + 0.78 * pow(1.0 - sat(dot(fn, -ray)), 2.8);
                float pAmt = sat(polish) * mix(0.84, 0.42, brassMask);
                col = mix(floorCol * (lit + vec3(0.018, 0.022, 0.032)), reflCol * 0.88, fres * pAmt) + floorSpec * sat(polish) * 0.62;
                roomDist = tFl;
            }
        }
    }

    // Ultra-fine, delicate golden & starlit atmospheric dust pinpoints (zero giant bokeh blobs!)
    float mBoost = sat(motes);
    if (mBoost > 0.01) {
        vec2 mUV = uv * 24.0 + vec2(0.18 * sin(t), 0.14 * cos(t));
        vec2 mC = floor(mUV);
        vec2 mF = fract(mUV) - 0.5;
        float mH = hash21(mC + vec2(13.0, 29.0));
        if (mH > 0.87) {
            vec2 j = (vec2(hash21(mC + 2.1), hash21(mC + 7.7)) - 0.5) * 0.68;
            float mGlow = exp(-dot(mF - j, mF - j) * 620.0) * (0.45 + 0.55 * sin(2.0 * t + mH * 33.0));
            col += mix(vec3(1.55, 1.08, 0.48), vec3(0.72, 0.92, 1.40), fract(mH * 13.0)) * mGlow * mBoost * 0.52;
        }
    }

    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

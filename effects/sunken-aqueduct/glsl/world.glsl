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
uniform float sunlight;
uniform float ripples;
uniform float mist;
uniform float motes;
uniform float focus;
in vec2 v_texCoord;
out vec4 fragColor;

const float BAY_Z = 5.4;
const float PERIOD_Z = 16.2; // 3 distinct weathered travertine & ivy bays per seamless loop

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
    float heave = 0.045 * sin(2.0 * t + 0.4);
    return vec3(0.85 * (travel - 0.5), 1.55 + 0.42 * (altitude - 0.5) + heave, 2.2 * (approach - 0.5));
}

vec3 viewRay(vec2 uv, float t) {
    vec2 film = (uv - vec2(0.5)) * resolution / min(resolution.y, resolution.x * 1.24);
    film = turn(film, 0.010 * cos(t + 0.2));
    vec2 yz = turn(vec2(film.y, 1.02), -(0.045 - 0.03 * (altitude - 0.5)));
    vec2 xz = turn(vec2(film.x, yz.y), -0.07 * (travel - 0.5));
    return normalize(vec3(xz.x, yz.x, xz.y));
}

vec3 sunDirVec() {
    return normalize(vec3(-0.62, 0.22 + 0.08 * sunlight, 0.74));
}

// Golden-hour Mediterranean twilight sky & distant sunlit wooded riverbank silhouettes.
vec3 evalSky(vec3 ray, float t) {
    float sBoost = 0.52 + 0.68 * sunlight;
    vec3 sDir = sunDirVec();
    float elev = sat(ray.y);
    vec3 horizon = vec3(1.18, 0.84, 0.48) * sBoost;
    vec3 midSky = vec3(0.68, 0.56, 0.44) * (0.65 + 0.35 * sBoost);
    vec3 zenith = vec3(0.24, 0.34, 0.48) * (0.72 + 0.28 * sBoost);
    vec3 sky = mix(mix(horizon, midSky, smoothstep(0.0, 0.26, elev)), zenith, smoothstep(0.18, 0.78, elev));

    // Soft layered warm golden cirrus clouds drifting slowly across the upper canyon sky.
    if (ray.y > 0.01) {
        vec2 cUV = ray.xz / (ray.y + 0.16) * 0.45 + vec2(0.20 * cos(t), 0.16 * sin(t));
        float c1 = fbm4(cUV);
        float c2 = fbm4(cUV * 2.3 + vec2(c1 * 0.8));
        float cloud = smoothstep(0.36, 0.78, c1 * 0.65 + c2 * 0.45) * smoothstep(0.02, 0.22, ray.y);
        vec3 cloudCol = mix(vec3(0.75, 0.58, 0.44), vec3(1.38, 0.98, 0.54) * sBoost, sat(dot(ray, sDir) * 0.5 + 0.5));
        sky = mix(sky, cloudCol, cloud * 0.55);
    }

    float sunDot = sat(dot(ray, sDir));
    sky += vec3(1.65, 1.05, 0.44) * sBoost * (pow(sunDot, 7.0) * 0.42 + pow(sunDot, 42.0) * 0.75);

    // Sunlit olive-green Mediterranean hills & cypress groves peeking beyond the aqueduct arches!
    float treeTop = 0.13 + 0.055 * fbm4(vec2(ray.x * 4.2 + ray.z * 1.4, 2.3));
    if (ray.y < treeTop && ray.y > -0.06) {
        float foliage = fbm4(vec2(ray.x * 26.0, ray.y * 28.0));
        float mask = smoothstep(0.0, 0.025, treeTop - ray.y);
        float sunLit = smoothstep(-0.3, 0.5, ray.x) * 0.5 + 0.5;
        vec3 grove = mix(vec3(0.048, 0.074, 0.032), vec3(0.24, 0.26, 0.095) * sBoost, foliage * sunLit);
        sky = mix(sky, grove, mask * 0.88);
    }
    return sky;
}

// Check whether point (pz, y) lies inside one of the Roman double-tier aqueduct stone openings.
// Lower tier: monumental arch radius 1.88m centered at (BAY_Z*0.5, 2.35).
// Upper tier: twin smaller arches radius 0.86m centered at (BAY_Z*0.25, 6.20) & (BAY_Z*0.75, 6.20).
bool isSideArchOpening(float pz, float y) {
    if (y > 8.15 || y < 0.0) { return true; }
    // Lower monumental arch opening (y in [0, 4.23]): pier width ~1.64m, open span 3.76m!
    float bz = wrapMod(pz, BAY_Z);
    float dx1 = bz - 0.5 * BAY_Z;
    if (y < 4.30) {
        if (abs(dx1) < 1.88 && y < 2.35) { return true; }
        if (y >= 2.35 && length(vec2(dx1, y - 2.35)) < 1.88) { return true; }
    }
    // Upper arcade twin arches (y in [5.48, 7.10]):
    if (y > 5.48 && y < 7.12) {
        float ubz = wrapMod(pz, BAY_Z * 0.5);
        float dx2 = ubz - 0.25 * BAY_Z;
        if (abs(dx2) < 0.86 && y < 6.20) { return true; }
        if (y >= 6.20 && length(vec2(dx2, y - 6.20)) < 0.86) { return true; }
    }
    return false;
}

// Check whether point (x, y) lies inside the distant transverse cross-canal Roman aqueduct bridge.
bool isCrossBridgeOpening(float x, float y) {
    if (y > 6.80 || y < 0.0) { return true; }
    // Wide main canal arch spanning x in [-3.15, 3.15], center y=1.35, radius 3.15!
    if (y < 4.55) {
        if (abs(x) < 3.15 && y < 1.35) { return true; }
        if (y >= 1.35 && length(vec2(x, y - 1.35)) < 3.15) { return true; }
    }
    // Three upper arcade arches across the transverse bridge (y in [5.05, 6.32]):
    if (y > 5.05 && y < 6.35) {
        for (int a = -1; a <= 1; a++) {
            float cx = float(a) * 2.25;
            float dx = x - cx;
            if (abs(dx) < 0.78 && y < 5.55) { return true; }
            if (y >= 5.55 && length(vec2(dx, y - 5.55)) < 0.78) { return true; }
        }
    }
    return false;
}

// Rich weathered Roman travertine ashlar masonry + dual-tier voussoirs + barrel-vault intrados UV + ivy!
vec3 shadeTravertine(vec3 p, vec3 n, vec3 ray, float zScroll, float t, bool isCross, bool isIntrados) {
    float pz = wrapMod(p.z + zScroll, PERIOD_Z);
    float sBoost = 0.52 + 0.68 * sunlight;
    vec3 sDir = sunDirVec();

    // Orientation-consistent stone UV:
    // - Curved arch intrados use true local barrel-vault (abs(p.x), R * atan2) so crown blocks never stretch!
    // - Horizontal cornice ledges use planar (pz, abs(p.x)); vertical walls use (uCoord, p.y).
    float uCoord = isCross ? p.x : pz;
    if (!isCross && abs(n.z) > 0.65) { uCoord = abs(p.x); }
    vec2 surfUV = vec2(uCoord, p.y);
    if (isIntrados) {
        if (p.y < 4.8) {
            float bz = wrapMod(pz, BAY_Z);
            float ang = atan(p.y - 2.35, bz - 0.5 * BAY_Z);
            surfUV = vec2(abs(p.x), ang * 1.88);
        } else {
            float ubz = wrapMod(pz, BAY_Z * 0.5);
            float ang = atan(p.y - 6.20, ubz - 0.25 * BAY_Z);
            surfUV = vec2(abs(p.x), ang * 0.86);
        }
    } else if (abs(n.y) > 0.65) {
        surfUV = vec2(uCoord, abs(p.x));
    }

    vec2 blockUV = isIntrados ? vec2(surfUV.x * 1.45, surfUV.y * 2.25) : vec2(surfUV.x * 1.15, surfUV.y * 2.65);
    blockUV.x += 0.5 * floor(blockUV.y);
    vec2 bf = abs(fract(blockUV) - vec2(0.5));
    float mortar = smoothstep(0.43, 0.492, max(bf.x, bf.y));
    float bId = hashCell(floor(blockUV));

    // Radial stone voussoir arch blocks framing BOTH lower AND upper Roman arcade arches!
    if (!isCross && !isIntrados && abs(n.x) > 0.65) {
        float bz = wrapMod(pz, BAY_Z);
        float d1 = length(vec2(bz - 0.5 * BAY_Z, p.y - 2.35));
        if (p.y >= 2.30 && d1 >= 1.88 && d1 < 2.32) {
            float ang = atan(p.y - 2.35, bz - 0.5 * BAY_Z);
            float vRad = abs(fract((d1 - 1.88) / 0.44) - 0.5);
            float vAng = abs(fract(ang * 7.5) - 0.5);
            mortar = max(mortar * 0.4, smoothstep(0.42, 0.49, max(vRad, vAng)));
            bId = hashCell(vec2(floor(ang * 7.5), 11.0));
        }
        float ubz = wrapMod(pz, BAY_Z * 0.5);
        float d2 = length(vec2(ubz - 0.25 * BAY_Z, p.y - 6.20));
        if (p.y >= 6.16 && d2 >= 0.86 && d2 < 1.18) {
            float ang2 = atan(p.y - 6.20, ubz - 0.25 * BAY_Z);
            float vRad2 = abs(fract((d2 - 0.86) / 0.32) - 0.5);
            float vAng2 = abs(fract(ang2 * 6.0) - 0.5);
            mortar = max(mortar * 0.4, smoothstep(0.42, 0.49, max(vRad2, vAng2)));
            bId = hashCell(vec2(floor(ang2 * 6.0), 23.0));
        }
    }

    float broad = fbm4(surfUV * vec2(0.72, 0.85));
    float grain = fbm4(surfUV * vec2(4.8, 5.2) + vec2(broad * 0.8));
    float pits = noise2(surfUV * vec2(22.0, 24.0));

    // Perturb stone normal for chiseled weathered travertine block relief!
    vec3 bump = normalize(vec3((grain - 0.5) * 0.22, (pits - 0.5) * 0.20, (grain - 0.5) * 0.22));
    n = normalize(mix(n, bump, 0.16));

    // Sun-baked honey-ochre & pale travertine limestone blocks with aged dark weathering stains.
    vec3 stoneLight = vec3(0.58, 0.48, 0.34);
    vec3 stoneDark = vec3(0.24, 0.20, 0.145);
    vec3 base = mix(stoneDark, stoneLight, sat(0.28 + 0.42 * bId + 0.34 * (grain - 0.5))) * (0.64 + 0.62 * broad);
    base = mix(base, vec3(0.085, 0.074, 0.056), mortar * 0.78);
    base *= (0.84 + 0.30 * pits);

    // Subtle under-cornice contact AO below the real 3D protruding capitals & string courses (y=1.96, 5.24, 7.94).
    float cAO = max(exp(-sq((p.y - 1.92) * 10.0)), max(exp(-sq((p.y - 5.20) * 9.0)), exp(-sq((p.y - 7.90) * 10.0))));
    base *= (1.0 - 0.26 * cAO);

    // Damp dark emerald-moss waterline erosion zone (y < 0.85m) + deep waterline contact AO.
    float erosion = fbm4(vec2(uCoord * 2.1, p.y * 4.2));
    float waterWet = 1.0 - smoothstep(0.04, 0.82, p.y + 0.22 * (erosion - 0.5));
    float moss = (1.0 - smoothstep(0.0, 0.68, p.y + 0.24 * (grain - 0.5))) * smoothstep(0.24, 0.66, grain + 0.2 * erosion);
    base = mix(base, vec3(0.032, 0.068, 0.024), moss * 0.86);
    float waterAO = 0.40 + 0.60 * smoothstep(0.0, 0.28, p.y);
    base *= (1.0 - 0.40 * waterWet) * waterAO;

    // Rich hanging Mediterranean ivy curtains draping down from upper parapets, cornices & pier spandrels!
    if (!isIntrados && p.y > 1.6) {
        float bz = isCross ? wrapMod(p.x + 10.0, 2.25) : wrapMod(pz, BAY_Z);
        float nearPier = isCross ? smoothstep(0.5, 1.1, abs(bz - 1.125)) : (1.0 - smoothstep(0.2, 1.65, abs(bz - 0.25)));
        float vineWave = fbm4(vec2(uCoord * 2.2 + 0.04 * sin(t + uCoord), p.y * 0.48));
        float vineTop = isCross ? 6.8 : 8.15;
        float hangReach = 2.15 + 3.45 * vineWave * (0.45 + 0.55 * nearPier);
        // Also secondary ivy drape cascading below the middle string course at y = 5.45!
        float midDrape = 0.85 + 1.85 * vineWave * nearPier;
        float reachMask = max(
            smoothstep(0.0, 0.42, hangReach - (vineTop - p.y)),
            smoothstep(0.0, 0.35, midDrape - (5.48 - p.y)) * step(p.y, 5.50)
        );
        float vineMask = reachMask * smoothstep(0.36, 0.62, fbm4(vec2(uCoord * 6.8, p.y * 2.4)));
        if (vineMask > 0.05) {
            float leafTex = noise2(vec2(uCoord * 26.0, p.y * 24.0));
            vec3 ivy = mix(vec3(0.018, 0.054, 0.015), vec3(0.115, 0.205, 0.048), leafTex);
            base = mix(base, ivy, vineMask * 0.94);
        }
    }

    // Direct golden dusk sunlight + cool warm-sky ambient + emerald-gold water caustic bounce into arch undersides!
    float nDotL = sat(dot(n, sDir));
    float wrapL = sat(dot(n, sDir) * 0.5 + 0.5);
    float archShadow = isIntrados ? (0.28 + 0.72 * smoothstep(-0.2, 0.6, dot(n, sDir))) : 1.0;
    vec3 sunCol = vec3(2.25, 1.46, 0.68) * sBoost * (nDotL * 0.94 + wrapL * 0.10) * archShadow;
    vec3 skyAmb = vec3(0.28, 0.33, 0.40) * (0.48 + 0.52 * sat(n.y * 0.5 + 0.5));
    // Warm golden-olive water bounce lighting up arch undersides & shadowed left piers!
    float waterProx = exp(-0.18 * max(0.0, p.y));
    float bounceDir = sat(-n.y) * 0.85 + (1.0 - abs(n.y)) * 0.48;
    vec3 waterBounce = vec3(0.42, 0.36, 0.18) * (0.55 + 0.45 * sBoost) * waterProx * bounceDir;

    vec3 col = base * (skyAmb + waterBounce + sunCol);
    // Crisp sunlit rim grazing along weathered stone edges & wet waterline glint.
    vec3 refl = reflect(ray, n);
    float spec = pow(sat(dot(refl, sDir)), mix(18.0, 48.0, waterWet)) * (0.08 + 0.38 * waterWet);
    col += vec3(1.85, 1.25, 0.62) * sBoost * spec;
    return col;
}

// Analytic intersection with one horizontal circular barrel-vault cylinder (axis along X, center (cz, cy), radius R).
// Used for the curved stone undersides (intrados) of both lower and upper Roman arches!
bool hitArchIntrados(vec3 eye, vec3 ray, float xMin, float xMax, float cz, float cy, float R, float tMax, out float outT, out vec3 outN, out vec3 outP) {
    vec2 ro = vec2(eye.z - cz, eye.y - cy);
    vec2 rd = vec2(ray.z, ray.y);
    float a = dot(rd, rd);
    if (a < 1e-6) { return false; }
    float b = 2.0 * dot(ro, rd);
    float c = dot(ro, ro) - R * R;
    float disc = b * b - 4.0 * a * c;
    if (disc < 0.0) { return false; }
    float sqD = sqrt(disc);
    // Check far root first (ray exiting arch cylinder into stone), then near root if outside.
    for (int k = 0; k < 2; k++) {
        float rt = (k == 0) ? (-b + sqD) / (2.0 * a) : (-b - sqD) / (2.0 * a);
        if (rt > 0.12 && rt < tMax) {
            vec3 hp = eye + ray * rt;
            if (hp.x >= xMin && hp.x <= xMax && hp.y >= cy) {
                vec3 n = normalize(vec3(0.0, -(hp.y - cy), -(hp.z - cz)));
                if (dot(n, ray) < 0.0) {
                    outT = rt;
                    outN = n;
                    outP = hp;
                    return true;
                }
            }
        }
    }
    return false;
}

// Trace the full Roman double-tier aqueduct flanking walls, curved barrel-vault intrados, piers, cypress trees & cross-canal bridge!
vec3 traceAqueduct(vec3 eye, vec3 ray, float tMax, float zScroll, float t, bool isRefl, out float hitDepth) {
    float bestT = tMax;
    int hitKind = 0; // 1=sideStone, 2=sideIntrados, 3=crossBridge, 4=cypressTree
    vec3 hitP = vec3(0.0);
    vec3 hitN = vec3(0.0, 1.0, 0.0);

    // 1. Left & right parallel aqueduct walls: inner face at |x| = 3.45, outer face at |x| = 5.15, height y in [0, 8.15].
    for (int s = 0; s < 2; s++) {
        float side = (s == 0) ? -1.0 : 1.0;
        float xIn = side * 3.45;
        float xOut = side * 5.15;
        float xLo = min(xIn, xOut);
        float xHi = max(xIn, xOut);

        // (a) Inner & outer stone wall facades (with real lower & upper arch cutouts!).
        if (abs(ray.x) > 0.004) {
            for (int f = 0; f < 2; f++) {
                float xf = (f == 0) ? xIn : xOut;
                float rt = (xf - eye.x) / ray.x;
                if (rt > 0.15 && rt < bestT) {
                    vec3 hp = eye + ray * rt;
                    if (hp.z > 0.0 && hp.z < 46.0 && hp.y >= -0.50 && hp.y <= 8.15) {
                        if (!isSideArchOpening(hp.z + zScroll, hp.y)) {
                            bestT = rt;
                            hitKind = 1;
                            hitP = hp;
                            hitN = vec3((f == 0) ? -side : side, 0.0, 0.0);
                        }
                    }
                }
            }
        }

        // (b) Real 3D protruding geometric cornice ledges (middle string course y=[5.24,5.50] & parapet coping y=[7.94,8.18])
        //     + protruding lower pier impost capitals (y=[1.96,2.20] on piers) giving crisp architectural relief!
        for (int cIdx = 0; cIdx < 3; cIdx++) {
            float yLo = (cIdx == 0) ? 1.96 : ((cIdx == 1) ? 5.24 : 7.94);
            float yHi = (cIdx == 0) ? 2.20 : ((cIdx == 1) ? 5.50 : 8.18);
            float xProj = side * ((cIdx == 0) ? 3.29 : 3.26);
            float xMinC = min(xProj, xIn);
            float xMaxC = max(xProj, xIn);
            // Front vertical projection face at xProj
            if (abs(ray.x) > 0.004) {
                float rt = (xProj - eye.x) / ray.x;
                if (rt > 0.15 && rt < bestT) {
                    vec3 hp = eye + ray * rt;
                    if (hp.z > 0.0 && hp.z < 46.0 && hp.y >= yLo && hp.y <= yHi) {
                        bool onPier = (cIdx != 0) || !isSideArchOpening(hp.z + zScroll, 1.5);
                        if (onPier) {
                            bestT = rt;
                            hitKind = 1;
                            hitP = hp;
                            hitN = vec3(-side, 0.0, 0.0);
                        }
                    }
                }
            }
            // Top sunlit catch ledge & shadowed soffit underside of the protruding cornice/capital!
            if (abs(ray.y) > 0.004) {
                float yf = (ray.y < 0.0) ? yHi : yLo;
                float rt = (yf - eye.y) / ray.y;
                if (rt > 0.15 && rt < bestT) {
                    vec3 hp = eye + ray * rt;
                    if (hp.z > 0.0 && hp.z < 46.0 && hp.x >= xMinC && hp.x <= xMaxC) {
                        bool onPier = (cIdx != 0) || !isSideArchOpening(hp.z + zScroll, 1.5);
                        if (onPier) {
                            bestT = rt;
                            hitKind = 1;
                            hitP = hp;
                            hitN = vec3(0.0, (ray.y < 0.0) ? 1.0 : -1.0, 0.0);
                        }
                    }
                }
            }
        }

        // Top stone parapet deck at y = 8.18.
        if (ray.y < -0.004 && eye.y > 8.18) {
            float rt = (8.18 - eye.y) / ray.y;
            if (rt > 0.15 && rt < bestT) {
                vec3 hp = eye + ray * rt;
                if (hp.z > 0.0 && hp.z < 46.0 && hp.x >= xLo && hp.x <= xHi) {
                    bestT = rt;
                    hitKind = 1;
                    hitP = hp;
                    hitN = vec3(0.0, 1.0, 0.0);
                }
            }
        }

        // (c) Pier jambs, curved lower & upper arch barrel-vault undersides (intrados), and cypress trees along bays!
        if (ray.z > 0.04) {
            float pzStart = max(0.0, eye.z) + zScroll;
            float b0 = floor(pzStart / BAY_Z);
            int maxB = isRefl ? 5 : 8;
            for (int k = 0; k < 8; k++) {
                if (k >= maxB) { break; }
                float b = b0 + float(k);
                float bayOriginZ = b * BAY_Z - zScroll;
                if (bayOriginZ > 45.0) { break; }

                // Pier side faces (z = bayOriginZ + 0.82 and bayOriginZ + 4.58 -> the jamb walls of the lower arch!).
                for (int j = 0; j < 2; j++) {
                    float jz = bayOriginZ + ((j == 0) ? 0.82 : 4.58);
                    float jt = (jz - eye.z) / ray.z;
                    if (jt > 0.15 && jt < bestT && jz > 0.0 && jz < 46.0) {
                        vec3 jp = eye + ray * jt;
                        if (jp.x >= xLo && jp.x <= xHi && jp.y >= -0.50 && jp.y <= 2.38) {
                            bestT = jt;
                            hitKind = 1;
                            hitP = jp;
                            hitN = vec3(0.0, 0.0, (j == 0) ? 1.0 : -1.0);
                        }
                    }
                }

                // Curved lower Roman barrel-vault intrados (center cz = bayOriginZ + 2.70, cy = 2.35, R = 1.88)!
                float itT; vec3 itN; vec3 itP;
                if (hitArchIntrados(eye, ray, xLo, xHi, bayOriginZ + 2.70, 2.35, 1.88, bestT, itT, itN, itP)) {
                    bestT = itT;
                    hitKind = 2;
                    hitP = itP;
                    hitN = itN;
                }

                // Curved upper arcade intrados (traced in BOTH primary & mirror water reflections!).
                for (int u = 0; u < 2; u++) {
                    float uCz = bayOriginZ + 1.35 + 2.70 * float(u);
                    if (hitArchIntrados(eye, ray, xLo, xHi, uCz, 6.20, 0.86, bestT, itT, itN, itP)) {
                        bestT = itT;
                        hitKind = 2;
                        hitP = itP;
                        hitN = itN;
                    }
                    if (!isRefl) {
                        // Upper pier jamb faces below the upper arch springline (y in [5.48, 6.22]).
                        for (int uj = 0; uj < 2; uj++) {
                            float uJz = uCz + ((uj == 0) ? -0.86 : 0.86);
                            float uJt = (uJz - eye.z) / ray.z;
                            if (uJt > 0.15 && uJt < bestT && uJz > 0.0 && uJz < 46.0) {
                                vec3 uJp = eye + ray * uJt;
                                if (uJp.x >= xLo && uJp.x <= xHi && uJp.y >= 5.48 && uJp.y <= 6.22) {
                                    bestT = uJt;
                                    hitKind = 1;
                                    hitP = uJp;
                                    hitN = vec3(0.0, 0.0, (uj == 0) ? 1.0 : -1.0);
                                }
                            }
                        }
                    }
                }
                if (!isRefl) {

                    // Asymmetric Mediterranean cypress spires & umbrella pines crowning the upper stone parapet (y > 8.15)!
                    float bMod = wrapMod(b, 3.0);
                    float sIdx = (side < 0.0) ? 0.0 : 1.0;
                    float tSeed = hashCell(vec2(bMod + sIdx * 7.0, 19.0 + sIdx * 13.0));
                    float treeZ = bayOriginZ + 0.55 + 3.8 * tSeed;
                    float tt = (treeZ - eye.z) / ray.z;
                    if (tt > 1.0 && tt < bestT && treeZ > 1.0 && treeZ < 44.0) {
                        vec3 tp = eye + ray * tt;
                        float tx = side * (4.55 + 0.42 * (tSeed - 0.5));
                        float dx = tp.x - tx;
                        float dy = tp.y - 8.10;
                        float sway = 0.04 * sin(t + bMod * 2.1 + sIdx * 1.9) * sat(dy * 0.4);
                        if (dy > 0.0 && dy < 4.8 && abs(dx - sway) < 1.35) {
                            bool isCypress = (fract(tSeed * 3.7 + sIdx * 0.43) > 0.38);
                            bool inTree = false;
                            if (isCypress) {
                                // Tall slender Tuscan cypress flame spire!
                                float hNorm = dy / (3.6 + 1.1 * tSeed);
                                float w = (0.36 + 0.14 * tSeed) * sin(pow(sat(hNorm), 0.65) * 3.14159265) * (0.82 + 0.32 * noise2(vec2(dy * 5.0, bMod * 7.0 + sIdx * 11.0)));
                                inTree = (hNorm < 1.0 && abs(dx - sway) < w);
                            } else {
                                // Organic multi-lobe Mediterranean stone pine (asymmetric per bay & side)!
                                bool trunk = (dy < 1.95 && abs(dx - sway * 0.35 - 0.08 * sin(dy * 2.2 + sIdx)) < (0.14 - 0.03 * dy));
                                vec2 pc = vec2(dx - sway, dy - (2.15 + 0.38 * tSeed));
                                float c1 = length(vec2(pc.x * 0.88, (pc.y - 0.18) * 1.25));
                                float c2 = length(vec2((pc.x - 0.48) * 1.10, (pc.y + 0.06) * 1.35));
                                float c3 = length(vec2((pc.x + 0.46) * 1.05, (pc.y + 0.08) * 1.30));
                                float puff = min(c1, min(c2, c3));
                                float leafEdge = 0.72 + 0.24 * fbm4(vec2(dx * 5.5 + sIdx * 5.0, dy * 5.5));
                                bool crown = (puff < leafEdge);
                                inTree = trunk || crown;
                            }
                            if (inTree) {
                                bestT = tt;
                                hitKind = 4;
                                hitP = tp;
                                hitN = normalize(vec3(-side * 0.45 + dx * 0.4, 0.35, -0.78));
                            }
                        }
                    }
                }
            }
        }
    }

    // 2. Iconic distant transverse double-tier Roman aqueduct bridge crossing the canal (z = 44.0m & z = 62.0m)!
    if (ray.z > 0.05) {
        for (int br = 0; br < 2; br++) {
            float bz = (br == 0) ? 44.0 : 62.0;
            float bt = (bz - eye.z) / ray.z;
            if (bt > 1.0 && bt < bestT) {
                vec3 bp = eye + ray * bt;
                if (abs(bp.x) <= 5.5 && bp.y >= -0.50 && bp.y <= 6.80) {
                    if (!isCrossBridgeOpening(bp.x, bp.y)) {
                        bestT = bt;
                        hitKind = 3;
                        hitP = bp;
                        hitN = vec3(0.0, 0.0, -1.0);
                    }
                }
            }
        }
    }

    hitDepth = bestT;

    if (hitKind == 1 || hitKind == 2 || hitKind == 3) {
        return shadeTravertine(hitP, hitN, ray, zScroll, t, hitKind == 3, hitKind == 2);
    }
    if (hitKind == 4) {
        float sBoost = 0.52 + 0.68 * sunlight;
        vec3 sDir = sunDirVec();
        float fTex = fbm4(vec2(hitP.x * 8.0, hitP.y * 8.0));
        float sunHit = sat(dot(hitN, sDir) * 0.7 + 0.3);
        vec3 pine = mix(vec3(0.024, 0.048, 0.018), vec3(0.115, 0.165, 0.046), fTex);
        return pine * (vec3(0.32, 0.36, 0.42) + vec3(1.85, 1.25, 0.55) * sBoost * sunHit);
    }
    return evalSky(ray, t);
}

// Flooded emerald-amber canal water with refracted submerged Roman paving stones & mirror aqueduct reflections!
vec3 shadeWater(vec3 p, vec3 ray, float t, float zScroll) {
    float pz = wrapMod(p.z + zScroll, PERIOD_Z);
    float rAmp = 0.42 + 0.80 * ripples;
    float sBoost = 0.52 + 0.68 * sunlight;
    vec3 sDir = sunDirVec();

    // Gentle breeze ripples + periodic widening concentric drop rings (0.000 loop seam!).
    vec2 adv = vec2(0.28 * cos(t), 0.34 * sin(t));
    float w1 = fbm4(vec2(p.x * 2.2, pz * 3.8) + adv);
    float w2 = noise2(vec2(p.x * 9.5, pz * 14.5) - adv * 1.5 + vec2(w1 * 1.6));
    float w3 = sin(p.z * 2.1 + p.x * 0.5 + 2.0 * t) * 0.25 + cos(p.z * 3.4 - p.x * 1.2 + 3.0 * t) * 0.15;

    // Subtle concentric ring ripples on the foreground canal surface.
    vec2 ringC = vec2(-0.55, 3.8);
    float rd = length(vec2(p.x - ringC.x, wrapMod(p.z + zScroll * 0.0, 9.0) - ringC.y));
    float ringWave = sin(rd * 26.0 - 2.0 * t) * exp(-rd * 2.4) * smoothstep(0.02, 0.25, rd);

    float nx = ((w1 - 0.5) * 0.085 + (w2 - 0.5) * 0.055 + ringWave * 0.06) * rAmp;
    float nz = ((w2 - 0.5) * 0.110 + w3 * 0.045 + ringWave * 0.06) * rAmp;
    vec3 n = normalize(vec3(nx, 1.0, nz));

    // 1. Refracted submerged Roman limestone cobbles visible through shallow emerald-olive canal water!
    vec3 refr = refract(ray, n, 0.75);
    float bedDepth = 0.72 + 0.28 * (1.0 - smoothstep(0.0, 3.2, abs(p.x)));
    vec3 bedP = p + refr * (bedDepth / max(0.15, -refr.y));
    float bedPz = wrapMod(bedP.z + zScroll, PERIOD_Z);
    vec2 slabUV = vec2(bedP.x * 1.35, bedPz * 1.35);
    slabUV.x += 0.4 * floor(slabUV.y);
    vec2 sf = abs(fract(slabUV) - vec2(0.5));
    float sJoint = smoothstep(0.42, 0.49, max(sf.x, sf.y));
    float sId = hashCell(floor(slabUV));
    vec3 bedStone = mix(vec3(0.06, 0.075, 0.040), vec3(0.22, 0.20, 0.115), sId) * (1.0 - 0.65 * sJoint);
    float waterClarity = exp(-0.14 * length(p.xz));
    vec3 waterBody = mix(vec3(0.024, 0.052, 0.032), bedStone * (0.45 + 0.55 * sBoost), waterClarity * 0.72);

    // 2. Real analytic mirror reflection of both stone aqueduct tiers, cross-bridge, cypress & golden sky!
    vec3 bounce = reflect(ray, n);
    bounce.y = max(0.014, bounce.y);
    bounce = normalize(bounce);
    float rDepth = 65.0;
    vec3 reflCol = traceAqueduct(p + vec3(0.0, 0.015, 0.0), bounce, 65.0, zScroll, t, true, rDepth);
    float rFog = 1.0 - exp(-max(0.0, rDepth - 6.0) * (0.010 + 0.018 * mist));
    reflCol = mix(reflCol, vec3(0.75, 0.58, 0.36) * sBoost, rFog * 0.72);

    // Golden sun glint sparkling on rippled canal crests.
    float glint = pow(sat(dot(bounce, sDir)), 48.0) * 0.45 + pow(sat(dot(bounce, sDir)), 220.0) * 1.15;
    reflCol += vec3(1.85, 1.32, 0.62) * sBoost * glint;

    float nDotV = sat(dot(n, -ray));
    float fres = mix(0.14, 0.90, pow(1.0 - nDotV, 3.0));
    return mix(waterBody, reflCol, fres);
}

// Golden dusk river mist & slanting volumetric sunbeams streaming through the left Roman aqueduct arches!
vec3 applyAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float t, float zScroll) {
    float sBoost = 0.52 + 0.68 * sunlight;
    vec3 sDir = sunDirVec();
    float d = max(0.0, min(depth, 68.0) - 6.0);
    float tau = d * (0.0048 + 0.0105 * mist);
    float sunAlign = sat(dot(ray, sDir));
    vec3 fogCool = vec3(0.28, 0.31, 0.35);
    vec3 fogGold = vec3(0.92, 0.68, 0.38) * sBoost;
    vec3 fogCol = mix(fogCool, fogGold, 0.40 + 0.60 * pow(sunAlign, 2.0));
    vec3 outCol = mix(col, fogCol, 1.0 - exp(-tau));

    // Low luminous river mist hugging the water surface around the flooded pier bases + slanting golden arch beams!
    if (ray.z > 0.15) {
        float beamAcc = 0.0;
        float mistAcc = 0.0;
        float startBay = floor((eye.z + zScroll) / BAY_Z);
        for (int k = 0; k < 5; k++) {
            float b = startBay + float(k);
            float bz = (b + 0.5) * BAY_Z - zScroll;
            float bt = (bz - eye.z) / max(0.12, ray.z);
            if (bt > 1.2 && bt < depth && bz < 36.0) {
                vec2 bp = eye.xy + ray.xy * bt;
                // Slanting golden sunbeam pouring diagonally down-right from each left-side arch (-3.45, 2.8)!
                float diag = (bp.x + 3.2) * 0.34 + (bp.y - 2.6) * 0.94;
                float shaft = exp(-sq((diag - 0.15) * 2.4)) + 0.55 * exp(-sq((diag + 0.55) * 3.2));
                float xMask = smoothstep(-3.6, -2.2, bp.x) * (1.0 - smoothstep(0.4, 2.8, bp.x));
                float yMask = smoothstep(0.0, 0.55, bp.y) * (1.0 - smoothstep(2.6, 4.2, bp.y));
                float shimmer = 0.78 + 0.22 * noise2(vec2(bp.x * 1.6 + 0.25 * cos(t), bp.y * 1.8 - 0.20 * sin(t)));
                beamAcc += shaft * xMask * yMask * shimmer * exp(-0.055 * bt) * 0.19;

                // Soft glowing water-surface mist drifting past the left piers.
                float lowM = exp(-sq((bp.y - 0.32) * 2.5)) * smoothstep(-3.6, -1.2, bp.x) * (1.0 - smoothstep(1.0, 3.4, bp.x));
                float mTex = fbm4(vec2(bp.x * 0.9 + 0.30 * sin(t), wrapMod(bz + zScroll, PERIOD_Z) * 0.4 + 0.25 * cos(t)));
                mistAcc += lowM * mTex * exp(-0.050 * bt) * 0.16;
            }
        }
        outCol += vec3(1.28, 0.92, 0.44) * sBoost * beamAcc * (0.35 + 0.65 * mist);
        outCol += vec3(0.88, 0.74, 0.48) * sBoost * mistAcc * (0.30 + 0.70 * mist);
    }

    return outCol;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718 * fract(time);
    float zScroll = fract(time) * PERIOD_Z;
    vec3 eye = camera(t);
    vec3 ray = viewRay(uv, t);

    float waterT = 120.0;
    if (ray.y < -0.001 && eye.y > 0.0) {
        float wt = eye.y / (-ray.y);
        if (wt < 66.0) { waterT = wt; }
    }

    float archDepth = 68.0;
    vec3 archCol = traceAqueduct(eye, ray, min(waterT + 0.05, 68.0), zScroll, t, false, archDepth);

    float depth = archDepth;
    vec3 col = archCol;
    if (waterT < archDepth && waterT < 66.0) {
        depth = waterT;
        col = shadeWater(eye + ray * waterT, ray, t, zScroll);
    }

    col = applyAtmosphere(eye, ray, col, depth, t, zScroll);
    return vec4(max(col, vec3(0.0)), depth);
}

void main() { fragColor = draw(v_texCoord); }

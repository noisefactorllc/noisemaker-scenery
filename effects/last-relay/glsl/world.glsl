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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float scan;
uniform float ion;
uniform highp sampler2D landTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D skyTex;
in vec2 v_texCoord;
out vec4 fragColor;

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

vec3 camera() {
    return vec3(-0.35 + 2.4 * (travel - 0.5), 1.05 + 0.48 * (altitude - 0.5), -2.05 + 2.2 * (approach - 0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv - vec2(0.5)) * resolution / min(resolution.y, resolution.x * 1.24);
    vec2 yz = turn(vec2(film.y, 1.01), -(0.202 - 0.035 * (altitude - 0.5)));
    vec2 xz = turn(vec2(film.x, yz.y), 0.14 * (travel - 0.5));
    return normalize(vec3(xz.x, yz.x, xz.y));
}

vec3 stormDir() { return normalize(vec3(0.42, 0.38, 0.82)); }

vec2 stormSurges(float t) {
    float s1 = pow(sat(0.46 + 0.54 * sin(t - 0.45) + 0.24 * sin(3.0 * t + 0.55)), 2.8);
    float s2 = pow(sat(0.42 + 0.58 * cos(2.0 * t + 1.05)), 3.6);
    return vec2(s1, s2);
}

vec4 landAt(vec2 p) {
    vec2 px = clamp(p / 0.125 + vec2(255.5, 47.5), vec2(0.0), vec2(510.999, 510.999));
    ivec2 i = ivec2(floor(px));
    vec2 f = fract(px);
    return mix(mix(texelFetch(landTex, i, 0), texelFetch(landTex, i + ivec2(1, 0), 0), f.x),
               mix(texelFetch(landTex, i + ivec2(0, 1), 0), texelFetch(landTex, i + ivec2(1, 1), 0), f.x), f.y);
}

vec4 sampleSkyDome(vec3 ray) {
    float az = atan(ray.x, max(0.01, ray.z));
    float el = asin(clamp(ray.y, -0.99, 0.99));
    vec2 uv = vec2(az / 3.14159265 + 0.5, (el + 0.06) / 1.18);
    vec2 px = clamp(uv * vec2(512.0, 256.0) - vec2(0.5), vec2(0.0), vec2(510.999, 254.999));
    ivec2 i = ivec2(floor(px));
    vec2 f = fract(px);
    return mix(mix(texelFetch(skyTex, i, 0), texelFetch(skyTex, i + ivec2(1, 0), 0), f.x),
               mix(texelFetch(skyTex, i + ivec2(0, 1), 0), texelFetch(skyTex, i + ivec2(1, 1), 0), f.x), f.y);
}

float boltProfile(float s, float seed, float t) {
    float p1 = noise2(vec2(s * 7.5 + seed, 1.3 + 0.22 * sin(t))) - 0.5;
    float p2 = noise2(vec2(s * 21.0 + seed * 2.1, 4.7 + 0.35 * cos(t))) - 0.5;
    float p3 = noise2(vec2(s * 54.0 + seed * 3.7, 9.2 + 0.25 * sin(2.0 * t))) - 0.5;
    return p1 * 0.14 + p2 * 0.048 + p3 * 0.015;
}

float boltSegment(vec2 slope, vec2 a, vec2 b, float seed, float width, float t) {
    vec2 ab = b - a;
    float len2 = max(0.0001, dot(ab, ab));
    float u = dot(slope - a, ab) / len2;
    if (u < -0.04 || u > 1.04) { return 0.0; }
    float uc = sat(u);
    vec2 perp = normalize(vec2(-ab.y, ab.x));
    float jag = boltProfile(uc, seed, t) * smoothstep(0.0, 0.08, uc) * (1.0 - 0.32 * uc);
    vec2 pt = mix(a, b, uc) + perp * jag;
    float dist = length(slope - pt);
    float endFade = smoothstep(-0.04, 0.03, u) * (1.0 - smoothstep(0.94, 1.04, u));
    float core = exp(-dist / max(0.0007, width));
    float halo = 0.28 * exp(-dist / max(0.004, width * 8.0));
    return (core + halo) * endFade;
}

vec3 evalLightning(vec3 ray, float t) {
    if (ray.z <= 0.15 || ray.y < -0.02) { return vec3(0.0); }
    vec2 slope = ray.xy / max(0.24, ray.z + 0.14);
    vec2 surges = stormSurges(t);
    float amp1 = (0.20 + 0.80 * ion) * (0.34 + 1.75 * surges.x);
    float amp2 = (0.16 + 0.84 * ion) * (0.20 + 1.25 * surges.y);

    float mainBolt = boltSegment(slope, vec2(0.45, 0.59), vec2(0.56, 0.04), 3.1, 0.0028, t);
    float forkL = boltSegment(slope, vec2(0.43, 0.44), vec2(0.04, 0.26), 11.4, 0.0018, t) * 0.78;
    float forkL2 = boltSegment(slope, vec2(0.24, 0.35), vec2(0.12, 0.17), 53.1, 0.0013, t) * 0.48;
    float forkR = boltSegment(slope, vec2(0.49, 0.49), vec2(0.86, 0.29), 19.7, 0.0016, t) * 0.65;
    float forkLow = boltSegment(slope, vec2(0.51, 0.30), vec2(0.34, 0.13), 27.3, 0.0014, t) * 0.56;
    float b1 = (mainBolt + forkL + forkL2 + forkR + forkLow) * amp1;

    float distBolt = boltSegment(slope, vec2(-0.08, 0.21), vec2(-0.12, 0.02), 41.2, 0.0017, t);
    float b2 = distBolt * amp2 * 0.78;

    vec3 coreCol = vec3(2.8, 4.0, 2.9);
    vec3 plasmaCol = vec3(0.50, 1.32, 0.62);
    float total = b1 + b2;
    return plasmaCol * total + coreCol * pow(sat(total * 0.65), 2.2) * 1.65;
}

vec3 evalSkyAndRidges(vec3 eye, vec3 ray, float t, bool includeLightning) {
    vec4 dome = sampleSkyDome(ray);
    vec3 col = dome.rgb;
    if (includeLightning) {
        col += evalLightning(ray, t);
    }
    vec2 slope = ray.xy / max(0.18, ray.z);
    vec2 surges = stormSurges(t);
    float flash = (0.30 + 0.70 * ion) * (0.42 + 1.35 * surges.x + 0.48 * surges.y);
    vec3 hazeCol = vec3(0.165, 0.210, 0.165) * (0.72 + 0.42 * flash);

    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float zLayer = 150.0 - fi * 38.0;
        float wx = eye.x + slope.x * (zLayer - eye.z);
        float ridge = (0.042 + 0.112 * fbm4(vec2(wx * 0.032, 13.7 + fi * 19.3)) - 0.017 * fi);
        float top = ridge - slope.y;
        if (top > -0.002) {
            float mask = smoothstep(-0.0015, 0.002, top);
            float crest = exp(-max(0.0, top) * 38.0);
            vec3 hillDark = vec3(0.015, 0.030, 0.021) * (1.0 - 0.12 * fi);
            vec3 hill = mix(hillDark, hazeCol, 0.66 - 0.18 * fi);
            hill += vec3(0.32, 0.56, 0.30) * crest * (0.20 + 0.42 * flash);
            col = mix(col, hill, mask);
        }
    }
    return col;
}

struct Hit {
    float t;
    vec3 n;
    int kind; // 0=none, 1=steelRib/strut/turret, 2=panel, 3=concretePlinth, 4=beacon, 5=cable, 6=moss
    vec3 tag; // (u, v, dishIndex)
    vec3 lp;  // local rigid shading coordinates (dish-space for moving parts, pedestal-space for static)
};

vec2 intersectBox(vec3 ro, vec3 rd, vec3 halfExt, out vec3 outN) {
    vec3 inv = vec3(1.0) / (rd + vec3(1e-8));
    vec3 t0 = (-halfExt - ro) * inv;
    vec3 t1 = (halfExt - ro) * inv;
    vec3 tMin = min(t0, t1);
    vec3 tMax = max(t0, t1);
    float nearT = max(tMin.x, max(tMin.y, tMin.z));
    float farT = min(tMax.x, min(tMax.y, tMax.z));
    outN = vec3(0.0, 1.0, 0.0);
    if (nearT == tMin.x) { outN = vec3(-sign(rd.x), 0.0, 0.0); }
    else if (nearT == tMin.y) { outN = vec3(0.0, -sign(rd.y), 0.0); }
    else { outN = vec3(0.0, 0.0, -sign(rd.z)); }
    return vec2(nearT, farT);
}

float intersectCapsule(vec3 ro, vec3 rd, vec3 pa, vec3 pb, float ra, out vec3 outN) {
    vec3 ba = pb - pa;
    vec3 oa = ro - pa;
    float baba = dot(ba, ba);
    float bard = dot(ba, rd);
    float baoa = dot(ba, oa);
    float rdoa = dot(rd, oa);
    float oaoa = dot(oa, oa);
    float a = baba - bard * bard;
    float b = baba * rdoa - baoa * bard;
    float c = baba * oaoa - baoa * baoa - ra * ra * baba;
    float h = b * b - a * c;
    outN = vec3(0.0, 1.0, 0.0);
    if (h >= 0.0) {
        float t = (-b - sqrt(h)) / max(1e-6, a);
        float y = baoa + t * bard;
        if (y > 0.0 && y < baba && t > 0.05) {
            vec3 p = ro + rd * t;
            outN = normalize((p - pa - ba * (y / baba)) / ra);
            return t;
        }
    }
    return -1.0;
}

int evalBowlMask(vec2 lpXY, float R, int d, int shell) {
    float r = length(lpXY);
    float rn = r / R;
    if (rn > 1.0) { return 0; }
    if (rn < 0.17) { return 1; }

    float ang = atan(lpXY.y, lpXY.x);
    float uAng = fract(ang / 6.28318530718);

    // 24 curved radial ribs + 4 main heavy structural spars.
    float ribArc = abs(fract(uAng * 24.0) - 0.5) * 6.28318530718 * rn;
    float mainArc = abs(fract(uAng * 4.0) - 0.5) * 6.28318530718 * rn;
    float ribW = (shell == 0) ? (0.019 + 0.007 * rn) : (0.023 + 0.008 * rn);
    bool isRib = (ribArc < ribW) || (mainArc < 0.038 + 0.008 * rn);

    // 7 concentric purlin rings + crisp structural rim flange.
    float ringCell = abs(fract(rn * 6.0 + 0.08) - 0.5);
    bool isRing = (ringCell < 0.050) || (rn > 0.962);

    // Open rear space-frame diagonal truss webbing.
    bool isTruss = false;
    if (shell == 1 && rn > 0.20 && rn < 0.96) {
        float d1 = abs(fract(uAng * 24.0 + rn * 5.0) - 0.5) * rn;
        float d2 = abs(fract(uAng * 24.0 - rn * 5.0) - 0.5) * rn;
        isTruss = (min(d1, d2) < 0.020);
    }

    if (isRib || isRing || isTruss) { return 1; }

    // Corroded remaining sheet-metal plates (~28% remaining on front shell, ragged rust holes).
    if (shell == 0) {
        float sectorId = floor(uAng * 24.0);
        float ringId = floor(rn * 6.0);
        float pSeed = hashCell(vec2(sectorId + float(d) * 37.0, ringId + float(d) * 19.0));
        float tear = fbm4(lpXY * (2.4 / R) + vec2(float(d) * 7.3, 3.1));
        float survive = pSeed + 0.44 * (tear - 0.5);
        if (survive > 0.67 || (rn < 0.30 && survive > 0.50)) {
            return 2;
        }
        if ((d == 0 || d == 3) && rn > 0.85 && lpXY.y < -0.22 * R && tear > 0.50) {
            return 6;
        }
    }
    return 0;
}

Hit intersectDish(vec3 eye, vec3 ray, int d, float t, bool isRefl, Hit best) {
    vec4 row0 = texelFetch(poseTex, ivec2(0, d * 4 + 0), 0);
    vec4 row1 = texelFetch(poseTex, ivec2(0, d * 4 + 1), 0);
    vec4 row2 = texelFetch(poseTex, ivec2(0, d * 4 + 2), 0);
    vec4 row3 = texelFetch(poseTex, ivec2(0, d * 4 + 3), 0);

    vec3 boundC = row3.xyz;
    float boundR = row3.w;
    vec3 oc = eye - boundC;
    float bb = dot(oc, ray);
    float cc = dot(oc, oc) - boundR * boundR;
    if (bb > 0.0 && cc > 0.0) { return best; }
    float disc = bb * bb - cc;
    if (disc < 0.0) { return best; }
    float tNearSphere = -bb - sqrt(disc);
    if (tNearSphere > best.t) { return best; }

    vec3 hub = row0.xyz;
    float R = row0.w;
    vec3 axis = row1.xyz;
    float focal = row1.w;
    vec3 right = row2.xyz;
    float groundY = row2.w;
    vec3 dishUp = cross(axis, right);
    vec3 pivot = hub - axis * (0.14 * R);

    vec3 rel = eye - hub;
    vec3 lo = vec3(dot(rel, right), dot(rel, dishUp), dot(rel, axis));
    vec3 ld = vec3(dot(ray, right), dot(ray, dishUp), dot(ray, axis));
    float k = 1.0 / (4.0 * focal);

    // 1. Double-shell analytic skeletal paraboloid (front concave + rear space-frame truss).
    int maxShell = isRefl ? 1 : 2;
    for (int shell = 0; shell < 2; shell++) {
        if (shell >= maxShell) { break; }
        float zOff = (shell == 0) ? 0.0 : (-0.088 * R);
        float A = k * (ld.x * ld.x + ld.y * ld.y);
        float B = 2.0 * k * (lo.x * ld.x + lo.y * ld.y) - ld.z;
        float C = k * (lo.x * lo.x + lo.y * lo.y) - lo.z + zOff;

        float r0 = -1.0;
        float r1 = -1.0;
        if (A < 1e-6) {
            if (abs(B) > 1e-6) { r0 = -C / B; }
        } else {
            float det = B * B - 4.0 * A * C;
            if (det >= 0.0) {
                float sqDet = sqrt(det);
                r0 = (-B - sqDet) / (2.0 * A);
                r1 = (-B + sqDet) / (2.0 * A);
            }
        }

        for (int ri = 0; ri < 2; ri++) {
            float rt = (ri == 0) ? r0 : r1;
            if (rt <= 0.08 || rt >= best.t) { continue; }
            vec3 lp = lo + ld * rt;
            int hitKind = evalBowlMask(lp.xy, R, d, shell);
            if (hitKind > 0) {
                vec3 ln = normalize(vec3(2.0 * k * lp.x, 2.0 * k * lp.y, -1.0));
                if (dot(ln, ld) > 0.0) { ln = -ln; }
                vec3 wn = normalize(right * ln.x + dishUp * ln.y + axis * ln.z);
                best.t = rt;
                best.n = wn;
                best.kind = hitKind;
                best.tag = vec3(lp.x / R, lp.y / R, float(d) + float(shell) * 0.5);
                best.lp = lp;
            }
        }
    }

    // 2. Crisp thin outer steel rim flange (replaces thick tire skirt).
    float rimA = dot(ld.xy, ld.xy);
    if (rimA > 1e-6) {
        float rimB = 2.0 * dot(lo.xy, ld.xy);
        float rimC = dot(lo.xy, lo.xy) - R * R;
        float rimD = rimB * rimB - 4.0 * rimA * rimC;
        if (rimD >= 0.0) {
            float sqD = sqrt(rimD);
            float zRimTop = k * R * R + 0.016 * R;
            float zRimBot = k * R * R - 0.036 * R;
            for (int ri = 0; ri < 2; ri++) {
                float rt = (ri == 0) ? ((-rimB - sqD) / (2.0 * rimA)) : ((-rimB + sqD) / (2.0 * rimA));
                if (rt > 0.08 && rt < best.t) {
                    vec3 lp = lo + ld * rt;
                    if (lp.z >= zRimBot && lp.z <= zRimTop) {
                        vec3 ln = normalize(vec3(lp.x, lp.y, 0.0));
                        if (dot(ln, ld) > 0.0) { ln = -ln; }
                        best.t = rt;
                        best.n = normalize(right * ln.x + dishUp * ln.y + axis * ln.z);
                        best.kind = 1;
                        best.tag = vec3(lp.x / R, lp.z / R, float(d));
                        best.lp = lp;
                    }
                }
            }
        }
    }

    // 3. Quad feed struts + receiver canister + crimson aircraft warning beacon.
    vec3 feedTip = vec3(0.0, 0.0, focal);
    if (!isRefl || d == 0 || d == 3) {
        float strutR = 0.019 * R;
        float anchorR = 0.68 * R;
        float anchorZ = k * anchorR * anchorR;
        for (int m = 0; m < 4; m++) {
            float ma = 0.785398 + float(m) * 1.5707963;
            vec3 pa = vec3(cos(ma) * anchorR, sin(ma) * anchorR, anchorZ);
            vec3 ln;
            float rt = intersectCapsule(lo, ld, pa, feedTip, strutR, ln);
            if (rt > 0.08 && rt < best.t) {
                best.t = rt;
                best.n = normalize(right * ln.x + dishUp * ln.y + axis * ln.z);
                best.kind = 1;
                best.tag = vec3(float(m) * 0.25, rt * 0.1, float(d));
                best.lp = lo + ld * rt;
            }
        }
    }

    vec3 canN;
    float canT = intersectCapsule(lo, ld, vec3(0.0, 0.0, focal - 0.075 * R), vec3(0.0, 0.0, focal + 0.065 * R), 0.052 * R, canN);
    if (canT > 0.08 && canT < best.t) {
        best.t = canT;
        best.n = normalize(right * canN.x + dishUp * canN.y + axis * canN.z);
        best.kind = 1;
        best.tag = vec3(0.5, 0.5, float(d));
        best.lp = lo + ld * canT;
    }

    vec3 spireN;
    float spireT = intersectCapsule(lo, ld, vec3(0.0, 0.0, focal + 0.060 * R), vec3(0.0, 0.0, focal + 0.135 * R), 0.013 * R, spireN);
    if (spireT > 0.08 && spireT < best.t) {
        best.t = spireT;
        best.n = normalize(right * spireN.x + dishUp * spireN.y + axis * spireN.z);
        best.kind = 1;
        best.tag = vec3(0.5, 0.8, float(d));
        best.lp = lo + ld * spireT;
    }

    vec3 bcLocal = vec3(0.0, 0.0, focal + 0.145 * R);
    float bcRad = 0.028 * R;
    vec3 boc = lo - bcLocal;
    float bcb = dot(boc, ld);
    float bcc = dot(boc, boc) - bcRad * bcRad;
    float bcd = bcb * bcb - bcc;
    if (bcd >= 0.0) {
        float bt = -bcb - sqrt(bcd);
        if (bt > 0.08 && bt < best.t) {
            vec3 bn = normalize(lo + ld * bt - bcLocal);
            best.t = bt;
            best.n = normalize(right * bn.x + dishUp * bn.y + axis * bn.z);
            best.kind = 4;
            best.tag = vec3(0.0, 0.0, float(d));
            best.lp = lo + ld * bt;
        }
    }

    // 4. Tiered brutalist concrete bunker plinth, tapered steel pedestal, yoke & catwalk railing.
    float plinthTopY = pivot.y - 0.42 * R;
    float baseBoxH = max(1.15, (plinthTopY - groundY) * 0.54);
    vec3 plinthC = vec3(pivot.x, groundY + baseBoxH * 0.5 - 0.85, pivot.z);
    vec3 plinthExt = vec3(0.36 * R, baseBoxH * 0.5 + 0.85, 0.36 * R);
    vec3 boxN;
    vec2 boxHit = intersectBox(eye - plinthC, ray, plinthExt, boxN);
    if (boxHit.x > 0.08 && boxHit.x < boxHit.y && boxHit.x < best.t) {
        vec3 hp = eye + ray * boxHit.x;
        best.t = boxHit.x;
        best.n = boxN;
        best.kind = 3;
        best.tag = vec3((hp.x - plinthC.x + hp.z - plinthC.z) / R, (hp.y - groundY) / max(0.5, baseBoxH), float(d));
        best.lp = hp - vec3(pivot.x, groundY, pivot.z);
    }

    // Concrete cap slab.
    vec3 capC = vec3(pivot.x, groundY + baseBoxH + 0.048 * R, pivot.z);
    vec3 capExt = vec3(0.40 * R, 0.048 * R, 0.40 * R);
    vec3 capN;
    vec2 capHit = intersectBox(eye - capC, ray, capExt, capN);
    if (capHit.x > 0.08 && capHit.x < capHit.y && capHit.x < best.t) {
        vec3 hp = eye + ray * capHit.x;
        best.t = capHit.x;
        best.n = capN;
        best.kind = 3;
        best.tag = vec3((hp.x - capC.x) / R, 1.0, float(d));
        best.lp = hp - vec3(pivot.x, groundY, pivot.z);
    }

    // Steel pedestal turntable drum rising cleanly to pivot below bowl vertex.
    vec3 turA = vec3(pivot.x, groundY + baseBoxH + 0.08 * R, pivot.z);
    vec3 turB = vec3(pivot.x, pivot.y - 0.14 * R, pivot.z);
    vec3 turN;
    float turT = intersectCapsule(eye, ray, turA, turB, 0.21 * R, turN);
    if (turT > 0.08 && turT < best.t) {
        vec3 hp = eye + ray * turT;
        best.t = turT;
        best.n = turN;
        best.kind = 1;
        best.tag = vec3(turN.x, (hp.y - groundY) / max(1.0, plinthTopY - groundY), float(d));
        best.lp = hp - vec3(pivot.x, groundY, pivot.z);
    }

    // Compact rear elevation yoke sitting strictly behind the bowl vertex along -axis.
    vec3 yokeC = pivot - axis * (0.04 * R);
    vec3 yokeExt = vec3(0.14 * R, 0.15 * R, 0.15 * R);
    vec3 yokeN;
    vec2 yokeHit = intersectBox(eye - yokeC, ray, yokeExt, yokeN);
    if (yokeHit.x > 0.08 && yokeHit.x < yokeHit.y && yokeHit.x < best.t) {
        best.t = yokeHit.x;
        best.n = yokeN;
        best.kind = 1;
        best.tag = vec3(0.2, 0.7, float(d));
        best.lp = lo + ld * yokeHit.x;
    }

    // 5. Maintenance handrail, hero access ladder & physically anchored underside catenary cables.
    if (!isRefl && (d == 0 || d == 3)) {
        float railY = groundY + baseBoxH + 0.096 * R;
        float railH = 0.22 * R;
        vec3 railExt = vec3(0.395 * R, railH * 0.5, 0.395 * R);
        vec3 rN;
        vec2 rHit = intersectBox(eye - vec3(pivot.x, railY + railH * 0.5, pivot.z), ray, railExt, rN);
        if (rHit.x > 0.08 && rHit.x < rHit.y && rHit.x < best.t) {
            vec3 hp = eye + ray * rHit.x;
            float ry = (hp.y - railY) / railH;
            float perim = (abs(rN.x) > 0.5) ? (hp.z - pivot.z) : (hp.x - pivot.x);
            bool topBar = (ry > 0.86) || (abs(ry - 0.46) < 0.075);
            bool post = abs(fract(perim * 1.55) - 0.5) < 0.08;
            if ((abs(rN.y) < 0.5) && (topBar || post)) {
                best.t = rHit.x;
                best.n = rN;
                best.kind = 1;
                best.tag = vec3(perim, ry, float(d));
                best.lp = hp - vec3(pivot.x, groundY, pivot.z);
            }
        }

        // Steel access ladder on right-front face of Hero Dish 0 plinth.
        if (d == 0) {
            vec3 ladC = vec3(pivot.x + 0.39 * R, groundY + baseBoxH * 0.55, pivot.z - 0.14 * R);
            vec3 ladExt = vec3(0.03 * R, baseBoxH * 0.58, 0.085 * R);
            vec3 lN;
            vec2 lHit = intersectBox(eye - ladC, ray, ladExt, lN);
            if (lHit.x > 0.08 && lHit.x < lHit.y && lHit.x < best.t) {
                vec3 hp = eye + ray * lHit.x;
                float lz = abs(hp.z - ladC.z) / ladExt.z;
                bool sideRail = (lz > 0.72);
                bool rung = abs(fract(hp.y * 3.2) - 0.5) < 0.14;
                if (sideRail || rung) {
                    best.t = lHit.x;
                    best.n = lN;
                    best.kind = 1;
                    best.tag = vec3(lz, hp.y * 0.3, 0.0);
                    best.lp = hp - vec3(pivot.x, groundY, pivot.z);
                }
            }
        }

        // Sagging catenary cables draped from actual tilted lower bowl rim to the pedestal turret.
        float planeZ = pivot.z - 0.08 * R;
        if (abs(ray.z) > 0.05) {
            float ct = (planeZ - eye.z) / ray.z;
            if (ct > 0.08 && ct < best.t) {
                vec3 cp = eye + ray * ct;
                float u = (cp.x - pivot.x) / R;
                float v = (cp.y - pivot.y) / R;
                if (u > -0.82 && u < 0.98 && v > -0.92 && v < 0.35) {
                    float minDist = 10.0;
                    int cableKind = 5;
                    // Anchor cables along the lower rim curve of the tilted dish back toward the turret.
                    vec3 rimLow = hub + dishUp * (-0.92 * R) + axis * (k * 0.85 * R * R);
                    vec3 rimMidR = hub + right * (0.68 * R) + dishUp * (-0.65 * R) + axis * (k * 0.88 * R * R);
                    vec3 rimMidL = hub + right * (-0.62 * R) + dishUp * (-0.68 * R) + axis * (k * 0.85 * R * R);
                    vec2 pTur = vec2(0.0, -0.34);
                    vec2 pLow = vec2((rimLow.x - pivot.x) / R, (rimLow.y - pivot.y) / R);
                    vec2 pMidR = vec2((rimMidR.x - pivot.x) / R, (rimMidR.y - pivot.y) / R);
                    vec2 pMidL = vec2((rimMidL.x - pivot.x) / R, (rimMidL.y - pivot.y) / R);

                    for (int cIdx = 0; cIdx < 3; cIdx++) {
                        vec2 aPt = (cIdx == 0) ? pMidL : ((cIdx == 1) ? pLow : pTur);
                        vec2 bPt = (cIdx == 0) ? pTur : ((cIdx == 1) ? pMidR : pMidR);
                        float xMin = min(aPt.x, bPt.x);
                        float xMax = max(aPt.x, bPt.x);
                        if (u >= xMin && u <= xMax && (xMax - xMin) > 0.06) {
                            float s = (u - aPt.x) / (bPt.x - aPt.x);
                            float fc = float(cIdx);
                            float sway = 0.038 * sin(t + fc * 1.9 + float(d)) + 0.018 * cos(2.0 * t - fc * 2.1);
                            float sag = (0.18 + 0.09 * fc + sway) * 4.0 * s * (1.0 - s);
                            float cy = mix(aPt.y, bPt.y, s) - sag;
                            float dCab = abs(v - cy);
                            if (dCab < minDist) { minDist = dCab; cableKind = 5; }
                        }
                    }

                    // Hanging wet moss tendrils clinging under the lower curved rim.
                    float xL = min(pMidL.x, pLow.x);
                    float xR = max(pMidR.x, pLow.x);
                    if (u > xL && u < xR) {
                        float mCell = fract(u * 16.0 + float(d) * 3.1);
                        float mId = hashCell(vec2(floor(u * 16.0), float(d) * 17.0));
                        if (mId > 0.46) {
                            float fracU = sat((u - xL) / max(0.1, xR - xL));
                            float rimY = mix(mix(pMidL.y, pLow.y, sat(fracU * 2.0)), pMidR.y, sat(fracU * 2.0 - 1.0));
                            float mLen = 0.14 + 0.24 * sq(mId);
                            float swayX = 0.09 * sin(t * 2.0 + mId * 19.0) * sat((rimY - v) / max(0.05, mLen));
                            float dx = abs(mCell - 0.5 - swayX);
                            if (v < rimY && v > rimY - mLen && dx < 0.11 * (1.0 - 0.65 * (rimY - v) / mLen)) {
                                minDist = 0.0;
                                cableKind = 6;
                            }
                        }
                    }

                    float thick = (d == 0) ? 0.008 : 0.010;
                    if (minDist < thick) {
                        best.t = ct;
                        best.n = normalize(vec3(0.0, 0.25, -1.0));
                        best.kind = cableKind;
                        best.tag = vec3(u, v, float(d));
                        best.lp = cp - pivot;
                    }
                }
            }
        }
    }

    return best;
}

Hit traceDishes(vec3 eye, vec3 ray, float tMax, float t, bool isRefl) {
    Hit best;
    best.t = tMax;
    best.n = vec3(0.0, 1.0, 0.0);
    best.kind = 0;
    best.tag = vec3(0.0);
    best.lp = vec3(0.0);
    for (int d = 0; d < 6; d++) {
        best = intersectDish(eye, ray, d, t, isRefl, best);
    }
    return best;
}

float traceTerrain(vec3 eye, vec3 ray, float tMax) {
    float limit = min(tMax, 68.0);
    float d = 0.28;
    float last = 0.0;
    for (int k = 0; k < 56; k++) {
        d = min(d, limit);
        vec3 p = eye + ray * d;
        float h = p.y - landAt(p.xz).r;
        if (h < 0.0) {
            for (int i = 0; i < 6; i++) {
                float mid = 0.5 * (last + d);
                vec3 pm = eye + ray * mid;
                if (pm.y > landAt(pm.xz).r) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit) { break; }
        last = d;
        d += max(0.08 + d * 0.052, h * 0.60);
    }
    return tMax;
}

vec3 shadeDishHit(vec3 p, vec3 ray, Hit h, float t) {
    vec2 surges = stormSurges(t);
    float flash = (0.30 + 0.70 * ion) * (0.42 + 1.35 * surges.x + 0.48 * surges.y);
    vec3 lDir = stormDir();
    vec3 stormLight = vec3(0.74, 1.00, 0.68) * (0.64 + 1.12 * flash);
    vec3 ambSky = vec3(0.24, 0.285, 0.24) * (0.86 + 0.38 * flash);

    if (h.kind == 4) {
        float pulse = 0.72 + 0.28 * sin(2.0 * t + h.tag.z * 1.9);
        float centerGlow = 0.55 + 0.45 * sat(abs(dot(h.n, ray)));
        return vec3(18.0, 0.45, 0.16) * pulse * centerGlow;
    }

    float nDotL = sat(dot(h.n, lDir));
    float backRim = sat(dot(-h.n, lDir)) * 0.30;
    float fres = sq(sq(1.0 - sat(abs(dot(h.n, ray)))));
    vec3 refl = reflect(ray, h.n);
    float spec = pow(sat(dot(refl, lDir)), 40.0);

    vec3 sp = h.lp;
    float micro = fbm4(sp.xy * 4.2 + sp.zy * 3.4);
    float rust = smoothstep(0.36, 0.74, fbm4(sp.xz * 2.5 + vec2(sp.y * 3.0, h.tag.z * 5.0)));
    float wet = 0.35 + 0.65 * noise2(sp.xy * 20.0 + sp.z * 8.0);

    vec3 col = vec3(0.0);
    if (h.kind == 1 || h.kind == 5) {
        vec3 darkSteel = vec3(0.068, 0.078, 0.072);
        vec3 rustIron = vec3(0.245, 0.115, 0.048);
        vec3 base = mix(darkSteel, rustIron, 0.56 * rust) * (0.48 + 0.78 * micro);
        float skyHemi = 0.44 + 0.42 * sat(h.n.y) + 0.24 * sat(-h.n.z);
        col = base * (ambSky * skyHemi + stormLight * (0.12 + 0.86 * nDotL + backRim));
        col += stormLight * (0.28 * fres + 0.88 * spec * wet) * (0.35 + 0.65 * micro);
    } else if (h.kind == 2) {
        vec3 galv = vec3(0.185, 0.205, 0.182);
        vec3 rustPatch = vec3(0.255, 0.118, 0.048);
        float corrug = 0.80 + 0.20 * sin(h.tag.x * 115.0 + h.tag.y * 115.0);
        vec3 base = mix(galv, rustPatch, 0.64 * rust) * corrug * (0.50 + 0.78 * micro);
        float mossEdge = smoothstep(0.54, 0.82, fbm4(sp.xy * 4.5 + vec2(3.2))) * sat(-h.tag.y + 0.32);
        base = mix(base, vec3(0.095, 0.128, 0.042), 0.58 * mossEdge);
        float skyHemi = 0.46 + 0.42 * sat(h.n.y) + 0.24 * sat(-h.n.z);
        col = base * (ambSky * skyHemi + stormLight * (0.14 + 0.88 * nDotL));
        col += stormLight * (0.22 * fres + 0.56 * spec * wet);
    } else if (h.kind == 3) {
        float bands = 0.76 + 0.24 * smoothstep(0.04, 0.13, abs(fract(sp.y * 1.45) - 0.5));
        float streak = smoothstep(0.40, 0.78, fbm4(vec2(h.tag.x * 10.0, sp.y * 0.75)));
        vec3 concrete = vec3(0.325, 0.338, 0.308) * bands * (0.54 + 0.72 * micro);
        concrete = mix(concrete, vec3(0.245, 0.105, 0.042), 0.52 * streak * smoothstep(0.28, 1.0, h.tag.y));
        float baseMoss = (1.0 - smoothstep(0.05, 0.62, h.tag.y)) * smoothstep(0.26, 0.72, micro);
        float topMoss = smoothstep(0.55, 0.92, h.n.y) * smoothstep(0.22, 0.68, micro);
        vec3 mossCol = vec3(0.115, 0.148, 0.046) * (0.62 + 0.72 * micro);
        vec3 base = mix(concrete, mossCol, sat(baseMoss * 0.84 + topMoss * 0.90));
        float groundAO = 0.38 + 0.62 * smoothstep(0.0, 0.50, h.tag.y);
        float frontFill = 0.56 * sat(-h.n.z) + 0.24 * sat(h.n.x);
        col = base * groundAO * (ambSky * (0.68 + 0.44 * sat(h.n.y) + frontFill) + stormLight * (0.12 + 0.84 * nDotL));
        col += stormLight * 0.11 * fres * wet;
    } else {
        vec3 moss = mix(vec3(0.068, 0.095, 0.028), vec3(0.195, 0.228, 0.068), micro);
        col = moss * (ambSky * 0.95 + stormLight * (0.24 + 0.74 * nDotL + 0.32 * fres));
    }

    int di = int(floor(h.tag.z + 0.01));
    vec4 r0 = texelFetch(poseTex, ivec2(0, di * 4 + 0), 0);
    vec4 r1 = texelFetch(poseTex, ivec2(0, di * 4 + 1), 0);
    vec3 beaconPos = r0.xyz + r1.xyz * (r1.w + 0.145 * r0.w);
    float bDist = length(p - beaconPos);
    float pulse = 0.72 + 0.28 * sin(2.0 * t + float(di) * 1.9);
    col += vec3(0.45, 0.022, 0.008) * pulse * exp(-2.4 * bDist) * (0.25 + 0.75 * sat(dot(h.n, normalize(beaconPos - p))));

    return col;
}

vec3 shadeGround(vec3 p, vec3 ray, float t) {
    float e = 0.13;
    vec4 c = landAt(p.xz);
    float hx = landAt(p.xz + vec2(e, 0.0)).r - landAt(p.xz - vec2(e, 0.0)).r;
    float hz = landAt(p.xz + vec2(0.0, e)).r - landAt(p.xz - vec2(0.0, e)).r;
    vec3 n = normalize(vec3(-hx, 2.0 * e, -hz));

    float broad = fbm4(p.xz * 0.65 + vec2(5.1, -2.3));
    float detail = fbm4(p.xz * 5.2 + vec2(broad * 1.8));
    float micro = noise2(p.xz * 29.0 + vec2(detail * 2.2));
    float crack = abs(noise2(p.xz * 12.5 + vec2(detail * 1.6)) - 0.5) * 2.0;
    float blade = noise2(vec2(p.x * 46.0 + 0.28 * sin(t + p.z * 0.8), p.z * 18.0));

    // Angular dark basalt facets on rock outcrops vs soft mossy turf micro-normals.
    vec3 bump = normalize(vec3((crack - 0.5) * 0.45 + (detail - 0.5) * 0.25, 1.0, (micro - 0.5) * 0.45));
    n = normalize(mix(n, bump, 0.22 + 0.22 * c.g));

    vec2 surges = stormSurges(t);
    float flash = (0.30 + 0.70 * ion) * (0.42 + 1.35 * surges.x + 0.48 * surges.y);
    vec3 lDir = stormDir();
    vec3 stormLight = vec3(0.76, 0.96, 0.72) * (0.56 + 1.02 * flash);
    vec3 ambSky = vec3(0.32, 0.35, 0.29) * (0.88 + 0.34 * flash);

    // Wet highland basalt, muted mossy olive cushions, and warm russet heather tufts.
    vec3 darkBasalt = vec3(0.115, 0.125, 0.118) * (0.34 + 0.96 * crack) * (0.64 + 0.62 * micro);
    vec3 dampPeat = vec3(0.118, 0.105, 0.058) * (0.48 + 0.86 * detail);
    vec3 mossDeep = vec3(0.145, 0.160, 0.056);
    vec3 mossGold = vec3(0.335, 0.332, 0.118);
    vec3 heather = vec3(0.295, 0.228, 0.095);
    vec3 mossCol = mix(mossDeep, mossGold, smoothstep(0.24, 0.76, detail * 0.65 + micro * 0.45));
    mossCol = mix(mossCol, heather, smoothstep(0.56, 0.85, broad) * (0.45 + 0.55 * blade)) * (0.58 + 0.70 * blade);

    float shoreWet = sat(1.0 - smoothstep(0.0, 0.26, p.y));
    float rockAmt = sat(c.g * 0.82 + smoothstep(0.52, 0.86, 1.0 - n.y) * 0.72) * (1.0 - 0.42 * smoothstep(0.45, 0.78, detail));
    vec3 base = mix(dampPeat, mossCol, sat(c.b * 1.28 + 0.28));
    base = mix(base, darkBasalt, rockAmt);
    base *= (1.0 - 0.28 * shoreWet);

    float ao = 1.0;
    for (int d = 0; d < 6; d++) {
        vec4 r0 = texelFetch(poseTex, ivec2(0, d * 4 + 0), 0);
        float dd = length(p.xz - r0.xz) / max(1.0, r0.w);
        ao *= mix(0.30, 1.0, smoothstep(0.28, 1.10, dd));
    }

    float nDotL = sat(dot(n, lDir));
    float frontOvercast = 0.28 * sat(-n.z);
    vec3 refl = reflect(ray, n);
    float spec = pow(sat(dot(refl, lDir)), 52.0 + 44.0 * rockAmt);
    float fres = sq(sq(1.0 - sat(dot(n, -ray))));
    float wetness = sat(0.10 + 0.48 * shoreWet + 0.28 * rockAmt * crack);

    vec3 col = base * ao * (ambSky * (0.56 + 0.56 * sat(n.y) + frontOvercast) + stormLight * (0.14 + 0.82 * nDotL));
    col += stormLight * spec * wetness * (0.25 + 0.55 * micro) * 0.48;
    col += sampleSkyDome(refl).rgb * fres * wetness * 0.28;
    return col;
}

vec3 waterNormal(vec2 p, float t) {
    vec2 flow = vec2(0.45 * cos(2.0 * t), 0.35 * sin(2.0 * t));
    float w1 = fbm4(p * vec2(2.6, 3.8) + flow);
    float w2 = noise2(p * vec2(7.5, 11.2) - flow * 1.3 + vec2(w1 * 1.4));
    vec2 rip = vec2(w1 - 0.5, w2 - 0.5) * vec2(0.026, 0.038);

    vec2 cell = floor(p * 1.35);
    vec2 loc = fract(p * 1.35) - vec2(0.5);
    float id = hashCell(cell);
    vec2 dropC = (vec2(id, hashCell(cell + vec2(17.0, 43.0))) - vec2(0.5)) * 0.55;
    float age = fract(time * 2.0 + id);
    vec2 dv = loc - dropC;
    float dist = length(dv);
    float ring = sin((dist - age * 0.48) * 52.0) * exp(-abs(dist - age * 0.48) * 28.0) * (1.0 - age) * smoothstep(0.0, 0.08, age);
    rip += normalize(dv + vec2(1e-4)) * ring * 0.025 * motes;

    return normalize(vec3(rip.x, 1.0, rip.y));
}

vec3 shadeWater(vec3 p, vec3 ray, float t) {
    vec4 lData = landAt(p.xz);
    float waterDepth = max(0.0, -lData.r);
    vec3 wn = waterNormal(p.xz, t);
    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.008, bounce.y);
    bounce = normalize(bounce);

    Hit rh = traceDishes(p + vec3(0.0, 0.015, 0.0), bounce, 68.0, t, true);
    vec3 skyRefl = evalSkyAndRidges(p, bounce, t, true);
    vec3 reflCol = skyRefl;
    if (rh.kind > 0) {
        vec3 rp = p + bounce * rh.t;
        vec3 dCol = shadeDishHit(rp, bounce, rh, t);
        float rFog = 1.0 - exp(-max(0.0, rh.t - 6.0) * (0.012 + 0.020 * veil));
        reflCol = mix(dCol, skyRefl, rFog);
    }

    for (int d = 0; d < 6; d++) {
        vec4 r0 = texelFetch(poseTex, ivec2(0, d * 4 + 0), 0);
        vec4 r1 = texelFetch(poseTex, ivec2(0, d * 4 + 1), 0);
        vec3 bPos = r0.xyz + r1.xyz * (r1.w + 0.145 * r0.w);
        vec3 toB = normalize(bPos - p);
        vec2 diff = vec2((bounce.x - toB.x) * 6.5, (bounce.y - toB.y) * 1.55);
        float pulse = 0.72 + 0.28 * sin(2.0 * t + float(d) * 1.9);
        float atten = 1.0 / (1.0 + 0.005 * dot(bPos - p, bPos - p));
        reflCol += vec3(3.6, 0.12, 0.04) * pulse * atten * exp(-dot(diff, diff) * 44.0);
    }

    float nDotV = sat(dot(wn, -ray));
    float fres = mix(0.12, 0.95, pow(1.0 - nDotV, 3.2));
    vec3 bogBottom = vec3(0.010, 0.018, 0.010) * (0.65 + 0.35 * exp(-waterDepth * 6.0));
    vec3 col = mix(bogBottom, reflCol, fres * smoothstep(0.0, 0.045, waterDepth + 0.018));

    float shore = 1.0 - smoothstep(0.0, 0.04, waterDepth);
    col = mix(col, vec3(0.018, 0.032, 0.014), shore * 0.45);
    return col;
}

vec3 applyAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float t) {
    vec2 surges = stormSurges(t);
    float flash = (0.30 + 0.70 * ion) * (0.42 + 1.35 * surges.x + 0.48 * surges.y);
    // Keep foreground crisp and high-contrast; let misty rain build smoothly beyond 7m.
    float d = max(0.0, min(depth, 76.0) - 6.5);

    float lowMist = exp(-max(0.0, ray.y) * 7.8) * fbm4(vec2(ray.x * 5.2 + 0.22 * cos(t), ray.y * 8.5 + 0.18 * sin(t)));
    float tau = d * (0.0075 + 0.022 * veil) * (0.72 + 0.68 * lowMist);
    vec3 fogCol = mix(vec3(0.115, 0.148, 0.120), vec3(0.26, 0.38, 0.26), 0.35 + 0.45 * sat(flash * 0.55));
    float align = exp(-2.8 * length(ray - stormDir()));
    fogCol += vec3(0.32, 0.62, 0.30) * align * (0.20 + 0.52 * flash);
    vec3 outCol = mix(col, fogCol, 1.0 - exp(-tau));

    // Crisp compact ruby obstruction beacon halos (scale-witness detail).
    for (int i = 0; i < 6; i++) {
        vec4 r0 = texelFetch(poseTex, ivec2(0, i * 4 + 0), 0);
        vec4 r1 = texelFetch(poseTex, ivec2(0, i * 4 + 1), 0);
        vec3 bPos = r0.xyz + r1.xyz * (r1.w + 0.145 * r0.w);
        vec3 toB = bPos - eye;
        float bDist = length(toB);
        vec3 bDir = toB / max(0.001, bDist);
        float angDist = length(ray - bDir) * bDist;
        float vis = smoothstep(bDist - 0.55, bDist - 0.02, depth);
        float pulse = 0.72 + 0.28 * sin(2.0 * t + float(i) * 1.9);
        float radScale = 0.078 * r0.w;
        float halo = exp(-angDist / max(0.045, radScale * 0.35)) * 1.65 + 0.18 * exp(-angDist / max(0.14, radScale * 1.6));
        outCol += vec3(3.1, 0.08, 0.025) * pulse * halo * vis * (0.65 + 0.55 * veil);
    }

    return outCol;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718 * fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);

    float waterT = 180.0;
    if (ray.y < -0.0005 && eye.y > 0.0) {
        waterT = min(64.0, eye.y / (-ray.y));
    }

    Hit dishHit = traceDishes(eye, ray, 140.0, t, false);
    float landT = traceTerrain(eye, ray, dishHit.t);

    bool hitWater = false;
    if (waterT < landT && waterT < dishHit.t && waterT < 62.0) {
        vec3 wp = eye + ray * waterT;
        if (landAt(wp.xz).r < 0.002) {
            hitWater = true;
        }
    }

    float depth = 160.0;
    vec3 col = vec3(0.0);
    if (hitWater) {
        depth = waterT;
        col = shadeWater(eye + ray * waterT, ray, t);
    } else if (landT < dishHit.t && landT < 67.8) {
        depth = landT;
        col = shadeGround(eye + ray * landT, ray, t);
    } else if (dishHit.kind > 0) {
        depth = dishHit.t;
        col = shadeDishHit(eye + ray * dishHit.t, ray, dishHit, t);
    } else {
        depth = 160.0;
        col = evalSkyAndRidges(eye, ray, t, true);
    }

    col = applyAtmosphere(eye, ray, col, depth, t);
    return vec4(max(col, vec3(0.0)), depth);
}

void main() { fragColor = draw(v_texCoord); }

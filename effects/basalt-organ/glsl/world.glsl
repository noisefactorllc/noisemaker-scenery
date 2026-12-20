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
uniform float swell;
uniform float sunlight;
uniform float mist;
uniform float motes;
uniform float focus;
uniform highp sampler2D skyTex;
in vec2 v_texCoord;
out vec4 fragColor;

const float HEX_S = 0.72;
const float HEX_RY = 1.24707658; // HEX_S * sqrt(3)
const float PERIOD_Z = 7.48245949; // 6.0 * HEX_RY (12 staggered hex rows)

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
vec2 wrapMod2(vec2 p, vec2 m) { return p - m * floor(p / m); }

vec3 camera(float t) {
    float bob = 0.09 * swell * sin(2.0 * t + 0.5);
    return vec3(1.05 * (travel - 0.5), 1.08 + 0.42 * (altitude - 0.5) + bob, 2.2 * (approach - 0.5));
}

vec3 viewRay(vec2 uv, float t) {
    vec2 film = (uv - vec2(0.5)) * resolution / min(resolution.y, resolution.x * 1.24);
    film = turn(film, 0.018 * swell * cos(t + 0.3));
    vec2 yz = turn(vec2(film.y, 1.04), -(0.075 - 0.03 * (altitude - 0.5)));
    vec2 xz = turn(vec2(film.x, yz.y), -0.09 * (travel - 0.5));
    return normalize(vec3(xz.x, yz.x, xz.y));
}

vec4 sampleSky(vec3 ray) {
    float az = atan(ray.x, max(0.01, ray.z));
    float el = asin(clamp(ray.y, -0.99, 0.99));
    vec2 uv = vec2(az / 2.4 + 0.5, (el + 0.10) / 1.15);
    vec2 px = clamp(uv * vec2(512.0, 256.0) - vec2(0.5), vec2(0.0), vec2(510.999, 254.999));
    ivec2 i = ivec2(floor(px));
    vec2 f = fract(px);
    return mix(mix(texelFetch(skyTex, i, 0), texelFetch(skyTex, i + ivec2(1, 0), 0), f.x),
               mix(texelFetch(skyTex, i + ivec2(0, 1), 0), texelFetch(skyTex, i + ivec2(1, 1), 0), f.x), f.y);
}

// Pointy-top hex distance matching lattice r = (HEX_S, HEX_RY), cell edge at 0.5 * HEX_S.
float hexDist(vec2 q) {
    vec2 a = abs(q);
    return max(a.x, a.x * 0.5 + a.y * 0.8660254);
}

vec4 hexTile(vec2 p) {
    vec2 r = vec2(HEX_S, HEX_RY);
    vec2 h = r * 0.5;
    vec2 a = wrapMod2(p, r) - h;
    vec2 b = wrapMod2(p - h, r) - h;
    vec2 gv = (dot(a, a) < dot(b, b)) ? a : b;
    return vec4(gv, p - gv);
}

float cavernCenterX(float z) {
    return 0.22 * sin(z * 0.085);
}

float cavernChannelW(float z) {
    return mix(2.50, 1.78, smoothstep(1.0, 31.5, z));
}

float archHeightAt(float ax, float z) {
    float span = mix(5.25, 2.08, smoothstep(1.0, 32.0, z));
    float crown = mix(5.65, 3.85, smoothstep(1.0, 32.0, z));
    float normX = sat(ax / max(0.5, span));
    // True curved gothic vault profile dropping cleanly into the side walls with zero flat corners.
    float gothic = sqrt(max(0.0, 1.0 - normX * normX));
    float arch = 0.72 + (crown - 0.72) * pow(gothic, 0.82);
    arch += 0.36 * (1.0 - normX) * smoothstep(18.0, 33.4, z);
    return arch;
}

// Fast cavern SDF returning vec2(sdf, dBorder) for raymarching & normals.
// Combines interlocking hexagonal basalt columns with a solid outer cliff shell so zero sky leaks through crevices.
vec2 evalCavernSdf(vec3 p, float zScroll) {
    float mouthEnd = 33.6;
    vec2 pGrid = vec2(p.x, p.z + zScroll);
    vec4 hx = hexTile(pGrid);
    vec2 gv = hx.xy;
    float centerX = hx.z;
    float centerZ = hx.w - zScroll;

    float ix = floor(hx.z / (0.5 * HEX_S) + 0.5);
    float iz = wrapMod(floor(hx.w / (0.5 * HEX_RY) + 0.5), 12.0);
    float cid = hashCell(vec2(ix, iz));
    float cid2 = hashCell(vec2(ix + 31.0, iz + 17.0));

    float cx = centerX - cavernCenterX(centerZ);
    float ax = abs(cx);
    float chanW = cavernChannelW(centerZ);

    // Solid outer volcanic rock shell sealing behind side walls and above the vaulted roof up to the cave mouth.
    float px = abs(p.x - cavernCenterX(p.z));
    float pChanW = cavernChannelW(p.z);
    float pArch = archHeightAt(px, p.z);
    float shellWall = (pChanW + 1.88) - px;
    // Drop roof shell tight against the arch lip near the mouth (z > 27m) so zero hanging stubs ever float!
    float roofPad = mix(0.32, 0.02, smoothstep(26.0, 32.5, p.z));
    float shellRoof = (pArch + roofPad) - p.y;
    float shellSdf = max(min(shellWall, shellRoof), p.z - mouthEnd);

    float hd = hexDist(gv);
    float dBorder = 0.5 * HEX_S - hd;

    float colEndZ = mouthEnd - 0.10 - cid * 0.28;
    if (centerZ > mouthEnd) {
        return vec2(shellSdf, dBorder);
    }

    // Lower stepped basalt shoreline ledges & tall organ-pipe cathedral walls.
    // Discrete terrace step depends only on invariant tile column abs(centerX) + tile hash.
    // Blend into the channel and outer wall as each column moves.
    float dWall = ax - chanW;
    float fixedTier = floor(max(0.0, (abs(centerX) - 2.10) / 0.36) + cid * 1.15);
    float shelfTop = 0.24 + fixedTier * 0.44 + (cid2 - 0.5) * 0.16;
    float wallRise = smoothstep(1.28, 1.98, dWall);
    float shoreRise = smoothstep(-0.24, 0.32, dWall);
    float colTop = mix(-1.45, mix(shelfTop, 7.6, wallRise), shoreRise);

    // Hanging fractured hexagonal ceiling stubs descending cleanly from solid vaulted roof.
    // Smoothly tuck stubs flush into the solid gothic arch lip near z=27..33m so zero sky leaks or floating specks appear!
    float archProfile = archHeightAt(ax, centerZ);
    float mouthTuck = 1.0 - smoothstep(26.5, 32.2, centerZ);
    float hangJitter = ((cid - 0.5) * 0.72 + (cid2 - 0.5) * 0.24) * mouthTuck;
    float ceilBot = max(0.85, archProfile - 0.02 + hangJitter);

    // Tightly packed hexagonal prism cross-section strictly inside Voronoi cell (0.464*0.72+0.012 = 0.346 < 0.360).
    float cleaveY = abs(fract(p.y * 0.88 + cid2 * 4.0) - 0.5);
    float groove = (1.0 - smoothstep(0.012, 0.046, cleaveY)) * 0.011;
    float dHex = hd - (0.464 * HEX_S - groove);

    vec2 dLo = vec2(dHex, p.y - colTop);
    float sLo = min(max(dLo.x, dLo.y), 0.0) + length(max(dLo, vec2(0.0))) - 0.012;

    vec2 dHi = vec2(dHex, ceilBot - p.y);
    float sHi = min(max(dHi.x, dHi.y), 0.0) + length(max(dHi, vec2(0.0))) - 0.012;

    float prismSdf = max(min(sLo, sHi), p.z - colEndZ);
    return vec2(min(prismSdf, shellSdf), dBorder);
}

float traceCavern(vec3 eye, vec3 ray, float maxDist, float zScroll, bool isRefl) {
    float t = isRefl ? 0.16 : 0.22;
    float lastT = t;
    float limit = min(maxDist, 37.5);
    int maxSteps = isRefl ? 28 : 90;
    float xzLen = max(0.18, length(ray.xz));

    for (int k = 0; k < 90; k++) {
        if (k >= maxSteps || t > limit) { break; }
        vec3 p = eye + ray * t;
        if (p.z > 34.4 || p.y < -0.45) { return maxDist; }

        // Analytic guaranteed-empty-air leap across the vaulted cavern center.
        float px = abs(p.x - cavernCenterX(p.z));
        float chanW = cavernChannelW(p.z);
        float pArch = archHeightAt(px + 0.44, p.z);
        float airX = (chanW - 0.46) - px;
        float airY = (pArch - 0.68) - p.y;
        float dAir = min(airX, airY);
        if (dAir > 0.14 && p.z < 32.8) {
            lastT = t;
            t += min(max(0.18, dAir * 0.82), max(0.16, 33.0 - p.z));
            continue;
        }

        vec2 res = evalCavernSdf(p, zScroll);
        if (res.x < 0.008) {
            float lo = lastT;
            float hi = t;
            for (int b = 0; b < 3; b++) {
                float mid = 0.5 * (lo + hi);
                if (evalCavernSdf(eye + ray * mid, zScroll).x < 0.004) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = t;
        float cellStep = max(0.080, (res.y + 0.028) / xzLen);
        t += min(max(0.036, res.x * 0.90), cellStep);
    }

    // Safety closure: if any grazing ray exhausts steps inside the cavern envelope, never leak sky!
    vec3 pEnd = eye + ray * min(t, limit);
    if (pEnd.z < 33.6 && pEnd.y > -0.2) {
        float pxE = abs(pEnd.x - cavernCenterX(pEnd.z));
        if (pxE > cavernChannelW(pEnd.z) - 0.1 || pEnd.y > archHeightAt(pxE, pEnd.z) - 0.65) {
            return min(t, limit);
        }
    }
    return maxDist;
}

vec3 calcBasaltNormal(vec3 p, float zScroll) {
    float e = 0.005;
    vec3 k1 = vec3(1.0, -1.0, -1.0);
    vec3 k2 = vec3(-1.0, -1.0, 1.0);
    vec3 k3 = vec3(-1.0, 1.0, -1.0);
    vec3 k4 = vec3(1.0, 1.0, 1.0);
    vec3 n = k1 * evalCavernSdf(p + k1 * e, zScroll).x
           + k2 * evalCavernSdf(p + k2 * e, zScroll).x
           + k3 * evalCavernSdf(p + k3 * e, zScroll).x
           + k4 * evalCavernSdf(p + k4 * e, zScroll).x;
    return normalize(n + vec3(1e-6));
}

vec3 shadeBasalt(vec3 p, vec3 ray, float t, float zScroll, bool isRefl) {
    vec2 pGrid = vec2(p.x, p.z + zScroll);
    vec4 hx = hexTile(pGrid);
    vec2 gv = hx.xy;
    float ix = floor(hx.z / (0.5 * HEX_S) + 0.5);
    float iz = wrapMod(floor(hx.w / (0.5 * HEX_RY) + 0.5), 12.0);
    float cid = hashCell(vec2(ix, iz));
    float cid2 = hashCell(vec2(ix + 31.0, iz + 17.0));
    float cid3 = hashCell(vec2(ix - 19.0, iz + 53.0));
    float hd = hexDist(gv);
    float dHex = hd - 0.464 * HEX_S;

    vec3 n = isRefl ? normalize(vec3(-sign(p.x) * 0.65, -0.55, -0.5)) : calcBasaltNormal(p, zScroll);

    // Isotropic branch-cut-free column-local coordinates across all 6 vertical hex faces and flat caps!
    float flatCap = smoothstep(0.62, 0.94, abs(n.y));
    float sideU = mix(gv.x * 1.65, gv.y * 1.65, smoothstep(0.62, 0.86, abs(n.x)));
    vec2 sideUV = vec2(sideU + cid * 13.0, p.y + cid3 * 7.0);
    vec2 capUV = gv * 2.2 + vec2(cid * 19.0, cid2 * 23.0);
    vec2 rockUV = mix(sideUV, capUV, flatCap);

    float broad = isRefl ? 0.5 : fbm4(rockUV * 2.2);
    float grain = isRefl ? noise2(rockUV * 6.0) : fbm4(rockUV * 7.5 + vec2(broad * 0.9));
    float micro = noise2(rockUV * 24.0 + vec2(cid2 * 11.0, cid * 17.0));
    float flute = noise2(vec2(sideU * 14.0 + cid * 9.0, p.y * 2.1 + cid3 * 5.0));

    if (!isRefl) {
        vec3 bump = normalize(vec3((grain - 0.5) * 0.24 + (micro - 0.5) * 0.14, (flute - 0.5) * 0.20, (micro - 0.5) * 0.18 + (grain - 0.5) * 0.14));
        n = normalize(mix(n, bump, 0.22));
    }

    // Crisp cool Atlantic blue-slate volcanic basalt with rich chiseled fracture contrast on EVERY face!
    vec3 slateDark = vec3(0.048, 0.064, 0.078);
    vec3 slateLight = vec3(0.225, 0.252, 0.272);
    float microPit = 0.72 + 0.28 * smoothstep(0.18, 0.46, micro);
    vec3 base = mix(slateDark, slateLight, sat(0.24 + 0.44 * cid2 + 0.38 * (grain - 0.5))) * (0.50 + 0.94 * broad) * microPit;
    base *= (0.76 + 0.48 * flute * (1.0 - flatCap));

    // Weathered warm-gray mineral dust & fractured chiseled grain on flat hex caps/undersides.
    base = mix(base, vec3(0.235, 0.222, 0.198) * (0.74 + 0.48 * micro), flatCap * 0.36 * smoothstep(0.30, 2.0, p.y));

    // Glossy dark wet tidal splash zone & subtle plum-rust kelp mineral band near water level.
    float tideWet = 1.0 - smoothstep(0.12, 1.05, p.y + 0.12 * (broad - 0.5));
    float kelpBand = (1.0 - smoothstep(0.05, 0.46, p.y)) * smoothstep(0.30, 0.72, grain);
    base = mix(base, vec3(0.135, 0.068, 0.064), kelpBand * 0.44);
    base *= (1.0 - 0.28 * tideWet);

    // Crisp bevel edges along hex cap perimeters, 6 vertical prism ridges, and jagged natural cleavage seams.
    vec2 av = abs(gv);
    float vertRidge = min(abs(av.x - (av.x * 0.5 + av.y * 0.8660254)), av.x);
    float sideBevel = 1.0 - smoothstep(0.006, 0.036, vertRidge);
    float capRim = smoothstep(0.0, 0.044, 0.348 - hd);
    float capBevel = 1.0 - smoothstep(0.004, 0.030, abs(dHex - 0.004));
    float crevice = mix(0.84 + 0.16 * smoothstep(0.0, 0.026, vertRidge), 0.36 + 0.64 * capRim, flatCap);
    float bevelEdge = mix(sideBevel, capBevel, flatCap) * (0.55 + 0.45 * micro);
    float cleaveY = abs(fract(p.y * 0.88 + cid2 * 4.0 + (broad - 0.5) * 0.09) - 0.5);
    float jointAO = 0.56 + 0.44 * smoothstep(0.012, 0.064, cleaveY);
    float ao = crevice * jointAO * (0.54 + 0.46 * smoothstep(0.0, 2.5, 4.6 - abs(p.x)));

    // 1. Golden sunlit Atlantic cave mouth lighting.
    float sunBoost = 0.56 + 0.64 * sunlight;
    vec3 mouthPos = vec3(cavernCenterX(33.6) - 0.35, 2.2, 34.4);
    vec3 toMouth = mouthPos - p;
    float mouthDist = length(toMouth);
    vec3 lDir = toMouth / max(0.01, mouthDist);
    float mouthAtten = exp(-0.056 * mouthDist) + 0.16 / (1.0 + 0.0035 * mouthDist * mouthDist);
    float innerVis = 1.0 - smoothstep(1.8, 5.4, abs(p.x - cavernCenterX(p.z)));
    float nDotL = sat(dot(n, lDir));
    float wrapL = sat(dot(n, lDir) * 0.58 + 0.42);
    vec3 goldLight = vec3(2.35, 1.62, 0.88) * sunBoost * mouthAtten * (0.35 + 0.65 * innerVis);

    // 2. Emerald-turquoise Atlantic water bounce illuminating hanging ceiling stubs & lower walls.
    float waterProx = exp(-0.20 * max(0.0, p.y));
    float ceilBounce = sat(-n.y) * 0.84 + (1.0 - abs(n.y)) * 0.42;
    vec3 waterLight = vec3(0.13, 0.44, 0.42) * (0.52 + 0.48 * sunBoost) * (0.36 + 0.64 * waterProx) * ceilBounce * (0.50 + 0.50 * innerVis);

    // 3. Directional cool blue-slate coastal skylight fill so front-facing facets reveal crisp bump-mapped stone relief!
    vec3 skyFillDir = normalize(vec3(-sign(p.x) * 0.36, 0.52, -0.78));
    float frontRelief = 0.44 + 0.92 * sat(dot(n, skyFillDir));
    vec3 ambCool = vec3(0.28, 0.36, 0.44) * (0.58 + 0.42 * sat(n.y * 0.5 + 0.5)) * frontRelief;
    float frontFill = 0.44 * sat(-n.z) * (0.45 + 0.55 * innerVis) + 0.24 * sat(abs(n.x));

    vec3 refl = reflect(ray, n);
    float stoneRough = (0.42 + 0.58 * grain) * (0.62 + 0.38 * micro);
    float wet = sat(0.14 + 0.72 * tideWet + 0.16 * smoothstep(0.55, 0.88, micro));
    float spec = pow(sat(dot(refl, lDir)), mix(24.0, 56.0, wet)) * stoneRough;
    float fres = sq(sq(1.0 - sat(dot(n, -ray)))) * stoneRough;

    vec3 col = base * ao * (ambCool * (1.0 + frontFill) + waterLight + goldLight * (0.14 + 0.86 * nDotL + 0.16 * wrapL));
    col += goldLight * (spec * (0.18 + 0.46 * wet) + fres * (0.16 + 0.30 * wet) + bevelEdge * 0.24 * (0.32 + 0.68 * wrapL)) * (0.45 + 0.55 * ao);
    col += vec3(0.18, 0.29, 0.36) * bevelEdge * 0.22 * (0.5 + 0.5 * ao);
    col += vec3(0.11, 0.38, 0.36) * fres * tideWet * 0.28;

    float sprayRim = (1.0 - smoothstep(0.02, 0.20, p.y)) * smoothstep(0.58, 0.88, grain * 0.6 + micro * 0.4);
    col += vec3(0.52, 0.68, 0.66) * sprayRim * (0.24 + 0.38 * swell) * (0.42 + 0.58 * mouthAtten);

    return col;
}

float waveHeight(vec2 p, float t) {
    float sAmp = 0.46 + 0.72 * swell;
    float w1 = sin(p.y * 0.96 + p.x * 0.28 + 2.0 * t) * 0.080;
    float w2 = sin(p.y * 1.65 - p.x * 0.70 + 3.0 * t + 1.2) * 0.044;
    float w3 = sin(p.y * 2.85 + p.x * 1.45 + 4.0 * t + 2.5) * 0.020;
    float w4 = cos(p.y * 0.58 - p.x * 0.95 + t + 0.7) * 0.036;
    return (w1 + w2 + w3 + w4) * sAmp;
}

vec3 waterNormal(vec2 p, float t) {
    float sAmp = 0.46 + 0.72 * swell;
    float dHx = (cos(p.y * 0.96 + p.x * 0.28 + 2.0 * t) * 0.080 * 0.28
               - cos(p.y * 1.65 - p.x * 0.70 + 3.0 * t + 1.2) * 0.044 * 0.70
               + cos(p.y * 2.85 + p.x * 1.45 + 4.0 * t + 2.5) * 0.020 * 1.45
               + sin(p.y * 0.58 - p.x * 0.95 + t + 0.7) * 0.036 * 0.95) * sAmp;
    float dHz = (cos(p.y * 0.96 + p.x * 0.28 + 2.0 * t) * 0.080 * 0.96
               + cos(p.y * 1.65 - p.x * 0.70 + 3.0 * t + 1.2) * 0.044 * 1.65
               + cos(p.y * 2.85 + p.x * 1.45 + 4.0 * t + 2.5) * 0.020 * 2.85
               - sin(p.y * 0.58 - p.x * 0.95 + t + 0.7) * 0.036 * 0.58) * sAmp;

    vec2 adv = vec2(0.32 * sin(t), 0.44 * cos(t));
    float c1 = fbm4(p * vec2(2.8, 4.5) + adv);
    float c2 = noise2(p * vec2(10.5, 17.5) - adv * 1.4 + vec2(c1 * 1.5));
    float c3 = noise2(p * vec2(24.0, 34.0) + adv * 2.1) * (1.0 - smoothstep(4.0, 15.0, p.y));
    float ripX = (c1 - 0.5) * 0.16 + (c2 - 0.5) * 0.13 + (c3 - 0.5) * 0.09;
    float ripZ = (c2 - 0.5) * 0.26 + (c1 - 0.5) * 0.14 + (c3 - 0.5) * 0.11;

    return normalize(vec3(-(dHx * 1.45 + ripX * (0.65 + 0.55 * swell)), 1.0, -(dHz * 1.55 + ripZ * (0.65 + 0.55 * swell))));
}

vec3 shadeWater(vec3 p, vec3 ray, float t, float zScroll) {
    float wh = waveHeight(p.xz, t);
    vec3 wn = waterNormal(p.xz, t);
    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.014, bounce.y);
    bounce = normalize(bounce);

    float reflT = traceCavern(p + vec3(0.0, 0.02, 0.0), bounce, 37.5, zScroll, true);
    vec3 skyRefl = sampleSky(bounce).rgb;
    vec3 reflCol = skyRefl;
    if (reflT < 35.5) {
        vec3 rp = p + bounce * reflT;
        vec3 cCol = shadeBasalt(rp, bounce, t, zScroll, true);
        float rFog = 1.0 - exp(-max(0.0, reflT - 3.0) * (0.016 + 0.022 * mist));
        reflCol = mix(cCol, vec3(0.28, 0.34, 0.32) * (0.50 + 0.50 * sunlight), rFog);
    }

    float sunBoost = 0.56 + 0.64 * sunlight;
    vec3 sunDir = normalize(vec3(-0.04, 0.14, 0.99));
    float glint = pow(sat(dot(bounce, sunDir)), 64.0) * 0.58 + pow(sat(dot(bounce, sunDir)), 240.0) * 1.25;
    float archMask = (1.0 - smoothstep(1.0, 3.2, abs(p.x - cavernCenterX(p.z))));
    reflCol += vec3(1.55, 1.12, 0.62) * sunBoost * glint * archMask;

    float nDotV = sat(dot(wn, -ray));
    float fres = mix(0.06, 0.78, pow(1.0 - nDotV, 3.4));
    float crest = smoothstep(-0.03, 0.10, wh + wn.z * 0.14);
    float mouthDepth = exp(-0.034 * max(0.0, 33.0 - p.z));
    vec3 deepSea = vec3(0.006, 0.042, 0.048);
    vec3 emeraldBody = vec3(0.024, 0.175, 0.155) * (0.58 + 0.52 * sunBoost);
    vec3 sssGlow = vec3(0.052, 0.35, 0.26) * sunBoost * crest * (0.42 + 0.58 * archMask) * (0.45 + 0.55 * mouthDepth);
    vec3 waterBody = mix(deepSea, emeraldBody, 0.32 + 0.68 * mouthDepth * archMask) + sssGlow;

    vec3 col = mix(waterBody, reflCol, fres);

    float cx = abs(p.x - cavernCenterX(p.z));
    float chanW = cavernChannelW(p.z);
    float shoreDist = chanW - cx;
    vec2 foamAdv = vec2(0.35 * sin(t), 0.42 * cos(t));
    float fNoise = fbm4(p.xz * vec2(4.6, 4.2) + foamAdv);
    float fFine = noise2(p.xz * vec2(15.0, 13.0) - foamAdv * 1.6 + vec2(fNoise * 2.2));
    float shoreZone = (1.0 - smoothstep(-0.08, 0.46, shoreDist + (fNoise - 0.5) * 0.34));
    float lace = smoothstep(0.58, 0.86, fNoise * 0.52 + fFine * 0.58 + shoreZone * 0.22);
    float foamMask = sat(shoreZone * lace * 0.78 + smoothstep(0.80, 0.96, fNoise * 0.52 + fFine * 0.48 + crest * 0.28) * 0.24 * swell);
    vec3 foamCol = mix(vec3(0.28, 0.44, 0.44), vec3(0.92, 0.84, 0.68) * (0.65 + 0.35 * sunBoost), 0.30 + 0.45 * archMask);
    col = mix(col, foamCol, foamMask * 0.72);

    return col;
}

vec3 applyAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float t) {
    float sunBoost = 0.56 + 0.64 * sunlight;
    float d = max(0.0, min(depth, 42.0) - 3.0);
    float tau = d * (0.007 + 0.019 * mist);

    vec3 sunDir = normalize(vec3(-0.04, 0.11, 0.99));
    float sunAlign = sat(dot(ray, sunDir));
    vec3 mistCool = vec3(0.09, 0.15, 0.17);
    vec3 mistGold = vec3(0.95, 0.72, 0.42) * sunBoost;
    vec3 fogCol = mix(mistCool, mistGold, pow(sunAlign, 2.4) * (0.40 + 0.60 * smoothstep(8.0, 32.0, depth)));
    vec3 outCol = mix(col, fogCol, 1.0 - exp(-tau));

    // 3 crisp oblique golden sunbeams slanting down-left from the right-hand arch columns across the misty sea cave!
    if (ray.z > 0.25) {
        float beamAcc = 0.0;
        for (int s = 0; s < 3; s++) {
            float fs = float(s);
            float zPlane = 17.5 + fs * 4.6;
            float bt = (zPlane - eye.z) / max(0.14, ray.z);
            if (bt > 1.5 && bt < depth) {
                vec2 bp = eye.xy + ray.xy * bt;
                float diag = (bp.x - 1.25) * 0.72 + (bp.y - 2.35) * 0.69;
                float shaft = exp(-sq((diag + 0.48 - fs * 0.22) * 5.2))
                            + 0.78 * exp(-sq((diag - 0.02 - fs * 0.18) * 6.4))
                            + 0.58 * exp(-sq((diag - 0.52 - fs * 0.14) * 7.2));
                float yMask = smoothstep(0.05, 0.75, bp.y) * (1.0 - smoothstep(2.5, 3.8, bp.y));
                float xMask = smoothstep(-0.6, 0.40, bp.x) * (1.0 - smoothstep(1.85, 2.9, bp.x));
                float shimmer = 0.76 + 0.24 * noise2(vec2(bp.x * 2.2 + 0.25 * cos(t), bp.y * 2.2 - 0.20 * sin(t)));
                beamAcc += shaft * yMask * xMask * shimmer * (0.30 + 0.10 * fs);
            }
        }
        outCol += vec3(1.25, 0.86, 0.40) * sunBoost * beamAcc * (0.28 + 0.54 * mist);
    }

    return outCol;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718 * fract(time);
    float zScroll = fract(time) * PERIOD_Z;
    vec3 eye = camera(t);
    vec3 ray = viewRay(uv, t);

    float waterT = 120.0;
    if (ray.y < -0.001 && eye.y > 0.05) {
        float wt = eye.y / (-ray.y);
        if (wt < 40.0) {
            for (int w = 0; w < 2; w++) {
                vec3 wp = eye + ray * wt;
                float dh = wp.y - waveHeight(wp.xz, t);
                wt = max(0.1, wt + dh / max(0.08, -ray.y));
            }
            waterT = wt;
        }
    }

    float caveT = traceCavern(eye, ray, min(waterT + 0.15, 38.0), zScroll, false);

    float depth = 80.0;
    vec3 col = vec3(0.0);
    if (caveT < waterT && caveT < 36.5) {
        depth = caveT;
        col = shadeBasalt(eye + ray * caveT, ray, t, zScroll, false);
    } else if (waterT < 38.0) {
        depth = waterT;
        col = shadeWater(eye + ray * waterT, ray, t, zScroll);
    } else {
        depth = 80.0;
        col = sampleSky(ray).rgb;
    }

    col = applyAtmosphere(eye, ray, col, depth, t);
    return vec4(max(col, vec3(0.0)), depth);
}

void main() { fragColor = draw(v_texCoord); }

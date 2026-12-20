#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform highp sampler2D waveTex;
uniform highp sampler2D fluxTex;
uniform highp sampler2D reefTex;
uniform highp sampler2D shaftTex;
uniform highp sampler2D cellTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D tileTex;
uniform highp sampler2D crestTex;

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
const float SURF_Y = 9.4;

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

vec4 waveLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(waveTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(waveTex,a,0),texelFetch(waveTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(waveTex,a+ivec2(0,1),0),texelFetch(waveTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 fluxLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(fluxTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(fluxTex,a,0),texelFetch(fluxTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(fluxTex,a+ivec2(0,1),0),texelFetch(fluxTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 reefLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(reefTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(reefTex,a,0),texelFetch(reefTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(reefTex,a+ivec2(0,1),0),texelFetch(reefTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

// A single direction in air defines both Snell's window and the
// underwater beam axis. The horizontal wave train repeats in world space.
vec3 airSun() { return normalize(vec3(-0.263,0.638,0.925)); }
vec3 sunlight() { return -refract(-airSun(),vec3(0.0,1.0,0.0),0.75); }
vec2 slopeSun() { return sunlight().xz/sunlight().y; }
vec2 seaUV(vec2 p) {
    return (fract(p/vec2(6.0,9.0))*vec2(384.0,576.0)+vec2(1.0))/vec2(386.0,578.0);
}

vec4 waveAt(vec2 p) { return waveLinear(seaUV(p)); }

float causticAt(vec2 p, float depth) {
    vec2 uv = (fract(p/vec2(6.0,9.0))*vec2(144.0,216.0)+vec2(1.0))/vec2(146.0,218.0);
    vec2 flux = fluxLinear(uv).xy;
    return mix(flux.x,flux.y,smoothstep(1.29,3.227,depth));
}

// The wave and light fields share a full longitudinal camera period.
float oceanSurfaceHFast(vec2 xz, float zScroll, float t) {
    vec2 u = 24.0*vec2(16.0,24.0)*fract((xz+vec2(0.0,zScroll))/vec2(16.0,24.0))+vec2(0.5);
    vec2 f = fract(u);
    vec4 c = texelFetch(crestTex,ivec2(u),0);
    return 9.4+2.66666667*mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}
float evalCausticScalarAt(vec2 uW, float focusD) {
    return sat((causticAt(uW*0.375,focusD)-0.664)*0.419);
}
vec3 evalJacobianCaustics(vec3 p, float zScroll, float t) {
    float depth = 9.4-p.y;
    vec2 at = (p.xz+vec2(0.0,zScroll)+depth*slopeSun())*0.375;
    float power = causticAt(at,0.375*depth);
    float spot = max(0.0,power-0.579);
    return vec3(0.899,1.0,0.919)*spot/(1.0+0.416*spot);
}
vec4 reefAt(vec2 xz, float zScroll) {
    vec2 p = vec2(168.0+21.0*xz.x,1.0+504.0*fract((xz.y+zScroll)/24.0));
    return reefLinear(p/vec2(336.0,506.0));
}
float evalReefHeight(vec2 xz, float zScroll) {
    vec2 u = vec2(167.5+21.0*xz.x,0.5+504.0*fract((xz.y+zScroll)/24.0));
    u.x = clamp(u.x,0.0,335.0);
    vec2 f = fract(u);
    vec4 c = texelFetch(cellTex,ivec2(u),0);
    return mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}

vec3 sunAirDir() { return airSun(); }
vec3 sunWaterDown() { return -sunlight(); }

// Winding Monterey submarine granite reef canyon with eroded rocky shelves
float reefCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.62 * sin(a) - 0.24 * cos(2.0 * a + 0.5);
}

// Bracket + bisect intersection with displaced periodic 3D ocean surface from underwater
float traceOceanSurface(vec3 eye, vec3 ray, float maxDist, float zScroll, float t) {
    if (ray.y <= 0.137) { return maxDist; }
    float yMin = SURF_Y - 0.741;
    float yMax = SURF_Y + 0.741;
    float tLo = max(0.35, (yMin - eye.y) / ray.y);
    float tHi = min(min(maxDist, 54.0), (yMax - eye.y) / ray.y);
    if (tLo >= tHi) { return maxDist; }

    float dt = (tHi - tLo) / 11.0;
    float prevT = tLo;
    for (int i = 1; i <= 11; i++) {
        float curT = tLo + dt * float(i);
        vec3 p = eye + ray * curT;
        if (p.y >= oceanSurfaceHFast(p.xz, zScroll, t)) {
            float lo = prevT;
            float hi = curT;
            for (int b = 0; b < 4; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y >= oceanSurfaceHFast(pm.xz, zScroll, t)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        prevT = curT;
    }
    return maxDist;
}

// Deep Pacific Water Column & Physically-Refracted Displaced 3D Underside Wave Geometry
vec3 evalOceanBackdrop(vec3 eye, vec3 ray, float t, float zScroll, out float surfHitT) {
    float sr = 0.50 + 0.85 * sat(sunrays);
    float clar = sat(clarity);
    surfHitT = 60.0;

    // Deep atmospheric marine abyss gradient: dark oceanic blue-teal in the depths rising to sunlit cyan near surface
    vec3 deepCol = mix(vec3(0.004, 0.030, 0.052), vec3(0.008, 0.058, 0.086), clar);
    vec3 midCol = mix(vec3(0.018, 0.145, 0.195), vec3(0.034, 0.245, 0.295), clar);
    vec3 zenCol = vec3(0.101, 0.403, 0.469) * sr;
    vec3 col = mix(deepCol, midCol, smoothstep(-0.32, 0.14, ray.y));
    col = mix(col, zenCol, smoothstep(0.10, 0.68, ray.y));

    float st = traceOceanSurface(eye, ray, 54.0, zScroll, t);
    if (st < 53.5) {
        surfHitT = st;
        vec3 sp = eye + ray * st;

        vec2 xzW = vec2(sp.x, sp.z + zScroll);
        vec3 hg = waveAt(xzW*0.375).xyz;
        vec3 hgCap = waveAt(1.125*xzW+vec2(0.41,0.0)).xyz*0.29;
        float microX = (noise2Z(vec2(sp.x * 8.5 - 0.3 * sin(t), xzW.y * 8.0), 192.0) - 0.5) * 0.34;
        float microZ = (noise2Z(vec2(sp.x * 8.5 + 0.3 * cos(t), xzW.y * 8.0), 192.0) - 0.5) * 0.34;
        vec3 nUp = normalize(vec3(-(hg.y * 1.15 + hgCap.y * 0.62 + microX), 1.0, -(hg.z * 1.15 + hgCap.z * 0.62 + microZ)));
        vec3 nUnder = -nUp;

        // Smooth physical Snell's window transmission & liquid-glass Total Internal Reflection (no glowing outline rings)
        float eta = 1.3333;
        float cosI = sat(dot(-ray, nUnder));
        float c2 = 1.0 - eta * eta * max(0.0, 1.0 - cosI * cosI);
        vec3 sAir = sunAirDir();

        vec3 reflRay = reflect(ray, nUnder);
        float kelpRefl = smoothstep(0.24, 0.76, noise2Z(vec2(sp.x * 1.0, xzW.y * 1.0), 24.0));
        float surfCaust = evalCausticScalarAt(xzW + reflRay.xz * 1.8, 2.0);
        vec3 tirBase = mix(vec3(0.005, 0.052, 0.088), vec3(0.032, 0.235, 0.285), sat(0.24 + 0.76 * sat(-reflRay.y)));
        tirBase = mix(tirBase, vec3(0.038, 0.135, 0.062), kelpRefl * 0.63 * (1.0 - smoothstep(0.18, 0.62, cosI)));
        float waveRelief = sat(dot(nUp, normalize(vec3(-0.32, 0.58, 0.74))));
        float silverCrest = pow(max(1e-4, waveRelief), 4.6) * (0.40 + 0.60 * surfCaust);
        tirBase += vec3(0.52, 0.82, 0.83) * silverCrest * 1.15 * sr + vec3(0.04, 0.22, 0.26) * surfCaust * 0.26 * sr;

        float cosT = sqrt(max(0.0, c2));
        vec3 airRay = normalize(eta * ray + (eta * cosI - cosT) * nUnder);
        // Smooth physical Fresnel rolloff right up to the critical angle without halo rings around wave domes
        float snellTrans = smoothstep(0.0, 0.075, c2) * (1.0 - pow(max(1e-4, 1.0 - cosT), 4.8));

        float sunAlign = sat(dot(airRay, sAir));
        vec3 skyDome = mix(vec3(0.065, 0.34, 0.48), vec3(0.26, 0.72, 0.86), smoothstep(0.05, 0.82, airRay.y));
        float sunHalo = pow(max(1e-4, sunAlign), 10.0) * 1.15 + pow(max(1e-4, sunAlign), 64.0) * 2.95;
        vec3 skyCol = (skyDome + vec3(1.18, 1.16, 1.00) * sunHalo) * (sr/(1.0+0.361*sunHalo));
        float crestGlint = pow(max(1e-4, sat(dot(reflect(-sAir, nUp), -ray))), 44.0) * 0.75 * sr;

        vec3 surfCol = mix(tirBase, skyCol, sat(snellTrans)) + vec3(0.81, 0.90, 0.91) * crestGlint * 0.45;

        float distAtten = exp(-max(0.0, st - 5.0) * mix(0.042, 0.022, clar));
        float angleFade = smoothstep(0.022, 0.12, ray.y);
        col = mix(col, surfCol, sat(distAtten * angleFade));
    }
    return col;
}

// Towering swaying Macrocystis kelp cathedrals on true 3D yawed stipe planes with frayed translucent golden blades
bool traceKelpForest(vec3 eye, vec3 ray, float tMax, float zScroll, float t, out float outT, out vec3 outCol) {
    outT = tMax;
    outCol = vec3(0.0);
    if (ray.z < 0.04) { return false; }

    float sr = 0.50 + 0.85 * sat(sunrays);
    float kg = 0.45 + 0.95 * sat(kelpGlow);
    float swAmt = 0.14 + 0.34 * sat(surge);
    vec3 sDown = sunWaterDown();
    vec3 lightDir = -sDown;

    float pzStart = eye.z + zScroll;
    float rowStep = 2.40;
    float r0 = floor(pzStart / rowStep);
    bool hit = false;

    for (int rk = -1; rk < 12; rk++) {
        float rIdx = r0 + float(rk);
        float rowZ = (rIdx + 0.5) * rowStep - zScroll;
        if (rowZ < eye.z - 2.6 || rowZ > 29.5) { continue; }
        float refT = (max(rowZ, eye.z + 0.6) - eye.z) / max(ray.z, 0.08);
        if (rowZ > eye.z + 2.6 && (refT >= outT + 1.8 || (rowZ-eye.z-4.15)*ray.y>ray.z*(9.35-eye.y))) { break; }

        float rMod = wrapMod(rIdx, 10.0);
        float rpz = rowZ + zScroll;
        float cx = reefCenterX(rpz);
        vec3 approxP = eye + ray * clamp(refT, 0.6, 30.0);
        float side = (approxP.x - cx < 0.0) ? -1.0 : 1.0;

        for (int ci = 0; ci < 2; ci++) {
            float fc = float(ci);

            int zID = 4*int(rMod)+ci+int(side+1.0);
            vec4 basis = texelFetch(poseTex,ivec2(zID,2),0);
            float kx = cx+basis.x;
            float kz = rowZ+basis.y;
            vec3 pN = vec3(basis.z,0.0,basis.w);
            vec3 pT = vec3(basis.w,0.0,-basis.z);
            float denom = dot(ray, pN);
            if (abs(denom) < 0.16) { continue; }
            float kt = dot(vec3(kx, eye.y, kz) - eye, pN) / denom;
            if (kt <= 0.55 || kt >= outT || kt >= 27.2) { continue; }

            vec3 hp = eye + ray * kt;
            if (hp.y < -0.7 || hp.y > 9.35) { continue; }

            vec4 seed = texelFetch(poseTex,ivec2(zID,1),0);
            float h1 = seed.x;
            float h2 = seed.y;
            float h3 = seed.z;
            float h4 = seed.w;
            float hFrac = sat((hp.y + 0.5) / 9.5);
            // Smooth near-plane & far-plane envelopes prevent any row or blade pop at every scroll phase
            float nearFade = smoothstep(0.55, 2.35, kt);
            float farFade = 1.0 - smoothstep(23.0, 27.2, kt);
            float archLean = (h3 - 0.5) * 1.25 * hFrac - side * (0.30 + 0.28 * h1) * hFrac * hFrac;
            float swellX = archLean + swAmt * (sin(t + rMod * 0.628 + hp.y * 0.35) + 0.35 * cos(t * 2.0 + fc * 2.1)) * (0.18 + 0.82 * hFrac);
            float dx = dot(hp.xz - vec2(kx, kz), pT.xz) - swellX;
            float hpSurfaceFade = (1.0 - smoothstep(5.12+2.97*h4, 6.92+2.38*h4, hp.y)) * nearFade * farFade;
            if (hpSurfaceFade <= 0.01) { continue; }
            float colR = (0.69 + 0.72 * h3 + 0.42 * smoothstep(4.8, 8.8, hp.y)) * (0.35 + 0.65 * hpSurfaceFade);
            if (abs(dx) > colR * 1.26) { continue; }

            // Intertwined amber-brown stipes and small pneumatocyst gas bladders
            float stipeWave = 0.092 * sin(hp.y * 1.35 + h1 * 9.0) + 0.038 * cos(hp.y * 2.8 - h2 * 7.0);
            float dStipe = min(abs(dx - stipeWave), abs(dx + stipeWave * 0.82 - 0.060));
            float stipeMask = (1.0 - smoothstep(0.018, 0.044, dStipe)) * hpSurfaceFade;
            float bladderY = fract(hp.y * 3.1 + h2);
            float bladder = (1.0 - smoothstep(0.022, 0.048, length(vec2(abs(dx) - 0.082, (bladderY - 0.5) * 0.28)))) * hpSurfaceFade;

            // Asymmetric ruffled & frayed translucent Macrocystis blades (independent per side to break up comb symmetry)
            float adx = abs(dx);
            float bladeSign = (dx >= 0.0) ? 1.0 : -1.0;
            float sideSkew = (bladeSign > 0.0) ? (0.85 + 0.45 * h4) : (1.15 - 0.40 * h1);
            float clumpWarp = 0.62 * sin(hp.y * (0.72 + 0.48 * h3) + h1 * 11.0 + bladeSign * 2.1) + 0.28 * cos(hp.y * 1.9 - h2 * 9.0);
            float swayLag = 0.39 * adx * sin(t + hp.y * 0.65 + h3 * 6.0 + bladeSign * 1.3);
            float droopY = hp.y + (0.48 + 0.68 * sideSkew) * adx * adx + clumpWarp + swayLag;
            float bladeFreq = (1.45 + 0.95 * h2) * mix(0.88, 1.14, step(0.0, bladeSign));
            float bIdx = floor(droopY * bladeFreq + bladeSign * 0.63);
            float bPhase = fract(droopY * bladeFreq + bladeSign * 0.63) - 0.5;
            float bHash = hash21(vec2(bIdx + rMod * 13.0, fc * 7.0 + bladeSign * 3.7));
            float bHashB = hash21(vec2(bIdx * 3.0 + rMod * 19.0, fc * 13.0 + bladeSign * 6.1));
            float bExist = step(0.24, bHash);
            float bladeLen = min(colR * 1.14, colR * (0.30 + 0.88 * bHash) * bExist);
            float uLen = sat(adx / max(0.12, bladeLen));
            // Ruffled wave edge & frayed serrated margin along each blade
            float ruffle = 0.76 + 0.24 * sin(uLen * 19.0 + bHash * 15.0) * (0.4 + 0.6 * uLen);
            float frayTip = 1.0 - 0.55 * smoothstep(0.68, 1.0, uLen) * (0.5 + 0.5 * sin(uLen * 36.0 + bHashB * 21.0));
            float centerShift = (bHashB - 0.5) * 0.16 + 0.135 * sin(adx * 15.0 + bHash * 12.0) * sin(uLen * PI);
            float bladeHalfW = min(0.35, (0.32 + 0.11 * bHashB) * sin(pow(max(1e-4, uLen), 0.52) * PI) * (1.0 - 0.28 * uLen) * ruffle * frayTip) * step(adx, bladeLen);
            float bladeMask = (1.0 - smoothstep(bladeHalfW * 0.50, max(0.01, bladeHalfW), abs(bPhase - centerShift))) * step(0.02, bladeHalfW) * hpSurfaceFade;

            // Offset draped secondary ribbon layer sweeping at a steeper downward twist
            float droopY2 = hp.y + (1.55 + 0.50 * h3) * adx * adx - clumpWarp * 0.72 + swayLag * 1.25;
            float bIdx2 = floor(droopY2 * (bladeFreq * 0.74) + 0.58 - bladeSign * 0.41);
            float bPhase2 = fract(droopY2 * (bladeFreq * 0.74) + 0.58 - bladeSign * 0.41) - 0.5;
            float bHash2 = hash21(vec2(bIdx2 + rMod * 23.0, fc * 11.0 - bladeSign * 5.3));
            float bladeLen2 = min(colR * 1.08, colR * (0.28 + 0.78 * bHash2) * step(0.28, bHash2));
            float uLen2 = sat(adx / max(0.12, bladeLen2));
            float ruffle2 = 0.78 + 0.22 * cos(uLen2 * 22.0 - bHash2 * 13.0);
            float centerShift2 = (bHash2 - 0.5) * 0.14 + 0.08 * cos(adx * 19.0 - bHash2 * 11.0) * sin(uLen2 * PI);
            float bladeHalfW2 = min(0.34, 0.27 * sin(pow(max(1e-4, uLen2), 0.58) * PI) * ruffle2) * step(adx, bladeLen2);
            float bladeMask2 = (1.0 - smoothstep(bladeHalfW2 * 0.50, max(0.01, bladeHalfW2), abs(bPhase2 - centerShift2))) * step(0.02, bladeHalfW2) * hpSurfaceFade;

            float totalMask = max(max(stipeMask, bladder), max(bladeMask, bladeMask2 * 0.85));
            if (totalMask > 0.38) {
                // Varying 3D blade ridge normal & corrugated wave normal for directional sunlit translucency (not flat lighting)
                float corruPh = adx * 34.0 + droopY * 11.0 + bHash * 8.0;
                float corru = 0.5 + 0.5 * sin(corruPh);
                float corruSlope = cos(corruPh);
                float crossTilt = clamp((bPhase - centerShift) / max(0.05, bladeHalfW), -1.0, 1.0);
                vec3 faceN = (dot(pN, ray) > 0.0) ? -pN : pN;
                vec3 bladeN = normalize(faceN + pT * (corruSlope * 0.52 + (uLen - 0.45) * 0.40 * bladeSign) + vec3(0.0, 0.24 + 0.612 * crossTilt, 0.0));
                float ndl = sat(dot(bladeN, lightDir));
                float backTrans = sat(dot(-bladeN, lightDir) * 0.6 + 0.4) * pow(max(1e-4, 1.0 - abs(crossTilt)), 0.7);

                float midRib = exp(-sq((bPhase - centerShift) / max(0.03, bladeHalfW * 0.26)));
                float edgeThin = 1.0 - sat(abs(bPhase - centerShift) / max(0.05, bladeHalfW));
                float topSun = smoothstep(-0.2, 8.6, hp.y);
                float frondShade = 0.38 + 0.62 * bHashB;
                vec3 darkOlive = vec3(0.008, 0.018, 0.005);
                vec3 midKelp = vec3(0.140, 0.118, 0.014) * kg * frondShade;
                vec3 goldTrans = vec3(0.92, 0.62, 0.075) * kg * sr;
                vec3 col = mix(darkOlive, midKelp, sat(0.12 + 0.42 * ndl + 0.28 * corru + 0.24 * topSun));
                float glowAmt = sat((0.28 + 0.72 * topSun) * (0.45 * pow(max(1e-4, edgeThin), 1.3) + 0.55 * backTrans) * (0.55 + 0.45 * corru) * (1.0 - stipeMask * 0.75));
                col = mix(col, goldTrans, glowAmt * 0.961 * frondShade);
                col = mix(col, vec3(0.030, 0.026, 0.006), midRib * 0.46 * (1.0 - stipeMask));
                col = mix(col, vec3(0.044, 0.038, 0.010), stipeMask * 0.82);
                col += vec3(0.32, 0.28, 0.05) * bladder * topSun * 0.72;
                if (bladeMask < 0.38 && stipeMask < 0.38) { col *= 0.42; }
                vec3 caust = evalJacobianCaustics(hp, zScroll, t) * topSun;
                col += vec3(0.289, 0.334, 0.207) * caust * (0.34 + 0.42 * ndl) * sr;

                vec2 bladeUV = vec2(dx*9.7+4.1*corru,11.7*hp.y);
                float speckle = noise2(bladeUV);
                float lipid = noise2(vec2(53.0*dx,11.5*droopY));
                float sunGaps = sat(2.13*frondShade-0.927+0.49*sin(hp.y*3.013+h2*6.185));
                vec3 tint = mix(vec3(0.037,0.077,0.031),vec3(1.12,1.01,0.589),sunGaps);
                col *= tint*(0.416+0.87*speckle+0.463*lipid);
                col += vec3(0.462,0.369,0.147)*sunGaps*sq(speckle)*sq(corruSlope)*ndl;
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
    if (scAmt < 0.02 || ray.z < 0.12 || abs(ray.y)>0.47 || abs(ray.x)>0.82) { return false; }
    bool hit = false;

    ivec2 tile = ivec2(clamp(40.0*ray.xy/ray.z+vec2(60.0,32.0),vec2(0.0),vec2(119.0,63.0)));
    vec2 bits = texelFetch(tileTex,tile,0).xy;
    // Recover the lowest live index from the isolated bit exponent.
    uint lo = uint(bits.x);
    uint hi = uint(bits.y);
    for (int k = 0; k<34; k++) {
        int i = 0;
        if (lo!=0u) {
            i = int(floatBitsToUint(float(lo&(~lo+1u)))>>23u)-127;
            lo &= lo-1u;
        }
        else if (hi!=0u) {
            i = 17+int(floatBitsToUint(float(hi&(~hi+1u)))>>23u)-127;
            hi &= hi-1u;
        }
        else { break; }
        float fi = float(i);

        vec4 fish = texelFetch(poseTex,ivec2(i,0),0);
        float ft = (fish.z-eye.z)/ray.z;
        vec2 d = eye.xy+ray.xy*ft-fish.xy;
        if (ft>=outT || abs(d.x)>1.63*fish.w || abs(d.y)>fish.w*1.18) { continue; }
        float fLen = fish.w;
        float h2 = hash21(vec2(fi*9.3+4.7,31.7));
        float fH = (0.246+0.162*h2)*fLen;
        if (abs(d.x)>1.63*fLen || abs(d.y)>2.45*fH) { continue; }
        float yaw = cos(t+fi*0.34);
        float turnX = d.x/fLen*mix(-1.0,1.0,step(0.0,yaw))/sqrt(0.044+0.956*yaw*yaw);
        float arch = 0.249*sin(t*3.0+fi)*turnX;
        float beat = 0.349*sin(14.0*t+fi*2.3)*sat(-turnX);
        vec2 q = vec2(turnX,d.y/fH-arch-beat);
        float body = dot(q*vec2(1.0,1.0-0.39*q.x),q*vec2(1.0,1.0-0.39*q.x));
        float fan = -0.71-q.x;
        float tail = step(abs(q.y),0.113+1.19*fan)*step(fan,0.473+abs(q.y)*0.299);
        if (body<1.0 || tail>0.5) {
            float silver = 0.067+0.93*pow(sat(0.5+0.5*sin(t*3.0+fi*3.1)),4.0);
            float line = exp(-12.4*sq(q.y+0.281));
            float eyeSpot = exp(-128.0*sq(q.x-0.673)-7.9*sq(q.y-0.211));
            vec3 dorsal = vec3(0.003,0.012,0.023);
            vec3 belly = vec3(0.383,0.488,0.491)*silver*(0.659+0.451*line);
            vec3 fishCol = mix(dorsal,belly,(1.0-smoothstep(-0.241,0.199,q.y))*(1.0-eyeSpot)*(1.0-tail*0.95));
            outT = ft;
            outCol = fishCol * (0.45 + 0.65 * scAmt);
            hit = true;
        }
    }
    return hit;
}

// Rocky Monterey Reef Canyon Floor With Mossy Granite Ledges & Shimmering Caustics
float traceReef(vec3 eye, vec3 ray, float maxDist, float zScroll) {
    if (ray.y > 0.496 || maxDist<0.41) { return maxDist; }
    float tm = 0.45;
    float lastT = tm;
    for (int i = 0; i < 36; i++) {
        if (tm > maxDist || tm > 25.5 || eye.y+tm*ray.y>5.84) { break; }
        vec3 p = eye + ray * tm;
        float h = evalReefHeight(p.xz, zScroll);
        if (p.y <= h) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 5; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= evalReefHeight(pm.xz, zScroll)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        lastT = tm;
        tm += max(0.055, (p.y - h) * 0.42 + 0.009 * tm);
    }
    return maxDist;
}

vec3 shadeReef(vec3 p, vec3 ray, float zScroll, float t) {
    vec4 a = reefAt(p.xz,zScroll);
    vec2 e = vec2(0.041,0.0);
    float x = evalReefHeight(p.xz-e,zScroll)-evalReefHeight(p.xz+e,zScroll);
    float z = evalReefHeight(p.xz-e.yx,zScroll)-evalReefHeight(p.xz+e.yx,zScroll);
    vec3 n = normalize(vec3(x,0.082,z));
    float h = p.z+zScroll;
    vec2 q = vec2(p.x+0.771*p.y,h-0.691*p.y);
    float barnacle = noise2Z(q*17.5,420.0);
    float silt = noise2Z(vec2(0.73*p.x-0.612*p.y,h+0.895*p.y)*87.0,2088.0);
    float pores = noise2(vec2(p.x,p.y)*37.0);
    float crust = smoothstep(0.53,0.765,0.71*barnacle+0.32*silt);
    n = normalize(n+vec3(0.41*(pores-0.5),0.639*crust,0.44*(a.w-0.5)));
    float bank = smoothstep(1.03,2.131,abs(p.x-reefCenterX(h))+0.253*a.y);
    n = normalize(mix(vec3(0.0,1.0,0.0),n,0.411+0.589*bank));
    vec3 sand = vec3(0.144,0.221,0.177)*(0.868+0.259*silt);
    vec3 slate = mix(vec3(0.023,0.033,0.042),vec3(0.126,0.071,0.056),sat(a.y));
    float moss = smoothstep(0.411,0.75,a.w*0.461+0.53*barnacle)*smoothstep(0.03,0.72,n.y);
    slate = mix(slate,vec3(0.099,0.092,0.012),moss);
    slate += vec3(0.185,0.099,0.081)*crust;
    vec3 color = mix(sand,slate,bank);
    float grain = 0.081+1.17*silt+0.492*pores;
    grain = mix(0.843+0.339*silt,grain,bank);
    float occlusion = 1.0-0.61*(1.0-a.z)*bank;
    float sr = 0.461+1.09*sunrays;
    vec3 light = sunlight();
    float nl = sat(dot(n,light));
    float sky = 0.294+0.711*sat(n.y);
    float clear = smoothstep(-0.32,0.221,p.y+0.611*light.y-evalReefHeight(p.xz+0.611*light.xz,zScroll));
    vec3 caust = evalJacobianCaustics(p,zScroll,t);
    float beam = sr*(0.23+0.771*clear)*(0.21*sky+0.85*nl);
    vec3 illum = vec3(0.138,0.214,0.207)*(0.46+sky)+beam*(vec3(0.19,0.21,0.161)+caust*1.88);
    float glint = pow(sat(dot(reflect(ray,n),light)),17.0);
    return color*illum*grain*occlusion+vec3(0.191,0.321,0.317)*glint*pores*beam;
}

vec3 curtains(vec3 eye, vec3 ray, float depth, float zScroll, float surfHitT) {
    float endD = min(depth,23.6);
    vec2 origin = eye.xz+vec2(0.0,zScroll)+(9.4-eye.y)*slopeSun();
    vec2 slope = ray.xz-ray.y*slopeSun();
    if (slope.y<=0.0) { return vec3(0.0); }
    float radius = 0.733/max(0.19,slope.y);
    float angular = smoothstep(0.0,0.137,slope.y);
    float station = floor(origin.y/1.2);
    float mieCos = sat(dot(ray,sunlight()));
    vec3 beams = vec3(0.0);
    for (int i = 1; i<=15; i++) {
        float layer = (station+float(i))*1.2;
        float d = (layer-origin.y)/max(0.002,slope.y);
        if (d>endD+radius) { break; }
        float h = 9.4-eye.y-d*ray.y;
        vec2 q = origin+d*slope;
        float u = clamp(q.x*(1024.0/24.0)+512.0,0.0,1023.0);
        int row = int(wrapMod(station+float(i),20.0));
        vec2 edge = texelFetch(shaftTex,ivec2(int(u),row),0).xy;
        float cone = mix(edge.x,edge.y,fract(u));
        float gain = smoothstep(0.52,2.21,d);
        gain *= 1.0-smoothstep(endD-radius,endD+radius,d);
        gain *= (1.0-smoothstep(14.7,17.72,layer-origin.y))*smoothstep(-1.116,0.855,h);
        float power = gain*cone*exp(-0.086*d-0.238*abs(h));
        beams += mix(vec3(0.142,0.694,0.779),vec3(1.11,1.16,0.952),exp(-abs(h)*0.33))*power;
    }
    return angular*beams*(0.139+0.961*pow(mieCos,4.0))*sunrays;
}

// Marine Beer-Lambert Abyss Depth Absorption, Smoothly Feathered Refracted Sunbeam Curtains & Marine Snow
vec3 applyOceanAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float surfHitT, float zScroll, float t, vec2 uv) {
    float sr = sat(sunrays);
    float clar = sat(clarity);
    float pk = sat(plankton);

    float fogDepth = min(depth, 28.0);
    float fogRate = mix(0.077, 0.036, clar);
    float fog = 1.0 - exp(-max(0.0, fogDepth - 1.5) * fogRate);
    float isSurface = (1.0 - smoothstep(15.0, 39.0, surfHitT)) * smoothstep(surfHitT - 0.6, surfHitT - 0.05, depth) * smoothstep(0.03, 0.15, ray.y);
    float farHorizon = smoothstep(17.5, 24.0, depth) * (1.0 - isSurface * 0.78);
    // Deep rich marine blue-teal abyss fog contrasting with golden kelp & sunlit overhead cyan
    vec3 waterFog = mix(vec3(0.003, 0.031, 0.049), vec3(0.036, 0.214, 0.249) * (0.55 + 0.55 * sr), sat(ray.y * 0.80 + 0.32));
    vec3 outCol = mix(col, waterFog, sat(max(fog * (1.0 - isSurface * 0.72), farHorizon)));

    outCol += curtains(eye,ray,depth,zScroll,surfHitT);

    // Two-layer sunlit suspended marine snow plankton flecks drifting lazily in the Pacific swell
    if (pk > 0.02) {
        for (int layer = 0; layer < 2; layer++) {
            float fl = float(layer);
            float scale = mix(17.0, 29.0, fl);
            vec2 mUV = uv * scale + vec2(0.18 * sin(t + fl * 1.4), 0.22 * cos(t - fl * 0.9));
            vec2 mC = floor(mUV);
            vec2 mF = fract(mUV) - vec2(0.5);
            float mH = hash21(mC + vec2(17.0 + fl * 31.0, 43.0 + fl * 19.0));
            if (mH > 0.80) {
                vec2 j = (vec2(hash21(mC + 2.3 + fl), hash21(mC + 9.7 - fl)) - 0.5) * 0.68;
                float sharp = mix(240.0, 380.0, fl);
                float speck = exp(-dot(mF - j, mF - j) * sharp) * (0.56 + 0.44 * sin(2.0 * t + mH * 28.0));
                float sunBand = 0.38 + 0.62 * exp(-sq(uv.x * 1.6));
                outCol += vec3(0.72, 1.00, 0.98) * speck * pk * (0.45 + 0.55 * sr) * sunBand * mix(0.52, 0.34, fl);
            }
        }
    }
    return outCol;
}

void main() {
    vec2 res = max(resolution, vec2(1.0));
    vec2 uv = (v_texCoord - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = fract(time) * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(surge) - 0.5) * 1.25 + 0.18 * sin(t);
    vec3 eye = vec3(swayX, 2.05 + (sat(altitude) - 0.5) * 1.2 + 0.08 * cos(t), 0.0);
    // Gentle upward gaze opens the sunlit ocean wave surface & Snell window right down the central kelp cathedral nave
    vec3 lookAt = vec3(swayX * 0.25, 4.52 + (sat(altitude) - 0.5) * 0.45, 17.5);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 0.84 + right * uv.x + up * uv.y);

    float surfHitT = 60.0;
    vec3 col = evalOceanBackdrop(eye, ray, t, zScroll, surfHitT);
    float bestT = min(54.0, surfHitT);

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

    col = applyOceanAtmosphere(eye, ray, col, bestT, surfHitT, zScroll, t, uv);
    fragColor = vec4(max(col, vec3(0.0)), 1.0);
}

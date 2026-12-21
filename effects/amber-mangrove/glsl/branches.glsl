#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float sunbeams;
uniform float canopy;
uniform float ripples;
uniform float mist;
uniform float tannin;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
float wrapMod(float x, float m) { return x-m*floor(x/m); }
float hash21(vec2 p) {
    vec3 q = fract(p.xyx*0.1031);
    q += vec3(dot(q,q.yzx+vec3(33.33)));
    return fract((q.x+q.y)*q.z);
}

float lagoonCenterX(float z) {
    float a = z*TAU/PERIOD_Z;
    return 1.13*sin(a)-0.38*cos(2.0*a+0.5)+0.086*cos(3.0*a-0.71);
}

vec3 boat() {
    float t = fract(time)*TAU;
    float z = fract(travel)*PERIOD_Z;
    float x = lagoonCenterX(z)+(drift-0.5)*0.86+0.065*sin(t);
    float h = 1.24+(altitude-0.5)*0.62+0.022*cos(2.0*t);
    return vec3(x,h,z);
}

vec4 draw(vec2 pixel) {
    int id = int(pixel.x)+1728*(int(pixel.y)/2);
    float endK = float(int(pixel.y)%2);
    int limb = id % 32;
    int tree = (id / 192) * 2 + (id / 32) % 2;
    int layer = (id / 64) % 3;
    float side = 2.0 * float(tree % 2) - 1.0;
    float iz = floor(boat().z * 0.5) + float(tree / 2 - 2);
    vec2 key = vec2(wrapMod(iz, 12.0), side * 3.81);
    float a = hash21(key + vec2(11.3, 7.9));
    float b = hash21(key + vec2(25.63, 3.87));
    float c = hash21(key + vec2(0.63, 18.97));
    float z = (iz + 0.08 + a * 0.82) * 2.0;
    float x = lagoonCenterX(z) + side * (4.12 + 1.24 * b + 0.28 * cos(z * TAU / 12.0));
    float girth = 0.125 + 0.095 * c;
    float thick = 0.46 + 0.14 * c;
    vec3 foot = vec3(x, 0.69 + 1.15 * b + 0.38 * c, z);
    vec3 elbow = foot + vec3(-side * (0.28 + 0.52 * c), 0.96 + 0.44 * b, 0.48 * (a - 0.42));
    vec3 forkP = elbow + vec3(-side * (0.42 + 0.58 * a), 1.08 + 0.42 * a, 0.56 * (b - 0.50));
    vec3 top = forkP + vec3(-side * (0.35 + 0.65 * c), 2.15 + 0.52 * a, 0.85 - 1.70 * a);

    if (layer == 2) {
        float rootId = float(limb / 2);
        vec2 ri = key + vec2(27.41, rootId * 2.43);
        float f = hash21(ri + vec2(16.2, 43.1));
        float u = (float(limb % 2) + endK) * 0.5;
        float k = hash21(ri + vec2(153.2, 14.1));
        float g = hash21(ri + vec2(7.63, 17.34));
        float j = hash21(ri + vec2(99.2, 79.81));
        vec3 start = mix(foot, elbow, 0.05 + g * 0.83);
        start += vec3(side * 0.06, 0.0, 0.08 * (j - 0.5));
        float tipX = x - side * (0.45 + f * 1.45);
        float tipZ = z + (k - 0.5) * 3.45;
        float cMid = lagoonCenterX(tipZ);
        tipX = cMid + side * max(2.28 + 0.72 * j, (tipX - cMid) * side);
        vec3 tip = vec3(tipX, -0.24, tipZ);
        if (rootId > 12.5) {
            start = vec3(x + side * (0.85 + 1.55 * g), -0.26, z + (k - 0.5) * 2.10);
            tip = start + vec3(-side * (0.55 + 0.75 * k), 4.95 + 2.10 * g, 1.85 * (j - 0.5));
            vec3 ptB = mix(start, tip, u) + vec3((g - 0.5) * 0.42, 0.18 * (f - 0.4), (j - 0.5) * 0.42) * sin(u * (TAU*0.5));
            return vec4(ptB, (0.072 + 0.088 * g) * (1.0 - u * 0.34));
        }
        vec2 qXZ = mix(start.xz, tip.xz, pow(u, 0.78));
        qXZ += vec2(-side * 0.24 * f, (j - 0.5) * 0.48) * sin(u * (TAU*0.5));
        float y = mix(start.y, tip.y, pow(u, 1.62)) + 0.24 * sin(u * (TAU*0.5)) * (0.5 + 0.5 * f);
        float rad = (0.018 + 0.020 * f) * (1.05 - u * 0.35);
        return vec4(qXZ.x, y, qXZ.y, rad);
    }

    if (limb < 21) {
        float root = float(limb / 3);
        float u = (float(limb % 3) + endK) / 3.0;
        vec2 ri = key + vec2(7.16, root * 1.23);
        float h = hash21(ri);
        float k = hash21(ri + vec2(9.72));
        float j = hash21(ri + vec2(1.78, 12.9));
        float f = hash21(ri + vec2(5.43, 29.2));
        float theta = root * 2.404 + 3.87 * b + 1.45 * h;
        float lengthXZ = 1.15 + 1.88 * f;
        vec3 startP = mix(foot, elbow, 0.027 + 0.77 * k);
        vec2 span = vec2(cos(theta), sin(theta)) * lengthXZ;
        float tx = x + span.x - 0.55 * side;
        float tz = z + span.y;
        float mid = lagoonCenterX(tz);
        tx = mid + side * max(2.26 + 0.78 * j, (tx - mid) * side);

        float endY = -0.34;
        if (layer == 1) {
            tx += (k-0.5)*1.12+side*(0.85*j-0.52);
            tz = clamp(tz+(h-0.5)*2.45,z-3.68,z+3.68);
            float center = lagoonCenterX(tz);
            tx = center + side * max(2.22 + 0.54*h,(tx-center)*side);
            endY -= 0.18+0.32*h;
        }

        // Compute the tangent from the constrained foothold. Short roots
        // lose their arch gradually, so the crown cannot double back.
        vec2 reach = vec2(tx,tz)-startP.xz;
        vec2 curl = vec2(-reach.y,reach.x)*(0.49-j)*0.203;
        float arc = smoothstep(0.411,2.47,length(reach));
        float wave = sin(u*(TAU*0.5));
        float horizEase = mix(u,pow(u,0.74),0.65+0.35*arc);
        vec2 q = startP.xz+reach*horizEase+curl*wave;
        float dropEase = pow(u,1.37+0.29*k+0.23*arc);
        float y = mix(startP.y,endY,dropEase)+wave*(0.163+0.151*j)*arc*(1.0-0.49*u);
        float radius = thick * (0.095 + 0.072 * h) * (1.06 - u * 0.56 - 0.14 * wave);
        if (layer == 1) { radius *= 0.42+0.24*k; }
        q.y = clamp(q.y, z - 3.68, z + 3.68);
        return vec4(q.x, y, q.y, radius);
    }

    if (limb < 24) {
        int j = limb - 21;
        vec3 lo = foot;
        vec3 hi = elbow;
        if (j == 1) { lo = elbow; hi = forkP; }
        if (j == 2) { lo = forkP; hi = top; }
        float u = (float(j) + endK) / 3.0;
        float rad = girth * (1.12 - 0.20 * (float(j) + endK));
        vec3 p = mix(lo, hi, endK);
        if (layer == 1) {
            p += vec3(side * (1.75 * b - 1.65), 0.14, 1.55 * (0.5 - c)) * u;
            rad *= 0.64;
        }
        return vec4(p, rad);
    }

    int stem = (limb - 24) / 2;
    vec2 ri = key + vec2(34.23, float(stem) * 7.79);
    float h = hash21(ri);
    float k = hash21(ri + vec2(9.12));
    float j = hash21(ri + vec2(8.82, 12.07));
    vec3 stemBase = mix(elbow, forkP, k);
    if (stem >= 2) { stemBase = mix(forkP, top, 0.25 + h * 0.55); }
    float reach = 2.75 + 2.05 * h;
    if (stem == 2) { reach = -1.85; }
    vec3 distal = stemBase + vec3(-side * reach, 0.65 + 1.85 * j, (0.48 - k) * 4.65);
    vec3 ctrl = mix(stemBase, distal, 0.50) + vec3(-side * 0.22, 0.92 + 0.68 * h, (k - 0.52) * 0.72);
    float u = (float(limb % 2) + endK) * 0.5;
    float omt = 1.0 - u;
    vec3 pos = omt * omt * stemBase + 2.0 * omt * u * ctrl + u * u * distal;
    float r = (0.068 + 0.058 * j) * (1.0 - u * 0.72);
    if (layer == 1) {
        vec3 offB = vec3(0.75 - 1.55 * h, 0.78 * (j - 0.22), 2.45 * (0.46 - j));
        pos += u * offB + vec3(0.0, 0.28 * sin(u * (TAU*0.5)), 0.0);
        r *= 0.45;
    }
    pos.z = clamp(pos.z, z - 3.68, z + 3.68);
    return vec4(pos, r);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

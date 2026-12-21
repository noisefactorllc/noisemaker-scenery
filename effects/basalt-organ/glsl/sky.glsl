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

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.5;
    float v = 0.0;
    for (int i = 0; i < 5; i++) {
        v += a * noise2(p);
        p = vec2(1.63 * p.x - 1.25 * p.y, 1.25 * p.x + 1.63 * p.y) + vec2(8.31, 3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }

// A rising bank of Atlantic stratocumulus is sampled along each ray.
// Integrate the tinted light reaching successive layers of cloud.
vec3 overcast(vec3 ray, vec3 base, float t) {
    if (ray.y<0.014 || abs(ray.x)>0.76) { return base; }
    vec2 slope = ray.xz/max(0.064,ray.y+0.108);
    vec2 drift = vec2(0.218*sin(t),0.112*cos(t));
    float visibility = 1.0;
    vec3 sum = vec3(0.0);
    for (int i = 0; i<7; i++) {
        float h = float(i)/6.0;
        vec2 p = slope*(1.34+0.24*h)+drift;
        float mass = fbm(p+vec2(1.3,3.81));
        float lobe = noise2(p*4.21+vec2(3.2*h,0.0));
        float rho = smoothstep(0.45,0.72,mass+0.23*lobe-0.79*sq(h-0.52));
        float shade = noise2(p*2.6+vec2(0.22,0.53));
        float silver = sat(0.41+0.48*h+0.23*shade-0.37*rho);
        vec3 c = mix(vec3(0.197,0.167,0.142),vec3(1.41,1.24,1.032),silver);
        float alpha = 1.0-exp(-0.73*rho);
        sum += c*alpha*visibility;
        visibility *= 1.0-alpha;
    }
    return mix(base,sum+visibility*base,smoothstep(0.025,0.167,ray.y)*(1.0-smoothstep(0.64,0.76,abs(ray.x))));
}

// Cached golden sunlit Atlantic coastal sky, textured clouds & craggy distant sea stacks.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718 * fract(time);
    vec2 uv = pixel / vec2(864.0, 384.0);
    float az = (uv.x - 0.5) * 2.4;
    float el = -0.10 + uv.y * 1.15;

    vec3 ray = normalize(vec3(sin(az) * cos(el), sin(el), cos(az) * cos(el)));
    vec3 sunDir = normalize(vec3(-0.04, 0.11, 0.99));
    float sunDot = sat(dot(ray, sunDir));
    float sunDist = length(ray - sunDir);

    vec2 slope = ray.xy / max(0.28, ray.z + 0.12);
    vec2 drift = vec2(0.18 * cos(t), 0.11 * sin(t));
    vec2 q = vec2(slope.x * 3.4, slope.y * 5.6) + drift;
    float w1 = fbm(q * 1.35 + vec2(1.9, 3.4));
    float w2 = fbm(q * 2.85 + vec2(w1 * 1.5, -w1 * 0.9) - drift * 0.6);
    float cloud = smoothstep(0.28, 0.76, w1 * 0.64 + w2 * 0.44);

    float sunBoost = 0.58 + 0.62 * sunlight;
    vec3 upperSky = vec3(0.28, 0.38, 0.44);
    vec3 horizonGold = vec3(1.18, 0.86, 0.48) * sunBoost;
    vec3 cloudShadow = vec3(0.32, 0.28, 0.23) * (0.65 + 0.35 * sunBoost);
    vec3 cloudEdge = vec3(1.56, 1.12, 0.56) * sunBoost;

    float hGrad = exp(-4.5 * max(0.0, ray.y + 0.02));
    vec3 col = mix(upperSky, horizonGold, hGrad);
    float silver = sat((1.0 - cloud) * 0.44 + exp(-4.2 * sunDist) * (0.38 + 0.62 * w2));
    col = mix(col, mix(cloudShadow, cloudEdge, silver * 0.84), cloud * 0.88 * smoothstep(-0.04, 0.22, ray.y));

    // Luminous soft golden sun haze behind coastal clouds (preserving cloud texture).
    col += vec3(1.10, 0.78, 0.38) * sunBoost * (0.34 * exp(-6.2 * sunDist) + 0.48 * exp(-22.0 * sunDist) * (0.50 + 0.50 * (1.0 - cloud)));

    col = overcast(ray,col,t);
    // Craggy distant volcanic headland and sea stacks along the lower-left Atlantic horizon.
    float crag = fbm(vec2(slope.x * 58.0, 2.7)) * 0.022 + noise2(vec2(slope.x * 315.0, 9.1)) * 0.017;
    float sHead = (0.089 - abs(slope.x + 0.116) * 1.63 + crag * 1.15) - slope.y;
    float sNeedle = (0.042 - abs(slope.x + 0.073) * 2.95 + crag * 0.72) - slope.y;
    float sSpire = (0.026 - abs(slope.x + 0.034) * 3.40 + crag * 0.55) - slope.y;
    float stacks = max(sHead, max(sNeedle, sSpire));
    if (stacks > -0.002 && slope.y > -0.042) {
        float sMask = smoothstep(-0.0012, 0.0018, stacks) * smoothstep(-0.042, -0.012, slope.y);
        float rimLit = exp(-max(0.0, stacks) * 140.0);
        vec3 rockSil = mix(vec3(0.18, 0.16, 0.13), horizonGold * 0.62, 0.072 + 0.129 * mist);
        rockSil += vec3(0.22, 0.15, 0.073) * sunBoost * rimLit;
        col = mix(col, rockSil, sMask);
    }

    // Distant sunlit Atlantic surf horizon band below y = 0.
    if (ray.y < 0.002) {
        float surfMask = 1.0 - smoothstep(-0.012, 0.002, ray.y);
        float waveBand = fbm(vec2(slope.x * 22.0, slope.y * 55.0 - 0.45 * sin(t)));
        vec3 distantSea = mix(vec3(0.14, 0.26, 0.28), horizonGold * 0.76, 0.34 + 0.44 * waveBand * exp(-4.8 * abs(slope.x)));
        col = mix(col, distantSea, surfMask);
    }

    return vec4(max(col, vec3(0.0)), sunDot);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

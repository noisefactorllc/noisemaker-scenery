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
uniform float curtain;
uniform float braid;
uniform float power;
uniform float beacon;
uniform float ripples;
uniform float wind;
uniform float snow;
uniform float focus;
uniform highp sampler2D weatherTex;
uniform highp sampler2D cityTex;
out vec4 fragColor;

float phaseAngle() {
    return 6.28318530718*fract(time);
}

float zoom() {
    return mix(1.083,1.346,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.211+0.052*altitude)*resolution)*span/resolution.y;
}
float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}


vec4 field(vec2 p) {
    vec2 g = fract(p)*512.0;
    ivec2 i = ivec2(floor(g));
    ivec2 j = (i+ivec2(1)) & ivec2(511);
    vec2 f = fract(g);
    return mix(mix(texelFetch(weatherTex,i,0),texelFetch(weatherTex,ivec2(j.x,i.y),0),f.x),
               mix(texelFetch(weatherTex,ivec2(i.x,j.y),0),texelFetch(weatherTex,j,0),f.x),f.y);
}

vec4 mirror(vec2 uv) {
    ivec2 dims = ivec2(textureSize(cityTex,0));
    vec2 q = uv*vec2(dims)-vec2(0.5);
    ivec2 base = ivec2(floor(q));
    vec2 t = fract(q);
    ivec2 hi = dims-ivec2(1);
    ivec2 i = clamp(base,ivec2(0),hi);
    ivec2 j = clamp(base+ivec2(1),ivec2(0),hi);
    return mix(mix(texelFetch(cityTex,i,0),texelFetch(cityTex,ivec2(j.x,i.y),0),t.x),
               mix(texelFetch(cityTex,ivec2(i.x,j.y),0),texelFetch(cityTex,j,0),t.x),t.y);
}

// Pin the Fresnel reflection to the same eye as the mountain and its lights.
vec4 draw(vec2 pixel) {
    vec2 p = projectView(pixel);
    vec2 uv = pixel/resolution;
    if (p.y>=0.0) { return texelFetch(cityTex,ivec2(pixel),0); }
    float ph = phaseAngle();
    vec2 orbit = vec2(cos(ph),sin(ph));
    float dep = -p.y;
    vec2 world = vec2(p.x,0.89)/(dep+0.045);
    world.x += 1.36*(travel-0.5);
    vec3 n = field(world*vec2(0.084,0.81)+0.086*orbit).rgb;
    float crest = field(world*vec2(0.21,1.82)+0.07*orbit.yx).r;
    float wave = n.r-0.5+0.46*(crest-0.5);
    float rough = (0.013+dep*0.27)*(0.43+ripples);
    float y = 0.211+altitude*0.052;
    vec2 pos = vec2(uv.x,2.0*y-uv.y);
    pos += vec2(0.084*(n.g-0.5),wave)*rough;
    // Collapse the central reconstruction tap into the mirror sample.
    // Fade grazing waves at the shore and keep every sample on the sky
    // side of the waterline even when the reflected image is cropped.
    float ridge = y+0.6/resolution.y;
    pos.y = max(ridge,pos.y);
    vec3 reflected = mirror(pos).rgb;
    vec3 glimmer = vec3(0.0);
    for (int i = 1;i<=2;i++) {
        vec2 drift = vec2(0.004,crest)*float(i)*rough;
        glimmer += mirror(pos+drift).rgb;
        glimmer += mirror(vec2(pos.x-drift.x,max(ridge,pos.y-drift.y))).rgb;
    }
    vec3 lake = reflected*0.68+glimmer*0.08;
    lake *= vec3(0.76,0.84,0.94)*(0.66-0.81*min(0.54,dep));
    // A broken path of moon glitter follows the crescent horizontally.
    // Use the same field as the waves so the highlights ride the crests.
    float mx = p.x-min(0.544,0.366+0.215*max(0.0,resolution.x/resolution.y-0.72))+0.06*travel;
    float spread = 0.017+0.21*dep;
    float pathX = (mx+0.82*spread*(n.g-0.5))/spread;
    float sheen = exp(-1.55*pathX*pathX);
    float scale = min(1.0,dep*5.4);
    float normal = wave+0.37*(crest-0.5)+0.16*(n.g-0.5);
    float glitter = smoothstep(0.111,0.248,normal)*smoothstep(0.40,0.64,crest);
    lake += vec3(0.45,0.86,1.09)*sheen*scale*(0.039+2.14*glitter);
    float spec = smoothstep(0.26,0.38,wave);
    lake += vec3(0.05,0.29,0.36)*spec;

    // Crisp polygonal Arctic ice floes & drifting brash-ice slabs breaking up the mirrored fjord water.
    if (dep > 0.028) {
        vec2 floeWorld = world * vec2(0.24, 0.35);
        vec3 air = field(floeWorld * 2.4).rgb;
        float shoreIce = smoothstep(0.028, 0.18, dep);
        float bankCluster = smoothstep(0.095, 0.56, abs(p.x + 0.21 * (travel - 0.5)) + 0.16 * dep);
        float patchMask = field(floeWorld * 0.72 + 0.05 * (air.rg - vec2(0.5))).r;

        // Voronoi polygonal ice plates with dark unfrozen melt channels and crisp snow-rimmed bevels
        vec2 plateCoord = world * vec2(1.18, 1.85) + 0.34 * (air.rg - vec2(0.5));
        vec2 cell = floor(plateCoord);
        vec2 f = fract(plateCoord);
        float closest = 4.0;
        float second = 4.0;
        float cellId = 0.0;
        for (int j = -1; j <= 1; j++) {
            for (int i = -1; i <= 1; i++) {
                vec2 off = vec2(float(i), float(j));
                vec2 cid = cell + off;
                vec2 seed = vec2(hashCell(cid), hashCell(cid + vec2(17.0, 38.0)));
                vec2 v = off + vec2(0.14) + 0.72 * seed - f;
                float d = dot(v, v);
                if (d < closest) {
                    second = closest;
                    closest = d;
                    cellId = hashCell(cid + vec2(53.0, 91.0));
                } else {
                    second = min(second, d);
                }
            }
        }
        float edgeGap = sqrt(second) - sqrt(closest);
        float floePresent = smoothstep(0.43, 0.56, patchMask + 0.57 * bankCluster + 0.26 * cellId - 0.46);
        // Carve crisp open water leads between individual floating ice plates
        float plateBody = smoothstep(0.045, 0.125, edgeGap) * floePresent * shoreIce;
        float snowRim = smoothstep(0.032, 0.095, edgeGap) * (1.0 - smoothstep(0.11, 0.22, edgeGap)) * floePresent * shoreIce;
        float fineRime = field(world * vec2(4.2, 6.4) + vec2(cellId * 3.1, 0.4)).r;

        // Pale glacial blue-white slabs tinted subtly by aurora emerald and warm golden citadel reflection
        vec3 warmBounce = vec3(0.072, 0.035, 0.012) * beacon * exp(-5.5 * p.x * p.x) * (1.0 - smoothstep(0.03, 0.35, dep));
        vec3 auroraTint = vec3(0.018, 0.033, 0.026) * power;
        vec3 plateCol = mix(vec3(0.14, 0.28, 0.42), vec3(0.38, 0.58, 0.74), 0.38 + 0.44 * fineRime + 0.18 * cellId);
        plateCol += auroraTint * (0.4 + 0.6 * air.g) + warmBounce * (0.55 + 0.45 * fineRime);
        // Beveled snow-white ice slab edge catching moonlight
        vec3 rimCol = vec3(0.725, 1.0, 1.2) * (0.65 + 0.35 * air.r) + warmBounce * 1.4;
        plateCol = mix(plateCol, rimCol, snowRim * 0.78);

        // Subtle slushy brash-ice fringe along the immediate dark-water seam
        float brash = smoothstep(0.012, 0.052, edgeGap) * (1.0 - plateBody) * floePresent * shoreIce * smoothstep(0.45, 0.82, air.b);
        lake = mix(lake, vec3(0.18, 0.36, 0.48), brash * 0.42);
        lake = mix(lake, plateCol * (0.48 + 0.3 * fineRime), plateBody * (0.76 + 0.20 * shoreIce));
    }
    return vec4(lake, min(22.0, 1.3 / (dep + 0.015)));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

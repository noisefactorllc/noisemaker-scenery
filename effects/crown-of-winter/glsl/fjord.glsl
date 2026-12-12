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
    return mix(0.92,1.16,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.277+0.055*altitude)*resolution)*span/resolution.y;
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
    world.x += 1.36*travel;
    vec3 n = field(world*vec2(0.068,0.34)+0.086*orbit).rgb;
    float crest = field(world*vec2(0.154,0.94)+0.07*orbit.yx).r;
    float wave = n.r-0.5+0.46*(crest-0.5);
    float rough = (0.024+dep*0.44)*(0.43+ripples);
    float y = 0.277+altitude*0.055;
    vec2 pos = vec2(uv.x,2.0*y-uv.y);
    pos += vec2(0.21*(n.g-0.5),wave)*rough;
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
    vec3 lake = reflected*0.592+glimmer*0.102;
    lake *= vec3(0.63,0.84,0.94)*(0.71-0.9*min(0.54,dep));
    // A broken path of moon glitter follows the crescent horizontally.
    // Use the same field as the waves so the highlights ride the crests.
    float mx = p.x-0.304+0.06*travel;
    float spread = 0.017+0.21*dep;
    float pathX = (mx+0.82*spread*(n.g-0.5))/spread;
    float sheen = exp(-1.55*pathX*pathX);
    float scale = min(1.0,dep*5.4);
    float normal = wave+0.37*(crest-0.5)+0.16*(n.g-0.5);
    float glitter = smoothstep(0.111,0.248,normal)*smoothstep(0.40,0.64,crest);
    lake += vec3(0.45,0.86,1.09)*sheen*scale*(0.039+2.14*glitter);
    float spec = smoothstep(0.26,0.38,wave);
    lake += vec3(0.05,0.29,0.36)*spec;
    // The near ice is locked to the bank rather than the sliding ripples.
    // A ridged network exposes separate lips of rime and blue ice at a seam.
    if (dep>0.082) {
        vec2 floe = world*vec2(0.126,0.201);
        vec3 air = field(floe*2.5).rgb;
        float frost = field(floe+0.037*(air.rg-0.5)).r;
        float thickness = smoothstep(0.56,0.623,frost)*smoothstep(0.082,0.33,dep);
        float lip = exp(-92.0*abs(frost-0.601));
        if (thickness>0.0) {
            vec2 warped = world*vec2(2.28,3.41)+0.39*(air.rg-0.5);
            vec2 cell = floor(warped);
            vec2 f = fract(warped);
            float closest = 4.0;
            float second = 4.0;
            for (int j = -1; j<=1; j++) {
                for (int i = -1; i<=1; i++) {
                    vec2 off = vec2(float(i),float(j));
                    vec2 seed = vec2(hashCell(cell+off),hashCell(cell+off+vec2(17.0,38.0)));
                    vec2 v = off+0.12+0.76*seed-f;
                    float d = dot(v,v);
                    second = min(second,max(closest,d));
                    closest = min(closest,d);
                }
            }
            float gap = sqrt(second)-sqrt(closest);
            float crack = (1.0-smoothstep(0.012,0.057,gap))*smoothstep(0.48,0.68,frost+0.12*air.g);
            float rind = exp(-58.0*abs(gap-0.075));
            vec3 glacier = vec3(0.048,0.151,0.245)*(0.31+1.29*air.r);
            glacier += vec3(0.16,0.38,0.52)*rind*(0.32+air.g);
            glacier *= 1.0-0.82*crack;
            lake = mix(lake,glacier,thickness);
        }
        lake += vec3(0.19,0.45,0.52)*lip*smoothstep(0.082,0.27,dep)*(0.46+air.g);
    }
    return vec4(lake,min(22.0,1.3/(dep+0.015)));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

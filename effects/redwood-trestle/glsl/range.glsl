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
uniform float mist;
uniform float foliage;
uniform float water;
uniform float warmth;
uniform highp sampler2D peakTex;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }

// Gently meandering coastal redwood ravine creek centerline.
float creekCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.

// Project the same crown openings onto the understory and onto the
// suspended droplets. Follow the light path rather than the view plane.

// Fixed tree lines beyond the ravine. Reproject the same canopy from
// the water hit so its reflected crowns track the moving viewpoint.

// Square timbers, through-bolted sway braces and low stone footings.

// A single stem position for bark and crown, including the deck clearing.

// Trace towering furrowed coastal redwood trunks flanking the ravine.

// Sample both layers on the same footprint for the wet contact line.

// Solve the rib curvature in the local frond frame. Invert the oblique
// leaflet pitch so the mask and venation track the very same pinna.

vec3 camera() {
    float t = TAU*fract(time);
    float zScroll = fract(travel)*PERIOD_Z;
    float swayX = (sat(drift)-0.5)*1.45+0.14*sin(t);
    float altY = 1.27+(sat(altitude)-0.5)*0.75+0.04*cos(2.0*t);
    return vec3(creekCenterX(zScroll)+swayX,altY,zScroll);
}
// Bound a pencil of forward rays against the exact tile maxima. All
// columns between the two extreme slopes are included at both faces.
vec4 draw(vec2 pixel) {
    vec3 o = camera();
    vec2 sx = (vec2(pixel.x-192.0)+vec2(-0.501,0.501))/120.0;
    vec4 sy = (pixel.y*4.0-130.01+vec4(0.0,1.0,2.0,3.0))/128.0;
    vec4 starts = vec4(0.0);
    vec4 openRay = vec4(1.0);
    float lo = 0.0;
    int tile = int(floor((o.z-0.015625)*4.0));
    for (int j = 0; j<137; j++) {
        float hi = float(tile+j+1)*0.25+0.015625-o.z;
        vec2 a = sx*lo;
        vec2 b = sx*hi;
        int start = int(floor(4.0*(o.x+min(a.x,b.x))+31.935));
        int endX = int(floor(4.0*(o.x+max(a.y,b.y))+31.94));
        float upper = 0.014;
        int y = (tile+j+192)%96;
        for (int i = 0; i<5; i++) {
            if (start+i>endX) { break; }
            upper = max(upper,texelFetch(peakTex,ivec2(clamp(start+i,0,63),y),0).x);
        }
        vec4 minY = o.y+min(sy*lo,sy*hi);
        if (minY.w<=upper+0.0008) { break; }
        openRay *= step(vec4(upper+0.0008),minY);
        starts = mix(starts,vec4(hi),openRay);
        lo = hi;
        if (minY.x>7.71 && sy.x>=0.0) { starts = mix(starts,vec4(35.0),openRay); break; }
    }
    return starts;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

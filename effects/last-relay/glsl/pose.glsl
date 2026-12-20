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
out vec4 fragColor;

float floorAt(vec2 p) {
    vec2 px = clamp(p / 0.125 + vec2(255.5, 47.5), vec2(0.0), vec2(510.999, 510.999));
    ivec2 i = ivec2(floor(px));
    vec2 f = fract(px);
    return mix(mix(texelFetch(landTex, i, 0).r, texelFetch(landTex, i + ivec2(1, 0), 0).r, f.x),
               mix(texelFetch(landTex, i + ivec2(0, 1), 0).r, texelFetch(landTex, i + ivec2(1, 1), 0).r, f.x), f.y);
}

// Pack 6 skeletal dishes into 4x24 rgba32f (4 rows per dish):
// row 0: (hub.xyz, radius)
// row 1: (axis.xyz, focal)
// row 2: (right.xyz, groundY)
// row 3: (boundCenter.xyz, boundRadius)
// Dishes face in dramatic 3/4 side-underside profiles toward the upper-right storm,
// revealing both curved convex rear truss ribs and concave open front lattice.
vec4 draw(vec2 pixel) {
    float t = 6.28318530718 * fract(time);
    int row = int(floor(pixel.y));
    int d = row / 4;
    int slot = row - d * 4;

    vec2 baseXZ = vec2(-5.45, 13.1);
    float radius = 4.25;
    float focal = 3.05;
    float plinthH = 2.90;
    float yawBase = 1.12;
    float elevBase = 0.60;
    float phase = 0.0;
    float side = 1.0;

    if (d == 1) {
        baseXZ = vec2(-17.0, 24.5);
        radius = 2.95;
        focal = 2.15;
        plinthH = 2.55;
        yawBase = 1.02;
        elevBase = 0.68;
        phase = 1.25;
        side = 1.0;
    } else if (d == 2) {
        baseXZ = vec2(-0.55, 29.0);
        radius = 2.65;
        focal = 1.95;
        plinthH = 2.40;
        yawBase = 0.94;
        elevBase = 0.72;
        phase = 2.45;
        side = 1.0;
    } else if (d == 3) {
        baseXZ = vec2(6.55, 19.6);
        radius = 3.45;
        focal = 2.50;
        plinthH = 2.85;
        yawBase = 1.06;
        elevBase = 0.64;
        phase = 3.65;
        side = -1.0;
    } else if (d == 4) {
        baseXZ = vec2(14.8, 30.2);
        radius = 2.80;
        focal = 2.05;
        plinthH = 2.50;
        yawBase = 1.16;
        elevBase = 0.70;
        phase = 4.85;
        side = -1.0;
    } else if (d == 5) {
        baseXZ = vec2(25.4, 41.5);
        radius = 2.55;
        focal = 1.88;
        plinthH = 2.35;
        yawBase = 1.22;
        elevBase = 0.74;
        phase = 5.75;
        side = -1.0;
    }

    float groundY = floorAt(baseXZ);
    float scanShift = (scan - 0.5);
    float elev = clamp(elevBase + 0.34 * scanShift + 0.14 * sin(t + phase) + 0.045 * cos(2.0 * t - phase), 0.32, 1.12);
    float yaw = yawBase + 0.18 * scanShift * side + 0.08 * cos(t + phase);

    // Axis points up-and-right in 3/4 profile (sin(yaw)>0 -> +x, -cos(yaw)<0 -> slightly toward viewer).
    vec3 axis = normalize(vec3(sin(yaw) * cos(elev), sin(elev), -cos(yaw) * cos(elev)));
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), axis));
    // Mount dish pivot well clear of concrete bunker cap so pedestal & railings read cleanly below bowl.
    vec3 pivot = vec3(baseXZ.x, groundY + plinthH + 0.42 * radius, baseXZ.y);
    // Offset bowl vertex slightly forward along bore axis so yoke sits strictly behind rear truss.
    vec3 hub = pivot + axis * (0.14 * radius);

    vec3 boundCenter = vec3(baseXZ.x, groundY + plinthH * 0.55 + 0.45 * radius, baseXZ.y) + axis * (0.32 * radius);
    float boundRadius = max(plinthH * 0.78 + radius * 1.28, radius * 1.55 + focal * 0.48);

    if (slot == 0) { return vec4(hub, radius); }
    if (slot == 1) { return vec4(axis, focal); }
    if (slot == 2) { return vec4(right, groundY); }
    return vec4(boundCenter, boundRadius);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

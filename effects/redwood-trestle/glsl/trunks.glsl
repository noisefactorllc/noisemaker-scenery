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
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }

float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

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

vec3 trestleFrame(vec3 p) {
    float z = (wrapMod(p.z-0.45*p.x-1.5,PERIOD_Z)-12.0)*0.9119215;
    return vec3(p.x*1.0965856+0.45*z,p.y,z);
}

// Square timbers, through-bolted sway braces and low stone footings.

// A single stem position for bark and crown, including the deck clearing.
vec3 treeRoot(float row, float side, float fc) {
    float r = wrapMod(row,6.0);
    float a = hash21(vec2(r*73.0+fc*31.0,side*190.0+50.0));
    float b = hash21(vec2(r*117.0+fc*59.0,side*290.0+130.0));
    float z = (row+0.5)*4.0;
    float x = creekCenterX(z)+side*(4.71+fc*2.23+1.15*(a-0.5));
    float depth = z+(b-0.5)*2.1;
    return vec3(x,a,depth);
}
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
vec4 trunkAt(float rMod, float side, float fc) {
    vec3 root = treeRoot(rMod,side,fc);
    float h3 = hash21(vec2(rMod*171.0+fc*93.0,side*370.0+70.0));
    float rad = 0.44+0.34*h3;
    if (abs(trestleFrame(root).z)<1.94) { rad = -1.0; }
    return vec4(root,rad);
}

// Bin whole leaning trunks in slope space. The disk includes the
// flared foot, expanded by the width of the pencil at its far edge.
vec4 draw(vec2 pixel) {
    if (pixel.y<6.0) {
        if (pixel.x>=4.0) { return vec4(0.0); }
        return trunkAt(floor(pixel.y),2.0*step(2.0,pixel.x)-1.0,wrapMod(floor(pixel.x),2.0));
    }
    vec3 eye = camera();
    float slope = (pixel.x-256.0)/128.0;
    float size = sqrt(1.0+slope*slope);
    uint mask = 0u;
    for (int r = 0; r<10; r++) {
        float row = floor(eye.z/4.0)+float(r);
        float dz = (row+0.5)*4.0-eye.z;
        if (dz< -1.21 || dz>34.01) { continue; }
        float k = wrapMod(row,6.0);
        for (int j = 0; j<4; j++) {
            vec4 tree = trunkAt(k,2.0*step(2.0,float(j))-1.0,float(j%2));
            float z = tree.z+(row-k)*4.0-eye.z;
            float radius = 1.69*tree.w;
            float extent = size*radius+0.004*(abs(z)+radius)+0.003;
            if (tree.w>0.0 && abs(tree.x-eye.x-slope*z)<=extent) {
                mask |= 1u<<uint(r*2+j%2);
            }
        }
    }
    return vec4(float(mask),0.0,0.0,0.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

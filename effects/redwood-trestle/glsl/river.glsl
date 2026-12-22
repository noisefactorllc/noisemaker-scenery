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
uniform highp sampler2D landTex;
uniform highp sampler2D peakTex;
uniform highp sampler2D rangeTex;
in vec2 v_texCoord;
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
float terrain(vec3 eye, vec3 ray, float limit, int layer) {
    vec2 gridOrigin = eye.xz*32.0+vec2(255.5,-0.5);
    vec2 velocity = ray.xz*32.0;
    vec2 dir = step(vec2(0.0),velocity);
    vec2 inv = (dir*2.0-vec2(1.0))/max(abs(velocity),vec2(0.0000001));
    if (gridOrigin.x<0.001 || gridOrigin.x>510.999) { return 180.0; }
    float span = min(limit,(mix(0.001,510.999,dir.x)-gridOrigin.x)*inv.x);
    float a = 0.0;
    vec2 slope = ray.xy/max(0.00001,ray.z);
    ivec2 tileId = ivec2(floor(slope*vec2(120.0,128.0)+vec2(192.0,128.0)));
    if (ray.z>0.0 && tileId.x>=0 && tileId.x<384 && tileId.y>=0 && tileId.y<256) {
        vec4 startAt = texelFetch(rangeTex,ivec2(tileId.x,tileId.y/4),0);
        a = max(0.0,startAt[tileId.y%4]/ray.z-0.00012);
    }
    if (layer==1 && eye.y>0.014) {
        if (ray.y>=0.0) { return 180.0; }
        a = max(a,(0.014-eye.y)/ray.y);
    }
    float coarseTo = 0.0;
    float checkTo = 0.0;
    for (int k = 0; k<1650; k++) {
        if (a>=span) { break; }
        float h = eye.y+ray.y*a;
        if (ray.y>0.0 && h>7.71) { break; }
        vec2 g = gridOrigin+velocity*(a+0.000026);
        if (a>=checkTo-0.000001) {
            if (a>=coarseTo-0.000001) {
                vec2 block = floor(g*0.03125);
                vec2 edge = ((block+dir)*32.0-gridOrigin)*inv;
                coarseTo = min(span,min(edge.x,edge.y));
                float upper = texelFetch(peakTex,ivec2(int(block.x)*4,(int(block.y)+96)%24*4),0)[layer+2];
                if (min(h,eye.y+ray.y*coarseTo)>upper) {
                    a = max(a+0.00001,coarseTo);
                    continue;
                }
            }
            vec2 tile = floor(g*0.125);
            vec2 boundary = ((tile+dir)*8.0-gridOrigin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            float ceiling = texelFetch(peakTex,ivec2(int(tile.x),(int(tile.y)+384)%96),0)[layer];
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        vec2 cell = floor(g);
        vec2 next = (cell+dir-gridOrigin)*inv;
        float b = min(span,min(next.x,next.y));
        ivec2 i = ivec2(int(cell.x),(int(cell.y)+3072)%768);
        ivec2 j = ivec2(i.x+1,(i.y+1)%768);
        float h00 = texelFetch(landTex,i,0)[layer];
        float h10 = texelFetch(landTex,ivec2(j.x,i.y),0)[layer];
        float h01 = texelFetch(landTex,ivec2(i.x,j.y),0)[layer];
        float h11 = texelFetch(landTex,j,0)[layer];
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            vec2 uv = gridOrigin+velocity*a-cell;
            vec2 sl = vec2(h10-h00,h01-h00);
            float twist = h00-h10-h01+h11;
            float c = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            float m = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            float q = -twist*velocity.x*velocity.y;
            float disc = m*m-4.0*q*c;
            if (disc>=0.0) {
                float denom = sqrt(disc)-m;
                if (denom>0.0000001) {
                    float root = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 180.0;
}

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
vec4 draw(vec2 uv) {
    vec2 res = max(resolution, vec2(1.0));
    vec2 film = (uv - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = fract(time) * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.45 + 0.14 * sin(t);
    vec3 eye = camera();
    vec3 lookAt = vec3(creekCenterX(zScroll + 14.0) + swayX * 0.25, 2.77 + (sat(altitude) - 0.5) * 0.35, 16.0+zScroll);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 1.084 + right * film.x + up * film.y);

    vec3 sunDir = normalize(vec3(-0.34, 0.558, 0.79));

    // Below the lowest possible wave, the stream bed is only
    // visible to the refracted ray. Stop the primary there.
    float floorLimit = min(34.0,(eye.y+0.014)/max(-ray.y,0.00001));
    float ground = terrain(eye,ray,floorLimit,0);
    float lake = 180.0;
    if (eye.y+ray.y*min(34.0,ground)<0.024) { lake = terrain(eye,ray,min(34.0,ground),1); }
    return vec4(ground,lake,0.0,0.0);
}

void main() { fragColor = draw(v_texCoord); }

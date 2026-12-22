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
uniform float energy;
uniform float transit;
uniform highp sampler2D boundsTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}
vec3 camera() {
    return vec3(-0.437+0.73*(travel-0.5),1.219+0.581*(altitude-0.5),-1.39+2.31*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float t = 6.28318530718*fract(time);
    float tall = 1.0-smoothstep(0.641,1.47,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.327);
    film = turn(film,0.013*sin(t));
    vec2 yz = turn(vec2(film.y,0.973-0.127*tall),-0.149+0.061*(altitude-0.5)+0.013*sin(t));
    vec2 xz = turn(vec2(film.x,yz.y),0.079*(travel-0.5)-0.071+0.27*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.42,0.28,1.0)); }
// Tile the direct view, its reflection and the parallel shadow projection.
// Reject an AABB only if it lies wholly beyond a separating plane.
vec4 draw(vec2 pixel) {
    bool solar = pixel.y>=128.0;
    int groupId = int(pixel.x)/96;
    vec3 eye = camera();
    if (pixel.y>=64.0) { eye.y = 0.062-eye.y; }
    if (solar) { eye = vec3(0.0); }
    vec2 grid = vec2(48.0,32.0);
    vec2 tile = floor(pixel)-vec2(float(groupId)*96.0,64.0*floor(pixel.y/64.0));
    vec2 lo = tile/grid-vec2(1.0);
    vec2 hi = lo+vec2(1.0)/grid;
    vec2 low = vec2(1.0)-abs(lo);
    vec2 high = vec2(1.0)-abs(hi);
    vec4 words = vec4(0.0);
    for (int lane = 0; lane<4; lane++) {
        uint mask = 0u;
        for (int k = 0; k<24; k++) {
            int j = 96*groupId+lane*24+k;
            vec3 center = texelFetch(boundsTex,ivec2(0,j),0).xyz-eye;
            vec3 ext = texelFetch(boundsTex,ivec2(1,j),0).xyz;
            if (solar) {
                vec2 tilt = sun().xy/sun().z;
                vec2 pos = center.xy-tilt*center.z;
                vec2 reach = ext.xy+abs(tilt)*ext.z;
                vec2 diff = abs(pos-(tile+vec2(0.5)-vec2(32.0,16.0))*0.616)-reach;
                if (max(diff.x,diff.y)<0.313) { mask = mask | (1u<<uint(k)); }
                continue;
            }
            if (center.z+ext.z< -0.001) { continue; }
            vec2 left = (center.xy+ext.xy)*low-center.z*lo+abs(lo)*ext.z;
            vec2 right = center.z*hi+abs(hi)*ext.z-(center.xy-ext.xy)*high;
            if (min(min(left.x,left.y),min(right.x,right.y))> -0.001) {
                mask = mask | (1u<<uint(k));
            }
        }
        words[lane] = float(mask);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

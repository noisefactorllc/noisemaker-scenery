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
uniform float arc;
uniform float drift;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
out vec4 fragColor;

vec3 sun() { return normalize(vec3(0.771,0.281,1.0)); }

// Clip a ray against opposite faces of one bevelled crystal. Keep
// both distances to estimate the optical path through the plate.
vec2 faces(vec2 span, float p, float v, float h) {
    float a = (-h-p)*v;
    float b = (h-p)*v;
    return vec2(max(span.x,min(a,b)),min(span.y,max(a,b)));
}
vec3 inverseRay(vec3 d) {
    vec3 side = step(vec3(0.0),d)*2.0-vec3(1.0);
    return side/max(abs(d),vec3(0.000001));
}
vec2 facetSpan(vec3 p, vec3 d) {
    vec3 inv = inverseRay(d);
    vec3 a = (-vec3(1.0)-p)*inv;
    vec3 b = (vec3(1.0)-p)*inv;
    vec3 nearV = min(a,b);
    vec3 farV = max(a,b);
    vec2 span = vec2(max(nearV.x,max(nearV.y,nearV.z)),min(farV.x,min(farV.y,farV.z)));
    if (span.x>=span.y) { return span; }
    vec3 slant = inverseRay(vec3(d.x+0.53*d.z,d.x-0.81*d.z,d.y-0.37*d.x+0.21*d.z));
    span = faces(span,p.x+0.53*p.z,slant.x,1.317);
    span = faces(span,p.x-0.81*p.z,slant.y,1.493);
    span = faces(span,p.y-0.37*p.x+0.21*p.z,slant.z,1.279);
    return span;
}
vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = inverseRay(ray);
    for (int g = 0; g < 20; g++) {
        if (ray.y< -0.99 && g<11) { continue; }
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 t0g = (lo.xyz-eye)*inv;
        vec3 t1g = (hi.xyz-eye)*inv;
        vec3 entry = min(t0g,t1g);
        vec3 exitT = max(t0g,t1g);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 rel = eye-texelFetch(poseTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(poseTex,ivec2(1,i),0);
            vec4 v = texelFetch(poseTex,ivec2(2,i),0);
            vec4 w = texelFetch(poseTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 extent = vec3(u.w,v.w,w.w);
            // Analytic tapered icicle, apex at the lower end.
            vec3 a = o/extent;
            vec3 b = d/extent;
            if (i>=110) {
                vec2 chord = facetSpan(a,b);
                if (chord.x>0.0 && chord.x<min(best.x,chord.y)) {
                    best = vec3(chord.x,float(i),chord.y-chord.x);
                }
                continue;
            }
            // Shift to closest axis approach before solving the
            // cone. The two roots can be millimetres apart.
            float middle = -dot(a.xz,b.xz)/max(0.000001,dot(b.xz,b.xz));
            a += middle*b;
            float radius = 0.5+0.5*a.y;
            float aa = dot(b.xz,b.xz)-0.25*b.y*b.y;
            float ab = dot(a.xz,b.xz)-radius*0.5*b.y;
            float det = ab*ab-aa*(dot(a.xz,a.xz)-radius*radius);
            if (det < 0.0 || aa < 0.00001) { continue; }
            float nearT = (-ab-sqrt(det))/aa;
            float farT = nearT+2.0*sqrt(det)/aa;
            if (abs(a.y+nearT*b.y) > 1.0) { continue; }
            nearT += middle;
            farT += middle;
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}
vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(1.91*(travel-0.5),1.41+0.46*altitude-0.33*approach,4.2*(approach-0.5));

}

// Store candidate intersections beside the solar depths. Each texel
// holds a lossless mask for one tile in the camera's slope plane.
float packTile(vec2 pixel) {
    if (pixel.x>=480.0 || pixel.y>=160.0) { return 0.0; }
    vec2 page = floor(pixel/vec2(96.0,80.0));
    int base = (int(page.x)+int(page.y)*5)*24;
    if (base>=200) { return 0.0; }
    vec2 tile = floor(pixel)-page*vec2(96.0,80.0);
    vec2 lo = (tile-vec2(48.0,40.0))*0.03125;
    vec2 hi = lo+vec2(0.03125);
    if (tile.x<0.5) { lo.x = -99.0; }
    if (tile.y<0.5) { lo.y = -99.0; }
    if (tile.x>94.5) { hi.x = 99.0; }
    if (tile.y>78.5) { hi.y = 99.0; }
    vec3 eye = camera();
    uint mask = 0u;
    for (int j = 0; j < 24; j++) {
        int i = base+j;
        if (i>=200) { break; }
        vec3 c = texelFetch(poseTex,ivec2(0,i),0).xyz-eye;
        vec4 u = texelFetch(poseTex,ivec2(1,i),0);
        vec4 v = texelFetch(poseTex,ivec2(2,i),0);
        vec4 w = texelFetch(poseTex,ivec2(3,i),0);
        vec3 r = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w+vec3(0.002);
        vec2 a = c.xy-lo*c.z+r.xy+abs(lo)*r.z;
        vec2 b = hi*c.z-c.xy+r.xy+abs(hi)*r.z;
        if (min(min(a.x,a.y),min(b.x,b.y)) >= 0.0) {
            mask = mask | (1u<<uint(j));
        }
    }
    return float(mask);
}

// Parallel solar rays through an orthographic slice shared by surfaces and mist.
vec4 draw(vec2 pixel) {
    vec3 axis = sun()/sun().z;
    vec3 start = vec3((pixel-vec2(256.0,128.0))*0.077,0.0)+axis*142.0;
    vec3 hit = trace(start,-axis,150.0);
    float roof = 0.0;
    if (pixel.x<312.0 && pixel.y<173.0) {
        vec2 q = (pixel-vec2(156.0,24.0))*0.063;
        vec3 plate = trace(vec3(q.x,2.97,q.y),vec3(0.0,-1.0,0.0),3.0);
        roof = max(0.0,2.97-plate.x);
    }
    return vec4(142.0-hit.x,hit.z,roof,packTile(pixel));
}

void main() { fragColor = draw(gl_FragCoord.xy); }

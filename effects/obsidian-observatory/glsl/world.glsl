#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float orbit;
uniform float track;
uniform float altitude;
uniform float starlight;
uniform float lamps;
uniform float brass;
uniform float polish;
uniform float motes;
uniform highp sampler2D hallTex;
uniform highp sampler2D moonTex;
in vec2 v_texCoord;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
float wrapMod(float x, float m) { return x - m * floor(x / m); }
float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }

float clockPhase() { return TAU*fract(time); }

float meridian() { return 1.023-0.493*(track-0.5); }
vec3 radial(float az) { return vec3(sin(az),0.0,cos(az)); }
vec3 tangentAt(float az) { return vec3(cos(az),0.0,-sin(az)); }
vec3 moonAxis() { return normalize(0.95*radial(meridian())+vec3(0.0,1.0,0.0)); }
vec2 footprintAt(vec3 p) {
    vec3 a = moonAxis();
    return p.xz-p.y*a.xz/a.y;
}
float wallExit(vec3 eye, vec3 ray, float r) {
    float a = max(0.0000001,dot(ray.xz,ray.xz));
    float b = dot(eye.xz,ray.xz);
    return (sqrt(max(0.0,b*b+a*(r*r-dot(eye.xz,eye.xz))))-b)/a;
}

// Both the wall lining and the furniture use the same wrapped bay index.

vec3 camera() {
    float ang = 0.74*(orbit-0.5);
    return -6.52*radial(-ang)+vec3(0.0,2.29+0.83*(altitude-0.5)+0.051*sin(clockPhase()),0.0);
}

vec3 ahead(vec3 eye) {
    return normalize(vec3(0.0,3.294+0.24*(altitude-0.5),0.0)-eye);
}

float focalLength() {
    return 0.61+0.077*smoothstep(0.62,1.46,resolution.x/resolution.y);
}

vec3 viewRay(vec2 uv) {
    vec3 forward = ahead(camera());
    vec3 right = normalize(vec3(forward.z,0.0,-forward.x));
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.17);
    return normalize(forward*focalLength()+right*film.x+cross(forward,right)*film.y);
}
float skylightAt(vec3 p) {
    vec2 q = (footprintAt(p)*0.05+vec2(0.5))*vec2(640.0,384.0);
    float shaft = 1.0-smoothstep(0.713,1.561,abs(dot(p,tangentAt(meridian()))));
    float light = 0.0;
    for (int k = 0; k<5; k++) {
        float a = float(k)*2.39996;
        vec2 u = q+vec2(cos(a),sin(a))*sqrt(float(k))*0.87;
        float top = texelFetch(moonTex,clamp(ivec2(u),ivec2(0),ivec2(639,383)),0).r;
        light += smoothstep(-0.126,-0.028,p.y-top);
    }
    return (0.296+0.704*shaft)*0.2*light;
}
vec3 lampSite(vec3 p) {
    float a = atan(p.x,p.z+0.00001);
    float az = (floor(a*16.0/TAU)+0.5)*TAU/16.0;
    return 7.093*radial(az)+vec3(0.0,2.274,0.0);
}

vec3 skylight() {
    return normalize(radial(meridian())*0.79+vec3(0.0,0.618,0.0));
}

vec3 lampPower() {
    return vec3(1.0,0.581,0.289)*(0.31+0.74*lamps);
}

vec3 incident(vec3 p, vec3 n) {
    vec3 toLamp = lampSite(p)-p;
    float d = length(toLamp);
    float face = sat(dot(n,toLamp/max(d,0.0001)));
    float indirect = 0.138+0.087*n.y;
    float starlit = 0.49+0.51*dot(n,skylight());
    return vec3(0.29,0.382,0.546)*starlit*(0.51+0.67*starlight)
         + lampPower()*(indirect+(0.254+0.861*face)/(0.36+sq(d)));
}

// The broad copper reflection of the balcony and the slit in the dome
// move across the spun metal with the eye.

float fbm4Clean(vec2 p) {
    float s = 0.0;
    float a = 0.50;
    vec2 q = p;
    for (int i = 0; i < 4; i++) {
        s += a * noise2(q);
        q = vec2(0.80 * q.x - 0.60 * q.y, 0.60 * q.x + 0.80 * q.y) * 2.03 + vec2(13.7, 9.3);
        a *= 0.50;
    }
    return s;
}

vec3 compassFloor(vec3 pw, vec3 ray, vec3 reflCol, float t) {
    float r = length(pw.xz)*1.239;
    float ang = atan(pw.x, pw.z);
    float marble = fbm4Clean(pw.xz * 0.82);
    float vein1 = pow(1.0 - sat(abs(fbm4Clean(pw.xz * 2.15 + vec2(marble * 1.8, -marble * 1.1)) - 0.5) * 3.4), 8.0);
    float vein2 = pow(1.0 - sat(abs(fbm4Clean(pw.xz * 4.4 - vec2(marble * 1.4, marble * 1.6)) - 0.5) * 3.8), 6.0);

    float r1 = abs(r - 1.28);
    float r2 = abs(r - 2.68);
    float r3 = abs(r - 3.35);
    float r4 = abs(r - 5.45);
    float ringMask = 1.0 - smoothstep(0.018, 0.044, min(min(r1, r2), min(r3, r4)));

    float starAng8 = wrapMod(ang + PI / 8.0, TAU / 8.0) - PI / 8.0;
    float starEdge8 = 2.72 - abs(starAng8) * 5.0;
    float inStar8 = step(1.28, r) * (1.0 - smoothstep(starEdge8 - 0.025, starEdge8 + 0.015, r));
    float starFacet = mix(0.52, 1.0, step(0.0, starAng8));

    float starAngSub = wrapMod(ang + PI / 8.0 + PI / 8.0, TAU / 8.0) - PI / 8.0;
    float starEdgeSub = 2.18 - abs(starAngSub) * 6.2;
    float inStarSub = step(1.28, r) * (1.0 - smoothstep(starEdgeSub - 0.02, starEdgeSub + 0.015, r)) * (1.0 - inStar8);
    float starOutline = (1.0 - smoothstep(0.0, 0.036, abs(r - starEdge8))) * step(1.28, r);
    float radTicks = step(2.68, r) * step(r, 3.35) * (1.0 - smoothstep(0.028, 0.042, abs(fract(ang * 48.0 / TAU) - 0.5)));
    float brassMask = sat(max(max(ringMask, starOutline * 0.92), max(max(inStar8 * starFacet * 0.80, inStarSub * 0.58), radTicks * 0.70)));

    vec3 obsidian = mix(vec3(0.007, 0.009, 0.011), vec3(0.029, 0.031, 0.034), marble * 0.55)
                  + vec3(0.091, 0.089, 0.086) * (vein1 * 0.62 + vein2 * 0.34);
    vec3 inlay = vec3(0.271, 0.171, 0.083) * (0.55 + 0.82 * sat(brass));
    vec3 floorCol = mix(obsidian, inlay, brassMask);

    vec3 floorNormal = normalize(vec3((marble - 0.5) * 0.012, 1.0, (vein1 - 0.5) * 0.012));
    vec3 lit = incident(pw, floorNormal);
    vec3 reflected = reflect(ray,floorNormal);
    float d = wallExit(pw,reflected,7.093);
    vec3 toLamp = normalize(lampSite(pw+reflected*d)-pw);
    vec2 diff = vec2(dot(toLamp.xz,vec2(-reflected.z,reflected.x)),toLamp.y-reflected.y);
    float spec = exp(-sq(diff.x*40.0)-sq(diff.y*3.36))*sat(dot(toLamp,reflected));
    vec3 floorSpec = lampPower()*(0.267+0.498*vein2)*spec;
    float fres = 0.261 + 0.51 * pow(1.0 - sat(dot(floorNormal, -ray)), 2.7);
    float pAmt = sat(polish) * mix(0.84, 0.39, brassMask);
    float occlusion = smoothstep(0.756,1.201,r)*(1.0-0.47*smoothstep(6.51,7.58,r));
    return ((0.13+0.87*occlusion)*(0.739+0.538*skylightAt(pw)))*mix(floorCol * (lit + vec3(0.026, 0.029, 0.032)), reflCol * 0.92, fres * pAmt) + floorSpec * sat(polish) * 0.68;
}

// Dust is anchored on planes through the room and occluded by the nearest surface.
vec3 air(vec3 eye, vec3 ray, float depth) {
    float t = clockPhase();
    vec3 color = vec3(0.0);
    for (int i = 0; i<6; i++) {
        float z = -3.821+float(i)*2.043;
        float d = (z-eye.z)/max(0.0001,ray.z);
        if (d<=0.0 || d>=depth) { continue; }
        vec3 p = eye+ray*d;
        vec2 flow = p.xy*2.11+vec2(0.21*sin(t+z),0.33*cos(t+z))+vec2(31.0*z);
        vec2 cell = floor(flow);
        float seed = hashCell(cell);
        if (seed<0.835) { continue; }
        vec2 spark = fract(flow)-vec2(0.5)-0.32*vec2(cos(t+231.0*seed),sin(t*2.0+177.0*seed));
        float blur = abs(d-6.4)*0.0013;
        float r = dot(spark,spark)/sq(0.006+blur+0.00147*d);
        float beam = exp(-sq(0.69*dot(p,tangentAt(meridian()))));
        color += mix(vec3(1.21,0.761,0.337),vec3(0.374,0.567,0.781),beam)*(0.026+0.41*beam)*exp(-r)*smoothstep(0.0,0.21,depth-d);
    }
    float haze = 0.0;
    float span = min(depth,16.0);
    for (int k = 0; k<9; k++) {
        float range = (float(k)+0.437)*span/9.0;
        vec3 p = eye+ray*range;
        float shaft = dot(p,tangentAt(meridian()));
        float band = exp(-sq(shaft*0.81));
        float fall = smoothstep(0.67,7.01,p.y)*smoothstep(0.38,3.61,p.z);
        haze += band*fall*(0.413+0.617*noise2(p.xz*0.63+vec2(0.061*sin(t),0.074*cos(t))));
    }
    return color*motes+vec3(0.091,0.189,0.314)*haze*(span/119.0)*starlight;
}
// Constrain the contact term to nearby pairs on the same side of the floor.
// A concavity must rise above the surface on both sides of a secant.
vec3 resolve(vec2 uv, vec3 eye, vec3 ray) {
    ivec2 size = ivec2(textureSize(hallTex,0));
    ivec2 pixel = ivec2(uv*vec2(size));
    ivec2 hi = size-ivec2(1);
    vec4 center = texelFetch(hallTex,pixel,0);
    float depth = abs(center.w);
    vec3 p = eye+ray*depth;
    float visible = 1.0;
    vec3 color = center.rgb;
    if (center.w<0.0) {
        float total = 1.0;
        vec3 sum = color;
        float rough = (1.21-0.88*polish)*(0.63+0.72*noise2(p.xz*8.0));
        float seed = hashCell(vec2(pixel));
        for (int i = 0; i<20; i++) {
            float ang = float(i)*2.39996+0.319*seed;
            vec2 offset = vec2(cos(ang),sin(ang))*vec2(2.41,10.63)*rough;
            float u = (0.132+float(i)/20.0)*resolution.y/720.0;
            ivec2 tap = clamp(pixel+ivec2(round(offset*u)),ivec2(0),hi);
            vec4 glow = texelFetch(hallTex,tap,0);
            if (glow.w<0.0) {
                total += 1.0;
                sum += glow.rgb;
            }
        }
        color = compassFloor(p,ray,sum/total,clockPhase());
    }
    if (depth<29.0) {
        float span = clamp(resolution.y/(depth*12.3),1.94,21.0);
        float cap = 0.0;
        for (int i = 0; i<8; i++) {
            float a = float(i)*1.202;
            vec2 offset = vec2(cos(a),sin(a))*span*(0.29+float(i)*0.186);
            ivec2 shift = ivec2(round(offset));
            float atA = abs(texelFetch(hallTex,clamp(pixel-shift,ivec2(0),hi),0).w);
            float atB = abs(texelFetch(hallTex,clamp(pixel+shift,ivec2(0),hi),0).w);
            float rise = depth-0.5*(atA+atB);
            float front = max(abs(depth-atA),abs(depth-atB));
            float range = length(offset)*depth/resolution.y;
            cap += smoothstep(0.041*range,0.57*range,rise)*(1.0-smoothstep(0.03+2.1*range,0.19+4.39*range,front));
        }
        visible = exp(-cap*0.129);
    }
    return visible*color+air(eye,ray,depth);
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    return vec4(resolve(uv,eye,ray),1.0);
}

void main() { fragColor = draw(v_texCoord); }

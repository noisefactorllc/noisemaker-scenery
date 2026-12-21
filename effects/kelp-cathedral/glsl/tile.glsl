#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float surge;
uniform float altitude;
uniform float sunrays;
uniform float kelpGlow;
uniform float clarity;
uniform float school;
uniform float plankton;
uniform highp sampler2D poseTex;
uniform highp sampler2D rootsTex;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;
const float SURF_Y = 9.4;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float wrapMod(float x, float m) { return x - m * floor(x / m); }
float hash21(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}
float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

// Seamless integer-periodic Y noise
float noise2Z(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    float y0 = wrapMod(i.y, repY);
    float y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2(i.x, y0)), hash21(vec2(i.x + 1.0, y0)), u.x),
        mix(hash21(vec2(i.x, y1)), hash21(vec2(i.x + 1.0, y1)), u.x),
        u.y
    );
}

float phase() { return TAU*fract(time); }
float shiftZ() { return PERIOD_Z*fract(travel); }
float reefCenterX(float z) {
    float a = z*0.2617993878;
    return 0.67*sin(a)-0.391*cos(2.0*a+0.5)+0.11*sin(3.0*a);
}
vec3 camera() {
    float t = phase();
    float yaw = (surge-0.5)*0.91+0.139*sin(t);
    float lift = 2.769+(altitude-0.5)*1.13+0.17*cos(t);
    return vec3(0.761*reefCenterX(shiftZ())+yaw,lift,0.0);
}
vec3 viewRay(vec2 uv) {
    vec3 eye = camera();
    float t = phase();
    vec2 q = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.21);
    float a = 0.041*cos(2.0*t+0.37);
    q = q*cos(a)+vec2(-q.y,q.x)*sin(a);
    vec3 aim = vec3(reefCenterX(shiftZ()+9.71),3.01+0.17*sin(t),11.71);
    vec3 dir = normalize(aim-eye);
    vec3 lateral = normalize(cross(vec3(0.0,1.0,0.0),dir));
    return normalize(dir*0.821+lateral*q.x+cross(dir,lateral)*q.y);
}
// Encode both ray slopes on a finite interval. Project the entire
// envelope including leaves which protrude into the central channel.
vec4 bounds(vec3 a, vec3 b) {
    float lo = max(0.0,a.z);
    float hi = max(0.0,b.z);
    vec2 m = mix(vec2(lo),vec2(hi),step(vec2(0.0),a.xy));
    vec2 n = mix(vec2(hi),vec2(lo),step(vec2(0.0),b.xy));
    vec2 low = a.xy/max(abs(a.xy)+m,vec2(0.000001));
    vec2 high = b.xy/max(abs(b.xy)+n,vec2(0.000001));
    return vec4(low-vec2(0.0001),high+vec2(0.0001));
}
vec4 draw(vec2 pixel) {
    vec2 q = floor(pixel);
    if (q.y>=72.0) { q.y -= 72.0; }
    vec2 lo = q/vec2(48.0,36.0)-vec2(1.0);
    vec2 hi = lo+vec2(1.0)/vec2(48.0,36.0);
    vec3 eye = camera();
    vec4 result = vec4(0.0);
    for (int lane = 0; lane<4; lane++) {
        uint word = 0u;
        for (int i = 0; i<24; i++) {
            vec4 fish = texelFetch(poseTex,ivec2(lane*24+i,0),0);
            if (pixel.y>=72.0) { fish = texelFetch(rootsTex,ivec2(lane*24+i,2),0); }
            vec3 radius = vec3(1.81*fish.w);
            vec4 b = bounds(fish.xyz-eye-radius,fish.xyz-eye+radius);
            vec2 c = min(hi-b.xy,b.zw-lo);
            if (min(c.x,c.y)>=0.0) { word = word | (1u<<uint(i)); }
        }
        result[lane] = float(word);
    }
    return result;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

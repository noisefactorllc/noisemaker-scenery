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
uniform highp sampler2D nodeTex;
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
// A single direction in air defines both Snell's window and the
// underwater beam axis. The horizontal wave train repeats in world space.
vec3 airSun() { return normalize(vec3(-0.263,0.638,0.925)); }
vec3 sunlight() { return -refract(-airSun(),vec3(0.0,1.0,0.0),0.75); }
vec2 slopeSun() { return sunlight().xz/sunlight().y; }
vec2 sunChart(vec3 p) {
    return p.xz+(SURF_Y-p.y)*slopeSun()+vec2(0.0,shiftZ());
}
vec4 draw(vec2 pixel) {
    int id = int(pixel.x);
    vec4 a = texelFetch(nodeTex,ivec2(id,0),0);
    vec4 b = texelFetch(nodeTex,ivec2(id,1),0);
    vec4 x = texelFetch(nodeTex,ivec2(id,2),0);
    vec4 y = texelFetch(nodeTex,ivec2(id,3),0);
    vec3 w = abs(normalize(vec3(-x.y,x.w,x.x)))*y.z;
    vec3 d = vec3(x.x*x.z,y.x-y.y,x.y*x.z);
    if (pixel.y>=1.0) {
        // Project the bowed lamina into the plane normal to the light
        // path. Its two halves fall at different optical depths.
        vec3 mid = a.xyz+d*0.5+vec3(0.0,0.25*y.y,0.0);
        vec2 proj = sunChart(a.xyz);
        vec2 u = sunChart(mid)-proj;
        vec2 v = sunChart(a.xyz+d)-proj;
        float width = 0.037+0.671*y.z;
        if (pixel.y<2.0) {
            vec2 m = min(u,min(v,vec2(0.0)))-vec2(width);
            vec2 n = max(u,max(v,vec2(0.0)))+vec2(width);
            vec2 center = 0.5*(m+n)+proj;
            center.y = wrapMod(center.y,24.0);
            return vec4(center,(n-m)*0.5+vec2(0.0001));
        }
        if (pixel.y<3.0) { return vec4(proj,u); }
        if (pixel.y<4.0) { return vec4(v,width,0.5+0.5*y.w); }
        return vec4(a.y,mid.y,a.y+d.y,0.0);
    }
    float peak = sq(y.x)/(4.0*y.y);
    vec3 lo = min(vec3(0.0),d)-w;
    vec3 hi = vec3(max(0.0,d.x),peak,max(0.0,d.z))+w;
    vec3 radius = vec3(0.097*a.w);
    vec3 lower = min(a.xyz+min(lo,-radius),b.xyz-radius);
    vec3 upper = max(a.xyz+max(hi,radius),b.xyz+radius);
    if (upper.z<0.0 || lower.z>17.75) { return vec4(2.0,2.0,-2.0,-2.0); }
    vec3 eye = camera();
    return bounds(lower-eye,upper-eye);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float wind;
uniform float bloom;
uniform float sunset;
uniform float motes;
uniform float focus;
uniform highp sampler2D plantsTex;
out vec4 fragColor;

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

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float wave() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float cp(float q) { return 6.28318530718*fract(q/24.0); }
float tile(vec2 p, vec2 count) {
    vec2 l = floor(p);
    vec2 f = fract(p);
    f *= f*(vec2(3.0)-2.0*f);
    vec2 a = l-count*floor(l/count);
    vec2 b = a+vec2(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}

float flank(float v) { return step(0.0,v)*2.0-1.0; }
float pathX(float z) {
    float k = 0.628318531*z;
    return 0.274*sin(k)+0.084*sin(2.0*k-0.79);
}
float soilAt(float x) { return 0.061*x+0.041*abs(x); }
vec3 camera() {
    float t = wave();
    float z = 10.0*fract(time)+0.327*(approach-0.5);
    return vec3(0.831*pathX(z)+0.203*(travel-0.5)+0.051*sin(t*2.0),0.978+0.267*(altitude-0.59)+0.037*sin(t*3.0),z);
}
vec3 viewRay(vec2 uv) {
    float t = wave();
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.23);
    film = turn(film,0.013*cos(2.0*t+0.5));
    vec2 yz = turn(vec2(film.y,0.954),0.081+0.019*sin(t+0.86));
    vec2 xz = turn(vec2(film.x,yz.y),0.103*(travel-0.5)-0.021*cos(t)+0.023*sin(2.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.497,0.119+0.061*sunset,1.0)); }
// Slope tiles reject the empty sky and the spaces between stems.
// Clip the projected stalk and the actual curved span of each awn.
vec4 draw(vec2 pixel) {
    int layer = int(pixel.y)/96;
    vec3 eye = camera();
    vec2 lo = (floor(pixel)-vec2(64.0,48.0+96.0*float(layer)))/vec2(32.0,48.0);
    vec2 hi = lo+vec2(0.03125,0.020833334);
    vec4 words = vec4(0.0);
    for (int lane = 0; lane<4; lane++) {
        uint bits = 0u;
        for (int j = 0; j<20; j++) {
            int i = layer*80+lane*20+j;
            vec4 head = texelFetch(plantsTex,ivec2(0,i),0);
            vec3 mid = texelFetch(plantsTex,ivec2(2,i),0).xyz-eye;
            vec3 root = texelFetch(plantsTex,ivec2(3,i),0).xyz-eye;
            vec3 top = head.xyz-eye;
            float extent = 0.043;
            vec2 low = min(root.xy-hi*root.z,mid.xy-hi*mid.z)-vec2(extent);
            vec2 high = max(root.xy-lo*root.z,mid.xy-lo*mid.z)+vec2(extent);
            float r = 1.571*head.w;
            float reach = 0.0;
            if (i>=60) {
                r = head.w*1.871+0.011;
                vec3 vel = top-mid;
                float k = texelFetch(plantsTex,ivec2(1,i),0).x;
                float vy = vel.y-lo.y*vel.z+k;
                float u = sat(0.5*vy/k);
                reach = mid.y-lo.y*mid.z+u*(vy-u*k);
                high.y = max(high.y,reach+r);
                low = min(low,mid.xy-hi*mid.z-vec2(r));
                high = max(high,mid.xy-lo*mid.z+vec2(r));
            }
            low = min(low,top.xy-hi*top.z-r*sqrt(vec2(1.0)+hi*hi));
            high = max(high,top.xy-lo*top.z+r*sqrt(vec2(1.0)+lo*lo));
            if (low.x<=0.0 && low.y<=0.0 && high.x>=0.0 && high.y>=0.0) { bits = bits | (1u<<uint(j)); }
        }
        words[lane] = float(bits);
    }
    return words;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

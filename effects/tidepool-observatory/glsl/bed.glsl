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
uniform float revolve;
uniform float tide;
uniform float basalt;
uniform float rain;
uniform float patina;
uniform float ember;
uniform float storm;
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



vec2 honey(vec2 p) {
    vec2 s = vec2(1.0,1.7320508);
    vec2 a = (fract(p/s+vec2(0.5))-vec2(0.5))*s;
    vec2 b = (fract(p/s)-vec2(0.5))*s;
    if (dot(a,a)<dot(b,b)) { return a; }
    return b;
}
vec4 draw(vec2 pixel) {
    vec2 p = pixel/768.0*vec2(14.0,15.0)-vec2(7.0,1.0);
    float crust = fbm(p*3.31);
    float fleck = noise2(p*71.0);
    vec2 warp = vec2(crust-0.5,noise2(p*4.71)-0.5);
    vec2 q = p*1.411+warp*0.237;
    vec2 u = honey(q);
    vec2 key = floor((q-u)*4.0+vec2(0.5));
    float a = hashCell(key);
    float b = hashCell(key+vec2(117.0,31.0));
    float h = max(abs(u.x),dot(abs(u),vec2(0.5,0.8660254)));
    float crack = smoothstep(0.381,0.493,h);
    float edge = smoothstep(0.331,0.481,h);
    float beach = (0.619+0.631*a)*0.27;
    float inlet = 1.0-smoothstep(0.491,0.911,abs(p.x-0.419-0.11*p.y-0.19*sin(2.37*p.y)));
    float pool = 1.0-smoothstep(-0.31,0.471,b-0.411);
    float shelf = beach-0.117+0.053*(crust-0.5)-0.071*edge-0.119*crack;
    shelf += 0.011*fleck+0.041*basalt-0.341*inlet-0.071*pool;
    shelf -= smoothstep(7.31,12.31,p.y)*0.511+smoothstep(3.91,5.71,-p.x)*0.41;
    return vec4(shelf,crust,b,edge);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

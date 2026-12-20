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
uniform float icebergs;
uniform float glacierBlue;
uniform float ripples;
uniform float twilight;
uniform float warmth;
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

float bell(float x) { return exp(-x*x); }
float phase() { return 6.28318530718*fract(time); }

// Elevation is stored as projected slope along each bearing. Dark bands
// follow the displaced drainage coordinates, splitting around the peaks.
vec3 relief(float u, float v) {
    float az = u+0.011*sin(phase())/(0.51+v);
    vec2 q = vec2(az*(1.19+0.61*v)+0.33,v+0.127*az);
    float ridge = fbm(q*vec2(3.1,6.97));
    float cut = fbm(q*vec2(13.07,26.3));
    float moraine = fbm(q*vec2(73.61,46.71));
    float peak = 1.0-abs(2.0*ridge-1.0);
    float rib = 1.0-abs(2.0*cut-1.0);
    float height = 0.0001+0.055*v+0.019*(ridge-0.5)+0.007*(cut-0.5)+0.002*(moraine-0.5);
    float massif = 0.029*bell((az+0.631)*5.61)+0.009*bell((az-0.509)*5.89);
    float warp = (cut-0.51)*0.043+0.013*(moraine-0.5);
    float horn = sat(1.0-4.41*abs(az+0.524+warp)-2.12*abs(v-0.377));
    float saddle = sat(1.0-6.23*abs(az+0.419+warp)-3.361*abs(v-0.329));
    horn = max(horn,0.913*saddle);
    float cape = sat(1.0-9.713*abs(az-0.739)-4.13*abs(v-0.137));
    float island = sat(1.0-8.713*abs(az+0.026+warp)-4.69*abs(v-0.781));
    float reef = sat(1.0-6.713*abs(az-0.36+warp)-3.77*abs(v-0.863));
    float notch = max(island,reef);
    float black = 0.089*horn+0.123*cape+0.039*notch;
    height += 0.007*sin(13.41*az+v*5.371)*sin(4.37*v);
    height += smoothstep(0.71,0.947,v)*(0.004+0.013*ridge);
    float base = min(0.0,(v-0.046)*0.39);
    height += black*(0.34+0.311*ridge+0.19*rib+0.183*cut)+base;
    height += 0.008*bell((v-0.171)*11.0)*(1.0-0.57*cut-0.339*ridge);
    height += smoothstep(0.63,0.83,v)*(-0.0041+massif+0.006*(peak-0.761)+0.003*(moraine-0.59));
    float line = 14.9*v+16.1*az+2.81*sin(9.19*az+2.51*v)+2.31*ridge+0.71*cut;
    float striation = smoothstep(0.471,0.989,cos(line));
    float tongue = smoothstep(-0.53,-0.308,az)*(1.0-smoothstep(0.53,0.71,v));
    float smoothIce = 0.611-0.471*striation+0.213*(rib-0.47);
    float settle = smoothstep(0.051,0.079,height+0.026*(moraine-0.5))*smoothstep(0.489,0.771,v);
    float cover = 1.0-smoothstep(0.012,0.032,black+0.027*(ridge-0.53)+0.037*(cut-0.5));
    float snow = mix(0.083+0.719*settle,smoothIce,sat(0.93*tongue+0.27))*cover;
    snow = mix(snow,smoothIce,sat(0.759+0.16*cut-4.19*v)*(1.0-horn));
    snow += 0.083*ridge;
    return vec3(height,snow,0.29*peak+0.831*moraine+0.27*cut);
}
vec4 draw(vec2 pixel) {
    float x = (pixel.x/1440.0-0.5)*2.24;
    float y = pixel.y/112.0;
    vec3 column = relief(x,y);
    return vec4(column,relief(x+2.24/1440.0,y).x-column.x);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

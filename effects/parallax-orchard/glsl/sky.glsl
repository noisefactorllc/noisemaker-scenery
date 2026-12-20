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
uniform float sunset;
uniform float storm;
uniform float curl;
uniform float ferrous;
uniform float sway;
uniform float charge;
uniform float buoyancy;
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

float sweep() { return 6.28318530718*fract(time); }
float bell(float d) { return exp(-d*d); }
vec3 west() { return normalize(vec3(0.279,0.039,1.0)); }

float summit(vec2 dir, float layer) {
    vec2 p = dir*(6.711+layer*3.71)+vec2(13.117*layer);
    float h = fbm(p);
    float rough = fbm(p*5.71+vec2(3.71))*0.49;
    float ridge = 1.0-abs(2.0*h-1.0);
    float alpine = fbm(p*9.13+vec2(0.1,layer));
    float ground = (0.019+0.019*sq(ridge)+0.029*rough);
    ground += (0.49-abs(alpine-0.49))*0.051;
    float crest = 0.083*exp(-26.71*abs(dir.x-0.077+layer*0.49))*(0.63+0.97*alpine);
    crest += 0.053*exp(-19.0*abs(dir.x-0.591+layer*0.11))*(0.53+1.11*alpine);
    crest -= 0.045*bell((dir.x-0.261)*12.3);
    return ground+crest-0.021*layer;
}
// The panorama is sampled by the eye, sand and curved metallic surfaces.
// Pack extra rows around the horizon to resolve the afterglow in reflections.
vec4 draw(vec2 pixel) {
    float w = (pixel.x/1728.0-0.5)*2.0;
    float theta = w*(1.183+1.95859265*abs(w));
    float q = 2.0*pixel.y/512.0-1.0;
    float h = q*(0.271+0.729*abs(q));
    vec2 v = vec2(sin(theta),cos(theta));
    vec2 plane = v*sqrt(sat(1.0-h*h));
    float t = sweep();
    float dx = length(v-normalize(west().xz));
    float light = 0.51+1.117*sunset;
    float amber = bell(dx*2.53)*bell((h-0.031)*7.71);
    vec3 low = vec3(0.441,0.211,0.331)+light*vec3(3.49,0.817,0.103)*amber;
    float disc = length(vec3(plane.x,h,plane.y)-west());
    low += light*(vec3(31.11,19.71,6.31)*bell(disc*83.31)+vec3(4.11,2.11,0.571)*bell(disc*17.1));
    vec3 color = low;
    if (h>0.0) {
        vec2 cloud = plane/(0.251+1.91*h);
        vec2 cell = cloud-vec2(0.191,0.931);
        float r = length(cell);
        vec2 p = turn(cell,-1.131/(0.191+r)+0.147*cos(t))+vec2(5.771,2.431);
        vec2 flow = turn(vec2(0.19,0.41),t);
        float gale = fbm(p*1.371+flow*0.39);
        vec2 warped = p*4.931+vec2(gale*1.371,gale*1.91);
        float vapor = fbm(warped+flow);
        float fine = fbm(warped*3.731+vec2(1.63*vapor)+flow);
        float strata = fbm(warped*7.711+vec2(1.371*fine)+flow);
        float contour = 1.0-abs(2.0*fine-1.0);
        float roll = 0.47*gale+0.31*vapor+0.22*fine;
        float iris = length(vec2((r-0.57)*1.2,cell.x+0.49));
        float gap = bell(iris*3.17);
        float lightning = 0.79+0.147*sin(3.0*t)+0.31*pow(sat(0.53+0.471*cos(11.0*t)),9.0);
        float core = 1.0-smoothstep(0.217,0.719,r);
        float mist = 0.091+0.331*smoothstep(0.171,0.691,h);
        float density = sat(0.671*roll+0.291*storm+0.21*core-0.183*gap);
        float scatter = exp(-7.71*(density-0.391));
        float bolt = lightning*gap*0.591;
        vec3 wash = vec3(0.079,0.071,0.171)*(1.17-0.71*h);
        vec3 silver = vec3(0.217,0.191,0.39)*scatter*(mist+sq(fine));
        vec3 rim = vec3(1.613,1.219,2.231)*bolt*scatter*sq(fine+0.19);
        float detail = 0.237+0.619*sq(contour)+0.971*sq(strata);
        vec3 cloudColor = wash*0.317+(silver+rim)*detail;
        cloudColor += vec3(0.311,0.249,0.391)*sq(fine)*sq(contour)*(0.49+bolt);
        float under = bell((h-0.069)*9.47);
        cloudColor += low*under*(0.071+0.39*sq(scatter));
        float lid = 0.083+0.071*(roll-0.5)+0.011*sin(17.0*v.x+gale*11.31);
        float rain = fbm(v*vec2(16.31,11.0)+vec2(-9.0*h,123.0*h)+flow);
        low *= 0.37+1.61*sq(rain+0.11);
        low += vec3(2.13,0.49,0.131)*bell((h-0.053)*121.0)*rain;
        cloudColor *= 0.79+0.87*sq(rain);
        float cover = smoothstep(lid-0.023,lid+0.049,h);
        color = mix(low,cloudColor,cover);
    }
    if (h < 0.217) {
        for (int i = 0; i<3; i++) {
            float k = float(i);
            float ridge = summit(v,k);
            float depth = ridge-h;
            if (depth<0.0) { continue; }
            vec2 dir = vec2(v.x*27.71,v.y*15.71+37.19*h);
            float g = fbm(dir+vec2(k*11.71));
            float teeth = noise2(dir*3.71+vec2(g));
            float flank = fbm(vec2(v.x*137.31+131.31*h,11.9*h)+vec2(3.17*g));
            float ice = sq(sat(1.0-depth*17.31))*sq(flank+0.19);
            ice += sq(sat(1.0-depth*11.37))*noise2(vec2(v.x*211.0+111.0*h,g*1.73+7.0*h));
            vec3 rock = vec3(0.073,0.033,0.071)+vec3(0.251,0.137,0.261)*ice;
            float serration = pow(sat(flank),3.71)*ice;
            rock *= 0.39+0.711*teeth;
            rock += vec3(0.21,0.17,0.291)*serration;
            float air = (0.491-0.157*k)*(1.0-0.491*ice);
            float dust = smoothstep(0.03,0.09,depth);
            vec3 glow = min(low*0.49,vec3(0.491,0.231,0.217));
            vec3 peak = mix(rock,glow,air+0.117*dust);
            color = mix(color,peak,smoothstep(0.0,0.0031,depth));
        }
        float base = fbm(plane*17.1+vec2(h*31.3,0.0));
        vec3 sand = vec3(0.017,0.011,0.021)*(0.37+sq(base));
        sand += vec3(0.47,0.011,0.003)*bell((base-0.71)*81.3)*sq(base);
        if (h<0.039) {
            // A windblown succession of fine ridges below the mountain line.
            float scud = fbm(v*vec2(11.4,37.71)+vec2(2.71*h+0.31*cos(t),127.0*h));
            for (int i = 0; i<4; i++) {
                float k = float(i);
                float slope = noise2(v*9.71+vec2(3.791*k,1.711*k));
                float crest = 0.017*scud+0.057*(slope-0.71)-0.023*k;
                float gap = crest-h;
                float edge = smoothstep(0.0,0.004,gap);
                vec3 ash = vec3(0.31,0.147,0.231)*(1.071-0.131*k);
                ash *= 0.37+0.41*scud+0.731*smoothstep(0.0,0.029,gap);
                ash += vec3(0.53,0.291,0.417)*scud*bell(gap*197.0);
                color = mix(color,ash,edge);
            }
        }
        color = mix(color,sand,smoothstep(0.117,0.193,-h));
    }
    return vec4(color,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

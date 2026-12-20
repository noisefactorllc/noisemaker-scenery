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
uniform float fill;
uniform float pressure;
uniform float lamps;
uniform float weather;
uniform float focus;
uniform float motes;
uniform highp sampler2D stoneTex;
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

float sq(float a) { return a*a; }

float tide() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tide();
    return vec3(-2.041+0.981*(travel-0.5)+0.171*cos(t),2.061+0.571*(altitude-0.5),0.19+1.919*(approach-0.5));
}

// Atmospheric panorama projected onto a plane behind the lock.
// Wind-driven ragged cloud deck, hanging valley fog and independently carved ridges.
float crags(vec2 q) {
    vec2 st = abs(fract(q*0.043)*2.0-vec2(1.0));
    vec4 field = texelFetch(stoneTex,ivec2(st*767.99),0);
    return 0.87*field.x+0.131*field.y;
}
float ridge(float x, float i) {
    float n = crags(vec2(x*4.31,71.1*i+11.31));
    float cut = abs(x-0.379+0.061*sin(13.11*i));
    float m = 0.17+0.161*smoothstep(0.0,0.59,cut)+0.049*sin(7.11*x+2.4*i);
    return m+0.087-0.033*i+0.131*(n-0.511)+0.031*(noise2(vec2(x*71.71,i))-0.5);
}
vec4 draw(vec2 pixel) {
    vec2 st = pixel/vec2(1440.0,360.0);
    float x = -1.091+2.911*st.x;
    float y = st.y*0.891;
    float t = tide();
    vec2 wind = vec2(sin(t),cos(t));
    float glow = bell((x-0.417)*4.17)*bell((y-0.331)*31.1);
    float alpenglow = bell(11.71*(y-0.311))*bell(2.171*(x-0.37));
    vec3 light = vec3(0.69,0.251,0.119)*alpenglow+vec3(1.171,0.439,0.141)*glow;
    vec3 c = vec3(0.087,0.159,0.319)+light;
    vec2 uv = vec2(x*6.37,y*27.19)+wind*0.179;
    float clouds = fbm(uv+vec2(0.31*noise2(uv*2.0)));
    float cover = smoothstep(0.291,0.547,clouds+2.11*(y-0.39));
    float blush = bell((y-0.301+0.009*(clouds-0.41))*51.31)*bell((x-0.411)*4.73);
    light += vec3(1.11,0.541,0.131)*blush;
    cover *= 1.0-0.931*blush;
    vec3 storm = vec3(0.111,0.19,0.36)*sq(1.11-clouds);
    c = mix(c,storm+0.071*light,cover);
    for (int k = 0; k<6; k++) {
        float i = float(k);
        float q = x+camera().x*(0.001+0.0011*i);
        float peak = ridge(q,i);
        float dz = peak-y;
        float snow = smoothstep(0.32,0.519,y)*smoothstep(0.619,0.751,crags(vec2(q*37.11,y*37.39))+dz*0.117);
        float detail = crags(vec2(q*19.71+0.47*i,y*6.91)+vec2(0.53*dz));
        vec3 hill = vec3(0.107,0.177,0.319)*(0.371+detail*0.63)*exp(-0.41*i);
        hill += vec3(0.241,0.391,0.511)*snow;
        if (k>=3) { dz += 0.011*noise2(vec2(q*317.17,i)); }
        c = mix(c,hill,smoothstep(-0.001,0.001,dz));
        float wisp = crags(vec2(q*6.31+13.71*i,y*71.39)+wind*0.371);
        float veil = bell(43.1*(dz-0.057-0.077*(wisp-0.5)))*smoothstep(0.329,0.73,wisp);
        c += vec3(0.079,0.123,0.219)*veil;
        float bank = bell((y-0.271+0.023*i+0.037*(wisp-0.51))*61.0);
        c += vec3(0.027,0.057,0.091)*bank*wisp;
    }
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float pulse;
uniform float tide;
uniform float radiance;
uniform float sunlight;
uniform float coral;
uniform float particles;
uniform float focus;
uniform highp sampler2D sceneTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

vec2 spin(vec2 p, float a) {
    return vec2(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}


float square(float a) {
    return a*a;
}

vec2 centered(vec2 pixel) {
    return (pixel-0.5*resolution)/resolution.y*max(1.0,1.16*resolution.y/resolution.x);
}

vec2 eyeShift() {
    return vec2(1.65*(travel-0.5),0.58*(altitude-0.5));
}

vec4 draw(vec2 pixel) {
    vec2 p = centered(pixel);
    float t = 6.2831853*fract(time);
    vec2 cam = eyeShift();
    float px = max(1.0/resolution.y,1.16/resolution.x);
    vec4 col = texelFetch(sceneTex,ivec2(pixel),0);
    // Polyps and feather corals bend with the tide in the foreground.
    // Reject pixels above the tallest frond before evaluating the bank.
    for (int layer = 0; layer<4; layer++) {
        float k = float(layer);
        float z = 3.45-0.61*k;
        float x = p.x+cam.x/z;
        float h = p.y+0.49+0.066*k+0.36*cam.y/z;
        h -= 0.17*smoothstep(0.33,0.94,abs(p.x));
        if (h>0.384) { continue; }
        h -= 0.114*noise2(vec2(x*5.1,k*13.0));
        if (h>0.27) { continue; }
        float drift = 0.4*sin(8.0*h+t*2.0+x*9.0)+0.27*sin(13.0*h+t+11.7*x)+0.61*(tide-0.5);
        float zoom = 28.0-5.1*k;
        float g = (x+drift*h)*zoom;
        float base = floor(g);
        float cover = 1.0-smoothstep(-0.012,0.016,h);
        vec3 cold = vec3(0.002,0.028,0.044)*(1.0-0.28*k);
        col = vec4(mix(col.rgb,cold,cover),col.a);
        for (int j = -1; j<2; j++) {
            float id = base+float(j);
            float seed = hashCell(vec2(id,k));
            float b = hashCell(vec2(id+27.0,k));
            float c = hashCell(vec2(id-44.0,k+89.0));
            float size = (0.056+0.19*seed*seed)*(0.91-0.10*k);
            float u = h/size;
            float d = g-id-0.5+0.61*(b-0.5)+0.42*u*(c-0.5);
            if (abs(d)>0.94 || u < -0.34 || u > 1.24) { continue; }
            float w = 0.103-0.074*u;
            float body = 1.0-smoothstep(w-0.024,w+0.045,abs(d));
            float stem = body*(1.0-smoothstep(0.96,1.025,u));
            float thickness = 0.35+0.63*seed;
            float v = u-abs(d)*(0.49+0.22*c);
            float leaves = v*(7.0+8.0*b);
            float lobes = abs(fract(leaves+0.38*step(0.0,d))-0.5);
            float span = (0.13+0.58*b)*sqrt(max(0.0,1.0-square(v*2.0-0.80)));
            float width = 0.13+0.09*sin(leaves);
            float branch = (1.0-smoothstep(width,width+0.13,lobes))*(1.0-smoothstep(span*0.48,span+0.054,abs(d)));
            branch *= smoothstep(-0.15,0.15,v)*(1.0-smoothstep(0.73,0.92,v));
            float opacity = max(stem,branch)*smoothstep(-0.32,-0.03,u)*(1.0-0.35*k/3.0);
            vec3 pigment = mix(vec3(0.005,0.132,0.149),vec3(0.13,0.015,0.061),smoothstep(0.53,0.81,b));
            vec3 tissue = pigment*(0.16+0.88*u)*thickness*(0.35+0.62*branch)*(1.0-0.21*k);
            // The brighter side of the plume faces the opening overhead.
            float rim = exp(-49.0*abs(d-w*0.69))*smoothstep(-0.12,0.64,u);
            tissue += vec3(0.039,0.182,0.185)*rim*(0.29+0.69*sunlight);
            col = vec4(mix(col.rgb,tissue,opacity),col.a);
            vec3 ember = mix(vec3(0.084,0.78,0.93),vec3(1.63,0.16,0.046),smoothstep(0.31,0.64,c));
            float flame = coral*(0.035+0.96*square(sin(13.0*seed+2.0*t)))*b;
            float distanceTip = length(vec2(d,(u-1.0)*size*zoom));
            float tip = 1.0-smoothstep(0.015,0.067+0.07*b,distanceTip);
            float sparks = branch*square(smoothstep(0.03,0.52,abs(d)));
            float glow = tip+0.24*exp(-8.0*distanceTip)+0.61*sparks;
            // Pin lights fold around the stem, firing in waves from root
            // to tip. Backlit lobes glow through the nearer forest.
            float wave = 0.5+0.5*cos(8.2*u-4.0*t+2.2*x+5.0*seed);
            float impulse = square(square(wave));
            float bud = exp(-square((abs(d)-0.76*span)/0.10)-square(lobes/0.17));
            float fade = smoothstep(0.08,0.24,v)*(1.0-smoothstep(0.64,0.86,v));
            float flare = (0.85*bud+0.11*branch)*fade*(0.091+1.02*impulse);
            vec3 spores = mix(vec3(0.063,0.55,0.72),vec3(1.06,0.177,0.11),smoothstep(0.24,0.61,c));
            col = vec4(col.rgb+ember*flame*glow+spores*coral*flare*(0.66+0.23*b),col.a);
            cover = max(cover,opacity);
        }
        if (cover>0.57) { col.a = z; }
    }
    if (particles>0.0) {
        for (int i = 0; i<14; i++) {
            float k = float(i);
            float z = 0.92+0.34*k+0.058*k*k;
            if (z>=col.a) { break; }
            float pitch = 0.37+0.11*sin(k*4.6);
            vec2 point = p*z+cam;
            vec2 drift = vec2(0.24*sin(t+0.53*k+point.y),0.36*cos(2.0*t+point.x+k));
            vec2 grid = (point+drift)/pitch;
            vec2 id = floor(grid)+vec2(730.0*k,51.0*k);
            float seed = hashCell(id);
            if (seed>particles*0.39) { continue; }
            float a = hashCell(id+vec2(72.0,8.0));
            float b = hashCell(id+vec2(13.0,37.0));
            vec2 delta = (fract(grid)-vec2(0.5)-0.61*(vec2(a,b)-vec2(0.5)))*pitch;
            float d2 = dot(delta,delta);
            float body = 0.0028+0.0055*pow(a,7.0);
            float blur = 0.0018*abs(z-8.0*focus);
            float area = min(square(body)+square(blur)+square(px*z*0.53),square(0.074*pitch));
            float r = d2/area;
            float areaRate = square(body)/area;
            float sparkle = areaRate*(exp(-r)+0.08*exp(-0.19*r));
            vec3 tint = mix(vec3(0.3,0.81,1.0),vec3(1.0,0.48,0.12),smoothstep(0.83,0.95,b));
            col = vec4(col.rgb+tint*(1.0-smoothstep(particles*0.28,particles*0.39,seed))*sparkle*(0.28+1.45*square(sin(2.0*t+33.0*b))),col.a);
        }
    }
    return col;
}

void main() { fragColor = draw(gl_FragCoord.xy); }

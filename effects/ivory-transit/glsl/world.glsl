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
uniform float sundial;
uniform float moon;
uniform float brine;
uniform float polish;
uniform float encounter;
uniform float exposureLevel;
in vec2 v_texCoord;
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

float phase() { return 6.28318530718*fract(time); }
float mile() { return 144.0*fract(time); }
vec3 camera() {
    float t = phase();
    return vec3(0.51*(travel-0.5)+0.087*sin(4.0*t),1.412+0.57*(altitude-0.5)+0.029*sin(8.0*t),mile());
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.21);
    film = turn(film,0.008*sin(3.0*t)+0.009*(travel-0.5));
    vec2 yz = turn(vec2(film.y,0.982+0.09*approach),0.031+0.027*(altitude-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),-0.376-0.109*(travel-0.5)+0.079*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float wrap(float x, float period) { return period*(fract(x/period+0.5)-0.5); }
float stripe(float x, float period) { return abs(wrap(x,period)); }
float pulse(float x) { return sq(sq(x)); }
vec3 sunRay() { return normalize(vec3(-0.531,1.0,-0.681+0.37*(sundial-0.5))); }
vec3 alloy(vec3 n, vec3 rd, float gloss) {
    vec3 r = reflect(rd,n);
    float key = sat(dot(r,sunRay()));
    float edge = pulse(1.0-sat(-dot(rd,n)));
    vec3 c = mix(vec3(0.091,0.081,0.127),vec3(0.74,0.811,1.071),smoothstep(-0.09,0.11,r.y));
    c += vec3(1.27,1.176,1.01)*(0.67*smoothstep(0.78,0.97,-r.y)+0.41*exp(-19.0*abs(r.y+0.159)));
    c += vec3(0.39,0.217,0.144)*exp(-29.0*abs(r.y-0.53));
    return c*(0.41+gloss*0.57+0.61*edge)+vec3(19.1,16.1,12.1)*pow(key,271.0);
}
vec4 box(vec3 eye, vec3 rd, vec3 center, vec3 halfSize) {
    vec3 inv = mix(vec3(-1.0),vec3(1.0),step(vec3(0.0),rd))/max(abs(rd),vec3(0.000001));
    vec3 m = (center-eye)*inv;
    vec3 h = halfSize*abs(inv);
    vec3 a = m-h;
    vec3 b = m+h;
    float d = max(a.x,max(a.y,a.z));
    if (d < 0.0001 || d > min(b.x,min(b.y,b.z))) { return vec4(0.0,0.0,0.0,200.0); }
    return vec4(-sign(rd)*step(vec3(d),a),d);
}

// Clip a ray from the interior against nested profiles of the vault.
// The resulting interval spans the only possible pier crossings, including reflected rays.
vec4 bound(vec2 eye, vec2 dir, vec2 n, float k, float w, vec4 pair) {
    vec4 hit = pair;
    float d = dot(dir,n);
    if (d > 0.00001) {
        float a = (k-dot(eye,n))/d;
        if (a < hit.z) { hit = vec4(-n,a,hit.w); }
        hit.w = min(hit.w,a+w/d);
    }
    return hit;
}
vec4 family(vec3 eye, vec3 rd, vec4 hit, float tilt, float offset) {
    float x = eye.z-1.38-tilt*(eye.x-2.31)-offset;
    float k = rd.z-tilt*rd.x;
    float local = wrap(x+hit.z*k,12.0);
    if (abs(local) < 0.497) { return vec4(hit.xy,0.0,hit.z); }
    if (abs(k) < 0.00001) { return vec4(0.0,0.0,0.0,200.0); }
    float reach = (12.0*step(0.0,local*k)-sign(k)*local-0.497)/abs(k);
    if (reach+hit.z > hit.w) { return vec4(0.0,0.0,0.0,200.0); }
    return vec4(normalize(vec3(tilt,0.0,-1.0))*sign(k),hit.z+reach);
}
vec4 arcade(vec3 eye, vec3 rd) {
    vec2 q = eye.xy-vec2(2.31,0.0);
    vec4 h = vec4(0.0,0.0,200.0,200.0);
    h = bound(q,rd.xy,vec2(0.0,1.0),7.481,0.599,h);
    for (int j = 0; j < 2; j++) {
        float s = 2.0*float(j)-1.0;
        h = bound(q,rd.xy,vec2(s*0.891,0.454),7.572,0.599,h);
        // Exact tangent fillet between the inclined wall and the soffit.
        vec2 delta = q-vec2(3.656*s,5.801);
        float vv = max(0.0000001,dot(rd.xy,rd.xy));
        float mid = -dot(delta,rd.xy)/vv;
        vec2 foot = delta+rd.xy*mid;
        for (int j2 = 0; j2 < 2; j2++) {
            float r = 1.68+0.599*float(j2);
            float disc = r*r-dot(foot,foot);
            if (disc < 0.0) { continue; }
            float at = mid+sqrt(disc/vv);
            vec2 n = (delta+rd.xy*at)/r;
            if (n.y <= 0.454 || n.x*s < 0.0 || at < 0.0) { continue; }
            if (j2 == 0 && at < h.z) { h = vec4(-n,at,h.w); }
            if (j2 == 1) { h.w = min(h.w,at); }
        }
    }
    if (rd.y < -0.00001) { h.w = min(h.w,(-3.72-eye.y)/rd.y); }
    if (h.z > h.w || h.z >= 177.0) { return vec4(0.0,0.0,0.0,200.0); }
    vec4 a = family(eye,rd,h,0.713,0.0);
    vec4 b = family(eye,rd,h,-0.713,6.0);
    if (b.a < a.a) { return b; }
    return a;
}
float awning(vec3 p) {
    float k = arcade(p,sunRay()).a;
    return smoothstep(121.0,169.0,k);
}
vec3 concrete(vec3 p, vec3 n, vec3 rd) {
    float lift = p.y+0.46*abs(p.x-2.31);
    if (abs(n.y) > 0.53) { lift = p.x; }
    float span = wrap(p.z-1.38-0.713*(p.x-2.31),12.0);
    if (abs(span) > 0.501) { span = wrap(p.z-1.38+0.713*(p.x-2.31)-6.0,12.0); }
    vec2 q = vec2(span,lift);
    if (abs(n.z) > 0.36) { q.x = abs(p.x-2.31)+0.47*p.y; }
    float silt = fbm(q*vec2(12.37,2.13));
    float pore = noise2(q*117.0);
    float pit = 1.0-smoothstep(0.021,0.054,length(vec2(stripe(q.x+0.21,0.651),stripe(q.y,1.451))));
    float divide = 1.0-smoothstep(0.001,0.012,stripe(q.y+0.144,1.451));
    float age = (0.73+0.37*silt+0.171*pore)*(1.0-0.61*pit-0.27*divide);
    float lamp = sat(dot(n,sunRay()));
    float hairline = 1.0-smoothstep(0.0,0.013,stripe(q.x,0.463));
    float patina = noise2(13.0*q+vec2(0.49*silt));
    float edge = 1.0-smoothstep(0.0,0.033,0.501-abs(span));
    age *= 0.91+0.19*patina-0.17*hairline+edge*0.11;
    age *= 1.0-0.41*smoothstep(0.64,0.791,silt*0.61+pore*0.39);
    vec3 under = mix(vec3(0.416,0.387,0.479),vec3(0.678,0.523,0.479),sat(-n.y));
    under += vec3(0.011,0.101,0.147)*brine*sat(0.19-n.y)*(1.0-0.49*sat(0.14*p.y));
    vec3 col = under+vec3(2.16,1.91,1.61)*lamp;
    col *= 0.71+0.29*smoothstep(-3.62,0.34,p.y);
    return col*age*(0.92+0.16*sat(1.0+dot(n,rd)));
}
// The approach eases through a close pass. The wrap is beyond atmospheric extinction.
float station() {
    float u = fract(time+0.5+0.059*(encounter-0.5))-0.5;
    return 5.191-346.0*(u-0.153*sin(6.28318531*u));
}

vec3 air(vec3 rd) {
    float h = max(rd.y,0.0);
    vec3 c = mix(vec3(0.117,0.343,0.949),vec3(0.003,0.111,0.421),smoothstep(0.014,0.381,h));
    c = mix(c,vec3(0.003,0.033,0.153),smoothstep(0.381,0.89,h));
    c += vec3(0.59,0.621,0.672)*exp(-41.0*h);
    return c;
}
vec3 mesas(vec3 rd, float softness) {
    float h = rd.y;
    vec3 c = air(rd);
    // Forward scattering around the limb stays visible when the disc passes behind a pier.
    vec3 axis = normalize(vec3(1.21,0.436,1.0));
    c += vec3(0.101,0.141,0.211)*moon*pow(sat(dot(rd,axis)),13.0);
    if (h > 0.141) {
        vec3 orbit = axis;
        vec3 v = rd-orbit*dot(orbit,rd);
        float radius = 0.049+0.052*moon;
        float d = dot(v,v)/(radius*radius);
        if (d < 1.0 && dot(orbit,rd) > 0.0) {
            vec3 n = normalize(v/radius-orbit*sqrt(1.0-d));
            float light = sat(0.09+dot(n,normalize(vec3(-0.831,0.91,0.09))));
            float marble = fbm(n.xy*7.21+vec2(fbm(n.yz*19.0)*2.61));
            c += vec3(0.83,0.831,0.77)*(0.041+light*light*1.19)*(0.19+1.59*marble)*(1.0-smoothstep(0.967,1.0,d));
        }
        return c;
    }
    float angle = atan(rd.x,rd.z);
    for (int j = 0; j < 3; j++) {
        float g = float(j);
        float u = angle*(6.7-1.47*g)+g*43.7+0.013*sin(phase()+g);
        float plateau = smoothstep(0.49,0.654,noise2(vec2(u,71.67+g)));
        if (j == 2) { plateau = 1.0-smoothstep(0.09,0.241,abs(angle-1.22)); }

        float ridged = fbm(vec2(u*17.3,71.7));
        float summit = 0.004+(0.034+0.046*g)*plateau+0.017*ridged-0.004*g;
        float toe = 0.009*g-0.002;
        float bluff = h+toe;
        if (bluff > summit) { continue; }
        float y = sat(bluff/max(0.001,summit));
        vec2 uv = vec2(21.61*u,31.0*bluff);
        uv.x += 14.76*sq(1.0-y)*(fract(u*1.43)-0.5);
        float gully = fbm(uv+vec2(1.71*fbm(uv*0.47)));
        float crease = noise2(uv*vec2(6.91,12.01));
        float ridge = 0.83+0.17*sin(7.1*uv.x+3.61*gully);
        float exposure = smoothstep(0.41,0.668,gully+0.18*(crease-0.49)+0.329*sq(1.0-y));
        vec3 peak = mix(vec3(0.071,0.126,0.319),vec3(1.99,1.77,1.52),exposure*ridge);
        peak *= 0.51+0.941*crease;
        if (y > 0.93) { peak += vec3(0.376,0.311,0.241); }
        c = mix(peak,vec3(0.53,0.681,0.991),0.419-0.169*g+softness*0.226);
    }
    return c;
}
vec2 brineCoord(vec2 p) {
    float theta = p.y*0.0436332313;
    return vec2(0.12*p.x+2.74*sin(theta),2.74*cos(theta)+0.041*p.x);
}
vec3 lake(vec3 p, vec3 rd) {
    vec2 q = brineCoord(p.xz);
    float salt = fbm(q*0.57+vec2(0.91*noise2(3.7*q)));
    float wave = noise2(q*vec2(12.67,41.31)+vec2(0.63*sin(phase()),0.19*cos(phase())));
    float crust = smoothstep(0.54,0.568,salt+0.046*wave);
    float shore = smoothstep(0.44,0.561,salt+0.021*wave);
    vec3 reflectDir = reflect(rd,normalize(vec3(0.014*(salt-0.5),1.0,0.023*(wave-0.5))));
    vec3 glitter = mesas(reflectDir,1.0);
    vec3 water = mix(vec3(0.004,0.211,0.357),vec3(0.099,0.797,0.89),brine*0.71+shore*0.41);
    water *= 0.63+0.77*wave;
    water = mix(water,glitter,0.17+0.51*pulse(1.0+rd.y));
    vec3 shale = mix(vec3(0.32,0.411,0.671),vec3(2.37,2.19,1.97),smoothstep(0.531,0.644,salt+wave*0.059));
    vec3 c = mix(water,shale*(0.81+0.34*wave),crust);
    c *= 0.43+0.57*smoothstep(2.67,5.37,abs(p.x-3.7));
    return c;
}
vec4 panorama(vec3 eye, vec3 rd) {
    if (rd.y >= -0.021) { return vec4(mesas(rd,0.0),186.0); }
    float d = (-3.68-eye.y)/rd.y;
    vec3 p = eye+d*rd;
    vec3 sea = lake(p,rd);
    sea = mix(sea,vec3(0.69,0.791,0.991),smoothstep(121.0,245.0,d));
    return vec4(sea,min(183.0,d));
}

// Intersect a continuous extrusion, then select the next support along its length.
vec4 beam(vec3 eye, vec3 rd, vec2 c, vec2 radius, float repeatZ, float halfSpan) {
    vec4 bar = box(eye,rd,vec3(c,eye.z+91.0),vec3(radius,96.0));
    if (bar.a >= 186.0 || repeatZ < 0.01) { return bar; }
    float z = eye.z+rd.z*bar.a;
    float at = wrap(z,repeatZ);
    if (abs(at) <= halfSpan) { return bar; }
    return box(eye,rd,vec3(c,z-at+repeatZ*step(0.0,at)),vec3(radius,halfSpan));
}
vec4 railbed(vec3 eye, vec3 rd, vec4 other) {
    if (rd.y >= 0.0 && eye.y > 1.185) { return other; }
    vec4 hit = other;
    vec3 n = vec3(0.0);
    int surface = 0;
    for (int k = 0; k < 26; k++) {
        if (rd.x > 0.0 && k >= 14 && k <= 20) { continue; }
        if (rd.x < 0.0 && (k >= 21 || (k > 0 && k < 13))) { continue; }
        vec2 c = vec2(0.49,-0.19);
        vec2 r = vec2(1.911,0.19);
        float pitch = 0.0;
        float halfSpan = 1.0;
        if (k == 1) { c = vec2(2.01,0.067); r = vec2(0.063,0.073); }
        if (k == 2) { c = vec2(2.266,0.029); r = vec2(0.061,0.036); }
        if (k == 3) { c = vec2(5.18,0.031); r = vec2(1.379,0.189); }
        if (k == 4 || k == 5) { c = vec2(4.161+2.038*float(k-4),0.269); r = vec2(0.113,0.094); }
        if (k == 6 || k == 7) { c = vec2(4.161+2.038*float(k-6),0.37); r = vec2(0.161,0.057); }
        if (k == 8) { c = vec2(5.18,-0.281); r = vec2(1.46,0.136); pitch = 2.25; halfSpan = 0.197; }
        if (k == 9) { c = vec2(5.18,-0.577); r = vec2(1.171,0.171); pitch = 4.5; halfSpan = 0.276; }
        if (k == 10) { c = vec2(5.18,-2.411); r = vec2(1.191,1.701); pitch = 4.5; halfSpan = 0.461; }
        if (k == 11) { c = vec2(4.021,0.039); r = vec2(0.141,0.217); pitch = 2.25; halfSpan = 0.137; }
        if (k == 12) { c = vec2(2.127,0.051); r = vec2(0.241,0.043); pitch = 1.125; halfSpan = 0.076; }
        if (k == 13) { c = vec2(0.487,-2.1); r = vec2(1.499,1.83); pitch = 4.5; halfSpan = 0.451; }
        // Co-moving guardrail on the open observation car.
        if (k == 14) { c = vec2(-0.556,0.411); r = vec2(0.081,0.449); }
        if (k == 15) { c = vec2(-0.556,0.922); r = vec2(0.017,0.236); pitch = 1.41; halfSpan = 0.018; }
        if (k == 16) { c = vec2(-0.556,0.879); r = vec2(0.091,0.031); }
        if (k == 17) { c = vec2(-0.556,1.148); r = vec2(0.036); }
        if (k == 18) { c = vec2(-1.391,0.21); r = vec2(0.793,0.27); }
        if (k == 19) { c = vec2(-0.557,0.891); r = vec2(0.061,0.026); pitch = 1.41; halfSpan = 0.081; }
        if (k == 20) { c = vec2(-0.499,0.783); r = vec2(0.051,0.066); pitch = 1.41; halfSpan = 0.041; }
        if (k == 21) { c = vec2(3.903,0.151); r = vec2(0.116,0.034); }
        if (k == 22) { c = vec2(3.914,-0.098); r = vec2(0.127,0.027); }
        if (k == 23) { c = vec2(4.04,-0.529); r = vec2(0.141,0.091); pitch = 2.25; halfSpan = 0.141; }
        if (k == 24) { c = vec2(4.074,-0.706); r = vec2(0.169,0.071); pitch = 4.5; halfSpan = 0.317; }
        if (k == 25) { c = vec2(5.18,-0.694); r = vec2(1.263,0.133); pitch = 4.5; halfSpan = 0.529; }
        if (rd.y < 0.0 && eye.y+rd.y*hit.a > c.y+r.y+0.00001) { continue; }
        vec3 origin = eye;
        if (k > 13 && k <= 20) { origin.z = 0.0; }
        vec4 beamHit = beam(origin,rd,c,r,pitch,halfSpan);
        if (beamHit.a >= hit.a) { continue; }
        if (k > 13 && k <= 20 && beamHit.a*rd.z > 5.863) { continue; }
        if (k == 17) {
            vec2 rel = eye.xy-c;
            float den = max(0.000001,dot(rd.xy,rd.xy));
            float at = -dot(rel,rd.xy)/den;
            vec2 q = rel+at*rd.xy;
            float det = r.x*r.x-dot(q,q);
            if (det < 0.0) { continue; }
            beamHit.a = at-sqrt(det/den);
            beamHit = vec4(normalize(rel+beamHit.a*rd.xy),0.0,beamHit.a);
            if (beamHit.a > hit.a || beamHit.a*rd.z > 5.863) { continue; }
        }
        n = beamHit.xyz;
        surface = k+1;
        hit.a = beamHit.a;
    }
    if (surface == 0) { return other; }
    vec3 p = eye+rd*hit.a;
    float solar = awning(p);
    if (p.x > 3.1 && p.y < 0.51) {
        vec3 s = sunRay();
        vec3 caster = p+s*((1.671-p.y)/s.y);
        float zDist = abs(caster.z-eye.z-station()-56.0);
        solar *= smoothstep(-0.039,0.019,max(abs(caster.x-5.18)-1.387,zDist-54.681));
    }
    float z = wrap(p.z,144.0);
    if (surface >= 15 && surface <= 21) { z = p.z-eye.z; }
    vec2 uv = vec2(p.x+p.y,z);
    if (abs(n.z) > 0.5) { uv = p.xy; }
    float brushed = noise2(uv*vec2(191.0,0.37));
    float cone = hit.a/max(0.15,abs(dot(n,rd)))/resolution.y;
    brushed = mix(brushed,0.5,smoothstep(0.001,0.03,cone));
    float sand = mix(noise2(uv*131.0),0.5,smoothstep(0.002,0.021,cone));
    float pin = 1.0-smoothstep(0.009,0.021,length(vec2(stripe(uv.x,0.221),stripe(z,1.125))));
    vec3 steel = alloy(n,rd,0.81);
    vec3 color = steel*(0.71+0.49*brushed);
    if (surface == 1 || surface == 11 || surface == 14) {
        float joint = min(stripe(uv.x,0.71),stripe(z,2.25));
        float seam = smoothstep(0.001,0.013,joint);
        float aging = fbm(uv*vec2(3.0,2.41));
        vec3 concreteColor = vec3(1.41,1.31,1.241)*(0.49+0.77*aging+0.31*sand);
        color = concreteColor*(0.199+0.801*seam);
        if (p.x > 1.61 && surface == 1) {
            color = steel*(0.077+0.133*mix(smoothstep(0.002,0.011,stripe(z,0.03125)),0.67,smoothstep(1.9,6.9,hit.a)));
        }
        if (abs(p.x-0.09) < 0.057 && surface == 1) { color *= mix(0.17+0.56*smoothstep(0.004,0.014,stripe(z,0.03125)),0.42,smoothstep(1.3,5.61,hit.a)); }
        color *= 0.47+0.53*sat(n.y);
    } else if (surface == 15 || surface == 17 || surface == 19) {
        color = vec3(0.419,0.011,0.019)*(0.41+0.271*sand+0.51*n.y)+0.211*steel;
    } else {
        if (surface == 10 || surface == 26 || surface == 9 || surface == 13) { color *= 0.36; }
        if (stripe(z,4.5) < 0.016) { color *= 0.113; }
        if (surface < 15 && n.y < 0.01) { color *= 0.711+0.19*mix(sq(sin(91.0*p.y)),0.5,smoothstep(0.004,0.034,cone)); }
    }
    float fastener = length(vec2(p.y-0.031,stripe(z,1.125)));
    if (surface == 4 && fastener < 0.059) {
        color = vec3(0.048)*(0.69+2.13*step(0.041,fastener));
    }
    if (surface == 11 || surface == 14) {
        float bandZ = stripe(z,4.5);
        vec2 side = vec2(p.x+bandZ,p.y);
        float run = fbm(side*vec2(19.0,1.79));
        color *= 0.981+0.37*noise2(51.0*side)-0.67*smoothstep(0.411,0.741,run);
        color *= 1.0-0.39*exp(-7.3*abs(p.y+0.847));
    }
    if (surface == 4 || surface == 6 || surface == 7 || surface >= 22) {
        color *= 0.721+0.51*mix(noise2(vec2(78.3*p.y,2.1*z)),0.5,smoothstep(0.003,0.036,cone));
        color *= 1.0-0.36*exp(-247.0*stripe(z,1.125));
        float lamp = pow(sat(dot(rd,normalize(vec3(4.09,-1.44,3.2+0.71*sin(phase()))))),97.0);
        color += vec3(1.371,1.201,1.01)*lamp*sq(brushed);
    }
    if (surface == 18) {
        color += vec3(0.631,0.564,0.389)*pow(sat(dot(n,normalize(vec3(0.69,0.721,0.0)))),27.0);
    }
    color *= mix(vec3(0.103,0.14,0.246),vec3(1.0),solar);
    color *= 1.0-0.69*pin;
    if (surface >= 4 && surface <= 14) { color *= 0.56+0.44*smoothstep(-0.79,0.32,p.y); }
    return vec4(color,hit.a);
}

// Superelliptic cross-sections. The lower chine arrives first, then the cab rises
// into a rounded roof. Matching caps let the last coach clear the same loading gauge.
float hull(vec3 q) {
    float s = min(q.z,112.0-q.z);
    float shoulder = smoothstep(-0.21,6.41,s);
    float radius = sqrt(max(0.00001,1.0-sq(1.0-sat(s*0.341))));
    float width = (1.099+0.386*shoulder)*radius;
    float height = (0.449+1.249*shoulder)*radius;
    float y = q.y-0.941-1.179*shoulder;
    float x = abs(q.x)/(width+0.004);
    float h = abs(y)/(height+0.004);
    float d = (sqrt(sqrt(pulse(x)+pulse(h)))-1.0)*min(width,height);
    return max(-s,d);
}
vec3 hullNormal(vec3 p) {
    vec2 k = vec2(0.0031,0.0);
    return normalize(vec3(hull(p+k.xyy)-hull(p-k.xyy),hull(p+k.yxy)-hull(p-k.yxy),hull(p+k.yyx)-hull(p-k.yyx)));
}
vec3 reflected(vec3 p, vec3 rd, vec3 n) {
    vec3 r = reflect(rd,n);
    vec4 vault = arcade(p,r);
    float hue = smoothstep(-0.03,0.067,r.y);
    vec3 env = mix(mix(vec3(0.297,0.306,0.361),vec3(0.131,0.461,0.667),brine),air(r),hue);
    env += vec3(0.86,0.77,0.644)*smoothstep(0.11,0.024+0.21,abs(r.y))*step(0.0,-r.y);
    if (vault.a < 126.0) {
        env = mix(vec3(1.11,0.94,0.81)*(0.641+0.86*sat(dot(vault.xyz,sunRay()))),env,smoothstep(61.0,126.0,vault.a));
    } else if (abs(r.y) < 0.137) {
        env = mix(env,mesas(r,0.11),0.89);
    }
    return env;
}
vec3 paint(vec3 p, vec3 q, vec3 rd) {
    vec3 n = hullNormal(q);
    float lobe = stripe(q.z-7.0,14.0);
    float panel = sin(3.14159265*q.z);
    float kink = exp(-223.0*sq(lobe-5.67))-exp(-174.0*sq(lobe-6.66));
    float trim = 0.11*exp(-sq((q.y-0.831)*21.71))-0.061*exp(-sq((q.y-0.974)*13.3));
    float bend = smoothstep(5.91,6.41,min(q.z,112.0-q.z));
    n = normalize(n+vec3(0.0,trim+0.0009*panel,0.0021*panel+0.029*kink)*bend);
    float z = min(q.z,112.0-q.z);
    float u = abs(q.x);
    float high = q.y;
    float pitch = wrap(q.z-7.0,14.0);
    float coupling = 7.0-abs(pitch);
    float seam = stripe(pitch,2.0);
    float sill = 1.71+0.041*sin(0.317*pitch);
    float belt = min(high-sill,2.857-high);
    float lengthwise = min(z-6.42,coupling-0.91);
    float mask = min(belt,lengthwise)-0.061*exp(-7.0*min(abs(belt),abs(lengthwise)));
    float glass = smoothstep(-0.011,0.021,mask);
    float brow = z-1.99-0.897*sq(u);
    float pane = min(min(high-1.681-0.277*u,3.881-high),min(brow,5.97-z));
    glass = max(glass,smoothstep(-0.041,0.019,pane));
    vec3 sun = sunRay();
    float light = awning(p);
    float diffuse = sat(dot(sun,n));
    vec3 r = reflect(rd,n);
    float facing = sat(-dot(n,rd));
    float edge = 0.023+0.499*pulse(1.0-facing);
    float coat = 0.169+0.741*polish;
    // Integrate the clearcoat grain when its projected wavelength drops below one pixel.
    float footprint = length(p-camera())/(max(0.13,facing)*resolution.y);
    float flake = noise2(vec2(z+q.y,q.y+u*0.43)*117.0);
    float fleck = 0.5+(flake-0.5)*(1.0-smoothstep(0.0021,0.014,footprint));
    vec3 ruby = vec3(0.874,0.004,0.011)*(0.889+0.199*fleck);
    vec3 tinted = vec3(0.001,0.007,0.016);
    if (glass > 0.01) {
        float frame = min(abs(seam-0.95),min(abs(mask),abs(pane)));
        tinted += vec3(0.013,0.019,0.037)*smoothstep(0.0,0.411,high-1.71);
        if (z > 6.19) {
            tinted += vec3(0.063,0.061,0.051)*exp(-6.61*abs(high-2.133))*sq(sin(3.14159265*z));
            float cabin = z+0.31*rd.z/max(0.047,rd.x);
            float headrest = length(vec2(stripe(cabin,1.0),max(0.0,high-2.073)));
            tinted += vec3(0.083,0.057,0.037)*(1.0-smoothstep(0.111,0.153,headrest));
            if (frame < 0.054) { tinted *= 0.093; }
        } else {
            if (u > 1.04 && z < 4.96 && abs(high-2.86) < 0.031) { tinted *= 0.13; }
        }
    }
    vec3 shell = mix(ruby,tinted,glass);
    float jamb = min(abs(seam-0.953),abs(lengthwise-0.124));
    float visor = smoothstep(0.061,0.144,mask);
    float mullion = (1.0-smoothstep(0.011,0.034,jamb))*visor;
    float enamel = smoothstep(0.009,0.024,min(abs(mask),abs(pane)));
    float studs = length(vec2(stripe(q.z,0.214),high-0.714));
    if (studs < 0.021) { shell *= 0.117; }
    shell *= (0.221+0.779*enamel)*(1.0-0.87*mullion);
    float bevel = min(abs(high-0.791-0.673*smoothstep(0.011,6.11,z)),abs(high-0.813));
    float access = min(abs(coupling-1.37),abs(coupling-0.29));
    float service = min(high-0.81,2.979-high);
    if (access < 0.021 && service > 0.0) { shell *= 0.17; }
    if (access < 0.041 && service > 0.0) { shell *= 1.27; }
    if (bevel < 0.019 || abs(coupling-1.531) < 0.014 || abs(pane) < 0.037 || abs(mask) < 0.047) { shell *= 0.21; }
    if (bevel < 0.043 && bevel > 0.019) { shell *= 1.31; }
    vec3 env = reflected(p,rd,n);
    float glint = sat(dot(sun,r));
    vec3 bounce = normalize(vec3(0.393,0.77,0.538));
    float catchlight = sat(dot(bounce,r));
    float spark = pow(glint,751.0);
    vec3 c = shell*(0.109+0.039*n.y+0.86*diffuse*(0.13+0.87*light));
    c += env*(edge+0.019+glass*0.089)*coat*(1.0-0.81*mullion)*(0.47+0.53*enamel);
    float pinstripe = abs(high-0.864-0.023*cos(z*2.4));
    if (z > 3.0 && pinstripe < 0.023) { c += vec3(0.206,0.167,0.129)*light; }
    if (z < 5.7) {
        float joint = abs(z-0.64-0.431*high*high+0.53*u);
        if (joint < 0.017) { c *= 0.11; }
        float wipe = abs(z-2.66-0.07*u-0.19*sq(u));
        if (wipe < 0.043 && glass > 0.5) { c *= 0.14; }
        if (wipe < 0.061 && wipe > 0.043 && glass > 0.5) { c += vec3(0.081)*light; }
    }
    float shoulder = sat(dot(normalize(vec3(-0.57,0.28,-0.84)),r));
    c += vec3(1.61,0.97,0.71)*(3.71*pow(shoulder,617.0)+0.151*pow(shoulder,57.0));
    c += vec3(1.0,0.921,0.783)*light*(31.0*spark+0.411*pow(glint,47.0));
    c += vec3(1.01,1.13,1.27)*pow(catchlight,7311.0)*(2.71+27.0*glass);
    c += vec3(0.209,0.217,0.273)*pow(catchlight,93.0);
    c *= 0.071+0.929*smoothstep(0.49,1.301,high);
    if (coupling < 0.126 && z > 8.0) {
        c *= 0.031+0.21*sq(sin(coupling*169.0));
    }
    if (z < 3.31) {
        float y = high-0.736-0.281*z;
        float strip = length(vec2(y,max(0.0,abs(z-2.161)-0.441)));
        if (strip < 0.074 && u > 0.814) {
            c *= 0.031;
            float dotDist = length(vec2(y,stripe(z-0.017,0.214)));
            c += vec3(3.61,4.91,6.11)*(1.0-smoothstep(0.019,0.043,dotDist));
        }
        c += vec3(0.211,0.263,0.41)*exp(-9.61*strip)*step(0.81,u);
    }
    return c;
}
// The coach is a constant fourth-power cross-section. Its derivative along the
// ray has one root. Split there and bisect the decreasing half for the first hit.
float section(vec2 a) { return pulse(a.x)+pulse(a.y); }
float carriage(vec3 eye, vec3 rd, float first, float last) {
    vec2 p = (eye.xy-vec2(0.0,2.12))/vec2(1.489,1.702);
    vec2 v = rd.xy/vec2(1.489,1.702);
    vec2 weight = sign(v)*pow(abs(v),vec2(0.33333333333));
    float closest = -dot(weight,p)/max(0.00000001,dot(weight,v));
    float lo = first;
    float hi = clamp(closest,first,last);
    if (section(p+v*hi) > 1.0) { return 200.0; }
    for (int j = 0; j < 15; j++) {
        float mid = 0.5*(lo+hi);
        if (section(p+v*mid) > 1.0) { lo = mid; }
        else { hi = mid; }
    }
    return hi;
}
vec4 express(vec3 eye, vec3 rd, vec4 other) {
    float front = station();
    if (rd.x <= 0.0 || front > 159.0 || front < -113.0) { return other; }
    vec3 origin = vec3(5.18,0.0,eye.z+front);
    vec3 q = eye-origin;
    vec4 bounds = box(q,rd,vec3(0.0,2.171,56.0),vec3(1.497,1.751,56.0));
    float d = bounds.a;
    float stop = min(other.a,160.0);
    vec4 car = box(q,rd,vec3(0.0,0.571,56.0),vec3(1.209,0.211,54.71));
    stop = min(stop,car.a);
    float beginCabin = (6.41-q.z)/rd.z;
    float endCabin = (105.59-q.z)/rd.z;
    for (int i = 0; i < 52; i++) {
        if (d >= stop) { break; }
        if (d >= beginCabin && d < endCabin) {
            float nearHit = carriage(q,rd,d,min(endCabin,stop));
            if (nearHit < stop) { return vec4(paint(eye+rd*nearHit,q+rd*nearHit,rd),nearHit); }
            d = endCabin;
            if (d >= stop) { break; }
        }
        vec3 at = q+rd*d;
        if (at.z > 112.0) { break; }
        float stepSize = hull(at);
        if (stepSize < 0.001+0.00014*d) {
            return vec4(paint(eye+rd*d,at,rd),d);
        }
        float advance = max(0.00071,0.69*stepSize);
        if (d < beginCabin) { d = min(beginCabin,d+advance); }
        else { d += advance; }
    }
    if (car.a < other.a && car.a < 159.0) {
        vec3 place = q+car.a*rd;
        vec3 skirting = vec3(0.023,0.024,0.036)*(0.371+sq(sin(53.71*place.z)));
        if (stripe(place.z,14.0) < 0.341) { skirting *= 0.19; }
        return vec4(skirting,car.a);
    }
    return other;
}

vec4 trace(vec2 uv) {
    vec3 eye = camera();
    vec3 rd = viewRay(uv);
    vec4 rib = arcade(eye,rd);
    vec4 hit = railbed(eye,rd,vec4(0.0,0.0,0.0,rib.a));
    hit = express(eye,rd,hit);
    if (hit.a >= 180.0) { return panorama(eye,rd); }
    if (hit.a == rib.a) { hit = vec4(concrete(eye+rd*rib.a,rib.xyz,rd),rib.a); }
    vec3 veil = vec3(0.683,0.777,1.097);
    float extinction = smoothstep(41.0,155.0,hit.a);
    vec3 col = mix(hit.rgb,veil,extinction);
    return vec4(col,hit.a);
}

vec4 draw(vec2 uv) {
    // Rotated pair of subpixel rays to integrate sleepers and the moving arch silhouettes.
    vec2 offset = vec2(0.264,-0.213)/resolution;
    vec4 a = trace(uv+offset);
    if (a.a > 181.0 && a.g < 0.6) { return a; }
    vec4 b = trace(uv-offset);
    return vec4(0.5*(a.rgb+b.rgb),min(a.a,b.a));
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float sunrise;
uniform float eruption;
uniform float wind;
uniform float steam;
uniform float frost;
uniform float clarity;
uniform float ripples;
uniform float flurries;
uniform float focus;
uniform highp sampler2D basinTex;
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
    for (int i = 0; i < 4; i++) {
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

float tau() { return 6.28318530718*fract(time); }
float bell(float a) { return exp(-a*a); }
vec3 camera() {
    float t = tau();
    return vec3(3.16*(travel-0.5)+0.34*sin(2.0*t),1.301+0.899*altitude,2.341*(approach-0.5)+0.291);
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.67,1.56,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.36);
    p = turn(p,0.023*sin(t)-0.008*sin(t*3.0));
    vec2 yz = turn(vec2(p.y,0.974-0.19*tall),0.117+0.114*altitude+0.021*cos(2.0*t));
    vec2 xz = turn(vec2(p.x,yz.y),0.193*(travel-0.5)+0.044*sin(t)-0.261*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec4 field(vec2 p) {
    vec2 q = vec2(479.5+p.x/((p.y+7.0)*0.002931),log((p.y+7.0)/3.03)/0.0042-0.5);
    q = clamp(q,vec2(0.0),vec2(958.99,798.99));
    ivec2 b = ivec2(floor(q));
    vec2 f = fract(q);
    vec4 lo = mix(texelFetch(basinTex,b,0),texelFetch(basinTex,b+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(basinTex,b+ivec2(0,1),0),texelFetch(basinTex,b+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}
float trace(vec3 eye, vec3 ray, float start, float maxD, bool liquid) {
    float d = start;
    if (liquid && ray.y < -0.079) { d = max(start,min(5.41,(eye.y-0.551)/(-ray.y))); }
    float last = start;
    for (int i = 0; i < 87; i++) {
        vec3 p = eye+ray*d;
        if (d > maxD || p.y > 12.0 || p.z > 79.0) { break; }
        vec4 a = field(p.xz);
        float y = a.x;
        if (liquid) { y = max(a.x,a.y); }
        float diff = p.y-y;
        if (diff < 0.0) {
            for (int j = 0; j < 6; j++) {
                float m = (d+last)*0.5;
                vec3 v = eye+ray*m;
                vec4 r = field(v.xz);
                float ht = r.x;
                if (liquid) { ht = max(ht,r.y); }
                if (v.y > ht) { last = m; } else { d = m; }
            }
            return d;
        }
        last = d;
        float factor = 0.711;
        if (p.x+0.201*p.z > 15.0) { factor = 0.19; }
        d += max(0.007+0.0126*d,diff*factor);
    }
    return 160.0;
}

vec3 sunDir() { return normalize(vec3(-0.539,0.018+0.111*sunrise,1.0)); }
vec3 sky(vec3 d, float t) {
    vec3 sun = sunDir();
    vec2 p = d.xy/max(0.15,d.z);
    vec2 q = p-sun.xy/sun.z;
    float r = length(q);
    float h = max(0.0,d.y);
    vec3 zenith = vec3(0.021,0.019,0.061);
    vec3 pink = vec3(2.211,0.167,0.097);
    vec3 c = mix(zenith,pink,exp(-h*11.13));
    c += vec3(2.011,0.527,0.113)*bell((h-0.079)*21.6)*bell(q.x*1.7);
    vec2 st = vec2(p.x*2.413+0.071*sin(t),p.y*10.126+0.119*cos(t));
    float f = fbm(st);
    float a = fbm(st*2.73+vec2(0.941*f));
    float plumes = smoothstep(0.34,0.731,f*0.67+a*0.57);
    vec3 storm = vec3(0.039,0.027,0.059)+vec3(1.03,0.111,0.097)*bell(5.671*h)*a;
    storm += vec3(0.261,0.046,0.073)*sq(a)*bell(1.831*q.x);
    c = mix(c,storm,plumes*0.87);
    c = mix(c,vec3(0.041,0.046,0.107)*(0.371+a),0.831*smoothstep(0.091,0.316,h+0.069*f));
    c += vec3(1.817,0.41,0.061)*exp(-10.731*r);
    c += vec3(5.73,2.911,1.071)*bell(27.0*r);
    c += vec3(91.0,74.0,31.0)*(1.0-smoothstep(0.012,0.016,r));
    float cirrus = fbm(vec2(p.x*4.731+0.231*sin(t),p.y*33.13+0.86*f));
    c *= 1.0-0.41*smoothstep(0.37,0.67,cirrus)*bell((q.y-0.031)*13.71);
    c += vec3(0.311,0.079,0.051)*bell(18.1*(cirrus-0.43))*bell((q.y-0.063)*9.37);
    float mountain = fbm(vec2((p.x+0.081)*14.11,0.621));
    float edge = 0.007+0.071*mountain+0.027*bell(21.0*(p.x+0.711));
    if (p.y < edge) {
        float windward = fbm(vec2(p.x*22.4,0.341))-0.411;
        vec2 coord = vec2(161.31*p.x+186.3*p.y*windward*2.7,131.71*p.y);
        coord.x += 1.81*noise2(p*63.9);
        float crag = fbm(coord);
        float snowLine = smoothstep(0.183,0.536,crag-0.931*(edge-p.y));
        vec3 snow = mix(vec3(0.046,0.024,0.061),vec3(0.236,0.176,0.347),snowLine);
        c = snow+vec3(0.161,0.041,0.031)*exp(-r*2.941);
    }
    return c;
}

float surge(float t) {
    return 0.64+(0.317+0.149*sin(2.0*t+0.11))*eruption+0.117*sin(t*7.0)+0.046*cos(t*13.0);
}

vec3 stones(vec3 p, vec3 ray, vec4 prop, float t, float depth) {
    vec2 q = p.xz+vec2(0.396,-0.721)*p.y;
    float e = 0.00291*(p.z+7.0);
    vec2 off = vec2(e,0.0);
    vec2 slopes = vec2(field(p.xz-off).x-field(p.xz+off).x,field(p.xz-off.yx).x-field(p.xz+off.yx).x);
    float grit = noise2(q*279.7);
    float flecks = noise2(q*68.71);
    float folds = fbm(q*9.34);
    float mineral = fbm(q*2.631);
    vec2 lump = vec2(grit+flecks-1.0,folds+0.571*grit-0.81);
    vec3 n = normalize(vec3(slopes.x+e*lump.x,2.0*e,slopes.y+e*lump.y));
    vec3 sun = sunDir();
    vec3 r = reflect(ray,n);
    float gold = sat(0.69*mineral+0.431*folds+0.27*flecks);
    float salt = smoothstep(0.397,0.573,0.671*folds+0.319*mineral+0.261*bell(3.0*prop.z)+0.086);
    float lava = smoothstep(0.13,0.711,prop.w);
    if (prop.w > 1.041) {
        lava = 1.0-smoothstep(0.64,0.877,n.y+0.37*(mineral-0.5));
    }
    salt *= min(1.0,1.27*frost)*(1.0-lava);
    vec3 bed = mix(vec3(0.161,0.054,0.021),vec3(1.711,0.517,0.071),sq(gold));
    bed = mix(bed,vec3(1.861,1.941,2.091),salt);
    bed = mix(bed,vec3(0.093,0.079,0.131),lava);
    float rim = bell(prop.z*4.21);
    if (prop.w > 1.041) {
        vec2 face = vec2(p.z+0.13*p.x,p.y+0.13*p.z);
        float s = fbm(face*vec2(1.77,2.39));
        float veins = noise2(face*vec2(3.17,19.71));
        float frostLine = smoothstep(0.601,0.769,0.731*s+0.23*veins+0.351*n.y);
        float talus = 1.0-smoothstep(0.917,3.917,p.y+0.641*s);
        bed = mix(vec3(0.071,0.054,0.104)*(0.316+0.87*s),vec3(1.717,1.861,2.31),sat(frostLine+talus*0.791)*frost);
        n = normalize(n+vec3(0.531*s-0.217,0.341*veins-0.163,0.0));
    }
    if (prop.w < -0.061) {
        float h = noise2(p.xz*61.51+vec2(0.613*mineral));
        float wet = 1.0-smoothstep(0.091,0.81,prop.z);
        bed = mix(bed,vec3(1.91,1.69,1.431)*(0.431+1.411*h),wet*0.831);
    }
    if (prop.w < 1.04) {
        bed = mix(bed,vec3(1.991,1.811,1.493),rim*0.931);
    }
    if (prop.w < 0.96 && prop.z > -0.143 && prop.z < 0.401) {
        vec2 cell = turn(q*63.71,0.671);
        vec2 bump = fract(cell+vec2(1.316*flecks,0.891*folds))-vec2(0.5);
        float bead = bell(2.91*length(bump));
        n = normalize(n+1.93*rim*bead*vec3(bump.x,0.381,bump.y));
        bed += vec3(0.351,0.391,0.427)*bead*rim;
    }
    if (prop.w >= 0.09 && prop.w <= 1.0) {
        float cap = smoothstep(0.731,0.971,0.59*n.y+0.461*folds+0.216*grit-0.079*prop.w);
        bed = mix(bed,vec3(1.417,1.717,2.06),cap*frost);
    }
    float shadow = 1.0;
    float m = 0.047;
    for (int i = 0; i < 8; i++) {
        vec3 v = p+sun*m;
        shadow = min(shadow,smoothstep(-0.061,0.094,(v.y-field(v.xz).x+0.026)/m));
        m *= 1.961;
    }
    if (prop.w < 1.041 && prop.z > -0.101) {
        float band = smoothstep(0.58,0.83,mineral*1.11+0.129*folds);
        bed = mix(bed,vec3(1.781,0.567,0.017),band*(1.0-lava)*(1.0-rim));
    }
    float direct = sat(dot(n,sun))*shadow;
    float wipe = (1.0-salt)*(1.0-smoothstep(0.017,0.103,p.y));
    vec3 amb = vec3(0.247,0.176,0.269)*(0.33+0.79*n.y);
    vec3 albedo = bed*(0.53+0.291*folds+0.517*grit+0.191*flecks);
    vec3 col = (amb+vec3(2.736,0.741,0.241)*direct)*albedo;
    float spec = pow(sat(dot(r,sun)),61.0)*shadow;
    col += vec3(6.11,2.391,0.679)*spec*(0.171+0.891*wipe+0.277*grit);
    float fres = pow(1.0-sat(dot(-ray,n)),3.41);
    col += vec3(0.311,0.259,0.441)*fres*(0.21+0.941*lava+wipe);
    float rimLight = sat(n.y+0.21)*sat(0.39-n.x)*lava;
    col += vec3(0.061,0.091,0.161)*rimLight;
    float ice = smoothstep(0.811,1.11,0.531*grit+0.391*flecks+0.325*folds);
    col += vec3(0.441,0.441,0.621)*ice*salt*sat(n.y)*sq(sq(0.71+0.31*grit));
    if (prop.w > 1.041) { col = min(col,vec3(0.681,0.419,0.531)); }
    return col;
}
vec3 thermal(vec3 p, vec3 ray, vec4 prop, float t, float d) {
    vec2 st = p.xz*vec2(3.491,5.93);
    vec2 shift = vec2(0.91*cos(t),0.713*sin(t));
    float k = noise2(st+shift);
    float b = noise2(st*1.71-shift);
    float f = noise2(st*4.93+shift*1.791);
    float a = noise2(st+vec2(3.71*k)+shift*1.361);
    float intensity = 0.057+0.087*ripples;
    vec3 n = normalize(vec3((k+0.71*f-0.837)*intensity,1.0,(a+0.39*b-0.717)*intensity));
    vec3 r = reflect(ray,n);
    vec3 bent = refract(ray,n,0.75);
    float z = min(4.61,trace(p,bent,0.01,4.631,false));
    vec3 floorP = p+bent*z;
    vec4 raw = field(floorP.xz);
    vec2 q = floorP.xz;
    float rock = noise2(q*13.715);
    float cracks = noise2(q*53.107);
    float slope = (raw.x-field(q+vec2(0.041,-0.04)).x)*9.01;
    vec3 sub = mix(vec3(0.741,0.313,0.063),vec3(0.191,0.176,0.086),rock);
    sub *= (0.41+0.891*cracks)*clamp(0.81-slope,0.143,1.31);
    sub *= 0.371+0.711*rock+0.34*noise2(q*131.73);
    float web = fbm(floorP.xz*6.93+shift*0.53);
    float net = bell((web+0.183*b-0.584)*34.71);
    sub *= vec3(1.411,1.841,1.171)*(0.331+web+1.936*net);
    vec3 pool = vec3(0.002,0.581,0.917)*(0.361+clarity);
    vec3 color = mix(pool,sub,exp(-z*vec3(1.921,1.097,0.881)));
    color *= exp(-z*0.57);
    color += vec3(0.001,0.061,0.119);
    float fres = 0.087+0.811*pow(1.0-sat(-dot(ray,n)),3.37);

    vec3 bounced = mix(vec3(0.184,0.211,0.396),vec3(3.781,0.811,0.217),bell(3.71*(r.x+0.391)));
    bounced += vec3(3.217,0.931,0.431)*bell(7.0*length(r.xy-sunDir().xy));
    float shore = sat((prop.z+1.471)*0.671);
    float wall = smoothstep(0.127,0.487,r.x);
    bounced *= (1.0-0.67*wall)*(1.0-0.76*shore);
    vec3 vent = vec3(9.071,0.441,16.411);
    vec2 jet = p.xy+(vent.z-p.z)*r.xy/max(0.141,r.z)-vent.xy;
    float shine = bell(jet.x*1.571)*(1.0-smoothstep(0.1,1.0,jet.y/((1.16+3.31*eruption)*surge(t))));
    bounced += vec3(1.841,1.161,0.979)*shine;
    float sun = pow(sat(dot(r,sunDir())),141.0);
    float flash = bell((r.x+0.56)*6.71)*bell(5.7*(r.y-0.15));
    bounced += vec3(1.361,0.371,0.113)*flash;
    float haze = exp(-1.171*abs(p.x-9.3))*bell((p.z-12.1)*0.21);
    return mix(color,bounced,fres)+vec3(8.31,1.317,0.281)*sun+vec3(0.517,0.391,0.391)*haze;
}
vec3 fountain(vec3 eye, vec3 ray, vec4 hit, float t) {
    vec3 c = hit.rgb;
    float dist = (16.411-eye.z)/ray.z;
    if (dist > hit.a+1.431) { return c; }
    vec2 p = eye.xy+dist*ray.xy-vec2(9.071,0.431);
    float h = (1.16+3.31*eruption)*surge(t);
    if (p.y < -0.11 || p.y > h+1.91 || abs(p.x) > 2.531) { return c; }
    for (int i = 0; i < 5; i++) {
        float f = float(i);
        float seed = hashCell(vec2(f,11.0));
        float z = dist+(0.617-0.271*f)/ray.z;
        if (z > hit.a) { continue; }
        vec2 q = eye.xy+z*ray.xy-vec2(9.071,0.431);
        float u = q.y/max(h,0.27);
        float jet = 1.0-0.037*sq(f-2.0)-0.157*seed;
        float center = 0.157*(f-2.0)*(1.47-u)+0.193*wind*u*u;
        center += 0.103*sin(q.y*3.177-4.0*t+f);
        float width = 0.16+0.264*exp(-q.y*1.117);
        vec2 uv = vec2((q.x-center)*5.641+f*47.11,q.y);
        float a = fbm(uv*2.711+vec2(0.47*cos(t*5.0+f),1.317*sin(t*3.0)));
        float b = noise2(q*69.741+vec2(7.89*f+3.01*sin(t),3.611*cos(4.0*t)));
        float edge = u-jet;
        float spray = 1.0-smoothstep(-0.96,0.34,(abs(q.x-center)-width)/width+edge*0.337+(a-0.5)*1.93);
        spray *= 1.0-smoothstep(-0.117,0.147,edge+0.269*(a-0.5));
        float sparkle = smoothstep(0.711,0.941,b)*bell((q.x-center)*1.891)*bell(edge*2.831);
        vec3 lit = mix(vec3(0.546,0.441,0.711),vec3(3.271,1.613,1.071),sat(0.59+1.231*(center-q.x)));
        c = mix(c,lit*(0.31+0.961*a+0.69*b),sat(spray*0.911));
        c += vec3(4.311,2.631,1.611)*sparkle*(1.0-smoothstep(h+1.23,h+1.81,p.y));
    }
    return c;
}
// Integrate successive curtains of steam behind and around the vent.
vec3 vents(vec3 eye, vec3 ray, vec4 hit, float t) {
    vec3 c = hit.rgb;
    if (ray.y < -0.381 || hit.a < 5.731) { return c; }
    for (int i = 8; i >= 0; i--) {
        float f = float(i);
        float dist = (7.711+3.071*f-eye.z)/ray.z;
        if (dist > hit.a) { continue; }
        vec3 p = eye+ray*dist;
        float y = p.y-0.151*f-0.071;
        if (y < -0.13) { continue; }
        float x = p.x-y*wind*(1.31+0.37*sin(f));
        float key = 0.719*cos(3.11*f);
        float cloud = bell((x-9.34-key)/(1.631+0.36*y))*bell((f-3.0)*0.861)*exp(-0.273*y);
        cloud += bell((x+3.61-key)/(1.137+0.331*y))*bell((f-5.76)*0.911)*exp(-0.179*y);
        cloud += 0.871*bell((x-2.731-key*2.1)/(1.331+0.231*y))*bell((f-4.137)*1.21)*exp(-0.541*y);
        cloud += 0.106*exp(-2.731*y);
        if (cloud < 0.001) { continue; }
        vec2 q = vec2(x*0.63+31.71*f,y*0.51);
        vec2 shift = vec2(0.41*sin(t+f),0.317*cos(t+f));
        float swirl = noise2(q+shift*0.631);
        q.x += 0.739*(swirl-0.561);
        float g = fbm(q+shift);
        float h = fbm(q*2.311+vec2(1.13*g)-shift*2.06);
        float a = smoothstep(0.434,0.951,g+0.63*h);
        float strength = smoothstep(0.0,0.391,y)*smoothstep(0.0,0.81,hit.a-dist);
        float alpha = sat(1.611*steam*cloud*a)*strength*smoothstep(0.001,0.029,cloud);
        vec3 fog = mix(vec3(0.441,0.339,0.491),vec3(2.916,0.874,0.451),sat(0.871-x*0.061-0.391*g));
        c = mix(c,fog*(0.437+0.831*h),alpha);
    }
    return c;
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float t = tau();
    float d = trace(eye,ray,0.41,93.0,true);
    vec3 c = vec3(0.0);
    if (d < 97.0) {
        vec3 p = eye+d*ray;
        vec4 a = field(p.xz);
        if (a.y > a.x) { c = thermal(p,ray,a,t,d); }
        else { c = stones(p,ray,a,t,d); }
        vec3 fog = vec3(0.271,0.167,0.236)+vec3(0.721,0.139,0.063)*bell((ray.x+0.51)*2.71);
        c = mix(c,fog,smoothstep(3.0,69.0,d)*0.671);
    } else { c = sky(ray,t); }
    c = fountain(eye,ray,vec4(c,d),t);
    c = vents(eye,ray,vec4(c,d),t);
    c += vec3(0.916,0.111,0.019)*bell(length(ray-sunDir())*11.31);
    vec2 q = ray.xy-sunDir().xy;
    float beams = bell((q.x-q.y*0.481)*197.61)+bell((q.x+q.y*0.343)*217.19);
    beams += 0.71*bell(q.x*179.71);
    c += vec3(0.941,0.179,0.047)*beams*exp(-33.1*length(q));
    return vec4(c,d);
}

void main() { fragColor = draw(v_texCoord); }

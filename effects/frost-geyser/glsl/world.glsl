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
uniform highp sampler2D peaksTex;
uniform highp sampler2D cornersTex;
uniform highp sampler2D blockTex;
uniform highp sampler2D mistTex;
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
    return vec3(3.16*(travel-0.5)+0.34*sin(2.0*t),1.285+0.721*altitude,1.49*(approach-0.5)+0.066);
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.67,1.56,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.36);
    p = turn(p,0.023*sin(t)-0.008*sin(t*3.0));
    vec2 yz = turn(vec2(p.y,0.974-0.19*tall),0.097+0.113*altitude+0.021*cos(2.0*t));
    vec2 xz = turn(vec2(p.x,yz.y),0.193*(travel-0.5)+0.044*sin(t)-0.261*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}



vec2 terrainUV(vec2 p) {
    float x = p.x-(5.0/6.0)*(min(p.x+9.152,0.0)+max(p.x-10.816,0.0));
    float z = p.y-(4.6/5.6)*max(p.y-13.312,0.0);
    return clamp(vec2(x,z)/0.026+vec2(608.0,64.0),vec2(0.0),vec2(1278.999,1022.999));
}
vec4 field(vec2 p) {
    vec2 q = terrainUV(p);
    ivec2 b = ivec2(floor(q));
    vec2 f = fract(q);
    vec4 lo = mix(texelFetch(basinTex,b,0),texelFetch(basinTex,b+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(basinTex,b+ivec2(0,1),0),texelFetch(basinTex,b+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

float surfaceHeight(vec2 p) {
    vec2 t = terrainUV(p);
    vec4 h = texelFetch(cornersTex,ivec2(t),0);
    vec2 f = fract(t);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

// Use the upper envelope for air and the bare mineral floor for refracted rays.
float trace(vec3 eye, vec3 rd, float start, float maxD, bool liquid) {
    float d = start;
    float dx = 1.0/max(abs(rd.x),0.000001);
    float dz = 1.0/max(rd.z,0.000001);
    float nearEdge = step(0.0,rd.x);
    float invXZ = 1.0/max(0.1,max(abs(rd.x),rd.z));
    float slope = min(0.0,rd.y)*invXZ;
    for (int i = 0; i < 384; i++) {
        vec3 p = eye+rd*d;
        if (d > maxD || p.y > 11.0 || p.z > 78.0 || p.x < -48.8 || p.x > 50.45) { break; }
        vec2 texel = terrainUV(p.xz);
        ivec2 cell = ivec2(texel*0.125);
        float high = 0.0;
        if (liquid) {
            vec4 cap = texelFetch(peaksTex,cell,0);
            float advance = 0.0;
            if (p.y+0.832*slope > cap.w) { advance = 0.832; }
            else if (p.y+0.416*slope > cap.z) { advance = 0.416; }
            else if (p.y+0.208*slope > cap.y) { advance = 0.208; }
            if (advance > 0.0) {
                d += advance*invXZ;
                continue;
            }
            high = cap.x;
        } else { high = texelFetch(blockTex,cell,0).y; }
        float mulX = 1.0+5.0*(step(p.x,-9.152)+step(10.816,p.x));
        float mulZ = 1.0+4.6*step(13.312,p.z);
        vec2 edgeF = fract(texel*0.125);
        float skip = 0.208*min(abs(nearEdge-edgeF.x)*dx*mulX,(1.0-edgeF.y)*dz*mulZ);
        if (p.y+skip*min(0.0,rd.y) > high) {
            d += skip+0.000008;
            continue;
        }
        vec2 a = fract(texel);
        float span = 0.026*min(abs(nearEdge-a.x)*dx*mulX,(1.0-a.y)*dz*mulZ);
        vec2 v = vec2(rd.x/mulX,rd.z/mulZ)/0.026;
        vec4 h = texelFetch(cornersTex,ivec2(texel),0);
        if (!liquid) {
            ivec2 vtx = ivec2(texel);
            h = vec4(texelFetch(basinTex,vtx,0).x,texelFetch(basinTex,vtx+ivec2(1,0),0).x,
                     texelFetch(basinTex,vtx+ivec2(0,1),0).x,texelFetch(basinTex,vtx+ivec2(1),0).x);
        }
        float twist = h.w-h.z-h.y+h.x;
        vec2 delta = vec2(h.y-h.x,h.z-h.x);
        float c = p.y-h.x-dot(a,delta)-twist*a.x*a.y;
        if (c <= 0.0) { return d; }
        float b = rd.y-dot(v,delta)-twist*(v.x*a.y+v.y*a.x);
        float discr = b*b+4.0*twist*v.x*v.y*c;
        if (discr >= 0.0) {
            float denom = sqrt(discr)-b;
            if (denom*span >= 2.0*c) { return d+2.0*c/max(0.0000001,denom); }
        }
        d += span+0.000008;
    }
    return 160.0;
}



vec3 sunDir() { return normalize(vec3(-0.566,0.019+0.071*sunrise,1.0)); }

vec3 sky(vec3 d, float t) {
    vec3 sun = sunDir();
    vec2 p = d.xy/max(0.15,d.z);
    vec2 q = p-sun.xy/sun.z;
    float radius = length(q);
    float h = max(0.0,d.y);
    vec3 skyHigh = vec3(0.029,0.043,0.113);
    vec3 skyLow = vec3(0.99,0.247,0.349)+vec3(1.44,0.34,0.063)*bell(2.21*q.x);
    vec3 col = mix(skyHigh,skyLow,exp(-12.4*h));
    float scatter = exp(-4.1*radius);
    vec2 flow = vec2(cos(t),sin(t));
    float night = sat(0.67*smoothstep(-0.62,0.1,p.x)+0.84*smoothstep(0.133,0.29,h));
    for (int i = 0; i < 3; i++) {
        float k = float(i);
        float stretch = 3.9-0.79*k;
        vec2 s = vec2(p.x*stretch,0.89/(h+0.091)+0.26*sq(p.x+0.17));
        s += vec2(13.7*k,8.6*k)+flow*(0.21+0.06*k);
        float curl = noise2(s*vec2(0.93,0.71)+0.19*flow);
        s.y += 0.69*curl;
        float ash = fbm(s*vec2(2.53,4.17)+vec2(0.69*curl));
        float shape = 0.31*curl+0.77*ash+0.12*noise2(s*vec2(3.4,17.71));
        float cover = smoothstep(0.473+0.031*k,0.661,shape);
        float limb = (1.0-smoothstep(0.51,0.79,shape))*smoothstep(0.29,0.44,shape);
        float light = (0.033+0.91*scatter)*(1.06-0.61*night);
        vec3 shade = mix(vec3(0.129,0.063,0.117),vec3(0.044,0.071,0.154),night);
        shade += vec3(1.91,0.243,0.132)*light*(0.71+0.55*ash);
        shade += vec3(5.31,0.94,0.14)*light*limb*exp(-6.19*abs(h-0.083));
        col = mix(col,shade,cover*0.77);
    }
    col += vec3(1.16,0.265,0.114)*exp(-17.9*radius);
    col += vec3(1.98,0.914,0.293)*bell(45.0*radius);
    col += vec3(91.0,74.0,31.0)*(1.0-smoothstep(0.0081,0.0108,radius));
    if (p.y > 0.12) { return col; }
    // Overlapping ridgelines have their own snow apron and sun exposure.
    for (int i = 0; i < 3; i++) {
        float k = float(i);
        float x = p.x*(16.4-1.51*k)+0.003*camera().x*k;
        float peak = fbm(vec2(x,0.621+5.41*k));
        float edge = 0.004+0.051*peak+0.027*bell(21.0*(p.x+0.711))-0.016*k;
        edge -= 0.021*bell(22.0*q.x);
        if (p.y > edge) { continue; }
        float windward = fbm(vec2(x*1.74,0.341+3.27*k))-0.41;
        vec2 coord = vec2(174.31*p.x+186.3*p.y*windward*2.7,77.71*p.y);
        coord.x += 1.81*noise2(p*63.9+vec2(4.0*k));
        float crag = fbm(coord+vec2(0.0,k));
        float snowLine = smoothstep(0.247,0.57,crag-1.51*(edge-p.y)+0.41*windward);
        vec3 snow = mix(vec3(0.036,0.025,0.072),vec3(0.349,0.282,0.592),snowLine);
        snow += vec3(0.92,0.263,0.147)*bell(179.0*(p.y-edge))*sat(0.26-1.4*windward);
        col = snow+vec3(0.72,0.21,0.127)*scatter*(1.0-0.33*k);
    }
    return col;
}

float surge(float t) {
    return 0.64+(0.317+0.149*sin(2.0*t+0.11))*eruption+0.117*sin(t*7.0)+0.046*cos(t*13.0);
}



vec3 stones(vec3 p, vec3 ray, vec4 prop, float t, float depth) {
    vec2 q = p.xz+vec2(0.396,-0.721)*p.y;
    float e = 0.018+0.003*depth;
    vec2 off = vec2(e,0.0);
    vec2 slopes = vec2(surfaceHeight(p.xz-off)-surfaceHeight(p.xz+off),surfaceHeight(p.xz-off.yx)-surfaceHeight(p.xz+off.yx));
    float grit = noise2(q*279.7);
    float flecks = noise2(q*68.71);
    float folds = fbm(q*9.34);
    float mineral = fbm(q*2.631);
    vec2 lump = vec2(grit+flecks-1.0,folds+0.571*grit-0.81);
    vec3 macroN = normalize(vec3(slopes.x,2.0*e,slopes.y));
    vec3 n = normalize(macroN+vec3(0.36*lump.x,0.47*(flecks-0.46),0.47*lump.y));
    vec3 sun = sunDir();
    float gold = sat(0.69*mineral+0.431*folds+0.27*flecks);
    float salt = smoothstep(0.397,0.573,0.671*folds+0.319*mineral+0.261*bell(3.0*prop.z)+0.086);
    float lava = smoothstep(0.13, 0.711, prop.w);
    if (prop.w > 1.041) {
        lava = 1.0 - smoothstep(0.62, 0.84, n.y + 0.22 * (mineral - 0.5));
    }
    salt *= min(1.0, 1.32 * frost) * (1.0 - lava);

    vec3 bed = mix(vec3(0.28, 0.14, 0.065), vec3(1.42, 0.72, 0.24), sq(gold) * 0.78);
    bed = mix(bed, vec3(1.52, 1.62, 1.82), salt);
    bed = mix(bed, vec3(0.055, 0.052, 0.082), lava);
    float rim = bell(prop.z * 4.21);

    if (prop.w > 1.041) {

        vec2 face = vec2(p.z * 0.85 + 0.14 * p.x, p.y * 0.92 + 0.08 * p.z);
        float s = fbm(face * vec2(1.45, 2.15));
        float horizJoint = 1.0 - smoothstep(0.03, 0.14, abs(fract(p.y * 0.85 + 0.35 * prop.w) - 0.5));
        float colSeam = sat(prop.z);
        float snowCap = smoothstep(0.66, 0.86, n.y + 0.18 * (s - 0.5)) * frost;
        float snowTalus = (1.0 - smoothstep(0.85, 2.95, p.y + 0.75 * s)) * smoothstep(0.32, 0.74, n.y + 0.25 * s) * frost;
        vec3 basaltDark = vec3(0.032, 0.036, 0.056) * (0.48 + 0.72 * s) * (1.0 - 0.62 * colSeam) * (1.0 - 0.32 * horizJoint);
        vec3 cliffSnow = vec3(1.38, 1.54, 1.88);
        bed = mix(basaltDark, cliffSnow, clamp(snowCap + snowTalus * 0.88, 0.0, 1.0));
        n = normalize(n + vec3(0.32 * (s - 0.5) - 0.28 * colSeam, 0.18 * horizJoint, 0.0));
    }
    if (prop.w < -0.061) {

        float h = noise2(p.xz * 61.51 + vec2(0.613 * mineral));
        float flute = 0.5 + 0.5 * sin((p.x * 11.0 + p.z * 7.0) + 4.2 * mineral);
        float wet = 1.0 - smoothstep(0.091, 0.81, prop.z);
        bed = mix(bed, vec3(1.62, 1.48, 1.24) * (0.52 + 0.72 * h + 0.28 * flute), wet * 0.86);
    }
    if (prop.w < 1.04) {
        bed = mix(bed, vec3(1.78, 1.66, 1.42), rim * 0.90);
    }

    if (prop.w < 0.96 && prop.z > -0.143 && prop.z < 0.45) {
        vec2 cell = turn(q * 63.71, 0.671);
        vec2 bump = fract(cell + vec2(1.316 * flecks, 0.891 * folds)) - vec2(0.5);
        float bead = bell(2.91 * length(bump));
        n = normalize(n + 1.85 * rim * bead * vec3(bump.x, 0.381, bump.y));
        bed += vec3(0.42, 0.48, 0.56) * bead * rim;
    }

    if (prop.w >= 0.09 && prop.w <= 1.0) {
        float needle = noise2(q * 118.0 + vec2(4.2 * folds));
        float cap = smoothstep(0.56, 0.88, 0.52 * n.y + 0.36 * folds + 0.42 * needle - 0.08 * prop.w);
        bed = mix(bed, vec3(1.48, 1.72, 2.08), cap * frost);
    }

    float shadow = 1.0;
    float m = 0.047;
    for (int i = 0; i < 8; i++) {
        vec3 v = p + sun * m;
        shadow = min(shadow, smoothstep(-0.061, 0.094, (v.y - surfaceHeight(v.xz) + 0.026) / m));
        m *= 1.961;
    }

    if (prop.w < 1.041 && prop.z > -0.101 && prop.z < 0.62) {
        float band = smoothstep(0.62, 0.86, mineral * 1.08 + 0.14 * folds) * (1.0 - smoothstep(0.18, 0.60, prop.z));
        bed = mix(bed, vec3(1.52, 0.62, 0.09), band * (1.0 - lava) * (1.0 - rim) * 0.72);
    }

    float mineralRim = 1.0-smoothstep(0.17,0.713,abs(prop.z));
    float chimney = 0.5+0.5*cos(56.7*p.x+1.71*sin(p.x*33.7)+0.96*p.z+1.17*folds);
    if (prop.w < -0.1) {
        float ribs = smoothstep(0.24,0.73,chimney);
        n = normalize(n+vec3(0.39*sin(p.x*56.7+1.71*sin(p.x*33.7)),0.14*grit,-0.09));
        bed *= mix(vec3(0.68,0.491,0.264),vec3(1.23,1.16,0.94),ribs);
    }
    if (prop.w >= 0.0 && prop.w < 1.02) {
        float wet = smoothstep(0.087,0.26,0.19-p.y+0.08*mineral);
        float iron = smoothstep(0.34,0.67,0.66*mineral+0.22*folds+0.18*grit);
        bed = mix(bed,vec3(0.861,0.391,0.097)*(0.37+grit),wet*iron*(1.0-lava)*0.68);
        float crown = sat(0.69*macroN.y+0.63*folds+0.31*grit-0.42);
        bed += vec3(0.74,0.92,1.01)*lava*frost*sq(crown);
    }
    if (prop.w < 1.0) {
        float bloom = smoothstep(0.15,0.74,0.71*mineral+0.51*grit+0.37*flecks);
        float rind = sat(1.0-abs(prop.z)*0.84);
        bed += vec3(0.89,0.85,0.78)*bloom*frost*(0.15+0.69*sq(rind))*(1.0-lava);
    }
    vec3 r = reflect(ray,n);
    float direct = sat(dot(n, sun)) * shadow;
    float wipe = (1.0 - salt) * (1.0 - smoothstep(0.017, 0.103, p.y));
    vec3 amb = vec3(0.24, 0.20, 0.31) * (0.29 + 0.63 * max(0.0,n.y));
    vec3 albedo = bed * (0.55 + 0.27 * folds + 0.44 * grit + 0.18 * flecks);
    vec3 col = (amb + vec3(2.55, 0.86, 0.32) * direct) * albedo;
    float spec = pow(sat(dot(r,sun)),83.0)*shadow*(1.0-0.986*step(1.041,prop.w));
    col += vec3(5.6, 2.45, 0.78) * spec * (0.16 + 0.92 * wipe + 0.28 * lava + 0.19 * grit);
    float fres = pow(1.0 - sat(dot(-ray, n)), 3.2);
    col += vec3(0.32, 0.28, 0.48) * fres * (0.20 + 0.85 * lava + wipe);
    float ice = smoothstep(0.76, 1.08, 0.52 * grit + 0.38 * flecks + 0.32 * folds);
    col += vec3(0.54, 0.60, 0.82) * ice * salt * sat(n.y) * sq(sq(0.72 + 0.30 * grit));
    if (prop.w < -0.1) {
        float filament = noise2(vec2(p.x*42.7,p.y*9.31+0.71*p.z)+vec2(0.071*sin(t),0.74*cos(t)));
        col *= 0.63+0.41*chimney;
        col += vec3(0.18,0.37,0.43)*mineralRim*sq(filament)*(1.0-chimney);
    } else if (prop.w < 1.041) {
        float channel = p.x+0.561*p.z+0.31*sin(p.z*1.47+0.59*folds);
        float wet = bell(channel*1.81)*sat(1.61-7.31*p.y)*(1.0-lava);
        col += vec3(1.23,0.43,0.091)*wet*smoothstep(2.11,4.17,p.z)*(0.37+1.23*grit)*sq(sat(1.16-abs(n.x)));
    }
    if (prop.w > 1.041) {
        float joint = fract(0.71*p.y+0.074*folds+0.37*prop.w);
        float fractured = 1.0-smoothstep(0.014,0.061,abs(joint-0.39));
        float crack = noise2(vec2(3.71*p.z+1.73*p.x,p.y*1.07));
        col *= (0.57+0.86*crack)*(1.0-0.59*fractured);
        col *= 0.39+0.41*sat(n.y)+0.25*grit;
        col += vec3(0.216,0.149,0.094)*sq(sat(-macroN.x))*(0.31+flecks)*fract(prop.w);
        col += vec3(0.74,0.81,0.94)*smoothstep(0.59,0.84,n.y+0.13*folds)*frost;
        col += vec3(0.31,0.34,0.44)*frost*fractured*sq(crack)*smoothstep(0.04,0.31,n.y);
    }
    return col;
}

// The displacement, slope and curvature share the same wave vectors.
// Curvature compresses the footprint of refracted sunlight on the bed.
vec2 ripple(vec2 p, float t) {
    vec2 a = vec2(5.614,15.611);
    vec2 b = vec2(-15.41,20.316);
    vec2 c = vec2(8.16,39.13);
    float u = dot(p,a)-2.0*t;
    float v = dot(p,b)+3.0*t;
    float w = dot(p,c)-5.0*t;
    return (0.00183*cos(u)*a+0.00123*cos(v)*b+0.00077*cos(w)*c)*ripples;
}
vec3 curvature(vec2 p, float t) {
    vec2 a = vec2(5.614,15.611);
    vec2 b = vec2(-15.41,20.316);
    vec2 c = vec2(8.16,39.13);
    vec3 h = -0.00183*sin(dot(p,a)-2.0*t)*vec3(a.x*a.x,a.y*a.y,a.x*a.y);
    h -= 0.00123*sin(dot(p,b)+3.0*t)*vec3(b.x*b.x,b.y*b.y,b.x*b.y);
    h -= 0.00077*sin(dot(p,c)-5.0*t)*vec3(c.x*c.x,c.y*c.y,c.x*c.y);
    return h*ripples;
}
float caustic(vec2 q, float depth, float t) {
    vec2 st = q+sunDir().xz*depth*1.08;
    float spread = depth*0.57;
    vec2 uv = st-spread*ripple(st,t);
    vec3 jac = curvature(uv,t)*spread;
    float area = abs((1.0+jac.x)*(1.0+jac.y)-jac.z*jac.z);
    return min(4.71,1.0/(0.129+area))*exp(-0.34*depth);
}
vec3 thermal(vec3 p, vec3 ray, vec4 prop, float t, float d) {
    vec2 st = p.xz*vec2(3.491,5.93);
    vec2 shift = vec2(0.91*cos(t),0.713*sin(t));
    float k = noise2(st+shift);
    float b = noise2(st*1.71-shift);
    float f = noise2(st*4.93+shift*1.791);
    float a = noise2(st+vec2(3.71*k)+shift*1.361);
    float intensity = 0.018+0.054*ripples;
    vec2 gradient = ripple(p.xz,t);
    vec3 n = normalize(vec3((k+0.71*f-0.837)*intensity-gradient.x,1.0,(a+0.39*b-0.717)*intensity-gradient.y));
    vec3 r = reflect(ray,n);
    vec3 bent = refract(ray,n,0.75);
    float z = min(4.61,trace(p,bent,0.01,4.631,false));
    vec3 floorP = p+bent*z;
    vec4 raw = field(floorP.xz);
    vec2 q = floorP.xz;
    float rock = noise2(q*13.715);
    float cracks = noise2(q*53.107);
    float slope = (raw.x-field(q+vec2(0.056,-0.06)).x)*11.71;
    vec3 sub = mix(vec3(0.639,0.237,0.061),vec3(0.191,0.176,0.086),rock);
    sub *= (0.41+0.891*cracks)*clamp(0.81-slope,0.143,1.31);
    sub *= 0.371+0.711*rock+0.34*noise2(q*131.73);

    float sunlight = caustic(floorP.xz,max(0.0,p.y-floorP.y),t);
    sub *= vec3(1.68,2.06,1.67)*(0.38+1.11*sunlight);

    vec3 shallowPool = vec3(0.004,0.56,0.744) * (0.42 + clarity);
    vec3 deepPool = vec3(0.001,0.23,0.421) * (0.38 + clarity);
    vec3 pool = mix(shallowPool, deepPool, smoothstep(0.45, 2.35, z));
    vec3 color = mix(pool, sub, exp(-z * vec3(1.92,0.79,0.72)));
    color *= exp(-z * 0.34);
    color += vec3(0.002,0.027,0.056);
    float fres = 0.14+0.66 * pow(1.0 - sat(-dot(ray, n)), 3.2);

    vec3 bounced = mix(vec3(0.18, 0.24, 0.44), vec3(4.11,0.841,0.27), bell(4.4*(r.x+0.21)));
    bounced += vec3(1.34,0.53,0.24) * bell(6.0 * length(r.xy - sunDir().xy));
    float wall = smoothstep(0.18, 0.54, r.x);
    bounced *= (1.0 - 0.64 * wall);
    vec3 vent = vec3(9.071, 0.441, 16.411);
    vec2 jet = p.xy + (vent.z - p.z) * r.xy / max(0.141, r.z) - vent.xy;
    float shine = bell(jet.x * 1.48) * (1.0 - smoothstep(0.1, 1.0, jet.y / ((1.64 + 3.71 * eruption) * surge(t))));
    bounced += vec3(1.21,0.82,0.69) * shine;
    float sunGlint = pow(sat(dot(r, sunDir())), 120.0);
    float flash = bell((r.x + 0.54) * 5.8) * bell(5.2 * (r.y - 0.14));
    bounced += vec3(0.67,0.24,0.11) * flash;
    float haze = exp(-1.171 * abs(p.x - 9.3)) * bell((p.z - 12.1) * 0.21);
    bounced *= 0.49+0.51*smoothstep(0.71,3.21,-prop.z);
    return mix(color,bounced,fres) + vec3(3.17,0.81,0.219) * sunGlint + vec3(0.62, 0.48, 0.52) * haze;
}


// Ballistic arcs are evaluated at the current loop phase. For each
// stream, invert height to locate nearby drops on both sides of its apex.
vec3 drops(vec3 eye, vec3 ray, float depth, float height, float t) {
    vec3 root = vec3(9.071,0.487,16.411);
    vec3 w = root-eye;
    float along = w.z/ray.z;
    vec2 delta = eye.xy+ray.xy*along-root.xy;
    if (along > depth+2.86 || abs(delta.x) > 3.05 || delta.y < -0.37 || delta.y > 1.27*height+0.62) { return vec3(0.0); }
    vec3 glow = vec3(0.0);
    float px = max(0.0081,along/resolution.y);
    for (int i = 0; i < 27; i++) {
        float k = float(i);
        float u = hashCell(vec2(k,23.0));
        float seed = hashCell(vec2(k,133.0));
        float angle = k*2.39996+0.18*sin(t*2.0+k);
        vec2 axis = vec2(cos(angle),sin(angle));
        float h = height*(0.16+0.97*sq(u));
        float spread = (0.52+0.8*seed)*(1.51-0.51*u);
        vec2 reach = spread*axis+vec2(0.61*wind,0.12);
        float y = delta.y+0.49*reach.y*ray.y/ray.z;
        float edge = 1.0-y/max(0.12,h);
        if (edge < -0.119 || edge > 1.18) { continue; }
        float f = 2.0*fract(time)+seed;
        for (int j = 0; j < 2; j++) {
            float v = 0.5+(float(j)-0.5)*sqrt(max(0.0,edge));
            float index = round((v-f)*57.0);
            float a = f+index/57.0;
            if (a < 0.0 || a > 1.0) { continue; }
            float id = index-57.0*floor(index/57.0);
            vec2 r = vec2(hashCell(vec2(id,k)),hashCell(vec2(k,id+75.0)))-vec2(0.5);
            vec2 horizontal = reach*a+vec2(0.086*wind*a*a,0.0)+r*(0.053+0.39*a);
            vec3 center = w+vec3(horizontal.x,4.0*h*a*(1.0-a),horizontal.y);
            float d = dot(ray,center);
            if (d > depth) { continue; }
            vec3 perp = center-d*ray;
            float radius = 0.007+0.008*(r.x+0.5);
            float weight = exp(-dot(perp,perp)/(sq(radius)+0.44*sq(px)));
            weight *= smoothstep(0.0,0.12,a)*(1.0-smoothstep(0.74,1.0,a));
            glow += vec3(3.51,2.71,1.91)*weight*sat(radius/px);
        }
    }
    return glow;
}
vec3 fountain(vec3 eye, vec3 ray, vec4 hit, float t) {
    vec3 c = hit.rgb;
    float dist = (16.411-eye.z)/ray.z;
    if (dist > hit.a+1.431) { return c; }
    vec2 p = eye.xy+dist*ray.xy-vec2(9.071,0.431);
    float h = (1.64+3.71*eruption)*surge(t);
    c += drops(eye,ray,hit.a,h,t);
    if (p.y < -0.11 || p.y > h+1.91 || abs(p.x) > 2.531) { return c; }
    for (int i = 0; i < 5; i++) {
        float f = float(i);
        float seed = hashCell(vec2(f,11.0));
        float z = dist+(0.617-0.271*f)/ray.z;
        if (z > hit.a) { continue; }
        vec2 q = eye.xy+z*ray.xy-vec2(9.071,0.431);
        float u = q.y/max(h,0.27);
        float jet = 1.0-0.037*sq(f-2.0)-0.157*seed;
        float center = 0.196*(f-2.0)*(1.47-u)+0.193*wind*u*u;
        center += 0.103*sin(q.y*3.177-4.0*t+f);
        float width = 0.16+0.264*exp(-q.y*1.117);
        vec2 uv = vec2((q.x-center)*5.641+f*47.11,q.y);
        float a = fbm(uv*2.711+vec2(0.47*cos(t*5.0+f),1.317*sin(t*3.0)));
        float b = noise2(q*69.741+vec2(7.89*f+3.01*sin(t),3.611*cos(4.0*t)));
        float edge = u-jet;
        float spray = 1.0-smoothstep(-0.96,0.34,(abs(q.x-center)-width)/width+edge*0.337+(a-0.5)*1.93);
        spray *= 1.0-smoothstep(-0.117,0.147,edge+0.269*(a-0.5));
        float sparkle = smoothstep(0.711,0.941,b)*bell((q.x-center)*1.891)*bell(edge*2.831);
        vec3 lit = mix(vec3(0.201,0.241,0.441),vec3(1.83,1.36,1.31),sat(0.34+1.34*(center-q.x)));
        c = mix(c,lit*(0.22+0.93*a+0.61*b),sat(spray*0.911));
        c += vec3(1.39,0.91,0.67)*sparkle*(1.0-smoothstep(h+1.23,h+1.81,p.y));
    }
    float top = max(0.09,h);
    float u = p.y/top;
    float center = 0.217*wind*u*u+0.057*sin(7.41*p.y-5.0*t);
    float grains = fbm(p*vec2(17.31,3.41)+vec2(0.314*sin(4.0*t),1.83*cos(t*5.0)));
    float envelope = abs(p.x-center)+(grains-0.53)*0.23;
    float mass = (1.0-smoothstep(0.081,0.31+0.24*exp(-2.47*max(0.0,p.y)),envelope))*(1.0-smoothstep(0.56,1.02,u));
    vec3 light = mix(vec3(0.31,0.36,0.59),vec3(1.82,1.81,2.04),sat(0.97*grains+0.241-1.7*p.x));
    return mix(c,light*(0.58+0.91*grains),mass*smoothstep(0.0,0.28,hit.a-dist+0.22));
}


vec2 vapor(vec3 p) {
    vec3 q = (p-vec3(-12.0,-0.58,7.0))/vec3(0.2,0.145,0.5);
    if (q.x <= 0.0 || q.x >= 159.0 || q.y <= 0.0 || q.y >= 63.0 || q.z <= 0.0 || q.z >= 47.0) { return vec2(0.0); }
    int z = int(q.z);
    ivec2 base = ivec2(q.xy)+ivec2(160*(z%8),64*(z/8));
    vec3 f = fract(q);
    vec4 a = mix(texelFetch(mistTex,base,0),texelFetch(mistTex,base+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(mistTex,base+ivec2(0,1),0),texelFetch(mistTex,base+ivec2(1,1),0),f.x);
    vec4 c = mix(a,b,f.y);
    return mix(c.xy,c.zw,f.z);
}
vec3 vents(vec3 eye, vec3 ray, vec4 hit, float t, float jitter) {
    float begin = (7.0-eye.z)/ray.z;
    float stop = min(hit.a,(30.5-eye.z)/ray.z);
    if (stop <= begin || ray.y < -0.453) { return hit.rgb; }
    float stride = (stop-begin)/24.0;
    float throughput = 1.0;
    vec3 col = vec3(0.0);
    vec3 cold = vec3(0.181,0.137,0.291);
    vec3 warm = vec3(3.24,1.03,0.63);
    for (int i = 0; i < 24; i++) {
        vec3 p = eye+(begin+(float(i)+0.28+0.44*jitter)*stride)*ray;
        vec2 density = vapor(p);
        if (density.x <= 0.001) { continue; }
        float alpha = 1.0-exp(-1.49*steam*density.x*stride);
        float lit = sat(density.y/density.x);
        float edge = noise2(p.xy*5.21+p.zy*0.83+vec2(0.56*cos(t),0.41*sin(t)));
        col += mix(cold,warm,sq(lit)*mix(1.0,0.51,smoothstep(5.71,11.49,p.x)))*(0.69+0.58*edge)*alpha*throughput;
        throughput *= 1.0-alpha;
    }
    return col+throughput*hit.rgb;
}

// Once the bed is known, intersect a small neighborhood of anchored
// rime sprays. The film footprint widens the finest tips continuously.
vec4 crystals(vec3 eye, vec3 ray, vec4 hit) {
    if (hit.a > 7.4 || frost < 0.001) { return hit; }
    vec3 p = eye+ray*hit.a;
    vec4 rock = field(p.xz);
    if (rock.y > rock.x+0.047 || (rock.w < 0.031 && abs(rock.z) > 0.57)) { return hit; }
    float pitch = 0.068;
    vec2 center = floor(p.xz/pitch);
    float closest = hit.a;
    vec3 color = hit.rgb;
    float pixel = max(0.00041,hit.a/resolution.y);
    float reach = (1.0-smoothstep(5.0,7.4,hit.a))*frost;
    for (int i = 0; i < 9; i++) {
        vec2 id = center+vec2(float(i%3),float(i/3))-vec2(1.0);
        float seed = hashCell(id);
        float form = hashCell(id+vec2(93.0,11.0));
        vec2 a = (id+vec2(0.21)+vec2(seed,form)*0.58)*pitch;
        vec4 base = field(a);
        if (base.y > base.x || (base.w < 0.097 && abs(base.z) > 0.253)) { continue; }
        float size = (0.039+0.051*seed)*frost*(0.52+0.48*smoothstep(0.08,0.67,base.w));
        vec3 origin = vec3(a.x,base.x-0.012,a.y);
        vec3 w = origin-eye;
        vec3 to = w-ray*dot(w,ray);
        if (dot(to,to) > sq(size+0.014)) { continue; }
        vec2 radial = vec2(cos(form*6.283),sin(form*6.283));
        float fade = 1.0-smoothstep(0.058,0.089,length(a-p.xz));
        for (int j = 0; j < 7; j++) {
            float k = float(j);
            radial = vec2(-0.73737*radial.x+0.67549*radial.y,-0.67549*radial.x-0.73737*radial.y);
            float spread = 0.27+0.117*k;
            vec3 axis = normalize(vec3(radial.x*spread,1.0-0.064*k,radial.y*spread));
            float len = size*(1.0-0.073*k);
            vec3 dir = axis-ray*dot(ray,axis);
            float s = clamp(-dot(to,dir)/max(dot(dir,dir),0.00001),0.0,len);
            float z = dot(w+axis*s,ray);
            if (z >= closest || z <= 0.01) { continue; }
            float width = (0.0014+0.0044*sq(1.0-s/len))*frost;
            float d = length(to+s*dir);
            float cover = sat(0.5+(width-d)/pixel)*sat(2.0*width/pixel);
            if (cover < 0.015) { continue; }
            vec3 needle = mix(vec3(0.21,0.183,0.32),vec3(1.32,1.66,2.37),sat(s/len));
            needle += vec3(2.31,1.06,0.362)*sq(sat(0.27+dot(axis,sunDir())));
            float alpha = cover*reach*fade*(0.44+0.553*form);
            if (alpha > 0.5) { closest = z; }
            color = mix(color,needle,alpha);
        }
    }
    return vec4(color,closest);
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
        c = mix(c,fog,smoothstep(3.0,69.0,d)*0.417);
    } else { c = sky(ray,t); }
    vec4 rime = crystals(eye,ray,vec4(c,d));
    d = rime.a;
    c = rime.rgb;
    c = fountain(eye,ray,vec4(c,d),t);
    c = vents(eye,ray,vec4(c,d),t,hashCell(floor(uv*resolution)));
    c += vec3(0.74,0.123,0.043)*bell(length(ray-sunDir())*11.31);
    vec2 q = ray.xy-sunDir().xy;
    float beams = 0.0;
    vec2 axis = turn(q,-0.044);
    for (int i = 0; i < 6; i++) {
        beams += bell(axis.y/(0.00071+0.013*abs(axis.x)))*exp(-36.0*abs(axis.x));
        axis = vec2(0.8660254*axis.x-0.5*axis.y,0.5*axis.x+0.8660254*axis.y);
    }
    c += vec3(1.83,0.67,0.123)*beams;
    return vec4(c,d);
}

void main() { fragColor = draw(v_texCoord); }

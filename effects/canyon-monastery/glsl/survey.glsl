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
uniform float erosion;
uniform float lamps;
uniform float sunlight;
uniform float haze;
uniform float motes;
uniform float focus;
uniform highp sampler2D mesaTex;
uniform highp sampler2D pathTex;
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
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    float z = 3.931*approach-2.661;
    return vec3(-1.691+0.601*(travel-0.5)-0.307*z+0.131*sin(2.0*t),1.871+0.741*altitude+0.056*sin(8.0*t),z);
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.67,1.49,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.241);
    p = turn(p,0.019*sin(2.0*t)-0.016*cos(t));
    vec2 yz = turn(vec2(p.y,1.029-0.347*tall),0.011+0.061*(0.5-altitude)+0.026*cos(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.202-0.098*(travel-0.5)-0.154*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 keyLight() { return normalize(vec3(-1.131,0.417,1.0)); }
float faceX(float z) { return 3.917-0.307*z; }
float lip(float z) {
    return -4.421+0.594*sin(0.841*z+0.33)+0.151*sin(1.78*z)+0.49*smoothstep(5.7,8.7,z);
}
float meander(float z) {
    return -12.97-0.494*z+3.831*sin(z*0.251+0.781)+1.13*sin(0.413*z)+1.317*sin(0.586*z);
}
float bench(float z) {
    return -3.01*smoothstep(14.71,18.41,z)-4.33*smoothstep(17.13,34.71,z)-3.69*smoothstep(34.71,41.19,z)-3.14*smoothstep(41.19,60.0,z);
}

vec4 strata(vec2 p) {
    vec2 q = vec2(log((21.0+p.x)/16.0)/0.00290,(p.y+20.0)/0.086667)-vec2(0.5);
    q = clamp(q,vec2(0.0),vec2(846.99,510.99));
    ivec2 i = ivec2(floor(q));
    vec2 f = fract(q);
    vec4 a = mix(texelFetch(mesaTex,i,0),texelFetch(mesaTex,i+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(mesaTex,i+ivec2(0,1),0),texelFetch(mesaTex,i+ivec2(1),0),f.x);
    return mix(a,b,f.y);
}
float box(vec3 p, vec3 w) {
    vec3 q = abs(p)-w;
    return length(max(q,vec3(0.0)))+min(0.0,max(q.x,max(q.y,q.z)));
}
float wrap(float x, float span) {
    return (fract(x/span+0.5)-0.5)*span;
}

vec4 trailAt(vec2 p) {
    vec2 q = (p+vec2(6.0,0.521))*vec2(73.0,61.0)-vec2(0.5);
    float over = min(q.x,0.0)/73.0;
    q = clamp(q,vec2(0.0),vec2(510.99,830.99));
    ivec2 i = ivec2(floor(q));
    vec2 f = fract(q);
    vec4 a = mix(texelFetch(pathTex,i,0),texelFetch(pathTex,i+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(pathTex,i+ivec2(0,1),0),texelFetch(pathTex,i+ivec2(1),0),f.x);
    return mix(a,b,f.y)+vec4(0.0,over,0.0,0.0);
}
vec4 bay(float x, float y, float z) {
    vec4 b = vec4(0.0,0.917,4.877,2.507);
    if (z>14.81) {
        b = vec4(-3.131,0.271,3.13,2.143);
        if (y>4.212) { b = vec4(-2.411,4.961,5.041,2.411); }
        if (y< -1.817) { b = vec4(-4.131,-6.831,3.571,2.49); }
    }
    if (z>36.41) {
        b = vec4(-7.64,2.013,3.373,2.013);
        if (y<0.731) { b = vec4(-8.571,-4.911,3.731,2.571); }
    }
    if (z>14.81 && z<=36.41) { b.x += -0.717-0.197*(z-17.63); }
    if (z>36.41) { b.x += -4.241-0.181*(z-39.431); }
    return b;
}
vec2 hall(float z) {
    if (z<14.81) { return vec2(6.11,13.63); }
    if (z<36.41) { return vec2(17.63,33.161); }
    return vec2(39.431,54.721);
}
vec3 sdf(vec3 p) {
    float x = p.x-faceX(p.z);
    vec4 r = strata(p.zy);
    float west = p.x-r.x;
    float bed = p.y+13.03;
    float rock = min(west,bed);
    float mat = 1.0;
    if (bed<west) { mat = 2.0; }
    float east = r.y-p.x;
    float key = 0.0;
    if (p.z<14.81) {
        float frame = max(5.813-p.z,max(-p.y-0.39,p.y-6.37));
        east = max(east,min(-frame,0.61-x));
        if (x<0.77 && p.z<12.97 && x> -9.91) {
            vec4 path = trailAt(vec2(x,p.z));
            float ledge = max(-path.y,p.z-12.411);
            float trail = max(ledge,p.y-path.x);
            float base = max(max(ledge-0.31+0.111*p.y+0.146*(r.w-1.71),p.y-path.x+0.131),p.z-12.714);
            if (base<rock) { rock = base; mat = 1.125; }
            if (trail<rock) { rock = trail; mat = 3.0; key = path.z; }
        }
    }
    if (p.z<5.03 || p.z>56.0 || p.y< -9.41 || p.y>11.041 || x< -19.11) {
        if (p.z<5.03) { east = min(east,5.43-p.z); }
        if (east<rock) { return vec3(east,1.0,0.0); }
        return vec3(rock,mat,key);
    }
    vec4 b = bay(x,p.y,p.z);
    vec2 rn = hall(p.z);
    float rim = max(rn.x-p.z,p.z-rn.y);
    vec3 q = vec3(x-b.x,p.y-b.y,wrap(p.z-rn.x-0.391,b.w));
    float lid = abs(q.y - 0.5 * b.z) - 0.5 * b.z;
    float broad = max(rim - 0.617, lid - 0.591);
    east = min(east, max(broad, -q.x + 0.24));
    east = max(east, min(-broad, -q.x + 0.24));
    float cut = max(rim, max(lid, q.x - 4.75));
    east = max(east, -cut);
    float gap = abs(q.z) - 0.5 * b.w;
    float portal = length(vec2(gap, max(q.y - 1.517, 0.0))) - 0.72;
    float niche = max(portal, max(q.x - 6.65, max(-q.y, rim)));
    east = max(east, -niche);
    // Let the stone under each gallery spread back into the cliff.
    float dropY = max(0.0, -(q.y + 0.24));
    float talus = smoothstep(0.0,1.541,dropY);
    float toe = 0.44 - dropY * 0.78 + 0.241*talus*(r.w-1.53);
    float corbelSlope = -q.x - toe;
    float corbel = max(rim - 0.58 + dropY*0.21, max(corbelSlope, max(q.y + 0.04, -q.y - 2.45)));
    east = min(east, corbel);
    if (east < rock) { rock = east; mat = 1.0; }
    rock = min(rock, max(0.761, max(-q.x - 0.691, broad)));
    if (broad > 0.641 || q.x < -1.91) { return vec3(rock, mat, key); }
    float cornice = abs(q.y - b.z - 0.201);
    float entab = max(rim - 0.311, max(-q.x - 0.44 - 0.14 * smoothstep(0.257, 0.323, cornice), cornice - 0.33));
    float apron = max(rim - 0.56, max(-q.x - 0.46, abs(q.y + 0.22) - 0.24));
    float shelf = min(apron, entab);
    if (shelf < rock) { rock = shelf; mat = 4.0; key = 0.0; }
    if (q.x > 3.25 && rim < 0.0) {
        float carved = max(max(abs(portal - 0.087) - 0.079, abs(q.x - 4.68) - 0.14), -q.y);
        if (carved < rock) { rock = carved; mat = 4.0; }
    }
    // The wide carving and lintel are resolved above. Bound the
    // column, basin, and lantern together before carving the capital.
    float outer = max(rim,max(-q.x-0.713,q.x-1.011));
    if (outer>=rock) { return vec3(rock,mat,key); }
    float capital = min(q.y,b.z-0.941-q.y);
    float radius = 0.229+0.063*sq(1.0-q.y/b.z);
    radius += 0.141*(1.0-smoothstep(0.114,0.42,capital));
    radius += 0.081*bell(25.71*(capital-0.339))+0.044*bell(36.31*(capital-0.467));
    float petal = 0.0;
    if (capital<0.891) {
        vec2 rot = q.xz/max(0.001,length(q.xz));
        for (int i = 0; i<4; i++) {
            rot = vec2(sq(rot.x)-sq(rot.y),2.0*rot.x*rot.y);
        }
        float leaf = 0.5+0.5*rot.x;
        float foliage = smoothstep(0.131,0.357,capital)*(1.0-smoothstep(0.51,0.791,capital+0.079*leaf));
        float bud = bell((capital-0.614+0.097*leaf)*26.71);
        petal = foliage*(0.019+0.033*leaf)+0.023*bud;
    }
    float col = length(q.xz)-radius-petal;
    float foot = box(q-vec3(0.0,0.09,0.0),vec3(0.434,0.124,0.434))-0.021;
    float head = box(q-vec3(0.0,b.z-1.021,0.0),vec3(0.441,0.103,0.441))-0.029;
    float pillar = min(min(foot,head),max(col,-capital));
    float v = q.y-b.z+1.19;
    float barrel = length(vec2(gap,max(v,0.0)));
    float arch = max(abs(q.x)-0.341,max(-v-0.041,0.391*b.w-barrel));
    arch = max(arch,q.y-b.z);
    float trim = max(abs(q.x)-0.421,max(abs(barrel-0.421*b.w)-0.047,-v));
    float shell = max(rim,min(pillar,min(arch,trim)));
    if (shell<rock) { mat = 4.0; rock = shell; key = capital; }
    vec3 lamp = vec3(q.x-0.817,q.y-b.z+1.831,gap);
    float pot = length(lamp*vec3(1.0,1.421,1.0))-0.184;
    float thread = max(length(lamp.xz)-0.017,abs(lamp.y-0.951)-0.931);
    float fire = max(rim,min(pot,thread));
    if (fire<rock) { rock = fire; mat = 5.0; key = lamp.y; }
    // Raised votive basins at the entry to each excavated bay.
    vec2 bowl = vec2(q.x-0.431,gap+0.291);
    float basin = max(rim,max(length(bowl)-0.241-0.031*cos(q.y*37.0),abs(q.y-0.137)-0.149));
    if (basin<rock) { rock = basin; mat = 4.0; key = 0.0; }
    float wick = max(rim,length(vec3(bowl.x,0.64*(q.y-0.361),bowl.y))-0.087);
    if (wick<rock) { rock = wick; mat = 6.0; key = q.y-0.361; }
    return vec3(rock,mat,key);
}

// The cliffs are height fields in ZY. When the sight line leaves the
// galleries, switch to bracketing and refining the bank intersection.
// A lower bound on advance avoids pinning the ray to a grazing ridge.
vec2 valley(vec3 p) {
    vec2 limits = strata(p.zy).xy;
    float r = p.y+13.03;
    float side = min(p.x-limits.x,limits.y-p.x);
    if (r < side) { return vec2(r,2.0); }
    return vec2(side,1.0);
}
vec4 hitWorld(vec3 eye, vec3 ray) {
    if (ray.x+ray.z*0.307 < -0.391 || (ray.x+ray.z*0.307 < -0.251 && ray.y>0.091)) {
        float z = 5.31;
        float pre = z;
        for (int k = 0; k < 103; k++) {
            vec3 u = eye+ray*z;
            if (u.z > 149.0 || u.y > 31.91) { return vec4(230.0,0.0,0.0,0.0); }
            vec2 s = valley(u);
            if (s.x < 0.0) {
                for (int j = 0; j < 6; j++) {
                    float mid = 0.5*(pre+z);
                    if (valley(eye+ray*mid).x < 0.0) { z = mid; } else { pre = mid; }
                }
                return vec4(z,valley(eye+ray*z).y,0.0,float(k));
            }
            pre = z;
            z += clamp(s.x*0.89,0.19+0.0117*z,1.77+0.039*z);
        }
        return vec4(230.0,0.0,0.0,0.0);
    }
    float d = 1.817;
    if (ray.y> -0.06) { d = max(4.019,(5.21-eye.z)/max(0.1,ray.z)); }
    float lo = d;
    for (int i = 0; i < 94; i++) {
        vec3 p = eye+d*ray;
        if (p.y > 31.91 || p.z > 149.0) { break; }
        if (p.z<12.13 && p.x-faceX(p.z)< -1.19) {
            vec4 path = trailAt(vec2(p.x-faceX(p.z),p.z));
            float gap = max(-path.y-0.89,p.y-path.x);
            float span = min(gap,min(12.61-p.z,faceX(p.z)-p.x-0.87));
            if (span>0.023) {
                lo = d;
                d += max(0.031,0.901*span);
                continue;
            }
        }
        bool gorge = p.x-faceX(p.z) < -17.71 || p.z > 55.71 || p.y > 12.1;
        vec3 h = vec3(0.0);
        if (gorge) { h = vec3(valley(p),0.0); }
        else { h = sdf(p); }
        if (h.x < 0.0019+0.000221*d) {
            float hi = d;
            if (gorge || h.x < -0.0021) {
                for (int j = 0; j < 4; j++) {
                    float mid = 0.5*(lo+hi);
                    if (sdf(eye+ray*mid).x < 0.0019+0.000221*mid) { hi = mid; } else { lo = mid; }
                }
                h = sdf(eye+ray*hi);
            }
            return vec4(hi,h.yz,float(i));
        }
        lo = d;
        float stepLength = max(0.0091+d*0.00193,h.x*0.78);
        if (p.z < 3.41 && p.y > 1.317) {
            float reach = 3.51-p.z;
            if (ray.y < -0.001) { reach = min(reach,(p.y-1.211)/(-ray.y)); }
            stepLength = max(stepLength,reach*0.93);
        }
        if (gorge) { stepLength = clamp(0.61*h.x,0.149+0.011*d,1.457+0.027*d); }
        d += stepLength;
    }
    return vec4(230.0,0.0,0.0,0.0);
}



vec4 draw(vec2 uv) {
    return hitWorld(camera(),viewRay(uv));
}

void main() { fragColor = draw(v_texCoord); }

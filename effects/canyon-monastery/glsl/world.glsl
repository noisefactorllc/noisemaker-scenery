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
uniform highp sampler2D sunTex;
uniform highp sampler2D hitTex;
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
vec4 sundial(vec2 p) {
    vec2 q = vec2(log((21.0+p.x)/16.0)/0.0064,(p.y+20.0)/0.194666667)-vec2(0.5);
    q = clamp(q,vec2(0.0),vec2(382.99,226.99));
    ivec2 i = ivec2(floor(q));
    vec2 f = fract(q);
    vec4 a = mix(texelFetch(sunTex,i,0),texelFetch(sunTex,i+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(sunTex,i+ivec2(0,1),0),texelFetch(sunTex,i+ivec2(1),0),f.x);
    return mix(a,b,f.y);
}

float litAt(vec3 p, float width) {
    vec2 bounds = sundial(p.zy).xy;
    return 0.67*smoothstep(-width,width,p.x-bounds.x)+0.33*smoothstep(-width,width,p.x-bounds.y);
}

vec3 sky(vec3 d, float t) {
    vec2 s = d.xy/max(0.063,d.z);
    float g = fbm(s*vec2(2.141,7.31)+vec2(0.071*sin(t),0.061*cos(t)));
    float n = fbm(s*14.671+vec2(0.97*g));
    float sun = length(d-keyLight());
    vec3 c = mix(vec3(0.913,0.461,0.287),vec3(0.167,0.161,0.25),smoothstep(0.09,0.49,d.y));
    c *= 0.3+0.631*g+0.371*n;
    c += vec3(0.817,0.347,0.131)*smoothstep(0.551,0.78,0.61*g+0.39*n);
    c += vec3(0.381,0.261,0.091)*exp(-2.271*sun);
    c += vec3(2.11,0.91,0.391)*exp(-7.611*sun);
    c += vec3(43.7,35.7,21.71)*bell(sun*97.7);
    vec2 sheet = d.xz/max(d.y,0.061);
    vec2 q = sheet*1.871+vec2(0.137*sin(t),0.144*cos(t));
    float cumulus = fbm(q+0.91*vec2(g,n));
    float puff = fbm(q*3.41+vec2(1.731*cumulus));
    float mass = smoothstep(0.313,0.701,cumulus*0.711+puff*0.291);
    float cover = mass*(1.0-bell(23.41*sun));
    vec3 under = mix(vec3(0.076,0.039,0.091),vec3(0.449,0.237,0.193),sat(2.17*puff-0.213));
    float rim = bell((mass-0.247)*5.11);
    c = mix(c,under,0.911*cover);
    c += vec3(3.21,1.071,0.223)*rim*exp(-6.93*sun)*(0.56+0.79*puff);
    float az = s.x+0.031*sin(s.x*37.0);
    for (int ridge = 0; ridge < 4; ridge++) {
        float f = float(ridge);
        float terrace = fbm(vec2(az*4.7,11.0+9.717*f));
        float peak = 0.091+0.046*terrace-0.079*f+floor(terrace*6.0)*0.009+terrace*0.073+0.031*abs(s.x);
        float veil = smoothstep(peak-0.002,peak+0.001,s.y);
        vec3 rock = vec3(0.641,0.317,0.237)*(1.0-0.209*f);
        c = mix(rock*(0.71+0.24*noise2(s*71.7)),c,veil);
    }
    return c;
}

vec3 normalAt(vec3 p, float e) {
    vec3 a = vec3(e,-e,-e);
    vec3 b = a.yxy;
    vec3 c = a.yyx;
    vec3 v = vec3(e);
    vec3 n = a*sdf(p+a).x+b*sdf(p+b).x+c*sdf(p+c).x+v*sdf(p+v).x;
    return n/max(0.00001,length(n));
}
float shadow(vec3 p, vec3 n, float dist) {
    vec3 l = keyLight();
    float d = 0.157;
    float sh = 1.0;
    for (int i = 0; i<6; i++) {
        vec3 v = p+l*d+n*(0.041+0.00041*dist);
        float x = v.x-faceX(v.z);
        float h = 2.0;
        if (v.z<12.37 && x< -1.031) {
            vec4 path = trailAt(vec2(x,v.z));
            h = max(v.y-path.x,-path.y);
        } else if (v.z<55.51 && v.y> -7.01 && v.y<10.97 && x> -17.33) {
            h = sdf(v).x;
        } else {
            h = strata(v.zy).y-v.x;
        }
        sh = min(sh,11.71*h/d);
        if (sh<0.001 || d>10.3) { break; }
        d += clamp(h,0.057,2.41);
    }
    return sat(sh);
}
vec3 river(vec3 p, vec3 ray, float t) {
    vec2 q = p.xz*vec2(1.73,3.71);
    vec2 ripple = vec2(cos(t),sin(t));
    float flow = fbm(q+1.71*ripple);
    float waterline = abs(p.x-meander(p.z));
    float wake = sq(smoothstep(0.971,1.83,waterline+0.33*flow));
    float glint = noise2(p.xz*vec2(7.7,16.91)+vec2(0.81*flow)+0.79*ripple);
    float beam = bell(9.311*(ray.x+0.591+0.134*(glint-0.5)));
    vec3 water = mix(vec3(0.007,0.031,0.029),vec3(0.079,0.161,0.191),flow);
    water *= 0.691+0.43*glint-0.34*wake;
    vec3 sun = vec3(1.371,0.771,0.231)*sq(beam)*(0.119+1.27*smoothstep(0.431,0.769,flow+0.137*glint));
    sun *= 0.261+0.739*bell((ray.x+0.597)*14.61);
    return water+sun*(0.79+0.21*litAt(p,0.91));
}
vec3 warmPetraMasonryAlbedo(vec3 mat, vec3 q, vec4 b, float hitDist, float vStrata, float crust) {
    vec3 petraRose = mix(vec3(0.42, 0.165, 0.105), vec3(1.18, 0.72, 0.43), smoothstep(0.28, 0.78, vStrata));
    vec3 res = mix(mat, petraRose * (0.58 + 0.42 * crust), 0.52);

    float collar = min(q.y, b.z - 0.941 - q.y);
    if (collar < 0.931 && collar > 0.091 && length(q.xz) < 0.64) {
        vec2 rot = q.xz / max(0.001, length(q.xz));
        for (int i = 0; i < 4; i++) {
            rot = vec2(sq(rot.x) - sq(rot.y), 2.0 * rot.x * rot.y);
        }
        float leaf = 0.5 + 0.5 * rot.x;
        float ribs = sq(leaf) * smoothstep(0.051, 0.251, collar) * (1.0 - smoothstep(0.541, 0.881, collar));
        float emboss = bell((collar - 0.614 + 0.097 * leaf) * 32.0);
        res *= 0.82 + 0.88 * ribs + 0.62 * emboss;
        res += vec3(0.19, 0.085, 0.025) * emboss;
    }
    float flute = cos(57.41 * q.z) * cos(57.41 * q.x);
    float arc = length(vec2(abs(q.z) - b.w * 0.5, max(q.y - 1.517, 0.0)));
    float ring = bell((arc - 0.781) * 36.71);
    if (q.x > 3.2) { res *= 0.78 + 0.60 * ring; }
    float framing = min(q.y, b.z - 0.93 - q.y);
    float fret = (0.51 + 0.49 * cos(117.71 * q.z)) * bell(14.11 * (framing - 0.531));
    res *= 1.0 + 0.65 * fret + 0.28 * bell((framing - 0.661) * 64.7);
    res *= 1.12 + 0.11 * flute;
    float block = abs(wrap(q.y, 0.561));
    res *= 0.66 + 0.34 * smoothstep(0.0, 0.017 + 0.0004 * hitDist, block);
    return res;
}

vec3 templeShrineGlow(vec3 p, vec3 q, vec4 b, float fire, float t) {
    if (p.z <= 5.0 || p.z >= 58.0 || q.x <= 1.2) { return vec3(0.0); }
    float dish = abs(q.z) - b.w * 0.5;
    float innerWash = smoothstep(1.21, 2.78, q.x) * (1.0 - smoothstep(0.20, 2.85, abs(q.y - 1.15)));
    float archCenter = exp(-sq(dish * 1.45));
    vec3 spill = vec3(1.65, 0.56, 0.09) * fire * innerWash * (0.38 + 0.62 * archCenter);

    float sillArea = smoothstep(4.25, 5.63, q.x);
    float pools = bell(4.20 * dish) * bell(3.40 * (q.y - 0.34));
    float votive = bell(15.0 * (q.y - 0.34)) * bell(dish * 3.45);
    float candles = pow(sat(cos(dish * 36.0 + 0.06 * sin(11.0 * t))), 3.0);
    vec3 shrine = sillArea * fire * (vec3(6.4, 1.55, 0.14) * pools + vec3(28.0, 9.2, 0.95) * votive * candles);
    // Fade the spill into the rock around the end bays.
    vec2 rn = hall(p.z);
    float interior = smoothstep(0.0,0.43,min(p.z-rn.x,rn.y-p.z));
    return (1.117*spill+shrine)*interior;
}

vec3 stone(vec3 p, vec3 ray, vec4 hit, float t) {
    float e = 0.0087+hit.x*0.000811;
    vec3 norm = vec3(0.0,1.0,0.0);
    float ao = 1.0;
    float occlusion = 1.0;
    if (hit.y==3.0) {
        vec2 v = vec2(p.x-faceX(p.z),p.z);
        float ePath = 0.031;
        vec2 rx = vec2(ePath,0.0);
        vec2 rz = vec2(0.307*ePath,ePath);
        float dx = trailAt(v-rx).x-trailAt(v+rx).x;
        float dz = trailAt(v-rz).x-trailAt(v+rz).x;
        norm = normalize(vec3(dx,2.0*ePath,dz));
        ao = sat(1.0+1.31*(p.y-trailAt(v+vec2(0.13,0.161)).x));
        occlusion = 1.0-0.591*hit.z;
    } else if (hit.y==1.125) {
        float slope = 0.307+0.499*cos(p.z*0.841+0.33)+0.261*cos(p.z*1.78);
        norm = normalize(vec3(-1.0,0.109+noise2(p.zy*8.41),slope));
        ao = 0.71;
        occlusion = 0.781;
    } else if (p.x-faceX(p.z)< -17.71 || p.z>56.71 || p.y>11.41) {
        vec2 pos = strata(p.zy).xy;
        vec2 dir = vec2(1.0,0.0);
        if (p.x>0.5*(pos.x+pos.y)) { dir = vec2(0.0,-1.0); }
        float eps = 0.047+hit.x*0.0019;
        vec2 rx = vec2(eps,0.0);
        vec2 dz = strata(p.zy-rx).xy-strata(p.zy+rx).xy;
        vec2 dy = strata(p.zy-rx.yx).xy-strata(p.zy+rx.yx).xy;
        norm = normalize(vec3(2.0*eps*(dir.x+dir.y),dot(dir,dy),dot(dir,dz)));
        float cove = dot(dir,strata(p.zy+vec2(0.416,1.13)).xy-pos);
        ao = 0.281+0.719*smoothstep(-2.41,0.69,-cove);
    } else {
        norm = normalAt(p,e);
        ao = sat(sdf(p+norm*0.239).x*4.173);
        occlusion = sat(sdf(p+norm*0.871).x*1.117);
    }
    float x = p.x-faceX(p.z);
    vec4 b = bay(x,p.y,p.z);
    float start = hall(p.z).x;
    vec3 q = vec3(x-b.x,p.y-b.y,wrap(p.z-start-0.391,b.w));
    vec3 lantern = vec3(q.x-0.817,q.y-b.z+1.831,abs(q.z)-0.5*b.w);
    float d = length(lantern);
    // Attach flicker to the fixture. Blend the phase where adjacent
    // lamps contribute equally at the dividing column.
    float fixture = p.z-q.z+b.w*(smoothstep(-0.411,0.411,q.z)-0.5);
    float fire = lamps*(0.79+0.097*sin(7.0*t+fixture)+0.091*cos(13.0*t+1.217*fixture));
    vec2 borders = hall(p.z);
    fire *= smoothstep(borders.x,borders.x+1.19,p.z)*(1.0-smoothstep(borders.y-0.79,borders.y,p.z));
    if (hit.y>5.5) {
        float ember = bell(13.71*hit.z);
        return vec3(1.87,0.47,0.047)*fire+vec3(11.9,4.29,0.41)*ember*fire;
    }
    if (hit.y > 4.5) {
        if (hit.z > -0.013 && hit.z < 0.137) {
            float wick = bell((hit.z-0.043)*23.7);
            float lattice = 0.24+0.76*smoothstep(0.0,0.71,abs(sin(lantern.x*41.711)));
            return vec3(12.17,2.971,0.171)*fire*lattice*(0.31+wick);
        }
        return vec3(0.861,0.291,0.071)*(0.671+0.591*norm.y)*fire;
    }
    vec2 uv = vec2(0.831*p.z+p.x*0.371,p.y+p.x*0.171);
    if (hit.y > 2.5 && hit.y < 3.5) {
        uv = vec2(p.x+0.117*p.y,p.z+0.911*p.y);
    }
    if (hit.y<1.5) {
        uv = vec2(p.z+p.x*0.593,p.y+0.131*p.x+0.111*p.z);
    }
    float patchy = fbm(0.741*uv);
    float seams = fbm(vec2(0.671*uv.x,7.11*(uv.y+0.471*patchy)));
    float crust = fbm(17.541*uv);
    float grain = mix(noise2(uv*111.1),0.51,smoothstep(2.31,14.0,hit.x));
    float veins = noise2(vec2(8.31*uv.x,36.41*(uv.y+0.081*seams)));
    vec3 n = normalize(norm+vec3(veins-0.5,crust-0.51,grain-0.5)*(0.107+0.421*erosion));
    float v = 0.44*patchy+0.349*seams+0.251*crust;
    vec3 pale = vec3(1.131,0.677,0.43);
    vec3 red = vec3(0.213,0.072,0.059);
    vec3 mat = mix(red,pale,smoothstep(0.341,0.76,v));
    mat *= (0.331+0.471*veins+0.376*grain+0.317*crust);
    if (hit.y > 3.5) {
        mat = warmPetraMasonryAlbedo(mat,q,b,hit.x,v,crust);
    }
    if (hit.y > 2.5 && hit.y < 3.5) {
        mat = mix(mat,vec3(0.873,0.471,0.307)*(0.437+0.881*crust),0.411);
        mat *= (1.19-0.391*hit.z);
    }
    vec3 sun = keyLight();
    float direct = sat(dot(n,sun)+0.091);
    if (hit.y==3.0) { direct = mix(direct,0.491,0.46); }
    float bounce = 0.173*sat(-n.y)+0.12*sat(-n.x)+0.211*sat(n.y);
    vec3 ambient = vec3(0.467,0.341,0.441)*(0.441+0.636*sat(n.y))+vec3(0.571,0.271,0.143)*bounce;
    float sh = 0.0;
    if (direct > 0.0) {
        float masonry = smoothstep(-7.17,-3.73,x);
        if (hit.y==1.125) { masonry = 0.0; }
        if (masonry < 1.0) {
            float shadeX = p.x-strata(p.zy+vec2(1.31,0.91)).x;
            sh = smoothstep(0.87,1.741,shadeX)*smoothstep(-19.1,1.0,p.y);
        }
        if (masonry > 0.0) { sh = mix(sh,shadow(p,norm,hit.x),masonry); }
    }
    if (hit.y>3.5 && d>0.417) { sh = max(sh,0.41*sat(1.0-q.x*0.613)); }
    float facingSun = litAt(p,0.431+hit.x*0.013);
    sh *= 0.11+0.89*facingSun;
    vec3 light = vec3(3.71,2.271,1.317)*direct*sh*sunlight;
    if (hit.y<1.5) {
        float layer = noise2(vec2(uv.x*1.77,uv.y*0.417));
        float gash = fbm(vec2(uv.x*3.711+0.74*layer,uv.y*0.431));
        float band = abs(2.0*fract(uv.y*0.47+0.361*layer)-1.0);
        mat *= mix(vec3(0.361,0.231,0.371),vec3(1.39,1.13,0.99),smoothstep(0.11,0.741,0.67*gash+0.31*band));
        float crest = smoothstep(0.29,0.771,layer+0.217*crust)*sq(sat(-ray.z*norm.z+0.131))*smoothstep(15.21,39.81,hit.x);
        light += vec3(2.31,0.931,0.441)*sunlight*crest*facingSun;
    }
    float facing = sat(dot(n,-lantern/max(0.014,d)));
    vec3 lamp = vec3(13.11,3.931,0.371)*fire*facing*exp(-d*0.861)/(0.097+d*d);
    if (hit.y>3.5) {
        float facingRim = pow(sat(1.0+dot(norm,ray)),3.0);
        light += vec3(1.741,0.731,0.271)*facingRim*sat(-n.x+0.37)*sunlight;
    }
    float cavity = 0.19+0.81*ao*(0.21+0.79*occlusion);
    vec3 col = mat*(ambient*cavity+light+lamp);
    col += templeShrineGlow(p,q,b,fire,t);
    vec3 shrine = vec3(q.x-0.431,q.y-0.361,abs(q.z)-0.5*b.w+0.291);
    float spill = dot(shrine,shrine);
    float sideLight = sat(-dot(n,shrine)/sqrt(spill+0.003));
    col += vec3(1.59,0.391,0.037)*fire*(0.29+0.71*sideLight)*exp(-spill*0.83)/(0.293+spill);

    col += vec3(1.13,0.271,0.033)*fire*bell(d*2.23)*smoothstep(4.91,5.41,p.z);
    col += vec3(2.91,1.33,0.381)*sh*pow(sat(dot(sun,reflect(ray,n))),21.0)*sat(grain-0.711);
    if (hit.y<1.5 && p.y< -7.1) {
        float gap = abs(p.x-meander(p.z));
        float apron = (1.0-smoothstep(2.9,8.11,gap))*smoothstep(7.1,12.41,-p.y);
        vec2 bank = vec2(p.x+0.19*p.y,p.z-0.39*p.y);
        float brush = noise2(bank*vec2(1.73,2.41));
        float clump = smoothstep(0.33,0.711,brush+0.177*grain);
        vec3 leaf = vec3(0.081,0.107,0.039)*(0.27+0.71*crust+0.461*grain);
        col = mix(col,leaf*sq(0.49+0.57*ao),clump*apron);
        col *= 1.0-0.47*apron;
    }
    return col;
}

vec3 atmosphere(vec3 eye, vec3 ray, vec3 c, float dist, float t) {
    float angle = length(ray-keyLight());
    vec3 fog = mix(vec3(0.219,0.191,0.269),vec3(0.461,0.239,0.176),exp(-2.79*angle));
    float depth = 1.0-exp(-max(0.0,dist-4.21)*(0.0031+0.009*haze));
    vec3 col = mix(c,fog,depth);
    if (dist>190.0) { col = c; }
    float reach = min(dist,84.0);
    if (dist>7.19) {
        float u = (ray.y+ray.x*0.411)/max(0.23,ray.z-0.73*ray.x);
        float v = ray.x-0.51*ray.y;
        float w = fbm(vec2(u*113.91+0.131*sin(t),v*2.911+0.173*cos(t)));
        float integral = 0.0;
        for (int i = 0; i<8; i++) {
            float d = (float(i)+0.5)*reach/8.0;
            vec3 p = eye+ray*d;
            float sun = litAt(p,1.73);
            float thick = 0.89*bell((p.y-0.17)*0.147)+0.11;
            integral += thick*exp(-0.024*d)*sun;
        }
        float a = 0.53+1.03*w;
        float beam = 0.00691*integral*reach*sq(a)*smoothstep(6.71,21.1,dist);
        col += vec3(0.791,0.281,0.079)*beam*sunlight*exp(-3.761*angle)*bell((u+0.067)*11.17);
    }
    float valley = smoothstep(28.0,94.0,reach)*bell((ray.y+0.047)*8.01);
    col += valley*vec3(0.349,0.177,0.083)*sunlight;
    col += vec3(0.231,0.141,0.091)*exp(-6.317*angle);
    return col;
}
vec4 draw(vec2 uv) {
    float t = tau();
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    ivec2 extent = ivec2(textureSize(hitTex,0));
    vec4 hit = texelFetch(hitTex,min(ivec2(uv*vec2(extent)),extent-ivec2(1)),0);
    vec3 p = eye+ray*hit.x;
    vec3 c = vec3(0.0);
    if (hit.y < 0.5) { c = sky(ray,t); }
    else if (hit.y > 1.5 && hit.y < 2.5) { c = river(p,ray,t); }
    else { c = stone(p,ray,hit,t); }
    return vec4(atmosphere(eye,ray,c,hit.x,t),hit.x);
}

void main() { fragColor = draw(v_texCoord); }

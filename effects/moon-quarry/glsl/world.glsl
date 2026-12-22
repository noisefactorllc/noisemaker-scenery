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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float orbHeight;
uniform float orbit;
uniform highp sampler2D depthTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D landTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D vaporTex;
uniform highp sampler2D curtainTex;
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

float tau() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }

vec3 camera() {
    float a = tau();
    return vec3(2.631*(travel-0.5)+0.451*sin(2.0*a),1.071+1.141*altitude,3.271*(approach-0.5));
}
vec3 source() {
    return vec3(0.513,4.141+1.971*orbHeight,13.1);
}
vec3 viewRay(vec2 uv) {
    float phase = tau();
    float tall = 1.0-smoothstep(0.61,1.37,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.201);
    film = turn(film,0.017*sin(phase)+0.017*sin(3.0*phase));
    vec3 offset = source()-camera();
    float yaw = atan(offset.x,offset.z)-0.193+0.211*tall+0.045*sin(phase)+0.057*sin(2.0*phase);
    float pitch = atan(offset.y,length(offset.xz))-0.117-0.051*tall;
    vec2 yz = turn(vec2(film.y,0.989-0.369*tall),-pitch);
    vec2 xz = turn(vec2(film.x,yz.y),-yaw);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float polarity(float x) { return 2.0*step(0.0,x)-1.0; }

vec3 reciprocal(vec3 ray) {
    vec3 direction = 2.0*step(vec3(0.0),ray)-vec3(1.0);
    return direction/max(abs(ray),vec3(0.0000001));
}

vec2 volumeAt(vec3 p) {
    vec3 q = min(fract(p)*64.0,vec3(63.99991));
    float z = floor(q.z);
    vec2 tile = vec2(z-8.0*floor(z/8.0),floor(z/8.0));
    vec2 coord = q.xy+tile*65.0;
    ivec2 i = ivec2(coord);
    vec2 u = fract(coord);
    vec4 a = mix(texelFetch(vaporTex,i,0),texelFetch(vaporTex,i+ivec2(1,0),0),u.x);
    vec4 b = mix(texelFetch(vaporTex,i+ivec2(0,1),0),texelFetch(vaporTex,i+ivec2(1,1),0),u.x);
    vec4 f = mix(a,b,u.y);
    return mix(f.xz,f.yw,fract(q.z));
}
float floorAt(vec2 p) {
    vec2 pixel = clamp(p/0.084+vec2(319.5,85.5),vec2(0.0),vec2(638.999,510.999));
    ivec2 i = ivec2(floor(pixel));
    vec2 f = fract(pixel);
    return mix(mix(texelFetch(landTex,i,0).r,texelFetch(landTex,i+ivec2(1,0),0).r,f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0).r,texelFetch(landTex,i+ivec2(1,1),0).r,f.x),f.y);
}

float transmission(vec3 p) {
    vec3 v = p-source();
    if (v.y>=-0.002) { return 1.0; }
    vec2 pixel = (v.xz/(abs(v.xz)-vec2(v.y))+vec2(1.0))*192.0-vec2(0.5);
    vec2 uv = clamp(pixel,vec2(0.0),vec2(382.999));
    ivec2 base = ivec2(uv);
    vec2 f = fract(uv);
    vec4 z = vec4(texelFetch(solarTex,base,0).x,texelFetch(solarTex,base+ivec2(1,0),0).x,
                  texelFetch(solarTex,base+ivec2(0,1),0).x,texelFetch(solarTex,base+ivec2(1,1),0).x);
    vec4 amount = smoothstep(vec4(-0.471),vec4(0.041),z-vec4(length(v)));
    float light = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    return mix(1.0,light,smoothstep(0.0,0.38,-v.y));
}
// Transform into crystal coordinates before clipping. Each cut removes
// a pair of opposing corners. The same planes give the normals at the hit.
vec3 cutA(float k) { return vec3(1.0,0.193*k,0.83); }
vec3 cutB(float k) { return vec3(-0.78,0.127*k,1.0); }
vec3 cutC(float k) { return vec3(0.63*k,1.0,-0.97); }
vec3 cutD(float k) { return vec3(-0.41,1.0,0.91); }
vec3 cutE(float k) { return vec3(1.0,-1.0,0.29*k); }
vec3 cutF(float k) { return vec3(0.88,0.86,-0.19*k); }

vec3 limitsA(float k, float blocky) {
    return vec3(1.21+0.17*k,1.32-0.19*k,1.28+0.23*k)+vec3(0.391,0.397,0.711)*blocky;
}
vec3 limitsB(float k, float blocky) {
    return vec3(1.42-0.21*k,1.19+0.19*k,1.22-0.11*k)+vec3(0.771,0.791,0.633)*blocky;
}

vec2 clipSlabs(vec3 o, vec3 d, vec3 ext, vec2 span) {
    vec3 inv = reciprocal(d);
    vec3 a = (-ext-o)*inv;
    vec3 b = (ext-o)*inv;
    vec3 enter = min(a,b);
    vec3 leave = max(a,b);
    return vec2(max(max(enter.x,enter.y),max(enter.z,span.x)),min(min(leave.x,leave.y),min(leave.z,span.y)));
}
vec3 axesA(vec3 q, float k) {
    return vec3(dot(cutA(k),q),dot(cutB(k),q),dot(cutC(k),q));
}
vec3 axesB(vec3 q, float k) {
    return vec3(dot(cutD(k),q),dot(cutE(k),q),dot(cutF(k),q));
}
// Cut fissures into the solid after analytic clipping. The interval
// bounds the search even for a grazing ray through a narrow chip.
vec3 facets(vec3 p) {
    return vec3(dot(p,vec3(1.91,-0.31,0.57)),dot(p,vec3(0.51,1.37,0.47)),dot(p,vec3(-0.91,0.69,2.11)));
}
float chisel(vec3 q, float k) {
    vec3 p = q+vec3(k,0.411*k,-0.731*k);
    vec3 a = abs(fract(facets(p))-vec3(0.5));
    float ridge = max(a.x,max(a.y,a.z));
    vec3 b = abs(fract(4.37*p.zxy+1.61*a)-vec3(0.5));
    float seam = min(b.x,min(b.y,b.z));
    return 0.009+0.149*ridge+0.119*seam+0.183*max(0.0,0.161-abs(a.x-a.y));
}
float relief(vec3 q, float k) {
    vec3 r = max(abs(q),max(abs(axesA(q,k))/limitsA(k,0.0),abs(axesB(q,k))/limitsB(k,0.0)));
    return max(r.x,max(r.y,r.z))-1.0+chisel(q,k);
}
// Walk the ray between creases of the folded coordinates. While those
// slopes are fixed, the active support planes bound the largest facets
// from below. The seam can close from either side of each groove.
float nearestCut(vec3 v) { return min(v.x,min(v.y,v.z)); }
vec2 leading(vec3 p, vec3 slope) {
    vec3 x = abs(p);
    if (x.x>=max(x.y,x.z)) { return vec2(x.x,polarity(p.x)*slope.x); }
    if (x.y>=x.z) { return vec2(x.y,polarity(p.y)*slope.y); }
    return vec2(x.z,polarity(p.z)*slope.z);
}
float crag(vec3 o, vec3 d, float k, vec2 span) {
    vec3 u = facets(d);
    vec3 delta = reciprocal(u);
    vec3 offsets = vec3(k,0.411*k,-0.731*k);
    vec3 da = axesA(d,k)/limitsA(k,0.0);
    vec3 db = axesB(d,k)/limitsB(k,0.0);
    float speed = max(length(d),0.0001);
    float eps = 0.000012/speed;
    vec3 entry = o+d*span.x;
    float t = 0.0;
    for (int j = 0; j<96; j++) {
        vec3 q = entry+d*t;
        vec3 p = q+offsets;
        vec3 m = facets(p);
        vec3 f = fract(m)-vec3(0.5);
        vec3 a = abs(f);
        vec3 slope = u*(2.0*step(vec3(0.0),f)-vec3(1.0));
        vec3 nextFold = (0.5*step(vec3(0.0),u)-0.5*fract(2.0*m))*delta;
        float stopAt = nearestCut(nextFold+vec3(1000000.0)*(vec3(1.0)-step(vec3(0.0000001),abs(u))));
        vec3 b = fract(4.37*p.zxy+1.61*a+vec3(0.5));
        vec3 dbdt = 4.37*d.zxy+1.61*slope;
        vec2 plane = leading(q,d);
        vec2 pa = leading(axesA(q,k)/limitsA(k,0.0),da);
        vec2 pb = leading(axesB(q,k)/limitsB(k,0.0),db);
        if (pa.x>plane.x) { plane = pa; }
        if (pb.x>plane.x) { plane = pb; }
        vec2 ridge = leading(f,u);
        float width = a.x-a.y;
        float rate = polarity(width)*(slope.x-slope.y);
        if (rate<0.0) { stopAt = min(stopAt,-abs(width)/rate); }
        vec2 lip = vec2(0.161-abs(width),-rate);
        vec2 g = plane+vec2(-0.992,0.0)+0.149*ridge+0.183*step(0.0,lip.x)*lip;
        vec3 left = vec3(g.x)+0.119*b;
        vec3 right = vec3(g.x)+0.119*(vec3(1.0)-b);
        if (nearestCut(min(left,right))<0.000002) { return span.x+t; }
        vec3 rise = vec3(g.y)+0.119*dbdt;
        vec3 fall = vec3(g.y)-0.119*dbdt;
        float skip = nearestCut(min(left/max(vec3(0.0000001),-rise),right/max(vec3(0.0000001),-fall)));
        t += max(eps,min(stopAt,skip));
        if (t>=span.y-span.x) { break; }
    }
    return span.y;
}
// Use the nearest face for lighting and the runner-up for edge highlights.
vec3 surface(vec3 q, float k, float wall) {
    vec3 a = axesA(q,k)/limitsA(k,wall);
    vec3 b = axesB(q,k)/limitsB(k,wall);
    vec3 rank = max(abs(q),max(abs(a),abs(b)));
    float m = max(rank.x,max(rank.y,rank.z));
    if (m==abs(q.x)) { return vec3(polarity(q.x),0.0,0.0); }
    if (m==abs(q.y)) { return vec3(0.0,polarity(q.y),0.0); }
    if (m==abs(q.z)) { return vec3(0.0,0.0,polarity(q.z)); }
    if (m==abs(a.x)) { return cutA(k)*polarity(a.x); }
    if (m==abs(a.y)) { return cutB(k)*polarity(a.y); }
    if (m==abs(a.z)) { return cutC(k)*polarity(a.z); }
    if (m==abs(b.x)) { return cutD(k)*polarity(b.x); }
    if (m==abs(b.y)) { return cutE(k)*polarity(b.y); }
    return cutF(k)*polarity(b.z);
}
float arris(vec3 q, float k, float wall) {
    vec3 a = abs(axesA(q,k)/limitsA(k,wall));
    vec3 b = abs(axesB(q,k)/limitsB(k,wall));
    vec3 c = abs(q);
    vec3 top = max(a,max(b,c));
    vec3 mid = min(max(a,b),max(min(a,b),c));
    float next = max(mid.x,max(mid.y,mid.z));
    next = max(next,min(max(top.x,top.y),max(min(top.x,top.y),top.z)));
    return 1.0-next;
}
vec3 crystal(vec3 p, vec3 ray, vec2 hit, float sunlit) {
    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex, ivec2(0, i), 0);
    vec4 u = texelFetch(poseTex, ivec2(1, i), 0);
    vec4 v = texelFetch(poseTex, ivec2(2, i), 0);
    vec4 w = texelFetch(poseTex, ivec2(3, i), 0);
    vec3 rel = p - origin.xyz;
    vec3 q = vec3(dot(u.xyz, rel), dot(v.xyz, rel), dot(w.xyz, rel));
    vec3 size = max(vec3(u.w,v.w,w.w),vec3(0.0001));
    float key = origin.w;

    float wall = 1.0-step(288.0,hit.y);
    vec3 unit = q/size;
    vec3 norm = surface(unit,key,wall)/size;
    if (i>=288 && i<480) {
        vec3 e = vec3(0.0057,0.0,0.0);
        vec3 slope = vec3(relief(unit+e,key),relief(unit+e.yxz,key),relief(unit+e.zyx,key));
        vec3 other = vec3(relief(unit-e,key),relief(unit-e.yxz,key),relief(unit-e.zyx,key));
        norm = (slope-other+0.0047*norm*size)/size;
    }
    vec3 normal = normalize(u.xyz*norm.x+v.xyz*norm.y+w.xyz*norm.z);
    float edge = arris(unit,key,wall);
    vec2 face = vec2(q.x+q.z*0.483+7.71*key,q.y+q.z*0.391-5.69*key);
    float scale = 1.0/max(0.127,0.34*(size.x+size.y+size.z));
    vec2 stone = face*scale;
    vec3 coord = q*scale;
    vec2 gem = volumeAt(coord*1.171+vec3(key));
    vec2 grit = volumeAt(coord*4.11);
    float grain = 0.29*fbm(stone*5.4)+0.49*gem.x+0.22*grit.x;
    float flute = noise2(vec2(stone.x*16.5+grain*1.4,stone.y*1.4));
    float chip = noise2(stone*37.0);
    float fissure = abs(noise2(vec2(stone.x*11.31+0.379*grain,stone.y*1.31))-0.5);
    float cut = 1.0-smoothstep(0.0,0.051,fissure);
    vec3 n = normalize(normal+vec3((flute-0.5)*0.25,0.047*grit.y,(grain-0.5)*0.23)+0.041*gem.y*u.xyz);
    vec3 light = normalize(source()-p);
    float direct = sat(dot(light,n));
    float spec = pow(sat(dot(reflect(ray,n),light)),29.0);
    float edgeLight = pow(sat(1.0-abs(dot(n,ray))),2.8);
    float glint = exp(-max(0.0,edge)*153.0)*(0.17+0.73*chip);
    if (i>=480) {
        vec3 obsidian = mix(vec3(0.015,0.006,0.028),vec3(0.16,0.08,0.24),grain);
        float rim = 0.61*pow(edgeLight,1.35)+0.69*glint;
        return obsidian*(0.68+2.19*direct)+vec3(1.95,1.35,2.75)*(rim*(0.69+1.137*direct)+0.291*sq(direct));
    }
    vec3 rock = mix(vec3(0.007,0.002,0.016),vec3(0.139,0.061,0.231),sat(sq(grain)*0.72+flute*0.23));
    float melt = smoothstep(0.19,0.791,grain+0.37*(flute-0.5));
    if (i<288) {
        // Quartz follows a tilted geological bed through adjacent cuts.
        float bed = p.y+0.063*p.x+0.117*sin(0.35*p.x+0.21*p.z);
        vec2 bank = vec2(p.x+0.73*p.z,p.z-0.73*p.x);
        float pocket = noise2(bank*0.317+vec2(1.0,0.47)*bed);
        float weather = sat(0.57*pocket+0.28*flute+0.15*grit.x);
        float strata = bed+0.163*(pocket-0.5)+0.083*(flute-0.5)+0.133*(grain-0.5);
        float lens = min(abs(strata-2.373)+0.391*(1.0-smoothstep(4.317,9.71,abs(p.x))),min(abs(strata-5.391),abs(strata-9.193)));
        float breadth = 0.033+0.189*weather;
        float veinA = (1.0-smoothstep(breadth-0.021,breadth+0.021,lens))*smoothstep(0.21,0.453,weather);
        float veinB = exp(-81.0*abs(lens-breadth*1.97));
        vec3 quartz = mix(vec3(0.39,0.23,0.51),vec3(0.91,0.73,1.13),smoothstep(0.23,0.67,weather));
        glint *= 0.045+0.831*smoothstep(0.51,0.791,weather+0.17*(chip-0.5));
        rock = mix(rock,quartz,sat(veinA+veinB*0.253)*(0.391+0.531*melt));
        rock *= 0.63+0.51*flute;
        rock += vec3(0.167,0.109,0.271)*smoothstep(0.79,0.957,normal.y)*(0.531+0.71*grain);
    }
    float reflectance = (0.017+0.983*sq(melt))*(0.37+0.83*chip);
    vec3 lit = rock*(0.31+1.17*direct)*(0.37+0.63*sunlit)*(1.0-0.81*cut);
    lit += vec3(1.33,0.89,1.78)*spec*reflectance*sunlit;
    lit += vec3(0.84,0.46,1.35)*(edgeLight*0.39*reflectance+glint*(0.049+0.547*direct));
    if (i>=288) {
        float quartz = exp(-44.0*abs(gem.x+0.13*(grit.x-0.5)-0.57));
        float sparkle = sat(dot(light,n)+0.67)*smoothstep(0.27,0.741,grain);
        float wet = pow(sat(dot((light-ray)/max(length(light-ray),0.0001),n)),13.0);
        lit += vec3(0.91,0.61,1.33)*(0.157*quartz+wet*(0.37+0.73*melt)+0.863*glint)*sparkle;
        float micro = sat(grain+0.071*grit.y);
        vec3 sky = vec3(0.941,0.581,1.47);
        float ribbon = smoothstep(0.19,0.91,1.0-abs(dot(ray,n)));
        float ridge = pow(sat(reflect(ray,n).y),4.0);
        lit += sky*(0.039+0.391*ribbon+0.219*ridge)*sq(micro);
        lit += vec3(1.41,1.21,1.53)*pow(sat(dot(reflect(ray,n),light)),11.0)*(0.13+0.91*micro);
        lit += vec3(1.29,0.97,1.527)*(glint+0.137*quartz)*sq(micro)*0.593;
    }
    return lit;
}
vec3 basin(vec3 p, vec3 ray, float t, float sunlit) {
    vec2 d = vec2(0.072, 0.0);
    vec3 norm = normalize(vec3(
        floorAt(p.xz - d) - floorAt(p.xz + d),
        0.144,
        floorAt(p.xz - d.yx) - floorAt(p.xz + d.yx)
    ));
    float fine = fbm(p.xz * 14.5);
    float facet = noise2(p.xz * 34.0 + vec2(fine * 2.2, -fine * 1.8));
    float field = fbm(p.xz * 1.9);
    // Crystalline cleavage normal perturbation for faceted foreground amethyst boulders
    float pool = 1.0-smoothstep(0.0,0.027,p.y);
    float wave = noise2(p.xz*vec2(3.7,31.0)+vec2(0.29*sin(t),0.58*cos(t)));
    vec3 ripple = vec3(0.043*(facet-0.5),1.0,0.251*(wave-0.5));
    vec3 grit = vec3((facet-0.5)*0.731,0.0,(fine-0.5)*0.751);
    vec3 planes = floor(norm*7.0+grit*2.0+vec3(0.5))/7.0;
    vec3 cn = normalize(mix(planes+grit*0.73,ripple,pool));

    vec3 orbPos = source();
    vec3 toOrb = normalize(orbPos - p);
    float orbLit = sat(dot(cn, toOrb));
    float spec = pow(sat(dot(reflect(ray, cn), toOrb)), 77.0);
    float rim = pow(1.0 - sat(-dot(cn, ray)), 3.2);

    // Dark obsidian-amethyst talus rubble + glistening smooth flat quarry floor sheen
    float flatBasin = 1.0 - smoothstep(0.22, 1.35, abs(p.y));
    vec3 darkAmethyst = vec3(0.032, 0.010, 0.058);
    vec3 crystalViolet = vec3(0.12, 0.061, 0.19);
    vec3 quartzGlint = vec3(0.88, 0.72, 1.15);
    vec3 soil = mix(darkAmethyst, crystalViolet, smoothstep(0.28, 0.74, field * 0.65 + facet * 0.35));
    // Crisp crystalline white mineral glint on faceted foreground edges
    float edgeSpark = smoothstep(0.76, 0.94, facet) * smoothstep(1.2, 5.5, abs(p.x));
    soil = mix(soil, quartzGlint * 0.75, edgeSpark * 0.42);

    vec3 col = soil * (0.22 + 1.55 * orbLit * (0.38 + 0.62 * sunlit));
    col += vec3(1.15, 0.68, 1.65) * spec * (0.45 + 1.15 * flatBasin + 0.65 * facet) * (0.42 + 0.58 * sunlit);
    col += vec3(0.76, 0.42, 1.28) * rim * (0.071 + 0.55 * edgeSpark);
    float reflected = dot(reflect(ray,cn),toOrb);
    float spot = smoothstep(0.749,0.913,reflected);
    vec3 mirror = vec3(0.171,0.081,0.227)+vec3(0.757,0.419,1.14)*spot*(0.37+wave)*sunlit;
    return mix(col,mirror,0.877*pool);
}

vec3 horizon(vec3 ray, float t) {
    vec2 sA = ray.xy * 276.0;
    vec2 cA = floor(sA);
    vec2 fA = fract(sA) - vec2(0.5);
    float hA = hashCell(cA);
    vec2 offA = (vec2(hashCell(cA + vec2(17.0, 3.0)), hashCell(cA + vec2(5.0, 29.0))) - vec2(0.5)) * 0.377;
    float starA = smoothstep(0.896, 0.999, hA) * exp(-49.0 * dot(fA - offA, fA - offA));

    vec2 sB = ray.xy * 381.0 + vec2(41.3, 19.7);
    vec2 cB = floor(sB);
    vec2 fB = fract(sB) - vec2(0.5);
    float hB = hashCell(cB);
    float starB = smoothstep(0.957, 0.999, hB) * exp(-26.0 * dot(fB, fB));

    float dust = fbm(ray.xy * 8.4 + vec2(0.04 * sin(t), 0.03 * cos(t)));
    vec3 sky = mix(vec3(0.008, 0.004, 0.024), vec3(0.034, 0.028, 0.069), dust * dust);
    return sky + vec3(0.98, 0.88, 1.18) * (starA * 0.48 + starB * 0.13);
}

// Advect brighter sheets at a different latitude-dependent rate than
// the star's photosphere. March only within its front hemisphere.
vec3 plasma(vec3 radial, vec3 ray, float t) {
    vec3 n = radial/2.941;
    float mu = sat(-dot(n,ray));
    float limb = 1.0-mu;
    float angle = t+0.181*sin(t+2.71*n.y);
    vec2 axis = turn(n.xz,angle);
    vec3 seed = vec3(axis.x,n.y,axis.y);
    vec3 wind = 0.19*vec3(cos(2.0*t),sin(t),cos(t));
    vec2 curl = volumeAt(seed*0.499+wind);
    vec3 p = seed+vec3(0.43,-0.31,0.13)*(curl.x-0.5)+vec3(0.019,0.021,-0.017)*curl.y;
    float cell = volumeAt(p*1.17-wind).x;
    float fine = volumeAt(p*2.81+0.51*wind).x;
    vec3 color = mix(vec3(0.313,0.149,0.701),vec3(1.75,0.98,2.55),smoothstep(0.35,0.74,cell));
    float current = 0.0;
    vec2 forward = turn(ray.xz,angle);
    vec3 stepRay = vec3(forward.x,ray.y,forward.y)*mu*0.071;
    for (int i = 0; i<6; i++) {
        vec3 pos = p+float(i)*stepRay;
        float arc = volumeAt(pos*1.67+wind).x;
        float ridge = bell((arc+0.491*(fine-0.5)-0.5)*47.0);
        current += ridge*(0.27+0.73*smoothstep(0.36,0.68,cell));
        fine = volumeAt(pos*3.719-wind).x;
    }
    color *= 0.491+0.97*fine;
    color += vec3(1.673,1.183,2.231)*current;
    color += vec3(1.493,1.093,2.71)*pow(limb,2.6);
    return color;
}
vec4 column(vec2 uv) {
    ivec2 size = ivec2(textureSize(curtainTex,0));
    vec2 pos = clamp(uv*vec2(size)-vec2(0.5),vec2(0.0),vec2(size)-vec2(1.0));
    ivec2 i = ivec2(pos);
    ivec2 j = min(i+ivec2(1),size-ivec2(1));
    vec2 f = fract(pos);
    vec4 a = mix(texelFetch(curtainTex,i,0),texelFetch(curtainTex,ivec2(j.x,i.y),0),f.x);
    vec4 b = mix(texelFetch(curtainTex,ivec2(i.x,j.y),0),texelFetch(curtainTex,j,0),f.x);
    return mix(a,b,f.y);
}
vec3 haze(vec3 eye, vec3 ray, vec3 color, float depth, vec2 uv) {
    float span = min(26.0,depth);
    vec4 intervals = clamp((vec4(span)-vec4(3.0,8.0,13.0,18.0))*0.2,vec4(0.0),vec4(1.0));
    float dense = dot(column(uv),intervals);
    float path = (0.0071*span+0.449*dense)*(0.39+veil);
    vec3 delta = source()-eye;
    float d = dot(delta,ray);
    float r = length(delta-ray*d);
    float forward = exp(-0.391*max(0.0,r-2.61));
    vec3 fog = mix(vec3(0.199,0.089,0.297),vec3(0.937,0.581,1.153),sat(0.209*dense));
    vec3 radiance = mix(color,fog*(0.731+0.539*forward),1.0-exp(-path));
    float glow = smoothstep(d-4.31,d+1.1,depth)*smoothstep(-2.0,5.0,d);
    float distanceToEdge = max(0.0,r-2.941);
    radiance += vec3(0.271,0.109,0.473)*exp(-distanceToEdge*1.037)*glow;
    radiance += vec3(1.49,0.919,2.39)*exp(-abs(r-2.941)*6.31)*glow;
    return radiance;
}
vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(depthTex,0)));
    vec2 hit = texelFetch(depthTex,pixel,0).xy;
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec3 p = eye+ray*hit.x;
    float t = tau();
    vec3 col = vec3(0.0);
    if (hit.y>=0.0) {
        col = crystal(p,ray,hit,transmission(p));
    } else if (hit.y< -2.5) {
        col = basin(p,ray,t,transmission(p));
    } else if (hit.y< -1.5) {
        col = plasma(p-source(),ray,t);
    } else {
        col = horizon(ray,t);
    }
    return vec4(haze(eye,ray,col,hit.x,uv),hit.x);
}

void main() { fragColor = draw(v_texCoord); }

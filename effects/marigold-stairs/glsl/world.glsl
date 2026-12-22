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
uniform float turquoise;
uniform float sunlight;
uniform float focus;
uniform float motes;
uniform highp sampler2D stoneTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D tilesTex;
uniform highp sampler2D rigTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D petalsTex;
uniform highp sampler2D groupsTex;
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
    for (int i = 0; i < 5; i++) {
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

float phase() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }

vec3 camera() {
    float t = phase();
    return vec3(-1.111+0.779*(travel-0.5),1.277+0.319*(altitude-0.5),1.017*(approach-0.5)-0.371+0.111*sin(t*2.0));
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    float portrait = 1.0-smoothstep(0.661,1.491,resolution.x/resolution.y);
    vec2 gate = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.281);
    vec2 yz = turn(vec2(gate.y,1.131-0.377*portrait),-0.127+0.017*cos(t));
    vec2 xz = turn(vec2(gate.x,yz.y),0.119+0.041*sin(t)-0.111*portrait);
    return normalize(vec3(xz.x,yz.x,max(0.001,xz.y)));
}

float polarity(float x) { return 2.0*step(0.0,x)-1.0; }

vec3 reciprocal(vec3 ray) {
    vec3 direction = 2.0*step(vec3(0.0),ray)-vec3(1.0);
    return direction/max(abs(ray),vec3(0.0000001));
}

vec4 mineral(vec2 p) {
    vec2 uv = abs(fract(p/14.0)*2.0-vec2(1.0))*895.0;
    ivec2 a = min(ivec2(894),ivec2(uv));
    vec2 f = uv-vec2(a);
    vec4 x = mix(texelFetch(stoneTex,a,0),texelFetch(stoneTex,a+ivec2(1,0),0),f.x);
    vec4 y = mix(texelFetch(stoneTex,a+ivec2(0,1),0),texelFetch(stoneTex,a+ivec2(1),0),f.x);
    return mix(x,y,f.y);
}

vec3 sunshine() { return normalize(vec3(-0.88,0.931,-0.41+0.073*cos(phase()))); }

vec4 petal(vec2 p, float variant) {
    vec2 block = vec2(variant-3.0*floor(variant/3.0),floor(variant/3.0));
    vec2 uv = clamp(p*0.497+vec2(0.5),vec2(0.007),vec2(0.993));
    return texelFetch(petalsTex,ivec2((block+uv)*144.0),0);
}

vec3 garland(vec3 p, vec3 n, float seed, int kind, vec4 bud) {
    float wrap = sat(0.5+0.5*dot(n,sunshine()));
    float glow = smoothstep(0.17,0.87,n.y+0.27*bud.z);
    float mood = 0.493*seed+0.53*sin(p.x*3.2+p.z*1.4+float(kind)*1.7);
    float cluster = smoothstep(0.467,0.613,mood);
    if (kind==9) { cluster = step(0.537,seed); }
    vec3 tint = mix(vec3(1.391,0.109,0.0017),vec3(1.73,0.531,0.009),cluster);
    float ruffle = sat(0.811*bud.y+0.219*bud.z+0.113*bud.w);
    float outer = smoothstep(0.011,0.693,bud.x);
    tint *= (0.087+1.277*ruffle)*(0.717+0.281*outer);
    tint += vec3(0.471,0.119,0.013)*sq(ruffle)*bud.w;
    return tint*(0.279+2.791*sq(wrap)+0.753*glow);
}

// Signed outline of a tapered, folded leaf with a fluted edge.
vec2 canopyLeaf(vec3 p, float id) {
    vec2 uv = vec2(p.x-0.67*p.z,p.y+0.17*p.z);
    uv = turn(uv,2.41*id)*vec2(5.111,9.173);
    uv.x += 0.471*floor(uv.y);
    float seed = hashCell(floor(uv)+vec2(floor(id*53.1),39.0));
    vec2 q = turn(fract(uv)-vec2(0.5),0.77*(seed-0.5));
    q.y += 0.11*q.x*q.x+0.041*sin(9.11*q.x+seed*4.31);
    float width = (0.217+0.173*seed)*(1.0-sq(2.0*q.x));
    float edge = width-abs(q.y)-0.017*sin(63.1*q.x);
    float vein = 0.817*bell(q.y*43.0)+0.33*bell(8.71*sin(22.7*q.x-7.11*abs(q.y)));
    return vec2(edge,vein+0.171*polarity(q.y));
}
vec3 limestone(vec3 p, vec3 n, vec3 ray, vec2 tex, float ornament) {
    vec4 grain = mineral(tex * 2.211);
    vec4 vein = mineral(tex * 0.611);
    vec2 field = tex * vec2(1.337, 2.031);
    field.x += 0.431 * floor(field.y);
    vec2 rim = abs(fract(field) - vec2(0.5));
    float crack = smoothstep(0.467, 0.497, max(rim.x, rim.y) + 0.091 * (grain.y - 0.5));
    float tone = hashCell(floor(field));
    float face = 1.0 - 0.571 * crack;
    vec3 sandstone = mix(vec3(0.511, 0.211, 0.073), vec3(1.02, 0.581, 0.243), 0.36 * tone + 0.80 * vein.x);
    if (ornament > 0.5) {
        vec2 unit = fract(tex * vec2(3.85, 3.85)) - vec2(0.5);
        float spike = atan(unit.y, unit.x+0.000001);
        float rose = length(unit) + 0.044 * cos(8.0 * spike);
        float detail = 0.34 * bell((rose - 0.26) * 44.0) + 0.44 * bell((rose - 0.40) * 35.0);
        float innerBead = 0.28 * bell(rose * 18.0);
        face = 1.34 - detail + innerBead - 0.12 * crack;
    }
    float damp = 1.0 - smoothstep(-0.017, 0.617, p.y + 0.48 * (vein.y - 0.5));
    float trim = smoothstep(0.53,0.79,0.39*grain.x+0.34*vein.y+0.41*grain.z);
    float lichen = smoothstep(0.39,0.71,vein.x+0.411*(grain.y-0.5));
    damp = sat(damp+0.371*trim*damp+0.137*lichen*bell(p.y*2.11));
    vec3 moss = mix(vec3(0.019,0.057,0.023),vec3(0.107,0.179,0.037),lichen);
    vec3 base = mix(sandstone,moss,damp);
    base *= 0.891+0.217*trim+0.129*grain.z;
    base *= face * (0.42 + 0.56 * vein.y + 0.52 * grain.z) * (0.56 + 0.82 * grain.y);
    vec3 tRef = vec3(0.0, 1.0, 0.0);
    if (abs(n.y) > 0.8) { tRef = vec3(1.0, 0.0, 0.0); }
    vec3 tangent = normalize(cross(n, tRef));
    vec3 b = cross(n, tangent);
    vec3 rough = normalize(n + 0.69 * (grain.y - 0.5) * tangent + 0.40 * (grain.x - 0.5) * b + 0.18 * (grain.z - 0.5) * vec3(1.0));
    vec3 sun = sunshine();
    float incident = sat(dot(rough, sun));
    vec3 entry = p + sun * ((9.711 - p.y) / sun.y);
    vec4 canopy = mineral(entry.xz*0.51 + vec2(0.137 * sin(phase()), 0.119 * cos(phase())));
    float shaft = smoothstep(-13.71, -9.971, entry.x);
    float cover = (1.0-smoothstep(-3.91,-0.31,entry.x))*(1.0-smoothstep(0.17,4.311,p.x));
    float openSky = mix(0.179,1.0,smoothstep(0.31,0.669,canopy.x+0.211*canopy.y));
    shaft = mix(0.391,1.0,shaft)*mix(0.891,openSky,cover);
    float interior = 1.0 - smoothstep(16.1, 19.9, p.z);
    float eaveY = fract(max(0.0,p.y)/3.211)*3.211;
    float arcade = smoothstep(14.91,16.371,p.z);
    float shade = 1.0-0.84*arcade*smoothstep(2.111,3.091,eaveY);
    float shadeSteps = smoothstep(4.071,5.971,abs(p.x))*(1.0-smoothstep(14.7,16.7,p.z));
    shade *= 1.0-0.917*shadeSteps*bell((fract(p.y/2.691)-0.927)*5.3);
    float bounce = 0.34 + 0.60 * sat(0.59 + n.y);
    vec3 sky = vec3(0.257, 0.293, 0.359) * bounce;
    vec3 c = base * (sky + vec3(0.431, 0.211, 0.079)) * (0.263 + 0.811 * interior);
    c += base * vec3(7.493, 4.311, 2.143) * incident * shaft * (0.24 + 1.32 * sunlight) * interior;
    c += vec3(0.84, 0.38, 0.06) * pow(sat(dot(reflect(ray, rough), sun)), 28.0) * shaft;

    c *= shade*(0.673+0.657*trim);
    if (p.z>16.1 || (p.y<0.55 && p.z>4.5)) {
        vec2 lace = tex * 0.54 + vec2(0.16 * sin(phase()), 0.18 * cos(phase()));
        vec4 whirl = mineral(0.68 * lace);
        float caustA = mineral(lace + 0.22 * whirl.xy).w;
        float caustB = mineral(lace * 1.45 - 0.18 * whirl.yx).w;
        float caustic = pow(sat(caustA * 0.65 + caustB * 0.55), 1.65) * (0.45 + 1.15 * whirl.x);
        float low = (1.0 - smoothstep(0.08, 0.55, p.y)) * smoothstep(4.5, 8.3, p.z);
        float reach = exp(-max(0.0, p.y) * 0.981);
        vec3 aquaCaust = vec3(0.041, 1.131, 0.693) * (0.073 + 2.317 * caustic) * reach * (0.16 + 0.95 * turquoise);
        c += aquaCaust * (pow(1.0-interior,1.71)*smoothstep(0.291,0.717,whirl.x+0.083*whirl.y)+low*interior*0.063);
        if (p.z>16.71) {
            float bay = bell((p.y-0.51)*0.931)*smoothstep(16.71,20.11,p.z);
            c += vec3(0.009,0.161,0.101)*bay*(0.479+0.617*whirl.y+1.741*caustic)*turquoise;
        }
    }
    if (p.x<-3.11 && p.z<14.7) {
        float stoneSun = bell((p.y-0.413*p.z+1.13)*0.317);
        float fold = smoothstep(0.391,0.671,grain.x+0.217*vein.z);
        c += sandstone*stoneSun*fold*(0.153+1.111*sunlight)*shade*face*(1.0-damp);
    }
    return c;
}

vec3 skyAt(vec3 ray) {
    vec3 sun = sunshine();
    float wisps = fbm(ray.xy*vec2(3.91,11.17));
    return vec3(0.173,0.891,1.51)*(0.631+0.491*wisps)+vec3(0.311,0.331,0.241)*pow(sat(dot(ray,sun)),3.7);
}

float modStep(float z) { return 24.0*fract(z/24.0); }
// Clip each staircase strip to its depth interval before stepping through treads.
vec4 stairwell(vec3 eye, vec3 ray, vec4 prior) {
    vec4 hit = prior;
    vec3 normal = vec3(0.0);
    float reach = hit.w;
    float bevel = 0.0;
    float side = polarity(ray.x);
    float vx = max(abs(ray.x),0.00001);
    float vz = max(ray.z,0.00001);
    float offset = 3.211;
    if (side>0.0) { offset = -1.673; }
    for (int i = 0; i<4; i++) {
        float id = float(i);
        float front = 4.211+1.191*id;
        float t = (front-side*eye.x)/vx;
        if (t>reach) { break; }
        float stopT = min(min(reach,t+1.191/vx),(21.117-eye.z)/vz);
        t = max(t,0.0001);
        float ht = 2.691*id;
        for (int j = 0; j<54; j++) {
            if (t>=stopT) { break; }
            vec3 p = eye+t*ray;
            float index = floor((p.z+offset)/0.407);
            float unit = 24.0*fract((index+12.0*id)/24.0);
            float stepN = min(unit,24.0-unit);
            float y = ht+0.379+0.211*stepN;
            if (i==3) { y = 9.471; }
            float next = min(stopT,((index+1.0)*0.407-offset-eye.z)/vz);
            float top = (eye.y-y)/max(-ray.y,0.000001);
            vec3 n = vec3(-side,0.0,0.0);
            if (j!=0) { n = vec3(0.0,0.0,-1.0); }
            float d = t;
            if (p.y>y) {
                if (ray.y<0.0 && top>=t && top<next) {
                    d = top;
                    n = vec3(0.0,1.0,0.0);
                } else { t = next+0.000031; continue; }
            }
            normal = n;
            reach = d;
            vec3 at = eye+d*ray;
            float corner = abs(y-at.y);
            if (n.y>0.5) { corner = min(abs(at.z+offset-index*0.407),abs(abs(at.x)-front)); }
            bevel = 1.0-smoothstep(0.002,0.021,corner);
            break;
        }
    }
    // Broad landing descending from the viewer's left.
    for (int j = 0; j<6; j++) {
        float k = float(j);
        vec3 hi = vec3(-3.211+k*0.791,1.047-0.199*k,4.571-0.11*k-0.527*max(0.0,k-1.0));
        vec3 lo = vec3(-4.271,-0.291,1.311);
        vec3 inv = reciprocal(ray);
        vec3 a = (lo-eye)*inv;
        vec3 b = (hi-eye)*inv;
        vec3 nearP = min(a,b);
        vec3 farP = max(a,b);
        float d = max(max(nearP.x,nearP.y),nearP.z);
        if (d<=0.0 || d>=reach || d>min(min(farP.x,farP.y),farP.z)) { continue; }
        reach = d;
        normal = vec3(0.0,1.0,0.0);
        if (d==nearP.x) { normal = vec3(-polarity(ray.x),0.0,0.0); }
        if (d==nearP.z) { normal = vec3(0.0,0.0,-1.0); }
        vec3 q = eye+ray*d;
        bevel = (1.0-smoothstep(0.003,0.037,hi.x-q.x))*(1.0-smoothstep(0.003,0.027,hi.y-q.y));
    }
    if (reach>=hit.w) { return hit; }
    vec3 p = eye+reach*ray;
    vec2 uv = p.zy;
    if (normal.y>0.5) { uv = p.zx; }
    if (normal.z< -0.5) { uv = p.xy; }
    vec4 grit = mineral(uv*3.71);
    vec3 micro = vec3(grit.x-0.5,grit.z-0.5,grit.y-0.5);
    vec3 chamfer = normalize(normal+0.427*bevel*(vec3(0.271,0.511,-0.497)+micro));
    vec3 c = limestone(p,chamfer,ray,uv,0.0);
    float moss = smoothstep(0.47,0.69,grit.y+0.381*(grit.z-0.5));
    c *= 1.0-0.327*moss;
    if (abs(p.x)>4.18 && abs(normal.x)>0.1) {
        float level = floor((abs(p.x)-4.189)/1.191);
        float lip = smoothstep(0.0,0.119,fract((abs(p.x)-4.191)/1.191));
        float band = fract((p.y-0.379)/2.691);
        float niche = fract((p.z+3.21)/2.441)-0.5;
        float crown = length(vec2(niche,max(0.0,band-0.47)));
        crown += 0.037*abs(cos(8.0*atan(max(0.0,band-0.47),abs(niche)+0.00001)))*smoothstep(0.43,0.571,band);
        float arch = smoothstep(0.407,0.411,crown);
        float post = bell((abs(niche)-0.339)*63.0);
        float inset = 0.51+0.49*smoothstep(0.047,0.217,band);
        float surround = bell((crown-0.361)*51.7)+0.67*bell((crown-0.423)*83.1);
        float rib = bell((band-0.061)*131.0)+0.47*bell((band-0.941)*193.0);
        float shadow = bell((crown-0.329)*31.1)*smoothstep(0.293,0.79,band);
        float framing = smoothstep(0.13,0.27,band)*(1.0-smoothstep(0.87,0.97,band));
        float treatment = 0.86+0.14*lip+1.31*rib;
        treatment += framing*(0.41*arch+0.137*post+0.831*surround-0.57*shadow-0.33);
        c *= mix(1.0,treatment*inset,0.611+0.39*smoothstep(0.0,1.0,level));
    }
    if (p.z<=4.471 && normal.y>0.5 && p.x<0.8) {
        float j = round((1.047-p.y)/0.199)-1.0;
        if (j<0.0) {
            float radial = length(p.xz-vec2(-3.917,3.127));
            c *= 0.211+0.791*smoothstep(0.369,0.541,radial);
        }
        if (j>=0.0 && j<4.0) {
            float shadow = 0.0;
            for (int i = 0; i<20; i++) {
                vec4 bead = texelFetch(rigTex,ivec2(20*int(j)+i,18),0);
                vec2 shift = vec2(0.877,0.421)*bead.w;
                vec2 d = p.xz-bead.xz-shift;
                shadow = max(shadow,exp(-dot(d,d)*0.819/(bead.w*bead.w)));
            }
            float ao = smoothstep(0.0,0.111,p.x-(-3.211+j*0.791));
            float spill = smoothstep(0.47,0.69,grit.x+0.217*grit.z);
            float shaft = smoothstep(-0.371,0.271,p.z+0.717*p.x-1.471+0.039*grit.y);
            float sheen = pow(sat(0.79+0.277*grit.z-0.117*grit.x),21.3);
            c *= (0.21+0.791*ao)*(0.139+0.861*shaft+0.207*spill)*(1.0-0.907*shadow);
            c += vec3(3.73,2.691,1.731)*sheen*(0.27+spill)*shaft*sunlight;
            if (j==0.0) {
                float d = min(length(p.xz-vec2(-2.937,2.903)),length(p.xz-vec2(-2.577,2.811)));
                c *= 0.371+0.629*smoothstep(0.051,0.191,d);
                vec2 spotA = p.xz-vec2(-2.92,2.823);
                vec2 spotB = p.xz-vec2(-2.561,2.711);
                float a = length(spotA*vec2(2.131,0.719));
                float b = length(spotB*vec2(2.131,0.719));
                float spark = 0.891+0.117*sin(13.0*phase());
                float shine = bell(min(a,b)*4.83)*spark;
                c += vec3(1.711,0.611,0.091)*shine*(0.37+1.97*sq(grit.z));
                c += vec3(0.371,0.143,0.019)*bell(d*3.87)*spark;
                c *= 0.073+0.927*smoothstep(0.037,0.147,d);
            }
        }
    }
    if (p.x>4.19 && normal.y<0.31) {
        float z = floor((p.z+offset)/0.407);
        float top = 0.379+0.211*min(modStep(z),24.0-modStep(z));
        c *= 1.0-0.637*bell((p.y-top+0.151)*11.9);
    }
    if (abs(p.x)>4.191) {
        float z = floor((p.z+offset)/0.407);
        float level = floor((abs(p.x)-4.189)/1.191);
        float index = z+level*12.0;
        float top = 0.379+2.691*level+0.211*min(modStep(index),24.0-modStep(index));
        float drop = bell((top-p.y-0.141)*6.91);
        float lip = bell((top-p.y-0.027)*37.71);
        float flight = smoothstep(0.193,0.731,(p.y-2.691*level)*0.417);
        float light = smoothstep(0.211,0.623,grit.y+0.17*grit.x);
        c *= 1.0-0.52*drop+0.51*lip;
        c += vec3(1.917,1.281,0.57)*(0.171+0.83*light)*sunlight*flight*(0.179+0.931*lip+0.731*normal.y);
    }
    if (normal.y<0.5) { c *= 0.681; }
    return vec4(c*(1.0+0.713*bevel),reach);
}

// Lathed stone shafts widen into fluted capitals and stacked collars.
float drum(vec3 p) {
    float y = p.y-1.031;
    float h = fract(y/2.117)*2.117;
    float angle = atan(p.z,p.x+0.000001);
    float flute = 0.5+0.5*cos(14.0*angle+0.73*h);
    float skirt = 1.0-smoothstep(0.117,0.339,h);
    float crown = smoothstep(1.44,1.971,h);
    float lotus = bell((h-1.81+0.137*flute)*7.91);
    float radius = 0.207+0.021*flute+0.103*skirt+0.087*crown+0.063*lotus;
    radius += 0.033*bell((h-0.411)*47.3)+0.039*bell((h-1.441)*33.7);
    float stone = length(p.xz)-radius;
    float stepR = max(abs(p.x),abs(p.z));
    float plate = min(abs(h-0.097)-0.093,abs(h-2.031)-0.091);
    return min(stone,max(stepR-0.357,plate));
}

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);

    vec2 q = ray.xy/(abs(ray.xy)+vec2(max(0.00001,ray.z)));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(40.0,32.0))),ivec2(0),ivec2(79,63));
    if (eye.y<0.001) { cell.y += 64; }
    for (int g = 0; g<3; g++) {
        vec4 words = texelFetch(tilesTex,cell+ivec2(80*g,0),0);
        if (dot(vec4(1.0),words)<0.5) { continue; }
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j < 20; j++) {
                if (bits==0u) { break; }
                int i = 80*g+20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec3 rel = eye-texelFetch(poseTex,ivec2(0,i),0).xyz;
                vec4 u = texelFetch(poseTex,ivec2(1,i),0);
                vec4 v = texelFetch(poseTex,ivec2(2,i),0);
                vec4 w = texelFetch(poseTex,ivec2(3,i),0);
                vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
                vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
                vec3 extent = vec3(u.w,v.w,w.w);
                vec3 invLocal = reciprocal(d);
                vec3 m = -o*invLocal;
                vec3 r = abs(invLocal)*extent;
                vec3 a = m-r;
                vec3 b = m+r;
                float nearT = max(a.x,max(a.y,a.z));
                float farT = min(b.x,min(b.y,b.z));
                if (nearT > 0.0 && nearT < min(farT,best.x)) {
                    if (i==192 || i==225) {
                        float depth = nearT;
                        float anchor = texelFetch(poseTex,ivec2(0,i),0).y;
                        for (int stepIndex = 0; stepIndex<27; stepIndex++) {
                            vec3 local = o+depth*d;
                            float gap = drum(local+vec3(0.0,anchor,0.0));
                            if (gap<0.0019) {
                                best = vec3(depth,float(i),farT-depth);
                                break;
                            }
                            depth += gap*0.579;
                            if (depth>min(farT,best.x)) { break; }
                        }
                    } else {
                        best = vec3(nearT,float(i),farT-nearT);
                    }
                }
            }
        }
    }
    return best;
}

vec4 eaves(vec3 eye, vec3 ray, vec4 prior) {
    vec3 hit = trace(eye,ray,prior.w);
    if (hit.y<0.0) { return prior; }
    vec3 p = eye+ray*hit.x;

    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex,ivec2(0,i),0);
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 rel = p-origin.xyz;
    vec3 q = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    vec3 size = vec3(u.w,v.w,w.w);
    vec3 st = q/size;
    float key = origin.w;

    vec3 edge = size-abs(q);
    vec3 normal = u.xyz*polarity(q.x);
    if (edge.y < edge.x) { normal = v.xyz*polarity(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*polarity(q.z); }

    vec2 tex = p.xy;
    if (edge.x<min(edge.y,edge.z)) { tex = p.zy; }
    if (edge.y<min(edge.x,edge.z)) { tex = p.xz; }
    float fret = 0.0;
    float rebate = 0.0;
    float raised = 0.0;
    if (i==192 || i==225) {
        vec3 local = vec3(q.x,p.y,q.z);
        vec2 s = vec2(0.002,-0.002);
        vec3 grad = s.xyy*drum(local+s.xyy)+s.yyx*drum(local+s.yyx)+s.yxy*drum(local+s.yxy)+s.xxx*drum(local+s.xxx);
        normal = normalize(u.xyz*grad.x+v.xyz*grad.y+w.xyz*grad.z+vec3(0.0,0.0,0.0000001));
        tex = vec2(atan(q.z,q.x+0.000001)*0.397,p.y);
        float y = p.y-1.031;
        float h = fract(y/2.117)*2.117;
        float az = atan(q.z,q.x+0.00001);
        float ridge = 0.5+0.5*cos(13.0*az+1.37*sin(3.17*h));
        float flute = smoothstep(0.239,0.37,h)*(1.0-smoothstep(1.389,1.531,h));
        float petal = bell((h-1.77+0.117*ridge)*10.11);
        rebate = flute*ridge*0.391+0.391*petal;
        raised = bell((h-1.53)*61.1)+bell((h-1.47)*41.7)+bell((h-0.171)*37.3);
        fret = sin(14.0*az)*flute+2.0*petal;
    } else {
        float curb = max(abs(st.x),abs(st.z));
        float nearEdge = 1.0-smoothstep(0.013,0.031,min(edge.y,max(edge.x,edge.z)));
        float trim = min(1.0,abs(st.y));
        float bead = bell((trim-0.713)*9.11);
        float k = tex.x*5.43+0.113;
        float leaf = abs(fract(k)-0.5);
        float profile = 0.617+0.279*cos(leaf*6.283);
        fret = (0.27+0.69*trim)*cos(6.283*k);
        rebate = bell((st.y+profile)*12.1)*0.811;
        raised = bead+0.391*nearEdge*curb;
    }
    vec3 carved = normalize(normal+vec3(0.317*fret,-0.491*rebate+0.373*raised,0.057*fret));
    vec3 c = limestone(p,carved,ray,tex,1.0);
    float trim = smoothstep(0.81,0.951,max(abs(st.x*st.z),max(abs(st.y*st.z),abs(st.x*st.y))));
    c *= (0.717+0.831*trim+0.731*raised)*(0.943+0.117*normal.y)*(1.0-0.619*rebate);
    if (key==3.0) { c *= 1.291; }
    if (key==4.0) {
        c = limestone(p,normal,ray,tex,0.0);
        float base = length(p.xz-vec2(2.155,4.931));
        c *= 0.459+0.541*smoothstep(0.311,0.537,base);
        c *= 0.681+0.831*bell((q.y-0.439)*44.1)-0.51*bell((q.y-0.397)*27.1);
    }
    return vec4(c,hit.x);
}

vec4 rigging(vec3 ray, vec4 bg, int mirror, float clipT) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    float nearest = bg.a+clipT;
    vec3 eye = camera();
    if (mirror>0) { eye.y = -eye.y; cell.y += 46; }
    vec3 normal = vec3(0.0,1.0,0.0);
    vec3 point = vec3(0.0);
    float seed = 0.0;
    int kind = -1;
    vec4 floret = vec4(0.0);
    float leafLight = 0.0;
    vec3 axisX = normalize(vec3(ray.z,0.0,-ray.x));
    vec3 axisY = cross(ray,axisX);
    uint groups = uint(texelFetch(groupsTex,cell,0).x);
    for (int groupIndex = 0; groupIndex<21; groupIndex++) {
        if (groups==0u) { break; }
        int i = int(floatBitsToUint(float(groups & (~groups+1u)))>>23u)-127;
        groups = groups & (groups-1u);
        vec4 words = texelFetch(binsTex,cell+ivec2(56*i,0),0);
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                int k = 20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 a = texelFetch(rigTex,ivec2(k,2*i),0);
                vec4 b = texelFetch(rigTex,ivec2(k,2*i+1),0);
                a -= vec4(eye,0.0);
                b -= vec4(eye,0.0);
                float tip = b.w;
                if (i<8) {
                    float f = 0.147;
                    if (i==1) { f = 0.317; }
                    vec4 centre = 0.5*(a+b);
                    a = mix(centre,a,f);
                    b = mix(centre,b,f);
                }

                vec3 axis = b.xyz-a.xyz;
                vec3 proj = axis-ray*dot(ray,axis);
                float s = sat(-dot(proj,a.xyz)/max(0.000001,dot(proj,proj)));
                vec3 c = a.xyz+s*axis;
                float d = dot(ray,c);
                float w = mix(a.w,tip,s);
                if (i>=2 && i<8) { w *= 1.0-0.217*sq(2.0*s-1.0); }
                vec3 delta = ray*d-c;
                float h = w*w-dot(delta,delta);
                if (h>0.0 && d-w < nearest && d > 0.1) {
                    float identity = hashCell(vec2(float(i),float(k)));
                    vec4 relief = vec4(0.0);
                    float flesh = 0.0;
                    float hit = d-sqrt(h);
                    if (i<10 || i>=18) {
                        vec2 uv = vec2(dot(delta,axisX),dot(delta,axisY))/max(w,0.00001);
                        float turnA = identity*6.28;
                        if (i==8) { uv.y *= 1.77; }
                        if (i==9 && k>=2) {
                            vec2 shard = turn(uv,0.931*(identity-0.5));
                            uv = vec2(shard.x,shard.y*3.173);
                        }
                        if (dot(uv,uv)>1.0) { continue; }
                        vec2 local = turn(uv,turnA);
                        float variant = min(8.0,floor(identity*9.0));
                        relief = petal(local,variant);
                        if (relief.x<0.0) { continue; }
                        hit = d-w*min(1.0,relief.x);
                        if (i==8 || (i==9 && k>=2)) { hit = mix(d,hit,0.417); }
                    } else if (k>1 && (k-2)%13>0 && (k-2)%13!=2) {
                        vec3 leafy = eye+ray*hit;
                        vec2 leaf = canopyLeaf(leafy,identity);
                        if (leaf.x<0.0) { continue; }
                        flesh = leaf.y;
                        hit += w*(0.13-0.27*leaf.x);
                    }
                    if (hit < nearest && hit>clipT) {
                        nearest = hit;
                        normal = normalize(ray*hit-c+vec3(0.0,0.000001,0.0));
                        point = eye+ray*hit;
                        seed = identity;
                        floret = relief;
                        if (i==9 && k==0) { seed = 0.17; }
                        if (i==9 && k==1) { seed = 0.97; }
                        leafLight = flesh;
                        kind = i;
                        if (i>=18) { kind = 2; }
                        if (i>=10 && i<18 && (k<=1 || (k-2)%13==0 || (k-2)%13==2)) { kind = 20; }
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }
    if (kind<10) { return vec4(garland(point,normal,seed,kind,floret),nearest-clipT); }
    vec4 grain = mineral(point.xy*8.0+point.z*vec2(0.47,3.711));
    float wrap = sat(0.5+0.5*dot(normal,sunshine()));
    float glow = smoothstep(0.19,0.79,normal.y+0.317*grain.y);
    vec3 tint = vec3(0.431,0.279,0.091);
    if (kind==20) {
        tint *= (0.191+grain.x)*vec3(0.691,0.541,0.411);
        tint *= 0.67+0.59*cos(67.13*point.x+31.7*point.z+2.71*grain.x+3.11*sin(point.y*2.73));
    } else {
        tint = mix(vec3(0.019,0.051,0.003),vec3(0.117,0.253,0.017),sat(0.719*seed+grain.x-0.371));
        tint *= (0.477+glow*1.337)*(0.319+grain.y*grain.y*3.51);
        tint *= 0.871+0.489*leafLight;
        tint += vec3(0.139,0.129,0.017)*sq(glow)*leafLight;
    }
    vec3 c = tint*(0.371+3.211*wrap*wrap+1.171*glow);
    return vec4(c,nearest-clipT);
}

// Recessed courts and cusped sandstone openings. A column has a flared foot,
// incised shaft, bell capital and springing, repeated on deeper galleries.
float pierRadius(float y) {
    float radius = 0.127+0.017*cos(y*2.731);
    radius += 0.071*(1.0-smoothstep(0.47,0.611,y));
    radius += 0.093*(1.0-smoothstep(0.113,0.211,y));
    radius += 0.097*smoothstep(1.371,1.717,y);
    radius += 0.039*bell((y-0.51)*44.1)+0.057*bell((y-1.651)*29.11);
    return radius;
}
float opening(vec2 q) {
    float x = abs(q.x);
    float y = q.y;
    float col = 1.263-x-pierRadius(y);
    float rise = max(y-1.891,0.0);
    if (rise<=0.0) { return col; }
    float a = atan(rise,x+0.000001);
    float crown = 1.027-0.103*abs(cos(9.0*a))+0.037*bell((a-1.571)*14.3);
    return min(col,crown-length(vec2(x,rise)));
}

// A pierced sandstone screen between the pilasters. Test the front
// and rear of each angled aperture to preserve the thickness of the cut.
float aperture(vec2 q) {
    vec2 a = abs(fract(q)-vec2(0.5));
    float diamond = a.x+a.y-0.371;
    float circle = abs(length(a)-0.263)-0.041;
    float petal = abs(length(a-vec2(0.211))-0.153)-0.047;
    return min(diamond,max(circle,petal));
}

vec4 fretwork(vec3 eye, vec3 ray, vec4 hit) {
    float t = (16.317-eye.z)/max(ray.z,0.00001);
    if (t<=0.0 || t>=hit.w) { return hit; }
    vec3 p = eye+ray*t;
    if (abs(p.x)>3.97 || p.y<3.311 || p.y>10.141) { return hit; }
    float tier = floor((p.y-0.131)/3.211);
    float h = p.y-3.211*tier;
    if (h<0.131 || h>0.493) { return hit; }
    vec2 scale = vec2(3.839,5.649);
    vec2 x = vec2(p.x,h-0.127)*scale;
    float f = aperture(x);
    float g = aperture(x+ray.xy*scale*0.059/max(ray.z,0.001));
    if (f<0.0 && g<0.0) { return hit; }
    vec3 n = normalize(vec3(0.517*cos(6.283*x.x),0.611*sin(6.283*x.y),-1.0));
    vec3 c = limestone(p,n,ray,p.xy,1.0);
    c *= (0.417+0.681*smoothstep(-0.03,0.019,f))*(0.639+1.137*bell((f-0.041)*29.7));
    return vec4(c,t);
}

vec4 court(vec3 eye, vec3 ray, float limit) {
    float depth = limit;
    vec3 c = vec3(0.0);
    for (int i = 0; i<5; i++) {
        float k = float(i);
        float z = 16.731+2.141*k;
        float t = (z-eye.z)/max(0.00001,ray.z);
        if (t>=limit) { break; }
        if (t<0.0) { continue; }
        vec3 p = eye+ray*t;
        float width = 3.911;
        if (i>=1) { width = 9.311; }
        float merlon = 0.231*sqrt(max(0.0,1.0-sq((fract(p.x*1.617)-0.5)*2.211)));
        if (abs(p.x)>width || p.y>9.711+(0.317+merlon)*smoothstep(0.0,1.0,k)) { continue; }
        float ly = max(0.0,p.y);
        float tier = min(2.0,floor(ly/3.211));
        float y = ly-tier*3.211;
        float col = clamp(floor(p.x/2.526+0.5),-1.0,1.0);
        if (i>=1) { col = floor(p.x/2.526+0.5); }
        vec2 q = vec2(p.x-col*2.526,y);
        float arch = opening(q);
        vec3 n = vec3(0.0,0.0,-1.0);
        float carved = 0.0;
        bool wing = abs(p.x)>3.91 && i>=1;
        if (wing) {
            q = vec2(q.x*1.417,y-0.31);
            arch = opening(q);
            if (y<0.291) { arch = -0.37; }
        } else if (i>=2 && tier==2.0) { arch = -0.51; }
        if (i==4) { arch = -0.51; }
        if (arch>0.0) {
            vec2 walk = ray.xy;
            vec2 stretch = vec2(1.0);
            if (wing) { stretch.x = 1.417; }
            walk *= stretch;
            vec2 farP = q+walk*(0.491/ray.z);
            if (opening(farP)>0.0) { continue; }
            float lo = 0.0;
            float hi = 0.491/ray.z;
            for (int j = 0; j<5; j++) {
                float s = (lo+hi)*0.5;
                if (opening(q+s*walk)>0.0) { lo=s; } else { hi=s; }
            }
            t += hi;
            p = eye+ray*t;
            vec2 at = q+hi*walk;
            float h = opening(at);
            vec2 grad = vec2(opening(at+vec2(0.011,0.0))-h,opening(at+vec2(0.0,0.011))-h);
            n = normalize(vec3(grad*stretch,-0.00031));
            carved = 1.0;
        } else if (i<4) {
            float offset = abs(q.x)-1.263;
            if (y<1.891) {
                n = normalize(vec3(polarity(q.x)*offset/pierRadius(y),0.0,-1.0));
            }
            float band = abs(arch+0.119);
            float relief = bell(band*41.11)+0.619*bell((band-0.069)*87.1);
            n = normalize(n+vec3(0.39*relief*polarity(q.x),0.417*bell((y-1.571)*24.0)*(0.5+0.5*cos(q.x*26.0))-0.31*relief,0.0));
            if (y>1.431 || y<0.411) { carved = 1.0; }
        }
        if (t>=limit) { continue; }
        vec2 tex = p.xy+vec2(0.61,0.047)*p.z;
        c = limestone(p,n,ray,tex,carved);
        if (i>0) { c *= 0.711; }
        float shaft = 0.571+0.431*bell((abs(q.x)-1.263)*11.71);
        float upper = smoothstep(1.57,2.111,y);
        c *= mix(shaft,1.0,upper);
        float flower = bell((length(vec2(abs(q.x)-0.817,y-2.671))-0.097)*53.1);
        float ribs = bell((abs(q.x)-1.173)*87.1)+0.617*bell((abs(q.x)-1.279)*49.1);
        c *= 0.717+0.311*flower+0.619*ribs;
        if (i>1) { c += vec3(0.003,0.091,0.073)*turquoise*bell((p.y-0.971)*0.971); }
        float rim = bell((arch+0.037)*73.17)+0.591*bell((arch+0.131)*81.17);
        c *= 1.0+rim*0.931;
        c *= 1.0-0.61*bell((y-2.931)*13.111);
        if (i==0) { c *= 1.417; }
        if (wing) {
            float niche = 0.477+0.523*smoothstep(0.031,0.217,abs(arch));
            float small = abs(fract(3.11*p.x)-0.5);
            float bead = bell((y-0.177)*27.11)+bell((y-2.971)*41.3);
            vec4 chip = mineral(tex*2.311);
            float flare = 0.31+0.691*smoothstep(0.31,0.71,chip.x+0.19*chip.z);
            float masonry = hashCell(floor(tex*vec2(1.17,2.31)));
            vec3 buff = vec3(0.581,0.297,0.117)*(0.391+0.611*flare)*niche*(0.311+0.691*chip.z+0.31*masonry);
            if (i==1) {
                float molding = bell((abs(arch)-0.161)*24.3);
                float rosette = cos(37.31*p.x+17.3*p.y);
                float rimLight = 0.53+0.479*rosette;
                float screen = bell((y-2.573)*3.73);
                c += buff*(0.86+bead*(1.43+2.11*small)+molding*(0.71+0.93*rimLight));
                c *= 1.0-0.51*screen*rimLight;
            }
            if (i>1) { c += buff*0.217; }
            c *= 0.641+0.361*mineral(tex*1.71).y+0.413*bell((y-0.311)*23.17);
        }
        depth = t;
        break;
    }
    if (depth>=limit) { c = skyAt(ray); }
    return vec4(c,depth);
}

vec4 vista(vec3 eye, vec3 ray, float limit) {
    vec4 hit = stairwell(eye,ray,vec4(vec3(0.0),limit));
    hit = eaves(eye,ray,hit);
    if (eye.z+ray.z*hit.w>=16.731) {
        vec4 wall = court(eye,ray,hit.w);
        if (wall.w<hit.w || hit.w>=limit) { hit = wall; }
    } else if (hit.w>=limit) { hit = vec4(skyAt(ray),limit); }
    return fretwork(eye,ray,hit);
}

// Paired diyas on the landing, polished lower bowl with a pool of oil.
vec3 lamp(float k) {
    return vec3(-2.937+0.360*k,0.848,2.903-0.092*k);
}
vec4 lamps(vec3 eye, vec3 ray, vec4 hit) {
    vec4 nearest = hit;
    vec3 light = vec3(0.0);
    for (int j = 0; j<2; j++) {
        float id = float(j);
        vec3 base = lamp(id);
        vec3 o = eye-base;
        float nearT = dot(-o,ray);
        if (nearT>nearest.w+0.43 || length(o+ray*nearT)>0.391) { continue; }
        vec3 centre = vec3(0.0,0.091,0.0);
        vec3 scale = vec3(1.0,1.381,1.0);
        vec3 d = scale*ray;
        vec3 v = scale*(o-centre);
        float a = dot(d,d);
        float b = dot(d,v);
        float disc = b*b-a*(dot(v,v)-0.134*0.134);
        if (disc>=0.0) {
            float t = (-b-sqrt(disc))/a;
            float cap = (centre.y-o.y)/min(ray.y,-0.00001);
            float t1 = (sqrt(disc)-b)/a;
            bool inside = t<cap;
            t = max(t,cap);
            if (t<t1 && t>0.0 && t<nearest.w) {
                vec3 pt = o+ray*t;
                vec3 n = normalize((pt-centre)*scale*scale);
                float lip = bell((pt.y-0.081)*157.0)+bell((pt.y-0.031)*219.0);
                vec3 patina = vec3(0.641,0.191,0.053)*(0.121+lip*1.317+1.317*pow(sat(dot(n,sunshine())),11.0));
                if (inside) { patina = vec3(0.117,0.031,0.009)+vec3(2.111,0.651,0.191)*smoothstep(0.113,0.124,length(pt.xz)); }
                float angle = atan(pt.x,pt.z+0.000001);
                float dotwork = bell((pt.y-0.061-0.005*cos(19.0*angle))*291.0);
                patina += vec3(0.791,0.271,0.063)*dotwork;
                if (!inside) {
                    vec3 reflected = reflect(ray,n);
                    float glint = bell(5.711*(reflected.x+0.37))*bell(3.971*(reflected.y+0.27));
                    patina *= (0.111+1.091*mineral(pt.xy*17.11+pt.zy*11.31).y)*(0.173+0.591*lip+2.53*glint);
                    patina += vec3(7.931,3.47,0.93)*glint*(0.47+lip);
                }
                nearest = vec4(patina,t);
            }
        }
        vec3 fire = o-vec3(0.011,0.137,-0.011);
        float depth = dot(-fire,ray);
        vec3 rel = fire+depth*ray;
        float flicker = sin(13.0*phase()+id*4.21)+0.57*sin(19.0*phase());
        if (depth<nearest.w+0.219) {
            float visibility = smoothstep(-0.219,0.027,nearest.w-depth);
            rel.x -= 0.111*rel.y*flicker;
            float radius = max(0.003,0.011-0.131*rel.y);
            float hot = dot(rel.xz,rel.xz)/(radius*radius)+sq(rel.y/(0.057+0.007*flicker));
            light += vec3(13.771,7.711,2.911)*exp(-hot*0.719)*smoothstep(-0.046,-0.027,rel.y)*visibility;
            light += vec3(0.797,0.131,0.007)*exp(-dot(rel,rel)*101.91)*visibility;
        }
    }
    return vec4(nearest.rgb+light,nearest.w);
}

// Refract a ray into the basin and intersect the submerged treads.
// Extinction is based on the actual water path to the first stone.
vec3 trough(vec3 p, vec3 ray, vec3 n, vec4 m, float t) {
    vec3 d = refract(ray,n,0.7502);
    float limit = 3.713/max(0.061,-d.y);
    float ledge = 0.0;
    float up = 0.0;
    vec3 inv = reciprocal(d);
    for (int j = 0; j<7; j++) {
        float k = float(j);
        vec3 lo = vec3(-4.31,-3.9,-0.67);
        vec3 hi = vec3(1.171+0.391*k,-0.163-0.241*k,4.237+0.831*k);
        vec3 a = (lo-p)*inv;
        vec3 b = (hi-p)*inv;
        vec3 front = min(a,b);
        vec3 back = max(a,b);
        float nearT = max(front.x,max(front.y,front.z));
        if (nearT>0.0 && nearT<limit && nearT<min(back.x,min(back.y,back.z))) {
            ledge = 1.0;
            limit = nearT;
            up = step(max(front.x,front.z),front.y);
        }
    }
    vec3 q = p+limit*d;
    float clear = exp(-0.351*limit);
    vec4 grain = mineral(q.xz*2.41+vec2(q.y));
    vec2 coord = q.xz+q.y*vec2(-0.419,0.371);
    vec2 uv = coord*0.673+0.069*m.xy+vec2(0.18*sin(t),0.14*cos(t));
    vec2 backwash = coord*0.973-m.yx*0.079+vec2(-0.14*cos(t),0.16*sin(t));
    float web = pow(sat(mineral(uv).w*1.543+mineral(backwash).w*0.419),1.41);
    float sky = 0.297+0.703*smoothstep(0.117,0.779,m.x+0.317*grain.x);
    float sand = 0.317+0.641*grain.x+0.357*grain.z;
    float seep = 0.291+0.709*up;
    float reach = exp(-0.149*max(q.z-3.37,0.0));
    ledge *= 1.0-smoothstep(4.61,8.97,q.z+0.719*(m.x-0.5));
    vec3 abyss = mix(vec3(0.007,0.051,0.057),vec3(0.003,0.431,0.373),turquoise);
    vec3 stone = vec3(0.067,0.271,0.163)*sand*seep;
    stone += vec3(1.63,4.717,1.379)*web*seep*sky*(0.571+0.611*turquoise);
    stone *= mix(vec3(1.0),vec3(0.271,1.291,1.131),turquoise);
    return abyss*(0.371+0.571*reach+0.093*web)+clear*ledge*reach*stone;
}
vec3 airy(vec3 color, vec3 eye, vec3 ray, float depth) {
    float t = phase();
    vec3 light = sunshine();
    float span = min(depth,21.7);
    float shafts = 0.0;
    float diffuse = 0.0;
    vec2 wind = vec2(0.071*sin(t),0.031*cos(t));
    vec2 start = eye.xz+light.xz*((9.71-eye.y)/light.y);
    vec2 walk = ray.xz-light.xz*(ray.y/light.y);
    for (int j = 0; j<13; j++) {
        float d = span*(float(j)+0.5)/13.0;
        float h = eye.y+ray.y*d;
        if (h<=0.51) { break; }
        vec2 entry = start+walk*d;
        float height = smoothstep(0.51,5.11,h);
        diffuse += height*smoothstep(-6.11,-2.17,-abs(entry.x+9.471));
        float weight = bell((entry.x+9.071)*0.413)*bell((entry.y-7.913)*0.331);
        if (weight<0.000071) { continue; }
        vec4 a = mineral(0.411*entry+wind);
        float gap = smoothstep(0.51,0.719,0.841*a.x+0.257*a.y+0.037*a.z);
        shafts += weight*gap*height;
    }
    vec3 lightPath = vec3(1.611,1.017,0.419)*shafts+vec3(0.073,0.057,0.041)*diffuse;
    return color+lightPath*sunlight*span*0.01871;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float level = min(71.0,eye.y/max(0.00001,-ray.y));
    vec4 hit = vista(eye,ray,level);
    hit = rigging(ray,hit,0,0.0);
    if (ray.x<0.0) { hit = lamps(eye,ray,hit); }
    vec3 c = hit.rgb;
    if (hit.w>=level && level<71.0) {
        vec3 p = eye+level*ray;
        float t = phase();
        vec4 m = mineral(p.xz*0.711+vec2(0.171*cos(t),0.111*sin(t)));
        vec4 s = mineral(p.xz*vec2(0.311,2.317)-vec2(0.071*cos(t),0.137*sin(t)));
        vec3 n = normalize(vec3(0.013*(m.x-0.5),1.0,0.023*(s.x-0.5)));
        vec3 r = reflect(ray,n);
        r.y = max(0.001,r.y);
        r.z = max(0.0001,r.z);
        r = normalize(r);
        float cut = eye.y/r.y;
        vec3 src = vec3(eye.x,-eye.y,eye.z)+r*cut+vec3(0.0,0.0001,0.0);
        vec3 reflected = vec3(0.019,0.217,0.183);
        if (cut<71.0 && src.z<25.301) {
            vec4 other = vista(src,r,71.0-cut);
            reflected = rigging(r,other,1,cut).rgb;
        }
        float fresnel = 0.017+0.811*pow(sat(1.0+dot(n,ray)),3.937);
        vec3 pool = trough(p,ray,n,m,t);
        c = mix(pool,reflected*vec3(0.633,0.917,1.091),fresnel);
    }
    return vec4(airy(c,eye,ray,hit.w),hit.w);
}

void main() { fragColor = draw(v_texCoord); }

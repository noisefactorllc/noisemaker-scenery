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

float tau() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    float z = 4.17*approach-2.577;
    return vec3(-1.297+0.571*(travel-0.5)-0.307*z+0.131*sin(2.0*t),1.701+0.671*altitude+0.056*sin(8.0*t),z);
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.67,1.49,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.241);
    p = turn(p,0.019*sin(2.0*t)-0.016*cos(t));
    vec2 yz = turn(vec2(p.y,0.949-0.316*tall),0.017+0.121*(0.5-altitude)+0.043*cos(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.131-0.134*(travel-0.5)-0.219*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec4 strata(vec2 p) {
    vec2 q = vec2(log((19.0+p.x)/13.0)/0.004212,(p.y+21.3)/0.15957)-vec2(0.5);
    q = clamp(q,vec2(0.0),vec2(660.99,358.99));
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
float faceX(float z) {
    return 4.331-0.307*z;
}
// Each excavated hall uses the local vertical, a face parallel to the
// cliff and a common bay width. Windows and doorways run into the rock.
vec4 bay(float x, float y, float z) {
    vec4 b = vec4(0.0,0.841,4.411,2.617);
    if (z > 15.47) {
        b = vec4(-1.121,-0.719,3.631,2.317);
        if (y > 3.743) { b = vec4(-0.431,4.617,4.641,2.491); }
        if (y < -2.171) { b = vec4(-1.441,-6.641,3.371,2.49); }
    }
    if (z > 37.831) { b = vec4(0.731,1.471,4.971,2.841); }
    return b;
}
vec3 sdf(vec3 p) {
    float x = p.x-faceX(p.z);
    vec4 r = vec4(-11.41,faceX(p.z)-2.14,0.0,0.0);
    if (x < -4.71 || p.y < -0.61 || p.z > 11.71 || p.y > 6.1) { r = strata(p.zy); }
    float west = p.x-r.x;
    float river = p.y+17.01;
    float rock = min(west,river);
    float mat = 1.0;
    if (river < west) { mat = 2.0; }
    if (p.y > 32.31) { return vec3(3.1,1.0,0.0); }
    float east = r.y-p.x;
    if (p.z < 12.831) {
        east = max(east,min(12.831-p.z,min(p.y+0.31,0.731-x)));
    }
    if (p.z > 9.741 && p.z < 59.0) {
        float stepBack = min(1.71,min(p.z-9.741,59.0-p.z));
        float support = max(-x-0.817*stepBack,max(p.y-8.71,-16.719-p.y));
        east = min(east,support);
    }
    if (p.y > 6.17 && p.z > 6.71) {
        float lid = max(6.71-p.z,max(6.17-p.y,r.y-p.x-0.71-2.417*(r.w-0.341)));
        east = min(east,lid);
    }
    if (x < -5.17 || p.z > 76.0 || p.y < -10.71 || p.y > 13.91) {
        if (east < rock) { return vec3(east,1.0,0.0); }
        return vec3(rock,mat,0.0);
    }

    float edge = -x-3.671+0.131*sin(p.z*1.619)-0.115*cos(p.z*2.61);
    float ledge = max(edge,p.z-11.69);
    float w = clamp(floor((p.z-4.617)/0.483),0.0,6.0);
    float h = 0.149*w;
    float riser = 4.617+(w+1.0)*0.483;
    float stair = min(p.y-h,max(riser-p.z,p.y-h-0.149));
    if (w > 5.5) { stair = p.y-h; }
    float trail = max(ledge,stair);
    if (p.y < 0.761 && p.z < 14.0 && x < -1.41) {
        vec4 s = strata(p.zy);
        float offset = 0.471*(s.z-0.43)+0.14*(s.w-0.43);
        float base = max(p.z-12.71,max(edge-0.813+0.319*p.y+offset,p.y+0.261+0.41*offset));
        if (base < rock) { rock = base; mat = 1.0; }
    }
    if (trail < rock) { rock = trail; mat = 3.0; }
    vec4 b = bay(x,p.y,p.z);
    float start = 4.91;
    float end = 14.371;
    if (p.z > 15.47) { start = 16.611; end = 36.741; }
    if (p.z > 37.831) { start = 39.81; end = 57.71; }
    float rim = max(start-p.z,p.z-end);
    vec3 q = vec3(x-b.x,p.y-b.y,wrap(p.z-start-0.391,b.w));
    float apron = max(rim-0.741,max(-q.x-0.876,abs(q.y+0.351)-0.361));
    float entab = max(rim-0.213,max(-q.x-0.561,abs(q.y-b.z-0.167)-0.341));
    float cut = max(rim,max(abs(q.y-b.z*0.5)-b.z*0.5, q.x-4.171));
    east = max(east,-cut);
    float nearGate = max(rim-0.441,abs(q.y-0.5*b.z)-0.5*b.z-0.621);
    east = max(east,min(-nearGate,-q.x+0.31));
    float gap = abs(q.z)-0.5*b.w;
    float portal = length(vec2(gap,max(q.y-1.517,0.0)))-0.689;
    float niche = max(portal,max(q.x-6.217,max(-q.y,rim)));
    east = max(east,-niche);
    if (east < rock) { rock = east; mat = 1.0; }
    if (min(apron,entab) < rock) { rock = min(apron,entab); mat = 4.0; }
    float key = 0.0;
    if (q.x > 3.41 && rim < 0.0 && q.y > -0.01 && q.y < 2.7) {
        float carved = max(max(abs(portal-0.087)-0.079,abs(q.x-4.121)-0.131),-q.y);
        if (carved < rock) { rock = carved; mat = 4.0; }
    }
    if (rim < 1.231 && q.y > -0.91 && q.y < b.z+0.941) {
        float radius = 0.214+0.073*sq(1.0-q.y/b.z);
        float capital = min(q.y,b.z-0.93-q.y);
        radius += (1.0-smoothstep(0.037,0.431,capital))*0.129;
        radius += 0.071*bell(27.31*(capital-0.341))+0.037*bell(44.1*(capital-0.471));
        float col = length(q.xz)-radius;
        float foot = box(q-vec3(0.0,0.121,0.0),vec3(0.411,0.139,0.411));
        float head = box(q-vec3(0.0,b.z-1.021,0.0),vec3(0.453,0.141,0.453));
        float pillar = min(min(foot,head),max(col,max(-q.y,q.y-b.z+0.91)));
        float u = abs(q.z)-b.w*0.5;
        float v = q.y-b.z+1.19;
        float barrel = length(vec2(u,max(v,0.0)));
        float arch = max(abs(q.x)-0.341,max(-v-0.041,0.391*b.w-barrel));
        arch = max(arch,q.y-b.z);
        float trim = max(abs(q.x)-0.421,max(abs(barrel-0.421*b.w)-0.047,-v));
        float shell = max(rim,min(pillar,min(arch,trim)));
        if (shell < rock) { mat = 4.0; rock = shell; key = capital; }
        vec3 lamp = vec3(q.x-1.041,q.y-b.z+1.371,u);
        float pot = length(lamp*vec3(1.0,1.421,1.0))-0.213;
        float thread = max(length(lamp.xz)-0.024,abs(lamp.y-0.781)-0.761);
        float fire = max(rim,min(pot,thread));
        if (fire < rock) { rock = fire; mat = 5.0; key = lamp.y; }
    }
    return vec3(rock,mat,key);
}

// The cliffs are height fields in ZY. When the sight line leaves the
// galleries, switch to bracketing and refining the bank intersection.
// A lower bound on advance avoids pinning the ray to a grazing ridge.
vec2 valley(vec3 p) {
    vec2 limits = strata(p.zy).xy;
    float r = p.y+17.01;
    float side = min(p.x-limits.x,limits.y-p.x);
    if (r < side) { return vec2(r,2.0); }
    return vec2(side,1.0);
}
vec4 hitWorld(vec3 eye, vec3 ray) {
    if (ray.x+ray.z*0.307 < -0.121 && eye.x-faceX(eye.z) < -4.817) {
        float z = 2.03;
        float pre = z;
        for (int k = 0; k < 67; k++) {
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
            z += clamp(s.x*0.72,0.461+0.031*z,2.53+0.063*z);
        }
        return vec4(230.0,0.0,0.0,0.0);
    }
    float d = 1.281;
    float lo = d;
    for (int i = 0; i < 116; i++) {
        vec3 p = eye+d*ray;
        if (p.y > 31.91 || p.z > 149.0) { break; }
        vec3 h = sdf(p);
        bool gorge = p.x-faceX(p.z) < -5.121 || p.z > 62.31 || p.y > 12.1;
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
        float stepLength = max(0.0047+d*0.00147,h.x*0.877);
        if (p.z < 3.41 && p.y > 0.0) {
            float reach = 3.51-p.z;
            if (ray.y < -0.001) { reach = min(reach,p.y/(-ray.y)); }
            stepLength = max(stepLength,reach*0.93);
        }
        if (gorge) { stepLength = clamp(0.61*h.x,0.296+0.019*d,1.671+0.049*d); }
        d += stepLength;
    }
    return vec4(230.0,0.0,0.0,0.0);
}

vec3 keyLight() { return normalize(vec3(-0.761,0.441,0.681)); }
vec3 sky(vec3 d, float t) {
    vec2 s = d.xy/max(0.063,d.z);
    float g = fbm(s*vec2(2.141,7.31)+vec2(0.071*sin(t),0.061*cos(t)));
    float n = fbm(s*14.671+vec2(0.97*g));
    float sun = length(d-keyLight());
    vec3 c = mix(vec3(0.981,0.671,0.429),vec3(0.167,0.161,0.25),smoothstep(0.09,0.49,d.y));
    c *= 0.3+0.631*g+0.371*n;
    c += vec3(0.817,0.347,0.131)*smoothstep(0.551,0.78,0.61*g+0.39*n);
    c += vec3(1.141,0.761,0.341)*exp(-2.271*sun);
    c += vec3(3.71,1.971,0.871)*exp(-7.611*sun);
    float az = s.x+0.031*sin(s.x*37.0);
    for (int ridge = 0; ridge < 4; ridge++) {
        float f = float(ridge);
        float terrace = fbm(vec2(az*4.7,11.0+9.717*f));
        float peak = 0.149+0.046*terrace-0.079*f+floor(terrace*6.0)*0.009+terrace*0.073+0.071*abs(s.x);
        float veil = smoothstep(peak-0.002,peak+0.001,s.y);
        vec3 rock = vec3(0.819,0.417,0.291)*(1.0-0.177*f);
        c = mix(rock*(0.731+0.25*noise2(s*71.7)),c,veil);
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
    float d = 0.071;
    float sh = 1.0;
    for (int i = 0; i < 10; i++) {
        vec3 v = p+l*d+n*(0.029+0.00031*dist);
        float h = sdf(v).x;
        sh = min(sh,13.7*h/d);
        if (sh < 0.001 || d > 16.3) { break; }
        d += clamp(h,0.031,2.43);
    }
    return sat(sh);
}
vec3 river(vec3 p, vec3 ray, float t) {
    float a = fbm(p.xz*vec2(0.731,3.71)+vec2(0.73*cos(t),0.71*sin(t)));
    float g = noise2(p.xz*4.313);
    float line = bell(15.711*(ray.x+0.554+0.131*(g-0.5)));
    vec3 water = mix(vec3(0.013,0.041,0.063),vec3(0.041,0.097,0.12),a);
    return water+vec3(4.31,2.531,0.711)*sq(line)*smoothstep(0.431,0.691,a+0.131*g);
}
vec3 stone(vec3 p, vec3 ray, vec4 hit, float t) {
    float e = 0.0047+hit.x*0.000619;
    vec3 norm = normalAt(p,e);
    float ao = sat(sdf(p+norm*0.239).x*4.173);
    float occlusion = sat(sdf(p+norm*0.871).x*1.117);
    float x = p.x-faceX(p.z);
    vec4 b = bay(x,p.y,p.z);
    float start = 4.91;
    if (p.z > 15.47) { start = 16.611; }
    if (p.z > 37.831) { start = 39.81; }
    vec3 q = vec3(x-b.x,p.y-b.y,wrap(p.z-start-0.391,b.w));
    vec3 lantern = vec3(q.x-1.041,q.y-b.z+1.371,abs(q.z)-0.5*b.w);
    float d = length(lantern);
    // Attach flicker to the fixture. Blend the phase where adjacent
    // lamps contribute equally at the dividing column.
    float fixture = p.z-q.z+b.w*(smoothstep(-0.411,0.411,q.z)-0.5);
    float fire = lamps*(0.79+0.097*sin(7.0*t+fixture)+0.091*cos(13.0*t+1.217*fixture));
    if (hit.y > 4.5) {
        if (hit.z > -0.013 && hit.z < 0.137) {
            float wick = bell((hit.z-0.043)*23.7);
            float lattice = 0.24+0.76*smoothstep(0.0,0.71,abs(sin(lantern.x*41.711)));
            return vec3(19.17,4.171,0.231)*fire*lattice*(0.31+wick);
        }
        return vec3(0.861,0.291,0.071)*(0.671+0.591*norm.y)*fire;
    }
    vec2 uv = vec2(0.831*p.z+p.x*0.371,p.y+p.x*0.171);
    if (hit.y > 2.5 && hit.y < 3.5) {
        uv = vec2(p.x+0.117*p.y,p.z+0.911*p.y);
    }
    float patchy = fbm(0.741*uv);
    float seams = fbm(vec2(0.671*uv.x,7.11*(uv.y+0.471*patchy)));
    float crust = fbm(17.541*uv);
    float grain = mix(noise2(uv*111.1),0.51,smoothstep(2.31,14.0,hit.x));
    float veins = noise2(vec2(8.31*uv.x,36.41*(uv.y+0.081*seams)));
    vec3 n = normalize(norm+vec3(veins-0.5,crust-0.51,grain-0.5)*(0.161+0.631*erosion));
    float v = 0.44*patchy+0.349*seams+0.251*crust;
    vec3 pale = vec3(1.131,0.677,0.43);
    vec3 red = vec3(0.213,0.072,0.049);
    vec3 mat = mix(red,pale,smoothstep(0.341,0.76,v));
    mat *= (0.331+0.471*veins+0.376*grain+0.317*crust);
    if (hit.y > 3.5) {
        float flute = cos(57.41*q.z)*cos(57.41*q.x);
        float arc = length(vec2(abs(q.z)-b.w*0.5,max(q.y-1.517,0.0)));
        float ring = bell((arc-0.781)*36.71);
        if (q.x > 3.4) { mat *= 0.731+0.671*ring; }
        float framing = min(q.y,b.z-0.93-q.y);
        float fret = (0.51+0.49*cos(117.71*q.z))*bell(14.11*(framing-0.531));
        mat *= 1.0+0.79*fret+0.33*bell((framing-0.661)*64.7);
        mat *= 1.161+0.146*flute;
        float block = abs(wrap(q.y,0.561));
        mat *= 0.441+0.573*smoothstep(0.0,0.017+0.0004*hit.x,block);
    }
    if (hit.y > 2.5 && hit.y < 3.5) {
        vec2 coord = p.xz*vec2(1.371,2.1231);
        coord.x += floor(coord.y)*0.5;
        vec2 tile = abs(fract(coord)-vec2(0.5));
        float edge = max(tile.x,tile.y);
        mat *= 0.91*(1.0-0.46*smoothstep(0.459,0.497,edge));
    }
    vec3 sun = keyLight();
    float direct = sat(dot(n,sun));
    float bounce = 0.173*sat(-n.y)+0.12*sat(-n.x)+0.211*sat(n.y);
    vec3 ambient = vec3(0.217,0.139,0.211)*(0.441+0.636*sat(n.y))+vec3(0.571,0.271,0.143)*bounce;
    float sh = 0.0;
    if (direct > 0.0) {
        float masonry = smoothstep(-7.17,-3.73,x);
        if (masonry < 1.0) {
            float shadeX = p.x-strata(p.zy+vec2(1.31,0.91)).x;
            sh = smoothstep(0.87,1.741,shadeX)*smoothstep(-19.1,1.0,p.y);
        }
        if (masonry > 0.0) { sh = mix(sh,shadow(p,norm,hit.x),masonry); }
    }
    vec3 light = vec3(2.791,1.731,1.131)*direct*sh*sunlight;
    float facing = sat(dot(n,-lantern/max(0.014,d)));
    vec3 lamp = vec3(13.11,3.931,0.371)*fire*facing*exp(-d*0.861)/(0.097+d*d);
    float cavity = 0.19+0.81*ao*(0.21+0.79*occlusion);
    vec3 col = mat*(ambient*cavity+light+lamp);
    if (q.x > 3.9 && p.z > 5.0 && p.z < 58.0) {
        float pools = bell(4.71*(abs(q.z)-0.5*b.w))*bell(3.731*(q.y-0.311));
        float area = smoothstep(5.91,6.17,q.x);
        float dish = abs(q.z)-b.w*0.5;
        float votive = bell(16.1*(q.y-0.321))*bell(dish*3.73);
        float candles = pow(sat(cos(dish*38.1+0.06*sin(11.0*t))),3.0);
        col += area*fire*(vec3(5.731,1.19,0.061)*pools+vec3(31.13,8.611,0.671)*votive*candles);
    }
    col += vec3(1.13,0.271,0.033)*fire*bell(d*2.23)*smoothstep(4.91,5.41,p.z);
    col += vec3(2.91,1.33,0.381)*sh*pow(sat(dot(sun,reflect(ray,n))),21.0)*sat(grain-0.711);
    return col;
}
vec3 atmosphere(vec3 eye, vec3 ray, vec3 c, float dist, float t) {
    float angle = length(ray-keyLight());
    vec3 fog = mix(vec3(0.219,0.171,0.211),vec3(0.671,0.341,0.217),exp(-2.11*angle));
    float depth = 1.0-exp(-max(0.0,dist-4.21)*(0.0031+0.011*haze));
    vec3 col = mix(c,fog,depth);
    if (dist > 190.0) { col = c; }
    float reach = min(dist,84.0);
    float u = ray.y+ray.x*0.491;
    float v = ray.x-0.51*ray.y;
    float w = fbm(vec2(u*51.97+0.131*sin(t),v*2.911+0.173*cos(t)));
    float beam = bell((u-0.026)*11.8)*(0.331+0.961*w);
    col += vec3(0.791,0.31,0.127)*beam*sunlight*(1.0-exp(-0.073*reach));
    col += vec3(0.551,0.241,0.131)*exp(-4.617*angle);
    return col;
}
vec4 draw(vec2 uv) {
    float t = tau();
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 hit = hitWorld(eye,ray);
    vec3 p = eye+ray*hit.x;
    vec3 c = vec3(0.0);
    if (hit.y < 0.5) { c = sky(ray,t); }
    else if (hit.y > 1.5 && hit.y < 2.5) { c = river(p,ray,t); }
    else { c = stone(p,ray,hit,t); }
    return vec4(atmosphere(eye,ray,c,hit.x,t),hit.x);
}

void main() { fragColor = draw(v_texCoord); }

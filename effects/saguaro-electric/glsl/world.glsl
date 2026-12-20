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
uniform float sunset;
uniform float lightning;
uniform float rain;
uniform float spines;
uniform float wind;
uniform float blossoms;
uniform float petals;
uniform float focus;
uniform highp sampler2D forksTex;
uniform highp sampler2D bedTex;
uniform highp sampler2D ribsTex;
uniform highp sampler2D tilesTex;
uniform highp sampler2D budsTex;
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
float flash() {
    float t = tau();
    float a = pow(sat(0.5+0.5*cos(t)),41.0);
    float b = pow(sat(0.5+0.5*cos(t-2.74)),74.0);
    float c = pow(sat(0.5+0.5*cos(t-4.22)),35.0);
    return (a+0.83*b+0.51*c)*lightning;
}
vec3 camera() {
    float t = tau();
    float x = 1.61*(travel-0.5)+0.067*sin(2.0*t);
    float z = 1.88*(approach-0.5)+0.118*cos(3.0*t);
    return vec3(x,0.653+1.52*altitude+0.027*sin(3.0*t),z);
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float up = 1.0-smoothstep(0.56,1.43,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.23);
    p = turn(p,0.019*sin(2.0*t)-0.016*sin(t));
    vec2 yz = turn(vec2(p.y,0.971-0.289*up),0.032+0.088*altitude-0.014*cos(3.0*t));
    vec2 xz = turn(vec2(p.x,yz.y),0.19*(travel-0.5)-0.026*sin(t)-0.102*up);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.263,0.052+0.061*sunset,1.0)); }
float forkX() { return 0.335+0.077*sin(tau())+0.116*(cos(tau())-1.0); }

vec3 discharge(vec2 p) {
    if (p.y < 0.0 || p.y > 0.606 || abs(p.x-forkX()) > 0.56) { return vec3(0.0); }
    float flashA = flash();
    if (flashA < 0.0001) { return vec3(0.0); }
    float v = p.y*1248.0;
    int row = int(floor(v));
    float px = 0.41/min(resolution.y,resolution.x*1.23);
    float bolt = 0.0;
    for (int i = 0; i < 18; i++) {
        vec4 a = texelFetch(forksTex,ivec2(i,row),0);
        vec4 b = texelFetch(forksTex,ivec2(i,row+1),0);
        vec4 k = mix(a,b,fract(v));
        float gap = abs(p.x-k.x);
        float w = sqrt(1.0+sq((a.x-b.x)*1248.0));
        float d = gap/max(1.0,min(2.32,w));
        if (i == 0) {
            bolt += 4.01*bell(d/(0.000684+0.701*px))+0.778*bell(gap/0.0057)+0.226*bell(gap/0.026);
        } else {
            bolt += k.y*(0.513*bell(d/(0.00019+px*1.32))+0.067*bell(gap/0.0022));
            bolt += k.w*0.77*bell((p.x-k.z)/(0.00041+px*1.191));
        }
    }
    float fade = smoothstep(0.003,0.068,p.y)*(1.0-smoothstep(0.344,0.523,p.y));
    return vec3(2.511,1.296,2.18)*flashA*fade*bolt;
}

vec3 thunder(vec3 ray, vec2 p, float t) {
    vec2 shift = vec2(cos(t),sin(t));
    vec2 v = p*vec2(2.57,4.09)+vec2(0.126,-0.54);
    vec2 w = vec2(fbm(v+0.41*shift),fbm(v+vec2(43.26,2.63)+0.24*shift));
    vec2 flow = v+0.66*w+0.092*shift;
    float billow = fbm(flow*2.18);
    float fold = fbm(flow*2.18+vec2(0.059,-0.097));
    float filaments = fbm(flow*7.46+vec2(1.2*billow));
    float edge = sat(0.36+3.84*(billow-fold)+0.424*(filaments-0.5));
    float h = p.y-0.153-0.081*sq(p.x+0.12)-0.154*(w.x-0.5)-0.177*(billow-0.51);
    float shelf = smoothstep(-0.034,0.062,h+0.057*(filaments-0.414));
    vec2 sol = p-sun().xy/sun().z;
    float ember = bell(3.11*sol.x)*bell(15.7*sol.y);
    float glow = bell(5.61*sol.x)*bell(72.39*sol.y);
    vec3 sunsetCol = vec3(0.841,0.153,0.061)*(0.13+2.83*ember);
    sunsetCol += vec3(4.33,1.29,0.074)*glow;
    sunsetCol += vec3(6.017,4.318,1.056)*bell(length(sol)*94.2);
    float bright = 1.0-abs(fbm(v*7.12+vec2(1.431*w.x)+0.378*shift)*2.0-1.0);
    vec2 farClouds = vec2(17.13*p.x,98.62*p.y)+0.86*w+0.39*shift;
    float bar = fbm(farClouds);
    float slot = smoothstep(0.299,0.546,bar+0.03*filaments);
    sunsetCol *= vec3(0.311,0.093,0.072)+vec3(0.71,0.77,0.84)*slot;
    sunsetCol += vec3(1.16,0.211,0.063)*ember*bell(21.0*(bar-0.50));
    float stormEdge = sat(0.21+edge*0.51+0.53*filaments-0.58*billow);
    vec3 cover = mix(vec3(0.012,0.005,0.019),vec3(0.194,0.052,0.134),stormEdge);
    cover *= 0.56+0.641*bright;
    cover += vec3(0.539,0.044,0.006)*edge*ember;
    vec2 leader = p-vec2(forkX(),0.391);
    float bolts = flash();
    float stormlight = bell(2.516*leader.x)*bell(4.15*leader.y);
    float halo = exp(-9.72*length(leader));
    float tear = bell((billow-0.589)*9.8)*sq(edge);
    cover += vec3(1.533,0.364,0.882)*bolts*(halo*(0.319+2.26*stormEdge)+0.328*stormlight*tear);
    cover += vec3(0.115,0.061,0.214)*sq(edge)*bell(0.84+p.x);
    vec3 col = mix(sunsetCol,cover,shelf);
    float slip = p.x-0.193*p.y+0.023*billow;
    float veil = fbm(vec2(38.6*slip+0.62*shift.x,3.74*p.y+0.214*shift.y));
    float line = noise2(vec2(267.5*slip+1.24*shift.x,10.21*p.y+shift.y));
    float curtains = (1.0-smoothstep(0.159,0.351,p.y-0.066*w.y))*smoothstep(-0.041,0.193,p.x+0.117*veil);
    vec3 spray = vec3(0.218,0.081,0.186)*(0.39+0.953*veil+0.17*line);
    spray += vec3(0.832,0.292,0.596)*bolts*bell(4.54*leader.x)*(0.123+sq(veil));
    col = mix(col,spray,sat(curtains*(0.36+0.836*rain)));
    col += vec3(1.694,0.459,0.976)*bolts*bell(9.31*(p.x-forkX()-0.086*p.y))*(0.122+0.38*veil);
    return col+discharge(p);
}

vec4 silt(vec2 p) {
    vec2 g = vec2(319.5+p.x/(0.01572+0.0042*p.y),log(0.5*(p.y+3.5))/0.005936-0.5);
    g = clamp(g,vec2(0.0),vec2(638.99,638.99));
    ivec2 a = ivec2(floor(g));
    vec2 f = fract(g);
    vec4 lo = mix(texelFetch(bedTex,a,0),texelFetch(bedTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(bedTex,a+ivec2(0,1),0),texelFetch(bedTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec3 desertHaze(vec3 color, float d) {
    float air = sat(1.0-exp(-0.00037*sq(max(0.0,d-5.08))));
    return mix(color,vec3(0.167,0.064,0.133)*(0.84+0.33*flash()),air);
}

vec3 horizon(vec3 eye, vec3 ray, float t) {
    vec2 p = ray.xy/ray.z;
    vec3 result = vec3(0.0);
    float trans = 1.0;
    for (int i = 0; i < 7; i++) {
        float j = float(i);
        float f = j/6.0;
        if (p.y > 0.142) { break; }
        float z = 91.0+24.0*j+8.4*j*j;
        vec2 q = p+(eye.xy-p*eye.z)/z;
        float x = q.x+9.59*j;
        float line = -0.079+0.116*f+0.033*sq(sin(3.131*q.x+2.191*j));
        line -= 0.039*bell(3.4*(q.x+0.53-0.123*f));
        if (q.y > line+0.076) { continue; }
        float high = fbm(vec2(x*13.77,j*9.711));
        line += 0.055*(high-0.537)+0.009*(noise2(vec2(x*61.7,j))-0.587)+0.0041*(noise2(vec2(x*203.4,j))-0.51);
        float dh = line-q.y;
        if (dh < -0.003) { continue; }
        float mist = fbm(vec2(3.771*x+0.16*sin(t),57.1*q.y+0.186*cos(t)));
        float bend = fbm(vec2(x+dh*1.526,q.y)*76.45);
        float veil = smoothstep(0.0,0.081,dh+0.056*(mist-0.54));
        float detail = smoothstep(0.53,0.931,bend-0.834*dh);
        vec3 ridge = mix(vec3(0.018,0.009,0.024),vec3(0.106,0.046,0.107),f);
        ridge += vec3(0.382,0.084,0.023)*detail*bell(q.x*2.13)*high;
        ridge += veil*vec3(0.547,0.277,0.328)*sq(mist);
        ridge += vec3(0.761,0.182,0.059)*f*f*bell((q.x+0.23)*4.791);
        ridge += vec3(0.689,0.196,0.405)*flash()*bell((q.x-forkX())*4.2)*(f*f+0.3*veil)*mist;
        float cover = smoothstep(-0.0013,0.0013,dh);
        result += trans*cover*ridge;
        trans *= 1.0-cover;
        if (trans == 0.0) { return result; }
    }
    return result+trans*thunder(ray,p,t);
}

float basinHit(vec3 eye, vec3 ray) {
    if (ray.y > 0.201) { return 161.0; }
    float d = 0.139;
    float last = d;
    for (int i = 0; i < 94; i++) {
        vec3 p = eye+ray*d;
        if (p.z >= 72.0) { break; }
        float h = silt(p.xz).x;
        if (p.y < h) {
            for (int j = 0; j < 6; j++) {
                float k = 0.5*(last+d);
                vec3 q = eye+ray*k;
                if (q.y > silt(q.xz).x) { last = k; } else { d = k; }
            }
            return 0.5*(last+d);
        }
        last = d;
        d += max(0.016+0.027*d,0.494*(p.y-h));
    }
    return 161.0;
}
vec3 boulders(vec3 p, vec3 rd, float d, float t) {
    vec4 g = silt(p.xz);
    vec2 coord = p.xz+vec2(p.y*0.61);
    float rough = fbm(coord*8.57);
    float grain = noise2(coord*87.32);
    float nick = noise2(coord*249.6);
    float distanceFade = smoothstep(0.002,0.019,d/resolution.y);
    nick = mix(nick,rough,distanceFade*0.87);
    grain = mix(grain,g.w,distanceFade*0.674);
    vec2 e = vec2(0.013+d*0.002,0.0);
    float dx = silt(p.xz-e).x-silt(p.xz+e).x;
    float dz = silt(p.xz-e.yx).x-silt(p.xz+e.yx).x;
    vec3 n = normalize(vec3(dx,e.x*2.0,dz)+e.x*vec3(grain-0.48,0.0,nick-0.488));
    vec3 ray = reflect(rd,n);
    float key = sat(dot(n,sun())+0.039);
    float grainLight = sq(0.001+rough+0.023*g.w)*(0.38+0.92*grain+0.491*nick);
    vec3 stone = mix(vec3(0.041,0.008,0.009),vec3(0.257,0.091,0.058),rough);
    stone *= (0.44+0.61*key+0.673*g.z)*grainLight;
    stone += vec3(0.179,0.036,0.009)*key*key*grainLight;
    float glint = pow(sat(dot(ray,sun())),19.0);
    float wet = pow(sat(dot(ray,normalize(vec3(forkX(),0.31,1.0)))),22.0);
    stone += vec3(0.271,0.101,0.204)*flash()*grainLight*(0.31+sq(n.y)*0.691);
    stone += vec3(0.413,0.31,0.321)*(glint+wet*flash())*rain*(0.086+sq(nick));
    float wild = smoothstep(0.321,0.693,noise2(p.xz*0.63))*smoothstep(2.19,6.07,p.z);
    float flowers = smoothstep(0.578,0.89,grain*0.59+nick*0.54);
    flowers = mix(flowers,smoothstep(0.42,0.76,g.z)*0.38,distanceFade*0.913);
    stone += vec3(1.83,0.422,0.009)*flowers*wild*blossoms;
    float ripple = noise2(p.xz*vec2(3.71,42.961)+vec2(0.37*sin(t),0.77*cos(t)));
    vec3 pool = vec3(0.304,0.089,0.189)*(0.184+sq(ripple));
    pool += vec3(0.918,0.414,0.667)*flash()*sq(ripple)+vec3(0.231,0.058,0.007)*glint;
    return desertHaze(mix(stone,pool,g.y*rain),d);
}

vec4 giants(vec3 eye, vec3 ray, vec4 bg) {
    ivec2 tile = clamp(ivec2(floor(32.0*ray.xy/ray.z))+ivec2(48,40),ivec2(0),ivec2(95,79));
    float depth = bg.a;
    vec3 local = vec3(0.0);
    vec3 vegeAxis = vec3(0.0);
    float coord = 0.0;
    float fuzz = 0.0;
    int which = -1;
    for (int g = 0; g < 6; g++) {
        vec4 mask = texelFetch(tilesTex,tile+ivec2(96*g,0),0);
        for (int k = 0; k < 4; k++) {
            uint bits = uint(mask[k]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                uint first = bits & (~bits+1u);
                int slot = int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                int i = g*96+k*24+slot;
                vec4 start = texelFetch(ribsTex,ivec2(0,i),0);
                vec4 end = texelFetch(ribsTex,ivec2(1,i),0);
                vec3 a = start.xyz-eye;
                vec3 axis = end.xyz-start.xyz;
                float len = max(0.0001,length(axis));
                vec3 dir = axis/len;
                float cosine = dot(ray,dir);
                float axial = dot(dir,a);
                float along = dot(a,ray);
                float inv = 1.0/max(0.000001,1.0-cosine*cosine);
                float h = (cosine*along-axial)*inv;
                float height = clamp(h,0.0,len);
                vec3 foot = a+dir*height;
                float mid = dot(foot,ray);
                float rad = start.w;
                if (mid < 0.0 || mid-1.21*rad*sqrt(inv) > depth) { continue; }
                vec3 sep = ray*mid-foot;
                float d2 = dot(sep,sep);
                if (d2 > sq(1.19*rad)) { continue; }
                float cap = sqrt(max(0.0,rad*rad-d2));
                float d = mid-cap;
                if (h >= 0.0 && h <= len) {
                    d = mid-cap*sqrt(inv);
                    float u = cosine*d-axial;
                    if (u < 0.0 || u > len) {
                        vec3 pole = a+dir*clamp(u,0.0,len);
                        float at = dot(ray,pole);
                        vec3 v = ray*at-pole;
                        d = at-sqrt(max(0.0,rad*rad-dot(v,v)));
                    }
                }
                if (d >= depth || d < 0.01) { continue; }
                float u = clamp(cosine*d-axial,0.0,len);
                vec3 normal = (ray*d-a-u*dir)/rad;
                if (d2 > rad*rad) {
                    float gap = sqrt(d2)/rad;
                    float strand = noise2(vec2((u+end.w)*162.19,64.1*normal.x+191.43*normal.y));
                    if (gap > 1.016+0.174*sq(strand)*spines) { continue; }
                }
                fuzz = sat(19.07*(sqrt(d2)/rad-0.974));
                depth = d;
                local = normal;
                coord = u+end.w;
                vegeAxis = dir;
                which = i;
            }
        }
    }
    if (which < 0) { return bg; }
    vec3 n = normalize(local);
    vec3 basis = normalize(cross(vegeAxis,vec3(-0.227,0.38,1.0)));
    vec3 side = cross(basis,vegeAxis);
    float a = atan(dot(n,side),dot(n,basis)+0.00001);
    float flute = 17.0*a+0.291*sin(coord*7.383);
    float rib = 0.5+0.5*cos(flute);
    vec3 tangent = cross(n,vegeAxis);
    vec3 normal = normalize(n+tangent*0.537*sin(flute));
    float pleat = noise2(vec2(12.27*a,41.83*coord));
    float dotline = 0.5+0.5*cos(coord*167.27+sin(a*3.0));
    float bud = pow(rib,11.0)*sq(sq(dotline));
    float warm = sat(dot(normal,sun())+0.41);
    float edge = pow(1.0-sat(-dot(ray,n)),2.07);
    vec3 jade = vec3(0.042,0.021,0.009)*(0.18+0.71*pleat+0.716*warm);
    jade += vec3(0.056,0.131,0.023)*sq(rib)*warm;
    jade *= 0.115+0.867*sq(rib);
    jade += vec3(0.264,0.103,0.027)*bud*spines*(0.227+0.835*warm);
    jade += vec3(2.534,0.948,0.138)*(edge+0.613*fuzz)*sq(warm)*(0.441+1.36*pleat);
    jade += vec3(0.413,0.137,0.293)*flash()*edge*(0.061+0.17*pleat);
    return vec4(desertHaze(jade,depth),depth);
}
// Solve the ray against a cupped corolla in its own moving frame.
// Evaluate both roots so a near notch can reveal the opposite petal.
vec4 poppy(vec3 eye, vec3 ray, vec4 tip, vec4 pose, vec4 back, float t) {
    vec3 axis = pose.xyz;
    vec3 right = normalize(cross(axis,vec3(0.0,0.0,1.0)));
    vec3 up = cross(axis,right);
    vec3 v = eye-tip.xyz;
    vec3 o = vec3(dot(v,right),dot(v,up),dot(v,axis))/tip.w;
    vec3 d = vec3(dot(ray,right),dot(ray,up),dot(ray,axis));
    float cup = 1.14-0.483*blossoms+0.11*sin(3.0*t+pose.w*7.1);
    float aa = max(0.000001,cup*dot(d.xy,d.xy));
    float ab = cup*dot(o.xy,d.xy)-0.5*d.z;
    float ac = cup*dot(o.xy,o.xy)-o.z;
    float det = ab*ab-aa*ac;
    vec4 hit = back;
    if (det > 0.0) {
        for (int j = 0; j < 2; j++) {
            float root = (-ab+(1.0-2.0*float(j))*sqrt(det))/aa;
            if (root <= 0.01 || tip.w*root > hit.a) { continue; }
            vec3 p = o+d*root;
            // Tilt neighbouring petals and slide along the ray to the folded surface.
            float len = length(p.xy);
            if (len > 1.18) { continue; }
            vec2 uv = p.xy/max(0.001,len);
            float fluteZ = 0.057*sin(7.1*uv.x+5.71*uv.y+t)+0.041*cos(11.0*uv.y+pose.w*14.1);
            float jacobian = d.z-2.0*cup*dot(d.xy,p.xy);
            if (abs(jacobian) > 0.081) {
                root += clamp(fluteZ*len*len/jacobian,-0.083,0.083);
                if (root <= 0.01 || root*tip.w >= hit.a) { continue; }
                p = o+d*root;
            }
            float r = length(p.xy);
            if (r > 1.13) { continue; }
            vec2 radial = turn(p.xy/max(0.0001,r),pose.w*5.9+wind*0.11*sin(3.0*t+11.0*pose.w));
            float lobe = sq(2.0*radial.x*radial.y);
            float flute = noise2(radial*17.0+vec2(2.81*r));
            float flutter = 0.049*sin(11.1*radial.x+6.4*radial.y+2.0*t);
            float lip = 0.876+0.09*sqrt(sat(lobe))+0.088*flute+flutter-0.113*pow(sat(1.0-lobe),16.0);
            if (r > lip) { continue; }
            float crease = fbm(p.xy*5.9+radial*4.2);
            vec2 silkUV = radial+vec2(0.064*crease,0.036*flute);
            float tissue = fbm(silkUV*29.0+p.xy*2.71);
            float wrinkle = noise2(silkUV*84.1+vec2(4.21*crease));
            float strand = noise2(silkUV*131.1+vec2(3.81*tissue+r*7.0));
            float groove = 1.0-smoothstep(0.003,0.036,lobe);
            vec3 tangent = right*radial.y-up*radial.x;
            vec3 normal = normalize(axis-2.0*cup*(right*p.x+up*p.y)+tangent*(0.91*(flute-0.5)+1.87*(crease-0.5)+0.61*(tissue-0.5)));
            float trans = sat(-dot(normal,sun()));
            float fold = (0.14+0.91*sq(trans)+0.43*sat(normal.y))*(0.41+1.27*crease);
            fold *= 0.54+0.64*lobe;
            float speck = sq(sat(1.0-abs(dot(ray,normal))));
            float edge = exp(-61.0*(lip-r));
            vec3 silk = mix(vec3(0.331,0.019,0.001),vec3(4.23,0.427,0.008),sq(r)*0.83+0.28*tissue);
            silk *= (0.06+1.69*sq(tissue)+0.81*sq(strand)+0.34*wrinkle)*fold*(1.0-0.63*groove);
            silk += vec3(1.27,0.13,0.037)*(0.26*speck+edge*0.91+0.13*pow(wrinkle,4.0))*trans;
            silk *= 0.22+0.78*smoothstep(0.11,0.31,r+0.057*flute);
            float dew = pow(sat(wrinkle+0.071*strand),17.0);
            silk *= vec3(1.0,0.491+1.137*pose.w,0.81);
            silk += vec3(2.861,1.617,1.092)*dew*rain;
            silk += vec3(0.621,0.118,0.078)*flash()*sat(normal.y)*sq(crease);
            hit = vec4(silk,root*tip.w);
        }
    }
    // Fluted capsule with a crown of anthers.
    vec3 seed = o-vec3(0.0,0.0,0.139);
    float mid = -dot(seed,d);
    vec3 projected = seed+mid*d;
    float r2 = dot(projected,projected);
    if (mid > 0.0 && mid*tip.w < hit.a && r2 < 0.081) {
        float rho = sqrt(r2);
        vec2 dir = projected.xy/max(length(projected.xy),0.0001);
        float pods = noise2(dir*31.0);
        float spikes = noise2(dir*79.0+vec2(rho*6.1));
        float rim = 0.161+0.087*pods;
        if (rho < 0.127) {
            float cap = sqrt(0.016129-r2);
            vec3 normal = (projected-d*cap)/0.127;
            float flutes = 2.0*dir.x*dir.y;
            float ribs = sq(1.0-2.0*sq(flutes));
            vec3 velvet = vec3(0.54,0.34,0.061)*(0.11+0.951*noise2(projected.xy*371.0)*pods+0.36*ribs)*(0.31+0.81*sat(normal.y-normal.x));
            velvet += vec3(1.1,0.54,0.21)*pow(sat(-normal.x),6.0)*ribs;
            hit = vec4(velvet,(mid-cap)*tip.w);
        } else if (rho < rim && spikes > 0.29) {
            float dust = smoothstep(rim-0.041,rim,rho)*sq(spikes);
            hit = vec4(vec3(0.019,0.006,0.004)+vec3(2.61,1.24,0.16)*dust,mid*tip.w);
        }
    }
    return hit;
}

vec4 stalk(vec3 eye, vec3 ray, vec3 a, vec3 b, vec4 behind, float width, float headZ) {
    vec3 seg = b-a;
    vec3 perp = seg-ray*dot(seg,ray);
    vec3 p = a-eye;
    float u = sat(-dot(perp,p)/max(0.000001,dot(perp,perp)));
    vec3 pos = p+seg*u;
    float dist = dot(pos,ray);
    vec3 separation = ray*dist-pos;
    float r = length(separation);
    float pixel = max(0.0001,dist/resolution.y);
    if (r > width+pixel || dist >= behind.a || dist < 0.12) { return behind; }
    float light = dot(separation,sun())/width;
    vec3 hue = mix(vec3(0.011,0.024,0.001),vec3(0.213,0.136,0.033),sq(sat(0.61+light)));
    float cover = 1.0-smoothstep(width-pixel,width+pixel,r);
    cover *= smoothstep(0.12,0.33,dist)*(1.0-smoothstep(7.4,9.41,headZ));
    return vec4(mix(behind.rgb,hue,cover),mix(behind.a,dist,step(0.5,cover)));
}


vec4 lupine(vec3 eye, vec3 ray, vec4 tip, vec4 joint, vec4 behind) {
    vec4 result = behind;
    vec3 dir = normalize(tip.xyz-joint.xyz);
    vec3 a = normalize(cross(dir,vec3(0.0,0.0,1.0)));
    vec3 b = cross(dir,a);
    float l = length(tip.xyz-joint.xyz);
    for (int i = 0; i < 21; i++) {
        float f = float(i);
        float h = f*0.049;
        float theta = f*2.39996+joint.w*43.67;
        vec3 side = a*cos(theta)+b*sin(theta);
        vec3 flower = tip.xyz-dir*(h*l*0.893)+side*tip.w*(0.184+h*0.683);
        vec3 rel = flower-eye;
        float radius = tip.w*(0.133+0.173*h);
        vec3 longV = normalize(dir*0.977+side*0.674);
        vec3 d = ray-0.49*dot(ray,longV)*longV;
        vec3 p = rel-0.49*dot(rel,longV)*longV;
        float z = dot(p,d)/dot(d,d);
        vec3 q = d*z-p;
        float r = dot(q,q);
        if (r > sq(radius)) { continue; }
        z -= sqrt((sq(radius)-r)/dot(d,d));
        if (z < 0.0 || z > result.a) { continue; }
        vec3 n = normalize(d*z-p);
        float key = sat(0.32+dot(n,sun()));
        float rim = pow(1.0-sat(-dot(n,ray)),2.46);
        float v = hashCell(vec2(f,51.0));
        vec3 base = mix(vec3(0.86,0.547,0.23),vec3(0.124,0.009,0.308),smoothstep(0.0,0.294,h));
        base *= 0.121+0.59*sat(dot(n,side))+1.08*key+0.336*v;
        base += vec3(0.771,0.331,0.271)*rim*key;
        base += vec3(0.437,0.193,0.481)*flash()*sat(n.y);
        float throat = pow(sat(dot(n,longV)+0.08),6.0);
        float vein = noise2(vec2(33.7*n.x+9.14*n.z,17.11*n.y));
        base *= 0.551+0.694*vein;
        base += vec3(0.538,0.279,0.171)*throat;
        base += vec3(0.271,0.142,0.211)*pow(vein,6.0)*rain;
        result = vec4(base,z);
    }
    return result;
}


// Side-lit prickly pear pads with a waxy bloom and fruit on new growth.
vec4 pear(vec3 rel, vec3 ray, vec4 bg, float radius, vec4 pose, float id) {
    vec4 hit = bg;
    vec3 up = pose.xyz;
    vec3 side = normalize(cross(up,vec3(0.57*sin(id*3.51),0.0,1.0)));
    vec3 norm = cross(side,up);
    vec3 d = vec3(dot(side,ray),dot(up,ray),dot(norm,ray));
    vec3 o = vec3(dot(side,rel),dot(up,rel),dot(norm,rel));
    for (int k = 0; k < 2; k++) {
        vec3 scale = vec3(1.641,1.0,3.49);
        vec3 p = o;
        if (k > 0) {
            if (pose.w < 1.9 || sin(5.83*id) < -0.37) { break; }
            p.y += radius*1.139;
            scale = vec3(6.19,4.1,6.19);
        }
        vec3 dir = d*scale;
        vec3 pos = p*scale;
        float len = dot(dir,dir);
        float z = dot(dir,pos)/len;
        vec3 t = z*dir-pos;
        float gap = radius*radius-dot(t,t);
        if (gap <= 0.0) { continue; }
        float dist = z-sqrt(gap/len);
        if (dist <= 0.0 || dist >= hit.a) { continue; }
        vec3 q = (dist*dir-pos)/radius;
        vec3 n = normalize(side*q.x*scale.x+up*q.y*scale.y+norm*q.z*scale.z);
        float rim = pow(sat(1.0+dot(n,ray)),1.2);
        float warm = sat(0.43+dot(n,sun()));
        vec2 cell = vec2(4.83*q.x,7.726*q.y);
        cell.x += 0.5*floor(cell.y);
        vec2 center = fract(cell)-vec2(0.5);
        float needle = exp(-26.0*dot(center,center));
        float fleck = noise2(q.xy*51.81);
        vec3 jade = mix(vec3(0.021,0.018,0.006),vec3(0.193,0.213,0.054),fleck*0.41+warm*0.57);
        if (k > 0) { jade = vec3(0.713,0.008,0.122)*(warm+fleck*0.573); }
        jade += vec3(0.731,0.39,0.129)*needle*(spines*fleck+0.07);
        jade += vec3(2.371,0.99,0.079)*rim*warm*(0.31+fleck);
        jade += vec3(0.143,0.051,0.112)*flash()*sat(n.y);
        hit = vec4(jade,dist);
    }
    return hit;
}
// Lanceolate rosette leaves. Match the swept bounds of the stem cluster.
vec4 rosette(vec3 eye, vec3 ray, vec3 root, float s, float t, vec4 back) {
    vec4 result = back;
    vec3 rel = root-eye+vec3(0.0,0.136,0.0);
    if (dot(rel,rel)-sq(dot(rel,ray)) > 0.099) { return result; }
    float a = 43.1*s+0.491*wind*sin(2.0*t+5.6*s);
    for (int k = 0; k < 3; k++) {
        a += 2.3999;
        vec3 axis = normalize(vec3(cos(a),1.618-0.261*float(k),sin(a)));
        vec3 normal = normalize(vec3(-cos(a),1.0/axis.y-0.52,-sin(a)));
        vec3 side = cross(axis,normal);
        float l = dot(normal,ray);
        if (abs(l) < 0.009) { continue; }
        float dist = dot(root-eye,normal)/l;
        if (dist <= 0.0 || dist >= result.a) { continue; }
        vec3 q = eye+dist*ray-root;
        float h = dot(q,axis)/(0.241+0.116*s);
        if (h < 0.0 || h > 1.0) { continue; }
        float x = dot(side,q)*29.31;
        float width = sin(3.14159*h)*(0.777+0.149*sin(h*53.71+abs(x)*4.67));
        if (abs(x) > width) { continue; }
        vec3 n = normalize(normal-side*x);
        float warm = sat(dot(n,sun())+0.37);
        float ridge = bell(x*12.0);
        vec3 sage = vec3(0.231,0.216,0.046)*(0.36+0.72*warm+0.49*ridge+0.414*noise2(vec2(x*1.693,h*36.71)))*h;
        sage += vec3(0.316,0.163,0.028)*bell((abs(x)-width)*6.51)*warm;
        result = vec4(sage,dist);
    }
    return result;
}
vec4 wildflowers(vec3 eye, vec3 ray, vec4 behind, float t) {
    vec4 hit = behind;
    if (ray.y > 0.521) { return hit; }
    ivec2 tile = clamp(ivec2(floor(32.0*ray.xy/ray.z))+ivec2(48,40),ivec2(0),ivec2(95,79));
    for (int g = 0; g < 2; g++) {
        vec4 mask = texelFetch(tilesTex,tile+ivec2(96*(g+6),0),0);
        for (int k = 0; k < 4; k++) {
            uint bits = uint(mask[k]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                uint first = bits & (~bits+1u);
                int slot = int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                int i = g*96+k*24+slot;
                vec4 tip = texelFetch(budsTex,ivec2(0,i),0);
                vec3 rel = tip.xyz-eye;
                if (rel.z > hit.a*ray.z+0.451) { continue; }
                vec3 q = ray*(rel.z/ray.z)-rel;
                if (abs(q.x) > 0.746+tip.w || q.y > 0.47 || q.y < -1.411) { continue; }
                if (i >= 138) {
                    vec4 orient = texelFetch(budsTex,ivec2(1,i),0);
                    hit = pear(rel,ray,hit,tip.w,orient,float(i));
                    continue;
                }
                vec4 joint = texelFetch(budsTex,ivec2(2,i),0);
                vec4 root = texelFetch(budsTex,ivec2(3,i),0);
                if (tip.z < 3.51) { hit = rosette(eye,ray,root.xyz,root.w,t,hit); }
                hit = stalk(eye,ray,root.xyz,joint.xyz,hit,0.009,tip.z);
                hit = stalk(eye,ray,joint.xyz,tip.xyz,hit,0.007,tip.z);
                if (i < 108) {
                    if (dot(q,q) > sq(2.16*tip.w)) { continue; }
                    vec4 pose = texelFetch(budsTex,ivec2(1,i),0);
                    hit = poppy(eye,ray,tip,pose,hit,t);
                } else {
                    hit = lupine(eye,ray,tip,joint,hit);
                }
            }
        }
    }
    return hit;
}

// Wind bends the crown of each brittle bush while its feet follow the wet ground.
vec4 scrub(vec3 eye, vec3 ray, vec4 back, float t) {
    vec4 hit = back;
    if (ray.y > 0.16) { return back; }
    for (int i = 0; i < 21; i++) {
        float j = float(20-i);
        float z = 0.72+j*(0.21+j*0.0281);
        float dist = (z-eye.z)/ray.z;
        if (dist < 0.13 || dist >= hit.a) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        if (p.y > 1.312+0.17*abs(p.x)+0.019*z) { continue; }
        vec4 soil = silt(vec2(p.x,z));
        float h = p.y-soil.x;
        if (h < -0.06 || h > 0.651 || soil.y > 0.2) { continue; }
        float w = sin(p.x*1.73+z*2.81+2.0*t)*wind;
        float wet = noise2(vec2(1.43*p.x+0.087*z,1.162*z));
        float bush = sat((wet-0.25)*1.94-0.073*p.x);
        float cluster = sin(11.82*p.x+j*3.67);
        float hedge = 0.083+0.217*bush+0.021*cluster;
        float path = abs(p.x-0.314+0.47*sin(1.41*z+0.343));
        if (path < 0.118 && j < 12.0) { continue; }
        float y = h/max(0.035,hedge);
        if (y > 1.53) { continue; }
        float x = p.x+h*(h*(0.55*w+0.23*cluster)+0.137*sin(j*3.57));
        float u = x*55.0+2.23*j;
        vec2 cell = vec2(floor(u),j);
        float a = hashCell(cell);
        float b = hashCell(cell+vec2(12.0,41.0));
        float top = 0.23+0.91*a+0.34*b;
        float v = y/top;
        float dx = (fract(u)-0.5)+(b-0.5)*0.991*v+0.204*sin(3.12*v+6.01*b);
        float foot = min(0.39,14.92*dist/resolution.y);
        float leaflet = sin(14.71*v+3.16*b);
        dx += 0.112*(1.0-v)*leaflet;
        float width = (0.087+0.149*b+0.152*sq(leaflet))*sat(1.18-v)+0.047;
        float stem = (1.0-smoothstep(width-foot,width+foot,abs(dx)))*(1.0-smoothstep(0.89,1.12,v));
        float daisy = smoothstep(0.384,0.537,bush+0.25*(a-0.5))*step(0.563,b);
        float disk = length(vec2(dx,(v-1.0)*6.41));
        float flower = daisy*(1.0-smoothstep(0.236-foot,0.327+foot,disk+0.035*sin(v*136.1)));
        float side = sat(0.33+0.47*a+0.33*wet+0.129*w-dx);
        float light = (0.11+sq(side))*(0.16+0.92*sat(v))*(0.44+0.98*soil.w);
        vec3 leaf = mix(vec3(0.037,0.051,0.008),vec3(0.271,0.219,0.046),sq(b))*light;
        leaf += vec3(0.339,0.176,0.039)*sq(sq(side))*sq(sat(v));
        vec3 gold = mix(vec3(2.031,0.156,0.002),vec3(2.09,0.919,0.006),a);
        if (wet > 0.773) { gold = vec3(0.35,0.023,0.733); }
        vec3 color = mix(leaf,gold*(0.216+0.882*light*blossoms),sat(flower*1.89));
        float cover = smoothstep(0.063,0.39,wet)*max(stem,flower)*smoothstep(0.381,1.28,dist)*(1.0-smoothstep(12.33,17.1,z));
        cover *= smoothstep(-0.067,0.048,h)*smoothstep(0.112,0.552,path+0.21*wet+0.13*max(0.0,j-7.0));
        hit = vec4(mix(hit.rgb,color,cover),mix(hit.a,dist,step(0.591,cover)));
    }
    return hit;
}

vec4 draw(vec2 uv) {
    float t = tau();
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float d = basinHit(eye,ray);
    vec3 col = vec3(0.0);
    if (d < 159.0) {
        col = boulders(eye+ray*d,ray,d,t);
        if (d > 34.0) { col = mix(col,horizon(eye,ray,t),smoothstep(34.0,68.0,d)); }
    } else {
        col = horizon(eye,ray,t);
    }
    vec4 hit = giants(eye,ray,vec4(col,d));
    hit = scrub(eye,ray,hit,t);
    hit = wildflowers(eye,ray,hit,t);
    return hit;
}

void main() { fragColor = draw(v_texCoord); }

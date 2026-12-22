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
uniform float draft;
uniform float flame;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
uniform highp sampler2D atlasTex;
uniform highp sampler2D windowsTex;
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
float ridge(float d, float w) { return exp(-sq(d/w)); }
float flank(float x) { return mix(-1.0,1.0,step(0.0,x)); }
vec3 safeUnit(vec3 p) { return p*inversesqrt(max(1.0e-12,dot(p,p))); }

float clockPhase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = clockPhase();
    return vec3(0.774*(travel-0.5),1.282+0.321*(altitude-0.5)+0.066*sin(t),0.882*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float portrait = 1.0-smoothstep(0.631,1.466,resolution.x/resolution.y);
    vec2 p = turn((uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.131),0.013*sin(t*2.0));
    vec2 yz = turn(vec2(p.y,0.961+0.04*portrait),-0.009+0.018*cos(t+0.1)+0.051*portrait);
    vec2 xz = turn(vec2(p.x,yz.y),0.082*(travel-0.5)+0.119*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec4 fieldAt(vec2 p) {
    vec2 q = abs(fract(p/9.0)*2.0-vec2(1.0))*766.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(atlasTex,i,0),texelFetch(atlasTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(atlasTex,i+ivec2(0,1),0),texelFetch(atlasTex,i+ivec2(1,1),0),f.x),f.y);
}
// Open at the base. Join two ellipsoidal shells of different height
// along their common equator. Both roots matter through the aperture.
float envelope(vec3 p, vec3 v, float limit) {
    float nearT = limit;
    for (int j = 0; j < 2; j++) {
        float scale = 0.59;
        if (j==1) { scale = 1.66666667; }
        vec3 a = vec3(p.x,(p.y-0.4)*scale,p.z);
        vec3 d = vec3(v.x,v.y*scale,v.z);
        float k = 1.0/dot(d,d);
        float m = -dot(a,d)*k;
        vec3 foot = a+m*d;
        float h = (1.0-dot(foot,foot))*k;
        if (h<=0.0) { continue; }
        float halfT = sqrt(h);
        float first = m-halfT;
        float last = m+halfT;
        float y0 = p.y+v.y*first;
        float y1 = p.y+v.y*last;
        if (first>0.0 && y0>=-1.0 && ((j==0 && y0<=0.4) || (j==1 && y0>=0.4))) { nearT = min(first,nearT); }
        if (last>0.0 && y1>=-1.0 && ((j==0 && y1<=0.4) || (j==1 && y1>=0.4))) { nearT = min(last,nearT); }
    }
    return nearT;
}

uint flocks(vec3 ray) {
    if (ray.z<=0.0) { return 33554431u; }
    vec2 cell = floor(ray.xy/ray.z*32.0+vec2(64.0,32.0));
    if (cell.x<0.0 || cell.x>=128.0 || cell.y<0.0 || cell.y>=64.0) { return 33554431u; }
    vec4 words = texelFetch(windowsTex,ivec2(cell),0);
    return uint(words.x) | (uint(words.y)<<13u);
}

vec3 trace(vec3 eye, vec3 ray, float limit, uint groups) {
    vec3 best = vec3(limit,-1.0,0.0);
    if (groups==0u) { return best; }
    vec3 inv = vec3(flank(ray.x),flank(ray.y),flank(ray.z))/max(abs(ray),vec3(0.0000001));
    float rayInv = 1.0/dot(ray,ray);
    uint bits = groups;
    for (int j2 = 0; j2<25; j2++) {
        if (bits==0u) { break; }
        int g = int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
        bits = bits & (bits-1u);
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 t0g = (lo.xyz-eye)*inv;
        vec3 t1g = (hi.xyz-eye)*inv;
        vec3 entry = min(t0g,t1g);
        vec3 exitT = max(t0g,t1g);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 rel = eye-texelFetch(poseTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(poseTex,ivec2(1,i),0);
            vec3 foot = rel-dot(ray,rel)*rayInv*ray;
            if (dot(foot,foot)>sq(u.w*1.411)) { continue; }
            vec4 v = texelFetch(poseTex,ivec2(2,i),0);
            vec4 w = texelFetch(poseTex,ivec2(3,i),0);
            vec3 size = vec3(u.w,v.w,w.w);
            vec3 a = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel))/size;
            vec3 b = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray))/size;
            float hit = envelope(a,b,best.x);
            if (hit<best.x) { best = vec3(hit,float(i),0.0); }
            if (abs(b.y)>0.00001) {
                float span = (-1.0-a.y)/b.y;
                float r = length(a.xz+span*b.xz);
                if (span>0.0 && span<best.x && r<0.574 && r>0.528) {
                    best = vec3(span,float(i),1.0);
                }
            }
            vec3 p = (a+vec3(0.0,0.867,0.0))*vec3(11.91,4.37,11.91);
            vec3 d = b*vec3(11.91,4.37,11.91);
            float invD = 1.0/dot(d,d);
            float z = -dot(p,d)*invD;
            vec3 q = p+z*d;
            float h = 1.0-dot(q,q);
            if (h>0.0) {
                float flameT = z-sqrt(h*invD);
                if (flameT>0.0 && flameT<best.x) { best = vec3(flameT,float(i),2.0); }
            }
        }
    }
    return best;
}
vec3 sun() { return normalize(vec3(-0.14,0.07,1.0)); }

float transmission(vec3 p) {
    vec2 xy = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    ivec2 base = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec4 z = vec4(texelFetch(solarTex,base,0).x,texelFetch(solarTex,base+ivec2(1,0),0).x,
                  texelFetch(solarTex,base+ivec2(0,1),0).x,texelFetch(solarTex,base+ivec2(1,1),0).x);
    vec4 amount = smoothstep(vec4(-0.15),vec4(0.36),vec4(p.z)-z+vec4(0.29));
    float light = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    float border = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}

vec3 objectLight(vec3 p, vec3 ray, vec3 hit, float t, float sunlit) {
    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex, ivec2(0, i), 0);
    vec4 u = texelFetch(poseTex, ivec2(1, i), 0);
    vec4 v = texelFetch(poseTex, ivec2(2, i), 0);
    vec4 w = texelFetch(poseTex, ivec2(3, i), 0);
    vec3 rel = p - origin.xyz;
    vec3 q = vec3(dot(u.xyz, rel), dot(v.xyz, rel), dot(w.xyz, rel));
    vec3 size = vec3(u.w, v.w, w.w);
    vec3 st = q / size;
    float key = origin.w;

    float burn = (0.431+flame*1.37)*(0.86+0.14*cos(8.0*t+key*23.0));
    if (hit.z>1.5) {
        float wick = smoothstep(-1.053,-1.011,st.y);
        vec3 fire = vec3(12.7,6.27,2.03)+vec3(23.0,19.3,11.0)*ridge(st.y+0.94,0.11);
        return mix(vec3(0.181,0.083,0.014),fire*burn,wick);
    }
    if (hit.z>0.5) { return vec3(1.671,0.503,0.056)*burn; }
    float scale = 0.59;
    if (st.y>0.4) { scale = 1.66666667; }
    vec3 grad = vec3(st.x,(st.y-0.4)*scale*scale,st.z)/size;
    vec3 normal = safeUnit(grad.x*u.xyz+grad.y*v.xyz+grad.z*w.xyz);
    float az = atan(st.z,st.x+0.0000001);
    vec2 paperUV = vec2(st.x*2.317+st.z*0.917+key*2.1,st.y*2.4+st.z*0.693);
    vec4 pulp = fieldAt(paperUV*3.77);
    vec4 fiber = fieldAt(paperUV*vec2(13.7,19.4));
    vec4 crepe = fieldAt(paperUV*2.17);
    float crinkle = noise2(paperUV*vec2(29.0,22.0)+fiber.xy);
    // A crease has one illuminated bank and a much thinner occluded fold.
    float wrinkle = sin(51.0*pulp.y+7.3*crepe.x+7.0*crinkle);
    float crimp = smoothstep(0.34,0.87,abs(wrinkle))*wrinkle;
    float rib = ridge(sin(5.0*az+0.018*(fiber.y-0.5)),0.048);
    float seam = max(ridge(st.y+0.565,0.011),max(ridge(st.y-0.026,0.008),ridge(st.y-0.419,0.013)));
    float split = ridge(cos(5.0*az),0.21);
    float frame = sat(0.456*crimp*seam+0.513*ridge(sin(5.0*az+0.023*st.y),0.037)+0.081*rib+0.36*seam+0.12*split);
    float collar = ridge(st.y+1.0,0.021);
    float facing = abs(dot(normal,ray));
    float inside = smoothstep(-0.01,0.021,dot(normal,ray));
    float radius = length(st.xz);
    float dist = length(vec2(0.53*radius,st.y+0.73));
    float coreLight = 1.0/(0.068+sq(dist)*3.07);
    float topSoft = smoothstep(-0.81,0.66,st.y);
    vec3 whiteFlame = vec3(4.8,3.1,1.05);
    vec3 warmGold = vec3(2.55,0.592,0.053);
    vec3 softPeach = vec3(1.183,0.261,0.179);
    vec3 tissue = mix(warmGold,softPeach,topSoft);
    tissue = mix(tissue,whiteFlame,sat(0.063*coreLight));
    float spread = sat(18.0/max(hit.x,0.1));
    float scatter = 0.31+0.63*pulp.x+0.45*crepe.y+0.54*crinkle+0.251*crimp+0.47*(fiber.y-0.5);
    float thin = sat(0.4+0.33*sat(facing)+0.271*(pulp.z-0.36));
    vec3 paper = tissue*(0.026+0.617*(coreLight+0.201*exp(-max(0.0,st.y+0.39)*1.8))*burn)*(0.301+0.75*thin);
    paper *= mix(1.0,max(0.031,scatter),spread);
    paper *= max(0.101,1.0-frame*mix(0.143,1.353,spread));
    vec3 moon = vec3(0.081,0.133,0.27)*(0.87+0.631*sunlit)*(0.68+0.48*crinkle);
    paper += moon*sat(0.51*normal.y+0.49)*topSoft;
    paper *= (0.603+0.393*facing)*(1.0-0.38*inside);
    float folds = sin(17.0*az+1.71*st.y+1.03*crepe.x)*0.057;
    paper *= 1.0+folds-0.261*frame*spread;
    paper += vec3(0.24,0.081,0.027)*(1.0-facing)*burn*ridge(st.y+0.83,0.45);
    paper += vec3(0.039,0.087,0.18)*ridge(st.y-0.64,0.531)*(1.0-frame*spread);
    paper += vec3(1.715,0.441,0.041)*collar*burn;
    return paper;
}
vec4 contour(vec2 p) {
    vec2 uv = vec2(p.x/(2.88*(3.0+p.y))+0.5,log(max(0.0001,1.0+0.25*p.y))/3.2);
    vec2 q = clamp(uv*vec2(1024.0,640.0)-vec2(0.5),vec2(0.0),vec2(1022.99,638.99));
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(landTex,i,0),texelFetch(landTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0),texelFetch(landTex,i+ivec2(1,1),0),f.x),f.y);
}

// Visit water levels from top to bottom. Check the rolled crest before
// descending to the next mirror. A near edge projects above its own pool.
vec4 terrace(vec3 eye, vec3 v) {
    if (v.y>=-0.001) { return vec4(314.0,-1.0,0.0,0.0); }
    float inv = -1.0/v.y;
    for (int j = 0; j<9; j++) {
        float i = float(j);
        float planeT = (eye.y+0.39*i)*inv;
        if (planeT*v.z>76.0) { break; }
        if (i>1.0 && eye.x+planeT*v.x>1.173+(8.0-i)*0.617+0.619*sin(1.596*i)) { continue; }
        float rim = (eye.y+0.37*i-0.091)*inv;
        vec4 c = contour(eye.xz+v.xz*rim);
        vec4 w = contour(eye.xz+v.xz*planeT);
        float bank = w.x-i;
        if (max(w.x,c.x)<i-c.y) { return vec4(planeT,i,0.0,bank); }
        if (c.x>i+c.y && c.x<i+0.66 && i<6.0) {
            // Short blades on the crest. Reconstruct the position where
            // the ray crosses this contour above the water plane.
            float highT = (eye.y+0.376*i-0.413)*inv;
            float pre = contour(eye.xz+highT*v.xz).x;
            if (pre<i && c.x>pre+0.0001) {
                float bladeT = mix(highT,rim,(i-pre)/(c.x-pre));
                vec3 q = eye+v*bladeT;
                float x = q.x-0.673*q.z;
                float s = q.y+0.37*i-0.079;
                float a = sat(0.14+1.073*noise2(vec2(x*2.319,i)));
                float bent = x+0.181*s*sin(3.619*x+clockPhase())+0.039*s*sin(17.0*x);
                float tuft = bent*6.73;
                for (int n = -1; n<=1; n++) {
                    float id = floor(tuft)+float(n);
                    float key = hashCell(vec2(id,i));
                    float span = tuft-id-0.16-0.69*key;
                    float mask = smoothstep(0.196,0.73,key);
                    float dx = span/(0.59+2.91*s);
                    float point = 4.17*dx+0.261*sin(11.0*dx+key)+key;
                    float seed = hashCell(vec2(floor(point)+21.11*id,i));
                    float bladeH = (0.047+0.25*a)*(0.36+0.64*seed)*mask*ridge(dx,0.473);
                    float taper = 0.41*(1.0-sat(s/max(0.001,bladeH)));
                    if (s<bladeH && abs(fract(point)-0.153-0.667*seed)<taper) { return vec4(bladeT,i,2.0,seed); }
                }
            }
        }
        if (min(w.x,c.x)>i+c.y) { continue; }
        float u = sat((i-c.y-c.x)/max(w.x-c.x,0.0001));
        if (c.x>i+c.y && w.x<c.x) { u = sat((c.x-i-c.y)/(c.x-w.x)); }
        float h = max(0.014,c.z*(0.85+0.26*c.w)*(1.0-sq(sat(abs(c.x-i)*9.7))));
        float d = mix(planeT-h*inv,planeT,u);
        return vec4(d,i,1.0,bank);
    }
    return vec4(314.0,-1.0,0.0,0.0);
}
// The moon is just below the pass. Overlapping limestone domes
// separate into the mist each time a valley opens up between them.
float dome(vec2 q, float i) {
    float u = floor(q.x)+i;
    float key = hashCell(vec2(u,39.0+q.y));
    float x = q.x-u-0.31-0.37*key;
    float h = 0.316+0.191*fract(key*31.7);
    return h*inversesqrt(1.0+sq(sq(x/(0.376+0.273*key))));
}
vec3 mountain(vec3 eye, vec3 ray, float t) {
    vec2 dir = ray.xy/max(0.12,ray.z);
    vec2 cloudUV = dir*vec2(2.6,7.2)+0.18*vec2(sin(t),cos(t));
    vec4 head = fieldAt(cloudUV);
    float vapor = head.x+0.247*(head.z-0.5);
    vec3 zenith = vec3(0.051,0.134,0.314);
    vec3 moonHorizon = vec3(0.236,0.386,0.669);
    vec3 sky = mix(zenith,moonHorizon,exp(-4.2*max(0.0,dir.y-0.10*vapor)))*(0.48+0.72*vapor);
    float glare = length(ray-sun());
    sky += moonHorizon*(0.42*exp(-3.8*glare)+0.72*exp(-28.0*glare));
    // Composite front to back so a solid bluff hides all farther ridges.
    vec3 ridges = vec3(0.0);
    float through = 1.0;
    for (int k = 4; k>=0; k--) {
        float f = float(k);
        float z = 391.0/(1.0+0.288*f*f);
        if (z<=eye.z) { continue; }
        vec2 q = (eye.xy+dir*(z-eye.z))/z;
        float x = q.x*(6.07-0.971*f)+41.3*f;
        vec2 uv = vec2(x,5.0+f);
        float h = max(max(dome(uv,-1.0),dome(uv,0.0)),dome(uv,1.0));
        float hill = smoothstep(0.051,0.71,abs(q.x-0.098));
        h = -0.016*f+h*(1.0-0.089*f)*(0.74+0.364*hill);
        h -= f*0.055*ridge(q.x-0.023,0.151+0.031*f);
        if (q.y>h+0.18) { continue; }
        vec2 p = q+vec2(3.393*f,4.047*f);
        vec4 ridgeV = fieldAt(p*vec2(6.71,4.79));
        vec4 fissure = fieldAt(p*vec2(18.31,3.17)+0.231*ridgeV.zy);
        vec4 trees = fieldAt(p*vec2(21.5,26.0)+ridgeV.xy*0.47);
        float canopy = 0.41*trees.x+0.34*trees.z+0.266*trees.w;
        float below = h-q.y+0.048*(ridgeV.y-0.41)+0.032*(fissure.y-0.39)+0.027*(canopy-0.55);
        if (below< -0.002) { continue; }
        float limestone = smoothstep(0.493,0.801,0.71*fissure.x+0.59*fissure.y+0.187*fissure.w-0.491*canopy);
        limestone *= smoothstep(0.029,0.16,below+0.21*(ridgeV.x-0.55));
        vec3 forest = vec3(0.0037,0.011,0.023)*(0.274+2.69*canopy*canopy);
        vec3 karst = mix(forest,vec3(0.091,0.133,0.215)*(0.17+1.71*sq(fissure.w)),limestone);
        vec2 drift = vec2(0.306*sin(t+f),0.131*cos(t+f));
        vec4 fog = fieldAt(p*vec2(4.871,13.41)+drift+0.431*ridgeV.xy);
        vec4 puff = fieldAt(p*vec2(9.17,27.0)+0.21*fog.xy+drift);
        float layer = ridge(q.y-0.231+0.041*f+0.073*(ridgeV.x-0.49),0.021+0.051*fog.x);
        float mist = layer*smoothstep(0.281,0.82,0.54*fog.x+0.21*puff.y+0.31*ridgeV.y+0.099);
        float density = (0.357+veil)*(0.00297*z+1.081*mist+0.27*ridge(q.y,0.055));
        vec3 air = mix(vec3(0.063,0.142,0.289),vec3(0.239,0.398,0.691),mist);
        vec3 bluff = mix(karst,air,1.0-exp(-density));
        float opacity = smoothstep(-0.001,0.001,below)*smoothstep(0.0,13.0,z-eye.z);
        ridges += bluff*(opacity*through);
        through *= 1.0-opacity;
        if (through<=0.0) { break; }
    }
    sky = ridges+sky*through;
    vec2 q = (eye.xy+dir*(41.7-eye.z))/41.7;
    if (eye.z<41.7 && q.x>0.171) {
        vec4 crown = fieldAt(q*vec2(12.173,11.931));
        vec4 leaf = fieldAt(q*vec2(29.3,17.47)+0.319*crown.yz);
        float bank = -0.18+0.37*smoothstep(0.267,1.22,q.x)+0.093*sin(q.x*7.31);
        float h = bank+0.16*(crown.x-0.5)+0.067*(leaf.y-0.43)+0.039*(leaf.w-0.37)-q.y;
        float tint = sq(sat(0.71*crown.y+0.97*leaf.w-0.39));
        vec3 soil = vec3(0.003,0.011,0.016)+tint*vec3(0.019,0.046,0.033);
        sky = mix(sky,soil,smoothstep(-0.001,0.001,h)*smoothstep(0.0,4.0,41.7-eye.z)*smoothstep(0.23,0.31,q.x));
    }
    return sky;
}

float river(float z) {
    float mainFlow = 10.011+6.97*cos(0.163*(z-20.0))+0.107*(z-20.0)+2.4*sin(0.313*z);
    float wall = smoothstep(21.0,25.0,z)*(1.0-smoothstep(33.0,38.0,z));
    return mix(mainFlow,55.76-1.52*z,wall);
}
float embankment(vec2 p) {
    return abs(p.x-river(p.y))-8.031-0.913*noise2(p*0.344);
}

// Stagger houses on the opposite bank. Each cluster looks into the same
// water from above and from below through the reflected ray.
vec3 village(vec3 eye, vec3 ray, float t) {
    vec3 sky = mountain(eye,ray,t);
    if (ray.y>0.097 || ray.z<=0.0) { return sky; }
    for (int i = 0; i < 7; i++) {
        float f = float(i);
        float z = 181.0/(1.0+0.123*f*f);
        float d = (z-eye.z)/max(0.1,ray.z);
        if (d<=0.0) { continue; }
        vec2 p = eye.xy+d*ray.xy;
        float x = p.x-river(z);
        float span = 1.793+0.81*fract(f*0.631);
        float j = floor(x/span);
        float key = hashCell(vec2(j,17.0+f));
        float gap = abs(x)-7.907;
        if (gap<0.0 || gap>=21.0 || (x<0.0 && f>2.0)) { continue; }
        float ridgeLine = 0.21+0.0687*gap+0.19*sin(x*0.373+f)+0.34*key;
        float y = p.y+4.67-ridgeLine;
        if (y>3.7 || (ray.y<0.0 && p.y< -4.87)) { continue; }
        float group = noise2(vec2(f,j*0.319));
        float halfW = 0.61+0.283*key;
        float dx = abs(fract(x/span)-0.5)*2.0/halfW;
        float roof = 0.426+0.419*key+0.46*sq(1.0-dx)+0.171*sq(sq(dx));
        float shingle = smoothstep(0.123,0.317,key)*smoothstep(0.12,1.0,gap)*(1.0-smoothstep(0.91,1.07,dx));
        shingle *= smoothstep(0.301,0.538,group)*(1.0-smoothstep(6.0,21.0,gap));
        float window = ridge(y-0.286,0.143)*(0.183+0.817*smoothstep(-0.4,0.18,sin(13.0*dx)));
        float wall = 1.0-smoothstep(0.68,0.895,dx);
        float lit = sat(0.637+0.38*cos(key*21.71+2.0*t));
        vec3 timber = vec3(0.024,0.051,0.081)*(0.49+0.31*key);
        vec3 building = timber+vec3(8.153,2.159,0.294)*window*wall*flame*lit;
        building += vec3(0.67,0.217,0.053)*ridge(y-roof+0.17,0.089)*flame*lit;
        sky = mix(sky,building,shingle*(1.0-smoothstep(roof,roof+0.071,y))*smoothstep(0.0,5.0,d));
        float path = ridge(y+0.13,0.147)*ridge(dx-0.63,0.19)*(1.0-smoothstep(5.0,17.0,gap));
        sky += vec3(3.37,0.927,0.13)*path*key;
    }
    return sky;
}
// Trace light from the procession at the far bend in several depth
// bands. The lowest strings follow switchbacks on the hillsides.
vec3 procession(vec3 eye, vec3 ray, float depth, float t) {
    vec2 dir = ray.xy/max(ray.z,0.17);
    if (dir.y>0.27 || dir.y< -0.16 || depth<40.0) { return vec3(0.0); }
    vec3 glow = vec3(0.0);
    for (int j = 0; j<4; j++) {
        float f = float(j);
        float z = 61.0+26.17*f;
        float d = (z-eye.z)/max(0.1,ray.z);
        if (d>=depth || d<0.0) { continue; }
        vec2 p = eye.xy+dir*(z-eye.z);
        float x = p.x/z;
        float y = p.y/z;
        float shelf = -0.026+0.092*abs(x-0.13)*sin(f+0.39)+0.014*sin(17.0*x+4.13*f);
        vec2 q = turn(p,0.217+f*1.319)*(1.36-0.253*f)+vec2(0.149*sin(p.y*0.794),0.213*sin(p.x*1.19));
        if (j>=2) {
            q -= vec2(1.31*sin(t+f),1.33*sin(t*2.0-f));
            shelf += 0.081+0.031*cos(6.31*x+f);
        }
        vec2 cell = floor(q);
        float seed = hashCell(cell+vec2(17.0,f));
        float bright = hashCell(cell+vec2(0.0,134.0+f));
        vec2 c = fract(q)-vec2(0.251+seed*0.471,0.279+0.431*fract(seed*41.91));
        float width = 0.008+0.0034*f;
        float line = ridge(y-shelf,width);
        float path = ridge(x-0.09,0.39+0.026*f)*line;
        float fire = smoothstep(0.441,0.971,bright);
        float dotR = length(c);
        float glowR = ridge(dotR,0.161)*0.41+ridge(dotR,0.073)*1.91;
        glowR *= 1.0-smoothstep(0.19,0.249,dotR);
        float strength = 1.0;
        if (j>=2) {
            strength = 0.619;
            path = ridge(x-0.079,0.293)*ridge(y-shelf,0.071);
            fire = smoothstep(0.833,0.966,bright);
        }
        float lamp = fire*glowR*(0.78+0.22*sin(3.0*t+13.17*seed));
        vec3 light = vec3(8.16,2.171,0.34)*lamp+vec3(0.131,0.029,0.01)*ridge(y-shelf,0.067);
        glow += light*strength*(0.37+0.71*flame)*path*smoothstep(0.0,3.51,depth-d);
    }
    return glow;
}
// The near turn of the river runs along a timber quay. Trace the
// veranda and swept roof faces in the local frame of the waterfront.
vec4 waterfront(vec3 eye, vec3 ray, float limit, float t) {
    vec2 N = vec2(0.54962,0.83539);
    vec2 U = vec2(N.y,-N.x);
    float along = dot(ray.xz,N);
    vec4 best = vec4(0.0,0.0,0.0,limit);
    if (along<0.113 || ray.y>0.611) { return best; }
    float rcp = 1.0/along;
    float z0 = dot(eye.xz,N);
    float dx = dot(ray.xz,U);
    for (int j = 0; j<3; j++) {
        float f = float(2-j);
        float d = (35.156+f*1.573-z0)*rcp;
        if (d<0.0 || d-0.417>best.a) { continue; }
        vec3 p = eye+d*ray;
        float v = p.y+4.67-0.133-0.416*f;
        if (p.x<7.4 || p.x>26.1 || v< -0.34 || v>3.3) { continue; }
        float lateral = dot(p.xz,U)+0.331*f;
        float clump = noise2(vec2(lateral*0.376,12.41*f));
        if (p.x<11.5+1.47*f || clump<0.291) { continue; }
        float cell = floor(lateral/1.731);
        float key = hashCell(vec2(cell,11.0+f));
        float a = hashCell(vec2(cell,89.0+f));
        float u = lateral-1.731*(cell+0.5)+0.14*(key-0.5);
        float base = 0.261*a+0.041*f+0.31*abs(sin(1.91*cell+3.413*f));
        float r = 0.339+0.256*a;
        float height = 0.513+floor(1.594*key)*0.289;
        float edge = abs(u)/r;
        float y = v-base;
        float visible = smoothstep(7.91,11.0,p.x)*(1.0-smoothstep(23.51,25.99,p.x));
        float warm = 0.73+0.17*cos(3.0*t+a*34.0)+0.22*flame;
        float crack = 0.51+0.47*ridge(fract(u*4.11)-0.31,0.314);
        vec3 wood = vec3(0.047,0.031,0.027)*crack;
        vec3 gold = vec3(3.31,1.113,0.221)*warm*(0.49+0.44*a);
        gold *= 0.271+0.911*smoothstep(0.381,0.748,key);
        float yFloor = fract((height-y)*2.81);
        float bay = abs(fract(u*3.61+0.5)-0.5);
        float win = (1.0-smoothstep(0.29,0.437,bay))*ridge(yFloor-0.481,0.25);
        win *= smoothstep(0.101,0.274,y)*smoothstep(0.11,0.46,hashCell(vec2(floor(lateral*3.61),6.0+floor(y*2.81))));
        if (edge<0.943 && y<height && y> -0.251 && key>0.13 && visible>0.15 && d<best.a) {
            vec3 walls = wood+gold*win*visible;
            walls += gold*0.43*ridge(height-y-0.09,0.04)*visible;
            walls += vec3(0.098,0.047,0.013)*crack*sat(height-y);
            if (y<0.031) { walls = vec3(0.016,0.023,0.027)*crack; }
            best = vec4(walls,d);
        }
        // Roof extends over the facade. The rise towards the ridge is
        // linear in the depth of each tile, with a kick up at the ends.
        float pitch = 0.831;
        float den = pitch*along-ray.y;
        if (abs(den)<0.001) { continue; }
        float lift = 0.159*sq(sq(sat(edge*0.921)));
        float delta = (v-base-height-lift-0.181)/den;
        float depth = delta*along;
        float eave = abs(u+delta*dx)/(r+0.112);
        if (eave<=1.0 && depth>=-0.219 && depth<0.381 && d+delta<best.a && key>0.13 && visible>0.15) {
            float tile = 0.604+0.371*cos(97.0*(u+delta*dx));
            vec3 roof = vec3(0.031,0.077,0.156)*tile;
            roof += vec3(0.064,0.119,0.187)*ridge(depth-0.346,0.031);
            roof += gold*visible*0.217*ridge(depth+0.213,0.057);
            best = vec4(roof,d+delta);
        }
    }
    // A thicket at the waterline leaves glimpses of the facades.
    float dist = (34.787-z0)*rcp;
    vec3 p = eye+dist*ray;
    if (dist>0.0 && dist<best.a && p.x>8.9 && p.x<32.0 && p.y> -4.67 && p.y< -1.71) {
        float s = dot(p.xz,U);
        float id = floor(s*0.69);
        float seed = hashCell(vec2(id,271.0));
        float x = fract(s*0.69)-0.41-0.166*seed;
        float y = p.y+4.67;
        vec4 fol = fieldAt(vec2(s*0.467,y*0.693));
        float rough = 0.68*(fol.y-0.49)+0.57*(fol.w-0.5);
        float h = 0.241+2.086*sq(seed);
        float radius = (0.19+0.234*seed);
        float branch = abs(x-0.091*sin(y*3.71))*(1.411+0.4*y);
        vec2 twig = vec2(x/radius,(y-h*0.74)/(0.51*h));
        float canopy = length(twig);
        canopy = min(canopy,length((twig-vec2(-0.681,0.07+0.29*seed))*1.32));
        canopy = min(canopy,length((twig-vec2(0.61,-0.49+0.72*seed))*1.37))+rough;
        float shrubs = 0.067+0.329*fol.x+0.174*fol.z;
        if (canopy<0.97 || (branch<0.041 && y<h) || y<shrubs) {
            vec3 leaves = vec3(0.011,0.031,0.027)*(0.24+0.71*fol.w);
            leaves += vec3(0.173,0.081,0.013)*ridge(canopy-0.89,0.16)*fol.z*fol.w*sat(1.31*twig.x);
            best = vec4(leaves,dist);
        }
    }
    return best;
}
vec3 ground(vec3 p, vec3 ray, float t, float sunlit) {
    vec2 stalk = p.xz*vec2(2.171,2.47)+vec2(0.056*sin(t+0.91*p.z),0.0);
    vec4 clump = fieldAt(stalk*0.44);
    vec4 straw = fieldAt(stalk*vec2(1.119,0.517));
    float blade = smoothstep(0.21,0.714,0.34*straw.y+0.79*clump.x);
    float tuft = 0.346*straw.w+0.547*clump.z;
    vec3 deepPaddy = vec3(0.002,0.009,0.011);
    vec3 lushGrass = vec3(0.044,0.113,0.036);
    vec3 leaves = mix(deepPaddy,lushGrass,blade);
    vec3 moonSheen = vec3(0.08,0.17,0.317)*pow(tuft,7.0);
    vec3 amber = vec3(0.261,0.102,0.013)*flame*smoothstep(0.59,0.95,tuft)*(0.28+0.72*sunlit);
    return leaves*(0.267+0.61*tuft*(0.297+0.55*sunlit))+moonSheen+amber;
}
vec3 bankLight(vec3 p, float t, vec3 col) {
    vec4 grove = fieldAt(p.xz*0.17);
    float thicket = 0.407*grove.x+0.44*grove.y+0.124*grove.w;
    vec3 trees = col*(0.23+0.77*thicket);
    float d = abs(embankment(p.xz));
    float trail = ridge(d-1.477,0.67)+0.273*ridge(d-7.11,1.713);
    vec2 house = p.xz*vec2(1.19,0.671);
    vec2 j = floor(house);
    float key = hashCell(j);
    vec2 delta = fract(house)-vec2(0.207+0.519*key,0.241+0.467*fract(key*21.03));
    float a = 0.629+0.34*cos(2.0*t+key*38.17);
    float lights = key*trail*(ridge(length(delta),0.124)+0.039*ridge(length(delta),0.41));
    return trees+vec3(10.0,3.17,0.51)*lights*flame*a;
}
// Spill follows the same lanterns that cast a reflection in the paddy.
vec3 terraceGrass(vec3 p, vec3 ray, vec4 info, float t) {
    vec3 wet = ground(p,ray,t,transmission(p));
    float fiber = noise2(p.xz*vec2(53.0,47.0));
    float light = 0.0;
    if (info.y<6.0) {
        for (int j = 0; j<8; j++) {
            vec4 bulb = texelFetch(poseTex,ivec2(0,152+int(info.y)*8+j),0);
            vec3 d = bulb.xyz-p;
            float flicker = 0.71+0.29*cos(3.0*t+bulb.w*29.131);
            light += 0.041*flicker/(0.037+dot(d,d));
        }
    }
    wet *= 0.711+0.77*fiber;
    wet += vec3(0.649,0.276,0.031)*light*flame*(0.31+fiber);
    if (info.z>1.5) { wet *= 0.79+info.w*1.393; }
    return wet;
}
vec3 terraceWater(vec3 p, vec3 ray, vec3 eye, float t, float edge) {
    vec2 flow = vec2(cos(t * 2.0), sin(t * 2.0));
    float eddy = fbm(p.xz * vec2(2.4, 3.8) + flow * 0.55);
    float current = noise2(p.xz * vec2(7.0, 18.0) + flow * 0.8 + vec2(eddy * 1.8));
    vec3 up = normalize(vec3((eddy - 0.5) * 0.022, 1.0, (current - 0.5) * 0.071));
    vec3 bounce = reflect(ray, up);
    bounce.y = max(0.002, bounce.y);
    bounce = normalize(bounce);
    vec3 rh = trace(p, bounce, 140.0,33554431u);
    vec3 skyMirror = village(p, bounce, t) * 1.43;
    vec3 reflection = skyMirror;
    if (rh.y > -0.5) {
        vec3 rp = p + bounce * rh.x;
        reflection = mix(objectLight(rp, bounce, rh, t, transmission(rp))*(1.0+step(151.5,rh.y)*3.151), skyMirror, 1.0 - exp(-0.014 * rh.x));
    }
    if (p.y< -4.1) {
        vec4 wharf = waterfront(p,bounce,rh.x,t);
        if (wharf.a<rh.x) { reflection = wharf.rgb; }
    }
    float bundEdge = exp(-12.0*abs(edge));
    float fres = 0.45 + 0.531 * pow(1.0 - sat(-ray.y), 2.8);
    vec3 col = mix(vec3(0.031, 0.067, 0.131), reflection, fres);
    col += vec3(0.079, 0.041, 0.017) * bundEdge * (0.22 + 0.55 * current) * flame;
    return col;
}

vec4 draw(vec2 uv) {
    float t = clockPhase();
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 stepHit = terrace(eye,ray);
    float riverT = min(311.0,(eye.y+4.67)/max(0.0001,-ray.y));
    float limit = min(riverT,stepHit.x);
    vec3 hit = trace(eye,ray,limit,flocks(ray));
    float depth = hit.x;
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (hit.y>=0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
        color *= mix(1.0,4.8,smoothstep(17.0,53.0,depth));
        if (hit.y>=152.0) { color *= vec3(2.78,2.16,0.799); }
    } else if (stepHit.y>=0.0) {
        if (stepHit.z>0.5) {
            color = terraceGrass(p,ray,stepHit,t);
        } else {
            color = terraceWater(p,ray,eye,t,stepHit.w);
        }
    } else if (riverT<180.0) {
        float bank = embankment(p.xz);
        if (bank>0.0) {
            color = bankLight(p,t,ground(p,ray,t,transmission(p)));
        } else {
            color = terraceWater(p,ray,eye,t,bank);
            float ripple = fieldAt(p.xz*vec2(0.29,1.34)+vec2(sin(t),cos(t))).y;
            float lamp = exp(-0.369*abs(bank))*sq(ripple);
            color += vec3(0.661,0.18,0.041)*lamp*flame;
        }
    } else {
        color = village(eye,ray,t);
    }
    if (hit.y<0.0 && stepHit.y<0.0 && riverT>96.0 && riverT<180.0) {
        vec3 distant = village(eye,ray,t);
        color = mix(color,distant,smoothstep(96.0,180.0,riverT));
    }
    if (ray.x>0.0 && ray.y<0.0) {
        vec4 wharf = waterfront(eye,ray,depth,t);
        if (wharf.a<depth) { color = wharf.rgb; depth = wharf.a; }
    }
    color += procession(eye,ray,depth,t);
    float haze = 1.0-exp(-min(depth,74.0)*0.00371*(0.37+veil));
    vec3 air = vec3(0.039,0.097,0.24)*(0.64+0.38*ray.y);
    return vec4(mix(color,air,haze),depth);
}

void main() { fragColor = draw(v_texCoord); }

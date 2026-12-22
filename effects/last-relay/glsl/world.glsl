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
uniform float scan;
uniform float ion;
uniform highp sampler2D landTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D skyTex;
uniform highp sampler2D atlasTex;
uniform highp sampler2D partTex;
uniform highp sampler2D binTex;
uniform highp sampler2D stormTex;
uniform highp sampler2D grassTex;
uniform highp sampler2D depthTex;
uniform highp sampler2D coverTex;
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

float fbm4(vec2 q) {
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
float ridge(float d, float w) { return exp(-sq(d/w)); }
float flank(float x) { return mix(-1.0,1.0,step(0.0,x)); }
vec3 safeUnit(vec3 p) { return p*inversesqrt(max(1.0e-12,dot(p,p))); }

float loopTime() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = loopTime();
    return vec3(-0.27+1.713*(travel-0.5),1.113+0.484*(altitude-0.5)+0.051*sin(t),-2.01+1.71*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float portrait = 1.0-smoothstep(0.711,1.493,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.211);
    film = turn(film,0.0063*sin(2.0*loopTime()+0.13));
    vec2 yz = turn(vec2(film.y,1.011-0.061*portrait),-0.191+0.027*(altitude-0.5)-0.039*portrait);
    vec2 xz = turn(vec2(film.x,yz.y),0.072*(travel-0.5)+0.317*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 stormDir() { return normalize(vec3(0.47, 0.42, 0.82)); }

vec2 stormSurges(float t) {
    float s1 = pow(sat(0.46 + 0.54 * sin(t - 0.45) + 0.24 * sin(3.0 * t + 0.55)), 2.8);
    float s2 = pow(sat(0.42 + 0.58 * cos(2.0 * t + 1.05)), 3.6);
    return vec2(s1, s2);
}

vec4 fieldAt(vec2 p) {
    vec2 q = abs(fract(p/9.0)*2.0-vec2(1.0))*766.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(atlasTex,i,0),texelFetch(atlasTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(atlasTex,i+ivec2(0,1),0),texelFetch(atlasTex,i+ivec2(1,1),0),f.x),f.y);
}
vec4 landAt(vec2 p) {
    vec2 uv = vec2(p.x/(2.619*(p.y+4.0))+0.5,log(max(0.0001,1.0+p.y/4.0))/2.917);
    vec2 px = clamp(uv*vec2(1024.0,704.0)-vec2(0.5),vec2(0.0),vec2(1022.999,702.999));
    ivec2 i = ivec2(px);
    vec2 f = fract(px);
    return mix(mix(texelFetch(landTex,i,0),texelFetch(landTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0),texelFetch(landTex,i+ivec2(1,1),0),f.x),f.y);
}
// Compress the zenith into the upper strip for tall viewports.
vec2 cloudWindow(vec2 dir) {
    float dy = max(0.0,dir.y-0.713);
    return vec2(dir.x,min(dir.y,0.713)+dy/(1.0+dy*2.983));
}
vec3 lightning(vec2 dir, float t) {
    if (dir.y< -0.061 || dir.y>0.71 || dir.x< -0.37 || dir.x>1.117) { return vec3(0.0); }
    vec2 surges = stormSurges(t);
    float amp1 = (0.24+0.82*ion)*(0.751+1.617*surges.x);
    float amp2 = (0.18+0.84*ion)*(0.41+1.37*surges.y);
    float total = 0.0;
    float corona = 0.0;
    for (int j = 0; j<12; j++) {
        if ((dir.x< -0.071 && j<10) || (dir.x>0.084 && j>=10)) { continue; }
        vec4 span = texelFetch(stormTex,ivec2(768,j),0);
        vec2 axis = span.zw-span.xy;
        float q = dot(dir-span.xy,axis)/max(0.000001,dot(axis,axis));
        if (q< -0.23 || q>1.23) { continue; }
        vec2 coarse = dir-span.xy-axis*q;
        if (dot(coarse,coarse)>0.026) { continue; }
        float x = sat(q)*766.999;
        ivec2 uv = ivec2(int(x),j);
        vec4 wave = mix(texelFetch(stormTex,uv,0),texelFetch(stormTex,uv+ivec2(1,0),0),fract(x));
        float dist = length(wave.xy-dir);
        float w = wave.z;
        float pulse = amp1;
        if (j>=10) { pulse = amp2*0.831; }
        float taper = 1.0-smoothstep(0.73,1.013,q);
        if (j==0 || j==10) { taper = 1.0; }
        float power = w*(0.731+0.54*wave.w)*pulse*taper;
        total += power*exp(-dist/(0.000513+0.000721*w));
        float soft = 1.0-smoothstep(0.009,0.026,dot(coarse,coarse));
        soft *= smoothstep(-0.23,0.0,q)*(1.0-smoothstep(1.0,1.23,q));
        corona += power*soft*(0.151*exp(-dist/0.004)+0.039*exp(-dist/0.018));
    }
    vec3 core = vec3(3.41,4.61,3.61);
    vec3 arc = vec3(0.941,1.493,0.863);
    return arc*(total+corona)+core*sq(sat(total*0.781))*1.877;
}
vec3 background(vec3 eye, vec3 ray, float t) {
    vec2 dir = ray.xy/max(0.163,ray.z);
    vec2 px = clamp((cloudWindow(dir)/vec2(2.847,1.261)+vec2(0.5,0.137))*vec2(576.0,288.0)-vec2(0.5),vec2(0.0),vec2(574.99,286.99));
    ivec2 i = ivec2(px);
    vec2 f = fract(px);
    vec4 storm = mix(mix(texelFetch(skyTex,i,0),texelFetch(skyTex,i+ivec2(1,0),0),f.x),
                     mix(texelFetch(skyTex,i+ivec2(0,1),0),texelFetch(skyTex,i+ivec2(1,1),0),f.x),f.y);
    vec3 col = storm.rgb+lightning(dir,t)*(1.291+0.387*storm.a);
    if (dir.y>0.211) { return col; }
    for (int h = 0; h<4; h++) {
        float k = float(h);
        float z = 246.1/(1.0+0.23*k*k);
        vec2 p = eye.xy+dir*(z-eye.z);
        vec4 crest = fieldAt(vec2(p.x*0.00673+1.27*k,0.971*k));
        vec4 low = fieldAt(p*0.081);
        float saddle = smoothstep(0.041,0.731,abs(p.x/z+0.141-0.093*k));
        float rel = 0.081+0.041*crest.x+0.046*saddle+0.019*sin(p.x*0.081+3.1*k)-0.014*k;
        float fade = p.y/z-rel-0.008*(low.y-0.5);
        float weight = 1.0-smoothstep(-0.003,0.003,fade);
        vec3 slope = vec3(0.181,0.237,0.193)*(0.139+0.489*low.x+0.139*low.z);
        vec3 mist = vec3(0.417,0.544,0.429)*(0.611+0.49*crest.x);
        col = mix(col,mix(mist,slope,(0.13+0.191*k)*smoothstep(-0.077,0.01,fade)),weight);
    }
    return col;
}
struct Hit {
    float t;
    vec3 n;
    int kind;
    vec3 tag;
    vec3 lp;
    float cover;
};

Hit emptyHit(float limit) {
    return Hit(limit,vec3(0.0,1.0,0.0),0,vec3(0.0),vec3(0.0),1.0);
}

vec4 slab(vec3 eye, vec3 ray, vec3 halfSize) {
    vec3 inv = vec3(flank(ray.x),flank(ray.y),flank(ray.z))/max(abs(ray),vec3(0.0000001));
    vec3 a = -eye*inv;
    vec3 b = halfSize*abs(inv);
    vec3 front = a-b;
    vec3 back = a+b;
    float dist = max(front.x,max(front.y,front.z));
    vec3 n = vec3(0.0,0.0,-flank(ray.z));
    if (front.x==dist) { n = vec3(-flank(ray.x),0.0,0.0); }
    if (front.y==dist) { n = vec3(0.0,-flank(ray.y),0.0); }
    if (dist>min(back.x,min(back.y,back.z))) { return vec4(0.0); }
    return vec4(n,dist);
}

// Solve in the plane perpendicular to a tube. The closest point
// avoids losing a narrow strut's radius in a distant discriminant.
vec4 tube(vec3 eye, vec3 ray, vec3 a, vec3 b, float r) {
    vec3 axis = b-a;
    vec3 rel = eye-a;
    vec3 scaled = axis/max(dot(axis,axis),0.0000001);
    vec3 p = rel-scaled*dot(axis,rel);
    vec3 v = ray-scaled*dot(axis,ray);
    float inv = 1.0/max(0.0000001,dot(v,v));
    float t = -dot(v,p)*inv;
    vec3 foot = p+t*v;
    float disc = r*r-dot(foot,foot);
    if (disc>=0.0) {
        float dist = t-sqrt(disc*inv);
        float section = dot(scaled,rel+ray*dist);
        if (section>=0.0 && section<=1.0) { return vec4(safeUnit(p+dist*v),dist); }
    }
    float den = dot(scaled,ray);
    if (abs(den)>0.000001) {
        float cap = 0.0;
        if (den<0.0) { cap = 1.0; }
        float dist = (cap-dot(scaled,rel))/den;
        vec3 point = p+dist*v;
        if (dot(point,point)<r*r) { return vec4(-flank(den)*safeUnit(axis),dist); }
    }
    return vec4(0.0);
}
// Slope bins are local to a station. Reflection uses a virtual
// camera beneath the bog and an independently projected set of bins.
vec3 stationWindow(vec3 eye, int d) {
    vec4 base = texelFetch(poseTex,ivec2(3,d),0);
    vec3 q = base.xyz-eye;
    float scale = base.w/0.316;
    return vec3((q.xy+vec2(0.0,1.13*scale))/q.z,scale/q.z);
}
Hit support(vec3 eye, vec3 ray, int d, float r, vec3 base, int panel, Hit earlier) {
    Hit best = earlier;
    vec3 origin = (eye-base)/r;
    vec2 tr = turn(origin.xz,-0.231);
    vec2 vr = turn(ray.xz,-0.231);
    vec3 local = vec3(tr.x,origin.y,tr.y);
    vec3 v = vec3(vr.x,ray.y,vr.y);
    vec3 axisGap = local-vec3(0.0,0.376,0.0);
    vec3 edgeGap = axisGap-v*dot(axisGap,v);
    if (dot(edgeGap,edgeGap)<0.81) {
        for (int i = 0; i<7; i++) {
            vec4 x = vec4(0.0);
            int kind = 3;
            if (i<2) {
                vec3 center = vec3(0.0,0.061,0.0);
                vec3 box = vec3(0.449,0.233,0.449);
                if (i==1) { center.y = 0.299; box = vec3(0.467,0.017,0.467); }
                x = slab(local-center,v,box);
            } else {
                float low = 0.316;
                float high = 0.769;
                float radius = 0.177;
                if (i==3) { low = 0.63; high = 0.786; radius = 0.237; }
                if (i==4) { low = 0.782; high = 0.817; radius = 0.264; }
                if (i==5) { low = 0.413; high = 0.437; radius = 0.201; }
                if (i==6) { low = 0.729; high = 1.091; radius = 0.143; }
                x = tube(local,v,vec3(0.0,low,0.0),vec3(0.0,high,0.0),radius);
                kind = 7;
            }
            if (x.w>0.001 && x.w*r<best.t) {
                vec2 norm = turn(x.xz,0.231);
                vec3 p = local+v*x.w;
                best = Hit(x.w*r,vec3(norm.x,x.y,norm.y),kind,vec3(p.x+p.z,p.y*r,float(d)),p*r,1.0);
            }
        }
    }
    vec3 window = stationWindow(eye,d);
    vec2 coord = (ray.xy/max(0.001,ray.z)-window.xy)/(window.z*0.09167)+vec2(24.0);
    ivec2 cell = ivec2(clamp(floor(coord),vec2(0.0),vec2(47.0)));
    for (int layer = 0; layer<2; layer++) {
        vec4 words = texelFetch(binTex,cell+ivec2(0,48*(layer+d*2+panel)),0);
        for (int lane = 0; lane<4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j<20; j++) {
                if (bits==0u) { break; }
                int i = 160*d+80*layer+20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 a = texelFetch(partTex,ivec2(0,i),0);
                vec4 b = texelFetch(partTex,ivec2(1,i),0);
                vec4 hit = tube(eye,ray,a.xyz,b.xyz,a.w);
                if (hit.w>0.0 && hit.w<best.t) {
                    vec3 p = eye+ray*hit.w-base;
                    best = Hit(hit.w,hit.xyz,int(b.w),vec3(float(i),p.y,float(d)),p,1.0);
                }
            }
        }
    }
    return best;
}
// Resolve both branches of the paraboloid on both sides of the truss.
// The rolled edges of the purlins catch the light at grazing angles.
Hit bowl(vec3 eye, vec3 ray, int d, vec4 hub, vec4 aim, Hit prior) {
    vec3 right = texelFetch(poseTex,ivec2(2,d),0).xyz;
    vec3 up = cross(aim.xyz,right);
    vec3 rel = (eye-hub.xyz)/hub.w;
    vec3 p = vec3(dot(rel,right),dot(rel,up),dot(rel,aim.xyz));
    vec3 v = vec3(dot(ray,right),dot(ray,up),dot(ray,aim.xyz));
    float k = hub.w/(4.0*aim.w);
    float a = k*dot(v.xy,v.xy);
    float b = 2.0*k*dot(p.xy,v.xy)-v.z;
    Hit best = prior;
    // Folded lip between the skins. This closes the rim even where
    // an almost tangential line of sight slips between the two shells.
    float inv = 1.0/max(0.0000001,dot(v.xy,v.xy));
    float center = -dot(p.xy,v.xy)*inv;
    vec2 rim = p.xy+center*v.xy;
    float peak = (1.0-dot(rim,rim))*inv;
    if (peak>=0.0) {
        float chord = sqrt(peak);
        for (int j = 0; j<2; j++) {
            float t = center+chord*(float(j)*2.0-1.0);
            vec3 lp = p+v*t;
            if (t<=0.0 || t*hub.w>=best.t || min(abs(lp.z-k),abs(lp.z-k+0.087))>0.013) { continue; }
            vec3 n = safeUnit(right*lp.x+up*lp.y);
            if (dot(n,ray)>0.0) { n = -n; }
            best = Hit(t*hub.w,n,1,vec3(lp.xy,float(d)),lp*hub.w,1.0);
        }
    }
    for (int s = 0; s<2; s++) {
        float c = k*dot(p.xy,p.xy)-p.z-0.087*float(s);
        float h = b*b-4.0*a*c;
        if (h<0.0) { continue; }
        float q = -0.5*(b+flank(b)*sqrt(h));
        for (int j = 0; j<2; j++) {
            float t = q/max(0.0000001,a);
            if (j==1) { t = c*flank(q)/max(0.0000001,abs(q)); }
            if (t<0.0 || t*hub.w>=best.t) { continue; }
            vec3 lp = p+v*t;
            float r = length(lp.xy);
            if (r>1.0 || r<0.159) { continue; }
            float angular = atan(lp.y,lp.x)*3.819718634;
            float angle = angular;
            if (s==1) { angle += 0.5; }
            float rings = r*6.037;
            float rib = 0.2617994*r*(fract(angle+0.5)-0.5);
            float ring = (fract(rings+0.5)-0.5)/6.037;
            float screen = min(0.0237,t*0.601/min(resolution.x*1.211,resolution.y));
            float ribW = 0.0093;
            if (s==1) { ribW = 0.0059; }
            if (abs(fract(angle/6.0+0.5)-0.5)<0.036) { ribW *= 1.49; }
            float cover = 1.0;
            float ringW = 0.0081+0.004*smoothstep(0.79,0.97,r);
            vec2 radial = lp.xy/r;
            vec2 across = vec2(-radial.y,radial.x);
            vec2 bevel = vec2(0.0);
            int kind = 0;
            float side = abs(rib)-ribW;
            float hoop = abs(ring)-ringW;
            if (min(side,hoop)<screen*0.833) {
                cover = 1.0-smoothstep(-screen,screen,min(side,hoop));
                kind = 1;
                bevel = across*clamp(rib/ribW,-1.0,1.0);
                if (hoop<side) { bevel = radial*clamp(ring/ringW,-1.0,1.0); }
            } else if (s==1) {
                float diagonal = (fract(angle+rings*flank(sin(angle*0.7853982))+0.5)-0.5)*0.16;
                if (abs(diagonal)<0.00383+0.641*screen) {
                    kind = 1;
                    bevel = (across+radial)*clamp(diagonal*134.0,-0.73,0.73);
                    cover = 1.0-smoothstep(-screen,screen,abs(diagonal)-0.00383);
                }
            } else {
                float tile = hashCell(vec2(floor(angle)+float(d)*31.0,floor(rings)));
                float hole = fieldAt(lp.xy*2.71+vec2(1.419,float(d))).y;
                if (tile+0.41*(hole-0.5)+0.13*lp.x>0.663 || r<0.233) { kind = 2; }
            }
            if (kind==0) { continue; }
            vec3 n = vec3(lp.xy*(2.0*k),-1.0);
            if (dot(n,v)>0.0) { n = -n; }
            n += vec3(bevel,0.0)*1.21;
            vec3 normal = safeUnit(right*n.x+up*n.y+aim.xyz*n.z);
            best = Hit(t*hub.w,normal,kind,vec3(lp.xy,float(d)+0.25*float(s)),lp*hub.w,cover);
        }
    }
    return best;
}

vec3 coverAt(vec3 eye, vec3 ray) {
    vec2 ix = floor((ray.xy/max(ray.z,0.00001)+vec2(1.2,0.4))*80.0);
    if (ray.z<0.01 || ix.x<0.0 || ix.y<0.0 || ix.x>=192.0 || ix.y>=96.0) { return vec3(65535.0); }
    if (eye.y<0.0) { ix.y += 96.0; }
    return texelFetch(coverTex,ivec2(ix),0).xyz;
}

Hit stations(vec3 eye, vec3 ray, float limit, int panel) {
    Hit best = emptyHit(limit);
    uint antennas = uint(coverAt(eye,ray).z) & 63u;
    for (int it = 0; it<6; it++) {
        if (antennas==0u) { break; }
        int d = int(floatBitsToUint(float(antennas & (~antennas+1u)))>>23u)-127;
        antennas = antennas & (antennas-1u);
        vec4 hub = texelFetch(poseTex,ivec2(0,d),0);
        vec4 base = texelFetch(poseTex,ivec2(3,d),0);
        vec3 q = base.xyz+vec3(0.0,hub.w,0.0)-eye;
        float near = dot(q,ray);
        vec3 gap = q-ray*near;
        float radius = 1.471*hub.w;
        if (near-radius>best.t || near<0.0 || dot(gap,gap)>radius*radius) { continue; }
        vec4 aim = texelFetch(poseTex,ivec2(1,d),0);
        vec3 center = hub.xyz-eye;
        vec3 limb = center-ray*dot(ray,center);
        if (dot(limb,limb)<1.132*hub.w*hub.w) {
            best = bowl(eye,ray,d,hub,aim,best);
        }
        best = support(eye,ray,d,hub.w,base.xyz,panel,best);
    }
    return best;
}
vec3 shadeStructure(vec3 p, vec3 ray, Hit h, float t) {
    vec2 surges = stormSurges(t);
    float flash = (0.32 + 0.72 * ion) * (0.45 + 1.42 * surges.x + 0.50 * surges.y);
    vec3 lDir = stormDir();
    vec3 stormLight = vec3(0.70, 1.04, 0.66) * (0.68 + 1.18 * flash);
    vec3 ambSky = vec3(0.317, 0.373, 0.359) * (0.86 + 0.40 * flash);

    if (h.kind == 4) {
        float pulse = 0.72 + 0.28 * sin(2.0 * t + h.tag.z * 1.9);
        float centerGlow = 0.58 + 0.42 * sat(abs(dot(h.n, ray)));
        return vec3(23.0, 0.27, 0.09) * pulse * centerGlow;
    }

    float nDotL = sat(dot(h.n, lDir));
    float backRim = sat(dot(-h.n, lDir)) * 0.34;
    float fres = sq(sq(1.0 - sat(abs(dot(h.n, ray)))));
    vec3 refl = reflect(ray, h.n);
    float spec = pow(sat(dot(refl, lDir)), 44.0);

    vec3 sp = h.lp;
    float micro = fbm4(sp.xy * 4.4 + sp.zy * 3.6);
    float rust = smoothstep(0.32, 0.72, fbm4(sp.xz * 2.6 + vec2(sp.y * 3.2, h.tag.z * 5.0)));
    float wet = 0.42 + 0.58 * noise2(sp.xy * 22.0 + vec2(sp.z * 8.0));

    vec3 col = vec3(0.0);
    if (h.kind == 1 || h.kind == 5 || h.kind == 7) {
        // Wet rain-slicked dark iron space-frame ribs streaked with burnt-umber rust.
        vec3 darkSteel = vec3(0.056, 0.068, 0.062);
        vec3 rustIron = vec3(0.28, 0.118, 0.042);
        vec3 base = mix(darkSteel, rustIron, 0.37 * rust) * (0.48 + 0.78 * micro);
        float skyHemi = 0.44 + 0.44 * sat(h.n.y) + 0.24 * sat(-h.n.z);
        col = base * (ambSky * skyHemi + stormLight * (0.14 + 0.88 * nDotL + backRim));
        col += stormLight * (0.059 * fres + 0.246 * spec * wet) * (0.38 + 0.62 * micro);
        if (h.kind==7) {
            vec2 strip = vec2(atan(h.n.x,h.n.z+0.000001)*4.77465,sp.y*2.17);
            float rivet = length(fract(strip)-vec2(0.5));
            float band = ridge(fract(strip.y)-0.49,0.113);
            col *= 0.81+0.44*band;
            col += vec3(0.089,0.071,0.047)*band*ridge(rivet,0.109)*wet;
        }
    } else if (h.kind == 2) {
        vec3 galv = vec3(0.279, 0.296, 0.273);
        vec3 rustPatch = vec3(0.285, 0.125, 0.046);
        float corrug = 0.841+0.27*noise2(sp.xy*17.3)+0.11*noise2(sp.zy*31.7);
        vec3 base = mix(galv, rustPatch, 0.66 * rust) * corrug * (0.50 + 0.78 * micro);
        float mossEdge = smoothstep(0.50, 0.80, fbm4(sp.xy * 4.8 + vec2(3.2))) * sat(-h.tag.y + 0.36);
        base = mix(base, vec3(0.11, 0.165, 0.042), 0.65 * mossEdge);
        float skyHemi = 0.46 + 0.44 * sat(h.n.y) + 0.24 * sat(-h.n.z);
        col = base * (ambSky * skyHemi + stormLight * (0.15 + 0.90 * nDotL));
        col += stormLight * (0.16 * fres + 0.47 * spec * wet);
    } else if (h.kind == 3) {
        float bands = 0.74 + 0.26 * smoothstep(0.04, 0.13, abs(fract(sp.y * 1.45) - 0.5));
        float streak = smoothstep(0.36, 0.76, fbm4(vec2(h.tag.x * 10.0, sp.y * 0.75)));
        vec3 concrete = vec3(0.31, 0.325, 0.295) * bands * (0.54 + 0.72 * micro);
        concrete = mix(concrete, vec3(0.27, 0.11, 0.04), 0.391 * streak * smoothstep(0.25, 1.0, h.tag.y));
        float baseMoss = (1.0 - smoothstep(0.04, 0.66, h.tag.y)) * smoothstep(0.24, 0.70, micro);
        float topMoss = smoothstep(0.52, 0.90, h.n.y) * smoothstep(0.20, 0.66, micro);
        vec3 mossCol = vec3(0.125, 0.175, 0.045) * (0.62 + 0.74 * micro);
        vec3 base = mix(concrete, mossCol, sat(baseMoss * 0.88 + topMoss * 0.92));
        float groundAO = 0.36 + 0.64 * smoothstep(0.0, 0.52, h.tag.y);
        float frontFill = 0.56 * sat(-h.n.z) + 0.24 * sat(h.n.x);
        col = base * groundAO * (ambSky * (0.68 + 0.44 * sat(h.n.y) + frontFill) + stormLight * (0.12 + 0.86 * nDotL));
        col += stormLight * 0.14 * fres * wet;
        float edge = smoothstep(0.21,0.24,abs(fract(sp.x*1.63+sp.z*1.041)*0.5-0.25));
        float joint = ridge(fract(sp.y*2.37)-0.5,0.036);
        float cement = noise2(sp.xy*31.0+sp.zy*19.0);
        col *= (0.71+0.51*cement)*(1.0-0.391*edge)*(1.0-0.411*joint);
        col += vec3(0.031,0.056,0.014)*sq(micro)*baseMoss;
        vec4 patina = fieldAt(vec2(1.446*(sp.x+sp.z),sp.y*0.181));
        float run = smoothstep(0.361,0.86,patina.x+0.381*patina.z);
        col *= mix(vec3(1.0),vec3(0.539,0.381,0.271),run*sat(h.tag.y*1.117));
    } else {
        vec3 moss = mix(vec3(0.021, 0.037, 0.011), vec3(0.121, 0.139, 0.047), micro);
        col = moss * (ambSky * 0.96 + stormLight * (0.26 + 0.78 * nDotL + 0.38 * fres));
    }

    int di = int(floor(h.tag.z + 0.01));
    vec4 r0 = texelFetch(poseTex, ivec2(0, di), 0);
    vec4 r1 = texelFetch(poseTex, ivec2(1, di), 0);
    vec3 beaconPos = r0.xyz + r1.xyz * (r1.w + 0.145 * r0.w);
    float bDist = length(p - beaconPos);
    float pulse = 0.72 + 0.28 * sin(2.0 * t + float(di) * 1.9);
    col += vec3(0.62, 0.028, 0.010) * pulse * exp(-2.2 * bDist) * (0.25 + 0.75 * sat(dot(h.n, safeUnit(beaconPos - p))));
    float lichen = ridge(length(h.tag.xy)-0.961,0.134)*smoothstep(0.37,0.83,micro);
    if ((h.kind==1 || h.kind==2) && h.tag.y<0.0) {
        col = mix(col,vec3(0.053,0.089,0.019)*micro,lichen);
    }
    if (h.cover<0.999) {
        vec2 uv = cloudWindow(ray.xy/max(0.1,ray.z))/vec2(2.847,1.261)+vec2(0.5,0.137);
        ivec2 pixel = ivec2(clamp(uv*vec2(576.0,288.0),vec2(0.0),vec2(575.0,287.0)));
        vec3 backlight = texelFetch(skyTex,pixel,0).rgb;
        col = mix(backlight*0.741,col,0.24+0.76*h.cover);
    }
    return col;
}

vec3 peat(vec3 p, vec3 ray, float dist, float t) {
    vec4 material = landAt(p.xz);
    float dx = 0.011+0.0021*dist;
    vec2 stepX = vec2(dx,0.0);
    vec2 stepZ = stepX.yx;
    vec2 slope = vec2(landAt(p.xz-stepX).x-landAt(p.xz+stepX).x,landAt(p.xz-stepZ).x-landAt(p.xz+stepZ).x);
    vec3 n = normalize(vec3(slope.x,dx*2.0,slope.y));
    vec2 uv = p.xz+vec2(0.537,0.839)*p.y;
    vec4 grit = fieldAt(uv*1.713);
    vec4 moss = fieldAt(uv*6.731+grit.xy*0.113);
    float fade = smoothstep(4.0,16.0,dist);
    moss.w = mix(moss.w,0.49,fade);
    grit.w = mix(grit.w,0.47,smoothstep(7.0,26.0,dist));
    float rock = sat(material.y+0.72*(0.371-n.y)+0.713*(grit.x-0.49));
    float mat = smoothstep(0.31,0.81,material.z*0.711+0.31*grit.x+0.273*moss.z);
    vec2 nn = (moss.yw-vec2(0.517))*(0.491+0.571*mat);
    n = safeUnit(n+vec3(nn.x,0.01,nn.y));
    float crack = ridge(grit.y+0.14*moss.y-0.649,0.047);
    float bed = sat(0.377+0.247*grit.y+0.657*grit.w-0.223*crack);
    vec3 basalt = mix(vec3(0.009,0.014,0.017),vec3(0.108,0.121,0.119),bed*bed);
    vec3 green = mix(vec3(0.089,0.063,0.034),vec3(0.271,0.271,0.077),mat);
    green *= (0.31+0.97*moss.x+0.473*moss.w)*(0.273+0.951*grit.z);
    vec3 surface = mix(green,basalt,rock);
    float diffuse = sat(dot(n,stormDir()));
    float charge = (0.441+0.559*ion)*(0.571+0.931*stormSurges(t).x);
    vec3 reflectDir = reflect(ray,n);
    float specular = pow(sat(dot(reflectDir,stormDir())),31.0);
    float fresnel = sq(1.0-sat(dot(-ray,n)));
    float wet = max(rock,1.0-smoothstep(0.0,0.149,p.y));
    float valley = landAt(p.xz+vec2(0.19,0.24)).r+landAt(p.xz-vec2(0.19,0.24)).r-2.0*p.y;
    float ao = 1.0-0.691*smoothstep(0.0,0.56,valley);
    float sunlit = smoothstep(-0.19,0.149,p.y+0.371-landAt(p.xz+vec2(0.464,0.676)).x);
    vec3 lightningTint = vec3(0.841,1.113,0.93);
    vec3 color = surface*(vec3(0.393,0.423,0.417)*(0.464+0.617*sat(n.y))+lightningTint*charge*diffuse*sunlit);
    color += lightningTint*wet*(0.117*fresnel*sat(reflectDir.y)+0.927*specular*charge*sunlit)*(0.13+0.817*grit.w);
    color += vec3(0.087,0.094,0.037)*sq(mat)*sq(moss.w)*diffuse;
    vec3 reflected = vec3(0.141,0.189,0.171)*rock*sat(reflectDir.y)*wet;
    color += reflected*(0.27+0.61*grit.y+0.26*moss.w);
    vec4 soil = fieldAt(p.xz*0.627);
    vec3 moor = mix(vec3(0.031,0.039,0.019),vec3(0.149,0.141,0.084),soil.x*soil.y);
    color = mix(color*ao,moor*(0.53+0.61*soil.w),smoothstep(18.0,46.0,dist));
    return color;
}
vec4 rushes(vec3 eye, vec3 ray, vec4 scene, float t) {
    vec4 result = scene;
    if (ray.y>0.093 && eye.y>0.0) { return result; }
    float inv = 1.0/max(0.01,ray.z);
    float limit = min(14.8,eye.z+ray.z*scene.a+0.541);
    float dx = ray.x*inv;
    vec3 cover = coverAt(eye,ray);
    uint rows = uint(cover.x) | (uint(cover.y)<<16u);
    for (int it = 0; it<32; it++) {
        if (rows==0u) { break; }
        int j = int(floatBitsToUint(float(rows & (~rows+1u)))>>23u)-127;
        rows = rows & (rows-1u);
        float z = 0.577+0.439*float(j);
        if (z>limit) { break; }
        float y0 = eye.y+(z-eye.z+0.771)*(ray.y*inv);
        if (eye.y<0.0 && y0< -0.127) { continue; }
        float mid = eye.x+(z+0.171-eye.z)*dx;
        int ix = int(floor(mid/0.719+24.0));
        for (int s = -1; s<=1; s++) {
            int i = ix+s;
            if (i<0 || i>=48) { continue; }
            vec4 root = texelFetch(grassTex,ivec2(i,j),0);
            float h = root.w;
            if (h<0.077) { continue; }
            float d = (root.z-eye.z)*inv;
            float u = eye.x+ray.x*d-root.x;
            float yGap = eye.y+ray.y*d-root.y;
            float margin = abs(ray.y)*h*1.441;
            if (abs(u)>h*1.53 || yGap< -margin || yGap>h+margin) { continue; }
            float key = hashCell(vec2(float(i),float(j)));
            float turnAmt = key*0.579-0.291;
            d += turnAmt*u/max(0.31,ray.z-turnAmt*ray.x);
            if (d>=result.a) { continue; }
            vec2 local = (eye.xy+ray.xy*d-root.xy)/h;
            float y = local.y;
            if (y<0.0 || y>1.0) { continue; }
            float wind = -0.291-0.291*key+0.211*cos(3.0*t+root.x*1.217+root.z);
            float width = 0.291+0.521*y+0.469*sq(y);
            float fan = (local.x-wind*sq(y)-0.141*y*key)/width;
            fan -= 0.193*sq(y)*sin(fan*4.71);
            if (abs(fan)>1.0) { continue; }
            float bend = sin(fan*7.0+key*17.33)+0.71*sin(fan*19.481+key*5.31+y*3.71);
            float blade = fan*(21.33+13.7*key)+key+1.417*bend*y+0.623*sin(13.771*fan+key*51.3)*sq(y);
            float id = floor(blade);
            float seed = hashCell(vec2(117.0*key+id,float(j)+float(i)*193.0));
            float len = (0.193+0.793*fract(31.43*seed))*(1.0-0.643*sq(fan));
            if (y>len) { continue; }
            float tip = y/len;
            float span = abs(fract(blade)-0.181-0.591*fract(seed*19.91));
            float r = (0.639-0.521*tip)*(0.747+0.27*seed);
            float aa = min(0.411,7.3*d/(resolution.y*h*width));
            float cov = (1.0-smoothstep(r-aa,r+aa,span))*(1.0-smoothstep(0.91,1.0,tip));
            if (cov<0.07) { continue; }
            float gold = sat(0.093*key+0.437*fract(173.41*seed)+0.417*tip);
            vec3 straw = mix(vec3(0.064,0.097,0.037),vec3(0.281,0.203,0.073),gold);
            straw *= (0.233+0.831*y)*(0.44+0.691*sq(seed));
            straw += vec3(0.161,0.187,0.157)*sq(seed)*sq(tip)*sq(key);
            result = vec4(mix(result.rgb,straw,cov),d);
        }
    }
    return result;
}
vec3 waterNormal(vec2 p, float t) {
    vec2 flow = vec2(0.45 * cos(2.0 * t), 0.35 * sin(2.0 * t));
    float w1 = fbm4(p * vec2(2.6, 3.8) + flow);
    float w2 = noise2(p * vec2(7.5, 11.2) - flow * 1.3 + vec2(w1 * 1.4));
    vec2 rip = vec2(w1 - 0.5, w2 - 0.5) * vec2(0.024, 0.036);

    vec2 cell = floor(p * 1.35);
    vec2 loc = fract(p * 1.35) - vec2(0.5);
    float id = hashCell(cell);
    vec2 dropC = (vec2(id, hashCell(cell + vec2(17.0, 43.0))) - vec2(0.5)) * 0.55;
    float age = fract(fract(time) * 2.0 + id);
    vec2 dv = loc - dropC;
    float dist = length(dv);
    float ring = sin((dist - age * 0.211) * 117.0) * exp(-abs(dist - age * 0.211) * 28.0) * (1.0 - age) * smoothstep(0.0, 0.08, age);
    rip += dv/max(0.0001,dist) * (1.0-smoothstep(0.187,0.223,dist)) * ring * 0.026 * motes;
    return normalize(vec3(rip.x, 1.0, rip.y));
}
vec3 shadeWater(vec3 p, vec3 ray, float t) {
    vec4 lData = landAt(p.xz);
    float waterDepth = max(0.0, -lData.r);
    vec3 wn = waterNormal(p.xz, t);
    vec3 bounce = reflect(ray, wn);
    bounce.y = max(0.008, bounce.y);
    bounce = normalize(bounce);

    vec3 eye = camera();
    vec3 mirror = vec3(eye.x,-eye.y,eye.z);
    Hit rh = stations(mirror,bounce,68.0,12);
    vec3 skyRefl = background(mirror,bounce,t);
    vec3 reflCol = skyRefl;
    if (rh.kind > 0) {
        vec3 rp = mirror + bounce * rh.t;
        vec3 dCol = shadeStructure(rp, bounce, rh, t);
        float rFog = 1.0 - exp(-max(0.0, rh.t - 6.0) * (0.012 + 0.020 * veil));
        reflCol = mix(dCol, skyRefl, rFog);
    }

    for (int d = 0; d < 6; d++) {
        vec4 r0 = texelFetch(poseTex, ivec2(0, d), 0);
        vec4 r1 = texelFetch(poseTex, ivec2(1, d), 0);
        vec3 bPos = r0.xyz + r1.xyz * (r1.w + 0.145 * r0.w);
        vec3 toB = normalize(bPos - mirror);
        vec2 diff = vec2((bounce.x - toB.x) * 19.16, (bounce.y - toB.y) * 1.53);
        float pulse = 0.72 + 0.28 * sin(2.0 * t + float(d) * 1.9);
        float atten = 1.0 / (1.0 + 0.005 * dot(bPos - p, bPos - p));
        reflCol += vec3(1.711, 0.034, 0.013) * pulse * atten * exp(-dot(diff, diff) * 44.0);
    }

    vec4 sedge = rushes(mirror,bounce,vec4(reflCol,rh.t),t);
    reflCol = sedge.rgb;
    float nDotV = sat(dot(wn, -ray));
    float fres = mix(0.12, 0.95, pow(1.0 - nDotV, 3.2));
    vec3 bogBottom = vec3(0.010, 0.018, 0.010) * (0.65 + 0.35 * exp(-waterDepth * 6.0));
    vec3 col = mix(bogBottom, reflCol, fres * smoothstep(0.0, 0.045, waterDepth + 0.018));

    float shore = 1.0 - smoothstep(0.0, 0.04, waterDepth);
    col = mix(col, vec3(0.018, 0.032, 0.014), shore * 0.45);
    return col;
}

vec3 applyAtmosphere(vec3 eye, vec3 ray, vec3 col, float depth, float t) {
    vec2 surges = stormSurges(t);
    float flash = (0.30 + 0.70 * ion) * (0.42 + 1.35 * surges.x + 0.48 * surges.y);
    float d = max(0.0, min(depth, 70.0) - 12.1);

    float lowMist = exp(-max(0.0, ray.y) * 7.8) * fbm4(vec2(ray.x * 5.2 + 0.22 * cos(t), ray.y * 8.5 + 0.18 * sin(t)));
    float tau = d*(0.013+0.031*veil)*(0.63+0.84*lowMist)*(1.0-smoothstep(0.0,0.381,ray.y));
    vec3 fogCol = mix(vec3(0.174, 0.213, 0.197), vec3(0.406, 0.549, 0.433), 0.35 + 0.45 * sat(flash * 0.55));
    float wall = 0.34+0.66*smoothstep(8.0,26.0,d);
    tau *= (1.0-smoothstep(70.0,141.0,depth))*wall;
    float arcGlow = exp(-2.8 * length(ray - stormDir()));
    fogCol += vec3(0.29, 0.37, 0.31) * arcGlow * (0.20 + 0.52 * flash);
    vec3 outCol = mix(col, fogCol, 1.0 - exp(-tau));

    // Crisp compact ruby obstruction beacon halos (scale-witness detail).
    for (int i = 0; i < 6; i++) {
        vec4 r0 = texelFetch(poseTex, ivec2(0, i), 0);
        vec4 r1 = texelFetch(poseTex, ivec2(1, i), 0);
        vec3 bPos = r0.xyz + r1.xyz * (r1.w + 0.145 * r0.w);
        vec3 toB = bPos - eye;
        float bDist = length(toB);
        vec3 bDir = toB / max(0.001, bDist);
        float angDist = length(ray - bDir) * bDist;
        float vis = smoothstep(bDist - 0.55, bDist - 0.02, depth);
        if (angDist>r0.w*1.16) { continue; }
        float pulse = 0.72 + 0.28 * sin(2.0 * t + float(i) * 1.9);
        float radScale = 0.047 * r0.w;
        float halo = exp(-angDist / max(0.045, radScale * 0.35)) * 1.65 + 0.18 * exp(-angDist / max(0.14, radScale * 1.6));
        outCol += vec3(2.441, 0.037, 0.018) * pulse * halo * vis * (0.65 + 0.55 * veil);
    }

    return outCol;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718 * fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);

    ivec2 pixel = ivec2(uv*vec2(textureSize(depthTex,0)));
    vec4 surface = texelFetch(depthTex,pixel,0);
    float landT = surface.x;
    Hit dishHit = stations(eye,ray,landT,0);
    bool hitWater = surface.y>0.5 && dishHit.kind==0;
    float depth = 160.0;
    vec3 col = vec3(0.0);
    if (hitWater) {
        depth = landT;
        col = shadeWater(eye + ray * landT, ray, t);
    } else if (dishHit.kind==0 && landT < 67.8) {
        depth = landT;
        col = peat(eye+ray*landT,ray,landT,t);
    } else if (dishHit.kind > 0) {
        depth = dishHit.t;
        col = shadeStructure(eye + ray * dishHit.t, ray, dishHit, t);
    } else {
        depth = 160.0;
        col = background(eye,ray,t);
    }

    vec4 sedge = rushes(eye,ray,vec4(col,depth),t);
    depth = sedge.a;
    col = applyAtmosphere(eye, ray, sedge.rgb, depth, t);
    return vec4(max(col, vec3(0.0)), depth);
}

void main() { fragColor = draw(v_texCoord); }

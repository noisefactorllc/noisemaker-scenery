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
uniform float spread;
uniform float wind;
uniform float veil;
uniform float resin;
uniform float sunset;
uniform float focus;
uniform float motes;
uniform highp sampler2D landTex;
uniform highp sampler2D forksTex;
uniform highp sampler2D tilesTex;
uniform highp sampler2D peaksTex;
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

vec3 camera() {
    float t = 6.28318531*fract(time);
    return vec3(0.11+1.28*(travel-0.5),1.81+0.71*(altitude-0.5)+0.057*sin(3.0*t),-0.33+1.72*(approach-0.5)+0.27*sin(2.0*t));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.32);
    vec2 yz = turn(vec2(film.y,0.896),-0.047+0.03*(altitude-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),0.117*(travel-0.5)+0.034);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec2 terrainUV(vec2 p) {
    vec2 warped = p;
    warped.x -= (1.37/2.37)*min(p.x+10.01,0.0);
    warped.y -= (2.41/3.41)*max(p.y-17.99,0.0);
    return clamp(warped/0.028+vec2(698.5,123.5),vec2(0.0),vec2(1022.99));
}
float heightUV(vec2 texel) {
    vec2 f = fract(texel);
    vec4 samples = texelFetch(landTex,ivec2(texel),0);
    return mix(mix(samples.x,samples.y,f.x),mix(samples.z,samples.w,f.x),f.y);
}
float heightAt(vec2 p) { return heightUV(terrainUV(p)); }
float ridge(vec3 eye, vec3 rd) {
    // Upper plane of the limestone including the two displaced joints.
    float approachRate = -rd.y-0.057*rd.x;
    if (approachRate <= 0.0001) { return 133.0; }
    float d = max(0.11,(eye.y+0.057*eye.x-1.03)/approachRate);
    float dx = 1.0/max(abs(rd.x),0.000001);
    float dz = 1.0/max(rd.z,0.000001);
    float nearEdge = step(0.0,rd.x);
    float invXZ = 1.0/max(0.16,max(abs(rd.x),abs(rd.z)));
    float slope = min(0.0,rd.y)*invXZ;
    for (int i = 0; i < 384; i++) {
        vec3 p = eye+rd*d;
        if (p.z > 39.0 || p.x > 8.81 || p.x < -28.0) { break; }
        vec2 texel = terrainUV(p.xz);
        vec4 cap = texelFetch(peaksTex,ivec2(texel*0.125),0);
        float advance = 0.0;
        if (p.y+0.896*slope > cap.w) { advance = 0.896; }
        else if (p.y+0.448*slope > cap.z) { advance = 0.448; }
        else if (p.y+0.224*slope > cap.y) { advance = 0.224; }
        if (advance > 0.0) {
            d += advance*invXZ;
            continue;
        }
        // Where the envelope meets the ray, traverse one bilinear cell
        // at a time. The height gap is quadratic, even for a grazing hit.
        float mulX = 1.0+1.37*step(p.x,-10.01);
        float mulZ = 1.0+2.41*step(17.99,p.z);
        vec2 edgeF = fract(texel*0.125);
        float skip = 0.224*min(abs(nearEdge-edgeF.x)*dx*mulX,(1.0-edgeF.y)*dz*mulZ);
        if (p.y+skip*min(0.0,rd.y) > cap.x) {
            d += skip+0.000008;
            continue;
        }
        vec2 a = fract(texel);
        float span = 0.028*min(abs(nearEdge-a.x)*dx*mulX,(1.0-a.y)*dz*mulZ);
        vec2 v = vec2(rd.x/mulX,rd.z/mulZ)/0.028;
        vec4 h = texelFetch(landTex,ivec2(texel),0);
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
    return 133.0;
}

float trailOff(vec2 p) {
    float s = p.y;
    return p.x-0.42-0.064*s-0.87*sin(0.73*s-1.5)-0.24*sin(1.28*s+0.67)+0.079*noise2(p*1.57);
}

float basin(vec2 p, float trail) {
    float nearBowl = length(vec2((trail-0.027)*2.91,(p.y-4.55)*1.61));
    float farBowl = length(vec2((trail+0.085)*2.4,(p.y-7.45)*1.47));
    return min(nearBowl,farBowl)+0.79*(noise2(p*5.6)-0.5)+0.441*(noise2(p*13.3)-0.5);
}

// Tapered limb with a spherical join at either end. Negative start radius
// selects the tuft of leaves at a terminal node.
vec4 woody(vec3 eye, vec3 ray, float farT, int index, float t) {
    vec4 aa = texelFetch(forksTex,ivec2(0,index),0);
    vec4 bb = texelFetch(forksTex,ivec2(1,index),0);
    vec3 v = eye-aa.xyz;
    float a = dot(v,ray);
    float d = farT;
    float bNear = min(-a-abs(aa.w),dot(bb.xyz-eye,ray)-bb.w);
    if (bNear > farT) { return vec4(farT,-1.0,0.0,0.0); }
    if (aa.w < 0.0) {
        vec3 o = v*vec3(1.0,2.04,1.0);
        vec3 rd = ray*vec3(1.0,2.04,1.0);
        float h = dot(rd,rd);
        float k = -dot(rd,o)/h;
        vec3 q = (o+k*rd)/bb.w;
        float r = dot(q,q);
        if (r > 1.0 || k-bb.w > d) { return vec4(farT,-1.0,0.0,0.0); }
        vec3 pp = normalize(q+vec3(0.0001));
        float id = float(index);
        float tips = noise2(pp.xy*23.61+pp.z*vec2(36.0,15.0)+vec2(id+0.31*sin(t*3.0)*wind));
        float code = hashCell(vec2(id,71.0));
        float warp = 0.12*cos(4.11*pp.y+7.41*pp.x+23.61*code);
        float rr = 0.51+0.36*tips+warp;
        if (r < rr) { d = min(d,k-bb.w*sqrt((rr-r)/h)); }
        return vec4(d,float(index),tips,-1.0);
    }
    vec3 line = bb.xyz-aa.xyz;
    float l = length(line);
    vec3 axis = line/max(0.00001,l);
    float vx = dot(v,axis);
    float dx = dot(ray,axis);
    float slope = (bb.w-aa.w)/max(l,0.00001);
    float r = aa.w+slope*vx;
    float c0 = dot(v,v)-vx*vx-r*r;
    float c1 = a-vx*dx-r*slope*dx;
    float c2 = 1.0-(1.0+slope*slope)*dx*dx;
    float det = c1*c1-c2*c0;
    if (det > 0.0 && abs(c2) > 0.00001) {
        float root = (-c1-sqrt(det))/c2;
        float s = vx+dx*root;
        if (s > 0.0 && s < l && root > 0.0) { d = min(d,root); }
    }
    for (int j = 0; j < 2; j++) {
        float u = float(j);
        vec3 sep = v-line*u;
        float w = -dot(sep,ray);
        float disc = sq(mix(aa.w,bb.w,u))-dot(sep+ray*w,sep+ray*w);
        if (disc > 0.0) { d = min(d,w-sqrt(disc)); }
    }
    return vec4(d,float(index),clamp((vx+dx*d)/max(l,0.00001),0.0,1.0),1.0);
}

vec4 discover(vec3 eye, vec3 rd, float limit, float t) {
    vec4 best = vec4(limit,-1.0,0.0,0.0);
    ivec2 tile = ivec2(floor(32.0*rd.xy/rd.z+vec2(64.0,40.0)));
    if (tile.x < 0 || tile.x >= 128 || tile.y < 0 || tile.y >= 80) { return best; }
    for (int k = 0; k < 20; k++) {
        if (k == 10 && best.x < 7.0) { break; }
        vec4 words = texelFetch(tilesTex,tile+ivec2(k*128,0),0);
        if (dot(words,vec4(1.0)) < 0.5) { continue; }
        for (int c = 0; c < 4; c++) {
            uint bits = uint(words[c]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                int bit = int(log2(float(bits & (0u-bits)))+0.1);
                bits = bits & (bits-1u);
                vec4 h = woody(eye,rd,best.x,k*96+24*c+bit,t);
                if (h.x < best.x && h.x > 0.0) { best = h; }
            }
        }
    }
    return best;
}

vec3 sun() { return normalize(vec3(0.817,0.184+0.087*sunset,1.0)); }

float vapor(vec2 p) {
    vec2 u = p+vec2(0.46*noise2(p*1.81),0.51*noise2(p*1.24+vec2(17.0)));
    return fbm(u*1.37);
}

vec3 afterglow(vec3 rd, float t) {
    vec3 sDir = sun();
    float gap = length(rd-sDir);
    vec2 q = rd.xy/max(0.05,rd.z);
    float altitudeSky = q.y-sDir.y/sDir.z;
    vec2 drift = vec2(cos(t),sin(t));
    vec2 ceiling = vec2(2.75*q.x,6.06*q.y)+0.14*drift;
    float cloud = vapor(ceiling);
    float deep = vapor(ceiling+vec2(0.084,-0.115));
    float turbulence = noise2(ceiling*19.5);
    float weight = cloud+0.039*turbulence;
    float lip = altitudeSky+0.42*(weight-0.486);
    float covering = smoothstep(-0.01,0.103,lip);
    float halo = exp(-5.8*gap);
    vec3 horizon = mix(vec3(0.66,0.27,0.33),vec3(0.128,0.088,0.28),smoothstep(0.0,0.19,abs(altitudeSky)));
    horizon += vec3(2.36,0.57,0.06)*halo;
    float lit = sat((weight-deep)*3.3+0.36+0.29*halo);
    vec3 storm = mix(vec3(0.061,0.048,0.115),vec3(0.32,0.249,0.474),lit*lit);
    storm += vec3(1.78,0.52,0.18)*sq(lit)*exp(-3.3*gap)*(0.27+1.21*exp(-5.5*abs(lip)));
    vec3 sky = mix(horizon,storm,covering);
    sky += vec3(1.35,0.46,0.21)*exp(-59.0*abs(lip))*exp(-4.4*gap);
    float wisp = fbm(q*vec2(7.6,72.0)+drift*0.23);
    float breakLight = 1.0-0.82*smoothstep(0.44,0.67,wisp+0.11*covering);
    sky = mix(sky,vec3(0.29,0.124,0.22)+vec3(1.73,0.381,0.095)*halo,(1.0-breakLight)*0.88*exp(-12.5*abs(altitudeSky)));
    sky += vec3(8.6,4.9,2.11)*(1.0-smoothstep(0.009,0.015,gap)+0.32*exp(-52.0*gap))*breakLight;
    sky += vec3(1.87,0.65,0.21)*exp(-55.0*abs(altitudeSky))*halo;
    return sky;
}

vec3 cliffs(vec3 eye, vec3 rd, float t) {
    vec2 q = rd.xy/max(0.05,rd.z);
    vec3 sDir = sun();
    vec2 ray = q-sDir.xy/sDir.z;
    float gap = length(rd-sDir);
    vec3 sky = afterglow(rd,t);
    // Distinct ridgelines fall into the same bank of mist at different depths.
    if (q.y < 0.22) {
        for (int i = 0; i < 4; i++) {
            float k = float(i);
            float distanceZ = 290.0*exp(-0.72*k);
            float x = q.x+(eye.x-eye.z*q.x)/distanceZ;
            float y = q.y+(eye.y-1.69-eye.z*q.y)/distanceZ;
            float spine = fbm(vec2(x*4.95+7.86*k,4.1*k));
            float top = 0.104+0.109*(spine-0.46)-0.049*k;
            if (i == 1) {
                top += 0.059*exp(-25.0*sq(x-0.219))+0.019*cos(6.58*x+2.11);
            }
            if (i == 2) {
                float bluff = 1.0-smoothstep(0.473,0.514,x+0.051*spine);
                top = mix(top-0.082,0.064+0.087*(spine-0.53)-0.019*x,bluff);
            }
            if (i == 3) { top -= 0.19*x+0.14; }
            float skirt = top-y;
            float gold = exp(-4.91*gap);
            if (skirt > -0.003) {
                vec2 fluting = vec2(57.0*x-37.2*y,8.2*y)+vec2(k*4.61);
                float groove = fbm(fluting);
                float bedding = noise2(vec2(x*16.7,(y+0.46*x)*109.0+3.12*groove));
                float rockLight = 0.37+0.54*groove+0.37*bedding;
                vec3 face = mix(vec3(0.25,0.185,0.32),vec3(0.052,0.043,0.113),0.32*k);
                face = face*rockLight+vec3(0.17,0.06,0.09)*gold;
                face += vec3(0.41,0.23,0.19)*exp(-105.0*abs(skirt))*(0.14+0.86*gold);
                sky = mix(sky,face,smoothstep(-0.002,0.003,skirt));
            }
            vec2 mist = vec2(x*(6.3-0.95*k)+k*3.58,8.25*y+1.31*k);
            mist += vec2(0.34*sin(t+k),0.091*cos(2.0*t+k));
            float vaporA = vapor(mist);
            float shape = y+0.026+0.064*k-0.296*(vaporA-0.46);
            float fog = (1.0-smoothstep(-0.072,0.028,shape))*smoothstep(0.22,0.65,vaporA+0.22*veil);
            if (fog > 0.001) {
                float light = sat(0.49+3.86*(vaporA-vapor(mist+vec2(0.124,0.126)))+1.91*shape);
                vec3 soft = mix(vec3(0.167,0.141,0.306),vec3(1.11,0.79,0.88),light);
                soft += vec3(0.85,0.36,0.23)*gold;
                sky = mix(sky,soft,fog*(0.65+0.29*veil));
            }
        }
    }
    // A small gap in the high cloud deck projects a fan into the valley.
    float angle = ray.x/max(0.028,-ray.y);
    float drift = 0.033*sin(t);
    float shafts = 0.95*exp(-sq((angle+1.44+drift)*5.6))+0.58*exp(-sq((angle+0.55-drift)*7.41));
    shafts += exp(-sq((angle+0.088)*6.2))+0.48*exp(-sq((angle-0.43+drift)*8.3));
    float scatter = smoothstep(0.006,0.074,-ray.y)*exp(-4.49*length(ray));
    return sky+vec3(1.18,0.48,0.154)*scatter*(0.23+1.23*shafts);
}

vec3 bark(vec3 p, vec3 rd, vec4 hit, float t) {
    int i = int(hit.y);
    vec4 aa = texelFetch(forksTex,ivec2(0,i),0);
    vec4 bb = texelFetch(forksTex,ivec2(1,i),0);
    float seed = hashCell(vec2(hit.y,0.0));
    if (hit.w < 0.0) {
        // Growth follows the upturned ends of the forks. Stagger several
        // fans on each pad so the underside stays in occlusion.
        vec3 q = (p-aa.xyz)/bb.w;
        vec3 n = normalize(q*vec3(1.0,4.1616,1.0));
        vec2 brush = q.xz+vec2(seed*9.8,seed*15.4);
        brush += q.y*(0.24*q.xz+vec2(0.13,0.07))+vec2(0.015*wind*sin(t*2.0+seed*8.11),0.0);
        float wisps = noise2(brush*24.0);
        float fans = noise2(brush*5.2+vec2(wisps*0.42));
        float needle = smoothstep(0.25,0.81,0.61*wisps+0.39*fans);
        float up = sat(0.39+0.69*n.y+0.27*hit.z+0.19*fans);
        float facing = sat(dot(n,sun())+0.23);
        float edge = sq(1.0-sat(-dot(rd,n)));
        float lit = sat(0.55+0.85*n.y+0.25*fans);
        vec3 leaf = mix(vec3(0.019,0.018,0.024),vec3(0.135,0.177,0.109),up);
        leaf *= 0.41+0.79*needle+0.44*seed;
        leaf += vec3(3.07,1.39,0.27)*facing*lit*(edge*0.57+0.21*up)*(0.21+2.05*needle);
        leaf += vec3(1.16,0.61,0.17)*sq(needle)*edge*(0.42+0.58*facing);
        float tips = sat(1.03*n.y+0.26)*smoothstep(0.43,0.83,wisps);
        return leaf+vec3(0.97,0.46,0.053)*tips*(0.19+0.63*facing);
    }
    vec3 core = mix(aa.xyz,bb.xyz,hit.z);
    float slope = (bb.w-aa.w)/max(length(bb.xyz-aa.xyz),0.0001);
    vec3 n = normalize(p-core);
    // Rotate the section into the resting limb using the shortest arc.
    vec3 restA = texelFetch(forksTex,ivec2(3,i),0).xyz;
    vec3 restB = texelFetch(forksTex,ivec2(4,i),0).xyz;
    vec3 axis = normalize(bb.xyz-aa.xyz);
    vec3 refAxis = normalize(restB-restA);
    vec3 v = cross(axis,refAxis);
    vec3 radial = p-core;
    vec3 offset = cross(v,radial);
    vec3 surface = mix(restA,restB,hit.z)+radial+offset+cross(v,offset)/max(0.0001,1.0+dot(axis,refAxis));
    vec2 q = vec2(dot(surface.xz,vec2(0.71,0.67))*4.21,1.81*surface.y);
    float fold = fbm(q*3.01+vec2(0.51*fbm(q)));
    float flint = noise2(surface.xy*48.0+surface.zy*38.0);
    float barkGrain = fbm(vec2(surface.x*71.1+surface.z*56.0,surface.y*9.64)+vec2(fold*4.61));
    vec3 skin = mix(vec3(0.096,0.048,0.039),vec3(0.62,0.55,0.49),smoothstep(0.21,0.717,fold));
    skin *= (0.12+1.09*barkGrain+0.54*flint);
    float lichen = smoothstep(0.62,0.79,fbm(surface.xy*14.0+surface.zy*6.71));
    skin = mix(skin,vec3(0.73,0.71,0.53)*flint,0.91*lichen);
    float gash = surface.x*1.67+0.087*surface.z+fold*0.19+0.109*sin(4.51*surface.y);
    float cut = abs(fract(gash)-0.5);
    float blood = smoothstep(0.33,0.78,surface.y)*(1.0-smoothstep(1.47,2.38,surface.y));
    float scar = blood*(1.0-smoothstep(0.007,0.033+0.023*resin,cut))*smoothstep(0.43,0.69,fbm(surface.xy*1.6+vec2(2.9)));
    skin = mix(skin,vec3(0.36,0.008,0.009),scar*sat(2.0*resin));
    float shaft = smoothstep(0.0,0.17,hit.z)*(1.0-smoothstep(0.83,1.0,hit.z));
    vec3 normal = normalize(n-shaft*clamp(slope,-0.36,0.36)*axis+vec3(0.46*fold-0.23,0.44*flint-0.21,0.38*barkGrain-0.2));
    float rim = pow(1.0-sat(-dot(rd,normal)),2.2);
    float sunward = sat(dot(normal,sun())+0.081);
    float occlusion = mix(0.79,0.225,smoothstep(1.76,3.48,p.y));
    float shade = smoothstep(1.71,2.93,length(p.xz-vec2(-2.86,7.53)+vec2(0.74,0.24)));
    sunward *= 0.47+0.53*shade;
    vec3 light = vec3(0.61,0.636,0.762)*occlusion+vec3(3.86,1.914,0.73)*sunward;
    float glimmer = pow(1.0-sat(-dot(rd,n)),3.1)*sat(0.61+n.x*0.83);
    float flake = noise2(94.0*surface.xy+surface.zy*86.0);
    float ring = sin(62.0*dot(surface,refAxis)+4.11*barkGrain);
    vec3 woody = skin*(0.76+0.37*flake+0.081*ring);
    float along = surface.x*6.316+surface.z*4.618+0.48*fold+0.17*sin(3.23*surface.y+fold);
    float cleft = exp(-17.0*abs(fract(along)-0.5))*smoothstep(0.28,0.69,fold);
    woody *= 1.0-0.72*cleft;
    vec3 hot = vec3(4.05,1.78,0.41)*(rim*sunward*sq(flint)+0.53*glimmer*flake);
    float groove = exp(-53.0*cut)*smoothstep(0.31,0.73,barkGrain);
    return light*woody+hot+vec3(0.14,0.008,0.004)*groove*blood*resin;
}

vec3 stone(vec3 p, vec3 rd, float t) {
    float stepX = 0.012;
    vec2 dx = vec2(stepX, 0.0);
    vec3 nBase = normalize(vec3(heightAt(p.xz - dx) - heightAt(p.xz + dx), 2.0 * stepX, heightAt(p.xz - dx.yx) - heightAt(p.xz + dx.yx)));
    float grain = noise2(p.xz * 84.0 + p.yy * 28.0);
    float cut = fbm(p.xy * 4.8 + p.zy * 5.2);
    float strataLine = 1.0 - abs(2.0 * fract(p.y * 6.5 + 0.65 * cut) - 1.0);
    float fleck = noise2(163.0 * p.xy + 71.0 * p.zy);
    vec3 n = normalize(nBase + vec3(0.36 * (cut - 0.54) + 0.16 * (strataLine - 0.5), 0.34 * (grain - 0.49), 0.36 * (fleck - 0.52)));

    float crag = fbm(p.xz * 11.8 + vec2(5.4 * p.y));
    float path = abs(trailOff(p.xz));
    float clay = 1.0 - smoothstep(0.12, 0.76, path + 0.22 * grain);

    float shore = basin(p.xz,trailOff(p.xz));
    float water = mix(-0.136,-0.036,step(6.0,p.z));
    float puddle = (1.0-smoothstep(0.64,0.94,shore))*(1.0-smoothstep(0.002,0.013,p.y-water));
    float lichen = smoothstep(0.75, 0.91, noise2(p.xz * 1.85) + 0.12 * crag) * step(0.48, nBase.y) * (1.0 - clay) * (1.0 - puddle);
    // Pale sun-bleached grey-cream Socotra karst limestone + warm terracotta-ochre dirt trail
    vec3 limestone = mix(vec3(0.261, 0.28, 0.33), vec3(0.61, 0.576, 0.521), sat(0.42 + 0.45 * strataLine + 0.22 * cut));
    vec3 trailDirt = mix(vec3(0.32, 0.142, 0.105), vec3(0.59, 0.317, 0.24), grain);
    vec3 rock = mix(limestone, trailDirt, clay);
    rock = mix(rock, vec3(0.22, 0.175, 0.082), lichen);
    rock *= (0.14 + 0.68 * crag + 0.34 * grain + 0.30 * fleck) * smoothstep(0.08, 0.44, crag);

    float cleat = noise2(41.0*p.xz+vec2(8.77*p.y));
    float shell = smoothstep(0.61,0.73,0.43*grain+0.26*fleck+0.46*cleat);
    float mineral = 0.39+0.58*cleat+0.47*shell+0.37*grain;
    rock *= mix(0.53+0.64*mineral,1.0,clay);
    n = normalize(n+vec3(cleat-0.5,0.37*shell,0.29-0.41*grain)*(0.58-0.33*clay));
    float hot = sat(dot(n, sun()) + 0.12);
    float ao = sat(0.94 + (p.y - heightAt(p.xz + vec2(0.12, 0.34))) * 1.35);
    float selfShadow = 0.0;
    for (int i = 1; i < 11; i++) {
        float x = float(i);
        float s = 0.034 * x + 0.021 * x * x;
        vec3 q = p + sun() * s;
        selfShadow = max(selfShadow, (heightAt(q.xz) - q.y - 0.018) / s);
    }
    hot *= 1.0 - smoothstep(0.0, 0.29, selfShadow);
    float glint = pow(sat(dot(reflect(rd, n), sun())), 19.0);
    vec3 light = vec3(0.191, 0.206, 0.341) * ao + vec3(2.07, 1.14, 0.59) * hot + vec3(0.06, 0.038, 0.039);
    float tufa = smoothstep(0.51,0.92,nBase.y)*(1.0-clay);
    light += vec3(0.316,0.298,0.26)*tufa*shell;
    vec3 col = rock * light + vec3(1.62, 0.68, 0.32) * glint * sq(grain)*(1.0-0.85*clay);

    // Glossy mirror-sky rainwater puddle reflection with darkened wet mud rim
    col *= 0.47+0.53*smoothstep(0.86,1.26,shore);
    if (puddle > 0.01) {
        vec3 wetEdge = col * 0.42;
        vec3 pN = normalize(vec3(0.0, 1.0, 0.0) + vec3(0.047 * sin(p.x * 43.0 + t * 2.0 + grain), 0.0, 0.043 * cos(p.z * 39.0 - t * 2.0 + cut)) * wind);
        vec3 reflDir = reflect(rd, pN);
        vec3 skyRefl = afterglow(reflDir,t)+vec3(0.52,0.205,0.176)*pow(sat(dot(reflDir,sun())),3.0);
        skyRefl += vec3(9.61,5.23,1.1)*pow(sat(dot(reflDir,sun())),398.0);
        float fres = 0.23 + 0.77 * pow(1.0 - sat(dot(-rd, pN)), 4.0);
        vec3 waterCol = mix(wetEdge, skyRefl, sat(fres));
        col = mix(col, waterCol, smoothstep(0.12,0.88,puddle));
    }
    return col;
}

vec4 aloe(vec3 ro, vec3 rd, vec2 xz, float size, float id, vec4 previous, float t) {
    vec2 rel = xz-ro.xz;
    if (abs(rel.x*rd.z-rel.y*rd.x) > 0.81*size*length(rd.xz)) { return previous; }
    vec3 root = vec3(xz.x,heightAt(xz)-0.062*size,xz.y);
    vec3 o = ro-root;
    if (-dot(o,rd) > previous.w+0.81*size || length(o-rd*dot(rd,o)) > 0.81*size) { return previous; }
    vec4 result = previous;
    // Each sword leaf is a bent, folded ribbon. Intersect the parabolic
    // centre section, then test width and shade both sides of the fold.
    for (int i = 0; i < 29; i++) {
        float k = float(i);
        float r = hashCell(vec2(k,id));
        float a = k*2.39996+id+0.39*r;
        vec3 dir = vec3(sin(a),0.0,cos(a));
        vec3 side = vec3(dir.z,0.0,-dir.x);
        float pitch = 0.027*k+0.028*wind*sin(2.0*t+a)+0.069*r;
        vec3 axis = normalize(dir*pitch+vec3(0.0,1.10-pitch,0.0));
        vec3 up = cross(axis,side);
        float len = size*(0.45+0.21*r);
        float curl = 0.32+0.27*r;
        float a0 = dot(o,axis)/len;
        float a1 = dot(rd,axis)/len;
        float c2 = curl*a1*a1;
        float c1 = 2.0*curl*a0*a1-curl*a1+dot(rd,up)/len;
        float c0 = curl*a0*(a0-1.0)+dot(o,up)/len;
        float det = c1*c1-4.0*c2*c0;
        if (det < 0.0) { continue; }
        float rootA = -0.5*(c1+mix(-1.0,1.0,step(0.0,c1))*sqrt(det));
        vec2 hits = vec2(rootA/max(0.00000001,c2),c0*sign(rootA)/max(0.00000001,abs(rootA)));
        for (int face = 0; face < 2; face++) {
            float g = hits[face];
            if (g > result.w || g < 0.031) { continue; }
            float u = a0+a1*g;
            if (u <= 0.0 || u >= 1.0) { continue; }
            float width = (0.104+0.079*r)*len*(0.46+2.7*u)*(1.0-u);
            float v = dot(o+g*rd,side)/max(width,0.00001);
            if (abs(v) >= 1.0) { continue; }
            vec3 n = normalize(up+axis*(2.0*u-1.0)*curl-side*v*0.53);
            if (dot(n,rd)>0.0) { n = -n; }
            float rim = smoothstep(0.81,0.99,abs(v));
            float wax = noise2(vec2(9.0*v+k,4.0*u));
            float light = sat(0.28+dot(n,sun()));
            float glint = pow(sat(dot(reflect(rd,n),sun())),16.0);
            vec3 color = mix(vec3(0.039,0.074,0.066),vec3(0.27,0.411,0.363),u);
            color *= (0.47+0.64*wax+0.29*r)*(0.21+0.78*u+0.37*light);
            color += vec3(0.147,0.17,0.14)*sq(1.0-abs(v))*u;
            color += vec3(1.83,0.91,0.23)*(0.91*glint+rim*(0.071+light)+0.57*smoothstep(0.81,0.97,u));
            result = vec4(color,g);
        }
    }
    return result;
}

vec4 verge(vec3 eye, vec3 rd, vec4 back, float t) {
    vec4 pixel = back;
    if (rd.y > 0.06) { return pixel; }
    pixel = aloe(eye,rd,vec2(-2.64,2.81),0.938,1.0,pixel,t);
    pixel = aloe(eye,rd,vec2(2.09,4.08),0.86,2.0,pixel,t);
    for (int i = 0; i < 12; i++) {
        float k = float(i);
        float r = hashCell(vec2(k,8.0));
        float z = 4.62+0.91*k;
        float x = (1.0-4.0*fract(k*0.5))*(1.04+r*2.21)+0.074*z;
        pixel = aloe(eye,rd,vec2(x,z),0.45+0.45*r,13.0+k,pixel,t);
    }
    for (int i = 0; i < 27; i++) {
        float k = float(i);
        float z = 12.71-k*0.394;
        float d = (z-eye.z)/rd.z;
        if (d < 0.11 || d > pixel.w) { continue; }
        vec3 p = eye+rd*d;
        float u = p.x*1.39+k*3.41;
        float cell = floor(u);
        float a = hashCell(vec2(cell,k));
        if (a < 0.39) { continue; }
        float x = (cell+0.5-k*3.41)/1.39;
        vec2 root = vec2(x,z);
        float path = abs(trailOff(root));
        if (path < 0.61 || path > 5.3) { continue; }
        float h = p.y-heightAt(root)+0.028;
        if (h < 0.0 || h > 0.43) { continue; }
        float wave = wind*sin(2.0*t+k*1.71+cell);
        float w = u-cell-0.5-h*h*wave*0.69-h*0.22*sin(a*72.0+1.7*cell);
        float bend = w/(0.082+h*1.36+1.37*h*h);
        bend += 0.13*h*sin(4.0*bend+12.4*h+cell);
        float lane = 25.0*bend;
        float id = floor(lane);
        float r = hashCell(vec2(id,cell+k*17.0));
        float lengthY = (0.163+0.266*r)*sat(1.0-1.05*abs(bend))*(0.6+0.4*a);
        if (h > lengthY) { continue; }
        float tip = h/max(0.001,lengthY);
        float thickness = 0.24*(1.0-tip)+0.069+0.14*smoothstep(0.68,0.86,tip);
        float across = abs(fract(lane)-0.5);
        float opacity = (1.0-smoothstep(thickness,thickness+0.13,across))*smoothstep(0.0,0.036,h);
        float stems = noise2(vec2(x,p.y)*10.0+vec2(r*45.0));
        vec3 wheat = mix(vec3(0.18,0.066,0.034),vec3(2.14,1.02,0.35),sq(tip));
        wheat *= (0.36+sq(r))*(0.81+0.88*stems);
        pixel = vec4(mix(pixel.rgb,wheat,opacity),mix(pixel.w,d,step(0.5,opacity)));
    }
    return pixel;
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 rd = viewRay(uv);
    float t = fract(time)*6.28318531;
    float ground = ridge(eye,rd);
    vec4 hit = discover(eye,rd,ground,t);
    vec3 color = vec3(0.0);
    if (hit.y > -0.5) { color = bark(eye+rd*hit.x,rd,hit,t); }
    else if (ground < 132.0) { color = stone(eye+rd*ground,rd,t); }
    else { color = cliffs(eye,rd,t); }
    vec4 plants = verge(eye,rd,vec4(color,hit.x),t);
    color = plants.rgb;
    hit.x = plants.a;
    if (hit.x < 132.0) {
        vec3 air = vec3(0.191,0.126,0.24)+vec3(0.29,0.074,0.037)*exp(-6.0*length(rd-sun()));
        color = mix(color,air,1.0-exp(-max(0.0,hit.x-6.0)*0.039*veil));
    }
    return vec4(color,hit.x);
}

void main() { fragColor = draw(v_texCoord); }

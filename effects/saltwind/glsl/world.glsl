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
uniform float sunlight;
uniform float flowers;
uniform float wind;
uniform float clouds;
uniform float chop;
uniform highp sampler2D townTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D shadeTex;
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

float wave() { return 6.28318530718*fract(time); }
float gauss(float x) { return exp(-x*x); }
vec3 camera() {
    float t = wave();
    return vec3(0.63*(travel-0.5)+0.077*sin(2.0*t),1.671+0.471*(altitude-0.5)-0.17*(approach-0.5),1.811*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,1.31*resolution.x);
    float narrow = 1.0-smoothstep(0.7,1.47,resolution.x/resolution.y);
    float t = wave();
    vec2 p = turn(film,0.009*cos(2.0*t));
    vec2 yz = turn(vec2(p.y,1.021-0.111*narrow),0.021+0.037*sin(t-0.9)-0.063*narrow);
    vec2 xz = turn(vec2(p.x,yz.y),0.217+0.019*cos(t)+0.051*sin(2.0*t)-0.101*narrow);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 windmill(int k) {
    if (k==0) { return vec3(-0.971,0.119,16.1); }
    if (k==1) { return vec3(-9.131,-0.93,27.1); }
    return vec3(-19.1,-2.47,40.1);
}
vec3 sunshine() { return normalize(vec3(-0.831,0.479,-0.331)); }
float side(float z) { return -2.91-0.591*z+0.971*sin(0.391*z); }

float millShade(vec3 p, int j) {
    float id = float(j);
    float yaw = 0.673+0.119*sin(id*3.71);
    vec3 axis = vec3(-sin(yaw),0.0,-cos(yaw));
    vec3 across = vec3(cos(yaw),0.0,-sin(yaw));
    vec3 hub = windmill(j)+vec3(0.0,3.691,0.0)+2.41*axis;
    vec3 sun = sunshine();
    float depth = dot(hub-p,axis)/dot(sun,axis);
    if (depth<=0.0) { return 1.0; }
    vec3 r = p+depth*sun-hub;
    float t = wave();
    float angle = (1.0+step(0.5,id))*t+0.47*id+0.891*wind+0.113*sin(t*3.0+id);
    vec2 u = turn(vec2(dot(r,across),r.y)/3.337,-angle);
    if (length(u)>1.037) { return 1.0; }
    if (length(u)<0.057) { return 0.11; }
    float sector = floor(atan(u.y,u.x)/0.523598776);
    vec2 v = turn(u,-sector*0.523598776);
    float spar = min(v.y,0.5*v.x-0.8660254*v.y);
    float panel = min(v.y-0.011,0.419*(v.x-0.117)-v.y-0.031);
    float edge = min(panel,0.891-v.x-0.26794919*v.y);
    return 1.0-0.73*max(smoothstep(-0.011,0.011,edge),1.0-smoothstep(0.0,0.019,spar));
}

float portal(vec2 xy) {
    float door = length(vec2(xy.x+0.117,max(0.0,xy.y-1.37)))-0.59;
    float glass = max(abs(xy.x-1.349)-0.311,abs(xy.y-1.317)-0.591);
    return max(min(door,glass),-xy.y);
}
float entry(vec3 origin, vec3 ray, float front, vec3 extent) {
    vec3 p = origin+ray*front;
    if (abs(p.x+extent.x)>0.002 || portal(p.zy)>=0.0) { return front; }
    float endT = front+0.241/max(0.00001,ray.x);
    if (portal((origin+ray*endT).zy)<=0.0) { return endT; }
    float lo = front;
    for (int j = 0; j < 9; j++) {
        float m = (lo+endT)*0.5;
        if (portal((origin+ray*m).zy)<0.0) { lo=m; } else { endT=m; }
    }
    return endT;
}

float pottery(vec3 p) {
    float radial = length(p.xz);
    float y = p.y;
    float r = 0.111+0.089*sqrt(sat(1.0-sq((y+0.041)/0.371)));
    r -= 0.071*smoothstep(0.131,0.271,y);
    float jar = max(radial-r,max(-y-0.377,y-0.339));
    jar = max(jar,min(0.079-radial,y-0.191));
    float lip = length(vec2(radial-0.091,y-0.337))-0.023;
    vec2 ear = turn(p.xz,0.571);
    float loopRing = length(vec2(length(vec2(abs(ear.y)-0.179,p.y-0.179))-0.077,ear.x))-0.019;
    return min(loopRing,min(lip,jar));
}
float cluster(vec3 p) {
    vec2 q = p.yz*3.71+vec2(1.97*p.x);
    float leaf = noise2(q*2.11);
    float tuft = noise2(q);
    return length(p)-0.53-0.37*(tuft-0.33)-0.159*leaf;
}

// The drum, thatched roof and pots use the same clipped conic section.
float section(vec3 start, vec3 dir, vec3 extent, float taper, float top) {
    float h = 0.5*(1.0+start.y/extent.y);
    float r = extent.x*(1.0-taper*h);
    float dr = -0.5*extent.x*taper*dir.y/extent.y;
    float a = dot(dir.xz,dir.xz)-dr*dr;
    float b = dot(start.xz,dir.xz)-r*dr;
    float c = dot(start.xz,start.xz)-r*r;
    float disc = b*b-a*c;
    if (disc<0.0) { return 1000.0; }
    float t = c/(-b+sqrt(disc)+0.0000001);
    if (t<top-0.0001) {
        vec3 p = start+top*dir;
        float cap = r+top*dr;
        if (dot(p.xz,p.xz)>cap*cap) { return 1000.0; }
        return top;
    }
    return t;
}
vec2 pickTown(vec3 ray, float bound) {
    vec2 q = ray.xy/(abs(ray.xy)+vec2(max(0.00001,ray.z)));
    ivec2 tile = clamp(ivec2(floor((q+vec2(1.0))*vec2(56.0,36.0))),ivec2(0),ivec2(111,71));
    vec2 hit = vec2(bound,-1.0);
    vec3 inv = vec3(1.0)/(ray+vec3(0.00000001));
    for (int sector = 0; sector<2; sector++) {
        vec4 words = texelFetch(binsTex,tile+ivec2(112*sector,0),0);
        for (int i = 0; i<4; i++) {
            uint bits = uint(words[i]);
            for (int j = 0; j<20; j++) {
                if (bits==0u) { break; }
                int k = 80*sector+20*i+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 base = texelFetch(townTex,ivec2(k,0),0);
                vec3 e = texelFetch(townTex,ivec2(k,1),0).xyz;
                vec3 a = (base.xyz-e)*inv;
                vec3 b = (base.xyz+e)*inv;
                vec3 low = min(a,b);
                vec3 high = max(a,b);
                float t = max(low.x,max(low.y,low.z));
                float limit = min(hit.x,min(high.x,min(high.y,high.z)));
                if (t>=limit || t<0.001) { continue; }
                int kind = int(base.w);
                if (k>=30 && k<35) {
                    vec3 portalO = vec3(-base.x,camera().y+0.31+0.37*float(k-30),-base.z);
                    t = entry(portalO,ray,t,e);
                } else if (kind==3 || kind==4) {
                    t = section(-base.xyz,ray,e,mix(0.167,0.977,step(3.5,base.w)),t);
                } else if (kind==9) {
                    vec3 d = ray/e;
                    vec3 start = base.xyz/e;
                    float r = 1.0/dot(d,d);
                    float middle = dot(start,d)*r;
                    vec3 foot = start-d*middle;
                    float h = 1.0-dot(foot,foot);
                    if (h<=0.0) { continue; }
                    t = middle-sqrt(h*r);
                    float hop = sqrt(h*r)*0.131;
                    for (int s = 0; s<10; s++) {
                        vec3 sampleP = d*t-start;
                        float f = cluster(sampleP);
                        if (f<0.0) { break; }
                        t += hop;
                        if (s==9 || t>=limit) { t=limit; break; }
                    }
                } else if (kind==7) {
                    for (int l = 0; l<27; l++) {
                        vec3 pos = t*ray-base.xyz;
                        float gap = pottery(pos);
                        if (gap<0.0017) { break; }
                        t += max(0.00121,gap*0.619);
                        if (t>=limit) { break; }
                        if (l==26) { t=limit; }
                    }
                } else if (kind==6) {
                    vec3 dir = ray/e;
                    vec3 pos = base.xyz/e;
                    float v = 1.0/dot(dir,dir);
                    float mid = dot(pos,dir)*v;
                    vec3 foot = pos-dir*mid;
                    float h = 1.0-dot(foot,foot);
                    if (h<=0.0) { continue; }
                    t = mid-sqrt(h*v);
                    {
                        vec3 point = (t*ray-base.xyz)/e;
                        float leaf = fbm(point.xy*7.71+vec2(5.71*point.z));

                        t += (1.0-leaf)*sqrt(h*v)*0.31;
                    }
                }
                if (t<limit) { hit = vec2(t,float(k)); }
            }
        }
    }
    return hit;
}
float grid(vec2 p, float width) {
    vec2 f = abs(fract(p)-vec2(0.5));
    return smoothstep(0.5-width,0.5,max(f.x,f.y));
}
vec3 plaster(vec3 p, vec3 n, vec3 c, float v, float t) {
    vec2 uv = p.xz+vec2(p.y*0.71,p.y*1.91);
    float grit = noise2(uv*117.0);
    float pit = fbm(uv*16.71);
    float dirt = pow(sat(1.07-pit),7.31);
    float cavity = smoothstep(0.57,0.731,v);
    return c*(1.119-0.83*dirt-0.39*cavity+0.31*(grit-0.5)-0.11*pit);
}

float shadeAt(vec3 p, int selfId) {
    vec3 sun = sunshine();
    vec2 tile = (p.yz-p.x*sun.yz/sun.x+vec2(14.0,7.0))*vec2(4.0,2.0);
    if (min(tile.x,tile.y)<0.0 || max(tile.x,tile.y)>95.99) { return 1.0; }
    vec3 inv = vec3(1.0)/sun;
    vec3 q = p-camera();
    float visibility = 1.0;
    for (int sector = 0; sector<2; sector++) {
        vec4 words = texelFetch(shadeTex,ivec2(tile)+ivec2(96*sector,0),0);
        for (int i = 0; i<4; i++) {
            uint bits = uint(words[i]);
            for (int j = 0; j<20; j++) {
                if (bits==0u) { break; }
                int k = 80*sector+20*i+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                if (k==selfId) { continue; }
                vec4 base = texelFetch(townTex,ivec2(k,0),0);
                vec3 e = texelFetch(townTex,ivec2(k,1),0).xyz;
                vec3 rel = base.xyz-q;
                vec3 a = (rel-e)*inv;
                vec3 b = (rel+e)*inv;
                vec3 low = min(a,b);
                vec3 high = max(a,b);
                float t = max(0.011,max(low.x,max(low.y,low.z)));
                float endT = min(high.x,min(high.y,high.z));
                if (t>endT) { continue; }
                int kind = int(base.w);
                if (kind==3 || kind==4) {
                    t = section(-rel,sun,e,mix(0.167,0.977,step(3.5,base.w)),t);
                    if (t>endT) { continue; }
                    visibility=0.0;
                } else if (kind==9 || kind==7 || kind==6) {
                    vec3 d = sun/e;
                    vec3 start = rel/e;
                    float s = dot(start,d)/dot(d,d);
                    vec3 foot = start-d*s;
                    float size = dot(foot,foot);
                    if (size>1.0 || s<0.0) { continue; }
                    if (kind==9) {
                        float mottling = noise2((foot.yz+vec2(foot.x))*9.71+vec2(0.17*sin(wave())));
                        size += 0.97*(mottling-0.31);
                    }
                    visibility *= smoothstep(0.47,1.0,size);
                } else {
                    visibility *= 1.0-smoothstep(0.0,0.027+0.037*t,endT-t);
                }
                if (visibility<0.017) { return 0.0; }
            }
        }
    }
    return visibility;
}
vec3 townColor(vec3 ray, vec2 hit) {
    int k = int(hit.y);
    vec4 core = texelFetch(townTex,ivec2(k,0),0);
    int kind = int(core.w);
    vec4 data = texelFetch(townTex,ivec2(k,1),0);
    vec3 e = data.xyz;
    vec3 p = camera()+ray*hit.x;
    vec3 loc = ray*hit.x-core.xyz;
    vec3 unit = loc/e;
    vec3 margin = e-abs(loc);
    vec3 n = normalize(sign(loc)*max(vec3(0.057)-margin,vec3(0.0))+vec3(1e-7));
    vec3 base = vec3(1.0,0.941,0.831);
    float ao = 1.0;
    float shadow = 1.0;
    vec2 q = vec2(p.x+p.z,p.y);
    float v = fbm((q+vec2(0.711*p.z))*2.19);
    if (kind==0) {
        vec2 uv = p.xz*vec2(1.731,1.81488)+vec2(0.37*hit.y,0.31);
        uv += vec2(0.101*v);
        float split = fbm(p.xz*13.731);
        uv += vec2(0.071*split);
        float edge = grid(uv,0.091);
        float key = hashCell(floor(uv));
        base = mix(vec3(0.143,0.117,0.101),vec3(0.49,0.411,0.331),key);
        base *= 0.49+0.47*v+0.411*split;
        n = normalize(n+vec3(0.31*(split-0.49),0.0,0.171*(v-0.5)));
        vec2 tileP = p.xz*3.371+vec2(0.19,0.17);
        float slot = hashCell(floor(tileP));
        vec2 petal = turn(fract(tileP)-vec2(0.49),slot*21.17);
        float mark = 1.0-smoothstep(0.091,0.111,length(petal*vec2(1.71,0.91)));
        base = mix(base,vec3(0.97,0.011,0.091),mark*smoothstep(0.49,0.911,slot)*smoothstep(-0.39,1.1,p.x));
        base = mix(base,vec3(0.971,0.811,0.631),edge);
        ao *= 0.53+0.47*smoothstep(0.071,0.371,min(p.x+1.0,1.49-p.x));

    } else if (kind==1) {
        float joint = smoothstep(0.47,0.5,abs(fract(1.711*p.z+0.17*v)-0.5));
        base *= 1.0-0.31*joint-0.37*pow(sat(v+0.19),4.71);
        ao *= 0.61+0.39*smoothstep(-1.0,0.631,loc.y);
    } else if (kind==2 || kind==3) {
        if (kind==3) {
            n = normalize(vec3(loc.x,0.113,loc.z));
            ao *= 1.0-0.41*smoothstep(0.831,1.0,unit.y);
        }
        if (n.y<0.5 || (k>=30 && k<35 && loc.x+e.x<0.25)) {
            float x = loc.x;
            if (abs(n.x)>0.57) { x=loc.z; }
            float y = loc.y+1.89;
            if (kind==2) { y = loc.y-e.y+2.777; }
            if (k>=30 && k<35) { y=p.y+0.31+0.37*float(k-30); }
            float wood = noise2(vec2(x*61.0,y*3.917));
            float door = length(vec2(x+0.117,max(0.0,y-1.371)))-0.591;
            float windowD = max(abs(x-1.349)-0.311,abs(y-1.317)-0.591);
            float inset = min(door,windowD);
            float depth = loc.x+e.x;
            bool arch = k>=30 && k<35;
            bool reveal = arch && depth>0.0001 && depth<0.24;
            if (reveal) {
                vec2 xy = vec2(x,y);
                vec2 h = vec2(0.0041,0.0);
                n = normalize(vec3(-0.017,portal(xy-h.yx)-portal(xy+h.yx),portal(xy-h)-portal(xy+h))*vec3(0.019,1.0,1.0));
                ao *= 1.0-0.43*smoothstep(0.0,0.241,depth);
            } else if (inset<0.0 && y>0.0) {
                if (arch) { n=vec3(-1.0,0.0,0.0); }
                if (windowD<0.0) { base *= 0.71; }
                if (arch && portal(vec2(x,y)+sunshine().zy*(0.241/abs(sunshine().x)))>0.0) { shadow=0.0; }
                base = vec3(0.023,0.191,0.411)*(0.59+0.571*wood);
                float stripe = fract((x+0.117)*8.47);
                float groove = smoothstep(0.03,0.079,stripe);
                base *= 0.17+0.83*groove;
                base += vec3(0.117,0.219,0.379)*(1.0-smoothstep(0.071,0.19,stripe))*groove;
                float scar = fbm(vec2(x*36.0,y*11.0));
                base = mix(base,vec3(0.43,0.331,0.211),smoothstep(0.68,0.79,scar)*wood);
                if (door<0.0) {
                    float fitting = length(vec2(x+0.479,y-0.819));
                    if (abs(fitting-0.069)<0.013 || length(vec2(x+0.479,y-0.891))<0.031) {
                        base=vec3(0.111,0.063,0.023)*(0.59+2.71*step(0.069,fitting));
                    }
                }
                if (windowD<0.0) { base *= 0.49+0.51*step(0.83,fract(y*9.31)); }
                ao *= 0.39+0.611*smoothstep(0.019,0.111,-inset);
            }
            if (inset>=0.0 && inset<0.131) { base *= 1.11; }
            ao *= 0.411+0.589*smoothstep(-0.21,0.571,y);
        }
    } else if (kind==4) {
        n = normalize(vec3(loc.x,max(0.01,length(loc.xz))*1.431,loc.z));
        vec2 rad = loc.xz/max(0.0001,length(loc.xz));
        float stubble = noise2(rad*211.0);
        n = normalize(n+vec3(stubble-0.5,stubble-0.5,0.0)*0.391);
        float straw = sat(0.491+0.411*stubble+0.19*v);
        float line = fract(4.1*loc.y+0.13*v);
        base = vec3(0.371,0.179,0.057)*straw*(0.31+0.69*smoothstep(0.0,0.19,line));
    } else if (kind==5) {
        vec2 uv = q*vec2(1.917,3.419);
        uv.x += floor(uv.y)*0.431;
        float block = grid(uv+vec2(v*0.21),0.11);
        base = vec3(0.61,0.47,0.331)*(0.33+0.61*v+0.37*hashCell(floor(uv))+0.411*block);
    } else if (kind==6) {
        n = normalize(unit/e+vec3(v-0.5,v-0.731,0.11));
        base = vec3(0.31,0.241,0.217)*sq(v+0.39);
    } else if (kind==7) {
        vec3 h = vec3(0.0031,0.0,0.0);
        n = normalize(vec3(pottery(loc+h)-pottery(loc-h),pottery(loc+h.yxz)-pottery(loc-h.yxz),pottery(loc+h.zyx)-pottery(loc-h.zyx))+vec3(0.000001));
        ao *= smoothstep(-0.01,0.23,length(loc.xz)+0.19*(1.0-unit.y));
        float weather = fbm(vec2(q.x*11.17,q.y*11.17));
        float wear = smoothstep(0.61,0.79,weather-0.311*unit.y);
        base = mix(vec3(0.491,0.149,0.031)*(0.51+0.79*v),vec3(0.71,0.53,0.39),wear*0.691);
        if (n.y< -0.71 && loc.y>0.19) { ao*=0.31; }
        base *= 0.939+0.061*sin(p.y*149.31);
    } else if (kind==8) {
        base = vec3(0.217,0.103,0.041);
    } else if (kind==9) {
        vec2 foliage = vec2(loc.z-loc.x*0.97,loc.y+0.31*loc.z);
        float leaf = noise2(foliage*31.71);
        float split = noise2(foliage*13.3);
        float vein = noise2(foliage*vec2(67.0,49.0));
        float head = fbm(foliage*7.31)+0.39*split-0.191;
        float blossom = smoothstep(0.457,0.571,head+0.31*(flowers-0.5));
        n = normalize(unit/e+vec3(leaf-0.41,0.39*sin(leaf*21.0),leaf-0.57));
        base = mix(vec3(0.091,0.127,0.017),vec3(1.013,0.011,0.147),blossom);
        base *= sq(0.31+leaf)*sq(0.391+split)*1.431;
        base += vec3(0.17,0.031,0.051)*vein*leaf;
        ao *= 0.39+0.61*sat(length(unit));
    }
    base = plaster(p,n,base,v,hit.x);
    if (kind==1 || kind==2 || kind==3 || kind==5) {
        vec2 proj = vec2(p.x*0.971-p.z,p.y+0.57*p.z*abs(n.y));
        float patina = fbm(proj*11.917);
        float chipped = fbm(proj*3.791+vec2(0.81*patina));
        float grime = 1.0-smoothstep(0.0,0.91,p.y+0.131*p.z);
        float pits = smoothstep(0.689,0.791,chipped+0.049*grime)*0.731;
        base = mix(base,vec3(0.419,0.291,0.179)*sq(0.391+patina),pits);
        float rim = smoothstep(0.661,0.731,chipped+0.073*grime);
        base *= 1.0+0.27*(rim-pits)-0.071*grime;
        float grain = noise2(proj*137.71);
        n = normalize(n+vec3(patina-0.5,grain-0.5,chipped-0.5)*(0.171+0.39*pits));
    }
    if (kind==3 || kind==4) { shadow *= millShade(p,(k-35)/2); }
    if (kind==5) { shadow *= millShade(p,k-41); }
    if (kind==0 && p.z>8.311 && p.z<11.73) {
        float slat = fract((p.z-0.781)*7.31);
        shadow *= 0.411+0.589*smoothstep(0.731,0.91,slat);
        ao *= 0.61+0.391*smoothstep(8.39,10.41,p.z);
    }
    float lambert = sat(dot(n,sunshine()));
    if (lambert>0.0) { shadow *= shadeAt(p,k); }
    vec3 sun = vec3(2.47,1.711,1.117)*lambert*shadow*(0.571+0.71*sunlight);
    vec3 ambient = vec3(0.137,0.199,0.349)*(0.79+0.39*n.y);
    vec3 bounce = vec3(0.117,0.071,0.039)*(1.0-sat(n.y));
    vec3 c = base*(sun+ambient+bounce)*ao;
    return mix(c,vec3(0.677,0.591,0.531),1.0-exp(-0.0081*max(0.0,hit.x-4.0)));
}

// Sunlit lateen rigs rock with the swell. Hull, gunwale, mast, booms
// and canvas are intersected in the same rolling local frame.
vec3 rollBoat(vec3 p, float angle) {
    vec2 u = turn(p.xz,-0.391);
    return vec3(turn(vec2(u.x,p.y),angle),u.y);
}
vec4 flotilla(vec3 eye, vec3 ray, vec4 seaColor) {
    vec4 c = seaColor;
    float t = wave();
    for (int k = 0; k<3; k++) {
        float id = float(k);
        vec3 origin = vec3(-31.71,-7.013,29.317);
        if (k==1) { origin=vec3(-59.91,-7.01,64.13); }
        if (k==2) { origin=vec3(-91.77,-7.01,130.019); }
        float wobble = sin(t*4.0+id*13.7);
        origin += vec3(2.47*cos(t+id),0.139*wobble,1.711*sin(t+id));
        float proj = dot(ray,origin-eye);
        if (proj>c.a+6.71 || length(origin-eye-ray*proj)>7.11) { continue; }
        float angle = 0.049*wobble+0.031*sin(t*3.0+id);
        float scale = 0.79+0.11*cos(3.81*id);
        vec3 a = rollBoat(eye-origin,angle)/scale;
        vec3 b = rollBoat(ray,angle)/scale;
        if (abs(b.z)<0.01) { continue; }
        float z = -a.z/b.z;
        for (int s = 0; s<3; s++) {
            vec3 p = a+b*z;
            float kx = sat((p.x+1.01)*0.337);
            float ky = sat((p.y-0.83)*0.221);
            float windage = kx*0.391+0.611*sin(3.14159*kx)*(1.0-ky);
            z = -(a.z+windage)/b.z;
        }
        vec3 local = a+b*z;
        vec2 u = local.xy;
        float halyard = 0.011+z*0.000141;
        float along = sat((u.y-0.871)*0.223);
        float corner = 2.719*(1.0-along);
        float foot = u.y-0.819-0.077*u.x;
        float margin = min(foot,min(u.x+0.911-0.391*along,corner-u.x-0.911));
        if (k>0) { margin = max(margin,min(foot,min(-u.x-1.11,0.61*corner+u.x+1.11))); }
        float tag = min(abs(u.x+1.0)-0.073,abs(foot)-0.051);
        float cable = min(abs(u.x+0.971-3.811*(1.0-along)),abs(u.x+0.971+2.311*(1.0-along)));
        if (u.y>0.031 && u.y<5.73 && abs(u.x)<3.11 && z<c.a) {
            if (margin>0.0) {
                vec3 cloth = vec3(1.73,1.21,0.719)*(0.491+0.431*sat((u.x+1.0)*0.37)+0.071*cos(u.x*11.3+3.1*along));
                float seam = 1.0-smoothstep(0.019,0.119,margin);
                cloth *= 1.0-0.39*seam;
                c = vec4(cloth,z);
            } else if (tag<0.0 || cable<halyard) {
                c = vec4(0.131,0.049,0.017,z);
            }
        }
        vec3 size = vec3(3.71,1.57,1.093);
        vec3 lens = (a-vec3(0.0,0.917,0.0))/size;
        vec3 axis = b/size;
        float mid = -dot(lens,axis)/dot(axis,axis);
        vec3 footHull = lens+axis*mid;
        float disc = (1.0-dot(footHull,footHull))/dot(axis,axis);
        if (disc<0.0) { continue; }
        float hullZ = mid-sqrt(disc);
        vec3 hull = a+b*hullZ;
        float side = hull.x/3.71;
        float curveH = 0.511+0.317*sq(side);
        if (hull.y>curveH && b.y< -0.001) {
            float dz = (curveH-a.y)/b.y;
            if (dz<=mid+sqrt(disc) && dz<c.a) {
                vec3 plank = a+b*dz;
                vec3 deck = vec3(0.31,0.171,0.091);
                if (abs(plank.z)<0.79 && abs(plank.x)<2.913) { deck*=0.37; }
                c=vec4(deck,dz);
            }
        }
        if (hullZ<c.a && abs(side)<1.0 && hull.y<curveH && hull.y> -0.49) {
            vec3 paint = vec3(0.97,0.791,0.59)*(0.57+0.31*side);
            if (hull.y<0.071 || hull.y>curveH-0.109) { paint=vec3(0.217,0.049,0.017); }
            paint *= 0.59+0.41*smoothstep(-0.211,0.41,hull.y);
            if (abs(hull.y+0.39*side-0.31)<0.017) { paint*=0.27; }
            c=vec4(paint,hullZ);
        }
        float wallZ = -(a.z+0.631)/b.z;
        vec3 wall = a+b*wallZ;
        if (abs(wall.x-1.311)<0.77 && wall.y>0.39 && wall.y<1.217 && wallZ<c.a) {
            vec3 cabin = vec3(1.31,1.13,0.97);
            if (wall.y>0.67 && wall.y<1.031 && abs(wall.x-1.311)<0.611) { cabin=vec3(0.031,0.051,0.091); }
            if (wall.y>1.11) { cabin=vec3(0.231,0.117,0.039); }
            c=vec4(cabin,wallZ);
        }
    }
    return c;
}

vec3 sky(vec3 ray) {
    float t = wave();
    float y = sat(ray.y*2.41);
    vec3 horizon = vec3(0.91,0.991,1.17);
    float sun = gauss((ray.x+0.871)*3.911)*gauss(ray.y*4.73);
    vec3 skyC = mix(horizon,vec3(0.003,0.053,0.171),1.0-exp(-3.31*y));
    skyC += vec3(1.291,0.611,0.171)*sun*sunlight;
    vec2 q = ray.xz/(0.271+max(0.0,ray.y));
    vec2 flow = vec2(0.31*cos(t),0.13*sin(t));
    float puff = fbm(q*2.17+flow);
    vec2 uv = q*vec2(2.711,7.71)+vec2(0.71*puff,3.97*puff);
    float cirrus = fbm(uv+flow);
    float density = smoothstep(0.39,0.73,cirrus)*smoothstep(0.39,0.69,puff);
    skyC = mix(skyC,vec3(1.71,1.51,1.41),density*clouds);
    for (int i = 0; i<3; i++) {
        float k = float(i);
        float hills = fbm(ray.xz*(6.91+3.17*k)+vec2(13.71*k));
        float h = hills*0.089-0.011-0.021*k;
        vec3 rock = mix(vec3(0.511,0.49,0.61),vec3(0.21,0.231,0.311),k*0.39)+vec3(1.49,0.611,0.31)*sun;
        skyC = mix(skyC,rock,smoothstep(0.0,0.0031,h-ray.y));
    }
    return skyC;
}
float tide(vec2 p, float t) {
    float u = sin(dot(p,vec2(1.47,-2.31))+4.0*t);
    float v = cos(dot(p,vec2(-1.03,-4.11))-3.0*t+0.491*u);
    float r = noise2(p*vec2(1.91,3.71)+turn(vec2(0.91,0.0),t));
    return 0.53*u+0.39*v+0.67*r;
}
vec3 sea(vec3 p, vec3 ray, float d) {
    float t = wave();
    vec2 q = p.xz;
    float shore = abs(q.x-side(q.y));
    vec2 e = vec2(0.073+0.00071*d,0.0);
    float surf = tide(q,t);
    float micro = noise2(q*7.31+vec2(surf));
    float dx = surf-tide(q+e,t);
    float dz = surf-tide(q+e.yx,t);
    vec3 n = normalize(vec3(dx+micro*0.031,1.371-0.71*chop,dz));
    vec3 r = reflect(ray,n);
    float blaze = pow(sat(dot(r,normalize(vec3(-1.31,0.19,1.0)))),217.0);
    float dist = exp(-0.091*shore);
    vec3 water = mix(vec3(0.011,0.079,0.159),vec3(0.011,0.39,0.41),dist);
    water *= 0.81+0.37*surf;
    water += vec3(0.231,0.391,0.491)*sq(sat(r.y))*0.57;
    water += vec3(6.19,3.71,1.911)*blaze;
    float foam = smoothstep(0.751,1.031,0.57*surf+0.33*micro+0.31*dist);
    water += vec3(0.711,0.731,0.713)*foam*sq(dist+0.17);
    for (int i = 0; i<3; i++) {
        vec2 ship = vec2(-31.71,29.317);
        if (i==1) { ship=vec2(-59.91,64.13); }
        if (i==2) { ship=vec2(-91.77,130.019); }
        ship += vec2(2.47*cos(t+float(i)),1.711*sin(t+float(i)));
        vec2 wake = turn(p.xz-ship,-0.391);
        float reflected = gauss(wake.x*0.37)*gauss((wake.y+1.371)*0.47);
        water *= 1.0-0.811*reflected;
        float ring = length(wake*vec2(0.291,0.731));
        water += vec3(0.671,0.831,0.911)*gauss((ring-1.117+0.13*surf)*9.71)*micro;
    }
    return mix(water,vec3(0.319,0.37,0.517),smoothstep(19.0,211.0,d)*0.871);
}
vec4 harbor(vec2 uv) {
    vec3 ray = viewRay(uv);
    vec3 eye = camera();
    float d = 500.0;
    if (ray.y< -0.00001) { d=min(d,(-7.0-eye.y)/ray.y); }
    vec2 hit = pickTown(ray,d);
    if (hit.y>=0.0) { return vec4(townColor(ray,hit),hit.x); }
    if (d<499.0) { return flotilla(eye,ray,vec4(sea(eye+d*ray,ray,d),d)); }
    return vec4(sky(ray),500.0);
}
vec4 draw(vec2 uv) {
    return harbor(uv);
}

void main() { fragColor = draw(v_texCoord); }

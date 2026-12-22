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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float wave() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = wave();
    return vec3(0.791*(travel-0.5)+0.121*sin(2.0*t),1.761+0.41*(altitude-0.5)-0.17*(approach-0.5),1.57*(approach-0.5)-0.621);
}
vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,1.31*resolution.x);
    float narrow = 1.0-smoothstep(0.7,1.47,resolution.x/resolution.y);
    float t = wave();
    vec2 p = turn(film,0.009*cos(2.0*t));
    vec2 yz = turn(vec2(p.y,0.913-0.071*narrow),0.052+0.033*sin(t-0.9)-0.063*narrow);
    vec2 xz = turn(vec2(p.x,yz.y),0.227+0.033*cos(t)+0.051*sin(2.0*t)-0.101*narrow);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float portal(vec2 xy) {
    float door = length(vec2(xy.x+0.117,max(0.0,xy.y-1.37)))-0.59;
    float glass = max(abs(xy.x-1.349)-0.397,abs(xy.y-1.317)-0.591);
    return max(min(door,glass),-xy.y);
}
float entry(vec3 origin, vec3 ray, float front, vec3 extent) {
    vec3 p = origin+ray*front;
    if (abs(p.x+extent.x)>0.002 || portal(p.zy)>=0.0) { return front; }
    float recess = 0.241;
    if (p.z>0.87) { recess = 0.064; }
    float endT = front+recess/max(0.00001,ray.x);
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
// Split a stratum with oblique joints and a battered crown.
// Each opposing plane pair narrows the same ray interval.
vec3 cragFrame(vec3 p, float key) {
    vec2 q = turn(p.xz,0.309+key*3.19);
    return vec3(q.x+p.y*(key-0.47)*0.38,p.y+0.131*q.x-0.097*q.y,q.y+p.y*0.12);
}
vec3 joints(vec3 h) {
    return vec3(h.x*0.57+h.z,h.x-h.z*0.659,h.y+0.17*h.z+0.231*h.x);
}
vec2 facets(vec3 p, vec3 d, vec3 e, vec2 span) {
    vec3 inv = (2.0*step(vec3(0.0),d)-vec3(1.0))/max(abs(d),vec3(0.000001));
    vec3 a = (-e-p)*inv;
    vec3 b = (e-p)*inv;
    vec3 lo = min(a,b);
    vec3 hi = max(a,b);
    return vec2(max(span.x,max(max(lo.x,lo.y),lo.z)),min(span.y,min(min(hi.x,hi.y),hi.z)));
}
float cut(vec3 p, float key) {
    vec3 a = cragFrame(p,key);
    vec3 b = max(abs(a)-vec3(0.673,0.949,0.741),abs(joints(a))-vec3(0.739,0.739,0.911));
    vec3 q = max(abs(p)-vec3(1.0),b);
    float plane = max(max(q.x,q.y),q.z);
    // Fractures penetrate on intersecting bedding and cross-joint
    // planes. Neither noise projection runs along a cliff face.
    vec3 r = a*vec3(3.71,6.19,3.27)+vec3(31.91,4.41,17.23)*key;
    float band = noise2(r.xy+vec2(0.43,-0.29)*r.z);
    float split = noise2(r.zy+vec2(-0.83,0.37)*r.x+vec2(band));
    float seam = abs(noise2(r.xz*1.73+vec2(0.81,-0.97)*r.y+vec2(0.79*split))-0.51);
    float wash = 0.11*band+0.081*split+0.119*(1.0-smoothstep(0.009,0.141,seam));
    return plane+wash+0.003;
}

float crag(vec3 o, vec3 d, float key, vec2 span) {
    vec3 a = cragFrame(o,key);
    vec3 b = cragFrame(d,key);
    vec2 h = facets(a,b,vec3(0.673,0.949,0.741),span);
    vec2 j = facets(joints(a),joints(b),vec3(0.739,0.739,0.911),h);
    if (j.x>=j.y) { return span.y; }
    // Clip the convex hull first. Intersect the broken planes
    // inside it for both the camera ray and the sunlight.
    float t = j.x;
    float stepD = min((j.y-j.x)/14.0,0.047/max(0.000001,length(d)));
    for (int i = 0; i<72; i++) {
        float start = t;
        t += stepD;
        if (t>=j.y) { break; }
        if (cut(o+d*t,key)<=0.0) {
            for (int bisection = 0; bisection<4; bisection++) {
                float mid = (t+start)*0.5;
                if (cut(o+d*mid,key)>0.0) { start = mid; } else { t = mid; }
            }
            return t;
        }
    }
    return span.y;
}

vec2 pickTown(vec3 ray, float bound) {
    vec2 q = ray.xy/(abs(ray.xy)+vec2(max(0.00001,ray.z)));
    ivec2 tile = clamp(ivec2(floor((q+vec2(1.0))*vec2(56.0,36.0))),ivec2(0),ivec2(111,71));
    vec2 hit = vec2(bound,-1.0);
    vec3 inv = (2.0*step(vec3(0.0),ray)-vec3(1.0))/max(abs(ray),vec3(0.000001));
    for (int sector = 0; sector<4; sector++) {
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
                    t = crag(-base.xyz/e,ray/e,texelFetch(townTex,ivec2(k,1),0).w,vec2(t,limit));
                } else if (kind==10) {
                    vec2 dir = ray.yz/e.yz;
                    vec2 pos = base.yz/e.yz;
                    float v = 1.0/max(0.000001,dot(dir,dir));
                    float mid = dot(pos,dir)*v;
                    vec2 foot = pos-dir*mid;
                    float h = 1.0-dot(foot,foot);
                    if (h<=0.0 || mid+sqrt(h*v)<t) { continue; }
                    t = max(t,mid-sqrt(h*v));
                }
                if (t<limit) { hit = vec2(t,float(k)); }
            }
        }
    }
    return hit;
}

// Project the same wind-bent sprigs and bracts as the camera sees.
// Keep the window reveals, shutters and woody stems in the light path.

// Sunlit lateen rigs rock with the swell. Hull, gunwale, mast, booms
// and canvas are intersected in the same rolling local frame.

// Solve for a displaced sea surface. The amplitude tapers at grazing angles
// so the ray height is strictly decreasing relative to the swell.
vec3 swell(vec2 q, float t) {
    vec2 u = vec2(0.951,-0.337);
    vec2 v = vec2(0.237,1.261);
    vec2 w = vec2(1.441,1.097);
    float a = dot(q,u)+t*3.0;
    float b = dot(q,v)-t*4.0;
    float c = dot(q,w)+t*5.0;
    float h = 0.59*sin(a)+0.29*cos(b)+0.12*sin(c);
    vec2 grad = 0.59*cos(a)*u-0.29*sin(b)*v+0.12*cos(c)*w;
    return vec3(h,grad);
}
float amplitude(vec3 ray) {
    return min(0.154,0.54*max(0.0,-ray.y))*(0.41+0.59*chop);
}
float surface(vec3 eye, vec3 ray, float t) {
    if (ray.y>=-0.011) { return 500.0; }
    float d = (-7.0-eye.y)/ray.y;
    if (d>501.0) { return 500.0; }
    float strength = amplitude(ray);
    for (int k = 0; k<4; k++) {
        vec3 p = eye+ray*d;
        vec3 sea = strength*swell(p.xz,t);
        d -= (p.y+7.0-sea.x)/(ray.y-dot(sea.yz,ray.xz));
    }
    return min(d,500.0);
}

vec4 draw(vec2 uv) {
    vec3 ray = viewRay(uv);
    float depth = surface(camera(),ray,wave());
    return vec4(pickTown(ray,depth),depth,0.0);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float neon;
uniform float windows;
uniform float vapor;
uniform float traffic;
uniform float rain;
uniform float focus;
uniform highp sampler2D blocksTex;
uniform highp sampler2D sectorsTex;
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
    return vec3(1.77*(travel-0.5)+0.143*sin(2.0*t),1.921+1.064*altitude+0.079*sin(t),1.217*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.63,1.57,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.271);
    p = turn(p,0.021*sin(t)+0.011*sin(3.0*t));
    vec2 yz = turn(vec2(p.y,1.018-0.249*tall),0.121+0.118*altitude+0.013*sin(2.0*t));
    vec2 xz = turn(vec2(p.x,yz.y),-0.063*(travel-0.5)+0.039*sin(t)+0.113*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 reciprocal(vec3 d) {
    return (2.0*step(vec3(0.0),d)-vec3(1.0))/max(abs(d),vec3(0.000001));
}
vec4 slab(vec3 p, vec3 inv, vec3 dim) {
    vec3 a = -inv*p;
    vec3 b = abs(inv)*dim;
    vec3 lo = a-b;
    vec3 hi = a+b;
    float h = max(max(lo.x,lo.y),lo.z);
    if (h < 0.012 || h >= min(min(hi.x,hi.y),hi.z)) { return vec4(0.0,0.0,0.0,10000.0); }
    vec3 n = vec3(0.0,0.0,-sign(inv.z));
    if (h == lo.x) { n = vec3(-sign(inv.x),0.0,0.0); }
    if (h == lo.y) { n = vec3(0.0,-sign(inv.y),0.0); }
    return vec4(n,h);
}
float thread(vec3 eye, vec3 d, vec3 a, vec3 b, float r) {
    vec3 axis = b-a;
    vec3 rel = a-eye;
    vec3 skew = axis-d*dot(axis,d);
    float u = sat(-dot(rel,skew)/max(0.00001,dot(skew,skew)));
    vec3 c = rel+u*axis;
    float depth = dot(c,d);
    vec3 v = c-d*depth;
    float gap = r*r-dot(v,v);
    if (depth < r || gap < 0.0) { return 10000.0; }
    return depth-sqrt(gap);
}

vec3 air(vec3 base, vec3 p, float dist, float t) {
    float z = smoothstep(18.0,337.0,dist);
    float mist = fbm(p.xy*vec2(0.036,0.07)+vec2(0.834*sin(t)+0.002*p.z,0.446*cos(t)));
    float steam = sat(0.72*mist+0.631*sq(mist)+0.039);
    float fill = 1.0-smoothstep(0.0,75.0,p.y);
    float fog = (1.0-exp(-0.0041*dist))*(0.308+1.279*fill*steam)*(0.34+0.99*vapor);
    vec3 scatter = mix(vec3(0.013,0.093,0.191),vec3(0.169,0.463,0.656),fill*steam);
    return mix(base,scatter,min(0.917,fog)) + vec3(0.019,0.081,0.214)*z;
}
vec3 rooms(vec3 p, vec3 d, vec3 n, vec4 box, vec4 spec, int id, float dist, float t) {
    float u = p.x-box.x;
    float hw = box.z;
    if (abs(n.x) > 0.5) { u = p.z-box.y; hw = box.w; }
    float seed = float(id);
    vec2 uv = vec2(u,spec.x-p.y);
    float w = 2.617+spec.z*0.714;
    float strip = (u+hw)/w;
    vec2 grid = vec2(strip,uv.y/2.716);
    vec2 floorID = floor(grid)+vec2(39.0*seed,27.0*seed);
    vec2 f = fract(grid);
    float r = hashCell(floorID);
    float b = hashCell(floorID+vec2(17.0,11.0));
    float a = hashCell(floorID+vec2(61.0,4.0));
    float damp = noise2(uv*vec2(3.375,0.647));
    float leak = noise2(uv*vec2(13.37,0.791));
    float pit = noise2(uv*50.73);
    float grain = 0.13+0.83*damp*leak+0.617*pit;
    float farA = smoothstep(51.0,187.0,dist);
    vec3 wall = mix(vec3(0.009,0.011,0.017),vec3(0.037,0.033,0.042),spec.w);
    wall *= (0.061+0.93*grain)*(0.46+0.59*abs(n.x));
    float hwid = 0.277+0.049*spec.z;
    vec2 glass = abs(f-vec2(0.47,0.436))-vec2(hwid,0.211);
    float gap = max(glass.x,glass.y);
    float sill = bell((gap-0.021)*55.71);
    wall *= 0.211+0.75*smoothstep(0.008,0.217,gap);
    wall += vec3(0.014,0.023,0.044)*sill;
    float room = sat(0.228+0.177*spec.z+0.050*sin(seed+grid.x*2.26));
    float powered = step(r,room);
    if (id < 2) { powered = step(r,0.364); }
    float heat = 0.77+0.23*sin(2.0*t+19.47*r);
    vec3 light = mix(vec3(0.21,0.633,1.217),vec3(2.31,1.14,0.372),step(0.311,b));
    vec3 inside = light*powered*heat*(0.136+sq(a)*1.93)*(0.21+windows*1.271);
    float bars = smoothstep(0.018,0.047,abs(fract(f.x*5.0)-0.5));
    bars *= smoothstep(0.006,0.029,abs(f.y-0.319));
    float blind = 0.19+0.81*smoothstep(0.134,0.22,f.x+0.119*d.x+0.04*sin(b*91.0));
    float roomAO = 0.247+0.59*damp+0.14*leak;
    vec3 glassCol = (vec3(0.008,0.024,0.034)+inside*blind)*(0.63+0.571*roomAO)*mix(0.111+0.889*bars,0.88,farA);
    float aa = 0.003+0.11*farA;
    vec3 base = mix(wall,glassCol,1.0-smoothstep(-aa,aa,gap));
    base += inside*0.048*exp(-12.1*max(0.0,gap))*(0.26+damp);
    float sx = hw-u;
    vec3 tint = vec3(0.004,0.864,1.741);
    if (box.x < 0.0) { tint = vec3(1.553,0.004,0.244); }
    float nx = abs(sx-0.651);
    if (n.x > 0.5) { nx = abs(u+hw-3.11); }
    if (n.x < -0.5) { nx = abs(u+hw-2.23); }
    if (id < 2 || spec.z > 0.917) {
        float lamp = bell(nx/0.096)+0.39*bell((nx-0.19)/0.04);
        if (id == 1 && n.x < 0.0) { nx = abs(u+hw-5.11); lamp = bell(nx/0.117)+0.39*bell((nx-0.41)/0.055); }
        float live = 0.81+0.13*sin(3.0*t+0.71*uv.y);
        float glow = (0.64+4.9*neon)*lamp+neon*exp(-nx*1.741)*grain;
        float wireDepth = exp(-min(nx*0.571,7.0));
        base += tint*wireDepth*(0.061+0.414*sill+0.101*leak)*grain;
        base += tint*live*glow;
        base += tint*0.034*neon*grain;
    }
    if (id < 2) {
        float wetEdge = bell((abs(f.x-0.49)-0.37)*46.31);
        float dirt = noise2(uv*vec2(11.81,1.271));
        float bean = noise2(uv*vec2(27.81,21.271));
        base += (vec3(0.009,0.017,0.024)+tint*(0.123*wetEdge+0.039))*(0.177+1.471*dirt)*bean;
        base += vec3(0.27,0.063,0.009)*powered*exp(-5.311*abs(gap))*sq(grain);
    }
    if (id == 8) {
        float line = min(fract(grid.y/4.0),1.0-fract(grid.y/4.0));
        base += vec3(0.817,0.367,2.71)*(1.0-smoothstep(0.037,0.081,line))*neon*6.1;
    }
    if (dist < 108.0) {
        float ledge = bell((f.y-0.794)/0.019);
        float rails = 1.0-smoothstep(0.016,0.043,abs(fract(f.x*13.0)-0.5));
        rails *= step(0.601,f.y)*step(f.y,0.815);
        float shutter = max(rails,bell((f.y-0.607)/0.013));
        base = mix(base,vec3(0.009,0.012,0.021)+tint*(0.082*grain+0.19*exp(-nx)),shutter*0.92);
        base = mix(base,vec3(0.021,0.026,0.047)+tint*(0.084+0.47*exp(-nx))*grain,ledge);
        vec2 ac = (f-vec2(0.828,0.892))*vec2(1.21,1.0);
        if (abs(ac.x) < 0.116 && abs(ac.y) < 0.081 && b > 0.32) {
            float vent = 1.0-smoothstep(0.046,0.061,length(ac+vec2(0.033,0.0)));
            base = (vec3(0.054,0.068,0.093)+tint*0.081)*grain*(1.0-0.94*vent);
        }
        float conduit = 1.0-smoothstep(0.01,0.023,abs(f.x-0.946));
        base = mix(base,(vec3(0.041,0.053,0.076)+tint*0.046)*grain,conduit);
    }
    if (n.y > 0.5) {
        float boxes = step(0.619,noise2(p.xz*1.911));
        base = vec3(0.012,0.027,0.049)*grain+vec3(0.014,0.021,0.028)*boxes;
    }
    return base;
}
vec4 skyline(vec3 eye, vec3 d, float t) {
    vec3 inv = reciprocal(d);
    int slot = int(clamp(floor(192.0*d.x/d.z)+256.0,0.0,511.0));
    vec3 lens = vec3(0.0);
    float lensDist = 0.0;
    float best = 870.0;
    int id = -1;
    vec4 boxHit = vec4(0.0);
    vec4 towerData = vec4(0.0);
    vec3 norm = vec3(0.0);
    int kind = 0;
    for (int page = 0; page < 2; page++) {
        vec4 mask = texelFetch(sectorsTex,ivec2(slot,page),0);
        for (int k = 0; k < 4; k++) {
            uint bits = uint(mask[k]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                uint first = bits & (~bits+1u);
                int index = int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                int i = page*96+k*24+index;
                vec4 box = texelFetch(blocksTex,ivec2(0,i),0);
                if (box.y-box.w > best*d.z+eye.z+4.0) { continue; }
                vec4 info = texelFetch(blocksTex,ivec2(1,i),0);
                vec3 p = eye-vec3(box.x,info.x,box.y);
                float top = 6.09+11.66*info.z;
                if (i == 8) { top = 26.9; }
                vec2 glow = (p.xy+(-p.z/d.z)*d.xy-vec2(0.0,top))/max(1.0,-p.z);
                float beacon = bell(length(glow)*416.0)+0.073*bell(length(glow)*176.1);
                vec3 hot = vec3(1.239,0.013,0.077);
                if (i == 8) { hot = vec3(1.59,1.277,3.14); }
                if (beacon > 0.001) {
                    lens = hot*beacon*(0.14+0.81*sq(0.5+0.5*sin(3.0*t+39.61*info.y)));
                    lensDist = -p.z/d.z;
                }
                vec4 h = slab(p+vec3(0.0,172.0,0.0),inv,vec3(box.z,172.0,box.w));
                int m = 0;
                if (p.y+(box.y-eye.z)*d.y*inv.z > -abs(d.y*inv.z)*box.w) {
                    vec4 pent = slab(p-vec3(0.0,1.67,0.0),inv,vec3(0.506*box.z,1.72,0.594*box.w));
                    if (pent.a < h.a) { h = pent; m = 1; }
                    float width = 0.081+0.000831*box.y;
                    float ht = 3.75+5.83*info.z;
                    if (i == 8) { ht = 14.0; }
                    vec4 spire = slab(p-vec3(0.0,ht,0.0),inv,vec3(width,ht,width));
                    if (spire.a < h.a) { h = spire; m = 2; }
                }
                if (h.a < best) {
                    best = h.a;
                    id = i;
                    boxHit = box;
                    towerData = info;
                    norm = h.xyz;
                    kind = m;
                }
            }
        }
    }
    if (id < 0) {
        vec2 q = d.xy/d.z;
        float clouds = fbm(q*vec2(6.61,11.72)+vec2(sin(t),cos(t))*0.349);
        return vec4(mix(vec3(0.007,0.039,0.073),vec3(0.047,0.321,0.621),sat(0.596+clouds*0.571-1.881*q.y))+lens,870.0);
    }
    vec3 pos = eye+best*d;
    vec3 col = rooms(pos,d,norm,boxHit,towerData,id,best,t);
    if (kind == 1) { col *= 0.347; }
    if (kind == 2) {
        float height = 7.5+11.66*towerData.z;
        if (id == 8) { height = 28.0; }
        float beacon = smoothstep(height-2.69,height-1.08,pos.y-towerData.x);
        float blink = 0.48+0.52*sq(0.5+0.5*sin(3.0*t+39.61*towerData.y));
        col = vec3(0.013,0.017,0.027)+vec3(8.524,0.071,0.102)*blink*beacon;
    }
    return vec4(air(col,pos,best,t)+lens*(1.0-smoothstep(1.0,4.0,lensDist-best)),best);
}

// Intersect projecting service decks in the two nearest towers' facade frames.
// The front and flank share the same space, so rails stand proud of windows.
vec4 serviceDecks(vec3 eye, vec3 ray, vec4 behind, float t) {
    vec4 hit = behind;
    for (int i = 0; i < 3; i++) {
        vec4 box = texelFetch(blocksTex,ivec2(0,i),0);
        vec4 info = texelFetch(blocksTex,ivec2(1,i),0);
        if (ray.x*box.x <= 0.0) { continue; }
        float side = sign(box.x);
        float w = 2.617+info.z*0.714;
        for (int face = 0; face < 2; face++) {
            vec3 o = vec3(eye.x-box.x+box.z,eye.y-info.x,box.y-box.w-eye.z);
            vec3 d = vec3(ray.x,ray.y,-ray.z);
            float spanX = 2.0*box.z;
            if (face > 0) {
                o = vec3(eye.z-box.y+box.w,eye.y-info.x,side*(box.x-eye.x)-box.z);
                d = vec3(ray.z,ray.y,-side*ray.x);
                spanX = 2.0*box.w;
            }
            if (d.z >= -0.141) { continue; }
            float wallT = -o.z/d.z;
            float frontT = (0.881-o.z)/d.z;
            if (frontT >= hit.a) { continue; }
            vec3 inv = reciprocal(d);
            vec3 front = o+frontT*d;
            vec3 rear = o+wallT*d;
            if (min(front.x,rear.x) > spanX || max(front.x,rear.x) < 0.0) { continue; }
            float row = floor(-front.y/2.716);
            float unit = floor(front.x/w);
            vec3 tint = vec3(0.029,0.379,0.701);
            if (side < 0.0) { tint = vec3(1.113,0.007,0.194); }
            for (int a = 0; a < 3; a++) {
                float column = unit+float(a)-1.0;
                float x = (column+0.481)*w;
                if (x > spanX-0.21 || x < 0.0) { continue; }
                for (int k = -1; k < 2; k++) {
                    float floorNum = row+float(k);
                    float y = -(floorNum+0.791)*2.716;
                    vec2 cell = vec2(column+39.0*float(i),floorNum+27.0*float(i));
                    float coin = hashCell(cell+vec2(36.0,44.0));
                    vec3 local = o-vec3(x,y,0.0);
                    if (coin < 0.321) {
                        vec4 h = slab(local-vec3(0.491,-0.24,0.231),inv,vec3(0.58,0.343,0.241));
                        if (h.a < hit.a) {
                            vec3 pp = local+d*h.a;
                            vec2 vent = pp.xy-vec2(0.36,-0.227);
                            float r = length(vent);
                            float cover = 0.31+0.43*noise2(pp.xy*11.71);
                            if (r < 0.271 && h.z > 0.0) { cover = 0.14+0.31*sq(sin(119.3*r)); }
                            vec3 col = (vec3(0.059,0.068,0.073)+0.11*tint)*cover*(1.0+0.69*h.y);
                            hit = vec4(col,h.a);
                        }
                        continue;
                    }
                    vec4 plate = slab(local-vec3(0.0,0.0,0.43),inv,vec3(0.462*w,0.069,0.442));
                    float z = plate.a;
                    vec4 lip = slab(local-vec3(0.0,0.961,0.797),inv,vec3(0.461*w,0.027,0.029));
                    z = min(z,lip.a);
                    float z1 = (0.797-o.z)/d.z;
                    vec3 lattice = local+d*z1;
                    if (lattice.y > 0.0 && lattice.y < 0.961 && abs(lattice.x) < 0.461*w) {
                        float rib = abs(fract(lattice.x*5.44)-0.5);
                        if (rib < 0.085 || abs(lattice.y-0.327) < 0.013) { z = min(z,z1); }
                    }
                    float post = 0.45*w*sign(lattice.x);
                    vec4 postHit = slab(local-vec3(post,0.487,0.791),inv,vec3(0.022,0.518,0.025));
                    z = min(z,postHit.a);
                    if (z < hit.a) {
                        vec3 p = local+z*d;
                        float wet = noise2(p.xy*43.712);
                        float grime = noise2(p.xz*5.76);
                        float inside = step(hashCell(cell),0.364);
                        float rim = bell((p.y-0.054)*91.6)+bell((p.y-0.968)*112.3);
                        vec3 color = vec3(0.009,0.012,0.021)*(0.157+1.13*grime);
                        color += vec3(0.207,0.075,0.009)*inside*rim;
                        color += tint*wet*(0.011+0.078*grime+0.309*rim);
                        hit = vec4(color,z);
                    }
                }
            }
        }
    }
    return hit;
}

float highwayX(float z) {
    return 0.093*z+0.071*z*sin(z*0.048-4.38)+0.028*z*sin(z*0.025+1.38);
}
vec4 viaduct(vec3 eye, vec3 d, vec4 back, float t) {
    if (d.y > -0.044 || abs(d.x) > 0.519) { return back; }
    float dist = (-34.5-eye.y)/d.y;
    if (dist*d.z > 351.0) { return back; }
    vec3 p = eye+d*dist;
    float x = p.x-highwayX(p.z);
    vec3 base = vec3(0.0);
    if (abs(x) > 6.26 || dist > back.a) {
        float z = floor((p.z-2.0)/17.0)*17.0+2.0;
        vec3 inv = reciprocal(d);
        float best = back.a;
        for (int j = 1; j < 8; j++) {
            float sampleDist = (-34.5-0.236*float(j)-eye.y)/d.y;
            vec3 testPt = eye+d*sampleDist;
            if (sampleDist < best && abs(testPt.x-highwayX(testPt.z)) < 6.26) { best = sampleDist; }
        }
        float beamLight = 0.0;
        for (int j = 0; j < 21; j++) {
            if (z > 341.0 || z-1.56 > eye.z+best*d.z) { break; }
            vec4 h = slab(eye-vec3(highwayX(z),-99.0,z),inv,vec3(1.421,64.5,1.521));
            vec4 beam = slab(eye-vec3(highwayX(z),-36.27,z),inv,vec3(5.761,1.317,1.224));
            if (beam.a < h.a) { h = beam; }
            if (h.a < best) {
                best = h.a;
                beamLight = h.x*0.48+0.523;
            }
            z += 17.0;
        }
        if (best == back.a) { return back; }
        return vec4(air(vec3(0.018,0.018,0.031)+beamLight*vec3(0.157,0.048,0.036),eye+best*d,best,t),best);
    }
    float lane = abs(x);
    float edge = bell((lane-5.87)*5.7);
    float divider = bell(x*3.3);
    float wet = noise2(p.xz*vec2(1.711,0.121));
    base = vec3(0.013,0.021,0.032)+vec3(0.047,0.062,0.081)*(wet+edge+divider);
    float tick = bell((fract(p.z/9.0)-0.5)*11.0);
    base += vec3(1.64,0.561,0.216)*edge*(0.417+26.7*tick);
    for (int i = 0; i < 4; i++) {
        float f = float(i);
        float speed = 3.0+f;
        float id = -sign(x)*(speed+1.0);
        float c = 0.849+1.331*f;
        float v = p.z/(11.72+f*1.91)+id*fract(time)+3.44*f;
        float n = 0.33+0.476*sin(v*6.2831853)+0.16*cos(12.56637*v);
        n *= 0.57+0.49*sin(4.17*f+3.0*t+0.133*p.z);
        float q = abs(lane-c-0.177*sin(0.43*p.z+f*2.51+2.0*t));
        float core = bell((q-0.296)*7.81);
        float glow = bell(q*1.131);
        vec3 light = vec3(9.31,0.031,0.096);
        if (x < 0.0) { light = vec3(4.816,2.816,1.36); }
        float tail = 0.086+0.414*sat(n)+2.13*bell((fract(v)-0.58)*14.2);
        base += light*tail*(core+0.217*glow*(0.333+wet))*traffic;
    }
    return vec4(air(base,p,dist,t),dist);
}

float hang(float z) { return 7.11-0.202*z+0.000291*z*z; }
float span(float z) { return 5.371-0.051*z; }
float tramZ(float i) {
    float shift = 0.06640625+i/3.0-fract(time);
    if (shift < 0.0) { shift += 1.0; }
    return -5.0+252.0*shift;
}
vec4 wire(vec3 eye, vec3 d, vec4 behind) {
    vec4 hit = behind;
    for (int j = 0; j < 3; j++) {
        float h = float(j)*0.157;
        float slope = d.x+0.051*d.z;
        if (slope <= 0.016) { continue; }
        float dist = (span(eye.z)-eye.x+h)/slope;
        if (dist > hit.a || dist < 1.0) { continue; }
        vec3 p = eye+d*dist;
        if (p.z > 247.0) { continue; }
        float delta = p.y-hang(p.z)+0.079*float(j);
        float slide = d.y+(0.202-0.000582*p.z)*d.z;
        float width = abs(delta)*slope/length(vec2(slope,slide));
        float pixel = 0.83*dist/resolution.y;
        float alpha = (1.0-smoothstep(0.026-pixel,0.026+pixel,width))*(1.0-smoothstep(124.0,216.0,p.z));
        vec3 steel = vec3(0.004,0.011,0.018)+vec3(0.043,0.13,0.201)*smoothstep(0.009,0.021,delta);
        hit = vec4(mix(hit.rgb,steel,alpha),mix(hit.a,dist,step(0.611,alpha)));
    }
    return hit;
}
vec4 tram(vec3 eye, vec3 d, vec4 back, float t) {
    vec4 result = back;
    if (d.x < -0.272) { return result; }
    vec3 inv = reciprocal(d);
    for (int i = 0; i < 3; i++) {
        float z = tramZ(float(i));
        vec3 pivot = vec3(span(z)+0.144,hang(z)-0.081,z);
        vec3 body = pivot+vec3(0.123*sin(3.0*t+0.024*z),-3.463,0.0);
        vec3 o = eye-body;
        float ahead = max(0.0,-o.z/d.z);
        vec3 closest = o+d*ahead;
        if (abs(closest.x) > 1.86+abs(d.x/d.z)*2.49 || abs(closest.y-0.873) > 3.077+abs(d.y/d.z)*2.49) { continue; }
        float turnA = -0.061+0.042*sin(2.0*t+z*0.021);
        vec2 dir = turn(d.xz,turnA);
        vec2 pos = turn(o.xz,turnA);
        vec3 localRay = vec3(dir.x,d.y,dir.y);
        vec3 localEye = vec3(pos.x,o.y,pos.y);
        vec4 h = slab(localEye,reciprocal(localRay),vec3(1.143,1.169,1.861));
        float dist = h.a;
        vec3 col = vec3(0.0);
        if (dist < result.a) {
            vec3 p = localEye+localRay*dist;
            vec3 n = h.xyz;
            float x = p.x;
            float hw = 1.143;
            float cells = 4.0;
            if (abs(n.x) > 0.5) { x = p.z; hw = 1.861; cells = 7.0; }
            float u = (x/hw+1.0)*0.5;
            float y = p.y;
            float pane = fract(cells*u);
            float run = noise2(vec2(x*71.71,6.77*y));
            float bead = noise2(vec2(x*117.11,y*77.36));
            float speck = 0.37*run+0.63*bead;
            float wet = pow(speck,6.0)*rain;
            float edge = bell(29.37*(hw-abs(x)));
            vec3 trim = mix(vec3(0.491,0.047,0.197),vec3(0.067,0.527,0.947),u);
            if (n.x != 0.0) { trim = vec3(0.494,0.042,0.201); }
            col = vec3(0.481,0.007,0.019)*(0.291+0.917*sq(speck))*(0.37+0.73*abs(n.z));
            float seam = smoothstep(0.396,0.463,abs(pane-0.5));
            if (y > -0.256 && y < 0.873) {
                float curtain = noise2(vec2(1.77*x-0.61*localRay.x,0.129*y));
                float pillar = bell(45.0*(fract(u*11.0+0.34*localRay.x)-0.51));
                vec3 inside = vec3(2.81,1.461,0.337)*(0.029+0.608*sq(curtain)+0.27*y*y)*(0.41+windows);
                inside += vec3(5.8,3.37,1.059)*bell((y-0.753)*39.0);
                col = inside*(1.0-0.92*pillar)*(0.637+0.69*speck);
                seam = max(seam,bell(43.0*(y-0.621)));
                col += trim*wet;
            }
            float band = min(abs(y+0.263),abs(y-0.879));
            seam = max(seam,1.0-smoothstep(0.017,0.041,band));
            seam = max(seam,step(0.91,abs(y)));
            seam = max(seam,abs(n.y));
            float frame = bell((abs(y)-1.049)*37.0)+bell((abs(x)-hw+0.051)*41.0);
            float bolt = bell((abs(pane-0.5)-0.421)*57.0)*bell((fract(y*4.0)-0.5)*9.3);
            vec3 metal = vec3(0.011,0.018,0.023)+trim*(0.123*edge+0.71*wet+0.037*speck);
            col = mix(col,metal,seam);
            col += (vec3(0.076,0.17,0.24)+trim*0.19)*frame*(0.614+0.861*run)+trim*bolt;
            col *= 0.31+0.69*smoothstep(-1.21,-0.44,y);
            col += vec3(0.81,0.013,0.004)*bell((y+0.731)*3.88)*sq(run)*abs(n.z);
            col += vec3(0.241,0.917,1.481)*bell((y-1.142)*81.0)*(0.31+0.53*run);
            col += trim*(0.421*bell((band-0.038)*97.1)+0.17*seam*bell((pane-0.907)*71.1)+0.63*edge+wet);
            vec2 tc = vec2(abs(x)-hw+0.213,y+1.018);
            float tail = max(abs(tc.x)-0.134,abs(tc.y)-0.045);
            col += vec3(19.41,0.046,0.062)*(1.0-smoothstep(-0.021,0.017,tail)+0.11*exp(-11.3*length(tc)));
        }
        float support = 10000.0;
        if (closest.y > -1.431) {
            vec3 beam = pivot+vec3(0.0,0.071,0.0);
            for (int j = 0; j < 2; j++) {
                float side = float(j)*2.0-1.0;
                vec3 top = beam+vec3(0.0,-0.15*side,0.738*side);
                vec3 base = body+vec3(0.0,1.061,1.251*side);
                support = min(support,thread(eye,d,top,base,0.074));
                support = min(support,thread(eye,d,top,base+vec3(0.534*side,0.0,0.0),0.051));
                support = min(support,thread(eye,d,base+vec3(0.534*side,0.0,0.0),base+vec3(-0.519*side,0.0,0.0),0.052));
                for (int k = 0; k < 6; k++) {
                    float stepY = float(k)*0.139;
                    vec3 start = mix(base,top,stepY);
                    support = min(support,thread(eye,d,start,start+vec3(0.534*(1.0-stepY)*side,0.0,0.0),0.021));
                }
                support = min(support,thread(eye,d,top,top+vec3(0.0,-0.61,-0.726*side),0.049));
                support = min(support,thread(eye,d,beam,top,0.137));
                support = min(support,thread(eye,d,top,top+vec3(0.049,0.0,0.0),0.198));
            }
            vec4 roof = slab(eye-body-vec3(0.0,1.217,0.0),inv,vec3(0.52,0.093,1.49));
            support = min(support,roof.a);
        }
        if (support < dist) {
            dist = support;
            vec3 pp = eye+d*dist-pivot;
            col = vec3(0.004,0.012,0.026)+vec3(0.093,0.061,0.027)*pow(noise2(pp.xy*18.0),2.0)+vec3(0.011,0.027,0.057)*sq(sin(31.7*pp.y));
        }
        if (dist < result.a) {
            vec3 c = mix(air(col,eye+d*dist,dist,t),back.rgb,smoothstep(186.0,246.0,z));
            result = vec4(c,dist);
        }
    }
    return result;
}

float ledge(float x) { return 4.473-0.1391*x; }
vec3 glints(vec2 p, float t) {
    vec2 uv = p*2.113;
    vec2 cell = floor(uv);
    float start = hashCell(cell);
    vec2 rel = fract(uv)-vec2(0.5)-0.473*(vec2(start,hashCell(cell+vec2(3.1,1.0)))-vec2(0.5));
    float age = fract(3.0*fract(time)+start);
    float r = length(rel);
    float dr = r-0.302*age;
    float ring = sin(128.9*dr)*bell(dr*11.7)*sin(3.14159*age);
    float drop = bell(19.71*r)*bell(15.3*(age-0.154));
    return vec3(ring*rel/max(0.0001,r),drop);
}
vec3 rooftop(vec3 p, vec3 d, float t, float kind) {
    vec2 q = vec2(p.x,p.z+0.1391*p.x);
    vec3 splash = glints(q,t)*rain;
    float low = noise2(q*2.43);
    float pebble = noise2(q*25.7);
    float pore = noise2(q*171.1);
    float bead = pow(pore,5.0);
    float water = smoothstep(0.121,0.409,low+0.413*rain-0.189);
    vec2 micro = vec2(pebble-0.541,pore-0.534);
    vec2 bump = (micro*0.163+0.057*(vec2(low)-vec2(0.511)))*(1.0-0.741*water)+splash.xy*0.372;
    float joint = min(abs(fract(p.x*1.134)-0.5),abs(fract(q.y*1.79)-0.5));
    float line = 1.0-smoothstep(0.003,0.011,joint);
    float edge = bell(152.0*(joint-0.015));
    float seam = 0.761*line;
    bump.x += 0.22*edge;
    vec3 n = normalize(vec3(bump.x,1.0,bump.y));
    vec3 reflected = reflect(d,n);
    float rx = reflected.x/max(reflected.z,0.01);
    float cyan = bell((rx-0.184)*9.163)+0.672*bell((rx-0.76)*13.37);
    float red = 0.217*bell((rx-0.471-0.117*sin(t))*11.2);
    float gold = 0.0;
    for (int i = 0; i < 3; i++) {
        float z = tramZ(float(i));
        if (z < 5.0 || z > 71.0) { continue; }
        float scale = smoothstep(5.0,8.71,z)*(1.0-smoothstep(19.0,71.0,z));
        float closer = (span(z)-p.x)/max(z-p.z-1.4,0.3);
        float size = 0.037+0.54/z;
        red += scale*bell((abs(rx-closer)-0.973/z)/size);
        gold += scale*bell((rx-closer)/(size*1.461));
    }
    float rose = bell((rx+0.289)*5.3);
    vec3 panel = vec3(0.014,0.069,0.119)*(0.48+low+0.53*pore);
    panel += vec3(0.031,1.712,2.511)*cyan;
    panel += vec3(2.174,0.032,0.129)*red;
    panel += vec3(1.571,0.621,0.051)*gold*sq(pebble);
    panel += vec3(1.327,0.006,0.39)*rose;
    float streak = noise2(q*vec2(79.8,8.95)+splash.xy);
    vec3 base = vec3(0.022,0.036,0.051)*(0.331+low)*(0.369+pebble)*pore;
    base += vec3(0.141,0.076,0.026)*sq(low)*pebble;
    base += panel*(0.017+sq(streak)*0.132+water*(0.083+0.137*neon))*(0.15+0.81*rain);
    base += (vec3(0.073,0.134,0.143)+panel)*(0.141*bead+0.27*edge+1.73*splash.z);
    base *= (1.0-seam)*(0.79+0.52*pore);
    if (kind == 1.0) { return base*(0.463+1.24*pore); }
    base += vec3(0.037,0.331,0.571)*max(0.0,splash.y-splash.x)*water;
    vec2 drain = abs(q-vec2(1.931,3.617));
    if (drain.x < 0.361 && drain.y < 0.173) {
        float bars = smoothstep(0.263,0.412,abs(fract(q.x*15.0)-0.5));
        if (drain.x > 0.336 || drain.y > 0.147) { bars = 1.0; }
        base *= 0.007+0.426*bars;
    }
    return base;
}
vec4 platform(vec3 eye, vec3 d, float t) {
    if (d.y > -0.051) { return vec4(0.0,0.0,0.0,1000.0); }
    float wall = (ledge(eye.x)-eye.z)/(d.z+d.x*0.1391);
    vec3 p = eye+wall*d;
    if (p.y > 0.341+0.231*abs(d.y)/(d.z+d.x*0.1391)) { return vec4(0.0,0.0,0.0,1000.0); }
    if (p.y <= 0.0) {
        float dist = -eye.y/d.y;
        return vec4(rooftop(eye+dist*d,d,t,0.0),dist);
    }
    float y = p.y;
    y += 0.023*cos(7.285*p.x+0.01)+0.007*cos(13.971*p.x);
    float pipe = abs(fract((y-0.011)*14.61)-0.5);
    float holder = step(0.471,abs(fract(p.x*1.16)-0.5));
    float wire = (1.0-smoothstep(0.301,0.389,pipe))*step(y,0.197);
    float wet = noise2(p.xy*vec2(163.1,33.75));
    float shine = bell((pipe-0.204)*16.0)*wire+0.36*holder+0.41*wet;
    vec3 base = vec3(0.031,0.054,0.071)*wet*(1.0-0.94*wire);
    base += vec3(0.092,0.341,0.316)*sq(shine)*wet;
    float dx = fract(p.x*1.16)-0.5;
    base *= 0.18+0.77*smoothstep(-0.05,0.29,y);
    base += vec3(0.014,0.107,0.17)*bell((pipe-0.244)*21.1)*wire*(0.17+wet);
    if (abs(dx) > 0.47) {
        float glint = bell((abs(dx)-0.482)*261.2);
        base = vec3(0.093,0.153,0.211)*wet*(0.147+0.64*y+glint);
    }
    float depth = (0.341-eye.y)/d.y;
    vec3 q = eye+depth*d;
    if (q.z-ledge(q.x) >= 0.0) { return vec4(rooftop(q,d,t,1.0),depth); }
    return vec4(base,wall);
}

vec4 exhaust(vec3 eye, vec3 d, vec4 back, float t) {
    if (d.x > 0.33) { return back; }
    vec4 hit = back;
    vec3 center = vec3(-3.014,1.097,2.171);
    vec3 n = normalize(vec3(0.261,0.936,-0.414));
    vec3 u = normalize(cross(vec3(0.0,1.0,0.0),n));
    vec3 v = cross(n,u);
    vec3 p = eye-center;
    float dp = dot(p,n);
    float ds = dot(d,n);
    if (ds > -0.0001) { return hit; }
    float z = -dp/ds;
    vec3 local = p+z*d;
    vec2 q = vec2(dot(local,u),dot(local,v));
    float r = length(q);
    if (r < 1.109 && z > 0.0 && z < hit.a) {
        float theta = atan(q.y,q.x+0.000001);
        float dirt = noise2(q*62.18);
        float fleck = noise2(q*212.7);
        float rainDrop = smoothstep(0.73,0.964,fleck)*rain;
        vec3 tint = mix(vec3(0.175,0.591,1.027),vec3(1.913,0.011,0.391),smoothstep(-1.09,0.261,q.x+0.33*q.y));
        vec3 rim = tint*(0.053+dirt*0.096+0.728*rainDrop);
        vec3 steel = vec3(0.024,0.028,0.039)*(dirt+fleck)+rim;
        float bolt = abs(fract(4.7746483*theta)-0.5);
        if (abs(r-1.061) < 0.024 && bolt < 0.098) { steel *= 0.083+sq(bolt*9.0); }
        steel += tint*(0.17+0.331*dirt)*(bell((r-1.007)*187.1)+bell((r-1.098)*271.0));
        if (r < 0.986) {
            float dist = (-0.104-dp)/ds;
            vec3 a = p+dist*d;
            vec2 rotor = vec2(dot(a,u),dot(a,v));
            float rr = length(rotor);
            float phi = atan(rotor.y,rotor.x+0.000001);
            float w = fract(1.1140846*phi+9.0*fract(time)-0.419*rr);
            float vane = smoothstep(0.013,0.056,w)*(1.0-smoothstep(0.667,0.771,w));
            float spec = bell((w-0.292+0.18*cos(phi*2.0))*5.7);
            float light = 0.083+0.91*sq(cos(2.0*phi+0.414));
            vec3 blade = vec3(1.33,0.002,0.243)*neon*light*(0.034+vane*(0.101+2.46*spec));
            blade *= 0.209+0.53*fleck+0.716*dirt;
            blade += vec3(2.317,0.733,1.047)*vane*spec*sq(sq(light))*0.227;
            if (rr > 0.961) { blade = rim*0.394; }
            float circle = abs(fract(13.41*r)-0.5)/13.41;
            float spoke = r*abs(sin(6.0*theta))/6.0;
            float cage = min(circle,spoke-0.004);
            float wire = 1.0-smoothstep(0.003,0.0069,cage);
            vec3 rod = vec3(0.016,0.021,0.027)+rim*(0.091+1.019*rainDrop+0.251*bell((cage-0.003)*741.0));
            steel = mix(blade,rod,wire);
            if (r < 0.132) { steel = rod+rim*(0.193+bell((r-0.11)*177.0)); }
        }
        hit = vec4(steel,z);
    }
    vec3 radial = p-n*dp;
    vec3 secant = d-n*ds;
    float len = max(0.0001,dot(secant,secant));
    float foot = -dot(radial,secant)/len;
    vec3 nearest = radial+foot*secant;
    float gap = sq(1.109)-dot(nearest,nearest);
    if (gap > 0.0) {
        float depth = foot-sqrt(gap/len);
        float h = dp+depth*ds;
        if (h < 0.0 && depth > 0.0 && depth < hit.a) {
            vec3 m = normalize(radial+depth*secant);
            float bead = noise2((eye+d*depth).xy*113.7);
            float rib = bell((fract(h*6.17)-0.21)*17.43);
            vec3 steel = vec3(0.021,0.047,0.079)*(0.166+0.86*bead);
            steel += vec3(1.29,0.031,0.181)*pow(sat(m.x),8.0)*sq(bead);
            hit = vec4(steel*(0.537+1.146*rib),depth);
        }
    }
    for (int i = 0; i < 4; i++) {
        float j = float(i);
        float radius = 0.113-0.03*j;
        vec3 start = vec3(-1.281+0.237*j,0.184-0.021*j,0.841);
        vec3 end = vec3(start.x,start.y,2.93+0.146*j);
        float depth = min(thread(eye,d,start,end,radius),thread(eye,d,end,end-vec3(1.991,0.0,0.0),radius));
        if (depth < hit.a) {
            vec3 point = eye+depth*d;
            float wave = (point.x-start.x)/radius;
            if (point.x < end.x-radius) { wave = (point.z-end.z)/radius; }
            float h = point.z;
            if (point.x < end.x-radius) { h = point.x; }
            float groove = abs(fract(h*1.396)-0.5);
            float band = 0.13+0.63*smoothstep(0.081,0.126,groove)+bell((groove-0.041)*113.0);
            wave += 0.067*(noise2(point.xz*141.41)-0.5);
            vec3 shine = vec3(1.741,0.031,0.283)*bell((wave+0.571)*9.381)+vec3(0.039,0.561,0.971)*bell((wave-0.411)*7.14);
            hit = vec4((vec3(0.012,0.026,0.039)+shine*neon+0.34*vec3(pow(noise2(point.xz*153.1),4.0)))*band,depth);
        }
    }
    return hit;
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float t = tau();
    vec4 hit = platform(eye,ray,t);
    if (hit.a > 991.0) {
        hit = skyline(eye,ray,t);
        hit = viaduct(eye,ray,hit,t);
        hit = serviceDecks(eye,ray,hit,t);
        hit = wire(eye,ray,hit);
        hit = tram(eye,ray,hit,t);
    }
    hit = exhaust(eye,ray,hit,t);
    if (ray.x < -0.137) {
        vec2 pos = eye.xy+ray.xy*((2.01-eye.z)/ray.z);
        vec2 q = pos-vec2(-2.497,0.99);
        float smoke = smoothstep(0.07,0.56,q.y)*(1.0-smoothstep(1.07,2.76,q.y))*bell(1.83*(q.x+0.18*q.y));
        if (smoke > 0.001) {
            vec2 scroll = vec2(0.16*cos(t),0.83*sin(t));
            float w = fbm(q*1.77+scroll);
            float mist = fbm(q*4.17+vec2(2.31*w)+scroll);
            float fade = smoothstep(1.571,3.85,hit.a);
            hit = vec4(hit.rgb+vec3(2.137,0.123,0.571)*sq(mist)*smoke*vapor*fade,hit.a);
        }
    }
    return hit;
}

void main() { fragColor = draw(v_texCoord); }

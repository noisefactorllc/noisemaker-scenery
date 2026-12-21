#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float canopy;
uniform float sunbeams;
uniform float leaves;
uniform float mist;
uniform float warmth;
uniform highp sampler2D rootTex;
uniform highp sampler2D laneTex;
uniform highp sampler2D branchTex;
uniform highp sampler2D listTex;
uniform highp sampler2D floorTex;
uniform highp sampler2D patchTex;
uniform highp sampler2D sunTex;
uniform highp sampler2D budTex;
in vec2 v_texCoord;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 32.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    uint h = (uint(int(floor(p.x*71.0+4.0)))*1597334677u) ^ (uint(int(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return float(h^(h>>16u))*2.32830643654e-10;
}

float trail(float z) {
    float a = z*TAU/PERIOD_Z;
    return 1.66*sin(a-0.16)-0.691*cos(2.0*a+0.62)+0.236*cos(3.0*a+0.74);
}
vec3 walker() {
    float z = PERIOD_Z*fract(travel);
    float t = TAU*fract(time);
    float x = trail(z)+1.18*(drift-0.5)+0.045*sin(2.0*t);
    return vec3(x,1.371+0.051*cos(3.0*t)+0.67*(altitude-0.5),z);
}
float mappedNoise(vec2 p, float period) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f*f*(vec2(3.0)-2.0*f);
    float y0 = wrapMod(i.y,period);
    float y1 = wrapMod(i.y+1.0,period);
    return mix(mix(hash21(vec2(i.x,y0)),hash21(vec2(i.x+1.0,y0)),u.x),
               mix(hash21(vec2(i.x,y1)),hash21(vec2(i.x+1.0,y1)),u.x),u.y);
}

vec4 till(vec2 p) {
    vec2 q = vec2(clamp(p.x/0.046875+319.5,0.0,638.999),clamp(wrapMod(p.y*32.0-0.5,1024.0),0.0,1023.9999));
    ivec2 i = ivec2(q);
    ivec2 j = ivec2(i.x,(i.y+1)%1024);
    vec2 f = fract(q);
    return mix(mix(texelFetch(floorTex,i,0),texelFetch(floorTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(floorTex,j,0),texelFetch(floorTex,j+ivec2(1,0),0),f.x),f.y);
}

float heightAt(vec2 p) {
    vec2 q = vec2(clamp(p.x/0.046875+319.5,0.0,638.999),clamp(wrapMod(p.y*32.0-0.5,1024.0),0.0,1023.9999));
    vec2 f = fract(q);
    vec4 h = texelFetch(patchTex,ivec2(q),0);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

float trailHit(vec3 eye, vec3 ray) {
    float d = 0.15;
    float prev = 0.0;
    for (int j = 0; j<392; j++) {
        vec3 p = eye+d*ray;
        if (d>=35.5 || p.y>4.35) { break; }
        float gap = p.y-heightAt(p.xz);
        if (gap<=0.0) {
            for (int k = 0; k<6; k++) {
                float test = (d+prev)*0.5;
                vec3 u = eye+test*ray;
                if (u.y<heightAt(u.xz)) { d = test; } else { prev = test; }
            }
            return d;
        }
        prev = d;
        d += max((gap-0.017)*0.375,0.0105+0.0017*d);
    }
    return 35.5;
}

vec2 solar(vec3 p) {
    vec2 q = vec2(22.0*(p.z-0.79*p.x),16.0*(p.y-0.48*p.x+7.0));
    return vec2(clamp(wrapMod(q.x,704.0),0.0,703.9999),clamp(q.y,0.0,303.999));
}
float beam(vec3 p) {
    vec2 data = texelFetch(sunTex,ivec2(solar(p)),0).xy;
    return data.y*mix(0.032,1.0,smoothstep(-0.15,0.09,p.x+0.19-data.x));
}
float insolation(vec3 p) {
    vec2 e = vec2(0.031,0.0);
    float sun = 0.28*beam(p);
    sun += 0.18*(beam(p+e.yxy)+beam(p-e.yxy)+beam(p+e.yyx)+beam(p-e.yyx));
    return sun*(0.41+1.02*sunbeams);
}
float buds(vec2 q, float period, float anchor) {
    vec2 f = fract(q);
    vec2 u = f*f*(vec2(3.0)-2.0*f);
    float x = floor(q.x)+160.0-anchor;
    float y = wrapMod(floor(q.y),period);
    if (x<0.0 || x>=320.0) { return mappedNoise(q,period); }
    vec4 values = texelFetch(budTex,ivec2(int(x),int(y)),0);
    if (y==95.0 && period==96.0) { values = vec4(values.xy,texelFetch(budTex,ivec2(int(x),0),0).xy); }
    return mix(mix(values.x,values.y,u.x),mix(values.z,values.w,u.x),u.y);
}
bool bearing(int id) {
    int s = id%64;
    if (s<32) { return s==3 || (s>=8 && (s-8)%3>0); }
    return s%8>=3;
}
float extent(int id) {
    if (id%64>=32) { return 1.19; }
    return 0.785;
}

float mineralAt(vec3 p, float cycles) {
    vec3 v = p*(cycles*64.0/PERIOD_Z);
    float y = floor(v.y);
    float f = fract(v.y);
    vec2 q = vec2(v.x+113.0*y,v.z);
    return mix(mappedNoise(q,cycles*64.0),mappedNoise(q+vec2(113.0,0.0),cycles*64.0),f*f*(3.0-2.0*f));
}

vec4 crownHit(vec3 eye, vec3 d, vec3 top, int id, float limit) {
    vec3 scale = vec3(1.0,1.81,1.0)/extent(id);
    vec3 u = d*scale;
    vec3 v = (eye-top)*scale;
    float A = dot(u,u);
    float B = dot(v,u);
    float C = dot(v,v)-0.969;
    float disc = B*B-A*C;
    if (disc<=0.0) { return vec4(0.0,0.0,0.0,limit); }
    float nearT = (-B-sqrt(disc))/A;
    if (nearT>limit) { return vec4(0.0,0.0,0.0,limit); }
    float farT = (-B+sqrt(disc))/A;
    float wind = 0.27*sin(0.8*top.x+fract(time)*TAU+top.z*TAU/8.0);
    for (int i = 0; i<2; i++) {
        float dist = mix(nearT,farT,0.24+0.52*float(i));
        if (dist>limit) { break; }
        if (dist<0.03) { continue; }
        vec3 p = eye+d*dist;
        vec3 rel = v+u*dist;
        float span = dot(rel,rel);
        vec2 q = vec2(3.74*p.x-4.62*p.y,p.z*3.0+4.62*p.y);
        float a = buds(q,96.0,floor(eye.x));
        float b = buds(vec2(8.71*p.x+wind,9.0*p.z+6.71*p.y+a),288.0,floor(eye.x));
        float leaf = mineralAt(p+vec3(0.071*wind,0.012*b,0.0),13.0);
        float density = a*0.32+b*0.17+leaf*0.51;
        if (density<0.557+0.311*span-0.123*canopy) { continue; }
        // A vector of length above two carries leaf radiance parameters.
        return vec4(2.0+leaf,b,rel.y+0.4*a,dist);
    }
    return vec4(0.0,0.0,0.0,limit);
}

// Intersect a tapered circular frustum and close each end with a sphere.
// Keep the normal in world coordinates for grazing and wet-bark highlights.
vec4 limbHit(vec3 eye, vec3 ray, vec4 a, vec4 b, float clipDepth, float limit) {
    vec3 axis = b.xyz-a.xyz;
    float len = max(0.001,length(axis));
    axis /= len;
    vec3 q = eye-a.xyz;
    float w = dot(axis,ray);
    float s = dot(axis,q);
    float slope = (b.w-a.w)/len;
    vec3 delta = q-axis*s;
    vec3 v = ray-axis*w;
    float r = a.w+s*slope;
    float k = w*slope;
    float A = dot(v,v)-k*k;
    float B = dot(v,delta)-k*r;
    float C = dot(delta,delta)-r*r;
    float disc = B*B-A*C;
    float d = limit;
    vec3 normal = vec3(0.0);
    if (disc>0.0 && abs(A)>1e-7) {
        float t = (-B-sqrt(disc))/A;
        float h = s+t*w;
        if (h>=0.0 && h<=len && t>clipDepth && t<d) {
            d = t;
            normal = (delta+t*v)-axis*(slope*(r+k*t));
        }
    }
    float nearT = -dot(q,ray);
    vec3 da = q+ray*nearT;
    float da2 = a.w*a.w-dot(da,da);
    if (da2>0.0) {
        float t = nearT-sqrt(da2);
        if (t>clipDepth && t<d) { d = t; normal = q+t*ray; }
    }
    vec3 db = da-axis*len+ray*(w*len);
    float db2 = b.w*b.w-dot(db,db);
    if (db2>0.0) {
        float t = nearT+w*len-sqrt(db2);
        if (t>clipDepth && t<d) { d = t; normal = q-axis*len+t*ray; }
    }
    return vec4(normal,d);
}

vec4 trees(vec3 eye, vec3 ray, float limit) {
    float clipDepth = 0.025;
    vec2 uv = ray.xy/max(ray.z,0.001)*vec2(0.3125,0.45)+vec2(0.5);
    ivec2 tile = ivec2(clamp(uv,vec2(0.0),vec2(0.99999))*vec2(64.0,44.0));
    vec4 closest = vec4(0.0,0.0,0.0,limit);
    vec4 lanes = texelFetch(laneTex,tile,0);
    uint first = uint(lanes.x) | (uint(lanes.y)<<12u);
    uint last = uint(lanes.z) | (uint(lanes.w)<<12u);
    for (int j = 0; j<48; j++) {
        int groupId = 0;
        if (first==0u) {
            if (last==0u) { break; }
            groupId = 24+int(floatBitsToUint(float(last&(~last+1u)))>>23u)-127;
            last &= last-1u;
        } else {
            groupId = int(floatBitsToUint(float(first&(~first+1u)))>>23u)-127;
            first &= first-1u;
        }
        // Include the rear stands, cell phase and branch reach.
        if (float(groupId/2)*2.0-13.7>closest.w*ray.z) { break; }
        vec4 bits = texelFetch(listTex,tile+ivec2((groupId%24)*64,(groupId/24)*44),0);
        for (int c = 0; c<4; c++) {
            uint mask = uint(bits[c]);
            for (int i = 0; i<16; i++) {
                if (mask==0u) { break; }
                uint lowBit = mask & (~mask+1u);
                int index = int(floatBitsToUint(float(lowBit)) >> 23u)-127;
                mask = mask & (mask-1u);
                int id = groupId*64+c*16+index;
                vec4 a = texelFetch(branchTex,ivec2(id%1536,(id/1536)*2+0),0);
                vec4 b = texelFetch(branchTex,ivec2(id%1536,(id/1536)*2+1),0);
                if (bearing(id) && b.z-eye.z-extent(id)<=closest.w*ray.z) {
                    vec4 leaf = crownHit(eye,ray,b.xyz,id,closest.w);
                    if (leaf.w<closest.w) { closest = leaf; }
                }
                // The canopy is wider than its branch. A tile can contain
                // the foliage with no chance of reaching the tapered wood.
                float reach = max(a.w,b.w)+0.0031;
                float nearZ = min(a.z,b.z)-eye.z-reach;
                if (nearZ>closest.w*ray.z) { continue; }
                vec3 plane = cross(a.xyz-eye,b.xyz-a.xyz);
                float offset = dot(plane,ray)*max(0.0,nearZ);
                if (offset*offset>sq(reach*ray.z)*dot(plane,plane)+0.000001) { continue; }
                vec4 hit = limbHit(eye,ray,a,b,clipDepth,closest.w);
                if (hit.w<closest.w) {
                    float k = float(id%64);
                    if (k>=32.0) { k = wrapMod(k,8.0); }
                    if (k>3.5) { hit = vec4(normalize(hit.xyz)*0.014,hit.w); }
                    closest = hit;
                }
            }
        }
    }
    return closest;
}
// Roots creep across the lower rut before turning back under the duff.
float rootsAt(vec2 p) {
    float dz = wrapMod(p.y+4.0,8.0)-4.0;
    float phase = floor((p.y+4.0)/8.0);
    float id = wrapMod(phase,4.0);
    float x = (p.x-trail(p.y))*(1.0-2.0*wrapMod(id,2.0));
    float run = dz-0.317*x-0.109*sin(5.53*x+id)-0.051*sin(10.71*x+4.63*id);
    float tip = 1.0-smoothstep(0.14,0.56,x);
    float toe = smoothstep(-1.98,-1.01,x);
    float root = sat(1.0-sq(run/(0.041+0.024*tip)));
    float finger = sat(1.0-sq((run+0.27+0.37*x)/(0.032+0.016*toe)));
    float fork = finger*smoothstep(-0.81,-0.64,x)*(1.0-smoothstep(-0.56,-0.14,x));
    return max(root,0.73*fork)*toe*tip;
}

// Fold each rosette into radial sectors. The spines arch up from the
// litter and carry alternating pairs of tapered leaflets.
vec2 rosette(vec2 p) {
    vec2 t = p*vec2(0.865,0.84375);
    vec2 id = floor(t);
    id.y = wrapMod(id.y,27.0);
    float seed = hash21(id+vec2(0.28));
    vec2 u = fract(t)-vec2(0.5)+0.22*(vec2(seed,hash21(id+vec2(4.78)))-vec2(0.5));
    float r = length(u);
    float angle = atan(u.y,u.x+0.000013)+11.4*seed;
    float n = 7.0+floor(seed*4.78);
    float sector = angle*n/TAU;
    float j = wrapMod(floor(sector+0.5),n);
    float side = (fract(sector+0.5)-0.5)*r*TAU/n;
    float curl = hash21(id+vec2(3.71*j));
    float s = r/(0.286+0.122*curl);
    float arc = max(0.0,3.54*s*(1.0-s));
    float f = abs(side)/(0.009+0.051*arc);
    float vane = 1.0-smoothstep(0.28,1.08,f);
    float rib = fract(11.0*s-abs(side)*17.0+0.12*sign(side));
    float teeth = max(1.0-smoothstep(0.21,0.52,abs(rib-0.5)),1.0-smoothstep(0.0,0.14,f));
    float life = smoothstep(0.32,0.64,seed)*smoothstep(0.0,0.21,1.0-s);
    return vec2(life*(0.042+0.29*arc)*(0.313+0.731*vane),life*vane*teeth);
}

// Irregular lenticels interrupt the silvery paper. The lower trunk
// splits vertically as its young outer bark gives way to cork.
vec3 birch(vec3 p, vec3 n, vec3 d, float radius, float depth) {
    vec3 sun = normalize(vec3(1.0,0.48,0.79));
    float rise = abs(n.y);
    float baseY = p.y-heightAt(p.xz);
    float old = 1.0-smoothstep(0.12,1.24,baseY);
    vec2 q = vec2(p.y+0.219*p.x+0.073*sin(2.0*p.y+2.0*p.x),p.z+0.714*p.x);
    float pebble = mineralAt(p,12.0);
    float burl = mineralAt(p*vec3(1.0,0.481,1.0),6.0);
    float grime = mineralAt(p,26.0);
    float grain = mix(mineralAt(p,48.0),0.53,smoothstep(5.0,11.4,depth));
    float split = mappedNoise(vec2(q.x*26.31+0.61*burl+0.18*grime,6.5*q.y),208.0);
    float peel = mappedNoise(vec2(79.18*q.x+1.03*pebble,15.0*q.y),480.0);
    float scars = 0.49*split+0.27*peel+0.33*pebble+0.17*grain;
    float knots = smoothstep(0.67,0.814,burl+0.27*split-0.11*pebble);
    float cork = mineralAt(p*vec3(1.0,0.14,1.0),13.0);
    float ageLines = 1.0-smoothstep(0.053,0.214,abs(cork-0.49));
    float crack = smoothstep(0.679,0.863,scars+knots*0.28+old*(0.07+0.31*ageLines-0.28*grime));
    float age = 0.14+0.18*burl+0.22*pebble+0.19*peel+0.23*grime+0.26*grain;
    float paper = smoothstep(0.016,0.076,radius)*(1.0-0.49*old);
    vec3 pale = vec3(0.805,0.786,0.723)*age;
    vec3 carbon = vec3(0.029,0.024,0.017)*sq(0.26+1.44*grime+0.43*grain);
    vec3 col = mix(carbon,pale,paper*(1.0-crack));
    float wrap = sat(dot(n,sun)*0.79+0.21+(pebble-0.5)*0.33);
    float key = insolation(p);
    vec3 sky = vec3(0.339,0.351,0.371)*(0.65+0.35*burl)*(1.0-0.47*old);
    sky *= (0.64+0.61*sat(n.x*0.39+n.y*0.61+0.57))*(1.0-0.57*ageLines*old);
    float rim = pow(1.0-sat(-dot(d,n)),3.0);
    float moss = 1.0-smoothstep(0.02,0.29,baseY+0.27*grime-0.16*burl);
    vec3 root = mix(vec3(0.078,0.059,0.013),vec3(0.153,0.172,0.017),cork);
    col = mix(col,root*(0.31+0.97*peel),moss*0.91);
    float sunKiss = smoothstep(0.28,0.87,n.x)*rim;
    col += vec3(0.48,0.284,0.081)*sunKiss*(1.0-old);
    return col*(sky+vec3(1.52,1.156,0.76)*key*wrap)+vec3(0.212,0.139,0.075)*rim*key*(0.49+0.51*rise);
}

vec3 blade(vec3 p, vec3 d, vec3 data) {
    float value = data.x-2.0;
    float hue = data.y;
    float shade = data.z;
    float r = mineralAt(p,22.0);
    float backlight = pow(sat(dot(d,normalize(vec3(1.0,0.48,0.79)))),3.0);
    vec3 base = mix(vec3(0.248,0.064,0.0076),vec3(0.992,0.524,0.061),sat(0.72*hue+0.45*r));
    float light = sat(0.12+0.48*value+0.53*shade+0.54*r-0.34);
    return base*(0.108+light*light*(0.31+insolation(p)*1.72+backlight));
}

// Offset the curled blades within each patch of leaf litter. Darkness
// accumulates on the folded midrib and where one leaf overlaps another.
vec3 litter(vec3 p, float depth) {
    vec4 ground = till(p.xz);
    float stepSize = 0.014+min(depth,23.0)*0.0017;
    vec2 e = vec2(stepSize,0.0);
    vec3 n = normalize(vec3(heightAt(p.xz-e)-heightAt(p.xz+e),2.0*e.x,heightAt(p.xz-e.yx)-heightAt(p.xz+e.yx)));
    float a = mineralAt(p,5.0);
    float b = mineralAt(p,13.0);
    float c = mineralAt(p,29.0);
    float v = mineralAt(p,68.0);
    float turf = ground.y;
    vec3 dirt = mix(vec3(0.164,0.113,0.067),vec3(0.397,0.231,0.139),a);
    vec3 bracken = mix(vec3(0.037,0.039,0.007),vec3(0.148,0.174,0.029),sat(ground.w));
    vec3 col = mix(dirt,bracken,turf*sat(0.313+ground.z));
    float crease = 0.0;
    for (int j = 0; j<2; j++) {
        vec2 q = p.xz*(10.5+float(j)*3.5)+vec2(4.17*float(j));
        vec2 k = floor(q);
        k.y = wrapMod(k.y,336.0+112.0*float(j));
        float seed = hash21(k);
        float tone = hash21(k+vec2(74.55));
        vec2 u = fract(q)-vec2(0.5)+vec2(seed-0.5,tone-0.5)*0.167;
        float ang = seed*TAU;
        vec2 f = vec2(dot(u,vec2(sin(ang),cos(ang))),dot(u,vec2(-cos(ang),sin(ang))));
        float w = abs(f.x)*2.42+sq(f.y*2.69)+0.51*abs(f.y)+0.32*(v-0.5);
        float amount = smoothstep(0.312,0.569,0.38*seed+0.31*a+0.16*leaves+0.13*turf+0.31*tone);
        float cover = (1.0-smoothstep(0.62,1.03,w))*amount;
        crease = max(crease,cover*exp(-sq(28.7*f.y)));
        vec3 leaf = mix(vec3(0.237,0.049,0.0039),vec3(0.958,0.531,0.092),tone);
        col = mix(col,leaf*(0.36+0.97*b),cover);
    }
    float stone = smoothstep(0.11,0.71,-ground.w);
    float fern = rosette(p.xz).y*turf;
    vec3 frond = mix(vec3(0.089,0.151,0.014),vec3(0.34,0.327,0.033),a);
    col = mix(col,frond*(0.52+1.28*c),fern);
    col = mix(col,vec3(0.126,0.139,0.136)*(0.41+0.72*a+0.37*c),stone);
    float rootMask = rootsAt(p.xz);
    col = mix(col,vec3(0.087,0.045,0.019)*(0.49+1.38*c),smoothstep(0.12,0.53,rootMask));
    float key = insolation(p);
    float nd = sat(dot(n,normalize(vec3(1.0,0.48,0.79)))+0.27*(c-0.5));
    vec3 sky = vec3(0.247,0.267,0.291)*sat(n.y+0.22);
    col *= (sky+vec3(1.93,1.33,0.79)*key*nd)*(0.76+0.94*c)*sq(0.42+0.96*v)*(1.0-0.68*crease);
    col += vec3(0.114,0.091,0.041)*key*turf*ground.z*sq(c);
    float nearest = 2.0;
    int row = int(floor(wrapMod(p.z,32.0)*0.5));
    for (int side = 0; side<4; side++) {
        for (int j = -1; j<=1; j++) {
            vec4 root = texelFetch(rootTex,ivec2(side,(row+j+16)%16),0);
            vec2 delta = vec2(p.x-root.x,wrapMod(p.z-root.z+16.0,32.0)-16.0);
            nearest = min(nearest,length(delta)-1.21*root.w);
        }
    }
    float ambient = smoothstep(0.0,0.39,nearest);
    return col*(0.28+0.72*ambient);
}

// Extend the grove behind the path. Fade the distant ranks at both
// ends of the walk and wrap their seeds with the terrain.
vec3 receding(vec3 eye, vec3 d, vec3 sunlit) {
    if (d.z<=0.46 || d.y>0.44) { return sunlit; }
    vec3 result = sunlit;
    float amount = smoothstep(0.46,0.79,d.z)*(1.0-smoothstep(0.32,0.435,d.y));
    for (int j = 6; j>=0; j--) {
        float k = floor(eye.z*0.25)+float(j)+8.0;
        float row = wrapMod(k,8.0);
        float dz = 4.0*k+1.97+1.31*sin(row*2.46)-eye.z;
        float cover = smoothstep(31.5,36.4,dz)*(1.0-smoothstep(48.3,54.3,dz));
        if (cover<0.001) { continue; }
        vec3 p = eye+(dz/d.z)*d;
        float a = row*0.761;
        float lean = 0.056*cos(a*8.13);
        float cell = (p.x+p.y*lean+0.061*sin(p.y*1.66+a))*0.86+a;
        vec2 key = vec2(floor(cell),row);
        float seed = hash21(key);
        float u = fract(cell)-0.13-0.74*seed;
        float trunk = 1.0-smoothstep(0.041,0.123,abs(u)*(1.0+0.084*p.y));
        float fork = abs(u)+0.191*(2.91+seed*2.46-p.y);
        float limb = 1.0-smoothstep(0.003,0.036,abs(fork));
        vec2 uv = p.xy+vec2(a*4.73,0.0);
        float lobe = mappedNoise(uv*vec2(0.81,0.97),192.0);
        float gold = mappedNoise(uv*vec2(3.13,4.31),512.0);
        float leaf = mappedNoise(uv*vec2(8.5,10.1),1024.0);
        float head = smoothstep(0.44,0.65,0.43*lobe+0.39*gold+0.41*leaf);
        float crown = smoothstep(2.51,6.62,p.y+1.5*lobe)*head;
        float heath = (1.0-smoothstep(0.06,1.45,p.y-1.77*gold))*head;
        float leafMask = max(heath,crown);
        float paper = max(trunk,limb)*(1.0-smoothstep(6.47,10.82,p.y));
        vec3 ochre = mix(vec3(0.087,0.051,0.014),vec3(0.541,0.274,0.036),leaf*lobe);
        vec3 bark = vec3(0.072,0.052,0.034)*(0.47+gold+0.45*leaf+3.75*sat(u*12.0));
        vec3 color = mix(bark,ochre,leafMask);
        float haze = smoothstep(28.0,68.0,dz);
        float alpha = max(leafMask,paper)*cover*amount;
        result = mix(result,mix(color,sunlit,0.13+0.73*haze),alpha);
    }
    return result;
}

// The hedge goes beyond the last rank of birches. Intersect tapered
// spindles along each contour, then cut slots through the lower boughs.
vec3 thicket(vec3 eye, vec3 d) {
    float sun = sat(dot(d,normalize(vec3(1.0,0.48,0.79))));
    vec3 sky = mix(vec3(0.46,0.326,0.168),vec3(1.32,1.18,0.92),smoothstep(0.054,0.26,d.y));
    sky += vec3(0.89,0.72,0.49)*pow(sun,9.0);
    if (d.y>0.135) {
        float driftZ = cos(TAU*fract(travel));
        vec2 ridge = vec2(eye.x+27.0*d.x+driftZ,eye.y+d.y*27.0);
        float plume = mappedNoise(ridge*vec2(0.673,0.163),64.0);
        float broad = mappedNoise(ridge*vec2(0.804,1.78),256.0);
        float vein = smoothstep(0.26,0.54,0.59*plume+0.41*broad);
        sky = mix(sky,vec3(0.088,0.070,0.019),0.41*vein*(1.0-smoothstep(0.135,0.25,d.y))*smoothstep(0.135,0.18,d.y));
    }
    sky = receding(eye,d,sky);
    if (abs(d.x)<0.16) { return sky; }
    vec3 result = sky;
    for (int j = 4; j>=0; j--) {
        float x = (10.3+float(j)*1.62)*sign(d.x);
        float t = (x-eye.x)/d.x;
        if (t>42.0) { continue; }
        vec3 p = eye+d*t;
        float z = p.z*0.5625+float(j)*0.731+0.031*p.y;
        float id = wrapMod(floor(z),18.0);
        float h = hash21(vec2(id,float(j)));
        float f = fract(z)-0.17-h*0.66;
        float center = 9.57+3.11*hash21(vec2(id+12.0,float(j)));
        float shaft = 1.0-smoothstep(0.018,0.042,abs(f));
        float tufts = mappedNoise(vec2(5.371*p.y,3.75*p.z),120.0);
        float leaf = mineralAt(p,5.0);
        float span = (center-p.y)*(0.055+0.081*tufts);
        float branches = smoothstep(0.0,0.07,span-abs(f)-0.39*leaf);
        float distanceToTip = center-p.y;
        float whorl = fract(distanceToTip*2.16+1.32*abs(f)+0.19*h);
        float fringe = 0.67-0.61*sq(whorl)+0.48*tufts;
        float spread = min(0.467,max(0.0,0.073*distanceToTip))*fringe;
        float spruce = smoothstep(0.0,0.067,spread-abs(f)-leaf*0.16);
        float pine = smoothstep(0.17,0.66,h)*(1.0-smoothstep(-0.59,-0.06,d.x));
        branches = mix(branches,spruce,pine);
        float thick = max(branches,shaft*smoothstep(0.0,0.27,center-p.y));
        float dust = mappedNoise(vec2(p.y*14.3,p.z*11.0),352.0);
        vec3 alder = mix(vec3(0.043,0.046,0.014),vec3(0.192,0.121,0.023),dust*tufts);
        vec3 wood = mix(vec3(0.146,0.127,0.106),alder,branches);
        wood = mix(wood,vec3(0.018,0.024,0.009)*(0.39+tufts*0.91+dust),pine*branches);
        wood *= 0.37+0.86*dust+0.81*sq(dust);
        wood *= (0.39+1.34*leaf)*(0.35+1.21*tufts);
        result = mix(result,wood,(1.0-smoothstep(18.0,42.0,t))*thick);
    }
    return result;
}

// Integrate illuminated mist only up to the first opaque surface.
// Dappled light follows the same projected gaps as the path underneath.
vec3 air(vec3 eye, vec3 d, float depth, vec3 color) {
    vec3 sun = normalize(vec3(1.0,0.48,0.79));
    float mu = sat(dot(d,sun));
    float fog = 1.0-exp(-depth*(0.005+0.021*mist));
    float phase = 0.044/pow(max(0.073,1.851-1.79*mu),1.41);
    float stride = min(depth,28.0)/14.0;
    float shaft = 0.0;
    for (int j = 0; j<14; j++) {
        float t = (float(j)+0.49+0.29*sin(float(j)*14.13))*stride;
        vec3 p = eye+d*t;
        shaft += beam(p)*(1.0-smoothstep(1.41,6.17,p.y))*exp(-t*0.038);
    }
    vec3 veil = vec3(0.093,0.067,0.044)+vec3(0.231,0.154,0.087)*mu;
    vec3 col = mix(color,veil,fog);
    col += vec3(1.0,0.684,0.351)*shaft*stride*sunbeams*(0.005+0.106*phase)*(0.19+mist);
    return col;
}

vec3 falling(vec3 eye, vec3 d, float limit, vec3 bg) {
    float t = TAU*fract(time);
    vec3 col = bg;
    for (int j = 5; j>=0; j--) {
        float row = floor(eye.z*0.5)+float(j);
        float id = wrapMod(row,16.0);
        float z = 2.0*row+1.14+0.33*sin(t+3.74*id);
        float depth = (z-eye.z)/d.z;
        if (depth<0.39 || depth>=limit || depth>=9.95) { continue; }
        vec3 p = eye+depth*d;
        float phase = fract(fract(time)+id*0.359);
        vec2 xy = vec2(p.x+0.38*sin(2.0*t+id),p.y+phase*4.73+2.17*sin(id*3.31))*1.29;
        vec2 k = floor(xy)+vec2(id*15.17);
        float seed = hash21(k);
        if (seed<0.853) { continue; }
        float roll = t*3.0+TAU*seed*24.4+id*5.1;
        vec2 u = fract(xy)-vec2(0.5)+(vec2(seed*5.0-4.53,hash21(k+vec2(7.0))-0.5))*0.53;
        vec2 q = vec2(dot(u,vec2(cos(roll),sin(roll))),dot(u,vec2(-sin(roll),cos(roll))));
        float leaf = abs(q.x)*18.1+abs(q.y)*(14.0+14.1*abs(cos(roll)))+sq(19.0*q.y);
        float fade = smoothstep(0.39,1.79,depth)*(1.0-smoothstep(7.5,9.95,depth));
        fade *= smoothstep(0.06,0.46,p.y-heightAt(p.xz))*(1.0-smoothstep(3.97,5.51,p.y));
        float alpha = (1.0-smoothstep(0.52,1.29,leaf))*fade*leaves*sin(3.14159265*phase);
        col = mix(col,vec3(0.956,0.427,0.032)*(0.42+0.78*cos(roll)*cos(roll)),alpha);
    }
    return col;
}

vec4 draw(vec2 uv) {
    vec3 eye = walker();
    vec2 film = (uv-vec2(0.5))*resolution/max(1.0,min(resolution.y,1.24*resolution.x));
    vec3 f = normalize(vec3(trail(eye.z+7.7)-eye.x,0.044+0.17*(altitude-0.5),8.94));
    vec3 r = normalize(cross(vec3(0.0,1.0,0.0),f));
    vec3 d = normalize(f*0.935+r*film.x+cross(f,r)*film.y);
    float ground = trailHit(eye,d);
    vec4 hit = trees(eye,d,ground);
    vec3 p = eye+d*hit.w;
    vec3 background = vec3(0.0);
    if (hit.w>29.5) { background = thicket(eye,d); }
    vec3 color = background;
    if (hit.w<ground) {
        if (hit.x>1.9) { color = blade(p,d,hit.xyz); }
        else { color = birch(p,normalize(hit.xyz),d,length(hit.xyz),hit.w); }
    } else if (ground<35.5) { color = litter(p,ground); }
    color = mix(color,background,smoothstep(29.5,35.5,hit.w));
    color = air(eye,d,hit.w,color);
    return vec4(falling(eye,d,hit.w,color),1.0);
}

void main() { fragColor = draw(v_texCoord); }

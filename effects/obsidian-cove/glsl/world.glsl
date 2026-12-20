#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float surf;
uniform float foam;
uniform float basalt;
uniform float horizonGlow;
uniform float mist;
uniform float exposure;
uniform highp sampler2D fieldTex;
uniform highp sampler2D grainTex;
uniform highp sampler2D cloudTex;
uniform highp sampler2D crestTex;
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

float wrapMod(float x, float m) { return x-m*floor(x/m); }
float bell(float x) { return exp(-x*x); }
float course() {
    return 48.0*fract(travel)-3.2*sin(6.28318530718*fract(travel));
}
float noise2Z(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    float y0 = wrapMod(i.y, repY);
    float y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2(i.x, y0)), hashCell(vec2(i.x + 1.0, y0)), u.x),
        mix(hashCell(vec2(i.x, y1)), hashCell(vec2(i.x + 1.0, y1)), u.x),
        u.y
    );
}

float fbm3Z(vec2 p, float repY) {
    float v = 0.0;
    float a = 0.52;
    vec2 q = p;
    float r = repY;
    for (int i = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

// Sweeping black-sand beach centerline curving gently along the sea-cave arcade
float coveCenterX(float pzLin) {
    float a = pzLin * (6.28318530718 / 24.0);
    return 0.72 * sin(a) - 0.24 * cos(2.0 * a + 0.4);
}

// Mirror-wet sloping volcanic black sand shore descending into Atlantic surf on the right
float beachHeight(vec2 xz, float zScroll) {
    float pzLin = xz.y + zScroll;
    float cx = coveCenterX(pzLin);
    float dx = xz.x - cx;
    float slope = -0.062 * clamp(dx,-4.5,6.0) + 0.08 * smoothstep(-3.4, -1.2, -dx);
    float undul = (noise2Z(vec2(xz.x * 0.75, pzLin * 0.5), 12.0) - 0.5) * 0.055;
    return -0.22 + slope + undul;
}

// Rolling North Atlantic surf heightfield surging onto the volcanic beach
float surfHeight(vec2 xz, float zScroll, float t) {
    float pzLin = xz.y + zScroll;
    float cx = coveCenterX(pzLin);
    float dx = xz.x - cx;
    float sAmp = 0.45 + 0.75 * sat(surf);
    float shoreFade = smoothstep(-0.2, 2.2, dx);
    float k1 = 6.28318530718 / 8.0;
    float k2 = 6.28318530718 / 4.0;
    float rollA = sin(dx * 1.45 - pzLin * k1 + t * 5.0);
    float rollB = sin(dx * 2.45 - pzLin * k2 + t * 7.0 + 1.2);
    float swash = sin(dx * 0.95 + pzLin * (6.28318530718 / 12.0) + t) * 0.055;
    float crestA = sq(max(0.0, 0.55 + 0.45 * rollA));
    float crestB = sq(max(0.0, 0.50 + 0.50 * rollB));
    float chop = (noise2Z(vec2(xz.x * 2.2 + 0.25 * sin(t), pzLin * 2.0), 48.0) - 0.5) * 0.07;
    return -0.34 + swash + shoreFade * sAmp * (0.165 * crestA + 0.09 * crestB + chop);
}


float beachSample(vec2 p, float zScroll) {
    vec2 q = (p+vec2(9.0,zScroll))*16.0;
    if (q.x<0.0 || q.x>=640.0) { return beachHeight(p,zScroll); }
    q.y = wrapMod(q.y,384.0);
    vec4 h = texelFetch(crestTex,ivec2(q)+ivec2(0,384),0);
    vec2 f = fract(q);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

float crestHeight(vec2 p, float zScroll, float t) {
    vec2 q = (p+vec2(9.0,zScroll))*16.0;
    if (q.x<0.0 || q.x>=640.0) { return surfHeight(p,zScroll,t); }
    q.y = wrapMod(q.y,384.0);
    vec4 h = texelFetch(crestTex,ivec2(q),0);
    vec2 f = fract(q);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

// Trace rolling Atlantic surf heightfield cleanly
float traceSurf(vec3 eye, vec3 ray, float maxDist, float zScroll, float t) {
    if (ray.y > 0.05) { return maxDist; }
    float tm = max(0.65,(eye.y-0.065)/max(0.0001,-ray.y));
    float lastT = min(tm,maxDist);
    for (int i = 0; i < 40; i++) {
        tm = min(tm,maxDist);
        vec3 p = eye + ray * tm;
        float h = crestHeight(p.xz, zScroll, t);
        if (p.y <= h+0.0015 && p.y <= surfHeight(p.xz,zScroll,t)) {
            float lo = lastT;
            float hi = tm;
            for (int b = 0; b < 6; b++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = eye + ray * mid;
                if (pm.y <= surfHeight(pm.xz, zScroll, t)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        if (tm>=maxDist) { break; }
        lastT = tm;
        tm += max(0.037, (p.y - h) * 0.601 + 0.004 * tm);
    }
    return maxDist;
}


vec2 tilt() { return vec2(0.091,-0.057); }

vec2 cellOf(vec2 p) {
    vec2 stride = vec2(0.577350269,1.0);
    vec2 a = floor(p/stride+vec2(0.5))*stride;
    vec2 b = (floor(p/stride)+vec2(0.5))*stride;
    if (dot(p-b,p-b)<dot(p-a,p-a)) { return b; }
    return a;
}

vec4 stone(vec2 c) {
    float row = round(c.y*2.0);
    float col = round(c.x*1.732050808-fract(row*0.5))+24.0;
    return texelFetch(fieldTex,ivec2(vec2(clamp(col,0.0,47.0),row-96.0*floor(row/96.0))),0);
}

vec2 dip(float key) {
    return (vec2(key,fract(key*19.43))-vec2(0.5))*0.91;
}

vec3 axes(vec2 q) {
    return vec3(q.x,0.5*q.x+0.866025404*q.y,-0.5*q.x+0.866025404*q.y);
}

// Clip the inset prism with a second set of bevels. The chip depth
// varies with the stress of each fracture and falls off below its lip.
vec4 fractured(vec2 q, vec2 d, vec2 s, float y, float v, float bottom, float topY, float key, float beginT, float endT) {
    vec3 topN = vec3(s.x,1.0+dot(s,tilt()),s.y);
    float a = beginT;
    float b = endT;
    vec3 normal = -sign(v)*topN;
    if (abs(v)>0.000001) {
        float roof = (topY-y)/v;
        float floorT = (bottom-y)/v;
        a = max(a,min(roof,floorT));
        b = min(b,max(roof,floorT));
    } else if (y<bottom || y>topY) {
        return vec4(0.0,0.0,0.0,100.0);
    }
    if (a>b) { return vec4(0.0,0.0,0.0,100.0); }
    float r = 0.281-0.022*key;
    float depth = 0.057+0.113*fract(key*71.11);
    // Clip all side planes together. Only enter the bevel solver if
    // the first point is actually cut away by an oblique end face.
    vec3 oriented = axes(d);
    vec3 speed = max(abs(oriented),vec3(0.0000001));
    vec3 lines = axes(q);
    vec3 advance = lines*sign(oriented);
    vec3 nearT = (-vec3(r)-advance)/speed;
    vec3 farT = (vec3(r)-advance)/speed;
    float sideT = max(nearT.x,max(nearT.y,nearT.z));
    b = min(b,min(farT.x,min(farT.y,farT.z)));
    if (max(sideT,a)>b || (abs(oriented.x)<1e-7 && abs(lines.x)>r)
        || (abs(oriented.y)<1e-7 && abs(lines.y)>r)
        || (abs(oriented.z)<1e-7 && abs(lines.z)>r)) {
        return vec4(0.0,0.0,0.0,100.0);
    }
    if (sideT>a) {
        vec2 n = vec2(-sign(oriented.x),0.0);
        if (nearT.y>nearT.x) { n = vec2(0.5,0.866025404)*(-sign(oriented.y)); }
        if (nearT.z>max(nearT.x,nearT.y)) { n = vec2(-0.5,0.866025404)*(-sign(oriented.z)); }
        normal = vec3(n.x,dot(n,tilt()),n.y);
        a = sideT;
    }
    float cutSlope = 0.41+0.68*fract(key*37.09);
    float atY = y+a*v;
    vec3 lateral = abs(lines+a*oriented);
    float edge = max(lateral.x,max(lateral.y,lateral.z));
    if (edge<=r-depth+cutSlope*min(topY-atY,atY-bottom)) {
        return vec4(normalize(normal),a);
    }
    for (int j = 0; j<3; j++) {
        vec2 axis = vec2(1.0,0.0);
        if (j==1) { axis = vec2(0.5,0.866025404); }
        if (j==2) { axis = vec2(-0.5,0.866025404); }
        vec3 side = vec3(axis.x,dot(axis,tilt()),axis.y);
        float o = dot(q,axis);
        float u = dot(d,axis);
        for (int i = 1; i<3; i++) {
            float dist = y-topY;
            float dy = v;
            vec3 cap = topN;
            if (i==2) { dist = bottom-y; dy = -v; cap = -topN; }
            float bevel = cutSlope;
            float intercept = r-depth-bevel*dist;
            float nearV = -abs(u)+bevel*dy;
            float farV = abs(u)+bevel*dy;
            float nearD = intercept+sign(u)*o;
            float farD = intercept-sign(u)*o;
            if (nearV<0.0) {
                float ta = nearD/nearV;
                if (ta>a) { a = ta; normal = cap*bevel-side*sign(u); }
            } else { b = min(b,nearD/max(0.000001,nearV)); }
            if (farV>0.0) { b = min(b,farD/farV); }
            else {
                float tb = farD/min(-0.000001,farV);
                if (tb>a) { a = tb; normal = cap*bevel+side*sign(u); }
            }
        }
    }
    if (b>=a) { return vec4(normalize(normal),a); }
    return vec4(0.0,0.0,0.0,100.0);
}

// Walk actual prism boundaries in sheared coordinates. Within a cell,
// intersect the two oblique fault planes and the independent lower ledge.
vec4 traceRift(vec3 eye, vec3 ray, float limit, float scroll) {
    vec2 e = eye.xz+vec2(0.0,scroll)+tilt()*eye.y;
    vec2 d = ray.xz+tilt()*ray.y;
    vec2 c = cellOf(e);
    vec3 facing = sign(axes(d));
    vec3 inv = vec3(1.0)/max(abs(axes(d)),vec3(0.000001));
    vec2 face = vec2(0.0);
    float at = 0.0001;
    for (int i = 0; i<80; i++) {
        if (at>=limit || abs(c.x)>13.2 || eye.y+at*ray.y>12.61) { break; }
        vec2 q = e-c;
        vec3 ends = (vec3(0.288675135)-facing*axes(q))*inv;
        float farT = min(ends.x,min(ends.y,ends.z));
        vec4 k = stone(c);
        if (k.y> -1.0 || k.z> -0.67) {
            vec2 s = dip(k.w);
            float y = eye.y+dot(q,s);
            float v = ray.y+dot(d,s);
            float here = y+at*v;
            float nextY = y+farT*v;
            vec4 cut = vec4(0.0,0.0,0.0,100.0);
            if (max(here,nextY)>=k.x && min(here,nextY)<=k.y) {
                cut = fractured(q,d,s,y,v,k.x,k.y,k.w,at,min(limit,farT));
            }
            if (min(here,nextY)<=k.z && k.z> -0.67) {
                vec4 toe = fractured(q,d,s,y,v,-4.0,k.z,k.w,at,min(limit,farT));
                if (toe.w<cut.w) { cut = toe; }
            }
            if (cut.w<99.0) { return cut; }
        }
        face = -vec2(1.0,0.0)*facing.x;
        if (ends.y<ends.x) { face = -vec2(0.5,0.866025404)*facing.y; }
        if (ends.z<min(ends.x,ends.y)) { face = -vec2(-0.5,0.866025404)*facing.z; }
        c -= face*0.577350269;
        at = farT;
    }
    return vec4(0.0,0.0,0.0,100.0);
}

float clearance(vec3 p) {
    vec2 q = p.xz+tilt()*p.y;
    vec2 c = cellOf(q);
    vec4 k = stone(c);
    float y = p.y+dot(q-c,dip(k.w));
    return min(y-k.z,max(y-k.y,k.x-y));
}

// A wet sand reflection covers more than one joint. Interpolate a
// bounded occlusion value on the triangular lattice in the footprint.
float contactAt(vec2 c, float height, float width) {
    vec4 k = stone(c);
    return smoothstep(-width,width,min(height-k.z,max(height-k.y,k.x-height)));
}

float reflectionAperture(vec3 p, vec3 l) {
    float visibility = 1.0;
    vec2 xAxis = vec2(0.577350269,0.0);
    vec2 zAxis = vec2(0.288675135,0.5);
    for (int i = 0; i<8; i++) {
        float d = 0.39+float(i)*(0.21+0.161*float(i));
        vec3 q = p+d*l;
        vec2 xz = q.xz+tilt()*q.y;
        vec2 f = fract(vec2(xz.x*1.732050808-xz.y,xz.y*2.0));
        float side = 1.0;
        if (f.x+f.y>1.0) { f = vec2(1.0)-f; side = -1.0; }
        vec2 c = xz-side*(xAxis*f.x+zAxis*f.y);
        float w = 0.39+0.19*d;
        float a = contactAt(c,q.y,w);
        float b = contactAt(c+xAxis*side,q.y,w);
        float h = contactAt(c+zAxis*side,q.y,w);
        float light = a+(b-a)*f.x+(h-a)*f.y;
        visibility = min(visibility,light);
    }
    return 0.31+0.69*smoothstep(0.04,0.97,visibility);
}

// Integrate penumbra through the opening, including the broken rim.
float opening(vec3 p, vec3 l) {
    float shadow = 1.0;
    for (int i = 0; i<9; i++) {
        float d = 0.19+float(i)*(0.25+float(i)*0.127);
        vec3 q = p+d*l;
        float w = 0.04+0.084*d;
        shadow = min(shadow,smoothstep(-w,w,clearance(q)));
    }
    return shadow;
}

vec4 mineral(vec2 p) {
    vec2 q = abs(fract(p*0.5)*2.0-vec2(1.0))*574.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(grainTex,i,0),texelFetch(grainTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(grainTex,i+ivec2(0,1),0),texelFetch(grainTex,i+ivec2(1,1),0),f.x),f.y);
}

vec3 evalCoveSky(vec3 rd, vec3 sun) {
    float az = atan(rd.x,max(rd.z,0.00001));
    vec2 q = clamp(vec2((az/3.6+0.5)*576.0,max(rd.y,0.0)*208.0)-vec2(0.5),vec2(0.0),vec2(574.99,206.99));
    ivec2 uv = ivec2(q);
    vec2 f = fract(q);
    vec3 sky = mix(mix(texelFetch(cloudTex,uv,0).rgb,texelFetch(cloudTex,uv+ivec2(1,0),0).rgb,f.x),
        mix(texelFetch(cloudTex,uv+ivec2(0,1),0).rgb,texelFetch(cloudTex,uv+ivec2(1,1),0).rgb,f.x),f.y);
    float solar = exp(-sq(length(rd-sun)*88.0));
    return sky+vec3(3.0,2.06,1.1)*solar*horizonGlow;
}

// Offshore pinnacles and a receding promontory.
vec3 offshore(vec3 rd, vec3 sky, float t) {
    float x = atan(rd.x,max(rd.z,0.001))+0.021*cos(t);
    float y = rd.y+0.024;
    vec2 p = vec2(x,y);
    float crag = fbm(p*71.31)-0.5;
    float u = x+0.081*y+0.005*crag;
    float fin = max(0.097-1.96*abs(u-0.128+0.019*crag),0.089-3.49*abs(u-0.101));
    float pin = 0.079-4.35*abs(u-0.313+0.012*crag)+0.009*cos(y*117.0);
    float island = 0.171-0.87*max(0.0,x+0.111)+0.106*(noise2(p*17.0)-0.5);
    float topY = max(island,max(fin,pin))+0.013*crag;
    float m = smoothstep(-0.002,0.002,topY-y)*smoothstep(-0.009,0.001,y+0.003*crag);
    vec3 rock = vec3(0.029,0.041,0.058)*(1.0+crag*1.71+0.418*sat((y-0.061)*27.0));
    return mix(sky,rock+vec3(0.038,0.051,0.075)*mist,m);
}

// Resolve contact-darkened faults, transverse cooling cracks, exposed
// mineral faces and the water film in a basis attached to each column.
vec3 basaltLight(vec3 p, vec3 n, vec3 ray, vec3 sun, float depth) {
    vec2 xz = p.xz+tilt()*p.y;
    vec2 c = cellOf(xz-n.xz*0.001);
    vec4 k = stone(c);
    vec2 q = xz-c;
    vec2 slope = dip(k.w);
    float y = p.y+dot(q,slope);
    float split = min(abs(k.z-y),min(abs(k.y-y),abs(k.x-y)));
    vec3 h = abs(axes(q));
    float lip = max(max(h.x,h.y),h.z);
    float second = min(max(h.x,h.y),min(max(h.x,h.z),max(h.z,h.y)));
    float rim = min(0.285-second,mix(split,0.285-lip,step(0.71,abs(n.y))));
    vec3 axis = vec3(0.0,1.0,0.0);
    if (abs(n.y)>0.61) { axis = vec3(0.0,0.0,1.0); }
    vec3 side = normalize(cross(axis,n));
    vec3 up = cross(n,side);
    vec3 rel = vec3(q.x,p.y,q.y);
    vec2 uv = vec2(dot(rel,side),dot(rel,up))+vec2(9.17,3.631)*k.w;
    vec4 rock = mineral(uv*vec2(0.321,0.237));
    vec2 grainUV = uv*vec2(0.571,0.43);
    vec4 pore = mineral(grainUV);
    // Deeper joints collect water and release a thin iron stain downhill.
    vec2 streakUV = vec2(uv.x*0.481+0.013*rock.x+0.009*pore.g,uv.y*0.031);
    vec4 oxide = mineral(streakUV);
    float seep = smoothstep(0.45,0.66,oxide.x+0.11*(rock.y-0.48));
    float shell = 1.0-smoothstep(0.0,0.13,rock.z*0.127+0.27*(pore.y-0.57));
    float band = y*(0.811+0.629*k.w)+0.123*rock.x+0.061*pore.y+k.w*8.31;
    float gap = abs(fract(band)-0.5);
    float joint = smoothstep(0.002,0.028+0.013*rock.x,gap);
    float chip = 1.0-smoothstep(0.0,0.046,rim-0.037*(rock.y-0.5));
    float size = min(depth*0.0014,0.021);
    vec2 offset = vec2(max(size,0.0021),0.0);
    float ex = mineral(grainUV+offset).y-pore.y;
    float ey = mineral(grainUV+offset.yx).y-pore.y;
    float sw = 1.0-smoothstep(4.0,23.0,depth);
    float strength = (0.27+1.38*sw)*(0.53+0.76*basalt);
    vec3 bevel = axis*sign(y-k.x)*(-0.173)+side*sign(dot(side,rel))*0.217;
    float erode = sat((rock.x-0.37)*2.81);
    bevel += vec3(0.29,0.478,-0.092)*(rock.y-0.494)*2.76;
    vec3 normal = normalize(n+bevel*(chip+0.51*erode)-(side*ex+up*ey)*strength+up*(joint-1.0)*0.39);
    float fault = (0.93*shell+0.57*(1.0-pore.z))*sw;
    normal = normalize(normal+(0.47*side*(oxide.y-0.39)-0.35*up*(rock.y-0.57))*fault);
    float wet = sat(0.12+0.84*(1.0-smoothstep(-0.2,1.57,y+0.32*rock.x))+0.37*rock.x-0.19*pore.y+0.29*seep*shell);
    float rough = clamp(0.42+0.34*rock.y+0.16*pore.x-0.39*wet-0.11*chip,0.129,0.91);
    vec3 v = -ray;
    vec3 r = reflect(ray,normal);
    float nv = sat(dot(normal,v));
    float fresnel = 0.037+0.963*pow(1.0-nv,5.0);
    float exposed = opening(p+n*0.12,sun);
    float sky = smoothstep(-0.12,1.0,clearance(p+n*0.27+vec3(0.11,0.58,0.14)));
    float occl = 0.442+0.79*sat(0.59*sky+0.41*exposed);
    vec3 light = vec3(0.451,0.585,0.71)*(0.46+0.54*normal.y)+vec3(0.199,0.327,0.553)*sat(-normal.x);
    light += vec3(1.471,0.938,0.518)*sat(dot(sun,normal))*exposed;
    vec3 albedo = mix(vec3(0.017,0.018,0.023),vec3(0.089,0.078,0.061),sat(rock.x*1.62-0.47));
    albedo *= vec3(1.0)+vec3(0.83,0.33,0.043)*(1.0-wet)*seep*shell;
    albedo += vec3(0.014,0.013,0.011)*chip*(0.6+rock.y);
    float bounce = (0.41+0.59*sat(-normal.y))*(0.21+0.79*sky);
    light += vec3(0.20,0.27,0.32)*bounce;
    vec3 albedoLit = light*albedo*(0.241+1.051*rock.y+0.63*chip)*(1.0-0.281*wet);
    float a2 = sq(sq(rough));
    float nh = sat(dot(normal,normalize(v+sun)));
    float spec = a2/(0.009+sq(nh*nh*(a2-1.0)+1.0));
    float fill = sat(dot(r,normalize(vec3(0.21,0.36,1.0))));
    vec3 glossy = vec3(0.26,0.421,0.613)*(0.063+pow(fill,5.0)+0.18*sat(r.y));
    glossy += vec3(0.89,0.61,0.39)*exposed*(0.041*spec+0.32*pow(sat(dot(r,sun)),12.0));
    float flake = smoothstep(0.0,0.12,rock.z+0.53*rock.y-0.41);
    vec3 result = albedoLit*(0.73+0.871*joint*chip+0.31*rock.x)+glossy*(0.51+1.13*wet)*min(fresnel,0.41)*(1.0-rough);
    return result*(0.801+0.337*flake)*occl*(0.39+0.61*joint)*(1.0-0.581*(1.0-rock.z)*smoothstep(0.29,0.71,rock.x))*(0.241+1.54*pore.y);
}
vec3 shadeSand(vec3 p, vec3 nIn, vec3 ray, float zScroll, float t, vec3 breakDir) {
    float pzLin = p.z + zScroll;
    float cx = coveCenterX(pzLin);
    float dx = p.x - cx;

    float glowAmt = 0.35 + 1.05 * sat(horizonGlow);
    float fAmt = sat(foam);

    // Mirror-wet black volcanic basalt sand beach with cave-occluded sky reflection and lacy swash webs
    float sandFine = noise2Z(vec2(p.x * 16.0, pzLin * 14.0), 336.0);
    float pebble = noise2Z(vec2(p.x * 7.5 + 2.1, pzLin * 7.0), 168.0);
    float surfH = surfHeight(p.xz, zScroll, t);
    float waterEdge = p.y - surfH;
    vec4 silica = mineral(vec2(p.x*0.217,pzLin*0.25));
    // Tide film left by the previous crest drains through the coarser sand.
    float inland = max(0.0,-dx);
    vec4 runnels = mineral(vec2(p.x*0.041,pzLin*0.125+0.018*sin(p.x*7.0)));
    float prior = surfHeight(p.xz,zScroll,t-0.52);
    float spray = 0.017*silica.g+0.054*runnels.x+0.043*runnels.y;
    float ridge = 0.006*sin(p.x*41.0+17.0*runnels.x)+0.025*(sandFine-0.5);
    float drawdown = p.y-max(surfH,prior-0.027)+ridge-spray;
    float film = (1.0-smoothstep(0.014,0.093,drawdown))*(1.0-smoothstep(0.02,0.83,inland));
    float wetness = 0.039+0.961*(1.0-smoothstep(0.085,0.258,waterEdge-spray-0.028*sin(pzLin*1.57079633)));

    vec3 n = normalize(nIn + vec3((sandFine - 0.5) * 0.055 * (0.59 - 0.49 * wetness), 0.0, (pebble - 0.5) * 0.048 * (0.59 - 0.49 * wetness)));
    float footprint = smoothstep(3.1,10.7,length(p));
    float facet = (0.097-0.074*film)*(1.0-0.91*footprint);
    n = normalize(mix(n,vec3(0.021,1.0,0.0),0.83*film)
        +vec3(silica.w-0.5,0.0,runnels.w-0.5)*facet
        +vec3(sandFine-0.5,0.0,runnels.x-0.5)*0.038);
    vec3 sandAlb = mix(vec3(0.012, 0.014, 0.018), vec3(0.048, 0.050, 0.054), sat(pebble * 0.55 + sandFine * 0.45));
    sandAlb = mix(sandAlb, sandAlb * 0.55, wetness);

    float bzS = wrapMod(pzLin + 20.97, 48.0) - 0.5 * 48.0;
    float underCave = (1.0 - smoothstep(2.4, 5.4, abs(bzS))) * (1.0 - smoothstep(1.2, 3.6, dx));


    vec3 reflDir = reflect(ray, n);
    reflDir.y = max(0.01, reflDir.y);
    vec3 reflSky = evalCoveSky(normalize(reflDir), breakDir) * reflectionAperture(p+vec3(0.0,0.176,zScroll),reflDir);
    float fres = mix(0.078+0.22*film, 0.46+0.39*film, pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.2)) * wetness;
    vec3 col = mix(sandAlb * vec3(0.28, 0.32, 0.38) * mix(1.0, 0.48, underCave), reflSky * (0.78+0.36*film), fres);

    vec3 hVec = normalize(breakDir - ray);
    float sandGlint = pow(max(1e-4, sat(dot(n, hVec))), 44.0) * wetness * glowAmt * 0.034*sat(2.0*reflSky.r);
    float grazing = pow(sat(1.0+dot(ray,n)),3.1);
    float radiance = sat(reflSky.r*3.2);
    float shards = smoothstep(0.71,0.91,silica.w)*smoothstep(0.59,0.73,runnels.w);
    float grains = mix((0.53+0.61*silica.w+0.4*silica.y),1.0,footprint);
    col *= mix(grains,1.0,0.66*film);
    col += (0.016+0.081*grazing)*shards*(1.0-footprint)*vec3(0.79,0.82,0.93);
    col += vec3(0.95, 0.72, 0.42)*(sandGlint+film*radiance*0.13*pow(sat(dot(n,hVec)),73.0));

    // Delicate lacy white swash foam webs trailing on the wet black sand along the surf margin
    float swashZone = exp(-sq((waterEdge - 0.03) * 29.0)) * smoothstep(-1.4, 0.4, dx);
    float laceA = fbm3Z(vec2(p.x * 3.8 + 0.16 * sin(t), pzLin * 3.5), 84.0);
    float laceB = noise2Z(vec2(p.x * 11.5 + laceA * 2.4, pzLin * 11.0), 264.0);
    float laceWeb = smoothstep(0.46, 0.81, laceA * 0.46 + laceB * 0.54) * swashZone * (0.45 + 0.65 * fAmt);
    vec3 foamCol = mix(vec3(0.46, 0.54, 0.58), vec3(0.86, 0.84, 0.80), sat(glowAmt * 0.55 + 0.35));
    col = mix(col, foamCol, sat(laceWeb*0.58*(1.0-smoothstep(0.004,0.059,waterEdge-0.013*(silica.a-0.5)))));
    return col*(0.993+(0.42*(silica.g-0.51)+0.27*(silica.a-0.5))*(1.0-footprint));
}

// Shade foaming North Atlantic breaking rollers sweeping into the cove
vec3 shadeSurf(vec3 p, vec3 ray, float zScroll, float t, vec3 breakDir) {
    float pzLin = p.z + zScroll;
    float glowAmt = 0.35 + 1.05 * sat(horizonGlow);
    float fAmt = sat(foam);

    float e = 0.055;
    float hC = surfHeight(p.xz, zScroll, t);
    float hL = surfHeight(p.xz - vec2(e, 0.0), zScroll, t);
    float hR = surfHeight(p.xz + vec2(e, 0.0), zScroll, t);
    float hD = surfHeight(p.xz - vec2(0.0, e), zScroll, t);
    float hU = surfHeight(p.xz + vec2(0.0, e), zScroll, t);
    vec3 n = normalize(vec3(hL - hR, 2.0 * e, hD - hU));

    float ripA = noise2Z(vec2(p.x * 6.5 + 0.22 * sin(t), pzLin * 6.0), 144.0) - 0.5;
    float ripB = noise2Z(vec2(p.x * 14.0 - 0.18 * cos(t), pzLin * 13.0), 312.0) - 0.5;
    n = normalize(n + vec3(ripA * 0.25 + ripB * 0.117, 0.0, ripA * 0.14 - ripB * 0.09));

    float bY = beachHeight(p.xz, zScroll);
    float wDepth = max(0.0, hC - bY);
    float crestH = sat((hC + 0.32) * 2.87);

    vec3 deepSlate = vec3(0.029, 0.049, 0.065);
    vec3 shallowTeal = vec3(0.061, 0.119, 0.131);
    vec3 waterBody = mix(deepSlate, shallowTeal, sat(crestH * 0.72 + exp(-wDepth * 4.5) * 0.35));

    vec3 reflDir = reflect(ray, n);
    reflDir.y = max(0.015, reflDir.y);
    vec3 reflSky = evalCoveSky(normalize(reflDir), breakDir);
    float fres = mix(0.08, 0.86, pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.2));
    vec3 col = mix(waterBody, reflSky * 0.26, fres);

    vec3 hVec = normalize(breakDir - ray);
    float glint = 0.61*pow(max(1e-4, sat(dot(n, hVec))), 44.0) * glowAmt * 0.13;
    col += vec3(1.05, 0.80, 0.48) * glint;

    // Perforated frothy breaking roller crests and swash lace webs
    float laceA = fbm3Z(vec2(p.x * 2.8 + 0.25 * sin(t), pzLin * 2.5), 60.0);
    float laceB = noise2Z(vec2(p.x * 9.0 + laceA * 2.6, pzLin * 8.5), 204.0);
    float cavities = smoothstep(0.28, 0.76, noise2Z(vec2(p.x * 15.0 - laceB * 1.8, pzLin * 14.0), 336.0));
    vec2 foamUV = vec2(p.x*0.552+0.083*sin(t*5.0),pzLin*(26.0/48.0));
    vec4 aerated = mineral(foamUV+vec2(0.037*laceB,0.037*laceA));
    vec4 spume = mineral(foamUV*2.0+vec2(laceB*0.091));
    float lace = sat((spume.y-0.45)*2.1+0.52*(1.0-aerated.z)+aerated.x*0.721+0.23*spume.w);
    // Broken aerated lip on the leading face of a crest.
    float lip = smoothstep(0.014,0.237,-n.x)*smoothstep(0.029,0.161,hC+0.34);
    float comb = smoothstep(0.32,0.82,0.81*lace+0.31*laceA);
    float shoreBreak = (1.0 - smoothstep(0.01, 0.081, wDepth)) * (0.56 + 0.44 * cavities);
    float rollerFoam = smoothstep(0.46, 0.84, crestH + (laceB - 0.5) * 0.36) * (0.45 + 0.60 * fAmt) * (0.38 + 0.62 * cavities);
    float webStreaks = smoothstep(0.62, 0.86, laceA * 0.45 + laceB * 0.55) * 0.42 * (0.45 + 0.65 * fAmt) * cavities;
    float foamMask = sat(max(shoreBreak * 0.92, max(rollerFoam, webStreaks)));

    vec3 foamCol = mix(vec3(0.48, 0.56, 0.60), vec3(0.88, 0.86, 0.82) + vec3(0.14, 0.09, 0.04) * glowAmt, sat(crestH * 0.55 + 0.45));
    float strike = smoothstep(0.364,0.737,crestH+0.29*(lace-0.61)+0.19*(laceA-0.51));
    float white = sat(0.91*foamMask+0.411*strike+(0.52+0.46*fAmt)*lip*comb+0.31*(1.0-smoothstep(0.0,0.019,wDepth)));
    white = sat(white*(0.301+0.921*lace+0.19*(1.0-aerated.z)));
    white *= 0.87+0.29*spume.y;
    float depth = length(p);
    float farFilter = smoothstep(5.0,19.0,depth);
    white = mix(white,sat(foamMask*0.81+0.59*lip*comb),0.69*farFilter);
    col = mix(col,waterBody+vec3(0.099,0.119,0.139),0.61*farFilter);
    vec3 waterPoint = p+vec3(0.0,0.14,zScroll);
    float vis = opening(waterPoint,normalize(reflDir+vec3(0.0,0.26,0.0)));
    float wetStone = smoothstep(0.0,0.73,clearance(waterPoint+vec3(0.37,0.0,0.29)));
    col *= mix(vec3(0.419,0.52,0.59),vec3(1.0),vis);
    col = mix(col*(0.84+0.297*aerated.y),foamCol*(0.73+0.27*spume.a),white*(0.49+0.42*fAmt));
    col *= 0.57+0.43*wetStone;
    return col;
}


vec4 draw(vec2 uv) {
    vec2 xy = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float t = 6.28318530718*fract(time);
    float scroll = course();
    float turnA = 6.28318530718*fract(travel);
    float dx = coveCenterX(scroll)+1.37*(drift-0.5)-0.33;
    vec3 eye = vec3(dx,1.29+0.044*cos(2.0*t),0.0);
    float yaw = 0.307-0.052*cos(turnA)+0.241*sin(turnA);
    vec3 fwd = normalize(vec3(yaw,-0.067+0.041*cos(2.0*turnA),1.0));
    vec3 right = normalize(cross(vec3(0.0,1.0,0.0),fwd));
    vec3 ray = normalize(fwd*0.896+right*xy.x+cross(fwd,right)*xy.y);
    vec3 sun = normalize(vec3(0.639,0.022,1.0));
    vec3 sky = evalCoveSky(ray,sun);
    if (ray.y<0.27 && ray.y> -0.026) { sky = offshore(ray,sky,t); }
    float streak = mineral(vec2(ray.x*3.19+0.03*sin(t),ray.y*77.0+0.084*cos(t))).x;
    float sheen = bell((ray.x-0.532)*6.2)*(0.313+0.961*streak);
    vec3 seaway = vec3(0.111,0.153,0.206)*(0.57+0.92*streak)+sheen*vec3(0.31,0.197,0.099);
    vec3 back = mix(seaway,sky,smoothstep(-0.025,-0.021,ray.y));
    vec3 col = back;
    float shore = 92.0;
    if (ray.y< -0.022) {
        float a = max(0.81,(eye.y-0.168)/(-ray.y));
        float b = min(92.0,(eye.y+0.621)/(-ray.y));
        for (int i = 0; i<10; i++) {
            float mid = 0.5*(a+b);
            vec3 testP = eye+ray*mid;
            if (testP.y>beachSample(testP.xz,scroll)) { a = mid; } else { b = mid; }
        }
        if (eye.y+b*ray.y<=beachSample(eye.xz+ray.xz*b,scroll)) { shore = b; }
    }
    vec4 hit = traceRift(eye,ray,min(shore,36.0),scroll);
    float ocean = min(93.0,min(hit.w,shore)+0.001);
    if (ray.y< -0.026) { ocean = traceSurf(eye,ray,ocean,scroll,t); }
    float depth = min(ocean,min(hit.w,shore));
    vec3 p = eye+ray*depth;
    if (depth<91.0) {
        if (hit.w<=depth) {
            col = basaltLight(p+vec3(0.0,0.0,scroll),hit.xyz,ray,sun,depth);
        } else if (ocean<=depth) {
            col = shadeSurf(p,ray,scroll,t,sun);
        } else {
            col = shadeSand(p,normalize(vec3(0.065,1.0,0.0)),ray,scroll,t,sun);
        }
        float lowMist = exp(-max(p.y,0.0)*0.43);
        float fog = 1.0-exp(-max(0.0,depth-3.51)*(0.003+0.012*mist)*(0.46+0.54*lowMist));
        vec3 haze = vec3(0.136,0.205,0.286)+vec3(0.311,0.138,0.053)*pow(sat(dot(sun,ray)),18.0);
        col = mix(col,haze,fog);
        float edge = smoothstep(16.0,41.0,depth);
        if (hit.w<=depth) { edge = smoothstep(27.0,36.0,depth); }
        col = mix(col,back,edge);
    }
    // Wind-blown spray in a shallow layer above the water. Each step
    // accounts for the length of the visible ray inside the cove.
    if (ray.y<0.15 && eye.x+max(0.0,ray.x)*min(19.0,depth)>0.51) {
        float path = min(19.0,depth);
        float tau = 0.0;
        for (int i = 0; i<6; i++) {
            vec3 q = eye+vec3(0.0,0.0,scroll)+ray*((float(i)+0.53)*path/6.0);
            float wave = mineral(vec2(0.13*q.x+0.075*sin(t*2.0),q.z*0.125+0.07*cos(t))).x;
            float spray = smoothstep(0.38,0.81,wave)*smoothstep(0.51,2.87,q.x);
            tau += spray*bell((q.y-0.04)/(0.41+0.39*wave));
        }
        vec3 halo = vec3(0.221,0.302,0.41)+vec3(0.691,0.392,0.146)*pow(sat(dot(ray,sun)),22.0);
        col = mix(col,halo,1.0-exp(-mist*0.011*path*tau));
    }
    return vec4(max(col,vec3(0.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

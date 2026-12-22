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
uniform float aperture;
uniform float sway;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D peakTex;
uniform highp sampler2D crestTex;
uniform highp sampler2D cloudTex;
uniform highp sampler2D vaporTex;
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

vec3 reciprocal(vec3 d) {
    return (2.0*step(vec3(0.0),d)-vec3(1.0))/max(abs(d),vec3(0.000001));
}
vec2 clipSlabs(vec3 o, vec3 d, vec3 ext, vec2 span) {
    vec3 inv = reciprocal(d);
    vec3 a = (-ext-o)*inv;
    vec3 b = (ext-o)*inv;
    vec3 enter = min(a,b);
    vec3 leave = max(a,b);
    return vec2(max(max(enter.x,enter.y),max(enter.z,span.x)),min(min(leave.x,leave.y),min(leave.z,span.y)));
}

// Break the rounded cobbles along three joint planes.
vec3 facets(vec3 q) {
    return vec3(q.x+0.77*q.y+0.131*q.z,q.y-0.739*q.z-0.413*q.x,q.z-0.557*q.x+0.73*q.y);
}
vec3 widths(float key) {
    float shift = 0.151*fract(key);
    return vec3(0.837+shift,0.923-0.619*shift,1.016-shift);
}
// The lip can curl back over the mouth. Test both crossings of the flared sheet.
float ruffledOrchidPetalCutout(vec2 st, float seed) {
    float u = sat((st.y+1.0)*0.5);
    float flare = 0.067+0.431*sq(u)+0.339*u;
    float ruffle = (0.043*sin(u*8.0+seed*11.3)+0.031*cos(u*15.0-seed*7.1))*smoothstep(0.28,0.92,u);
    float tip = 0.069*sin(st.x*13.0+seed*6.2831853)+0.033*sin(st.x*21.3+seed*3.71);
    float border = 0.897+tip-0.119*sq(st.x)-st.y;
    return min(flare+ruffle-abs(st.x),min(border,st.y+1.0));
}

float flutedSheet(vec3 o, vec3 d, float seed, vec2 span) {
    vec3 p = o+span.x*d;
    float a = 0.413*sq(d.y)+0.201*sq(d.x);
    float b = 0.413*(p.y+1.0)*d.y+0.201*p.x*d.x-0.5*d.z;
    float c = 0.413*sq(p.y+1.0)+0.201*sq(p.x)-0.841-p.z;
    float disc = b*b-a*c;
    if (disc<=0.0) { return 1000.0; }
    float safe = -b-(step(0.0,b)*2.0-1.0)*sqrt(disc);
    float nearest = 1000.0;
    for (int passId = 0; passId<2; passId++) {
        float dist = c/safe;
        if (passId==1) {
            if (abs(a)<0.0000001) { continue; }
            dist = safe/a;
        }
        float hit = span.x+dist;
        if (hit<span.x-0.00001 || hit>=min(nearest,span.y+0.00001)) { continue; }
        vec2 uv = p.xy+d.xy*dist;
        if (ruffledOrchidPetalCutout(uv,seed)>0.0) { nearest = hit; }
    }
    return nearest;
}
// Recover the local parabola from the endpoints and midpoint. Each chord
// is clipped to a narrow axial slab before solving its circular cross section.
float fiber(vec3 o, vec3 d, vec4 arc, vec2 span, float key) {
    float nearest = 1000.0;
    for (int k = 0; k<4; k++) {
        float y = -1.0+0.5*float(k);
        vec2 offset = arc.xy*(1.0-y*y);
        vec2 slope = -arc.xy*(2.0*y+0.5)/arc.z;
        vec2 p = o.xz-offset-(o.y-y*arc.z)*slope;
        vec2 v = d.xz-d.y*slope;
        // Solve a conic frustum over each chord, with identical radii at the joins.
        float flare = 0.0;
        if (key>2.5 && key<3.0) { flare = 0.359*arc.w; }
        float slopeR = flare*(0.625+0.5*y)/arc.z;
        float startR = arc.w+flare*sq(0.5*y+0.5);
        float R = startR+(o.y-y*arc.z)*slopeR;
        float dr = d.y*slopeR;
        float aa = dot(v,v)-dr*dr;
        float inv = (step(0.0,d.y)*2.0-1.0)/max(0.0000001,abs(d.y));
        float head = (y*arc.z-o.y-0.003*arc.w)*inv;
        float tail = ((y+0.5)*arc.z-o.y+0.003*arc.w)*inv;
        float lo = max(span.x,min(head,tail));
        float hi = min(span.y,max(head,tail));
        if (lo>=hi) { continue; }
        vec2 base = p+v*lo;
        float rad = R+dr*lo;
        float c = dot(base,base)-rad*rad;
        if (c<=0.0) { nearest = min(nearest,lo); continue; }
        float b = dot(base,v)-rad*dr;
        float disc = b*b-aa*c;
        if (disc<=0.0) { continue; }
        float denom = sqrt(disc)-b;
        if (denom>0.0 && c<(hi-lo)*denom) { nearest = min(nearest,lo+c/denom); }
    }
    return nearest;
}

// A wrack frond drapes back down toward the pool on either side of its arch.
float wrack(vec3 p, vec3 d, vec2 span, float seed) {
    vec3 q = p+d*span.x;
    float b = q.y*d.y+0.5*d.z;
    float c = q.y*q.y+q.z-0.841;
    float a = d.y*d.y;
    float disc = b*b-a*c;
    if (disc<=0.0) { return 1000.0; }
    float safe = -b-(step(0.0,b)*2.0-1.0)*sqrt(disc);
    float nearest = 1000.0;
    for (int k = 0; k<2; k++) {
        float dt = c/safe;
        if (k==1) {
            if (a<0.0000001) { continue; }
            dt = safe/a;
        }
        float t = dt+span.x;
        if (t<span.x || t>=min(nearest,span.y)) { continue; }
        vec2 st = q.xy+dt*d.xy;
        float mid = 0.271*sin(st.y*5.33+seed*12.0);
        float width = (0.601+0.123*sin(st.y*17.3+seed*0.737))*sqrt(max(0.0,1.0-st.y*st.y));
        if (abs(st.x-mid)<width) { nearest = t; }
    }
    return nearest;
}
vec4 trace(vec3 eye, vec3 ray, int row, float start, float limit, ivec2 sunCell) {
    vec4 best = vec4(limit,-1.0,limit,-1.0);
    vec3 dir = ray;
    vec2 slope = dir.xy/max(vec2(0.000001),abs(dir.xy)+vec2(max(dir.z,0.0)));
    ivec2 cell = clamp(ivec2((slope+vec2(1.0))*vec2(48.0,32.0)),ivec2(0),ivec2(95,63));
    if (row == 128) { cell = sunCell; }
    for (int g = 0; g<8; g++) {
        vec4 bits = texelFetch(binsTex,cell+ivec2(96*g,row),0);
        if (dir.z<=0.0 && row<128) { bits = vec4(16777215.0); }
        if (dot(bits,vec4(1.0))<0.5) { continue; }
        for (int lane = 0; lane<4; lane++) {
            uint mask = uint(bits[lane]);
            for (int j = 0; j<24; j++) {
                if (mask==0u) { break; }
                uint first = mask & (~mask+1u);
                mask = mask & (mask-1u);
                int i = 96*g+24*lane+int(floatBitsToUint(float(first))>>23u)-127;
                vec4 center = texelFetch(boundsTex,ivec2(0,i),0);
                vec3 rel = eye-center.xyz;
                vec3 box = texelFetch(boundsTex,ivec2(1,i),0).xyz;
                vec2 test = clipSlabs(rel,ray,box,vec2(start,best.z));
                if (test.y<=test.x) { continue; }
                vec4 u = texelFetch(poseTex,ivec2(1,i),0);
                vec4 v = texelFetch(poseTex,ivec2(2,i),0);
                vec4 w = texelFetch(poseTex,ivec2(3,i),0);
                vec3 o = vec3(dot(rel,u.xyz),dot(rel,v.xyz),dot(rel,w.xyz));
                vec3 d = vec3(dot(ray,u.xyz),dot(ray,v.xyz),dot(ray,w.xyz));
                vec3 extent = vec3(u.w,v.w,w.w);
                vec2 slab = clipSlabs(o,d,extent,vec2(start,best.z));
                if (slab.x>=slab.y) { continue; }
                vec3 p = o/extent;
                vec3 delta = d/extent;
                float t = slab.x;
                if (center.w<1.0) {
                    t = flutedSheet(p,delta,center.w,slab);
                } else if (center.w>=2.0 && center.w<4.0) {
                    vec4 arc = texelFetch(poseTex,ivec2(4,i),0);
                    t = fiber(o,d,arc,slab,center.w);
                } else if ((center.w>=5.0 && center.w<6.0) || center.w>=7.0) {
                    t = wrack(p,delta,slab,center.w);
                } else {
                    if (center.w>=6.0 && center.w<7.0) {
                        slab = clipSlabs(facets(p),facets(delta),widths(center.w),slab);
                        if (slab.x>=slab.y) { continue; }
                        t = slab.x;
                    }
                    float aa = max(dot(delta,delta),0.0000001);
                    float mid = -dot(p,delta)/aa;
                    vec3 radial = p+mid*delta;
                    float gap = 1.0-dot(radial,radial);
                    if (gap<=0.0) { continue; }
                    float dt = sqrt(gap/aa);
                    t = max(t,mid-dt);
                    if (t>=min(mid+dt,slab.y)) { continue; }
                }
                if (t<=start || t>=best.z) { continue; }
                if (t<best.x) {
                    best = vec4(t,float(i),best.x,best.y);
                    if (center.w>=1.0 || row!=0) { best.z = best.x; best.w = -1.0; }
                } else {
                    best.z = t;
                    best.w = float(i);
                }
            }
        }
    }
    return best;
}
vec3 sun() { return normalize(vec3(0.611,0.231,1.0)); }
vec3 camera() {
    float t = 6.28318530718*fract(time);
    return vec3(0.481*(travel-0.5)-0.067,0.496+0.311*(altitude-0.5)+0.041*cos(t),0.691*(approach-0.5)-0.231);
}
vec3 viewRay(vec2 uv) {
    float portrait = 1.0-smoothstep(0.67,1.471,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.53);
    float t = 6.28318530718*fract(time);
    film = turn(film,0.014*sway*sin(t));
    vec2 yz = turn(vec2(film.y,0.941-0.251*portrait),-0.093-0.031*cos(t*2.0)-0.131*portrait);
    vec2 xz = turn(vec2(film.x,yz.y),-0.051+0.047*(travel-0.5)-0.061*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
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
// Inside a grid cell the ray cuts each bilinear patch in a quadratic.
// Use the nearer positive root, including a tangent within the interval.
float cutPatch(vec4 h, vec2 uv, vec2 vel, float height, float dy, float span) {
    if (height+dy*span>max(max(h.x,h.y),max(h.z,h.w))) { return 100.0; }
    vec2 sl = h.yz-vec2(h.x);
    float twist = h.x-h.y-h.z+h.w;
    float c = height-h.x-dot(uv,sl)-twist*uv.x*uv.y;
    if (c<=0.0) { return 0.0; }
    float m = dy-dot(vel,sl)-twist*dot(uv,vel.yx);
    float q = -twist*vel.x*vel.y;
    float disc = m*m-4.0*q*c;
    if (disc>=0.0) {
        float denom = sqrt(disc)-m;
        if (denom>0.0000001) {
            float root = 2.0*c/denom;
            if (root<=span) { return root; }
        }
    }
    return 100.0;
}

vec2 shoreHit(vec3 eye, vec3 ray, float limit, float scroll) {
    vec2 origin = (eye.xz+vec2(18.0,scroll))*12.0;
    vec2 velocity = ray.xz*12.0;
    vec2 dir = step(vec2(0.0),velocity);
    vec2 inv = (dir*2.0-vec2(1.0))/max(abs(velocity),vec2(0.0000001));
    float span = min(36.0,limit);
    float a = (eye.y-0.117)/max(0.000001,-ray.y);
    float checkTo = 0.0;
    for (int k = 0; k<184; k++) {
        if (a>=span) { break; }
        float h = eye.y+ray.y*a;
        vec2 g = origin+velocity*(a+0.00002);
        if (g.x<0.0 || g.x>=512.0) { break; }
        if (a>=checkTo-0.000001) {
            vec2 tile = floor(g*0.125);
            vec2 boundary = ((tile+dir)*8.0-origin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            float ceiling = texelFetch(peakTex,ivec2(int(tile.x),(int(tile.y)%72+72)%72),0).x;
            if (eye.y+ray.y*checkTo>ceiling) {
                a = max(a+0.000015,checkTo);
                continue;
            }
        }
        vec2 cell = floor(g);
        vec2 next = (cell+dir-origin)*inv;
        float b = min(span,min(next.x,next.y));
        ivec2 i = ivec2(int(cell.x),(int(cell.y)%576+576)%576);
        vec2 uv = origin+velocity*a-cell;
        float beach = cutPatch(texelFetch(crestTex,i+ivec2(0,576),0),uv,velocity,h,ray.y,b-a);
        float sea = cutPatch(texelFetch(crestTex,i,0),uv,velocity,h,ray.y,b-a);
        if (min(beach,sea)<99.0) { return vec2(a+min(sea,beach),step(sea,beach)); }
        a = max(a+0.000015,b);
    }
    return vec2(100.0,0.0);
}

float heightAt(vec2 p, float zScroll, int band) {
    vec2 q = (p+vec2(18.0,zScroll))*12.0;
    q.x = clamp(q.x,0.0,511.999);
    q.y = wrapMod(q.y,576.0);
    vec4 h = texelFetch(crestTex,ivec2(q)+ivec2(0,band),0);
    vec2 f = fract(q);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
float surfHeight(vec2 xz, float scroll) { return heightAt(xz,scroll,0); }
float beachHeight(vec2 xz, float scroll) { return heightAt(xz,scroll,576); }
vec3 openSky(vec2 slope) {
    vec2 grid = vec2(816.0,336.0);
    vec2 q = (slope+vec2(1.205,0.017))/vec2(2.41,0.963)*grid-vec2(0.5);
    vec2 pt = clamp(q,vec2(0.0),grid-vec2(1.001));
    ivec2 i = ivec2(pt);
    vec2 f = fract(pt);
    vec3 a = mix(texelFetch(cloudTex,i,0),texelFetch(cloudTex,i+ivec2(1,0),0),f.x).rgb;
    vec3 b = mix(texelFetch(cloudTex,i+ivec2(0,1),0),texelFetch(cloudTex,i+ivec2(1),0),f.x).rgb;
    return mix(a,b,f.y);
}

vec3 horizon(vec3 eye, vec3 ray) {
    vec2 slope = ray.xy/max(0.071,ray.z);
    vec3 color = openSky(slope);
    if (slope.y>0.319) { return color; }
    for (int i = 0; i<3; i++) {
        float j = float(i);
        float z = 116.1-36.0*j;
        float x = eye.x+slope.x*(z-eye.z);
        float y = (eye.y+slope.y*(z-eye.z))/z;
        float u = x*(0.019+0.031*j)+0.193+1.79*j;
        float id = hashCell(vec2(floor(u),312.0+j));
        float frac = fract(u)-0.413-0.239*id;
        float bare = fbm(vec2(x*0.337,71.3+j*4.21));
        float swell = 0.41+0.59*smoothstep(0.187,0.719,id);
        float summit = swell* (0.013+0.089*id)*(1.11-0.237*j)*bell(frac*(4.21+0.43*id));
        float top = summit+0.057*(bare-0.577)+0.027*(1.0-j);
        if (j<0.5) { top += 0.043*bell((slope.x-0.334)*5.61); }
        float tree = fract(x*2.191);
        float height = 0.0027+0.0061*hashCell(vec2(floor(2.191*x),j));
        float pine = height*(1.0-abs(2.0*tree-1.0));
        pine *= 0.317+1.339*noise2(vec2(0.739*x,13.0));
        top += 0.031*(fbm(vec2(x*0.119+11.43*j,y*6.919))-0.591);
        float under = top+pine-y;
        if (under< -0.001) { continue; }
        vec3 rock = mix(vec3(0.121,0.077,0.141),vec3(0.037,0.024,0.054),0.5*j);
        float face = noise2(vec2(1.491*x+19.71*y,y*41.93));
        rock *= 0.519+0.327*face+0.767*sat(frac*3.13);
        float spray = 0.21*fbm(vec2(x*0.141+0.71*sin(6.28318530718*fract(time)),y*121.3));
        float mist = sat(0.131+0.221*(2.0-j)+exp(-31.0*max(0.0,y))*(0.367+0.433*veil+1.419*spray));
        rock = mix(rock,vec3(0.497,0.311,0.437),mist);
        color = mix(color,rock,smoothstep(-0.001,0.002,under));
    }
    float surf = exp(-sq(slope.y*37.0));
    return mix(color,vec3(0.627,0.411,0.566),0.573*surf);
}
vec2 volumeAt(vec3 p) {
    vec3 q = min(fract(p)*64.0,vec3(63.99991));
    float z = floor(q.z);
    vec2 tile = vec2(z-8.0*floor(z/8.0),floor(z/8.0));
    vec2 coord = q.xy+tile*65.0;
    ivec2 i = ivec2(coord);
    vec2 u = fract(coord);
    vec4 a = mix(texelFetch(vaporTex,i,0),texelFetch(vaporTex,i+ivec2(1,0),0),u.x);
    vec4 b = mix(texelFetch(vaporTex,i+ivec2(0,1),0),texelFetch(vaporTex,i+ivec2(1,1),0),u.x);
    vec4 f = mix(a,b,u.y);
    return mix(f.xz,f.yw,fract(q.z));
}
vec3 tidalRock(vec3 p, vec3 n, vec3 ray, float key, float light) {
    vec2 grain = volumeAt(p*1.73);
    vec2 chip = volumeAt(p*7.11+vec3(0.133*grain.x));
    vec2 dust = volumeAt(p*27.71);
    float strata = grain.x;
    float fine = sat(0.517+1.97*(chip.x-0.5));
    float slip = sat(0.53+0.079*grain.y);
    float pores = sat(0.43+1.611*(dust.x-0.471));
    vec3 pebble = normalize(n+vec3(0.051*chip.y+0.21*(pores-0.49),0.053*dust.y+0.63*(fine-0.49),0.079*grain.y));
    vec3 reflection = reflect(ray,pebble);
    float fres = pow(1.0-sat(-dot(ray,pebble)),3.0);
    float wet = sat(0.67+slip-1.391*p.y);
    float moss = smoothstep(0.491,0.751,strata+0.233*pebble.y+0.071*slip);
    vec3 basalt = vec3(0.064,0.039,0.083)*(0.43+0.891*strata);
    vec3 kelp = mix(vec3(0.061,0.021,0.011),vec3(0.194,0.117,0.043),step(6.47,key));
    vec3 stone = mix(basalt,kelp,moss)*(0.511+0.739*fine+0.53*pores);
    stone *= 0.226+0.421*sat(pebble.y)+0.337*sat(dot(pebble,sun()))*light;
    float glint = pow(sat(dot(reflection,sun())),51.0);
    stone += vec3(0.291,0.204,0.337)*(0.071+fres)*wet*sat(reflection.y);
    stone += vec3(0.981,0.591,0.461)*wet*(glint+0.291*pow(pores,7.0))*light;
    return stone*(0.613+0.39*smoothstep(0.027,0.121,p.y));
}
vec4 ruffledOrchidNormalAndRim(vec3 baseN, vec3 uAxis, vec3 wAxis, vec2 st, float seed) {
  float u = clamp((st.y + 0.95) * 0.52, 0.0, 1.0);
  float flareW = 0.22 + 0.86 * pow(sin(u * 2.55), 0.72);
  float edgeProx = smoothstep(0.52, 1.0, abs(st.x) / max(0.08, flareW));
  float fluteWave = cos(st.x * 12.0 + sin(u * 9.0 + seed * 6.28) * 1.4);
  float frillCurl = sin(u * 11.0 + abs(st.x) * 16.0 + seed * 9.1) * edgeProx;
  vec3 n = normalize(baseN + uAxis * (0.117 * fluteWave + 0.167 * frillCurl) + wAxis * (0.18 * frillCurl));
  // Thin crystal-glass rim iridescence + dewdrop edge sparkle along crinkled outer edge
  float marginGlow = clamp(edgeProx * edgeProx + smoothstep(0.72, 0.96, u) * 0.65, 0.0, 1.0);
  return vec4(n,marginGlow);
}

vec4 nacre(vec3 eye, vec3 ray, vec2 hit) {
    vec3 p = eye+ray*hit.x;
    float sunlit = transmission(p);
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

    vec3 grad = st / size;
    vec3 normal = normalize(grad.x * u.xyz + grad.y * v.xyz + grad.z * w.xyz);
    float ndv = sat(abs(dot(normal, ray)));
    float fresnel = pow(1.0 - ndv, 2.4);

    if ((key>=5.0 && key<6.0) || key>=7.0) {
        float mid = 0.271*sin(st.y*5.33+key*12.0);
        float roll = st.x-mid;
        vec3 blade = normalize(w.xyz+v.xyz*(2.0*st.y*size.z/size.y)+u.xyz*(0.379*roll+0.421*sin(roll*11.41+st.y)));
        float fiberLight = 0.5+0.5*cos(49.71*roll+1.471*st.y);
        float wet = pow(1.0-sat(abs(dot(ray,blade))),3.1);
        float rim = pow(sat(dot(sun(),reflect(ray,blade))),23.0);
        vec3 amber = mix(vec3(0.051,0.012,0.013),vec3(0.113,0.099,0.021),fract(key));
        return vec4(amber*(0.391+0.323*st.y+0.217*fiberLight+0.497*bell(roll*23.0))+vec3(0.761,0.443,0.317)*(rim+0.317*wet),1.0);
    }
    if (key>=6.0) {
        vec3 clip = facets(st);
        vec3 weight = smoothstep(vec3(-0.131),vec3(0.0),abs(clip)-widths(key));
        vec3 signs = (2.0*step(vec3(0.0),clip)-vec3(1.0))*weight;
        vec3 n = st*0.491+signs.x*vec3(1.0,0.77,0.131)+signs.y*vec3(-0.413,1.0,-0.739)+signs.z*vec3(-0.557,0.73,1.0);
        n = n/size;
        vec3 facet = normalize(u.xyz*n.x+v.xyz*n.y+w.xyz*n.z);
        return vec4(tidalRock(p,facet,ray,key,sunlit),1.0);
    }
    if (key>=4.0) {
        vec3 pollen = vec3(4.61,2.19,0.217)*(0.29+0.781*sat(normal.y)+fresnel);
        pollen += vec3(1.17,0.47,0.16)*noise2(st.xy*11.71);
        return vec4(pollen,1.0);
    }
    if (key>=3.0) {
        return vec4(mix(vec3(1.173,0.461,0.173),vec3(2.139,1.143,0.479),fresnel),1.0);
    }
    if (key>=2.0) {
        vec4 arc = texelFetch(poseTex,ivec2(4,i),0);
        float spine = clamp(q.y/arc.z,-1.0,1.0);
        vec2 off = q.xz-arc.xy*(1.0-spine*spine);
        float slope = 2.0*spine*dot(off,arc.xy)/arc.z;
        slope -= step(2.5,key)*length(off)*0.359*arc.w*(0.5+0.5*spine)/arc.z;
        vec3 curved = normalize(u.xyz*off.x+w.xyz*off.y+v.xyz*(slope+0.000001));
        float glint = pow(1.0-sat(abs(dot(ray,curved))),2.3);
        float flute = 0.5+0.5*cos(atan(off.x,off.y+0.0001)*13.0+p.y*1.731);
        float fleck = noise2(p.xy*49.71);
        float mottling = noise2(p.yz*13.31);
        float tint = sat(key-1.979+st.y*0.25);
        vec3 stem = mix(vec3(0.013,0.023,0.019),vec3(0.097,0.043,0.031),tint);
        return vec4(stem*(0.531+flute)*(0.131+0.91*fleck+mottling)+vec3(0.143,0.091,0.159)*glint,1.0);
    }
    if (key>=1.0) {
        float rib = 0.5+0.5*cos(atan(st.x,st.z+0.0001)*13.0+st.y*0.631);
        vec3 calyx = mix(vec3(0.017,0.019,0.011),vec3(0.191,0.077,0.061),smoothstep(-0.867,0.731,st.y));
        float vein = 0.337+0.541*rib+0.269*noise2(st.xy*6.39);
        return vec4(calyx*vein+vec3(0.213,0.089,0.117)*fresnel,1.0);
    }
    vec3 axis = vec3(-0.402*st.x/size.x,-0.826*(st.y+1.0)/size.y,1.0/size.z);
    vec3 base = normalize(axis.x*u.xyz+axis.y*v.xyz+axis.z*w.xyz);
    vec4 crimp = ruffledOrchidNormalAndRim(base,u.xyz,w.xyz,st.xy,key);
    float edge = ruffledOrchidPetalCutout(st.xy,key);
    float rim = exp(-abs(edge)*61.41);
    float radial = sat(0.5+0.5*st.y);
    float thin = 0.067+0.431*sq(radial)+0.339*radial;
    float chord = st.x/thin;
    float silk = noise2(vec2(chord*89.1,st.y*4.71));
    float warp = sin(st.y*4.9+key)*0.021+0.007*silk+0.031*sin(4.19*chord+radial*7.1+key);
    float flute = 0.5+0.5*cos(19.73*(chord+warp));
    float fine = 0.5+0.5*sin(68.97*(chord+warp)+1.71*flute);
    float line = pow(flute,9.0);
    float facing = sat(abs(dot(crimp.xyz,ray)));
    float fres = pow(1.0-facing,2.4);
    float burn = bell((radial-0.409)*5.77)*bell(chord*2.39);
    float fleck = pow(noise2(st.xy*vec2(71.17,93.17)+vec2(key*17.0)),6.0);
    float sparkle = pow(noise2(st.xy*vec2(29.31,39.77)+vec2(key*37.0)),8.0);
    vec3 fire = vec3(5.319,2.117,0.413)*burn*(0.511+0.789*aperture);
    vec3 tissue = mix(vec3(0.271,0.061,0.079),vec3(0.601,0.279,0.351),radial);
    tissue = mix(vec3(0.071,0.039,0.027),tissue,smoothstep(0.0,0.41,radial));
    vec3 opal = vec3(0.597,0.451,0.871)+0.417*sin(vec3(0.9,2.7,4.6)+vec3(9.5*fres+key*3.0+0.831*flute));
    vec3 color = (tissue+fire)*(0.46+0.59*sunlit+0.191*fine)*(0.597+0.36*silk+0.223*flute);
    color *= 1.0-0.483*line;
    color += opal*(0.041+0.251*fres+0.147*crimp.w)*(0.193+0.801*radial);
    color += (opal+vec3(0.217,0.121,0.073))*(0.613*rim+fleck*0.531+sparkle*0.907)*radial;
    float pearl = bell((flute-0.419)*9.3)*smoothstep(0.23,0.91,radial)*crimp.w;
    color += vec3(0.371,0.731,0.853)*pearl*(0.183+sparkle);
    vec3 iridescence = mix(vec3(0.131,0.771,1.171),vec3(0.791,0.391,1.171),flute);
    color += iridescence*(0.319+0.741*fres+0.431*silk)*rim*smoothstep(0.53,0.93,radial);
    return vec4(color,clamp(1.071-0.421*radial+0.319*fres+0.141*line,0.38,1.0));
}
vec3 lagoon(vec3 eye, vec3 ray, float t, vec2 wave) {
    vec3 p = eye+ray*wave.x;
    vec2 xz = p.xz;
    float h = surfHeight(xz,0.0);
    float soil = beachHeight(xz,0.0);
    vec2 e = vec2(0.043,0.0);
    vec2 gradient = vec2(surfHeight(xz-e,0.0)-surfHeight(xz+e,0.0),surfHeight(xz-e.yx,0.0)-surfHeight(xz+e.yx,0.0))/0.086;
    float rough = noise2(xz*vec2(11.31,22.71)+vec2(0.237*cos(t),0.477*sin(t)));
    float grain = noise2(xz*vec2(21.31,61.07)+vec2(0.091*sin(t),0.59*cos(t)));
    vec3 n = normalize(vec3(gradient.x*0.397+0.039*(grain-0.5),1.0,gradient.y*0.491+0.067*(rough-0.5)));
    vec3 d = reflect(ray,n);
    vec2 slope = d.xy/max(0.071,d.z);
    vec3 image = openSky(slope);
    image = mix(image,vec3(0.441,0.297,0.429),0.801*bell(slope.y*8.49));
    vec3 mirror = eye;
    mirror.y = 0.062-eye.y;
    vec3 bounce = vec3(ray.x,-ray.y,ray.z);
    float start = max(0.0,(eye.y-0.031)/max(-ray.y,0.0001));
    if (start<23.0) {
        bounce = normalize(bounce+vec3(0.033*n.x,0.31*n.z+0.031*(grain-0.5),0.0));
        vec4 other = trace(mirror,bounce,64,start,46.0,ivec2(0));
        if (other.y>=0.0) {
            vec4 specimen = nacre(mirror,bounce,other.xy);
            image = mix(image,specimen.rgb,specimen.w*(1.0-smoothstep(14.0,23.0,start)));
        }
    }
    float fres = pow(1.0-sat(-dot(n,ray)),3.17);
    float clear = smoothstep(-0.003,0.027,h-soil);
    vec3 mud = vec3(0.081,0.04,0.067)*(0.431+0.519*grain);
    vec3 water = mix(mud,image,0.123+0.591*fres+0.103*clear);
    float path = bell((d.x/max(d.z,0.01)-0.761)*11.87);
    float fire = path*bell((d.y-0.167)*8.021)*pow(sat(0.271+grain+0.213*rough),9.0);
    water += vec3(3.511,1.411,0.521)*fire;
    float cap = h-0.016*cos(t);
    float foam = smoothstep(0.031,0.054,cap-0.177*gradient.y+0.013*(rough-0.5));
    float current = 0.5+0.5*cos(1.671*p.z+0.229*p.x+2.0*t+1.711*rough);
    float lace = smoothstep(0.29,0.79,grain+0.491*current-0.221);
    float breaker = foam*(0.131+0.881*lace)*smoothstep(1.83,5.73,p.z)*(1.0-smoothstep(8.3,19.3,p.z));
    water += vec3(0.719,0.551,0.661)*breaker*(0.361+grain);
    return water;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float t = 6.28318530718*fract(time);
    vec4 hit = trace(eye,ray,0,0.001,141.0,ivec2(0));
    vec2 wave = vec2(100.0,0.0);
    if (ray.y< -0.004) { wave = shoreHit(eye,ray,min(hit.x,35.0),0.0); }
    vec3 c = vec3(0.0);
    float depth = hit.x;
    if (wave.x<min(hit.x,99.0)) {
        c = lagoon(eye,ray,t,wave);
        depth = wave.x;
    } else if (hit.y>=0.0) {
        vec4 specimen = nacre(eye,ray,hit.xy);
        c = specimen.rgb;
        if (specimen.w<0.999) {
            vec3 through = vec3(0.0);
            if (hit.w>=0.0) { through = nacre(eye,ray,hit.zw).rgb; }
            else { through = openSky(ray.xy/max(ray.z,0.031)); }
            c = mix(through*vec3(1.113,0.763,1.034),c,specimen.w);
        }
    } else {
        c = horizon(eye,ray);
        if (ray.y<0.0) { c *= 1.0-0.339*smoothstep(0.0,0.021,-ray.y); }
        return vec4(c,depth);
    }
    float air = (1.0-exp(-sq(depth*0.041)))*(0.59+0.421*veil);
    return vec4(mix(c,vec3(0.511,0.321,0.471),air),depth);
}

void main() { fragColor = draw(v_texCoord); }

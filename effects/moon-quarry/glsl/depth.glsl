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
uniform float orbHeight;
uniform float orbit;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D landTex;
uniform highp sampler2D peakTex;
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

float tau() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }

vec3 camera() {
    float a = tau();
    return vec3(2.631*(travel-0.5)+0.451*sin(2.0*a),1.071+1.141*altitude,3.271*(approach-0.5));
}
vec3 source() {
    return vec3(0.513,4.141+1.971*orbHeight,13.1);
}
vec3 viewRay(vec2 uv) {
    float phase = tau();
    float tall = 1.0-smoothstep(0.61,1.37,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.201);
    film = turn(film,0.017*sin(phase)+0.017*sin(3.0*phase));
    vec3 offset = source()-camera();
    float yaw = atan(offset.x,offset.z)-0.193+0.211*tall+0.045*sin(phase)+0.057*sin(2.0*phase);
    float pitch = atan(offset.y,length(offset.xz))-0.117-0.051*tall;
    vec2 yz = turn(vec2(film.y,0.989-0.369*tall),-pitch);
    vec2 xz = turn(vec2(film.x,yz.y),-yaw);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float polarity(float x) { return 2.0*step(0.0,x)-1.0; }

vec3 reciprocal(vec3 ray) {
    vec3 direction = 2.0*step(vec3(0.0),ray)-vec3(1.0);
    return direction/max(abs(ray),vec3(0.0000001));
}

// Transform into crystal coordinates before clipping. Each cut removes
// a pair of opposing corners. The same planes give the normals at the hit.
vec3 cutA(float k) { return vec3(1.0,0.193*k,0.83); }
vec3 cutB(float k) { return vec3(-0.78,0.127*k,1.0); }
vec3 cutC(float k) { return vec3(0.63*k,1.0,-0.97); }
vec3 cutD(float k) { return vec3(-0.41,1.0,0.91); }
vec3 cutE(float k) { return vec3(1.0,-1.0,0.29*k); }
vec3 cutF(float k) { return vec3(0.88,0.86,-0.19*k); }

vec3 limitsA(float k, float blocky) {
    return vec3(1.21+0.17*k,1.32-0.19*k,1.28+0.23*k)+vec3(0.391,0.397,0.711)*blocky;
}
vec3 limitsB(float k, float blocky) {
    return vec3(1.42-0.21*k,1.19+0.19*k,1.22-0.11*k)+vec3(0.771,0.791,0.633)*blocky;
}

vec2 clipSlabs(vec3 o, vec3 d, vec3 ext, vec2 span) {
    vec3 inv = reciprocal(d);
    vec3 a = (-ext-o)*inv;
    vec3 b = (ext-o)*inv;
    vec3 enter = min(a,b);
    vec3 leave = max(a,b);
    return vec2(max(max(enter.x,enter.y),max(enter.z,span.x)),min(min(leave.x,leave.y),min(leave.z,span.y)));
}
vec3 axesA(vec3 q, float k) {
    return vec3(dot(cutA(k),q),dot(cutB(k),q),dot(cutC(k),q));
}
vec3 axesB(vec3 q, float k) {
    return vec3(dot(cutD(k),q),dot(cutE(k),q),dot(cutF(k),q));
}
// Cut fissures into the solid after analytic clipping. The interval
// bounds the search even for a grazing ray through a narrow chip.
vec3 facets(vec3 p) {
    return vec3(dot(p,vec3(1.91,-0.31,0.57)),dot(p,vec3(0.51,1.37,0.47)),dot(p,vec3(-0.91,0.69,2.11)));
}
float chisel(vec3 q, float k) {
    vec3 p = q+vec3(k,0.411*k,-0.731*k);
    vec3 a = abs(fract(facets(p))-vec3(0.5));
    float ridge = max(a.x,max(a.y,a.z));
    vec3 b = abs(fract(4.37*p.zxy+1.61*a)-vec3(0.5));
    float seam = min(b.x,min(b.y,b.z));
    return 0.009+0.149*ridge+0.119*seam+0.183*max(0.0,0.161-abs(a.x-a.y));
}
float relief(vec3 q, float k) {
    vec3 r = max(abs(q),max(abs(axesA(q,k))/limitsA(k,0.0),abs(axesB(q,k))/limitsB(k,0.0)));
    return max(r.x,max(r.y,r.z))-1.0+chisel(q,k);
}
// Walk the ray between creases of the folded coordinates. While those
// slopes are fixed, the active support planes bound the largest facets
// from below. The seam can close from either side of each groove.
float nearestCut(vec3 v) { return min(v.x,min(v.y,v.z)); }
vec2 leading(vec3 p, vec3 slope) {
    vec3 x = abs(p);
    if (x.x>=max(x.y,x.z)) { return vec2(x.x,polarity(p.x)*slope.x); }
    if (x.y>=x.z) { return vec2(x.y,polarity(p.y)*slope.y); }
    return vec2(x.z,polarity(p.z)*slope.z);
}
float crag(vec3 o, vec3 d, float k, vec2 span) {
    vec3 u = facets(d);
    vec3 delta = reciprocal(u);
    vec3 offsets = vec3(k,0.411*k,-0.731*k);
    vec3 da = axesA(d,k)/limitsA(k,0.0);
    vec3 db = axesB(d,k)/limitsB(k,0.0);
    float speed = max(length(d),0.0001);
    float eps = 0.000012/speed;
    vec3 entry = o+d*span.x;
    float t = 0.0;
    for (int j = 0; j<96; j++) {
        vec3 q = entry+d*t;
        vec3 p = q+offsets;
        vec3 m = facets(p);
        vec3 f = fract(m)-vec3(0.5);
        vec3 a = abs(f);
        vec3 slope = u*(2.0*step(vec3(0.0),f)-vec3(1.0));
        vec3 nextFold = (0.5*step(vec3(0.0),u)-0.5*fract(2.0*m))*delta;
        float stopAt = nearestCut(nextFold+vec3(1000000.0)*(vec3(1.0)-step(vec3(0.0000001),abs(u))));
        vec3 b = fract(4.37*p.zxy+1.61*a+vec3(0.5));
        vec3 dbdt = 4.37*d.zxy+1.61*slope;
        vec2 plane = leading(q,d);
        vec2 pa = leading(axesA(q,k)/limitsA(k,0.0),da);
        vec2 pb = leading(axesB(q,k)/limitsB(k,0.0),db);
        if (pa.x>plane.x) { plane = pa; }
        if (pb.x>plane.x) { plane = pb; }
        vec2 ridge = leading(f,u);
        float width = a.x-a.y;
        float rate = polarity(width)*(slope.x-slope.y);
        if (rate<0.0) { stopAt = min(stopAt,-abs(width)/rate); }
        vec2 lip = vec2(0.161-abs(width),-rate);
        vec2 g = plane+vec2(-0.992,0.0)+0.149*ridge+0.183*step(0.0,lip.x)*lip;
        vec3 left = vec3(g.x)+0.119*b;
        vec3 right = vec3(g.x)+0.119*(vec3(1.0)-b);
        if (nearestCut(min(left,right))<0.000002) { return span.x+t; }
        vec3 rise = vec3(g.y)+0.119*dbdt;
        vec3 fall = vec3(g.y)-0.119*dbdt;
        float skip = nearestCut(min(left/max(vec3(0.0000001),-rise),right/max(vec3(0.0000001),-fall)));
        t += max(eps,min(stopAt,skip));
        if (t>=span.y-span.x) { break; }
    }
    return span.y;
}
vec2 trace(vec3 eye, vec3 ray, vec3 dir, int row, float limit) {
    vec2 best = vec2(limit,-1.0);
    vec2 slope = dir.xy/max(vec2(0.000001),abs(dir.xy)+vec2(max(dir.z,0.0)));
    ivec2 cell = clamp(ivec2((slope+vec2(1.0))*vec2(48.0,32.0)),ivec2(0),ivec2(95,63));
    for (int g = 0; g<9; g++) {
        vec4 bits = texelFetch(binsTex,cell+ivec2(96*g,row),0);
        if (dir.z<=0.0) { bits = vec4(16777215.0); }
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
                vec2 test = clipSlabs(rel,ray,box,vec2(0.0,best.x));
                if (test.y<=test.x) { continue; }
                vec4 u = texelFetch(poseTex,ivec2(1,i),0);
                vec4 v = texelFetch(poseTex,ivec2(2,i),0);
                vec4 w = texelFetch(poseTex,ivec2(3,i),0);
                vec3 size = max(vec3(u.w,v.w,w.w),vec3(0.0001));
                vec3 o = vec3(dot(rel,u.xyz),dot(rel,v.xyz),dot(rel,w.xyz))/size;
                vec3 d = vec3(dot(ray,u.xyz),dot(ray,v.xyz),dot(ray,w.xyz))/size;
                vec2 span = clipSlabs(o,d,vec3(1.0),vec2(0.0,best.x));
                if (span.y<=span.x) { continue; }
                float k = center.w;
                float wall = 1.0-step(288.0,float(i));
                span = clipSlabs(axesA(o,k),axesA(d,k),limitsA(k,wall),span);
                span = clipSlabs(axesB(o,k),axesB(d,k),limitsB(k,wall),span);
                if (i>=288 && i<480 && span.x>0.0 && span.x<span.y) { span.x = crag(o,d,k,span); }
                if (span.x>0.0 && span.x<span.y) { best = vec2(span.x,float(i)); }
            }
        }
    }
    return best;
}
// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
float terrain(vec3 eye, vec3 ray, float limit) {
    vec2 origin = eye.xz/0.084+vec2(319.5,85.5);
    vec2 velocity = ray.xz/0.084;
    vec2 inv = reciprocal(ray).xz*0.084;
    vec2 dir = step(vec2(0.0),velocity);
    float span = min(33.0,limit);
    float a = 0.0;
    float checkTo = 0.0;
    for (int k = 0; k<256; k++) {
        if (a>=span) { break; }
        float h = eye.y+ray.y*a;
        if (ray.y>=0.0 && h>3.34) { break; }
        vec2 g = origin+velocity*(a+0.000015);
        if (min(g.x,g.y)<0.0 || g.x>=639.0 || g.y>=511.0) { break; }
        if (a>=checkTo-0.00001) {
            vec2 tile = floor(g*0.125);
            vec2 boundary = ((tile+dir)*8.0-origin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            float ceiling = texelFetch(peakTex,ivec2(tile),0).x;
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        vec2 cell = floor(g);
        vec2 next = (cell+dir-origin)*inv;
        float b = min(span,min(next.x,next.y));
        ivec2 i = ivec2(cell);
        float h00 = texelFetch(landTex,i,0).x;
        float h10 = texelFetch(landTex,i+ivec2(1,0),0).x;
        float h01 = texelFetch(landTex,i+ivec2(0,1),0).x;
        float h11 = texelFetch(landTex,i+ivec2(1,1),0).x;
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            vec2 uv = origin+velocity*a-cell;
            vec2 sl = vec2(h10-h00,h01-h00);
            float twist = h00-h10-h01+h11;
            float c = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            float m = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            float q = -twist*velocity.x*velocity.y;
            float disc = m*m-4.0*q*c;
            if (disc>=0.0) {
                float denom = sqrt(disc)-m;
                if (denom>0.0000001) {
                    float root = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 180.0;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec3 v = source()-eye;
    float d = dot(v,ray);
    vec3 radial = v-ray*d;
    float h = 2.941*2.941-dot(radial,radial);
    float limit = 55.0;
    float index = -1.0;
    if (h>0.0 && d>0.0) {
        limit = d-sqrt(h);
        index = -2.0;
    }
    vec2 hit = trace(eye,ray,ray,0,limit);
    if (hit.y<0.0) { hit.y = index; }
    float floorD = terrain(eye,ray,hit.x);
    if (floorD<hit.x) { hit = vec2(floorD,-3.0); }
    return vec4(hit,0.0,1.0);
}

void main() { fragColor = draw(v_texCoord); }

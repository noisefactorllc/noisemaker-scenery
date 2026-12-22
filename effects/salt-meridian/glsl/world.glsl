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
uniform float fan;
uniform float sunrise;
uniform float luster;
uniform float chop;
uniform float salinity;
uniform float motes;
uniform float focus;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D soilTex;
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

vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(2.32*(travel-0.5)+0.62*sin(phase*2.0),0.54+0.88*altitude+0.32*sq(sin(phase)),4.22*(approach-0.5));

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.036*sin(2.0*phase+0.41));
    vec2 yz = turn(vec2(film.y,0.88),-(0.013+0.062*fan));
    vec2 xz = turn(vec2(film.x,yz.y),-(-0.47*(travel-0.5)+0.107*sin(phase)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 sun() { return normalize(vec3(0.234,0.042+0.137*sunrise,1.0)); }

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

vec2 cutCrystal(vec3 o, vec3 d, vec3 ext) {
    vec2 span = clipSlabs(o,d,ext,vec2(-4096.0,4096.0));
    if (span.y<=max(span.x,0.0)) { return span; }
    vec3 face = vec3(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.64+o.z*0.46);
    vec3 rate = vec3(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.64+d.z*0.46);
    vec3 halfSize = vec3(vec2(0.55*ext.x+0.74*ext.z),ext.y-0.31*ext.x);
    return clipSlabs(face,rate,halfSize,span);
}

vec3 trace(vec3 eye, vec3 ray, int row, float start, float limit, ivec2 sunCell) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 dir = ray;
    vec2 slope = dir.xy/max(vec2(0.000001),abs(dir.xy)+vec2(max(dir.z,0.0)));
    ivec2 cell = clamp(ivec2((slope+vec2(1.0))*vec2(48.0,32.0)),ivec2(0),ivec2(95,63));
    if (row == 128) { cell = sunCell; }
    for (int g = 0; g<4; g++) {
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
                vec2 test = clipSlabs(rel,ray,box,vec2(start,best.x));
                if (test.y<=test.x) { continue; }
                vec4 u = texelFetch(poseTex,ivec2(1,i),0);
                vec4 v = texelFetch(poseTex,ivec2(2,i),0);
                vec4 w = texelFetch(poseTex,ivec2(3,i),0);
                vec3 o = vec3(dot(rel,u.xyz),dot(rel,v.xyz),dot(rel,w.xyz));
                vec3 d = vec3(dot(ray,u.xyz),dot(ray,v.xyz),dot(ray,w.xyz));
                vec2 slab = cutCrystal(o,d,vec3(u.w,v.w,w.w));
                if (slab.x>start && slab.x<min(slab.y,best.x)) {
                    best = vec3(slab.x,float(i),slab.y-slab.x);
                }
            }
        }
    }
    return best;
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

vec2 lattice(vec2 p) {
    return p*32.0+vec2(320.0,128.0);
}
// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
float hill(vec3 eye, vec3 ray, float limit) {
    vec2 origin = lattice(eye.xz);
    vec2 velocity = ray.xz/0.03125;
    vec2 dir = step(vec2(0.0),velocity);
    vec2 inv = (dir*2.0-vec2(1.0))/max(abs(velocity),vec2(0.0000001));
    float span = min(28.0,limit);
    float a = 0.0;
    if (eye.y>0.509) {
        if (ray.y>=0.0) { return limit; }
        a = (eye.y-0.509)/(-ray.y);
    }
    float checkTo = 0.0;
    for (int k = 0; k<256; k++) {
        if (a>=span) { break; }
        float h = eye.y+ray.y*a;
        if (ray.y>0.0 && h>0.509) { break; }
        vec2 g = origin+velocity*(a+0.000015);
        if (min(g.x,g.y)<0.0 || g.x>=639.0 || g.y>=703.0) { break; }
        if (a>=checkTo-0.000001) {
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
        float h00 = texelFetch(soilTex,i,0).x;
        float h10 = texelFetch(soilTex,i+ivec2(1,0),0).x;
        float h01 = texelFetch(soilTex,i+ivec2(0,1),0).x;
        float h11 = texelFetch(soilTex,i+ivec2(1,1),0).x;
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
    return limit;
}
vec3 crust(vec3 p, vec3 ray, float depth) {
    vec2 coord = lattice(p.xz);
    ivec2 i = clamp(ivec2(coord),ivec2(0),ivec2(638,702));
    vec4 a = texelFetch(soilTex,i,0);
    vec4 b = texelFetch(soilTex,i+ivec2(1,0),0);
    vec4 c = texelFetch(soilTex,i+ivec2(0,1),0);
    vec4 d = texelFetch(soilTex,i+ivec2(1),0);
    vec2 f = fract(coord);
    vec4 row = mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
    vec2 dh = vec2(mix(b.x-a.x,d.x-c.x,f.y),mix(c.x-a.x,d.x-b.x,f.x));
    vec2 uv = p.xz+p.y*vec2(0.5,0.27);
    float grit = noise2(uv*97.0);
    float rock = noise2(uv*43.0);
    vec2 slope = -32.0*dh+vec2(grit-0.5,rock-0.5)*1.24;
    vec3 n = normalize(vec3(slope.x,1.0,slope.y));
    float direct = transmission(p);
    float inner = sat(dot(sun(),n)*0.62+0.49);
    float shadow = texelFetch(soilTex,min(i+ivec2(1,5),ivec2(639,703)),0).x-p.y;
    float sunlit = inner*(1.0-0.89*smoothstep(0.0,0.092,shadow))*direct;
    float ao = (0.38+0.62*smoothstep(0.0,0.031,p.y))*(0.38+0.78*row.y);
    vec3 frost = mix(vec3(0.23,0.22,0.39),vec3(0.49,0.41,0.66),0.76*n.y+0.24*rock);
    frost += vec3(2.16,1.04,0.53)*sunlit;
    frost += vec3(3.5,2.6,1.41)*smoothstep(0.86,1.0,grit)*direct*n.y;
    float rim = sq(1.0-sat(-dot(n,ray)));
    return (frost*(0.76+0.53*grit)+vec3(0.68,0.44,0.33)*rim)*ao;
}

vec3 haze(vec3 ray) {
    float r = length(ray-sun());
    return vec3(0.94,0.571,0.64)+vec3(2.6,0.91,0.29)*exp(-6.8*r);
}
vec3 horizon(vec3 eye, vec3 ray, float t) {
    float h = max(0.0, ray.y);
    float r = length(ray - sun());
    vec2 loc = (ray.xy + vec2(0.0, 0.030)) / max(0.14, ray.z);

    // Soft glowing apricot-peach horizon blending up into rosy coral and airy pale powder-blue zenith
    vec3 horizonPeach = vec3(1.36, 0.71, 0.43);
    vec3 midRose = vec3(1.03, 0.521, 0.59);
    vec3 upperSky = vec3(0.25, 0.37, 0.77);
    vec3 col = mix(horizonPeach, midRose, smoothstep(0.02, 0.22, h));
    col = mix(col, upperSky, smoothstep(0.11, 0.57, h));

    // Feathery sunlit salmon-pink & warm gold morning cirrus clouds
    vec2 q = vec2(loc.x, loc.y * 3.8 - loc.x * 0.63) + vec2(0.035 * sin(t), 0.024 * cos(t));
    float mist = fbm(q * 3.2 + vec2(noise2(q * 4.8)) * 0.35);
    float wisps = fbm(q * vec2(7.6, 13.5) + vec2(mist * 2.8));
    float cloudMask = smoothstep(0.44, 0.76, mist * 0.62 + wisps * 0.48) * smoothstep(0.02, 0.20, h);
    vec3 cloudLit = mix(vec3(1.78, 0.58, 0.37), vec3(1.48, 1.08, 0.78), exp(-r * 2.6));
    col = mix(col, cloudLit, cloudMask * 0.79);

    // Radiant low golden sun disk + broad warm golden-apricot atmospheric scatter
    col += vec3(1.55, 0.71, 0.17) * (exp(-r * 8.7) * 0.73 + exp(-r * 28.0) * 2.6);
    col += vec3(5.8, 4.4, 2.4) * (1.0 - smoothstep(0.013, 0.016, r));

    vec2 spoke = ray.xy-sun().xy;
    float angle = atan(spoke.y,max(abs(spoke.x),0.000001));
    col += vec3(2.8,1.61,0.51)*exp(-r*19.0)*pow(abs(cos(angle*7.0)),23.0);
    if (h<0.298) {
        for (int k = 0; k<4; k++) {
            float j = float(k);
            float depth = 346.0-58.0*j;
            float x = eye.x+ray.x*(depth-eye.z)/max(ray.z,0.1);
            float terrain = fbm(vec2(x*0.028,17.4*j+0.5));
            float level = (0.049+0.186*terrain-0.029*j)*(0.51+0.56*smoothstep(0.04,0.75,abs(loc.x-0.233)));
            float valley = level-h;
            if (valley< -0.002) { continue; }
            float channels = fbm(vec2(0.141*x+h*6.0+fbm(vec2(0.361*x,h*21.1)),131.0*h+0.75*j));
            vec3 mountain = mix(vec3(0.067,0.061,0.19),vec3(0.66,0.36,0.43),0.77-0.221*j);
            mountain *= 0.47+0.87*channels;
            float fog = exp(-h*(17.0+13.0*j))*(0.267+0.94*channels);
            mountain = mix(mountain,vec3(1.01,0.81,0.91),sat(fog));
            mountain += vec3(3.19,1.18,0.39)*exp(-r*10.7)*(0.3+0.7*exp(-max(0.0,valley)*59.0));
            col = mix(col,mountain,smoothstep(-0.0014,0.0014,valley));
        }
    }
    return col;
}

vec3 facet(vec3 q, vec3 size) {
    vec3 edge = size-abs(q);
    vec3 side = 2.0*step(vec3(0.0),q)-vec3(1.0);
    vec3 n = vec3(side.x,0.0,0.0);
    if (edge.y<edge.x) { n = vec3(0.0,side.y,0.0); }
    if (edge.z<min(edge.x,edge.y)) { n = vec3(0.0,0.0,side.z); }
    float cut = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut<min(edge.x,min(edge.y,edge.z))) { n = normalize(vec3(0.74*side.x,0.0,side.z)); }
    float tip = q.y+q.x*0.64+q.z*0.46;
    if (size.y-0.31*size.x-abs(tip)<min(cut,min(edge.x,min(edge.y,edge.z)))) {
        n = (2.0*step(0.0,tip)-1.0)*normalize(vec3(0.64,1.0,0.46));
    }
    return n;
}
vec3 incidentSky(vec3 dir) {
    float r = length(dir-sun());
    vec3 color = mix(vec3(0.061,0.151,0.31),vec3(0.61,0.72,1.16),smoothstep(0.036,0.41,dir.y));
    color += vec3(1.38,0.61,0.26)*exp(-9.37*abs(dir.y-0.14));
    color += vec3(3.19,1.64,0.53)*exp(-9.0*r);
    color += vec3(12.0,9.0,4.61)*exp(-43.0*r);
    return color;
}
vec3 crystal(vec3 p, vec3 ray, vec3 hit, float t) {

    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex,ivec2(0,i),0);
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 rel = p-origin.xyz;
    vec3 q = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    vec3 size = vec3(u.w,v.w,w.w);
    vec3 localFace = facet(q,size);
    vec3 normal = localFace.x*u.xyz+localFace.y*v.xyz+localFace.z*w.xyz;
    vec3 inside = refract(ray,normal,0.651);
    vec3 dir = vec3(dot(inside,u.xyz),dot(inside,v.xyz),dot(inside,w.xyz));
    vec2 span = cutCrystal(q,dir,size);
    float depth = clamp(span.y,0.0,6.0);
    vec3 exitPoint = q+depth*dir;
    vec3 other = facet(exitPoint,size);
    vec3 rear = other.x*u.xyz+other.y*v.xyz+other.z*w.xyz;
    float incidence = abs(dot(rear,inside));
    float critical = 1.0-2.36*(1.0-sq(incidence));
    vec3 outgoing = reflect(inside,rear);
    if (critical>0.0) { outgoing = 1.536*(inside-incidence*rear)+sqrt(critical)*rear; }
    float facing = sat(-dot(ray,normal));
    float fresnel = 0.054+0.88*pow(1.0-facing,4.1);
    float key = origin.w;
    float line = q.x+q.z*0.63+key*41.0;
    float stria = fbm(vec2(line*57.0,q.y*1.24));
    float scratch = noise2(vec2(line*291.0,q.y*1.3));
    float faceY = exitPoint.y+0.437*exitPoint.x+0.83*exitPoint.z+key*16.0;
    float veil = fbm(vec2(faceY*3.2,exitPoint.x*3.1));
    float band = faceY+0.085*veil+0.012*stria;
    float facetY = floor(band*1.83);
    float fault = abs(fract(band*1.83)-0.21-0.57*hashCell(vec2(facetY,floor(key*341.0))));
    float cleave = (0.016+1.15*sq(veil)*stria)*exp(-62.0*fault);
    vec3 rainbow = exp(-34.0*abs(vec3(fault)-vec3(0.103,0.171,0.231)));
    float blaze = smoothstep(0.59,0.87,veil+0.087*stria);
    vec3 edge = size-abs(q);
    float bevel = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    float tip = size.y-0.31*size.x-abs(q.y+0.64*q.x+0.46*q.z);
    float side = min(edge.x,edge.z);
    float rim = exp(-max(0.0,min(side+bevel,min(side,bevel)+min(edge.y,tip)))*188.0/max(0.16,size.x))*smoothstep(0.04,0.51,size.x);
    vec3 tint = exp(-vec3(1.17,0.57,0.25)*depth*(0.31+0.91*stria));
    vec3 sky = incidentSky(outgoing);
    if (critical<=0.0) { sky *= vec3(0.37,0.78,1.19); }
    vec3 body = sky*tint*(0.031+1.12*stria+0.43*scratch);
    vec3 refracted = incidentSky(normalize(mix(ray,inside,0.37)));
    body += refracted*vec3(0.49,0.29,0.19)*(0.09+0.81*sq(veil));
    vec3 light = mix(body,incidentSky(reflect(ray,normal)),fresnel);
    float pulse = 0.52+0.48*cos(2.0*t-2.0*p.y+key*9.0);
    light += (vec3(2.39,1.51,0.85)*(cleave+rim)+rainbow*blaze*(0.44+2.14*sq(pulse)))*(0.23+1.04*luster);
    float lit = transmission(p);
    float reach = smoothstep(0.19,0.61,noise2(vec2(line*3.41,q.y*0.59)));
    vec3 windowLight = haze(ray)*vec3(1.18,0.73,0.58);
    windowLight += vec3(4.79,1.49,0.29)*pow(facing,4.0)*sq(veil);
    float warmthMix = 0.051+0.37*sq(reach);
    light = mix(light,windowLight*(0.37+0.81*stria),warmthMix);
    float glint = noise2(vec2(8.71*line,1.33*q.y+19.0*key));
    vec2 plate = vec2(3.1*line+q.y*0.59,3.6*faceY+1.9*exitPoint.x);
    float flaw = fbm(plate+vec2(7.93*key));
    float facets = fbm(vec2(3.71*line,0.87*exitPoint.y+0.57*q.z));
    float layers = smoothstep(0.54,0.94,flaw+0.043*scratch)*sq(glint)*(0.22+1.59*facets);
    float depthHue = smoothstep(0.31,0.83,glint);
    vec3 warmth = mix(vec3(0.011,0.54,1.46),vec3(3.71,1.41,0.371),depthHue);
    light = mix(light,vec3(0.018,0.121,0.36)*tint,0.62*sq(1.0-flaw));
    light += warmth*layers*(1.91+2.23*stria);
    light += vec3(3.41,1.761,0.614)*pow(stria,5.0)*(0.19+0.63*lit+3.8*layers);
    float chips = noise2(vec2(111.0*(q.x-q.z*0.771)+0.79*stria,q.y*16.3+2.71*glint));
    light += vec3(2.17,1.39,0.91)*smoothstep(0.89,0.998,chips)*sq(flaw);
    float thread = abs(plate.y*0.034+exitPoint.x*1.68+0.061*flaw);
    light += vec3(2.31,1.61,0.87)*exp(-82.0*abs(fract(thread*0.81)-0.5))*(0.011+0.41*sq(glint));
    light *= vec3(0.63,0.69,0.83)+lit*vec3(0.62,0.53,0.42);
    light += vec3(0.43,0.19,0.086)*exp(-max(0.0,p.y)*1.72);
    return light;
}
vec3 distant(vec3 eye, vec3 ray, vec3 hit, float t) {
    if (hit.y < 0.0) { return horizon(eye,ray,t); }
    vec3 p = eye+ray*hit.x;
    float fog = exp(-hit.x*(0.008+0.026*exp(-0.72*max(0.0,p.y))));
    return mix(haze(ray),crystal(p,ray,hit,t),fog);
}

float brine(vec2 q) {
    vec2 id = floor(q);
    vec2 f = fract(q);
    float nearD = 8.0;
    float nextD = 8.0;
    for (int i = -1; i <= 1; i++) {
        for (int j = -1; j <= 1; j++) {
            vec2 v = vec2(float(i),float(j));
            vec2 d = v+vec2(0.2)+0.6*vec2(hashCell(v+id),hashCell(v+id+vec2(7.0,51.0)))-f;
            float r = dot(d,d);
            nextD = min(nextD,max(r,nearD));
            nearD = min(r,nearD);
        }
    }
    return sqrt(nextD)-sqrt(nearD);
}

vec3 poolRay(vec3 p, vec3 ray, float t, float dist) {
    vec2 q = p.xz*vec2(1.73,8.47);
    vec2 off = vec2(sin(t),cos(t));
    float swell = noise2(q*0.63+off);
    float ripple = noise2(q*3.1+off*2.0+vec2(swell));
    float wind = chop*(0.23+0.74*exp(-dist*0.086));
    vec3 normal = normalize(vec3((swell-0.5)*0.057*wind,1.0,(ripple+swell-1.0)*0.086*wind));
    vec3 reflected = reflect(ray,normal);
    reflected.y = max(0.001,reflected.y);
    vec3 ideal = vec3(ray.x,-ray.y,ray.z);
    vec3 delta = reflected-ideal;
    return normalize(ideal+delta*min(1.0,0.174/max(0.00001,dist*length(delta))));
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float floorT = min(210.0,eye.y/max(0.00001,-ray.y));
    vec3 hit = trace(eye,ray,0,0.0,floorT,ivec2(0));
    float beach = hill(eye,ray,hit.x);
    if (beach<hit.x) { return vec4(crust(eye+ray*beach,ray,beach),beach); }
    if (hit.y>=0.0 || floorT>=210.0) {
        return vec4(distant(eye,ray,hit,t),hit.x);
    }
    vec3 p = eye+ray*floorT;
    vec3 reflected = poolRay(p,ray,t,floorT);
    vec3 farHit = trace(p,reflected,64,0.0,210.0,ivec2(0));
    float shelf = hill(p,reflected,farHit.x);
    vec3 mirror = vec3(0.0);
    if (shelf<farHit.x) {
        mirror = crust(p+reflected*shelf,reflected,shelf);
    } else {
        mirror = distant(p,reflected,farHit,t);
    }
    float spec = exp(-length(reflected-sun())*71.0);
    float mineral = fbm(p.xz*2.74);
    float direct = transmission(p);
    vec3 ground = mix(vec3(0.031,0.063,0.17),vec3(0.37,0.171,0.19),mineral);
    vec3 color = mix(ground,mirror,0.302+0.58*sq(1.0+ray.y));
    vec2 q = p.xz*1.15+vec2(0.06*sin(t),0.06*cos(t));
    float tide = noise2(q*3.19+vec2(sin(t),cos(t)));
    q += vec2(0.083*tide+0.27*mineral);
    vec3 lines = vec3(brine(q+vec2(0.016,0.0)),brine(q),brine(q-vec2(0.016,0.01)));
    vec3 prism = exp(-43.0*lines);
    float scatter = exp(-0.174*floorT)*luster*(0.13+2.41*sq(tide));
    color += prism*vec3(1.21,0.93,1.62)*scatter;
    color *= vec3(0.68,0.79,0.91)+direct*vec3(0.43,0.24,0.12);
    color += vec3(3.71,1.41,0.33)*spec*direct;
    return vec4(color,floorT);
}

void main() { fragColor = draw(v_texCoord); }

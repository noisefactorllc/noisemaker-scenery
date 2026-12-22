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
uniform float foliage;
uniform float daylight;
uniform float steam;
uniform float ripple;
uniform float focus;
uniform float motes;
uniform highp sampler2D gardenTex;
uniform highp sampler2D lightTex;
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

float season() { return 6.28318530718*fract(time); }
float bell(float a) { return exp(-a*a); }
vec3 camera() {
    float w = season();
    return vec3(-1.417+0.846*(travel-0.5)+0.137*sin(w*2.0),0.119+altitude*0.199,-0.411+1.071*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float mobile = 1.0-smoothstep(0.68,1.49,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.29);
    vec2 yz = turn(vec2(film.y,0.987-0.081*mobile),-0.212-0.047*(altitude-0.5)-0.091*mobile);
    vec2 xz = turn(vec2(film.x,yz.y),0.233-0.151*mobile-0.171*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,max(0.013,xz.y)));
}
vec3 sunDir() { return normalize(vec3(-0.047+0.143*(daylight-0.5),0.547,1.0)); }
vec4 bark(vec2 q) {
    vec2 pos = fract(q/3.0)*512.0-vec2(0.5);
    ivec2 i = (ivec2(floor(pos))+ivec2(512))%ivec2(512);
    ivec2 j = (i+ivec2(1))%ivec2(512);
    vec4 a = mix(texelFetch(gardenTex,i,0),texelFetch(gardenTex,ivec2(j.x,i.y),0),fract(pos.x));
    vec4 b = mix(texelFetch(gardenTex,ivec2(i.x,j.y),0),texelFetch(gardenTex,j,0),fract(pos.x));
    return mix(a,b,fract(pos.y));
}
float grid(float x, float w, float aa) {
    return 1.0-smoothstep(max(0.0,w-aa),w+aa,abs(fract(x+0.5)-0.5));
}
float smoothBand(float d, float w, float aa) {
    return 1.0-smoothstep(w-aa,w+aa,abs(d));
}
float exitRoof(vec3 eye,vec3 ray) {
    vec2 o = eye.xy-vec2(0.0,3.551);
    float a = max(0.000001,dot(ray.xy,ray.xy));
    float b = dot(ray.xy,o);
    float disc = b*b-a*(dot(o,o)-3.281*3.281);
    if (disc<0.0) { return 10000.0; }
    float t = (sqrt(disc)-b)/a;
    if (t<=0.0 || eye.y+t*ray.y<3.551) { return 10000.0; }
    return t;
}
// Each iron hoop spans a bay. Copper purlins separate the panes.
// Direct and reflected views and the sun projection use the same cells.
// Integrate a narrow line across a pixel with a smooth filter.
// Subpixel strands lose opacity in proportion to their projected area.
float filament(float x,float radius,float width) {
    float d = abs(fract(x+0.5)-0.5);
    float halfSpan = clamp(width,0.0001,0.49);
    float front = smoothstep(-halfSpan,halfSpan,d+radius);
    float back = smoothstep(-halfSpan,halfSpan,d-radius);
    return front-back;
}

vec4 panes(vec3 p,vec2 extent) {
    float a = atan(p.x,max(0.0001,p.y-3.551));
    vec2 cell = vec2((p.z-1.611)*(7.0/3.71),a*5.729578+9.0);
    float aa = max(extent.x,extent.y);
    float major = filament(cell.x/7.0,0.025,extent.x/3.71);
    float rim = max(major,filament(cell.y/3.0,0.023,extent.y*0.5821));
    float rail = filament(cell.x,0.023,extent.x*1.887);
    float hoop = filament(cell.y,0.023,extent.y*1.7463);
    float sash = max(rim,max(rail,hoop));
    float key = hashCell(floor(cell));
    float keep = smoothstep(0.401,0.412,key);
    float chip = fract(cell.x)+fract(cell.y)*0.71;
    if (key>0.17 && key<0.34) { keep = smoothstep(1.09-aa,1.09+aa,chip); }
    float bead = filament(abs(fract(cell.x/7.0+0.5)-0.5)*2.0-0.037,0.004,0.5391*extent.x)*major;
    return vec4(sash,rim,keep,bead);
}
// Rounded end of the nave. The wall and dome meet with a common
// tangent at the spring line and a continuous meridian at each mullion.
float exitApse(vec3 eye,vec3 ray) {
    vec3 o = eye-vec3(0.0,3.551,16.451);
    float b = dot(o,ray);
    float h = b*b+sq(3.281)-dot(o,o);
    float t = -b+sqrt(max(0.0,h));
    if (h>0.0 && o.y+t*ray.y>=0.0 && o.z+t*ray.z>=0.0) { return t; }
    float a = max(0.000001,dot(ray.xz,ray.xz));
    b = dot(o.xz,ray.xz);
    h = b*b+a*(sq(3.281)-dot(o.xz,o.xz));
    return (sqrt(max(0.0,h))-b)/a;
}
vec4 lantern(vec3 p,float aa) {
    vec3 dp = p-vec3(0.0,3.551,16.451);
    float az = atan(dp.x,max(0.0001,dp.z));
    float r = length(dp.xz);
    float bay = az*2.228169;
    float rib = grid(bay+0.5,0.059,aa);
    float web = grid((bay+0.5)*5.0,0.053,aa*3.397);
    float sill = smoothBand(dp.y,0.123,aa);
    if (dp.y>0.0) {
        float theta = atan(dp.y,r);
        float hoop = max(grid(theta*5.72958,0.069,1.7*aa),smoothBand(r-0.617,0.117,aa));
        float crown = 1.0-smoothstep(0.491,0.531,r);
        float heavy = max(max(crown,rib),sill);
        float frame = max(heavy,max(hoop,web*0.81));
        return vec4(frame,heavy,0.071,hoop*0.611);
    }
    float x = 1.471*(fract(bay+0.5)-0.5);
    float arc = length(vec2(x,max(0.0,dp.y+0.947)))-0.597;
    float ring = 1.0-smoothstep(-0.031,0.043,-arc);
    float edge = max(sill,max(ring,1.0-smoothstep(0.43,0.53,p.y)));
    float thin = max(web,grid(p.y*2.239,0.039,aa*1.79));
    float gild = max(smoothBand(arc-0.039,0.017,aa),sill);
    return vec4(max(edge,thin),edge,0.37,gild);
}
vec2 sunAt(vec2 q) {
    vec2 pos = clamp((q+vec2(6.0,14.0))*vec2(32.0,22.0)-vec2(0.5),vec2(0.0),vec2(382.999,900.999));
    ivec2 i = ivec2(pos);
    vec2 a = mix(texelFetch(lightTex,i,0).xy,texelFetch(lightTex,i+ivec2(1,0),0).xy,fract(pos.x));
    vec2 b = mix(texelFetch(lightTex,i+ivec2(0,1),0).xy,texelFetch(lightTex,i+ivec2(1),0).xy,fract(pos.x));
    return mix(a,b,fract(pos.y));
}
float shadow(vec3 p) {
    vec3 dir = sunDir();
    return sunAt(p.xz-dir.xz*(p.y/dir.y)).x;
}
vec3 bronze(vec3 p, vec3 n, vec3 ray, vec2 q, float goldMask) {
    vec4 m = bark(q * 0.85);
    vec4 s = bark(q * 3.4);
    // Smooth natural oxidized verdigris-turquoise patina clinging in crevices, burnished dark bronze on ridges
    float patinaMix = smoothstep(0.32, 0.68, m.x * 0.68 + s.y * 0.32);
    vec3 agedBronze = vec3(0.085, 0.068, 0.044);
    vec3 verdigris = vec3(0.097, 0.331, 0.251);
    vec3 antiqueGold = vec3(0.92, 0.62, 0.18);

    vec3 albedo = mix(agedBronze, verdigris, patinaMix);
    albedo = mix(albedo, antiqueGold, sat(goldMask) * (0.62 + 0.38 * m.y));

    // Plush sunlit emerald moss hugging the damp flooded lower pedestals & balustrade ledges
    float mossMask = smoothstep(0.06, 0.26, s.z + 0.24 * (0.58 - p.y)) * (1.0 - smoothstep(0.55, 1.45, p.y));
    albedo = mix(albedo, vec3(0.085, 0.215, 0.025) * (0.65 + 0.70 * m.y), mossMask * 0.86);

    float l = shadow(p);
    vec3 sun = sunDir();
    vec3 h = normalize(sun - ray + vec3(0.0,0.0001,0.0));
    float ndl = sat(dot(n, sun));
    float spec = pow(sat(dot(n, h)), mix(26.0, 64.0, sat(goldMask))) * (0.18 + 0.55 * goldMask);
    float fres = pow(1.0 - sat(dot(n, -ray)), 3.2);

    vec3 skyFill = vec3(0.283, 0.317, 0.279) * (0.45 + 0.55 * sat(n.y * 0.5 + 0.5));
    vec3 waterBounce = vec3(0.08, 0.24, 0.12) * exp(-max(0.0, p.y) * 0.9) * sat(-n.y * 0.5 + 0.5);
    vec3 sunLit = vec3(1.65, 1.38, 0.82) * ndl * l;
    float lip = pow(sat(dot(n,normalize(vec3(0.47,0.071,0.671)))),9.0);
    float streak = sat(0.71*m.y+0.93*s.x-0.231);
    vec3 col = albedo * (skyFill + waterBounce + sunLit);
    col *= 0.431+0.771*streak+0.713*s.y;
    col += vec3(1.71,1.037,0.47)*(0.029+goldMask*0.473)*lip*sq(streak);
    col += vec3(1.45, 1.15, 0.62) * (spec * (0.35 + 0.85 * l) + fres * (0.029 + 0.17 * goldMask));
    return col;
}

// A distant crown, a curtain of smaller trees and a foreground of
// drooping leaf sprays occupy different radii outside the ironwork.
vec4 wild(vec3 eye,vec3 ray,float side,float region) {
    float back = sat(dot(ray,sunDir()));
    vec3 sky = vec3(0.713,0.923,0.991)+vec3(1.331,1.079,0.519)*pow(back,7.0);
    sky += vec3(9.1,6.1,2.21)*pow(back,737.0);
    float d = 38.0;
    vec3 c = sky;
    if (region==0.0) {
        c = mix(vec3(0.331,0.441,0.071),vec3(1.591,1.239,0.519),sat(0.519*back+ray.y));
    }
    for (int i = 0; i<3; i++) {
        float k = float(i);
        float dist = (10.1-2.19*k-eye.x*side)/max(0.0001,abs(ray.x));
        if (region==1.0) { dist = (13.9-3.01*k-eye.y)/max(0.0001,ray.y); }
        if (region==2.0) { dist = (37.91-5.13*k-eye.z)/max(0.0001,ray.z); }
        vec3 p = eye+ray*dist;
        vec2 st = vec2(p.z+side*0.31*p.x,p.y+0.031*p.z);
        if (region==1.0) { st = p.xz; }
        if (region==2.0) { st = p.xy; }
        vec4 m = bark(st*(0.109+0.081*k)+vec2(0.571*k,0.231*side));
        vec4 crown = bark(st*(0.793+0.229*k)+0.39*m.xy);
        float branch = -1.0;
        float fall = 0.227-0.121*k-0.019*max(p.y-2.0,0.0);
        if (region==1.0) { fall = -0.119-0.033*k-0.271*pow(back,59.0); }
        if (region==2.0) { fall = 0.697-0.179*k-0.147*p.y; }
        float v = fall+m.z+0.671*crown.z+0.27*(foliage-0.5);
        if (region==0.0) { v -= 0.23*bell(2.81*(p.y-0.631)); }
        if (region==0.0) {
            float axis = st.x*(0.413+0.063*k)+0.053*st.y+0.103*sin(st.y*0.817+k)+k*0.437;
            float trunk = 0.057+0.037*m.y-abs(fract(axis)-0.5);
            float fork = abs(fract(axis+0.193*sin(st.y*1.303))-0.5);
            branch = max(trunk,0.031-fork-0.221*max(0.0,0.3-st.y));
            v += 0.071*sin(st.y+2.7*st.x)+0.117*crown.z;
        }
        float occ = smoothstep(-0.041,0.041,max(v,branch*4.7));
        float fringe = 1.0-smoothstep(0.003,0.237,v);
        vec3 leaf = mix(vec3(0.011,0.019,0.007),vec3(0.661,0.919,0.041),sat(0.417*fringe+0.417*m.x+0.137*crown.w));
        leaf *= (0.139+0.799*crown.y)*(0.81+0.99*back*back)*(1.0-0.167*k);
        leaf *= 1.0-0.819*smoothstep(-0.017,0.043,branch);
        if (region==0.0) {
            float key = smoothstep(0.13,0.47,m.x+0.23*sin(1.27*st.x));
            leaf *= 0.159+0.241*k+0.871*key*crown.x;
            leaf += vec3(0.597,0.539,0.071)*key*(0.063+0.171*fringe);
            float edge = bell(29.0*branch)*sat(0.71+1.37*m.z)*sat(0.5+1.3*crown.z);
            vec3 barkLight = vec3(0.039,0.027,0.011)+vec3(0.087,0.053,0.021)*crown.w;
            float flank = smoothstep(0.43,0.533,fract(0.413*st.x+0.053*st.y+0.103*sin(0.817*st.y+k)+k*(0.063*st.x+0.437)));
            leaf = mix(leaf,barkLight+vec3(0.873,0.611,0.091)*edge*flank,smoothstep(-0.017,0.023,branch));
        }
        c = mix(c,leaf,occ);
        if (occ>0.51) { d = min(d,dist); }
    }
    return vec4(c,d);
}

float arabesque(vec2 q,float aa) {
    float r = length(q);
    float phase = atan(q.y,q.x+0.00001);
    float v = sin(3.0*phase+0.473);
    float lace = min(abs(r-0.211),abs(r-0.172));
    float petal = abs(r-0.081-0.054*v*v);
    float tip = min(lace,min(petal,r-0.026));
    return 1.0-smoothstep(0.003,0.013+aa,tip);
}
// Trace the reveal through the entire depth of the arch. The opening
// is convex, so a ray through both lips reaches the palms beyond.
float spandrel(vec2 q) {
    float x = 3.71*(fract((q.x-1.611)/3.71)-0.5);
    return length(vec2(x,1.193*max(0.0,q.y-1.651)))-1.627;
}
vec4 sideBay(vec3 eye,vec3 ray,float side,float t) {
    vec3 p = eye+ray*t;
    float aa = min(0.047,0.0013*t);
    vec2 q = p.zy;
    float nearEdge = spandrel(q);
    float dt = 0.169/max(abs(ray.x),0.0001);
    float farEdge = spandrel(q+ray.zy*dt);
    int cell = int(floor((q.x-1.611)/3.71));
    bool through = nearEdge<0.0 && farEdge<0.0 && int(floor((q.x+dt*ray.z-1.611)/3.71))==cell;
    if (through && q.y>0.179) { return wild(eye,ray,side,0.0); }
    float x = 3.71*(fract((q.x-1.611)/3.71)-0.5);
    vec2 m = vec2(abs(x)-1.321,q.y-3.238);
    float jewel = arabesque(m,aa);
    float sweep = abs(x);
    float petal = sin(19.0*nearEdge-3.3*sweep);
    float curled = nearEdge-0.271+0.071*cos(sweep*17.0+petal);
    float chain = arabesque(1.49*(m+vec2(0.369,-0.057)),aa);
    float upper = max(smoothBand(q.y-3.371,0.027,aa),smoothBand(q.y-3.471,0.011,aa));
    float arch = max(smoothBand(curled,0.013,aa),smoothBand(curled-0.057,0.011,aa));
    jewel = max(jewel,max(chain,max(upper,arch)));
    jewel = max(jewel,0.83*grid(sweep*5.19-3.31*nearEdge+petal*0.47,0.077,aa*3.171)*smoothstep(0.117,0.257,nearEdge));
    float curl = length(m-vec2(0.309,-0.183));
    float fillet = min(abs(nearEdge-0.057),abs(nearEdge-0.121));
    float relief = max(smoothBand(fillet,0.011,aa),max(jewel,smoothBand(curl-0.128,0.013,aa)));
    relief += 0.39*grid((q.y+0.033*cos(17.0*x))*12.0,0.087,aa*4.0);
    vec3 n = vec3(-side,0.0,0.0);
    float d = t;
    if (nearEdge<0.0 && q.y>0.179) {
        vec2 v = vec2(ray.z,ray.y*1.193);
        vec2 o = vec2(x,1.193*(q.y-1.651));
        float a = dot(v,v);
        float b = dot(v,o);
        float r = (sqrt(max(0.0,b*b-a*(dot(o,o)-sq(1.627))))-b)/max(0.000001,a);
        float w = (1.627*step(0.0,v.x)*2.0-1.627-x)/(v.x+0.000001);
        if (o.y+w*v.y<0.0) { r = w; }
        d += clamp(r,0.0,dt);
        vec2 v2 = o+v*r;
        n = -normalize(vec3(0.001,max(0.0,v2.y)*1.193,v2.x));
        relief = 0.69*grid(r*abs(ray.x)*13.71,0.091,aa);
    }
    vec3 c = bronze(eye+ray*d,n,ray,q,sat(relief))*(0.41+0.513*relief);
    c += vec3(0.817,0.383,0.067)*relief*(0.319+bark(q*2.113).y);
    return vec4(c,d);
}
vec4 shell(vec3 eye,vec3 ray) {
    float side = 2.0*step(0.0,ray.x)-1.0;
    float portal = (16.451-eye.z)/max(0.00001,ray.z);
    float wallD = (3.183-side*eye.x)/max(0.00001,abs(ray.x));
    float t = exitRoof(eye,ray);
    if (wallD<=portal && eye.y+wallD*ray.y<=3.551 && wallD<t) { return sideBay(eye,ray,side,wallD); }
    bool dome = t>portal;
    if (dome) { t = exitApse(eye,ray); }
    float aa = min(0.079,t*0.00113);
    vec3 p = eye+ray*t;
    vec3 n = -normalize(vec3(p.x,p.y-3.551,0.0001));
    float region = 1.0;
    // The two tangent directions foreshorten independently.
    float incidence = max(0.079,abs(dot(n,ray)));
    vec2 axis = vec2(ray.z,dot(vec2(-n.y,n.x),ray.xy))/incidence;
    float pixel = 1.071*t/max(1.0,min(resolution.y,resolution.x*1.29)*0.86);
    vec2 footprint = min(vec2(0.249),pixel*sqrt(vec2(1.0)+axis*axis));
    vec4 aperture = panes(p,footprint);
    vec2 st = p.xz;
    if (dome) {
        region = 2.0;
        n = -normalize(vec3(p.x,max(0.0,p.y-3.551),p.z-16.451));
        aperture = lantern(p,aa);
        float id = hashCell(floor(vec2(atan(n.x,n.z+0.00001)*11.141,p.y*2.239)));
        aperture.z *= step(0.41,id);
        st = p.xy;
    }
    vec4 sky = wild(eye,ray,1.0,region);
    vec4 m = bark(st*0.71);
    if (dome) {
        float edge = smoothstep(0.53,2.347,p.y);
        float blot = smoothstep(-0.037,0.169,m.z+0.11*(p.y-1.91));
        vec3 glade = mix(vec3(0.119,0.219,0.039),vec3(2.39,2.069,0.879),edge*blot);
        sky = vec4(mix(glade,sky.rgb,0.31),t+2.9);
    }
    float view = sat(-dot(ray,n));
    float back = sat(dot(ray,sunDir()));
    vec3 pane = mix(sky.rgb,sky.rgb*vec3(0.413,0.571,0.393)+vec3(0.157,0.179,0.117)*m.x,aperture.z*(0.51+0.39*m.y));
    pane += vec3(0.243,0.247,0.217)*aperture.z*sq(1.0-view)*(0.61+m.y);
    vec3 ribs = bronze(p,n,ray,st,aperture.w)*(0.31+0.47*aperture.y)+vec3(0.51,0.271,0.071)*aperture.w;
    float sun = pow(back,379.0);
    float shade = aperture.x*(1.0-0.17*sun);
    vec3 c = mix(pane,ribs,shade);
    if (dome) {
        vec4 ivy = bark(p.zy*0.731+p.xy*0.713);
        float root = 0.971+0.431*m.z+0.83*ivy.z-p.y;
        float climb = max(root,ivy.z+m.z*0.47+0.351*aperture.y-0.427);
        c = mix(c,vec3(0.173,0.241,0.011)*sq(ivy.y+0.347*ivy.w),smoothstep(-0.051,0.071,climb));
        c += vec3(0.579,0.447,0.133)*bell(0.53*p.x)*bell(0.71*(p.y-1.331));
    }
    return vec4(c,mix(sky.a,t,smoothstep(0.037,0.981,max(aperture.z,shade))));
}
vec4 posts(vec4 hit, vec3 eye, vec3 ray) {
    float side = (2.0*step(0.0,ray.x)-1.0);
    float depth = hit.w;
    vec3 normal = vec3(0.0);
    vec3 p = vec3(0.0);
    float gilt = 0.0;
    float ridge = 0.0;
    float carving = 0.0;
    float inv = 1.0/max(dot(ray.xz,ray.xz),0.00001);
    for (int k = 0; k < 5; k++) {
        vec2 center = vec2(side*3.261,1.611+3.71*float(k));
        if (center.y-0.57>eye.z+depth*ray.z) { break; }
        vec2 o = eye.xz-center;
        float b = dot(o,ray.xz)*inv;
        float delta = sq(b)-dot(o,o)*inv;
        if (delta+0.23*inv<0.0) { continue; }
        for (int j = 0; j < 11; j++) {
            float r = 0.279;
            float lo = 0.0;
            float hi = 3.911;
            float f = 0.0;
            if (j==1) { r = 0.431; hi = 0.529; }
            if (j==2) { r = 0.359; hi = 0.731; }
            if (j==3) { r = 0.421; hi = 0.807; lo = 0.701; f = 1.0; }
            if (j==4) { r = 0.313; hi = 0.859; }
            if (j==5) { r = 0.353; lo = 3.329; f = 1.0; }
            if (j==6) { r = 0.397; lo = 3.431; }
            if (j==7) { r = 0.443; lo = 0.437; hi = 0.51; f = 0.619; }
            if (j==8) { r = 0.433; lo = 0.694; hi = 0.741; f = 0.911; }
            if (j==9) { r = 0.411; lo = 0.793; hi = 0.837; f = 0.911; }
            if (j==10) { r = 0.463; lo = 0.119; hi = 0.271; }
            float h = delta+r*r*inv;
            if (h<=0.0) { continue; }
            float s = sqrt(h);
            float t = -b-s;
            float y = eye.y+ray.y*t;
            float cap = 0.0;
            if (y<lo || y>hi) {
                float edge = lo;
                if (ray.y<0.0) { edge = hi; }
                float z = (edge-eye.y)/(ray.y+0.000001);
                if (z<t || z>s-b) { continue; }
                t = z;
                cap = -(2.0*step(0.0,ray.y)-1.0);
            }
            if (t<=0.0 || t>=depth) { continue; }
            p = eye+ray*t;
            vec2 v = (p.xz-center)/r;
            normal = vec3(v.x,0.0,v.y);
            float phi = atan(v.x,v.y);
            float phase = phi*27.0;
            ridge = 0.0;
            carving = 0.0;
            float blade = abs(fract(phi*4.774648+0.5)-0.5);
            if (j==0) {
                float f = sin(phase);
                ridge = 0.56+0.44*cos(phase);
                normal = normalize(normal+vec3(v.y,0.0,-v.x)*f*(0.731+ridge));
                float reach = min(p.y-0.849,3.331-p.y);
                float tip = 0.021+0.077*sqrt(sat(1.0-4.0*blade*blade));
                float scroll = sin(97.0*reach+blade*17.19);
                carving = (0.69+0.31*scroll)*(1.0-smoothstep(tip-0.013,tip,reach));
                carving += smoothBand(reach-tip,0.007,0.004);
                carving *= 0.839+0.161*cos(61.0*blade);
                normal = normalize(normal+vec3(0.0,0.719*cos(0.481*phase),0.0)*carving);
            } else {
                float u = (p.y-lo)/(hi-lo);
                carving = f*(0.29+0.57*sq(cos(phase+5.81*u)))+0.067*grid(p.y*19.1,0.067,0.033);
                if (j>=7) {
                    float rim = 1.0-2.0*u;
                    normal = normalize(normal+vec3(0.0,-2.731*rim,0.0));
                    carving = f*(0.317+0.511*(1.0-rim*rim));
                }
                if (j==2 || j==6) {
                    float h0 = u;
                    if (j==6) { h0 = 1.0-u; }
                    float flute = 0.5+0.5*cos(0.889*phase);
                    float mask = smoothstep(0.73,0.93,h0);
                    if (j==6) { mask = smoothstep(0.11,0.73,h0); }
                    carving += (0.271+0.31*flute)*mask;
                    normal = normalize(normal+vec3(v.y,0.0,-v.x)*sin(0.889*phase)*mask*0.47);
                }
            }
            float lip = min(p.y-lo,hi-p.y);
            normal = normalize(normal+vec3(0.0,(0.671-1.342*step((hi+lo)*0.5,p.y))*bell(lip*79.0),0.0));
            if (cap!=0.0) { normal = vec3(0.0,cap,0.0); }
            depth = t;
            gilt = sat(max(0.84*carving,0.779*bell(183.0*(lip-0.013)))+0.27*f);
        }
    }
    if (depth==hit.a) { return hit; }
    vec3 c = bronze(p,normal,ray,vec2(1.697*(p.z+p.x*0.61),0.771*p.y),gilt);
    c *= 0.817+0.79*ridge;
    c += vec3(0.413,0.221,0.037)*gilt*(0.21+0.41*carving+0.61*noise2(p.zy*vec2(151.0,77.0)));
    c += vec3(0.071,0.181,0.061)*(1.0-smoothstep(0.11,0.551,p.y))*bark(p.zy*3.19).x;
    vec4 moss = bark(p.zy*vec2(2.31,1.57)+p.xz*vec2(1.71,0.577));
    float drip = smoothstep(-0.049,0.139,moss.z+(0.051-p.y*0.165));
    drip *= 1.0-0.931*smoothstep(0.19,0.51,gilt);
    c = mix(c,vec3(0.197,0.237,0.019)*sq(moss.x+0.39*moss.w),drip*0.97);
    vec4 scale = bark(vec2(3.91*p.z+1.47*p.x,2.193*p.y)+0.119*moss.xy);
    float pit = smoothstep(0.127,0.179,moss.z*0.69+scale.z*0.399);
    float scratch = smoothstep(0.57,0.93,scale.y+0.197*scale.w);
    float rim = pow(sat(0.917*normal.x-0.393*normal.z),7.91);
    c *= 0.817+0.41*scale.y+0.317*scale.z;
    c = mix(c,vec3(0.219,0.063,0.021)*(ridge+0.27),pit*(1.0-drip)*(1.0-gilt)*0.817);
    c += vec3(1.57,1.137,0.621)*(0.007+0.153*scratch)*(0.13+rim+0.853*gilt);
    c += vec3(1.571,0.939,0.317)*pow(sat(0.731*normal.x-0.681*normal.z),39.7)*gilt;
    c *= (0.59+0.41*smoothstep(0.07,0.31,p.y));
    return vec4(c,depth);
}

vec4 balustrade(vec4 hit, vec3 eye, vec3 ray) {
    if (abs(ray.x)<0.00001) { return hit; }
    float side = (2.0*step(0.0,ray.x)-1.0);
    float t = (side*3.231-eye.x)/ray.x;
    float y = eye.y+t*ray.y;
    if (t<=0.0 || t-0.34/abs(ray.x)>=hit.w || y>1.13+0.34*abs(ray.y/ray.x)) { return hit; }
    float depth = hit.w;
    vec3 normal = vec3(0.0);
    for (int j = 0; j < 3; j++) {
        float lo = -0.371;
        float hi = 0.241;
        float w = 0.251;
        if (j==1) { lo = 0.169; hi = 0.319; w = 0.219; }
        if (j==2) { lo = 0.817; hi = 0.939; w = 0.179; }
        float nearX = t-w/abs(ray.x);
        float nearY = (lo-eye.y)/(ray.y+0.000001);
        float farY = (hi-eye.y)/(ray.y+0.000001);
        float d = max(nearX,min(nearY,farY));
        float bay = abs(fract((eye.z+d*ray.z-1.611)/3.71+0.5)-0.5)*3.71;
        float joint = 0.371;
        if (j==2) { joint = 0.197; }
        if (bay<joint) {
            float along = joint+1.855-3.71*fract((eye.z+d*ray.z-1.611)/3.71+0.5);
            d += along/max(ray.z,0.0001);
        }
        if (d>0.0 && d<depth && d<min(t+w/abs(ray.x),max(nearY,farY))) {
            depth = d;
            normal = vec3(-side,0.0,0.0);
            if (d>nearX) { normal = vec3(0.0,-(2.0*step(0.0,ray.y)-1.0),0.0); }
        }
    }
    if (y>0.17 && y<1.07) {
        float z = eye.z+t*ray.z;
        float row = floor((z-1.611)/0.371+0.5);
        float r = 0.033+0.049*bell(9.17*(y-0.431))+0.027*bell(27.0*(y-0.751));
        float inv = 1.0/max(dot(ray.xz,ray.xz),0.00001);
        for (int j = -2; j < 3; j++) {
            if (abs(fract((row+float(j))*0.1+0.5)-0.5)<0.121) { continue; }
            vec2 v = eye.xz-vec2(3.231*side,1.611+(row+float(j))*0.371);
            float b = dot(v,ray.xz)*inv;
            float h = b*b-inv*(dot(v,v)-r*r);
            if (h>0.0) {
                float d = -b-sqrt(h);
                float sy = eye.y+d*ray.y;
                if (d>0.0 && d<depth && sy>=0.31 && sy<0.82) {
                    depth = d;
                    vec2 m = (v+d*ray.xz)/r;
                    normal = normalize(vec3(m.x,0.59*sin(19.0*(sy-0.431)),m.y));
                }
            }
        }
    }
    if (depth==hit.w) { return hit; }
    vec3 p = eye+ray*depth;
    if (p.z>16.451) { return hit; }
    vec4 q = bark(vec2(p.z*2.17+p.x*1.31,p.y*2.17+p.x*0.17));
    float l = (0.359+0.817*sat(normal.y)+1.013*sat(normal.z)+shadow(p)*(0.431+1.179*sat(dot(normal,sunDir()))))*(0.47+q.y);
    vec3 c = mix(vec3(0.39,0.289,0.171),vec3(0.311,0.349,0.071),smoothstep(-0.171,0.081,q.z-0.13*p.y))*l;
    float glaze = smoothstep(0.173,0.43,q.y+0.233*q.z);
    float collar = bell(97.0*(p.y-0.741))+bell(127.0*(p.y-0.387));
    c += vec3(0.739,0.443,0.091)*glaze*(0.091+0.93*collar+0.83*pow(sat(normal.z),5.0));
    c += vec3(0.139,0.181,0.037)*sq(q.y)*smoothstep(0.897,0.929,p.y);
    float fine = bark(p.zy*6.81+vec2(1.93*p.x,0.31)).z;
    c *= 0.731+0.477*q.w+1.273*fine;
    float face = 1.0-smoothstep(0.319,0.327,p.y);
    float rows = p.y*6.97+0.037*fine;
    float joint = max(grid(rows,0.033,0.027),grid(p.z*1.621+0.417*floor(rows)+0.021*q.y,0.011,0.013));
    float algae = smoothstep(-0.019,0.087,q.z+0.231*fine+0.041*sin(39.71*p.y));
    float roots = smoothBand(sin(6.33*p.z+0.63*p.y+q.z+0.17*fine)+1.337*p.y-0.619,0.057,0.039);
    c *= 1.0-0.791*joint*face;
    c = mix(c,vec3(0.123,0.157,0.019)*(0.739+q.w+fine)*l,algae*(0.317+0.611*face));
    c = mix(c,vec3(0.073,0.033,0.009)*l,roots*face);
    c *= smoothstep(0.009,0.171,p.y)*(0.571+0.417*smoothstep(0.003,0.061,abs(p.y-0.817)));
    return vec4(c,depth);
}

// Each ripple moves through a whole number of wavelengths per loop.
// Use the analytic wave slopes so that the reflection stays attached.
vec2 swell(vec2 q) {
    float t = season();
    float a = dot(q,vec2(7.13,33.1))+t*4.0;
    float b = dot(q,vec2(-16.41,41.47))-t*7.0;
    float c = dot(q,vec2(3.41,13.191))+t*2.0;
    float e = dot(q,vec2(-4.91,77.21))-t*11.0;
    float h = dot(q,vec2(27.71,58.031))+t*9.0;
    float x = -0.27*cos(a)+0.359*cos(b)-0.231*cos(c)+0.067*cos(e)-0.191*cos(h);
    float z = -1.251*cos(a)-0.911*cos(b)-0.891*cos(c)-1.031*cos(e)-0.401*cos(h);
    return vec2(x,z);
}
vec3 mirrorRay(vec3 p,vec3 ray,float d) {
    vec2 wave = swell(p.xz);
    vec3 n = normalize(vec3(wave.x*ripple,24.11+1.27*d,wave.y*ripple));
    vec3 r = reflect(ray,n);
    r.y = max(0.0001,r.y);
    r.z = max(0.013,r.z);
    r = normalize(r);
    vec3 flatRay = vec3(ray.x,-ray.y,ray.z);
    float shift = length(r-flatRay)*d;
    return normalize(mix(flatRay,r,min(1.0,0.045/max(0.00001,shift))));
}
vec4 sight(vec3 eye, vec3 ray) {
    vec4 hit = shell(eye,ray);
    hit = posts(hit,eye,ray);
    hit = balustrade(hit,eye,ray);
    return hit;
}
// The depth sign records a water bounce. Evaluate the ornate bays only
// on the visible segment. A bank can occlude the nominal water crossing.
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float d = eye.y/max(0.000001,-ray.y);
    vec3 p = eye+ray*d;
    if (p.z>=15.71 || abs(p.x)>2.793) {
        vec4 direct = sight(eye,ray);
        if (direct.a<d || p.z>=19.732) { return direct; }
    }
    vec3 r = mirrorRay(p,ray,d);
    vec4 reflected = sight(p-d*r,r);
    return vec4(reflected.rgb,-reflected.a);
}

void main() { fragColor = draw(v_texCoord); }

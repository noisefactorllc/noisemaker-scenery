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
uniform float heave;
uniform float wash;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
uniform highp sampler2D roofTex;
uniform highp sampler2D ridgeTex;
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

vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float phaseAngle() { return fract(time)*6.28318530718; }
float bell(float a) { return exp(-a*a); }
float polar(float a) { return 2.0*step(0.0,a)-1.0; }
vec3 sun() { return normalize(vec3(0.739,0.367,1.0)); }
vec3 camera() {
    float t = phaseAngle();
    return vec3(1.61*(travel-0.05)+0.107*sin(t),2.271+0.681*(altitude-0.37)+0.051*sin(3.0*t),2.371*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = phaseAngle();
    float portrait = 1.0-smoothstep(0.619,1.481,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.19);
    film = turn(film,0.0091*sin(2.0*t));
    vec2 yz = turn(vec2(film.y,0.951-0.211*portrait),0.0491-0.031*(altitude-0.371)+0.011*sin(t));
    vec2 xz = turn(vec2(film.x,yz.y),0.143*(travel-0.05)+0.037*sin(t)-0.043*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
// The centre is specified as a half-integral column and an integer
// row. The nearest-site test and the ray walk use the same bisectors.
vec2 siteAt(vec2 p) {
    float row = floor(p.y*1.15470054+0.5);
    float shift = fract(0.5*row);
    vec2 site = vec2(floor(p.x-shift+0.5)+shift,row);
    vec2 q = p-vec2(site.x,site.y*0.8660254);
    if (0.5*abs(q.x)+0.8660254*abs(q.y)>0.5) {
        site += vec2(0.5*polar(q.x),polar(q.y));
    }
    return site;
}
vec2 centre(vec2 site) { return vec2(site.x,site.y*0.8660254); }
vec4 basalt(vec2 site) {
    ivec2 key = ivec2(floor(site)+vec2(28.0,4.0));
    if (key.x<0 || key.x>=56 || key.y<0 || key.y>=36) { return vec4(-97.0); }
    return texelFetch(poseTex,key,0);
}
vec3 sides(vec2 p) {
    return vec3(p.x,0.5*p.x+0.8660254*p.y,-0.5*p.x+0.8660254*p.y);
}
float hexagon(vec2 q) { return max(abs(q.x),0.5*abs(q.x)+0.8660254*abs(q.y)); }
vec3 planeNormal(int i) {
    if (i==0) { return vec3(1.0,0.0,0.0); }
    if (i==1) { return vec3(0.5,0.0,0.8660254); }
    return vec3(-0.5,0.0,0.8660254);
}
vec4 columns(vec3 eye,vec3 ray,float start,float limit) {
    vec2 site = siteAt(eye.xz+ray.xz*start);
    vec3 speed = sides(ray.xz);
    vec3 outward = 2.0*step(vec3(0.0),speed)-vec3(1.0);
    vec3 inverse = outward/max(vec3(0.0000001),abs(speed));
    float z = start;
    for (int i = 0; i<87; i++) {
        if (z>=limit) { break; }
        if (site.x< -28.0 || site.x>27.51 || site.y< -4.0 || site.y>31.0) { break; }
        if (ray.z>0.0 && i%4==0) {
            vec2 bounds = texelFetch(boundsTex,ivec2(0,int(site.y)+4),0).xy;
            if (ray.x>=0.0 && site.x>bounds.x+0.5) { break; }
            if (ray.y>=0.0 && eye.y+z*ray.y>bounds.y) { break; }
        }
        vec2 rel = eye.xz-centre(site);
        vec3 q = sides(rel);
        vec3 exitAt = (outward*0.5-q)*inverse;
        float end = min(exitAt.x,min(exitAt.y,exitAt.z));
        vec4 b = basalt(site);
        if (b.x> -1.71 && eye.y+min(z*ray.y,end*ray.y)<b.x+0.071) {
            vec3 nearFace = (-outward*b.y-q)*inverse;
            float entry = max(nearFace.x,max(nearFace.y,nearFace.z));
            vec3 farFace = (outward*b.y-q)*inverse;
            float leave = min(limit,min(farFace.x,min(farFace.y,farFace.z)));
            float h = eye.y-b.x-dot(rel,b.zw);
            float v = ray.y-dot(ray.xz,b.zw);
            float top = -h*polar(v)/max(0.0000001,abs(v));
            if (v>0.0) { leave = min(leave,top); }
            vec3 n = vec3(0.0,1.0,0.0);
            if (v<0.0 && top>entry) {
                entry = top;
                n = vec3(-b.z,1.0,-b.w);
            } else {
                int face = 0;
                if (entry==nearFace.y) { face = 1; }
                if (entry==nearFace.z) { face = 2; }
                n = -outward[face]*planeNormal(face);
            }
            if (entry<leave && entry>start) {
                if (h+v*entry> -0.047) {
                    vec3 cap = vec3(-b.z,1.0,-b.w);
                    for (int j = 0; j<3; j++) {
                        for (int k = 0; k<2; k++) {
                            float s = 2.0*float(k)-1.0;
                            float bevel = 0.009+0.031*fract(37.31*b.y+141.37*b.z+0.713*float(j)+0.13*s);
                            float dv = v+s*speed[j];
                            float cut = (b.y-bevel-s*q[j]-h)*polar(dv)/max(0.0000001,abs(dv));
                            if (dv<0.0 && cut>entry) {
                                entry = cut;
                                n = cap+planeNormal(j)*s;
                            }
                            if (dv>=0.0) { leave = min(leave,cut); }
                        }
                    }
                }
                if (entry<leave) { return vec4(normalize(n),entry); }
            }
        }
        if (end==exitAt.x) { site.x += outward.x; }
        else if (end==exitAt.y) { site += outward.y*vec2(0.5,1.0); }
        else { site += outward.z*vec2(-0.5,1.0); }
        z = end;
    }
    return vec4(0.0,0.0,0.0,limit);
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
// A bank of low ocean cloud. Follow a ray through its depth and
// compare local extinction with a second sample toward the limb.
vec3 clouds(vec3 sky,vec3 ray) {
    if (ray.y>0.313 || ray.y<0.0) { return sky; }
    float t = phaseAngle();
    vec3 drift = vec3(0.061*sin(t),0.013*cos(2.0*t),0.037*cos(t));
    vec3 glow = vec3(0.0);
    float through = 1.0;
    vec3 toward = normalize(vec3(0.49,0.27,1.0));
    float scatter = pow(sat(dot(ray,toward)),17.0);
    for (int i = 0; i<15; i++) {
        float d = 0.591+float(i)*0.071;
        vec3 p = ray*d;
        float h = (p.y-0.093)*12.91;
        if (h>1.11) { break; }
        if (h< -1.0) { continue; }
        vec3 uv = p*vec3(2.73,3.71,0.791)+vec3(0.617,0.713,0.419)+drift;
        vec2 field = volumeAt(uv);
        float core = field.x-0.437-0.47*h*h;
        if (core< -0.161) { continue; }
        vec3 curl = uv*3.71+vec3(field.x*0.217)+drift*1.117;
        vec2 billow = volumeAt(curl);
        float grit = volumeAt(curl*3.91+vec3(billow.x*0.317)).x;
        float body = core+0.241*(billow.x-0.51)+0.107*(grit-0.51);
        if (body<=0.0) { continue; }
        float shadow = volumeAt(uv+vec3(0.051,0.097,0.039)).x;
        float direct = sat(0.37+2.31*(field.x-shadow)+0.63*h-0.049*field.y+0.373*(billow.x-0.511)+0.219*(grit-0.5));
        float opacity = 1.0-exp(-body*5.91);
        vec3 light = vec3(0.017,0.047,0.089)+vec3(0.107,0.173,0.291)*direct;
        light += vec3(0.139,0.117,0.097)*scatter*direct*direct;
        glow += through*opacity*light;
        through *= 1.0-opacity;
        if (through<0.017) { break; }
    }
    return glow+sky*through;
}
vec3 heavens(vec3 ray) {
    float h = max(0.0,ray.y);
    float t = phaseAngle();
    vec2 direction = vec2(atan(ray.x,ray.z),asin(clamp(ray.y,-1.0,1.0)));
    vec3 dusk = mix(vec3(0.241,0.381,0.531),vec3(0.067,0.153,0.269),smoothstep(0.0,0.161,h));
    vec3 sky = mix(dusk,vec3(0.009,0.037,0.093),smoothstep(0.143,0.481,h));
    vec2 coord = direction*337.1;
    float star = hashCell(floor(coord));
    vec3 starlight = vec3(0.511,0.711,0.931)*bell(length(fract(coord)-vec2(0.5))*5.9)*smoothstep(0.989,1.0,star);
    vec3 facing = normalize(vec3(0.169,0.157,1.0));
    vec3 across = normalize(cross(vec3(0.13,1.0,0.0),facing));
    vec3 up = cross(facing,across);
    vec2 local = vec2(dot(ray,across),dot(ray,up))/0.301;
    vec2 disk = turn(local,-0.079);
    float r = length(local);
    sky += starlight*smoothstep(1.001,1.017,r)*smoothstep(0.13,0.191,h);
    float ring = length(vec2(disk.x,3.891*disk.y));
    if (ring>1.09 && ring<2.571 && local.x>0.3) {
        float bend = 0.119*noise2(vec2(ring*11.79,0.37));
        float bands = fbm(vec2(ring*23.71,0.71));
        float gaps = 0.691+0.309*sin(ring*91.1+4.71*bands);
        float edges = smoothstep(1.09,1.291,ring)*(1.0-smoothstep(1.83,2.57,ring));
        float glint = bell((ring-1.647)*41.9)+0.711*bell((ring-1.571)*123.0);
        sky += vec3(0.611,0.391,0.317)*(0.29*bands+0.39*glint+bend+0.311*bell((ring-1.871)*79.0))*edges*(0.27+0.73*gaps)*sat(2.0*local.x-0.6);
    }
    if (r<1.071) {
        float depth = sqrt(max(0.0,1.0-r*r));
        float lon = atan(local.x,max(depth,0.003));
        vec2 gas = vec2(lon*2.1+0.191*sin(t),local.y*23.9+0.531*noise2(vec2(lon*2.13,local.y*21.3)));
        float belt = fbm(gas+vec2(0.43,1.37)*fbm(gas*0.491));
        float fine = noise2(gas*vec2(3.17,2.49)+vec2(belt));
        float value = 0.21+0.73*belt+0.291*fine;
        float sunrise = smoothstep(-0.071,1.0,0.931*local.x+0.169*local.y-0.269*depth);
        float mask = 1.0-smoothstep(0.993,1.003,r);
        vec3 globe = vec3(0.061,0.153,0.267)*mix(0.879,value,0.33+0.67*sunrise)+vec3(0.537,0.419,0.419)*value*value*sunrise;
        sky = mix(sky,globe,mask*sat(0.59+local.x));
        float arc = pow(sat(0.977*local.x+0.211*local.y),3.71);
        sky += vec3(1.391,0.711,0.391)*arc*(bell((r-0.997)*111.0)+0.23*bell((r-1.0)*23.71));
    }
    sky = mix(sky,vec3(0.137,0.279,0.491),1.0-smoothstep(0.019,0.107,h));
    return clouds(sky,ray);
}
// Clip each receding row in profile before testing its individual
// column faces. Rock depth determines the colour of the sea haze.
vec4 coastline(vec3 eye,vec3 ray,float limit) {
    vec4 best = vec4(0.0,0.0,0.0,limit);
    if (ray.z<=0.0 || eye.z+limit*ray.z<12.91) { return best; }
    for (int k = 0; k<3; k++) {
        float layer = float(k);
        float a = 0.619+0.049*layer;
        float x = eye.x-a*eye.z+20.71+2.61*layer;
        float v = a*ray.z-ray.x;
        if (v<0.111) { continue; }
        float begin = (x-2.83)/v;
        float end = min(best.w,(x+0.17)/v);
        if (end<=begin) { continue; }
        float index = max(28.0,floor((eye.z+ray.z*begin)/0.451)-1.0);
        for (int j = 0; j<39; j++) {
            float i = index+float(j);
            if (i>=256.0) { break; }
            float baseZ = 0.451*i+0.131*sin(2.391*i+1.711*layer);
            float endZ = 0.451*(i+1.0)+0.131*sin(2.391*(i+1.0)+1.711*layer);
            float face = (baseZ-eye.z)/ray.z;
            if (face>=end) { break; }
            vec4 cell = texelFetch(ridgeTex,ivec2(int(i),k),0);
            float side = (x-cell.x)/v;
            float hit = max(side,face);
            float stop = min(end,(endZ-eye.z)/ray.z);
            if (hit>=stop) { continue; }
            float slope = 0.113+0.913*(cell.z-0.5);
            float capY = cell.y+(baseZ-eye.z)*slope;
            float dh = ray.y+ray.z*slope;
            float roof = (capY-eye.y)*polar(dh)/max(0.000001,abs(dh));
            if (dh<0.0) { hit = max(hit,roof); }
            else { stop = min(stop,roof); }
            if (hit>=stop) { continue; }
            vec3 p = eye+ray*hit;
            float u = (p.z-baseZ)/(endZ-baseZ);
            float lip = min(cell.y-p.y,min(u,1.0-u));
            float key = 0.081+0.179*cell.z;
            if (side<face) { key *= 0.391; }
            vec2 uv = vec2(1.71*p.z,0.791*p.y);
            if (side<face) { uv.x = 1.71*p.x; }
            if (hit==roof) { uv = p.xz*1.31; key = 0.57; }
            float grain = fbm(uv+vec2(layer*13.0));
            float chips = fbm(uv*vec2(3.117,5.917)+vec2(grain));
            float wet = bell((p.y-0.57)*1.91);
            float moss = smoothstep(0.49,0.719,grain+0.271*(chips-0.51)+0.191*bell((p.y-cell.y)*0.791));
            float frost = bell((p.y-cell.y+0.83*(chips-0.57))*2.031)*smoothstep(4.7,8.3,p.y);
            float ice = smoothstep(0.41,0.617,chips+0.431*(grain-0.51))*frost;
            moss *= (1.0-ice)*smoothstep(0.319,0.661,0.731*grain+0.53*chips);
            vec3 c = vec3(0.091,0.121,0.149)*(0.43+chips)*key;
            c += vec3(0.157,0.137,0.037)*moss*(0.27+key)*(0.49+0.71*grain);
            c += vec3(0.271,0.419,0.59)*ice;
            c *= 0.63+0.37*smoothstep(0.0,0.179,lip);
            c += vec3(0.089,0.147,0.217)*wet;
            best = vec4(c,hit);
            break;
        }
    }
    return best;
}
float transmission(vec3 p) {
    vec3 axis = sun()/sun().z;
    vec2 q = (p.xy-axis.xy*(p.z-9.0)-vec2(-4.0,2.0))/0.061+vec2(256.0,128.0);
    if (q.x<0.0 || q.x>=512.0 || q.y<0.0 || q.y>=256.0) { return 1.0; }
    float z = texelFetch(solarTex,ivec2(q),0).w;
    return 1.0-smoothstep(0.041,0.237,z-p.z);
}
// Broken cooling joints across the cap. The difference between the
// closest two distances drives the crack and its rain-polished edge.
float joint(vec2 p) {
    vec2 key = floor(p);
    float a = 7.0;
    float b = 7.0;
    for (int i = 0; i<9; i++) {
        vec2 id = key+vec2(float(i%3)-1.0,float(i/3)-1.0);
        vec2 q = p-id-vec2(0.13)-0.74*vec2(hashCell(id),hashCell(id+vec2(11.0,21.0)));
        float d = dot(q,q);
        b = min(b,max(a,d));
        a = min(a,d);
    }
    return sqrt(b)-sqrt(a);
}
vec3 wetStone(vec3 p,vec3 n,vec3 ray,float z) {
    vec2 site = siteAt(p.xz);
    vec2 q = p.xz-centre(site);
    float seed = hashCell(site*2.0);
    vec4 shape = basalt(site);
    float rim = shape.y-hexagon(q);
    float gap = shape.x+dot(q,shape.zw)-p.y;
    float crown = smoothstep(0.81,0.97,n.y);
    float edge = 1.0-smoothstep(0.0,0.13,max(rim,gap));
    float footprint = z/resolution.y;
    vec2 uv = vec2(p.x-0.731*p.z,p.y+0.617*p.z);
    if (n.y>0.87) { uv = p.xz; }
    uv += vec2(19.371*seed,3.17*seed);
    float mass = fbm(uv*3.71);
    float chips = fbm(uv*13.791+vec2(1.713*mass));
    float grit = mix(noise2(uv*89.19),0.5,smoothstep(0.007,0.027,footprint));
    float ribs = fbm(uv*vec2(17.71,2.37)+vec2(0.39*mass));
    float split = joint(uv*vec2(2.71,2.31)+vec2(0.117*chips+0.031*grit,0.13*mass));
    float scratch = 1.0-smoothstep(0.003,0.019+footprint,split);
    float chip = (0.5-chips)+0.311*(grit-0.5);
    float thin = bell((split-0.037)*41.0);
    float wet = smoothstep(0.421,0.457,mass+0.119*chips-0.291*edge);
    float exposed = transmission(p);
    vec3 bump = vec3(ribs-0.531,0.57*chip,mass-0.47+0.117*thin);
    vec3 face = normalize(n+bump*(0.191+0.341*edge+0.211*crown));
    float direct = sat(dot(face,sun()))*exposed;
    float crack = (1.0-0.857*scratch)*(0.311+0.689*smoothstep(0.0,0.039,max(rim,gap)));
    float grain = (0.611+0.39*chips+0.31*grit)*(0.41+0.711*mass);
    vec3 stone = vec3(0.017,0.029,0.047)*grain*(0.43+0.79*seed);
    float moss = smoothstep(0.781,0.937,mass+0.479*(ribs-0.39)+0.311*(grit-0.47));
    stone += vec3(0.113,0.089,0.013)*moss*(0.37+grit);
    float amber = direct*(0.037+0.493*edge+0.171*thin)*grain;
    stone += vec3(0.191,0.099,0.039)*amber;
    vec3 r = reflect(ray,face);
    float sky = smoothstep(-0.019,0.317,r.y);
    float fresnel = pow(1.0-sat(-dot(ray,face)),3.73);
    float rimSky = smoothstep(0.37,0.91,0.151+chips+rim*0.31)*sat(n.y*0.71+0.291);
    stone += vec3(0.027,0.069,0.131)*rimSky*(0.391+0.711*wet);
    float glaze = sky*(0.231+0.571*wet+0.29*edge)*fresnel;
    stone += vec3(0.131,0.247,0.459)*glaze;
    float spec = pow(sat(dot(r,sun())),51.31);
    stone += vec3(2.71,1.37,0.471)*spec*exposed*(0.011+0.071*wet+0.159*edge);
    float rough = smoothstep(0.23,0.731,0.591*grit+chip+0.117)*smoothstep(0.39,0.611,mass);
    float flash = bell((r.x+0.143-0.171*mass)*6.91)*sat(r.z);
    stone += vec3(0.761,0.391,0.137)*flash*crown*rough*exposed*wet;
    float pool = crown*smoothstep(0.067,0.129,rim)*smoothstep(0.471,0.493,0.471+chip*0.19+0.21*mass-0.269*length(q)+0.219*(seed-0.51));
    vec3 glimmer = vec3(0.061,0.119,0.211)*(0.37+0.131*grit+fresnel);
    glimmer += vec3(0.491,0.279,0.113)*flash*rough*exposed;
    float blue = bell((r.x+0.411)*5.371)*smoothstep(0.37,0.51,r.y)*sat(r.z);
    glimmer += vec3(0.131,0.283,0.479)*blue;
    stone = mix(stone*crack,glimmer,pool);
    float dark = smoothstep(-0.07,0.371,p.y-0.119*mass);
    return stone*(0.411+0.589*dark);
}
// A ray over a bilinear cell has a quadratic signed gap. Check the
// interior minimum too, so grazing rays see the front of a breaker.
float levelAt(vec2 cell) {
    ivec2 p = ivec2(clamp(cell,vec2(0.0),vec2(639.0,511.0)));
    return texelFetch(landTex,p,0).x;
}
float firstWater(vec3 eye,vec3 ray,vec2 origin,vec2 speed,vec2 inv,vec2 dir,float start,float limit) {
    float t = start;
    vec2 cell = floor(origin+speed*t);
    vec2 side = cell+dir;
    vec2 along = dir*2.0-vec2(1.0);
    for (int i = 0; i<19; i++) {
        vec2 exitAt = (side-origin)*inv;
        float end = min(limit,min(exitAt.x,exitAt.y));
        float a = levelAt(cell);
        float b = levelAt(cell+vec2(1.0,0.0));
        float c = levelAt(cell+vec2(0.0,1.0));
        float d = levelAt(cell+vec2(1.0));
        vec2 lo = clamp(origin+speed*t-cell,vec2(0.0),vec2(1.0));
        vec2 hi = clamp(origin+speed*end-cell,vec2(0.0),vec2(1.0));
        float g = eye.y+ray.y*t-mix(mix(a,b,lo.x),mix(c,d,lo.x),lo.y);
        float h = eye.y+ray.y*end-mix(mix(a,b,hi.x),mix(c,d,hi.x),hi.y);
        if (g<=0.0) { return t; }
        float curve = (b+c-a-d)*(hi.x-lo.x)*(hi.y-lo.y);
        float slope = h-g-curve;
        if (h<=0.0 || (curve>0.0 && slope<0.0 && slope> -2.0*curve)) {
            float disc = slope*slope-4.0*g*curve;
            if (disc>=0.0 || h<=0.0) {
                float fraction = 2.0*g/max(0.00000001,sqrt(max(0.0,disc))-slope);
                return mix(t,end,clamp(fraction,0.0,1.0));
            }
        }
        if (end>=limit) { break; }
        if (exitAt.x<=exitAt.y) { cell.x += along.x; side.x += along.x; }
        else { cell.y += along.y; side.y += along.y; }
        t = end;
    }
    return limit;
}
float waveDepth(vec3 eye,vec3 ray,float limit) {
    if (ray.y>= -0.0001) { return limit; }
    vec2 origin = eye.xz*16.0+vec2(196.5,-0.5);
    vec2 speed = ray.xz*16.0;
    vec2 dir = step(vec2(0.0),speed);
    vec2 along = dir*2.0-vec2(1.0);
    vec2 inv = along/max(vec2(0.00000001),abs(speed));
    float start = max(0.01,(2.071-eye.y)/ray.y);
    float stop = min(limit,(511.0-origin.y)*inv.y);
    vec2 tile = floor((origin+speed*start)/8.0);
    for (int i = 0; i<129; i++) {
        if (start>=stop) { break; }
        vec2 exitAt = ((tile+dir)*8.0-origin)*inv;
        float end = min(stop,min(exitAt.x,exitAt.y));
        ivec2 key = ivec2(clamp(tile,vec2(0.0),vec2(79.0,63.0)));
        float peak = texelFetch(roofTex,key,0).x;
        if (eye.y+ray.y*end<=peak+0.0001) {
            float hit = firstWater(eye,ray,origin,speed,inv,dir,start,end);
            if (hit<end) { return hit; }
        }
        if (exitAt.x<=exitAt.y) { tile.x += along.x; }
        else { tile.y += along.y; }
        start = end;
    }
    if (start>=limit) { return limit; }
    return min(limit,-eye.y/ray.y);
}
vec4 swellAt(vec2 p) {
    vec2 q = clamp(p*16.0+vec2(196.5,-0.5),vec2(0.0),vec2(638.99994,510.99997));
    ivec2 cell = ivec2(q);
    vec2 f = fract(q);
    vec4 a = mix(texelFetch(landTex,cell,0),texelFetch(landTex,cell+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(landTex,cell+ivec2(0,1),0),texelFetch(landTex,cell+ivec2(1),0),f.x);
    return mix(a,b,f.y);
}
float tideHeight(vec2 p) {
    return swellAt(p).x;
}
vec3 ocean(vec3 p,vec3 ray,float d) {
    vec4 wave = swellAt(p.xz);
    float t = phaseAngle();
    vec2 e = vec2(0.041,0.0);
    float z = tideHeight(p.xz);
    vec3 n = normalize(vec3(z-tideHeight(p.xz+e),e.x,z-tideHeight(p.xz+e.yx)));
    float detail = 1.0-smoothstep(14.0,37.0,d);
    float swell = 1.0-smoothstep(23.0,31.5,p.z);
    float gust = fbm(p.xz*vec2(1.11,1.61)+vec2(0.79*sin(t),0.331*cos(t)));
    gust = mix(0.5,gust,1.0-smoothstep(21.0,51.0,d));
    vec2 flow = p.xz*vec2(2.91,5.39)+vec2(1.53*gust+0.31*sin(t),0.73*cos(3.0*t)+3.11*wave.z);
    float wind = mix(0.51,fbm(flow),1.0-smoothstep(13.0,39.0,d));
    float streak = mix(0.5,noise2(p.xz*vec2(11.79,24.31)+vec2(wind*2.71)),detail);
    vec3 normal = normalize(n+vec3(gust-0.49,0.0,wind+0.53*streak-0.751)*(0.617*detail+0.17));
    vec3 r = reflect(ray,normal);
    float fresnel = pow(1.0-sat(dot(-ray,normal)),3.71);
    float lather = wave.w;
    float crest = wave.y*swell;
    float web = abs(fbm(flow*1.17+vec2(0.73*wind))-0.497);
    float bubbles = 1.0-smoothstep(0.011,0.097,web);
    float band = crest+1.091*lather+0.297*bell((p.z-6.371)*0.73);
    float foam = smoothstep(0.791,1.331,0.719*wind+0.201*wave.z+0.519*band+0.19*(streak-0.5));
    foam *= 0.119+0.881*bubbles;
    foam += 0.677*smoothstep(0.741,1.21,wind+0.471*crest+0.631*lather+0.29*(gust-0.5));
    float breaker = smoothstep(0.79,1.21,crest+0.31*(wave.z-0.51)+0.61*(wind-0.53)+0.173*(streak-0.5));
    foam += breaker*(0.33+0.91*bubbles);
    foam += 0.57*smoothstep(0.371,0.913,lather+0.41*(wind-0.5))*(0.119+0.97*bubbles);
    float light = sat(0.537+0.419*dot(normal,sun())+0.211*gust);
    vec3 water = mix(vec3(0.001,0.013,0.031),vec3(0.003,0.093,0.13),light);
    water += vec3(0.009,0.411,0.391)*crest*(0.47+light)*smoothstep(0.31,0.791,wave.x);
    vec3 horizon = vec3(0.073,0.147,0.23)*(0.51+wind);
    vec3 c = mix(water,horizon,0.71*fresnel);
    float strip = 1.0-smoothstep(13.0,43.0,d);
    float flash = pow(sat(dot(sun(),r)),31.0+59.0*detail);
    c += vec3(0.341,0.491,0.651)*flash*(0.27+0.719*strip);
    if (d<17.0 && abs(p.x)<5.71) {
        vec4 mirror = columns(p+0.019*n,r,0.031,6.31);
        if (mirror.w<6.31) {
            vec3 rock = vec3(0.029,0.041,0.061)*(0.391+0.61*sat(mirror.y));
            c = mix(c,rock,(0.517+0.449*fresnel)*(1.0-smoothstep(2.0,6.31,mirror.w)));
        }
    }
    // The horizon takes over at subpixel wavelengths. Evaluate the
    // remaining roughness in angular space to avoid flicker in motion.
    float azimuth = atan(ray.x,ray.z);
    float fall = 0.741*ray.y;
    vec2 normalUV = vec2(azimuth*103.71,fall*711.3);
    float haze = noise2(normalUV*0.31+vec2(0.731*cos(t),0.271*sin(t)));
    float caps = noise2(normalUV+vec2(1.17*haze,0.931*sin(2.0*t)+1.31*haze));
    float white = smoothstep(0.661,0.971,caps+0.39*(haze-0.5));
    float head = 0.33+0.531*haze+0.43*caps;
    vec3 openSea = vec3(0.039,0.093,0.151)*head;
    openSea += vec3(0.109,0.171,0.237)*white*(1.0-smoothstep(41.0,111.0,d));
    vec3 nearSea = mix(c,vec3(0.571,0.931,1.271)*(0.37+0.711*light),sat(foam)*strip);
    return mix(nearSea,openSea,smoothstep(16.11,35.17,d));
}
// Sample the long curtain of spray where the waves reach the
// receding stepped rock. Integrate in front of the closest surface.
vec3 seaAir(vec3 eye,vec3 ray,vec3 color,float depth) {
    float t = phaseAngle();
    if (depth<9.0 || ray.y>0.17) { return color; }
    float start = 9.0;
    float stepSize = (min(61.0,depth)-start)/9.0;
    float sum = 0.0;
    float glow = 0.0;
    for (int i = 0; i<9; i++) {
        float d = start+(float(i)+0.5)*stepSize;
        vec3 p = eye+ray*d;
        float foot = 0.591*p.z-17.731+1.3*sin(0.617*p.z);
        float sand = min(abs(p.x-foot)*0.21,abs(p.x+1.91+0.117*p.z)*0.347+0.11*max(0.0,p.z-17.0));
        float contact = bell(sand);
        if (contact<0.015 || p.y>6.0) { continue; }
        vec2 channel = vec2(p.x-0.37*p.z,p.y+0.21*p.z);
        float f = noise2(channel*vec2(0.73,1.191)+vec2(0.33*cos(t),0.711*sin(t)));
        float fine = noise2(channel*vec2(4.19,3.711)+vec2(1.713*f+0.391*cos(3.0*t)));
        float high = bell((p.y-0.57)/(0.39+1.73*f));
        float v = high*contact*smoothstep(0.417,0.87,0.613*f+0.387*fine);
        v *= smoothstep(0.0,1.91,depth-d);
        sum += v*stepSize;
        glow += v*stepSize*(0.39+0.511*sat(p.y-0.73));
    }
    float scatter = 1.0-exp(-sum*(0.097+0.317*veil));
    vec3 mist = vec3(0.241,0.431,0.711)*(0.571+glow/max(0.001,sum));
    return mix(color,mist,scatter);
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 hit = columns(eye,ray,0.01,181.0);
    float z = waveDepth(eye,ray,hit.w);
    vec4 cliff = coastline(eye,ray,z);
    vec3 p = eye+ray*z;
    vec3 c = vec3(0.0);
    if (cliff.w<z) {
        float fog = 1.0-exp(-max(0.0,cliff.w-13.0)*(0.0047+0.011*veil));
        float fringe = fbm(vec2((eye.x+ray.x*cliff.w)*0.371+1.37,ray.y*39.71));
        float low = bell((eye.y+ray.y*cliff.w-0.197)*0.711)*(0.51+0.717*fringe);
        vec3 air = mix(vec3(0.107,0.231,0.371),vec3(0.211,0.357,0.517),low);
        return vec4(seaAir(eye,ray,mix(cliff.xyz,air,sat(fog+0.171*low)),cliff.w),cliff.w);
    }
    if (z<hit.w) { c = ocean(p,ray,z); }
    else if (z<181.0) { c = wetStone(p,hit.xyz,ray,z); }
    else { return vec4(heavens(ray),181.0); }
    float haze = 1.0-exp(-min(47.0,max(0.0,z-5.0))*(0.003+0.021*veil));
    c = mix(c,vec3(0.061,0.123,0.181),haze);
    return vec4(seaAir(eye,ray,c,z),z);
}

void main() { fragColor = draw(v_texCoord); }

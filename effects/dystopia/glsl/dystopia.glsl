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
uniform float rift;
uniform float sunHeight;
uniform float dust;
uniform float wind;
uniform float ash;
uniform float unfold;
uniform float upheaval;
uniform float particles;
uniform float focus;
uniform float aperture;
in vec2 v_texCoord;
out vec4 fragColor;

uniform highp sampler2D fieldTex;
uniform highp sampler2D blockTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D sunTex;

// Explicit interpolation keeps the world grid continuous on nearest-sampled surfaces.
vec2 fields(vec2 uv) {
    vec2 xy = clamp(uv*768.0-vec2(0.5),vec2(0.0),vec2(766.999));
    ivec2 i = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec2 a = texelFetch(fieldTex,i,0).rg;
    vec2 b = texelFetch(fieldTex,i+ivec2(1,0),0).rg;
    vec2 c = texelFetch(fieldTex,i+ivec2(0,1),0).rg;
    vec2 d = texelFetch(fieldTex,i+ivec2(1,1),0).rg;
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

// Integer avalanche keeps the same masonry and rock field on both backends.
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

float strata(vec2 origin) {
    vec2 p = origin;
    float v = 0.0;
    float a = 0.52;
    for (int i = 0; i < 5; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float basin(vec2 p) {
    float phase = 6.28318530718*fract(time);
    float wave = sin(0.61*p.x+0.36*p.y-2.0*phase+1.6*sin(p.y*0.28+phase));
    float channel = abs(7.2*sin((p.x-1.85*sin(p.y*0.34)-0.055*p.y)*0.14));
    float heave = upheaval*pow(0.5+0.5*wave,4.0);
    float bed = smoothstep(0.92,6.4,channel+1.9*noise2(p*0.65));
    vec2 q = p*vec2(0.34,0.56);
    float ridge = strata(q+vec2(noise2(q*1.7),0.0));
    return 0.035*ridge+bed*((1.42+2.0*heave)*ridge*ridge-0.085+0.47*heave);
}

// Intersect tight group bounds before projecting a ray into each solid.
// Return the entry distance and block index. A negative index means sky.
vec2 city(vec3 eye, vec3 ray, float limit) {
    vec2 best = vec2(limit,-1.0);
    vec3 inv = vec3(1.0)/(ray+vec3(0.0000001));
    for (int g = 0; g < 16; g++) {
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 a = (lo.xyz-eye)*inv;
        vec3 b = (hi.xyz-eye)*inv;
        vec3 entry = min(a,b);
        vec3 leave = max(a,b);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(leave.x,min(leave.y,leave.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 p = eye-texelFetch(blockTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(blockTex,ivec2(1,i),0);
            vec4 v = texelFetch(blockTex,ivec2(2,i),0);
            vec4 w = texelFetch(blockTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,p),dot(v.xyz,p),dot(w.xyz,p));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 size = vec3(u.w,v.w,w.w);
            vec3 reciprocal = vec3(1.0)/(d+vec3(0.0000001));
            vec3 front = -o*reciprocal-size*abs(reciprocal);
            vec3 back = -o*reciprocal+size*abs(reciprocal);
            float t = max(front.x,max(front.y,front.z));
            if (t > 0.001 && t < best.x && t <= min(back.x,min(back.y,back.z))) {
                best = vec2(t,float(i));
            }
        }
    }
    return best;
}

// Project world positions onto the sun's orthographic depth grid. Compare
// depth before filtering so light leaks do not follow hard silhouettes.
float visibility(vec3 p, vec2 solar, float originX) {
    vec2 plane = p.xy-p.z*solar-vec2(originX,0.0);
    vec2 pos = plane*8.0+vec2(255.5,127.5);
    ivec2 i = clamp(ivec2(floor(pos)),ivec2(0),ivec2(510,254));
    vec2 f = fract(pos);
    vec4 z = vec4(texelFetch(sunTex,i,0).x,texelFetch(sunTex,i+ivec2(1,0),0).x,
                  texelFetch(sunTex,i+ivec2(0,1),0).x,texelFetch(sunTex,i+ivec2(1,1),0).x);
    vec4 occluded = smoothstep(vec4(0.13),vec4(0.54),z-vec4(p.z));
    float shade = mix(mix(occluded.x,occluded.y,f.x),mix(occluded.z,occluded.w,f.x),f.y);
    return 1.0-shade*(1.0-smoothstep(14.0,15.8,max(abs(plane.x)*0.5,abs(plane.y))));
}

vec3 stone(vec2 hit, vec3 world, vec3 ray, vec3 light, float sun, float px) {
    int i = int(hit.y);
    vec4 center = texelFetch(blockTex,ivec2(0,i),0);
    vec4 u = texelFetch(blockTex,ivec2(1,i),0);
    vec4 v = texelFetch(blockTex,ivec2(2,i),0);
    vec4 w = texelFetch(blockTex,ivec2(3,i),0);
    vec3 point = world-center.xyz;
    vec3 local = vec3(dot(u.xyz,point),dot(v.xyz,point),dot(w.xyz,point));
    vec3 edge = vec3(u.w,v.w,w.w)-abs(local);
    float bevel = min(0.042+0.4*px,0.38*min(u.w,min(v.w,w.w)));
    vec3 weight = sign(local)*(vec3(1.0)-smoothstep(vec3(0.0),vec3(bevel),edge));
    vec3 n = normalize(weight.x*u.xyz+weight.y*v.xyz+weight.z*w.xyz);
    vec2 p = local.xy;
    float circuit = center.w;
    if (edge.x < min(edge.y,edge.z)) { p = local.zy; circuit = 0.0; }
    if (edge.y < min(edge.x,edge.z)) { p = local.xz; circuit = 0.0; }
    if (i < 50) { p.y += center.y; }
    if (circuit > 0.0) { p.y += v.w-circuit; }
    vec2 patina = p+vec2(7.3,2.16)*float(i);
    float streak = strata(patina*vec2(10.0,0.39));
    vec2 panel = floor(patina*vec2(6.0,1.9));
    float plate = hashCell(panel);
    float rib = smoothstep(0.38,0.49,abs(fract(patina.x*6.0)-0.5));
    float cut = smoothstep(0.43,0.49,abs(fract(patina.y*1.9)-0.5));
    // Suppress subpixel ribs and indicators along grazing faces.
    float width = px/max(0.18,abs(dot(ray,n)));
    float detail = 1.0-smoothstep(0.026,0.124,width);
    float material = (0.18+1.76*streak*streak)*max(0.05,1.0+detail*(0.73*plate-0.65*rib-0.45*cut));
    // Edge wear catches the low, hot light reflected by the salt basin.
    float wear = exp(-abs(fract(patina.x*1.8)-0.19-0.014*plate)*31.0)*detail;
    material += wear*(0.1+0.55*plate);
    float diffuse = max(0.0,dot(n,light))*sun;
    float rim = pow(1.0-clamp(-dot(ray,n),0.0,1.0),4.0);
    float fill = max(0.0,dot(n,vec3(0.965,0.15,0.19)));
    float bounce = fill*(0.57+0.43*smoothstep(0.05,2.1,world.y));
    if (i >= 50) { bounce *= 0.38; }
    vec3 col = (vec3(0.012,0.006,0.009)+vec3(0.95,0.237,0.039)*diffuse+vec3(0.56,0.127,0.024)*bounce)*material;
    float flutes = smoothstep(0.36,0.5,abs(fract(patina.x*1.8)-0.5));
    col *= 1.0-0.65*mix(0.14,flutes,1.0-smoothstep(0.06,0.29,width));
    col += vec3(1.3,0.39,0.10)*rim*(0.045+diffuse+0.23*bounce);
    float beacon = 0.0;
    if (circuit < 0.0) {
        beacon = exp(-abs(p.x+0.19)/max(0.005,px*0.57))*smoothstep(4.0,4.1,p.y)*(1.0-smoothstep(8.8,8.81,p.y));
        beacon *= (0.34+0.66*smoothstep(0.05,0.10,fract(p.y*3.2)));
    }
    float lights = step(0.934,plate)*exp(-abs(fract(patina.y*1.9)-0.51)/max(0.018,width*0.67));
    if (circuit > 0.0) {
        float scan = 0.55+0.45*cos(12.5663706*fract(time)+p.x*3.0);
        float line = exp(-abs(p.y)/max(0.009,px*0.6))*min(1.0,0.022/max(px,0.001));
        col += vec3(5.3,0.46,0.022)*scan*(line+0.08*exp(-abs(p.y)*14.0));
    }
    return col+vec3(4.3,0.14,0.009)*(beacon+lights*detail*min(1.0,0.028/max(width,0.001)));
}

vec4 scene(vec2 pixel) {
    float phase = 6.28318530718*fract(time);
    vec2 orbit = vec2(cos(phase),sin(phase));
    float aspect = resolution.x/resolution.y;
    float scale = max(1.0,1.37/aspect);
    vec2 uv = (pixel-vec2(0.5))*vec2(aspect,1.0)*scale;
    float footprint = abs(dFdy(uv.y));
    vec3 eye = vec3((travel-0.5)*72.0,1.9+3.9*altitude,(approach-0.5)*10.0);
    vec3 ray = normalize(vec3(uv.x-0.002*eye.x+0.09*orbit.y,uv.y+0.144,1.13));
    vec2 view = ray.xy/ray.z;
    vec2 solar = vec2(0.201,0.113+0.30*sunHeight);
    vec3 light = normalize(vec3(solar,1.0));
    float radius = length(view-solar);
    vec2 drift = vec2(0.62*wind,0.09*orbit.y);
    vec2 hit = city(eye,ray,150.0);
    float originX = floor(eye.x*8.0)*0.125;
    float limit = min(50.0,hit.x);
    float t = 0.2;
    vec2 last = vec2(0.0);
    bool ground = false;
    vec2 origin = floor(vec2((travel-0.5)*72.0,(approach-0.5)*10.0)*16.0)/16.0;
    float ceiling = 1.46+2.51*upheaval;
    if (ray.y < 0.09 && (ray.y < 0.0 || eye.y <= ceiling)) {
        if (ray.y < -0.001) { t = max(t,(ceiling-eye.y)/ray.y); }
        for (int i = 0; i < 92; i++) {
            if (t >= limit) { break; }
            vec3 q = eye+t*ray;
            if (ray.y >= 0.0 && q.y > ceiling) { break; }
            vec2 atlas = (q.xz-origin)/48.0+vec2(0.5,0.0);
            float height = 0.0;
            if (min(atlas.x,atlas.y) > 0.001 && max(atlas.x,atlas.y) < 0.999) {
                height = fields(atlas).r;
            } else {
                height = basin(q.xz);
            }
            float clearance = q.y-height;
            if (clearance < 0.001+t*0.00017) {
                ground = true;
                // Refine the crossing inside its bracket. The coarse march
                // can overstep steep slopes and make the specular lobe crawl.
                if (last.y > 0.0 && clearance < 0.0 && min(atlas.x,atlas.y) > 0.01 && max(atlas.x,atlas.y) < 0.99) {
                    for (int j = 0; j < 3; j++) {
                        float k = clamp(last.y/(last.y-clearance),0.17,0.83);
                        float probe = mix(last.x,t,k);
                        vec3 samplePoint = eye+probe*ray;
                        float above = samplePoint.y-fields((samplePoint.xz-origin)/48.0+vec2(0.5,0.0)).r;
                        if (above > 0.0) { last = vec2(probe,above); }
                        else { t = probe; clearance = above; }
                    }
                    t = mix(last.x,t,last.y/(last.y-clearance));
                }
                break;
            }
            last = vec2(t,clearance);
            t += max(0.014+t*0.004,clearance*0.59);
        }
    }
    float glow = exp(-4.7*radius);
    vec3 haze = vec3(1.46,0.32,0.065)+vec3(1.9,0.95,0.24)*glow;
    vec3 col = haze;
    if ((!ground && hit.y < 0.0) || (ground && t > 21.0 && hit.x > 28.0)) {
        vec2 sky = view*vec2(2.8,6.4);
        float cloud = strata(sky-drift*0.25+vec2(3.0,1.4));
        float veil = strata(sky*vec2(1.6,3.8)+vec2(cloud*1.3,cloud)-drift);
        col = mix(haze,vec3(0.29,0.035,0.016),smoothstep(0.02,0.65,view.y+0.32*(cloud-0.5)));
        col *= exp((veil-0.5)*1.65+(cloud-0.5)*1.1);
        col += vec3(2.4,1.06,0.25)*glow*glow;
        float disc = 1.0-smoothstep(0.074,0.076+footprint,radius);
        float cirrus = strata(view*vec2(5.0,74.0)-drift+vec2(0.0,cloud*1.7));
        disc *= 0.08+0.92*smoothstep(0.26,0.54,cirrus);
        col *= 0.72+0.47*cirrus;
        col += vec3(11.0,7.8,3.6)*disc*smoothstep(0.24,0.63,veil+view.y*0.27);
        // Receding escarpments and the fine, irregular line of the buried city.
        for (int i = 0; i < 3; i++) {
            float k = float(i);
            float x = view.x+eye.x/(165.0-32.0*k)+k*9.3;
            if (view.y > 0.17) { break; }
            float ridge = strata(vec2(5.0*x,12.0+k));
            float ruins = hashCell(vec2(floor(x*230.0),k));
            float edge = 0.18*ridge-0.051-0.023*k+0.028*pow(ruins,8.0);
            col = mix(col,haze*(0.66-0.17*k),1.0-smoothstep(edge,edge+0.002,view.y));
        }
    }
    vec3 background = col;
    float dist = min(hit.x,150.0);
    if (!ground && hit.y >= 0.0) {
        vec3 world = eye+hit.x*ray;
        col = stone(hit,world,ray,light,visibility(world,solar,originX),hit.x*footprint);
    }
    if (ground) {
        dist = t;
        vec3 q = eye+t*ray;
        vec2 p = q.xz;
        float e = max(0.036,t*footprint);
        vec2 dx = vec2(e,0.0);
        vec2 dz = dx.yx;
        float grit = strata(p*17.0);
        // Sample the height cache for both the shading normal and low-angle
        // horizon occlusion. Spread the taps as their projected footprint grows.
        vec2 terrainUV = (p-origin)/48.0+vec2(0.5,0.0);
        float nx = fields(terrainUV-dx/48.0).r-fields(terrainUV+dx/48.0).r;
        float nz = fields(terrainUV-dz/48.0).r-fields(terrainUV+dz/48.0).r;
        vec3 n = normalize(vec3(nx,2.0*e,nz)+e*0.83*(grit-0.5)*vec3(1.0,0.0,-1.0));
        float shadow = visibility(q,solar,originX);
        float valley = 0.0;
        float relief = 0.0;
        float span = 0.17;
        for (int j = 0; j < 5; j++) {
            vec2 offset = span*light.xz/48.0;
            float rise = (fields(terrainUV+offset).r-q.y)/span;
            valley = max(valley,rise-light.y);
            relief += max(0.0,rise+(fields(terrainUV-offset).r-q.y)/span);
            span *= 2.15;
        }
        float inside = 1.0-smoothstep(0.38,0.49,max(abs(terrainUV.x-0.5),terrainUV.y-0.5));
        float ao = 1.0-inside*0.58*smoothstep(0.06,1.15,relief);
        shadow *= 1.0-inside*0.87*smoothstep(0.0,0.24,valley);
        float diffuse = max(0.0,dot(n,light))*shadow;
        float sand = strata(p*vec2(1.8,4.2)+vec2(grit));
        float bright = smoothstep(0.31,0.69,sand+0.53*(grit-0.5));
        col = vec3(0.009,0.006,0.008)+vec3(1.14,0.24,0.042)*ao*(0.065+diffuse)*(0.09+bright*1.6);
        float salt = 1.0-smoothstep(0.023,0.048,fields(terrainUV).r+0.055*(grit-0.5));
        // A rough reflective film pools on the salt flats. Trace the
        // skyline only here, keeping reflected silhouettes in world space.
        vec3 reflected = reflect(ray,n);
        float highlight = pow(max(0.0,dot(reflected,light)),135.0);
        col += vec3(0.61,0.23,0.065)*shadow*highlight*bright;
        if (salt > 0.01) {
            vec3 surface = normalize(vec3(0.0,1.0,0.0)+n*0.17+vec3(0.0,0.0,0.12)*(sand-0.5));
            vec3 bounce = reflect(ray,surface);
            vec2 mirror = city(q+0.05*bounce,bounce,56.0);
            float opening = 0.075+0.925*smoothstep(0.0,58.0,mirror.x);
            float glint = exp(-9.0*abs(bounce.x-solar.x));
            float gleam = smoothstep(0.988,0.999,dot(bounce,light));
            vec3 sheen = vec3(1.9,0.65,0.14)*(0.27+glint*1.68)+vec3(5.6,2.3,0.63)*gleam;
            col += salt*opening*sheen*bright*(0.29+0.71*shadow);
        }
        float fault = abs(sin(0.61*p.x+0.36*p.y-2.0*phase+1.6*sin(p.y*0.28+phase))+0.34*(sand-0.5));
        col += vec3(2.3,0.12,0.005)*upheaval*exp(-fault*28.0)*smoothstep(0.37,0.67,grit);
    }
    // Integrate windblown sheets only up to the first visible surface.
    float optical = 0.0;
    float sunlit = 0.0;
    float mass = 0.0;
    // Limit integration to the dust volume covered by the cache.
    float path = min(dist,59.0);
    if (ray.y > 0.0) { path = min(path,(12.0-eye.y)/ray.y); }
    if (ray.y < 0.0) { path = min(path,(-0.2-eye.y)/ray.y); }
    for (int i = 0; i < 16; i++) {
        float f = (float(i)+0.5)/16.0;
        vec3 q = eye+ray*path*f*f;
        float layer = exp(-max(q.y,0.0)*0.73);
        vec2 p = vec2(q.x*0.084+q.z*0.033,q.y*0.69+q.z*0.047)-drift*1.7;
        vec2 atlas = (p+vec2(10.0,3.0))/vec2(24.0,16.0);
        float billow = fields(atlas).g;
        float density = smoothstep(0.34,0.76,billow);
        float thickness = path*2.0*f/16.0;
        optical += thickness*layer*density;
        float scattering = thickness*(0.19+0.59*density)*exp(-max(0.0,q.y)*0.22);
        mass += scattering;
        sunlit += scattering*visibility(q,solar,originX);
    }
    float fog = dist*(0.0001+0.0006*dust+0.009*smoothstep(23.0,85.0,dist))+optical*(0.021+0.115*dust);
    if (ground) {
        col *= 0.43+0.57*smoothstep(3.0,17.0,dist);
        float farFade = smoothstep(21.0,49.0,dist);
        if (hit.x < 100.0) { farFade *= smoothstep(28.0,70.0,hit.x); }
        col = mix(col,background,farFade);
        fog = mix(fog,optical*0.13,farFade);
    }
    if (!ground && hit.y < 0.0) { fog = optical*0.13; }
    // A shallow bank of suspended sand obscures the far edge of the plain.
    float bank = exp(-abs(view.y+0.027)*27.0)*smoothstep(12.0,45.0,dist);
    float exposure = sunlit/max(0.001,mass);
    float extinction = fog+bank*(0.8+1.7*dust);
    vec3 suspended = haze*(0.33+0.74*exposure);
    col = mix(col,suspended,1.0-exp(-extinction));
    // Dust is strongly forward scattering near the disc. Integrate only
    // illuminated segments, fading the beams into the far extinction.
    float forward = 1.0/(1.0+22.0*radius*radius);
    float source = dust*forward*exp(-0.79*extinction);
    col += vec3(1.34,0.55,0.14)*source*sunlit*0.129;
    col *= exp(-0.13*source*(mass-sunlit));
    col *= max(0.0,1.0-0.29*dot(uv,uv)/(scale*scale));
    return vec4(col,dist);
}

void main() { fragColor = scene(v_texCoord); }

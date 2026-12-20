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
uniform float spread;
uniform float wind;
uniform float veil;
uniform float resin;
uniform float sunset;
uniform float focus;
uniform float motes;
uniform highp sampler2D landTex;
uniform highp sampler2D forksTex;
uniform highp sampler2D tilesTex;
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
    float t = 6.28318531*fract(time);
    return vec3(0.11+1.91*(travel-0.5),1.53+0.71*(altitude-0.5)+0.057*sin(3.0*t),2.26*(approach-0.5)+0.27*sin(2.0*t));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.32);
    vec2 yz = turn(vec2(film.y,0.923),-0.039+0.03*(altitude-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),0.213*(travel-0.5)+0.02);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float heightAt(vec2 p) {
    vec2 warped = p;
    warped.x -= (1.37/2.37)*min(p.x+10.0,0.0);
    warped.y -= (2.41/3.41)*max(p.y-18.0,0.0);
    vec2 texel = clamp(warped/0.028+vec2(698.5,123.5),vec2(0.0),vec2(1022.99,1022.99));
    vec2 f = fract(texel);
    ivec2 a = ivec2(texel);
    return mix(mix(texelFetch(landTex,a,0).x,texelFetch(landTex,a+ivec2(1,0),0).x,f.x),mix(texelFetch(landTex,a+ivec2(0,1),0).x,texelFetch(landTex,a+ivec2(1,1),0).x,f.x),f.y);
}
float ridge(vec3 eye, vec3 rd) {
    if (rd.y > 0.32) { return 133.0; }
    // A common horizontal sample sequence keeps grazing rays from
    // losing the far ridge when they pass close to a nearer rock.
    float invXZ = 1.0/max(0.16,length(rd.xz));
    float d = 0.31*invXZ;
    float prev = 0.0;
    for (int i = 0; i < 112; i++) {
        vec3 p = eye+rd*d;
        if (p.z > 39.0 || p.x > 8.81 || p.x < -28.0) { break; }
        float dy = p.y-heightAt(p.xz);
        if (dy <= 0.0) {
            for (int j = 0; j < 6; j++) {
                float s = 0.5*(prev+d);
                vec3 v = eye+rd*s;
                if (v.y > heightAt(v.xz)) { prev = s; } else { d = s; }
            }
            return d;
        }
        prev = d;
        d += 0.071*invXZ+0.028*d;
    }
    return 133.0;
}

// Tapered limb with a spherical join at either end. Negative start radius
// selects the tuft of leaves at a terminal node.
vec4 woody(vec3 eye, vec3 ray, float farT, int index, float t) {
    vec4 aa = texelFetch(forksTex,ivec2(0,index),0);
    vec4 bb = texelFetch(forksTex,ivec2(1,index),0);
    vec3 v = eye-aa.xyz;
    float a = dot(v,ray);
    float d = farT;
    if (aa.w < 0.0) {
        vec3 o = v*vec3(1.0,1.32,1.0);
        vec3 rd = ray*vec3(1.0,1.32,1.0);
        float h = dot(rd,rd);
        float k = -dot(rd,o)/h;
        vec3 q = (o+k*rd)/bb.w;
        float r = dot(q,q);
        if (r > 1.0 || k-bb.w > d) { return vec4(farT,-1.0,0.0,0.0); }
        vec3 pp = normalize(q+vec3(0.0001));
        float id = float(index);
        float tips = noise2(pp.xy*23.61+pp.z*vec2(36.0,15.0)+vec2(id+0.31*sin(t*3.0)*wind));
        float code = hashCell(vec2(id,71.0));
        float warp = 0.12*cos(4.11*pp.y+7.41*pp.x+23.61*code);
        float rr = 0.47+0.37*tips+warp;
        if (r < rr) { d = min(d,k-bb.w*sqrt((rr-r)/h)); }
        return vec4(d,float(index),tips,-1.0);
    }
    vec3 line = bb.xyz-aa.xyz;
    float l = length(line);
    vec3 axis = line/max(0.00001,l);
    float vx = dot(v,axis);
    float dx = dot(ray,axis);
    float slope = (bb.w-aa.w)/max(l,0.00001);
    float r = aa.w+slope*vx;
    float c0 = dot(v,v)-vx*vx-r*r;
    float c1 = a-vx*dx-r*slope*dx;
    float c2 = 1.0-(1.0+slope*slope)*dx*dx;
    float det = c1*c1-c2*c0;
    if (det > 0.0 && abs(c2) > 0.00001) {
        float root = (-c1-sqrt(det))/c2;
        float s = vx+dx*root;
        if (s > 0.0 && s < l && root > 0.0) { d = min(d,root); }
    }
    for (int j = 0; j < 2; j++) {
        float u = float(j);
        vec3 sep = v-line*u;
        float w = -dot(sep,ray);
        float disc = sq(mix(aa.w,bb.w,u))-dot(sep+ray*w,sep+ray*w);
        if (disc > 0.0) { d = min(d,w-sqrt(disc)); }
    }
    return vec4(d,float(index),clamp((vx+dx*d)/l,0.0,1.0),1.0);
}

vec4 discover(vec3 eye, vec3 rd, float limit, float t) {
    vec4 best = vec4(limit,-1.0,0.0,0.0);
    ivec2 tile = ivec2(floor(32.0*rd.xy/rd.z+vec2(64.0,40.0)));
    if (tile.x < 0 || tile.x >= 128 || tile.y < 0 || tile.y >= 80) { return best; }
    for (int k = 0; k < 19; k++) {
        vec4 words = texelFetch(tilesTex,tile+ivec2(k*128,0),0);
        if (dot(words,vec4(1.0)) < 0.5) { continue; }
        for (int c = 0; c < 4; c++) {
            uint bits = uint(words[c]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                int bit = int(log2(float(bits & (0u-bits)))+0.1);
                bits = bits & (bits-1u);
                vec4 h = woody(eye,rd,best.x,k*96+24*c+bit,t);
                if (h.x < best.x && h.x > 0.0) { best = h; }
            }
        }
    }
    return best;
}

vec3 sun() { return normalize(vec3(0.817,0.131+0.071*sunset,1.0)); }

vec3 cliffs(vec3 eye, vec3 rd, float t) {
    vec2 q = rd.xy/rd.z;
    float gap = length(rd-sun());
    vec2 p = q*vec2(4.09,9.54)+vec2(0.14*sin(t),0.14*cos(t));
    float billow = fbm(p+vec2(0.62*fbm(p*2.71)));
    float r = smoothstep(0.32,0.53,q.y+0.47*billow);
    vec3 warm = vec3(2.74,0.57,0.16);
    vec3 sky = mix(vec3(0.91,0.37,0.41),vec3(0.193,0.154,0.33),r);
    sky *= 0.23+1.71*sq(billow);
    sky += warm*exp(-6.01*gap)*(1.21-0.86*r);
    float silver = exp(-32.0*abs(q.y+billow*0.54-0.42));
    sky += warm*silver*exp(-3.6*gap);
    sky += vec3(5.91,3.17,1.79)*(1.0-smoothstep(0.018,0.022,gap)+0.37*exp(-18.61*gap));
    if (q.y < 0.211) {
        for (int i = 0; i < 5; i++) {
            float k = float(i);
            float x = q.x+eye.x/(370.0-81.0*k);
            float ridge = fbm(vec2(5.87*x,k*9.13));
            float cliffs = 0.091*smoothstep(0.37,0.429,ridge);
            float top = 0.021+0.103*ridge-0.101*k;
            if (i == 2 || i == 3) { top += cliffs; }
            float skirt = top-q.y;
            if (skirt > 0.0) {
                float crag = fbm(vec2(79.11*x-9.1*q.y,35.11*q.y)+vec2(k*4.61));
                vec3 stone = mix(vec3(0.51,0.267,0.391),vec3(0.071,0.044,0.131),0.25*k);
                vec3 lit = vec3(0.27,0.109,0.141)*sq(crag)*sq(crag);
                float shade = 0.47+0.59*crag+0.39*ridge;
                sky = stone*shade+lit+warm*exp(-5.61*gap)*0.21;
            }
            if (q.y < top+0.091) {
                vec2 drift = vec2(sin(t+0.95*k),cos(t+k))*vec2(0.47,0.22);
                vec2 cloudUV = vec2(4.41*x+7.61*k,q.y*9.61)+drift;
                float cloud = fbm(cloudUV+vec2(0.61*fbm(2.37*cloudUV)));
                float mist = smoothstep(0.46,0.77,cloud+0.81*skirt)*smoothstep(-0.066,0.039,skirt);
                sky = mix(sky,vec3(0.597,0.439,0.797)*(0.26+1.78*sq(cloud)),mist);
            }
        }
    }
    vec2 direction = q-vec2(0.817,0.131+0.071*sunset);
    float radius = length(direction);
    vec2 beam = direction/max(0.001,radius);
    float shaft = beam.x;
    float rays = noise2(vec2(shaft*8.1+0.31*sin(t),beam.y*3.71));
    sky += warm*exp(-3.36*gap)*rays*rays*1.19*smoothstep(0.016,0.121,-direction.y);
    return sky;
}

vec3 bark(vec3 p, vec3 rd, vec4 hit, float t) {
    int i = int(hit.y);
    vec4 aa = texelFetch(forksTex,ivec2(0,i),0);
    vec4 bb = texelFetch(forksTex,ivec2(1,i),0);
    float seed = hashCell(vec2(hit.y,0.0));
    if (hit.w < 0.0) {
        vec3 n = normalize((p-aa.xyz)*vec3(1.0,1.74,1.0));
        vec2 uv = vec2(n.x+0.36*n.z,n.y+0.31*n.z+0.73);
        uv = turn(uv,0.91*(seed-0.46));
        uv += vec2(0.094*cos(2.0*t+seed*4.61)*wind,0.17*seed);
        float width = 1.0/max(0.23,length(uv));
        float spike = noise2(uv*width*(26.0+22.1*seed)+vec2(seed*81.0,wind*0.44*sin(t*3.0)));
        float dark = smoothstep(0.309,0.74,spike);
        float up = sat(0.18+0.89*n.y+0.33*hit.z);
        float hot = sat(dot(n,sun())+0.24);
        vec3 leaf = mix(vec3(0.017,0.031,0.019),vec3(0.22,0.28,0.116),0.16*seed+0.76*up);
        leaf *= 0.13+0.59*dark+0.21*seed+0.11*hit.z;
        float rim = pow(1.0-sat(-dot(rd,n)),3.2);
        leaf += vec3(3.81,1.74,0.46)*(rim+0.49*up)*hot*sq(spike);
        float tips = smoothstep(0.69,0.89,spike)*(0.43+0.57*hit.z);
        leaf += vec3(1.26,0.83,0.15)*tips*sq(hot+0.26)*rim;
        return leaf;
    }
    vec3 core = mix(aa.xyz,bb.xyz,hit.z);
    vec3 n = normalize(p-core);
    // Rotate the section into the resting limb using the shortest arc.
    vec3 restA = texelFetch(forksTex,ivec2(3,i),0).xyz;
    vec3 restB = texelFetch(forksTex,ivec2(4,i),0).xyz;
    vec3 axis = normalize(bb.xyz-aa.xyz);
    vec3 refAxis = normalize(restB-restA);
    vec3 v = cross(axis,refAxis);
    vec3 radial = p-core;
    vec3 offset = cross(v,radial);
    vec3 surface = mix(restA,restB,hit.z)+radial+offset+cross(v,offset)/max(0.0001,1.0+dot(axis,refAxis));
    vec2 q = vec2(dot(surface.xz,vec2(0.71,0.67))*4.21,1.81*surface.y);
    float fold = fbm(q*3.01+vec2(0.51*fbm(q)));
    float flint = noise2(surface.xy*48.0+surface.zy*38.0);
    float barkGrain = fbm(vec2(surface.x*71.1+surface.z*56.0,surface.y*9.64)+vec2(fold*4.61));
    vec3 skin = mix(vec3(0.141,0.091,0.074),vec3(0.62,0.55,0.49),smoothstep(0.21,0.717,fold));
    skin *= (0.41+0.76*barkGrain+0.44*flint);
    float lichen = smoothstep(0.62,0.79,fbm(surface.xy*14.0+surface.zy*6.71));
    skin = mix(skin,vec3(0.73,0.71,0.53)*flint,0.91*lichen);
    float gash = surface.x*1.67+0.087*surface.z+fold*0.19+0.109*sin(4.51*surface.y);
    float cut = abs(fract(gash)-0.5);
    float scar = (1.0-smoothstep(0.007,0.033+0.023*resin,cut))*smoothstep(0.43,0.69,fbm(surface.xy*1.6+vec2(2.9)));
    skin = mix(skin,vec3(0.54,0.002,0.003),scar*sat(2.0*resin));
    vec3 normal = normalize(n+vec3(0.46*fold-0.23,0.44*flint-0.21,0.38*barkGrain-0.2));
    float rim = pow(1.0-sat(-dot(rd,normal)),2.2);
    float sunward = sat(dot(normal,sun())+0.081);
    float occlusion = mix(0.91,0.18,smoothstep(1.13,3.21,p.y));
    float shade = smoothstep(1.71,2.93,length(p.xz-vec2(-2.86,7.53)+vec2(0.84,0.59)));
    sunward *= 0.34+0.66*shade;
    vec3 light = vec3(0.59,0.593,0.71)*occlusion+vec3(3.61,1.81,0.67)*sunward;
    float glimmer = pow(1.0-sat(-dot(rd,n)),3.1)*sat(0.61+n.x*0.83);
    float flake = noise2(94.0*surface.xy+surface.zy*86.0);
    float ring = sin(62.0*dot(surface,refAxis)+4.11*barkGrain);
    vec3 woody = skin*(0.71+0.37*flake+0.107*ring);
    vec3 hot = vec3(3.71,1.53,0.37)*(rim*sunward*sq(flint)+0.53*glimmer*flake);
    float groove = exp(-53.0*cut)*smoothstep(0.31,0.73,barkGrain);
    return light*woody+hot+vec3(0.21,0.009,0.005)*groove*resin;
}

vec3 stone(vec3 p, vec3 rd, float t) {
    float stepX = 0.017;
    vec2 dx = vec2(stepX,0.0);
    vec3 n = normalize(vec3(heightAt(p.xz-dx)-heightAt(p.xz+dx),2.0*stepX,heightAt(p.xz-dx.yx)-heightAt(p.xz+dx.yx)));
    float grain = noise2(p.xz*81.0+p.yy*27.0);
    float cut = fbm(p.xy*4.61+p.zy*5.11);
    float fleck = noise2(163.0*p.xy+71.0*p.zy);
    n = normalize(n+vec3(0.31*(cut-0.61),0.39*(grain-0.49),0.34*(fleck-0.53)));
    float crag = fbm(p.xz*12.41+vec2(5.6*p.y));
    float path = abs(p.x-0.19-0.071*p.z-0.41*sin(p.z*0.69+0.73));
    float clay = 1.0-smoothstep(0.16,0.89,path+0.24*grain);
    float plant = smoothstep(0.62,0.81,noise2(p.xz*1.61)+0.096*crag)*step(0.5,n.y)*(1.0-clay);
    vec3 rock = mix(vec3(0.27,0.23,0.24),vec3(0.63,0.31,0.19),clay);
    rock = mix(rock,vec3(0.14,0.17,0.041),plant);
    rock *= (0.041+0.747*crag+0.41*grain+0.38*fleck)*smoothstep(0.11,0.48,crag);
    float hot = sat(dot(n,sun())+0.11);
    float ao = sat(0.94+(p.y-heightAt(p.xz+vec2(0.12,0.34)))*1.3);
    float selfShadow = 0.0;
    for (int i = 1; i < 11; i++) {
        float x = float(i);
        float s = 0.034*x+0.021*x*x;
        vec3 q = p+sun()*s;
        selfShadow = max(selfShadow,(heightAt(q.xz)-q.y-0.018)/s);
    }
    hot *= 1.0-smoothstep(0.0,0.29,selfShadow);
    float glint = pow(sat(dot(reflect(rd,n),sun())),17.0);
    vec3 light = vec3(0.32,0.31,0.51)*ao+vec3(2.61,1.31,0.49)*hot+vec3(0.05,0.03,0.031);
    return rock*light+vec3(1.91,0.86,0.37)*glint*grain;
}


// A loose rosette of succulent leaves. Each blade is a tapered ellipsoid.
vec4 aloe(vec3 ro, vec3 rd, vec2 xz, float size, float id, vec4 previous, float t) {
    vec3 root = vec3(xz.x,heightAt(xz)-0.087,xz.y);
    vec3 o = ro-root;
    if (dot(root-ro,rd) > previous.w+0.71*size || length(o-rd*dot(rd,o)) > 0.77*size) { return previous; }
    vec4 result = previous;
    for (int i = 0; i < 19; i++) {
        float k = float(i);
        float a = k*2.39996+id;
        float r = hashCell(vec2(k,id));
        vec3 dir = vec3(sin(a),0.0,cos(a));
        vec3 axis = normalize(dir*(0.35+1.61*k/19.0)+vec3(0.031*sin(t+k)*wind,1.0,0.0));
        float h = size*(0.156+0.119*r);
        vec3 v = o-axis*h;
        float s = 0.11+0.136*r;
        vec3 ray = rd-(1.0-s)*axis*dot(rd,axis);
        vec3 p = v-(1.0-s)*axis*dot(v,axis);
        float c = dot(ray,ray);
        float d = -dot(p,ray)/c;
        vec3 point = p+d*ray;
        float tip = sat(0.45+0.54*dot(v+d*rd,axis)/h);
        float taper = 1.0-0.91*smoothstep(0.42,1.0,tip);
        float disc = sq(h*s*taper)-dot(point,point);
        if (disc <= 0.0) { continue; }
        float g = d-sqrt(disc/c);
        if (g > result.w || g < 0.031) { continue; }
        vec3 w = p+ray*g;
        vec3 n = normalize(w-(1.0-s)*axis*dot(w,axis));
        float offset = dot(v+g*rd,axis)/h;
        float light = sat(0.26+dot(sun(),n));
        float edge = sq(1.0-sat(-dot(rd,n)));
        vec3 color = vec3(0.053,0.153,0.131)*(0.51+0.36*offset)*(0.46+0.41*r+light);
        float line = sat(1.0-abs(dot(n,dir)));
        float scratches = noise2((ro.xy+rd.xy*g)*314.0);
        color *= 0.39+0.56*line+0.47*scratches;
        color += vec3(0.013,0.043,0.056)*sat(1.0+offset)*sq(line);
        color += vec3(1.81,0.81,0.139)*edge*(0.073+light);
        color += vec3(0.49,0.076,0.019)*smoothstep(0.89,1.0,offset);
        result = vec4(color,g);
    }
    return result;
}

vec4 verge(vec3 eye, vec3 rd, vec4 back, float t) {
    vec4 pixel = back;
    if (rd.y > 0.06) { return pixel; }
    pixel = aloe(eye,rd,vec2(-1.71,3.43),1.24,1.0,pixel,t);
    pixel = aloe(eye,rd,vec2(1.93,3.89),0.81,2.0,pixel,t);
    for (int i = 0; i < 12; i++) {
        float k = float(i);
        float r = hashCell(vec2(k,8.0));
        float z = 4.62+0.91*k;
        float x = (1.0-4.0*fract(k*0.5))*(1.04+r*2.21)+0.074*z;
        pixel = aloe(eye,rd,vec2(x,z),0.61+0.39*r,13.0+k,pixel,t);
    }
    for (int i = 0; i < 24; i++) {
        float k = float(i);
        float d = (11.3-k*0.407-eye.z)/rd.z;
        if (d < 0.11 || d > pixel.w) { continue; }
        vec3 p = eye+rd*d;
        float trail = p.x-0.19-0.071*p.z-0.41*sin(p.z*0.69+0.73);
        if (abs(trail) < 0.59 || abs(trail) > 3.76) { continue; }
        float tuft = floor(p.x*1.67+k*3.41);
        float rootX = (tuft+0.5-k*3.41)/1.67;
        float h = p.y-heightAt(vec2(rootX,p.z))+0.043;
        if (h < 0.0 || h > 0.43) { continue; }
        float u = p.x*1.67+k*3.41;
        float cell = floor(u);
        float a = hashCell(vec2(cell,k));
        if (a < 0.54) { continue; }
        float wave = wind*sin(2.0*t+k*1.71+cell);
        float blade = (u-cell-0.5)*(1.77-h*2.36)-h*h*wave*0.69-h*0.33*sin(a*72.0+1.7*cell);
        blade += 0.057*h*sin(6.0*blade+7.13*h+cell);
        float id = floor(blade*41.0);
        float r = hashCell(vec2(id,cell+k*17.0));
        float lengthY = (0.094+0.187*r)*sat(1.0-abs(blade)*2.1);
        if (h > lengthY) { continue; }
        float thickness = 0.21*(1.0-h/max(0.003,lengthY))+0.069;
        float x = abs(fract(blade*41.0)-0.5);
        float opacity = (1.0-smoothstep(thickness,thickness+0.14,x))*smoothstep(0.0,0.081,h);
        vec3 wheat = vec3(1.37,0.66,0.26)*(0.147+sq(r))*sat(3.76*h)*(0.41+0.74*noise2(p.xz*13.0));
        pixel = vec4(mix(pixel.rgb,wheat,opacity),mix(pixel.w,d,step(0.5,opacity)));
    }
    return pixel;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 rd = viewRay(uv);
    float t = fract(time)*6.28318531;
    float ground = ridge(eye,rd);
    vec4 hit = discover(eye,rd,ground,t);
    vec3 color = vec3(0.0);
    if (hit.y > -0.5) { color = bark(eye+rd*hit.x,rd,hit,t); }
    else if (ground < 132.0) { color = stone(eye+rd*ground,rd,t); }
    else { color = cliffs(eye,rd,t); }
    vec4 plants = verge(eye,rd,vec4(color,hit.x),t);
    color = plants.rgb;
    hit.x = plants.a;
    if (hit.x < 132.0) {
        vec3 air = vec3(0.361,0.21,0.39)+vec3(0.29,0.074,0.037)*exp(-6.0*length(rd-sun()));
        color = mix(color,air,1.0-exp(-max(0.0,hit.x-6.0)*0.063*veil));
    }
    return vec4(color,hit.x);
}

void main() { fragColor = draw(v_texCoord); }

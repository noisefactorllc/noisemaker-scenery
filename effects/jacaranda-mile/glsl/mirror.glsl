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
uniform float flowers;
uniform float breeze;
uniform float sunlight;
uniform float petals;
uniform float wetness;
uniform float lamps;
uniform highp sampler2D woodTex;
uniform highp sampler2D binsTex;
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

float season() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float street(float z) {
    float a = 6.28318530718*fract(z/40.0);
    return 0.91*sin(a-0.17)+0.481*cos(a*2.0+1.271);
}
vec3 camera() {
    float z = 40.0*fract(travel);
    return vec3(street(z)+1.351*(approach-0.5),1.091+1.071*altitude+0.039*sin(4.0*season()),z);
}
vec3 viewRay(vec2 uv) {
    float t = season();
    float tall = 1.0-smoothstep(0.67,1.51,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.137*resolution.x);
    p = turn(p,0.017*sin(2.0*t+0.411));
    float angle = 0.051*cos(2.0*t)+(street(40.0*fract(travel)+15.0)-camera().x)/15.0;
    vec2 yz = turn(vec2(p.y,1.061-0.291*tall),-0.077-0.041*cos(t)-0.071*tall);
    vec2 xz = turn(vec2(p.x,yz.y),-angle);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.34,0.391,1.0)); }

vec3 shadeTrunk(vec3 p, vec3 n, vec3 axis, vec3 ray) {
    vec3 t = normalize(cross(axis,vec3(0.271,0.211,0.837)));
    vec3 b = cross(t,axis);
    float s = dot(p,axis);
    float a = dot(t,p)+0.39*dot(b,p)+0.073*dot(b,n);
    a += 0.087*noise2(vec2(a*7.0,s*3.0));
    vec2 st = vec2(a,s);
    float groove = fbm(st*vec2(41.11,6.93));
    float hair = noise2(st*vec2(211.17,21.71));
    float ridges = sat(0.61*groove+0.41*hair+0.11*noise2(p.xz*127.1));
    float l = sat(dot(n,sun())+0.79*(hair-0.461)+0.141);
    float rim = pow(1.0-sat(dot(-ray,n)),3.0);
    vec3 bark = mix(vec3(0.017,0.011,0.019),vec3(0.33,0.189,0.091),smoothstep(0.29,0.747,ridges));
    vec3 shade = vec3(0.491,0.521,0.811)*(0.757+0.37*n.y);
    vec3 highlight = vec3(4.13,2.711,1.31)*l*(0.19+0.81*smoothstep(0.27,0.61,groove));
    return bark*(shade+highlight)+vec3(0.371,0.171,0.071)*rim*l;
}
vec3 clusters(vec3 p, vec3 n, vec3 ray, float id) {
    vec2 uv = p.xy+p.z*vec2(-0.311,-0.71);
    vec2 layer = p.zy+p.x*vec2(0.391,0.781);
    float spray = 0.57*fbm(uv*7.171)+0.43*fbm(layer*5.911);
    float petal = 0.46*noise2(uv*77.71)+0.54*noise2(layer*51.77);
    float moss = noise2(uv*2.71);
    float key = sat(dot(sun(),n)+0.27+0.711*(petal-0.47));
    float hot = bell(3.491*length(ray-sun()));
    vec3 cool = vec3(0.049,0.009,0.141);
    vec3 warm = vec3(0.711,0.237,1.191);
    float k = smoothstep(0.377,0.777,0.511*spray+0.311*petal+0.31*moss);
    vec3 c = mix(cool,warm,k);
    float green = smoothstep(0.641,0.74,0.731*hashCell(vec2(id,11.0))+0.47*moss);
    c = mix(c,mix(vec3(0.019,0.051,0.009),vec3(1.371,1.311,0.09),k),green);
    float hole = smoothstep(0.37,0.591,spray);
    float f = 0.331+0.131*n.y+0.291*petal;
    vec3 sunlit = vec3(2.911,1.671,1.31)*key*(0.14+0.71*hole);
    vec3 haze = vec3(0.319,0.19,0.711)*hole*petal*(1.0-0.77*green);
    vec3 glint = vec3(2.271,0.671,0.31)*hot*sq(petal)*hole;
    return c*(vec3(0.571,0.791,1.31)*f+sunlit)+haze+glint;
}
vec4 canopy(vec3 ray, vec4 bg, int mirrorEye) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    cell.y += 46*mirrorEye;
    float dy = 2.0*camera().y*float(mirrorEye);
    float nearest = bg.a;
    vec3 normal = vec3(0.0,1.0,0.0);
    vec3 point = vec3(0.0);
    vec3 tangent = vec3(0.0);
    float leaf = -1.0;
    for (int i = 0; i < 16; i++) {
        vec4 words = texelFetch(binsTex,cell+ivec2(56*i,0),0);
        if (dot(vec4(1.0),words)<0.5) { continue; }
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                int k = 20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 a = texelFetch(woodTex,ivec2(k,2*i),0);
                vec4 b = texelFetch(woodTex,ivec2(k,2*i+1),0);
                a.y += dy;
                b.y += dy;
                float tip = b.w;
                if (k >= 24) { tip = 0.019; }
                vec3 axis = b.xyz-a.xyz;
                vec3 proj = axis-ray*dot(ray,axis);
                float s = sat(-dot(proj,a.xyz)/max(0.000001,dot(proj,proj)));
                vec3 c = a.xyz+s*axis;
                float d = dot(ray,c);
                float w = mix(a.w,tip,s);
                vec3 delta = ray*d-c;
                float h = w*w-dot(delta,delta);
                if (h>0.0 && d-w < nearest && d > 0.1) {
                    float hit = d-sqrt(h);
                    if (hit < nearest) {
                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = ray*hit-a.xyz;
                        tangent = normalize(axis);
                        leaf = -1.0;
                    }
                }
                if (k < 24 || b.z-b.w*1.13 > nearest*ray.z) { continue; }
                float radius = b.w*(0.73+0.391*flowers);
                vec3 scale = vec3(1.0,1.411,1.0);
                vec3 v = b.xyz*scale;
                vec3 dir = ray*scale;
                float u = dot(v,dir)/dot(dir,dir);
                if (u < 0.0 || u-radius > nearest) { continue; }
                vec3 off = (u*dir-v)/radius;
                float r2 = dot(off,off);
                if (r2>1.0) { continue; }
                vec2 uv = off.xy+vec2(-0.311,-0.791)*off.z+vec2(float(k),float(i%8));
                vec2 cut = off.zy+vec2(0.391,0.781)*off.x+vec2(float(k)*0.39,0.0);
                float leafage = noise2(uv*6.917);
                float pod = noise2(cut*19.31);
                float high = 0.017+0.337*leafage+0.437*pod+0.197*noise2(uv*39.73);
                if (r2 >= high || pod+leafage<0.391) { continue; }
                float entry = u-radius*sqrt((high-r2)/dot(dir,dir));
                if (entry>=nearest) { continue; }
                nearest = entry;
                point = ray*entry-b.xyz;
                normal = normalize(point*scale*scale);
                leaf = float(k+80*(i%8));
            }
        }
    }
    if (nearest >= bg.a) { return bg; }
    vec3 c = vec3(0.0);
    if (leaf < 0.0) {
        c = shadeTrunk(point,normal,tangent,ray);
        float h = camera().y*(1.0-2.0*float(mirrorEye))+nearest*ray.y;
        c *= 0.33+0.67*smoothstep(0.091,0.719,h);
    }
    else { c = clusters(point,normal,ray,leaf); }
    float amount = 1.0-smoothstep(39.0,54.0,nearest);
    return vec4(mix(bg.rgb,c,amount),mix(bg.a,nearest,amount));
}
float bands(float d, float r, float aa) { return 1.0-smoothstep(max(0.0,r-aa),r+aa,abs(d)); }

vec3 sky(vec3 ray) {
    float d = length(ray-sun());
    vec3 light = vec3(19.71,8.11,2.471)*bell(d*31.31)+vec3(3.17,1.17,0.31)*bell(d*6.9);
    float cloud = fbm(ray.xy*6.137);
    vec3 c = mix(vec3(0.171,0.331,0.791),vec3(1.711,1.351,1.511),cloud);
    c += light*sunlight;
    return c;
}


float lanternProfile(float y) {
    float body = 0.067+0.039*bell((y-0.39)*0.97);
    body += 0.111*(1.0-smoothstep(0.83,0.971,y))+0.071*bell(13.1*(y-0.21));
    body += 0.067*bell((y-1.03)*19.0)+0.079*bell((y-3.131)*17.0);
    if (y>3.191) {
        body = 0.171+0.121*sat((y-3.191)/0.57)+0.049*bell((y-3.79)*41.0);
        body *= 1.0-smoothstep(3.791,4.041,y);
        body += 0.043*bell((y-4.039)*19.1);
    }
    return body;
}
vec4 lanterns(vec3 eye, vec3 ray, vec4 bg) {
    vec4 front = bg;
    float cosY = length(ray.xz);
    vec2 rd = ray.xz/max(0.001,cosY);
    for (int j = 0; j<8; j++) {
        float side = 2.0*float(j%2)-1.0;
        float z = 1.83+10.0*float(j/2)+0.39*side;
        vec2 pos = vec2(street(z)+4.27*side-eye.x,40.0*fract((z-eye.z+1.0)/40.0)-1.0);
        float along = dot(rd,pos);
        float crossX = pos.x*rd.y-pos.y*rd.x;
        if (abs(crossX)>1.11 || along<0.537) { continue; }
        float d = along/cosY;
        if (d-0.53 > front.a) { continue; }
        float h = eye.y+ray.y*d;
        if (h<0.0 || h>4.77) { continue; }
        float beam = lamps*bell(3.0*length(vec2(crossX,h-3.51)));
        vec3 fire = vec3(3.17,1.319,0.271);
        front = vec4(front.rgb+fire*0.19*beam,front.a);
        float w = lanternProfile(h);
        float r = crossX/max(0.001,w);
        float aa = 0.79*d/resolution.y;
        float occ = bands(crossX,w,aa);
        if (occ<0.01 || h>4.11) { continue; }
        float facing = sqrt(max(0.0,1.0-r*r));
        float gloss = bell((r+0.471)*19.0)+0.47*bell((r-0.73)*31.0);
        float ribs = 0.31+0.271*pow(abs(sin(r*14.17)),7.0);
        vec3 c = vec3(0.071,0.071,0.091)*(ribs+0.311*abs(r))+vec3(0.581,0.309,0.119)*gloss;
        if (h>3.247 && h<3.739) {
            float glass = smoothstep(0.041,0.147,abs(abs(r)-0.481))*smoothstep(0.017,0.159,1.0-abs(r));
            float core = bell(11.1*(h-3.471))*bell(2.67*r);
            c += glass*(vec3(0.271,0.161,0.091)*facing+fire*lamps*(0.29+core*3.111));
        }
        float a = occ*(1.0-smoothstep(31.0,37.71,d));
        front = mix(front,vec4(c,d-w*facing/cosY),a);
    }
    return front;
}
vec4 draw(vec2 uv) {
    vec3 ray = viewRay(uv)*vec3(1.0,-1.0,1.0);
    if (ray.y < 0.0) { return vec4(0.0); }
    vec4 bg = vec4(sky(ray),111.0);
    return lanterns(camera()*vec3(1.0,-1.0,1.0),ray,canopy(ray,bg,1));
}

void main() { fragColor = draw(v_texCoord); }

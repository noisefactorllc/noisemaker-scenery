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
    return vec3(-1.617+1.271*(travel-0.5)+0.137*sin(w*2.0),0.157+altitude*0.217,1.417*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float mobile = 1.0-smoothstep(0.68,1.49,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.29);
    vec2 yz = turn(vec2(film.y,0.987-0.081*mobile),-0.189-0.047*(altitude-0.5)-0.091*mobile);
    vec2 xz = turn(vec2(film.x,yz.y),0.279-0.193*mobile-0.171*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,max(0.013,xz.y)));
}
vec3 sunDir() { return normalize(vec3(-0.13+0.169*(daylight-0.5),0.537,1.0)); }

vec4 bark(vec2 q) {
    vec2 uv = abs(fract(q/6.0)*2.0-vec2(1.0));
    return texelFetch(gardenTex,ivec2(uv*767.99),0);
}
float grid(float x, float w, float aa) {
    return 1.0-smoothstep(max(0.0,w-aa),w+aa,abs(fract(x+0.5)-0.5));
}
float shadow(vec3 p) {
    vec3 d = sunDir();
    vec2 q = p.xz-d.xz*(p.y/d.y);
    vec4 b = bark(q*0.41+vec2(0.47,0.13));
    float opening = min(abs(q.y-2.11),abs(q.y-6.73)*1.31);
    float vent = max(bell(opening*2.11),bell((q.x+2.091)*3.11));
    float openSky = smoothstep(-0.019,0.071,b.z-0.103+0.131*vent)*0.731+0.539*vent;
    return 0.073+0.927*openSky*(1.0-0.891*grid(q.y/3.71,0.041,0.037))*(1.0-0.81*grid(q.x/1.71,0.032,0.019));
}
vec3 canopy(vec3 ray, vec2 q) {
    vec2 bend = 0.23*vec2(sin(q.y*3.17+q.x),cos(q.x*2.71-q.y));
    vec4 b = bark(turn(q+bend,0.43));
    float back = max(0.0,dot(ray,sunDir()));
    float sky = smoothstep(-0.047,0.051,b.z+0.081*ray.y-0.093);
    sky = max(sky,pow(back,157.0)*0.93);
    vec3 color = vec3(0.51,0.71,0.87)+vec3(0.87,0.71,0.319)*pow(back,13.0);
    color += vec3(2.41,1.41,0.391)*pow(back,911.0);
    vec3 green = vec3(0.619,0.751,0.091)*sq(sat(b.x*1.13+b.z*1.93+0.04))*mix(0.47,1.1,b.w);
    return mix(green,color,sky);
}
vec3 bronze(vec3 p, vec3 n, vec3 ray, vec2 q, float gold) {
    vec4 m = bark(q);
    vec4 s = bark(q*4.1);
    float age = smoothstep(0.437,0.61,m.x*0.81+s.y*0.291+0.131*(m.w-0.5));
    vec3 albedo = mix(vec3(0.061,0.187,0.143),vec3(0.319,0.111,0.019),age);
    albedo = mix(albedo,vec3(0.831,0.447,0.091),gold*(0.47+0.53*m.y));
    float l = shadow(p);
    vec3 h = normalize(sunDir()-ray);
    float spec = pow(sat(dot(n,h)),23.0+101.0*m.y);
    float edge = sq(sat(1.0+dot(ray,n)));
    float spark = smoothstep(0.59,0.77,m.y+0.087*s.w);
    float lambert = 0.39+0.571*sat(n.x-n.z);
    albedo *= (0.51+1.71*lambert);
    spec += 0.171*edge*lambert+spark*0.131*lambert;
    vec3 light = vec3(1.0,0.871,0.49);
    vec3 soil = mix(albedo,vec3(0.149,0.223,0.009),smoothstep(0.071,0.211,s.z+0.17*(0.49-p.y))*0.89);
    return (soil*(0.237+0.11*n.y+1.21*l*sat(dot(n,sunDir()))+0.471*gold)+light*(spec*(l+0.23)+edge*(0.137+0.391*gold)))*(0.431+m.y*s.y*1.91);
}

// Barrel vault, terminal fanlight and arched side bays.
vec4 shell(vec3 eye, vec3 ray) {
    float endD = (24.19-eye.z)/max(0.001,ray.z);
    float side = sign(ray.x);
    float wallD = (3.281-side*eye.x)/max(0.0001,abs(ray.x));
    vec2 o = (eye.xy-vec2(0.0,3.551))/vec2(3.281,3.19);
    vec2 d = ray.xy/vec2(3.281,3.19);
    float b = dot(o,d);
    float a = max(0.00001,dot(d,d));
    float h = b*b-a*(dot(o,o)-1.0);
    float topD = (sqrt(max(0.0,h))-b)/a;
    bool roof = h>0.0 && topD>0.0 && eye.y+ray.y*topD>3.551;
    float depth = wallD;
    if (roof) { depth = topD; }
    depth = min(depth,endD);
    vec3 p = eye+ray*depth;
    float aa = min(0.13,depth*0.0021);
    vec2 q = vec2(p.z-1.611,p.y);
    vec3 n = vec3(-side,0.0,0.0);
    float core = 0.0;
    float gild = 0.0;
    float glass = 0.0;
    if (depth==endD) {
        vec2 e = p.xy-vec2(0.0,3.371);
        float r = length(e);
        float angle = atan(e.y,e.x);
        q = p.xy;
        n = vec3(0.0,0.0,-1.0);
        if (e.y>0.0) {
            glass = max(grid(r*2.0,0.031,aa),grid(angle*6.366198,0.057,aa));
            core = max(1.0-step(0.31,r),max(step(2.731,r),grid(r/2.49,0.017,aa*0.31)));
            gild = grid(r*2.0,0.051,aa);
        } else {
            glass = max(grid(q.x*2.0,0.029,aa),grid(q.y*1.63,0.031,aa));
            core = max(grid(q.x/1.871,0.071,aa*0.47),step(3.241,p.y));
        }
    } else if (roof) {
        n = -normalize(vec3(p.x/3.281,(p.y-3.551)/3.19,0.0));
        q.y = 3.281*atan(-n.x,-n.y);
        core = max(grid(q.x/3.71,0.031,0.31*aa),grid(q.y/2.801,0.011,0.39*aa));
        gild = grid((abs(fract(q.x/3.71+0.5)-0.5)-0.022)*2.0,0.004,0.61*aa);
        glass = max(grid(q.x*1.887,0.017,aa),grid(q.y*1.786,0.021,aa));
    } else {
        float x = (fract(q.x/3.71)-0.5)*3.71;
        float r = length(vec2(x,max(0.0,(p.y-1.971)*1.13)));
        float scroll = length(vec2(abs(x)-1.413,p.y-3.211));
        float phi = atan(p.y-3.211,abs(x)-1.413);
        core = max(step(1.619,r),step(3.39,p.y));
        gild = max(bell(91.0*(r-1.671)),bell(91.0*(r-1.721)));
        gild += bell(121.0*(scroll-0.181))+step(scroll,0.161)*grid(phi*1.911,0.063,aa);
        gild += 0.131*grid(sin(23.0*x)+p.y*7.1,0.09,aa)*smoothstep(1.71,1.98,r);
        glass = 0.71*max(grid(q.x*1.887,0.043,aa),grid(q.y*1.786,0.041,aa));
    }
    vec4 wear = bark(q*0.61);
    vec3 sky = canopy(ray,q*0.53+ray.xy*0.39);
    if (depth==wallD) { sky = mix(sky,canopy(ray,q*0.311+ray.zy*1.119),0.417); sky *= vec3(0.547,0.631,0.319); }
    vec3 material = bronze(p,n,ray,q*0.71,sat(gild));
    if (depth==wallD) {
        float x = (fract(q.x/3.71)-0.5)*3.71;
        float r = length(vec2(x,max(0.0,(p.y-1.971)*1.13)));
        float r0 = length(vec2(abs(x)-1.373,p.y-3.177));
        float phi = atan(p.y-3.177,abs(x)-1.373);
        float filigree = bell(91.0*(r0-0.219))+bell(91.0*(r0-0.157))+step(r0,0.181)*grid(phi*2.546,0.081,aa);
        filigree += 0.211*grid(q.x*5.31+sin(p.y*31.711),0.131,aa)*step(0.247,r0);
        core = max(core,smoothstep(1.431,1.471,r));
        filigree *= core;
        float jewel = bell((r-1.579)*71.0);
        material += vec3(0.71,0.387,0.011)*jewel;
        material += vec3(1.231,0.713,0.131)*(filigree+bell((r-1.511)*81.0))*(0.31+0.691*wear.x);
    }
    float keep = step(0.217,hashCell(floor(q*vec2(1.887,1.786))));
    vec3 pane = mix(sky,vec3(0.111,0.121,0.091),keep*(0.061+0.239*wear.y));
    vec3 c = mix(pane,material,sat(max(core,glass*0.93)));
    return vec4(c,depth);
}

vec4 posts(vec4 hit, vec3 eye, vec3 ray) {
    float side = sign(ray.x);
    float depth = hit.w;
    vec3 normal = vec3(0.0);
    vec3 p = vec3(0.0);
    float gilt = 0.0;
    float inv = 1.0/max(dot(ray.xz,ray.xz),0.00001);
    for (int k = 0; k < 7; k++) {
        vec2 center = vec2(side*3.261,1.611+3.71*float(k));
        if (center.y-0.57>eye.z+depth*ray.z) { break; }
        vec2 o = eye.xz-center;
        float b = dot(o,ray.xz)*inv;
        float delta = sq(b)-dot(o,o)*inv;
        if (delta+0.23*inv<0.0) { continue; }
        for (int j = 0; j < 7; j++) {
            float r = 0.241;
            float lo = 0.0;
            float hi = 3.911;
            float f = 0.0;
            if (j==1) { r = 0.431; hi = 0.529; }
            if (j==2) { r = 0.391; hi = 0.731; }
            if (j==3) { r = 0.421; hi = 0.807; lo = 0.701; f = 1.0; }
            if (j==4) { r = 0.313; hi = 0.859; }
            if (j==5) { r = 0.353; lo = 3.329; f = 1.0; }
            if (j==6) { r = 0.397; lo = 3.431; }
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
                cap = -sign(ray.y);
            }
            if (t<=0.0 || t>=depth) { continue; }
            p = eye+ray*t;
            vec2 v = (p.xz-center)/r;
            normal = vec3(v.x,0.0,v.y);
            float phi = atan(v.x,v.y);
            float phase = phi*27.0;
            if (j==0) { normal = normalize(normal+vec3(v.y,0.0,-v.x)*sin(phase)*0.71); }
            float lip = min(p.y-lo,hi-p.y);
            normal = normalize(normal+vec3(0.0,(0.671-1.342*step((hi+lo)*0.5,p.y))*bell(lip*79.0),0.0));
            if (cap!=0.0) { normal = vec3(0.0,cap,0.0); }
            depth = t;
            gilt = max(f*(0.67+0.31*cos(2.0*phase)),0.671*bell(241.0*(lip-0.013)));
        }
    }
    if (depth==hit.a) { return hit; }
    vec3 c = bronze(p,normal,ray,vec2(p.z+p.x*0.61,p.y)*1.61,gilt);
    float ribs = sin(p.y*276.1+0.17*sin(71.0*p.z));
    c += vec3(0.491,0.211,0.013)*gilt*(0.431+0.41*ribs)*(0.39+noise2(p.zy*151.0));
    c *= (0.59+0.41*smoothstep(0.07,0.31,p.y));
    return vec4(c,depth);
}

vec4 balustrade(vec4 hit, vec3 eye, vec3 ray) {
    if (abs(ray.x)<0.00001) { return hit; }
    float side = sign(ray.x);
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
            if (d>nearX) { normal = vec3(0.0,-sign(ray.y),0.0); }
        }
    }
    if (y>0.17 && y<1.07) {
        float z = eye.z+t*ray.z;
        float row = floor((z-1.611)/0.371+0.5);
        float r = 0.039+0.047*bell(9.17*(y-0.431))+0.027*bell(29.0*(y-0.751));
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
    vec4 q = bark(vec2(p.z*2.17+p.x*1.31,p.y*2.17+p.x*0.17));
    float l = (0.17+shadow(p)*(0.29+0.71*sat(dot(normal,sunDir()))))*(0.47+q.y);
    vec3 c = mix(vec3(0.39,0.289,0.171),vec3(0.167,0.211,0.017),smoothstep(-0.171,0.081,q.z-0.13*p.y))*l;
    c *= smoothstep(-0.071,0.21,p.y)*(0.571+0.417*smoothstep(0.003,0.061,abs(p.y-0.817)));
    return vec4(c,depth);
}
vec4 sight(vec3 eye, vec3 ray) {
    vec4 hit = shell(eye,ray);
    hit = posts(hit,eye,ray);
    hit = balustrade(hit,eye,ray);
    return hit;
}

vec4 draw(vec2 uv) {
    return sight(camera(),viewRay(uv));
}

void main() { fragColor = draw(v_texCoord); }

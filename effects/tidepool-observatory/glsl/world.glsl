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
uniform float revolve;
uniform float tide;
uniform float basalt;
uniform float rain;
uniform float patina;
uniform float ember;
uniform float storm;
uniform highp sampler2D duskTex;
uniform highp sampler2D bedTex;
uniform highp sampler2D frameTex;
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

float tauTime() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tauTime();
    return vec3(1.671*(travel-0.5)+0.091*cos(2.0*t),0.461+0.417*altitude+0.037*sin(2.0*t),1.191*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = tauTime();
    float narrow = 1.0-smoothstep(0.69,1.47,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.231);
    vec2 yz = turn(vec2(film.y,1.091-0.041*narrow),-0.059-0.011*cos(2.0*t)-0.11*narrow);
    vec2 xz = turn(vec2(film.x,yz.y),0.181*(travel-0.5)-0.133*narrow);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 center() { return vec3(1.391,2.493,7.931); }
vec3 solar() { return normalize(vec3(-0.649,0.057,1.0)); }
float seaLevel() { return 0.079*(tide-0.5)+0.013*sin(tauTime()*2.0); }

vec3 sky(vec3 d) {
    if (d.y< -0.011) { return vec3(0.019,0.031,0.057); }
    float a = 0.0;
    if (dot(d.xz,d.xz)>1e-9) { a=atan(d.x,d.z); }
    float w = sign(a)*(sqrt(1.217*1.217+7.6983706*abs(a))-1.217)/3.8491853;
    float v = (sqrt(0.371*0.371+2.516*abs(d.y))-0.371)/1.258;
    vec2 q = vec2(960.0*(1.0+w)-0.5,clamp(v*576.0-0.5,0.0,574.99));
    vec2 f = fract(q);
    int u = (int(floor(q.x))+1920)%1920;
    int j = (u+1)%1920;
    int y = int(q.y);
    vec3 b = mix(texelFetch(duskTex,ivec2(u,y),0).rgb,texelFetch(duskTex,ivec2(j,y),0).rgb,f.x);
    vec3 c = mix(texelFetch(duskTex,ivec2(u,y+1),0).rgb,texelFetch(duskTex,ivec2(j,y+1),0).rgb,f.x);
    return mix(b,c,f.y);
}

float sphereAt(vec3 p, vec3 ray, float r) {
    float m = -dot(ray,p);
    vec3 h = p+m*ray;
    float d = r*r-dot(h,h);
    if (d<0.0) { return 1000.0; }
    return m-sqrt(d);
}
vec3 oxide(vec3 p, vec3 n, vec3 ray, float marks) {
    vec2 uv = vec2(p.x+0.73*p.z,p.y-0.611*p.z);
    float grain = noise2(uv*109.0);
    float mottled = fbm(uv*17.3+vec2(0.217*grain));
    float green = smoothstep(0.57,0.77,mottled+0.17*(patina-0.5));
    vec3 normal = normalize(n+0.079*vec3(grain-0.5,mottled-0.5,grain-0.5));
    vec3 r = reflect(ray,normal);
    vec3 key = center()-p;
    float d = length(key);
    vec3 g = key/max(d,0.001);
    vec3 warm = vec3(1.0,0.417,0.091);
    float lamp = 0.317+1.311*ember;
    float diffuse = sat(dot(normal,g));
    float sheen = pow(sat(dot(r,g)),27.1);
    float halo = 0.61*bell((r.y-0.11)*7.31)+0.57*bell((r.x+0.71)*11.7);
    vec3 env = sky(r);
    vec3 c = env*vec3(1.0,0.671,0.331);
    c += warm*lamp*(0.49*diffuse+7.71*sheen)/(0.711+sq(d));
    float glint = bell((r.y+0.31)*7.11)+halo;
    c += warm*(0.079+0.711*sq(grain))*glint;
    c += vec3(0.231,0.317,0.491)*bell((r.y-0.571)*5.31)*sq(grain);
    c *= 0.419+0.951*sq(mottled+0.217);
    c += vec3(0.171,0.117,0.079)*sq(0.23+mottled);
    c += vec3(0.057,0.079,0.141)*sat(normal.y);
    c += vec3(1.871,0.971,0.311)*bell(dot(ray,normal)*11.31)*grain;
    c = mix(c,vec3(0.031,0.103,0.093)*sq(grain+0.39),green);
    return c+warm*marks*(0.591+0.41*lamp);
}
vec3 jewel(vec3 p, vec3 n, vec3 ray, float id) {
    vec3 inside = refract(ray,n,0.691);
    vec3 w = reflect(ray,n);
    vec3 q = p-center();
    float t = tauTime();
    float a = fbm(vec2(6.711*q.x+inside.x*1.771,3.671*q.y+inside.y)+vec2(0.311*sin(t),0.471*cos(t)));
    float amber = fbm(q.xy*21.17+vec2(3.711*a));
    float caustic = bell((a+0.217*amber-0.671)*41.19);
    float light = 0.43+1.371*ember;
    vec3 spark = vec3(1.0,0.331,0.013);
    float fresnel = pow(sat(1.0+dot(ray,n)),3.171);
    vec3 c = spark*light*(0.041+0.911*caustic+sq(a)*0.97+3.11*sq(sat(-n.y)));
    c += vec3(3.31,1.47,0.171)*pow(sat(dot(n,normalize(vec3(-0.371,-0.57,-0.611)))),9.71);
    c *= 0.271+1.171*sq(amber+0.271);
    c += sky(w)*(0.711+fresnel);
    c += vec3(1.131,0.571,0.19)*bell((n.y-0.19)*47.31)*sq(amber);
    c += vec3(2.19,2.39,3.71)*pow(sat(dot(w,normalize(vec3(-0.391,0.791,-0.41)))),37.1);
    return c;
}
// Annular bronze ribs. The outer cylinder is clipped by the end faces
// before cutting the inner cylinder, preserving both sides of each band.
vec4 instrument(vec3 eye, vec3 ray, vec4 scene) {
    vec3 origin = eye-center();
    float nearT = sphereAt(origin,ray,1.91);
    if (nearT>scene.a || nearT<0.0) { return scene; }
    float depth = scene.a;
    int id = -1;
    vec3 normal = vec3(0.0);
    float mark = 0.0;
    vec3 gem = vec3(0.0);
    float radius = 0.331;
    float glass = sphereAt(origin,ray,radius);
    if (glass<depth) { id=9; depth=glass; }
    for (int k = 0; k<6; k++) {
        vec4 az = texelFetch(frameTex,ivec2(0,k),0);
        vec4 up = texelFetch(frameTex,ivec2(1,k),0);
        vec4 axis = texelFetch(frameTex,ivec2(2,k),0);
        vec3 n = axis.xyz;
        float z = dot(origin,n);
        float dz = dot(ray,n);
        vec3 p = origin-z*n;
        vec3 d = ray-dz*n;
        float f = max(0.0000001,dot(d,d));
        float mid = -dot(p,d)/f;
        vec3 foot = p+mid*d;
        float r2 = dot(foot,foot);
        float ro = az.w+up.w;
        float ri = az.w-up.w;
        float os = ro*ro-r2;
        float hole = ri*ri-r2;
        if (os>0.0) {
            float span = sqrt(os/f);
            float gap = sqrt(max(0.0,hole)/f);
            float inv = 1.0/(dz+1e-8);
            float start = -z*inv-axis.w*abs(inv);
            float endT = -z*inv+axis.w*abs(inv);
            float t = max(mid-span,start);
            if (t>mid-gap && t<mid+gap) { t=mid+gap; }
            if (t<min(depth,min(endT,mid+span)) && t>0.0) {
                id=k;
                depth=t;
                vec3 q = origin+ray*t;
                float v = dot(q,n);
                vec3 u = q-v*n;
                float r = length(u);
                vec3 a = normalize(u)*sign(r-az.w);
                float bevel = smoothstep(-0.0061,0.0061,abs(v)-axis.w-abs(r-az.w)+up.w);
                normal = normalize(mix(a,n*sign(v),bevel)+vec3(0.000001));
                float phi = atan(dot(u,up.xyz),dot(u,az.xyz));
                float angle = phi/6.283185307+0.5;
                float divisions = angle*180.0;
                float tick = abs(fract(divisions+0.5)-0.5);
                float quarter = 1.0-smoothstep(0.041,0.091,abs(fract(divisions/5.0+0.5)-0.5));
                float coord = sat(abs(r-az.w)/up.w);
                float edge = mix(sat(abs(v)/axis.w),coord,bevel);
                float etch = (1.0-smoothstep(0.051,0.173,tick))*smoothstep(0.49-0.71*quarter,0.811-0.71*quarter,edge);
                mark = 0.813*etch+0.411*bell((edge-0.89)*57.3);
                if (k>=4) { mark=0.061; }
            }
        }
        if (k<4) {
            float a = tauTime()+1.217*float(k)+2.11*revolve;
            if (k==0) { a=0.321; }
            vec3 pin = (az.xyz*cos(a)+up.xyz*sin(a))*az.w;
            for (int j = 0; j<2; j++) {
                vec3 bead = pin*(2.0*float(j)-1.0);
                float size = 0.067-0.004*float(k);
                float t = sphereAt(origin-bead,ray,size);
                if (t<depth) { id=10+k; depth=t; gem=bead; radius=size; }
            }
        }
    }
    // Extend the pedestal through the globe. The rocking rings clear this axis.
    vec3 axis = vec3(0.0,1.0,0.0);
    vec3 finial = axis*1.739;
    float capT = sphereAt(origin-finial,ray,0.059);
    if (capT<depth) {
        depth = capT;
        normal = normalize(origin+capT*ray-finial);
        id = 7;
        mark = 0.41;
    }
    vec3 foot = origin-axis*dot(origin,axis);
    vec3 delta = ray-axis*dot(ray,axis);
    float scale = max(1.0e-8,dot(delta,delta));
    float m = -dot(foot,delta)/scale;
    vec3 radial = foot+delta*m;
    float disc = sq(0.019)-dot(radial,radial);
    if (disc>0.0) {
        float t = m-sqrt(disc/scale);
        float y = dot(origin+t*ray,axis);
        if (t>0.0 && t<depth && y<1.739 && y> -0.571) {
            id=7;
            normal=normalize(foot+t*delta);
            mark=0.21;
            depth=t;
        }
    }
    if (id<0) { return scene; }
    vec3 p = eye+depth*ray;
    if (id>=9) {
        vec3 n = normalize(p-center()-gem);
        return vec4(jewel(p,n,ray,float(id)),depth);
    }
    return vec4(oxide(p,normal,ray,mark),depth);
}
float spindle(vec3 p) {
    float y = p.y;
    float radial = length(p.xz);
    float r = 0.291+0.571*exp(-7.19*max(0.0,y-0.37));
    r += 0.021*cos(33.1*y)+0.079*bell((y-0.873)*14.0);
    float angle = 0.0;
    if (radial>0.001) { angle=atan(p.x,p.z); }
    r += 0.051*sq(cos(angle*6.0))*bell((y-0.671)*5.11);
    float scroll = abs(sin(angle*6.0));
    r += 0.037*bell((scroll-0.39-0.17*sin(y*17.71))*13.71)*bell((y-0.67)*4.71);
    float under = max(radial-r,max(y-1.13,0.33-y));
    float flange = max(radial-0.791,abs(y-0.319)-0.071);
    float shaft = max(radial-0.079,abs(y-1.631)-0.57);
    float crown = max(radial-(0.141+0.041*cos(y*33.0)),abs(y-2.111)-0.131);
    return min(min(flange,under),min(crown,shaft));
}
vec4 baseAt(vec3 eye, vec3 ray, vec4 scene) {
    vec3 origin = eye-vec3(center().x,0.0,center().z);
    float t = sphereAt(origin-vec3(0.0,1.17,0.0),ray,1.39);
    if (t<0.0 || t>scene.a) { return scene; }
    for (int i = 0; i<59; i++) {
        vec3 p = origin+t*ray;
        float f = spindle(p);
        if (f<0.0019) {
            vec3 h = vec3(0.0021,0.0,0.0);
            vec3 n = normalize(vec3(spindle(p+h)-spindle(p-h),spindle(p+h.yxz)-spindle(p-h.yxz),spindle(p+h.zyx)-spindle(p-h.zyx))+vec3(0.00001));
            float rib = sq(cos(p.y*37.71));
            vec3 metal = oxide(eye+t*ray,n,ray,0.039*rib);
            vec3 bronze = vec3(0.417,0.231,0.071)*sq(sat(-n.x*0.71+n.y*0.711));
            float age = fbm(vec2(p.x*17.71+p.y*4.311,p.z*11.311));
            metal *= vec3(0.711,0.53,0.291)*(0.59+0.53*age);
            metal += bronze+vec3(0.11,0.217,0.191)*smoothstep(0.57,0.83,age);
            return vec4(metal,t);
        }
        t += max(0.0011,0.341*f);
        if (t>=scene.a || t>14.0) { break; }
    }
    return scene;
}

vec4 atlas(vec2 p) {
    vec2 cell = ((p+vec2(7.0,1.0))/vec2(14.0,15.0))*768.0-vec2(0.5);
    vec2 q = clamp(cell,vec2(0.0),vec2(766.991));
    ivec2 a = ivec2(q);
    vec2 f = fract(q);
    vec4 x = mix(texelFetch(bedTex,a,0),texelFetch(bedTex,a+ivec2(1,0),0),f.x);
    vec4 y = mix(texelFetch(bedTex,a+ivec2(0,1),0),texelFetch(bedTex,a+ivec2(1,1),0),f.x);
    return mix(x,y,f.y);
}
vec3 lava(vec3 p, vec3 n, vec3 ray, float depth) {
    float d = length(p-center());
    vec3 lamp = (center()-p)/max(0.001,d);
    vec2 q = p.xz+vec2(0.31*p.y,p.y*1.71);
    float rock = fbm(q*17.0);
    float grit = noise2(q*127.0);
    vec3 normal = normalize(n+vec3(rock-0.49,grit-0.49,grit-0.49)*0.31);
    float fresnel = pow(sat(1.0+dot(ray,normal)),3.0);
    vec3 r = reflect(ray,normal);
    float wet = 1.0-smoothstep(0.019,0.417,p.y);
    vec3 c = vec3(0.021,0.031,0.041)*sq(rock+0.319);
    c += sky(r)*(0.081+0.53*fresnel)*(0.39+0.61*wet);
    float glint = pow(sat(dot(r,lamp)),41.0);
    float edge = pow(sat(dot(r,solar())),21.0);
    c += vec3(1.931,0.71,0.117)*(edge*0.19+glint*ember/(0.79+0.091*d*d));
    c += vec3(0.071,0.031,0.009)*sat(dot(normal,lamp))*ember/(0.79+0.171*d*d);
    float low = 1.0-smoothstep(0.031,0.231,p.y);
    float lichen = fbm(p.xz*13.31);
    c += vec3(0.031,0.051,0.093)*sq(rock+0.217)*sat(n.y);
    c += vec3(0.047,0.059,0.021)*low*sq(lichen);
    return c*(0.681+0.631*grit);
}
vec4 headland(vec3 eye, vec3 ray, vec4 scene) {
    float t = max(0.011,(eye.y-0.411)/max(0.001,-ray.y));
    if (ray.y>=0.0 || t>=scene.a) { return scene; }
    float lo = t;
    for (int i = 0; i<117; i++) {
        vec3 p = eye+t*ray;
        if (t>=scene.a || p.z>12.71 || abs(p.x)>6.37) { break; }
        float gap = p.y-atlas(p.xz).x;
        if (gap<0.0) {
            for (int j = 0; j<7; j++) {
                float m = (lo+t)*0.5;
                vec3 q = eye+m*ray;
                if (q.y<atlas(q.xz).x) { t=m; } else { lo=m; }
            }
            p = eye+ray*t;
            vec2 e = vec2(0.011+0.0017*t,0.0);
            float dx = atlas(p.xz-e).x-atlas(p.xz+e).x;
            float dz = atlas(p.xz-e.yx).x-atlas(p.xz+e.yx).x;
            vec3 n = normalize(vec3(dx,2.0*e.x,dz));
            vec3 c = lava(p,n,ray,t);
            float gapY = p.y-seaLevel();
            float wash = 1.0-smoothstep(0.001,0.019,gapY);
            c += vec3(0.079,0.137,0.179)*wash*sq(noise2(p.xz*31.0));
            return vec4(c,t);
        }
        lo=t;
        t += clamp(gap*0.411,0.013+0.00171*t*t,0.491);
    }
    return scene;
}
vec4 block(vec3 eye, vec3 ray, vec3 p, vec3 extent, vec4 scene) {
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    vec3 a = (p-eye-extent)*inv;
    vec3 b = (p-eye+extent)*inv;
    vec3 lo = min(a,b);
    vec3 hi = max(a,b);
    float t = max(lo.x,max(lo.y,lo.z));
    if (t<=0.0 || t>=min(scene.a,min(hi.x,min(hi.y,hi.z)))) { return scene; }
    vec3 hit = eye+ray*t;
    vec3 q = hit-p;
    vec3 n = normalize(sign(q)*max(vec3(0.037)-extent+abs(q),vec3(0.0))+vec3(0.00001));
    vec3 c = lava(hit,n,ray,t);
    vec2 uv = vec2(hit.x+hit.z,hit.y+hit.z*abs(n.y))*vec2(1.711,3.11);
    uv.x += floor(uv.y)*0.47;
    vec2 joint = abs(fract(uv)-vec2(0.5));
    float seam = smoothstep(0.39,0.49,max(joint.x,joint.y));
    float lichen = fbm(uv*3.71+vec2(0.17*seam));
    float spot = noise2(uv*43.71);
    c *= (1.0-0.79*seam)*sq(lichen+0.211)*0.57;
    c += vec3(0.039,0.057,0.093)*sq(lichen)*(0.47+spot)*(1.0-seam);
    return vec4(c,t);
}

float ashlar(vec3 p) {
    vec3 q = abs(p-vec3(4.191,1.071,9.191))-vec3(0.571,0.891,5.71);
    float d = max(q.x,max(q.y,q.z));
    float z = (fract((p.z-3.481)/1.90333)-0.5)*1.90333;
    float arch = length(vec2(z,max(0.0,p.y-1.117)))-0.571;
    float wall = max(d,-arch);
    vec3 shelf = abs(p-vec3(4.191,1.997,9.191))-vec3(0.671,0.093,5.771);
    float coping = max(shelf.x,max(shelf.y,shelf.z));

    return min(wall,coping);
}
vec4 pier(vec3 eye, vec3 ray, vec4 c) {
    if (ray.x<0.07) { return c; }
    float t = max(0.01,(3.511-eye.x)/ray.x);
    for (int i = 0; i<45; i++) {
        if (t>=c.a) { break; }
        vec3 p = eye+t*ray;
        if (p.z>15.0 || p.x>4.91) { break; }
        float d = ashlar(p);
        if (d<0.0017) {
            vec3 e = vec3(0.011,0.0,0.0);
            vec3 normal = normalize(vec3(ashlar(p+e)-ashlar(p-e),ashlar(p+e.yxz)-ashlar(p-e.yxz),ashlar(p+e.zyx)-ashlar(p-e.zyx))+vec3(0.00001));
            float z = (fract((p.z-3.481)/1.90333)-0.5)*1.90333;
            float border = length(vec2(z,max(0.0,p.y-1.117)))-0.571;
            vec3 stone = lava(p,normal,ray,t);
            float weather = fbm(p.zy*11.71);
            float glaze = pow(sat(dot(reflect(ray,normal),normalize(center()-p))),41.0);
            vec2 tile = p.zy*vec2(2.11,4.71);
            tile.x += floor(tile.y)*0.43;
            vec2 seam = abs(fract(tile+vec2(0.171*weather))-vec2(0.5));
            float blockEdge = max(seam.x,seam.y);
            float bounce = bell((p.x-3.61)*7.1);
            float edge = bell((border-0.091)*11.31);
            stone *= 0.071+0.19*sq(weather);
            stone += vec3(0.411,0.191,0.057)*bounce*edge*sq(weather);
            stone *= 1.0-0.731*smoothstep(0.43,0.49,blockEdge);
            stone += vec3(0.039,0.051,0.091)*sq(weather);
            stone += vec3(0.391,0.171,0.031)*glaze*weather*ember;
            return vec4(stone,t);
        }
        t += max(0.001,0.91*d);
    }
    return c;
}
vec4 upper(vec3 eye, vec3 ray) {
    vec4 c = vec4(sky(ray),151.0);
    c = block(eye,ray,vec3(center().x,-0.139,center().z),vec3(1.131,0.409,1.07),c);
    c = block(eye,ray,vec3(3.381,-0.049,7.11),vec3(0.917,0.691,4.71),c);
    c = pier(eye,ray,c);
    c = baseAt(eye,ray,c);
    return instrument(eye,ray,c);
}
float tideWave(vec2 p) {
    float t = tauTime();
    float age = sin(1.7*p.x+4.3*p.y-t*3.0);
    float chop = sin(7.11*p.y+3.13*p.x+0.47*age+t*4.0);
    float swell = 0.031*age+0.017*chop;
    float grain = noise2(p*vec2(3.71,19.31)+vec2(sin(t),cos(t)));
    vec2 q = p*1.81;
    vec2 a = floor(q);
    float phase = fract(3.0*fract(time)+hashCell(a));
    float r = length(fract(q)-vec2(0.5));
    float shock = bell((0.411*phase-r)*21.0);
    float drop = cos(119.31*r-49.0*phase)*shock*sin(3.14159*phase);
    return (swell+0.041*grain)*(0.37+smoothstep(4.0,14.0,p.y))+rain*drop*0.013;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 scene = upper(eye,ray);
    float t = (eye.y-seaLevel())/max(0.00001,-ray.y);
    if (t>=scene.a) { return headland(eye,ray,scene); }
    vec4 surface = headland(eye,ray,vec4(0.0,0.0,0.0,t));
    if (surface.a<t) { return surface; }
    vec3 p = eye+t*ray;
    vec2 e = vec2(0.007+0.0017*t,0.0);
    float h = tideWave(p.xz);
    float dx = h-tideWave(p.xz+e);
    float dz = h-tideWave(p.xz+e.yx);
    vec3 n = normalize(vec3(dx,0.147+0.013*t,dz));
    vec3 r = reflect(ray,n);
    r.y = max(0.001,r.y);
    r = normalize(r);
    vec3 color = upper(p,r).rgb;
    float rim = atlas(p.xz+0.123*r.xz).x;
    float occlusion = (1.0-smoothstep(7.31,10.31,t))*smoothstep(0.0,0.157,rim-seaLevel());
    color *= 1.0-0.611*occlusion;
    float f = sat(1.0+dot(ray,n));
    float fresnel = 0.19+0.81*sq(f);
    vec3 water = vec3(0.017,0.047,0.071)*(0.71+0.39*sin(h*37.71));
    color = mix(water,color,fresnel);
    color += vec3(0.717,0.211,0.031)*pow(sat(dot(r,solar())),71.0);
    float depthFog = smoothstep(17.0,111.0,t);
    float lighting = bell((p.x-center().x)*2.17)*bell((p.z-4.0)*0.317);
    color += vec3(0.191,0.071,0.007)*lighting*ember*sq(0.37+noise2(p.xz*vec2(7.11,81.31)+vec2(sin(tauTime()))));
    float gleam = bell((ray.x+0.53)*4.71);
    color = mix(color,vec3(0.053,0.093,0.141)+vec3(0.31,0.137,0.051)*gleam,depthFog*0.79);
    return vec4(color,t);
}

void main() { fragColor = draw(v_texCoord); }

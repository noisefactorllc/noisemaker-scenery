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
uniform float ochre;
uniform float torch;
uniform float karst;
uniform float skylight;
uniform float embers;
uniform float pools;
uniform highp sampler2D paintTex;
uniform highp sampler2D rockTex;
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

float cycle() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float cellAt(float x, float d) { return (fract(x/d+0.5)-0.5)*d; }
vec3 camera() {
    float t = cycle();
    return vec3(-0.197+0.891*(approach-0.5)+0.181*sin(t*2.0),1.017+0.57*altitude+0.031*cos(t*5.0),12.0*fract(travel));
}
vec3 viewRay(vec2 uv) {
    float portrait = 1.0-smoothstep(0.63,1.317,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.23);
    p = turn(p,0.019*cos(cycle()));
    vec2 yz = turn(vec2(p.y,0.967-0.31*portrait),-0.081-0.063*sin(cycle()*2.0));
    vec2 xz = turn(vec2(p.x,yz.y),-0.683-0.059*cos(cycle())-0.157*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float tile(vec2 p, float size) {
    vec2 l = floor(p);
    vec2 f = fract(p);
    f *= f*(vec2(3.0)-2.0*f);
    vec2 a = l-floor(l/size)*size;
    vec2 b = a+vec2(1.0);
    b -= floor(b/size)*size;
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}
float mineral(vec2 p, float size) {
    vec2 v = vec2(p*size/12.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

vec4 stoneAt(vec2 p) {
    vec2 q = vec2(clamp(p.x*84.0-0.5,0.0,586.99),fract(p.y/12.0)*768.0-0.5);
    vec2 w = fract(q);
    int i = int(floor(q.x));
    int j = i+1;
    int a = int(floor(q.y));
    if (a<0) { a = 767; }
    int b = a+1;
    if (b>767) { b = 0; }
    vec4 lo = mix(texelFetch(rockTex,ivec2(i,a),0),texelFetch(rockTex,ivec2(j,a),0),w.x);
    vec4 hi = mix(texelFetch(rockTex,ivec2(i,b),0),texelFetch(rockTex,ivec2(j,b),0),w.x);
    return mix(lo,hi,w.y);
}
vec2 clearance(vec3 p) {
    float wall = 1.891-p.x;
    float floorD = p.y-0.921;
    float ceilD = 2.119-p.y;
    if (wall<0.97) { wall = stoneAt(p.yz).x-p.x; }
    if (min(floorD,ceilD)<0.291) {
        vec4 v = stoneAt(vec2(p.x+2.7,p.z));
        floorD = p.y-v.y;
        ceilD = v.z-p.y;
    }
    float tunnel = min(floorD,ceilD);
    float side = 2.771+p.x-0.57*sin(1.57079633*p.z+0.71*p.y);
    if (wall<min(tunnel,side)) { return vec2(wall,1.0); }
    if (side<tunnel) { return vec2(side,3.0); }
    return vec2(tunnel,2.0);
}
vec2 trace(vec3 eye, vec3 ray) {
    float t = 0.069;
    float low = t;
    float waterD = 39.91;
    if (ray.y < -0.001) { waterD = (0.163-eye.y)/ray.y; }
    for (int j = 0; j<91; j++) {
        vec3 p = eye+ray*t;
        vec2 info = clearance(p);
        if (info.x<0.0 || t>=waterD) {
            float high = min(t,waterD);
            float id = 0.0;
            if (t<waterD) { id = info.y; }
            for (int k = 0; k<6; k++) {
                float m = 0.5*(low+high);
                vec2 test = clearance(eye+ray*m);
                if (test.x<0.0) { high=m; id=test.y; } else { low=m; }
            }
            return vec2(high,id);
        }
        if (t > 23.0) { break; }
        low = t;
        t += clamp(info.x*0.473,0.017+0.00187*t,0.831);
    }
    return vec2(51.0,4.0);
}
vec4 readPaint(vec2 uv) {
    vec2 p = clamp(uv*vec2(896.0,448.0)-vec2(0.5),vec2(0.0),vec2(894.99,446.99));
    ivec2 i = ivec2(floor(p));
    vec2 f = fract(p);
    return mix(mix(texelFetch(paintTex,i,0),texelFetch(paintTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(paintTex,i+ivec2(0,1),0),texelFetch(paintTex,i+ivec2(1),0),f.x),f.y);
}
vec4 mural(vec2 pos) {
    float z = 12.0*fract((pos.x-0.47)/12.0);
    float bay = floor(z/4.0);
    float phase = 4.0*fract(z/4.0);
    float altitudeY = 1.891+0.151*sin(2.517*bay);
    float u = 1.0-(phase-0.093)/3.814;
    float v = 0.5-(pos.y-altitudeY)/1.647;
    if (bay>0.5) {
        float h = max(0.0,0.39-v);
        v += (u-0.51)*(0.29-0.19*bay);
        v += 0.087*bay*smoothstep(0.83,1.0,u)*h;
        u += (bay-0.89)*smoothstep(0.61,1.0,v)*(0.51-u)*0.211*smoothstep(0.0,0.231,min(u,1.0-u));
        v -= 0.039*bay*bell((u-0.69)*17.0);
        v -= 0.031*bay*bell((u-0.891)*11.0);
        u += 0.051*bay*smoothstep(0.51,0.93,v)*bell((u-0.69)*13.0);
    }
    vec2 uv = vec2(u,v);
    if (min(u,v)<0.0 || max(u,v)>=1.0) { return vec4(0.0); }
    vec4 ink = readPaint(uv);
    vec2 fade = smoothstep(vec2(0.0),vec2(0.061),min(uv,vec2(1.0)-uv));
    return ink*fade.x*fade.y;
}

float handStroke(vec2 p, vec2 root, vec2 tip) {
    vec2 q = p-root;
    vec2 axis = tip-root;
    float t = sat(dot(q,axis)/dot(axis,axis));
    return length(q-axis*t)-mix(0.041,0.027,t);
}
float stencil(vec2 p) {
    vec2 q = turn(p,0.19);
    float d = (length(q*vec2(0.91,0.73))-0.131)*1.13;
    d = min(d,handStroke(q,vec2(-0.079,0.009),vec2(-0.233,0.113)));
    d = min(d,handStroke(q,vec2(-0.091,0.091),vec2(-0.147,0.359)));
    d = min(d,handStroke(q,vec2(-0.031,0.117),vec2(-0.031,0.401)));
    d = min(d,handStroke(q,vec2(0.039,0.119),vec2(0.079,0.367)));
    d = min(d,handStroke(q,vec2(0.092,0.081),vec2(0.171,0.291)));
    float mist = bell(length(q-vec2(0.0,0.071))*3.1);
    return smoothstep(-0.011,0.017,d)*smoothstep(0.117,0.611,mist);
}
vec3 pigment(vec3 base, vec3 p, float grain, float wet) {
    vec4 ink = mural(p.zy);
    vec2 upper = vec2(4.0*fract((p.z-2.91)/4.0)/2.57,(3.591-p.y)/1.169);
    if (min(upper.x,upper.y)>=0.0 && max(upper.x,upper.y)<1.0) {
        vec4 older = readPaint(upper);
        float age = 0.611*smoothstep(0.19,0.77,grain)*smoothstep(2.43,2.69,p.y);
        ink += older*age*(1.0-sat(ink.b));
    }
    float salt = mineral(p.yz+vec2(p.x*0.11,0.0),279.0);
    float erosion = smoothstep(0.237,0.591,0.41*salt+0.39*grain+0.317*wet);
    float mask = 0.311+0.689*erosion;
    vec3 c = mix(base,vec3(0.191,0.047,0.023),sat(ink.r*1.391*mask));
    c = mix(c,vec3(0.009,0.011,0.017),sat(1.41*ink.g*mask));
    float printZ = cellAt(p.z-1.411,4.0);
    vec2 q = vec2(-printZ,p.y-1.017)*1.13;
    float hand = stencil(q+vec2(grain-0.5,salt-0.5)*0.031);
    vec2 spot = vec2(cellAt(p.z-0.671,4.0),p.y-2.69);
    float id = hashCell(floor(spot*11.0));
    vec2 d = (fract(spot*11.0)-vec2(0.5))*0.091;
    float dots = (1.0-smoothstep(0.017,0.039,length(d)))*bell(3.0*length(spot))*step(0.37,id);
    c = mix(c,vec3(0.147,0.029,0.011),sat((hand+dots)*mask*ochre));
    return c*(0.49+grain);
}
vec3 shade(vec3 eye, vec3 ray, vec2 hit) {
    vec3 p = eye+ray*hit.x;
    vec3 blue = vec3(0.113,0.279,0.611)*skylight;
    if (hit.y>3.5) { return blue*0.71; }
    if (hit.y<0.5) { return vec3(0.051,0.037,0.031); }
    float e1 = 0.011+0.0011*hit.x;
    vec3 e = vec3(e1,0.0,0.0);
    vec3 n = normalize(vec3(
        clearance(p+e).x-clearance(p-e).x,
        clearance(p+e.yxz).x-clearance(p-e.yxz).x,
        clearance(p+e.yzx).x-clearance(p-e.yzx).x)+vec3(0.000001));
    vec2 q = p.yz+p.x*vec2(0.911,0.517);
    float streak = mineral(q+vec2(p.y*0.137,0.0),19.0);
    float pit = tile(q*67.0,804.0);
    float grit = tile(q*191.0,2292.0);
    float flake = mineral(q+0.17*vec2(streak,p.y),79.0);
    float ridges = abs(streak-0.531);
    float fissure = 1.0-smoothstep(0.001,0.013,ridges);
    float vein = 0.57+0.631*flake+0.231*grit;
    float wet = 0.31*pit+0.39*grit+0.31*flake;
    vec3 stone = mix(vec3(0.177,0.081,0.041),vec3(0.771,0.57,0.419),smoothstep(0.11,0.719,streak*0.611+0.591*flake));
    vec3 c = stone;
    if (hit.y<1.5) { c = pigment(c,p,grit,wet); }
    else { c *= 0.297; }
    c *= vein*(1.0-0.511*fissure);
    float t = cycle();
    vec3 l = camera()+vec3(1.31+0.17*cos(7.0*t),0.191+0.157*sin(3.0*t),1.591+0.33*cos(4.0*t))-p;
    vec3 dir = normalize(l);
    float shadow = 1.0;
    float ambient = sat(clearance(p+0.157*n).x/0.141);
    for (int k = 0; k<6; k++) {
        float dist = 0.041+0.033*sq(float(k));
        float space = clearance(p+dir*dist).x;
        shadow = min(shadow,smoothstep(-0.041,0.13,space/dist));
    }
    float glow = 0.911+0.071*sin(t*11.0)+0.057*sin(21.0*t+1.41)+0.021*cos(43.0*t);
    float ndl = sat(dot(n,dir)+0.31*(grit-0.47));
    float lit = ndl*shadow+0.161*ambient;
    vec3 fire = vec3(17.17,8.11,2.741)*torch*glow/(0.57+dot(l,l));
    vec3 r = reflect(ray,n);
    float sheen = pow(sat(dot(r,dir)),31.17);
    float fresnel = pow(1.0-sat(dot(-ray,n)),3.0);
    float rim = pow(sat(dot(r,normalize(vec3(-0.47,0.37,0.831)))),11.91);
    vec3 gloss = fire*shadow*sheen*0.047+blue*rim*0.371;
    float edge = smoothstep(5.0,15.0,hit.x);
    float flank = smoothstep(2.51,4.17,hit.x)*smoothstep(0.33,0.73,n.y);
    vec3 bounce = vec3(0.093,0.191,0.331)*flank*skylight;
    float second = bell((hit.x-6.11)*0.61);
    fire += vec3(0.819,0.417,0.171)*second*torch;
    vec3 color = c*(bounce+fire*lit+ambient*(vec3(0.037,0.031,0.051)+blue*edge));
    float base = smoothstep(0.13,1.47,p.y);
    float rimStone = bell((p.y-0.337)*1.93);
    float charcoal = 0.281+0.691*base;
    float formation = smoothstep(2.31,3.27,p.y);
    float fluting = sq(0.51+0.391*cos(137.11*(p.x+0.31*p.y)+17.0*flake));
    charcoal *= 1.0+0.47*formation*fluting;
    charcoal *= 1.0-0.49*smoothstep(2.31,3.711,p.y);
    float spark = pow(sat(dot(r,normalize(vec3(-0.071,0.63,0.771)))),39.31);
    float caustic = pow(wet,4.0)*(0.51+2.71*flake);
    gloss += (blue*1.19*rim+vec3(1.33,0.791,0.297)*spark)*caustic;
    vec3 edgeLight = vec3(0.191,0.417,0.771)*skylight*rimStone*wet*sq(fresnel);
    return color*charcoal+gloss*(0.19+sq(wet))*(1.0+1.17*rimStone)+edgeLight+blue*0.031*fresnel+0.063*c*(0.911+ambient);
}

// A glacial skylight between receding flowstone curtains.
vec3 chamber(vec3 ray, float t) {
    vec2 a = ray.xy/max(0.21,ray.z);
    vec2 p = a-vec2(0.091+0.033*sin(t),0.337);
    float broken = fbm(p*37.31);
    float cone = abs(p.x-0.29*p.y);
    float h = bell((p.y+0.041)*6.37);
    float shaft = bell(cone*11.37)*bell((p.y+0.13)*3.79)*(1.0-smoothstep(-0.07,0.011,p.y));
    float hole = 1.0-smoothstep(0.049,0.071,length(p*vec2(1.17,1.43))-0.073*(broken-0.51));
    float flux = noise2(vec2(131.71*(p.x-0.19*p.y),11.71));
    vec3 ice = vec3(0.117,0.279,0.471);
    vec3 background = vec3(0.007,0.017,0.037)+ice*(0.097*broken+h*0.17);
    background += vec3(0.37,0.619,0.91)*(hole*(1.41+3.17*broken)+shaft*(0.091+0.217*flux));
    for (int i = 0; i < 3; i++) {
        float band = float(i);
        float x = a.x+0.013*band*cos(t+band);
        float c = x*(63.0+11.0*band);
        float s = hashCell(vec2(floor(c),71.0+band));
        float n = fbm(vec2(x*11.0,7.0+band));
        float spike = pow(sat(1.0-2.0*abs(fract(c)-0.5)),2.31);
        float rim = -0.079+n*0.171-0.039*band+spike*0.071*s;
        float roof = 0.163+0.191*band+0.13*n+0.169*bell((x-0.091)*9.1)-spike*0.191*s;
        float depth = min(a.y-rim,roof-a.y);
        float terraces = noise2(a*vec2(113.71,61.0)+vec2(0.0,band*7.3));
        float scatter = exp(-13.0*abs(depth))*sq(terraces);
        float column = 0.13+0.87*sq(sin(c*3.14159));
        vec3 cRock = vec3(0.017,0.031,0.051)*(0.33+broken)*sq(2.0-band);
        cRock += ice*(0.37*scatter+0.711*shaft)*column*(1.0+0.611*terraces);
        cRock += ice*(0.131+0.71*shaft)*bell(depth*137.71)*s;
        background = mix(background,cRock,1.0-smoothstep(-0.002,0.001,depth));
    }
    float mist = bell((a.y-0.017)*23.0)*fbm(a*vec2(21.7,37.9)+vec2(sin(t),cos(t)));
    return (background+ice*0.717*mist)*skylight;
}
vec3 veil(vec3 eye, vec3 ray, vec2 hit, vec3 color) {
    float t = cycle();
    vec3 c = color;
    if (hit.x>5.61) {
        vec3 aperture = chamber(ray,t);
        c = mix(c,aperture,smoothstep(5.61,13.7,hit.x));
        vec2 q = ray.xy/max(0.271,ray.z);
        float d = q.x-0.29*q.y-0.033*sin(t);
        float veilEnd = 1.0-smoothstep(0.19,0.311,q.y);
        float light = bell((d-0.011)*9.1)*smoothstep(-0.13,0.19,q.y);
        float streak = (0.311+0.717*noise2(vec2(103.71*d,0.17*cos(t))))*veilEnd;
        light *= veilEnd*(0.491+0.73*fbm(q*9.1+vec2(sin(t),cos(t))));
        c += vec3(0.131,0.279,0.471)*skylight*light*(streak+0.17)*smoothstep(6.0,10.0,hit.x);
    }
    return c;
}
vec3 pool(vec3 eye, vec3 ray, float depth) {
    vec3 p = eye+ray*depth;
    float t = cycle();
    vec2 q = p.xz*vec2(1.0,3.0);
    float surge = tile(q*4.0+vec2(sin(t),cos(t)),144.0);
    float choppy = tile(q*7.0+vec2(cos(t*2.0),sin(t*2.0)),252.0);
    vec3 n = normalize(vec3(0.039*(surge-0.5),1.0,0.057*(choppy-0.5)));
    vec3 bounce = reflect(ray,n);
    vec2 h = trace(p,bounce);
    vec3 c = shade(p,bounce,h);
    c = veil(p,bounce,h,c);
    float fresnel = 0.119+0.811*pow(1.0-sat(-dot(ray,n)),3.13);
    float ripple = 1.0+0.047*sin(6.283185307*fract(q.y/36.0)*1782.0+surge*2.711+9.0*t);
    float edge = smoothstep(0.0,0.131,0.163-stoneAt(vec2(p.x+2.7,p.z)).y);
    return vec3(0.007,0.007,0.011)+c*pools*(fresnel+0.391)*ripple*(0.61+0.39*edge);
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec2 h = trace(eye,ray);
    vec3 c = vec3(0.0);
    if (h.y<0.5) { c = pool(eye,ray,h.x); }
    else { c = shade(eye,ray,h); }
    // Reserve the sign of depth for the pool reconstruction footprint.
    float z = h.x;
    if (h.y < 0.5) { z = -z; }
    return vec4(veil(eye,ray,h,c),z);
}

void main() { fragColor = draw(v_texCoord); }

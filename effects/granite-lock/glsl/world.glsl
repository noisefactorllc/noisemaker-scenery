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
uniform float fill;
uniform float pressure;
uniform float lamps;
uniform float weather;
uniform float focus;
uniform float motes;
uniform highp sampler2D skyTex;
uniform highp sampler2D stoneTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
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

float tide() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float level() { return -0.291+0.761*fill+0.037*sin(2.0*tide()); }
vec3 camera() {
    float t = tide();
    return vec3(-2.041+0.981*(travel-0.5)+0.171*cos(t),2.061+0.571*(altitude-0.5),0.19+1.919*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float narrow = 1.0-smoothstep(0.69,1.31,resolution.x/resolution.y);
    vec2 screen = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.271);
    vec2 yz = turn(vec2(screen.y,1.081-0.047*narrow),-0.013+0.027*sin(tide()));
    vec2 xz = turn(vec2(screen.x,yz.y),-0.149-0.061*narrow+0.091*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,max(0.01,xz.y)));
}
vec3 lantern(float k) {
    return vec3(-3.913,3.921-0.337*k,4.421+2.69*k);
}
float swing(float k) { return 0.071*sin(tide()*3.0+k*2.73)+0.039*sin(5.0*tide()+k); }
float flame(float k) { return (0.961+0.041*sin(tide()*7.0+2.19*k)+0.037*sin(tide()*11.0+1.31*k))*(0.17+1.611*lamps); }

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 14; g++) {
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 t0g = (lo.xyz-eye)*inv;
        vec3 t1g = (hi.xyz-eye)*inv;
        vec3 entry = min(t0g,t1g);
        vec3 exitT = max(t0g,t1g);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 rel = eye-texelFetch(poseTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(poseTex,ivec2(1,i),0);
            vec4 v = texelFetch(poseTex,ivec2(2,i),0);
            vec4 w = texelFetch(poseTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 extent = vec3(u.w,v.w,w.w);
            vec3 invLocal = vec3(1.0)/(d+vec3(1e-8));
            vec3 m = -o*invLocal;
            vec3 r = abs(invLocal)*extent;
            vec3 a = m-r;
            vec3 b = m+r;
            float nearT = max(a.x,max(a.y,a.z));
            float farT = min(b.x,min(b.y,b.z));
            if (g>=11 && (i%9==1 || i%9==6)) {
                // Taper the lantern and flare its rain hood in the swinging frame.
                float tilt = 0.091;
                if (i%9==6) { tilt = -0.911; }
                vec4 miter = vec4(o.x,-o.x,o.z,-o.z)-vec4(tilt*o.y);
                vec4 velocity = vec4(d.x,-d.x,d.z,-d.z)-vec4(tilt*d.y);
                vec4 span = (vec4(extent.x-abs(tilt)*extent.y)-miter)/(velocity+vec4(1e-8));
                for (int f = 0; f<4; f++) {
                    if (velocity[f]>0.0) { farT = min(farT,span[f]); }
                    else { nearT = max(nearT,span[f]); }
                }
            }
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}

vec3 vista(vec3 ray) {
    vec2 q = ray.xy/max(0.017,ray.z);
    vec2 uv = (q+vec2(1.091,0.0))/vec2(2.911,0.891);
    return texelFetch(skyTex,ivec2(clamp(uv,vec2(0.0),vec2(0.99999))*vec2(1440.0,360.0)),0).rgb;
}
vec4 mineral(vec2 q) {
    vec2 st = abs(fract(q*0.179)*2.0-vec2(1.0));
    return texelFetch(stoneTex,ivec2(767.99*st),0);
}
vec3 lampAt(float j) {
    float a = swing(j);
    return lantern(j)-vec3(sin(a),cos(a),0.0)*0.379;
}
vec3 hue() { return vec3(1.0,0.331,0.061); }
vec3 lit(vec3 p, vec3 n, vec3 ray, vec3 albedo, float wet, float metal) {
    vec3 r = reflect(ray,n);
    float rim = pow(sat(1.0+dot(n,ray)),3.0);
    vec3 sky = vec3(0.271,0.411,0.711)*(0.591+0.311*n.y);
    vec3 spec = vec3(0.011,0.023,0.041)*rim;
    float top = sat(dot(r,normalize(vec3(-0.19,0.31,0.91))));
    float edge = smoothstep(0.031,0.531,r.y);
    spec += vec3(0.071,0.147,0.271)*(0.19+0.59*metal+1.31*wet)*edge;
    spec += vec3(0.219,0.371,0.731)*pow(top,51.0)*wet;
    vec3 c = albedo*sky+spec*(0.071+0.79*rim+0.37*wet);
    for (int k = 0; k<3; k++) {
        float j = float(k);
        vec3 l = lampAt(j)-p;
        float s = max(dot(l,l),0.001);
        vec3 key = l*inversesqrt(s);
        float shine = pow(sat(dot(r,key)),29.0+117.0*metal);
        vec3 gold = hue()*(2.31*flame(j)/(0.17+s));
        c += gold*(albedo*sat(dot(key,n))+vec3(shine*(0.391+1.31*wet+0.19*metal)));
    }
    vec3 slit = vec3(1.041,2.841,11.69)-p;
    c += hue()*(0.317*wet+0.41*metal)*pow(sat(dot(r,normalize(slit))),23.0)*bell(slit.x*0.77);
    return c;
}
vec4 solidsAt(vec3 eye, vec3 ray, float limit) {
    vec3 hit = trace(eye,ray,limit);
    if (hit.y<0.0) {
        if (ray.y>0.0) {
            vec3 slot = eye+ray*((11.97-eye.z)/max(ray.z,0.0001));
            if (abs(slot.x-1.041)<0.147 && slot.y<4.29) { return vec4(vec3(1.71,0.67,0.09)*bell((slot.y-3.51)*1.39),limit); }
            return vec4(vista(ray),limit);
        }
        return vec4(0.0,0.0,0.0,limit);
    }
    vec3 p = eye+hit.x*ray;

    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex,ivec2(0,i),0);
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 rel = p-origin.xyz;
    vec3 q = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    vec3 size = vec3(u.w,v.w,w.w);
    vec3 st = q/size;
    float key = origin.w;

    vec3 edge = size-abs(q);
    vec3 normal = u.xyz*sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sign(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sign(q.z); }

    vec3 n = normal;
    vec3 albedo = vec3(0.0);
    float metal = 0.0;
    float wet = 0.0;
    float ao = 1.0;
    vec2 uv = q.xy;
    if (abs(st.y)>0.99991) { uv = q.xz; }
    if (abs(st.x)>0.99991) { uv = q.zy; }
    vec4 m = mineral(uv+vec2(7.733*float(i)));
    vec4 s = mineral(uv*5.79);
    if (key==4.0) {
        float j = float(i/9-11);
        float core = bell(length(vec2(st.x+st.z*0.43,st.y*0.71))*4.113);
        vec3 glass = mix(vec3(0.891,0.237,0.029),vec3(1.0,0.751,0.331),m.y);
        vec3 frame = abs(st);
        float lip = min(max(frame.x,frame.y),min(max(frame.x,frame.z),max(frame.y,frame.z)));
        return vec4(glass*(0.371+8.17*core)*(1.0-0.63*smoothstep(0.71,0.93,lip))*flame(j),hit.x);
    }
    if (key==3.0) {
        vec2 pos = vec2(p.z,p.y);
        vec3 h = vec3(0.0,0.0,1.0);
        vec3 j = vec3(0.0,1.0,0.0);
        if (abs(n.y)>0.9) { pos = p.zx; j = vec3(1.0,0.0,0.0); }
        if (abs(n.z)>0.9) { pos = p.xy; h = vec3(1.0,0.0,0.0); }
        vec2 tile = pos*vec2(1.09,1.851);
        tile.x += 0.43*floor(tile.y);
        float seed = hashCell(floor(tile));
        vec2 cracks = abs(fract(tile)-vec2(0.5));
        vec2 gap = (vec2(0.5)-cracks)*vec2(0.917,0.54);
        gap -= vec2(0.029*(m.y-0.49)+0.011*s.x);
        vec2 bevel = vec2(1.0)-smoothstep(vec2(0.0),vec2(0.039),gap);
        float mortar = smoothstep(-0.003,0.011,min(gap.x,gap.y));
        vec2 ridge = bevel*sign(fract(tile)-vec2(0.5));
        n = normalize(n+h*ridge.x*0.511+j*ridge.y*0.431+(h*(s.x-0.47)+j*(m.y-0.55))*0.891);
        float moss = smoothstep(0.471,0.71,m.x+0.137*(seed-0.5)+0.131*s.y-0.047*p.y);
        albedo = mix(vec3(0.061,0.051,0.057),vec3(0.311,0.29,0.271),sat(s.x+m.y-0.591+0.37*seed));
        albedo = mix(albedo,vec3(0.141,0.141,0.013)*sq(s.y*1.71),moss*weather);
        ao = (0.19+0.811*mortar)*(0.41+0.731*seed)*(0.71+0.53*s.w);
        wet = sat((m.x-0.47)*2.711+0.41+0.27*normal.y+0.29*(s.w-0.5));
    } else {
        float grain = m.z;
        if (key==1.0) { grain = mineral(uv.yx).z; }
        albedo = mix(vec3(0.037,0.019,0.011),vec3(0.231,0.127,0.071),smoothstep(0.291,0.717,grain));
        ao = 0.57+0.79*s.w;
        wet = smoothstep(0.27,0.91,m.x+m.y*0.49);
        n = normalize(normal+u.xyz*(grain-0.5)*0.37+v.xyz*(s.y-0.5)*0.23);
        if (key==2.0) {
            metal = 1.0;
            float rust = smoothstep(0.52,0.721,m.y*0.591+s.y*0.32+s.w*0.111);
            albedo = mix(vec3(0.021,0.027,0.039),vec3(0.437,0.137,0.011),rust);
            if (size.y>1.0) {
                vec2 bolt = vec2(abs(uv.x)-0.041,fract(uv.y*4.71)*0.211-0.105);
                float cap = 1.0-smoothstep(0.011,0.019,length(bolt));
                n = normalize(n+cap*(bolt.x*u.xyz+bolt.y*v.xyz)*61.0);
                ao *= 1.0-0.81*bell(173.0*(length(bolt)-0.021));
            }
        }
    }
    vec3 c = lit(p,n,ray,albedo,wet,metal)*ao;
    if (key==3.0) {
        float moss = smoothstep(0.47,0.69,0.37*m.x+0.571*m.z+0.151*s.x);
        c = mix(c,vec3(0.071,0.071,0.009)*(0.51+0.911*s.w),moss*weather*0.83);
        if (normal.y>0.9) {
            float puddle = smoothstep(0.341,0.571,0.51*m.x+0.41*m.y+0.13*s.y);
            c *= 1.0-0.41*puddle;
            vec3 forward = reflect(ray,normalize(vec3(0.11*(s.y-0.5),1.0,0.17*(m.y-0.5))));
            for (int k = 0; k<3; k++) {
                vec3 keyDir = normalize(lampAt(float(k))-p);
                float d = dot(keyDir,forward);
                c += hue()*(0.29*pow(sat(d),37.11)+1.31*pow(sat(d),191.1))*puddle;
            }
            c += vec3(0.041,0.091,0.171)*puddle;
        } else {
            float leak = sq(sat((p.z-1.17)/8.71))*bell((p.y-1.611)*0.97);
            c += hue()*lamps*(0.11+0.53*s.w)*leak*sq(sat(m.y+s.x-0.571));
        }
    }
    if (key<3.0 && p.z>10.49) {
        float wetEdge = exp(-min(max(edge.x,edge.y),min(max(edge.y,edge.z),max(edge.z,edge.x)))*73.0);
        c += vec3(0.019,0.031,0.051)*(0.31+1.71*m.z+wetEdge);
    }
    if (p.z>11.37) {
        float crack = abs(p.x-1.041);
        c += hue()*(2.39*bell(crack*51.0)+0.121*bell(crack*6.1))*bell((p.y-3.451)*1.631);
    }
    return vec4(c,hit.x);
}

// Solve the projected free fall from each leaking lintel.
// The velocity and release altitude also locate the foam source below.
vec4 outlet(int k) {
    float wing = 1.0;
    if (k%2==0) { wing = -1.0; }
    float along = 1.211-0.151*wing;
    float y = 4.277;
    if (k>=2) { along = 2.371+0.237*wing; y = 2.971; }
    if (k>=4) { along = 0.691+0.237*wing; y = 1.66; }
    if (k>=6) { along = 3.091; y = 4.23; }
    if (k==8) { along = 0.0; y = 2.411; }
    float angle = 0.213+0.011*pressure+0.0017*sin(2.0*tide());
    float z = 11.97-sin(angle)*along-0.39;
    float v = 0.311+pressure*(0.531+0.271*sin(17.91*float(k)));
    return vec4(1.041+wing*along*cos(angle),y,z,v);
}
vec3 cascade(vec3 eye, vec3 ray, vec4 hit) {
    if (ray.z<0.01 || eye.z+hit.w*ray.z<8.77) { return hit.rgb; }
    float slope = ray.y/ray.z;
    float scatter = 0.0;
    float streak = 0.0;
    float cloud = 0.0;
    vec3 c = hit.rgb;
    for (int k = 0; k<9; k++) {
        vec4 p = outlet(k);
        float id = float(k);
        float a = p.w*slope;
        float h = p.y-eye.y-slope*(p.z-eye.z);
        float disc = a*a+19.62*h;
        if (disc<=0.0) { continue; }
        float t = (a+sqrt(disc))/9.81;
        float drop = max(0.0,p.y-4.905*t*t);
        float deflect = (1.0-smoothstep(2.47,2.971,drop))*step(3.319,p.y);
        deflect += (1.0-smoothstep(1.131,1.669,drop))*step(2.117,p.y);
        float offset = 0.219*deflect;
        t = (a+sqrt(max(0.0,disc+19.62*offset*slope)))/9.81;
        float z = p.z-p.w*t-offset;
        float d = (z-eye.z)/ray.z;
        float y = p.y-4.905*t*t;
        if (t<=0.0 || d<0.0 || d>hit.w || y<level()) { continue; }
        float span = 0.201+0.211*t+0.057*cos(id*5.31);
        if (k>5) { span = 0.069+0.113*t; }
        span += 0.113*deflect;
        float kick = 0.11*deflect*sin(id*7.11);
        float x = (eye.x+ray.x*d-p.x-kick)/span;
        if (abs(x)>2.31) { continue; }
        float distanceTo = (y-level())*1.917;
        float puff = noise2(vec2(x*2.71+0.211*sin(tide()*2.0),distanceTo*4.71+0.531*cos(tide()*3.0)));
        cloud += bell(distanceTo*(1.63-1.31*puff))*bell(x*0.79)*(0.31+puff);
        float u = x*(1.0+0.071*cos(7.131*y+id))+0.11*sin(13.17*t+id+2.0*tide())+0.19*t*sin(2.0*tide()+9.1*x);
        float env = 1.0-smoothstep(0.31,1.111,abs(u));
        env *= 0.21+0.79*smoothstep(0.29,0.67,noise2(vec2(u*7.91+id*7.71,t*0.61)));
        float phase = 31.41592653*t-4.0*tide();
        vec2 q = vec2(3.131*u+id*11.19,0.131*t);
        vec4 m = mineral(q*vec2(0.49,1.0)+vec2(0.041*cos(phase),0.37*sin(phase)));
        float mass = smoothstep(0.491,0.741,m.z+0.17*m.y-0.13*t);
        float thread = sq(smoothstep(0.31,0.73,m.z*0.81+0.41*m.w));
        float spray = smoothstep(level()+0.001,level()+0.31,y);
        scatter += 1.11*env*(0.071+t*0.219+mass*0.41*spray);
        streak += 1.27*env*(0.197*thread+0.091*mass+0.291*bell((m.z-0.71)*19.11))*spray;
    }
    return mix(c,vec3(0.119,0.23,0.411),sat(scatter+cloud*0.611))+vec3(0.711,0.871,1.31)*streak;
}
vec3 sparkle(vec3 eye, vec3 ray, vec4 hit) {
    vec3 c = cascade(eye,ray,hit);
    for (int k = 0; k < 3; k++) {
        float j = float(k);
        vec3 lamp = lampAt(j)-eye;
        float u = dot(lamp,ray);
        if (u<0.0 || u-0.211>hit.a) { continue; }
        float d = length(ray*u-lamp);
        c += hue()*flame(j)*(bell(d*2.1)*0.131+0.017*bell(d*0.91));
    }
    return c;
}
float swell(vec2 p) {
    float t = tide();
    vec2 s = vec2(cos(t),sin(t));
    return noise2(p*2.311+0.79*s)+0.291*noise2(p*6.71+s)+0.113*noise2(p*17.13-s)+0.131*sin(13.71*p.y+2.71*p.x+6.0*t+5.731*noise2(p*1.71-s));
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float dist = (eye.y-level())/max(0.00001,-ray.y);
    float depth = min(121.0,dist);
    vec4 hit = solidsAt(eye,ray,depth);
    if (dist>hit.a) { return vec4(sparkle(eye,ray,hit),hit.a); }
    vec3 p = eye+ray*dist;
    float h = swell(p.xz);
    float wash = 0.0;
    float white = 0.0;
    float current = tide();
    for (int j = 0; j < 9; j++) {
        vec4 source = outlet(j);
        float x = source.x-p.x;
        float deflect = step(3.319,source.y)+step(2.117,source.y);
        x += 0.11*deflect*sin(float(j)*7.11);
        float z = source.z-source.w*sqrt(max(0.0,(source.y-p.y)/4.905))-p.z-0.219*deflect;
        float radius = length(vec2(x,z));
        float breath = 0.059*sin(26.19*radius-9.0*current);
        float rim = bell(radius*1.491);
        wash += (0.81+3.71*breath)*rim;
        white += bell(radius*3.11);
    }
    float tail = bell((p.x-1.531-1.31*sin(p.z*0.917+0.411*sin(current)))*1.119);
    wash += 1.11*tail;
    vec2 e = vec2(0.043,0.0);
    vec3 n = normalize(vec3(h-swell(p.xz+e),1.117-0.191*sat(wash),h-swell(p.xz+e.yx)));
    vec3 r = reflect(ray,n);
    r.y = max(0.001,r.y);
    r = normalize(r);
    vec4 mirrorHit = solidsAt(p,r,91.0);
    vec3 sky = sparkle(p,r,mirrorHit);
    float f = 0.13+0.83*pow(sat(1.0+dot(n,ray)),4.71);
    vec3 water = mix(vec3(0.013,0.057,0.097)*sq(0.31+h),sky,f);
    vec2 q = p.xz;
    float curl = noise2(q*2.11+vec2(0.29*cos(current),0.47*sin(current)));
    float radial = 4.17*q.y+4.0*current;
    vec2 flow = vec2(sin(radial),cos(radial))*0.19;
    float breaker = noise2(q*3.71+flow*2.11+vec2(curl));
    float small = noise2(q*21.13+flow*3.13);
    float levelSet = breaker+0.267*curl+0.111*small;
    float cell = bell((levelSet-0.691)*27.17)+0.671*bell((levelSet-0.913)*37.71);
    wash *= 0.23+1.11*breaker+0.41*small;
    float foam = sat(white*0.51+(0.719*cell+0.131*small)*wash);
    water += vec3(0.013,0.151,0.213)*sat(wash)*curl;
    water = mix(water,vec3(0.361,0.613,0.831)*(0.671+0.331*small),foam);
    water += vec3(0.51,0.691,0.871)*sat(wash)*pow(sat(dot(r,normalize(vec3(0.31,0.33,1.0)))),91.0);
    float flameDist = r.x*0.7+0.3*ray.x+(p.x-1.041)/max(2.1,11.97-p.z)*r.z;
    float glint = smoothstep(0.491,0.771,small*0.33+0.51*breaker+0.31*curl);
    float fire = bell(flameDist*11.1)*1.17;
    fire += bell((r.x+0.21*r.z+0.031*p.x)*9.31);
    water += hue()*lamps*glint*glint*fire*(0.73+small);
    return vec4(water,dist);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float weathering;
uniform float rain;
uniform float focus;
uniform float lamps;
uniform highp sampler2D alloyTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D rigTex;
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

float cycle() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = cycle();
    return vec3(0.631*(travel-0.5),0.871+0.319*(altitude-0.5)+0.027*sin(4.0*t),2.117*(approach-0.5)+0.231*sin(2.0*t));
}
vec3 viewRay(vec2 uv) {
    float t = cycle();
    float portrait = 1.0-smoothstep(0.67,1.511,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.29);
    vec2 yz = turn(vec2(film.y,0.951-0.191*portrait),-0.187+0.013*cos(t));
    vec2 xz = turn(vec2(film.x,yz.y),0.011+0.041*sin(t+0.13));
    return normalize(vec3(xz.x,yz.x,max(0.001,xz.y)));
}
// The inboard ends of the shores and the shell use this same quadratic section.
float skin(float y, float z) { return 0.657+0.041*sq(y-7.919)+0.00141*sq(z-22.51); }
float spacing(float i) { return 7.117+4.611*i; }
vec3 lamp(float i) { return vec3(-3.611,4.731,spacing(i*2.0)+0.411); }
vec3 sodium() { return vec3(1.0,0.363,0.101)*(0.137+1.61*lamps); }

vec4 ore(vec2 p) {
    vec2 q = abs(fract(p/8.0)*2.0-vec2(1.0));
    return texelFetch(alloyTex,ivec2(q*895.99),0);
}

vec3 storm(vec3 ray) {
    float t = cycle();
    vec2 uv = ray.xy/max(0.011,ray.z);
    vec2 sky = uv*vec2(2.39,4.17)+vec2(0.191*cos(t),0.111*sin(t));
    float front = fbm(sky+vec2(0.117,2.11));
    float swirl = fbm(2.11*sky+vec2(0.617*front,0.411*front));
    float overcast = smoothstep(0.211,0.831,front+0.41*swirl);
    float amber = exp(-4.331*abs(uv.y)+min(0.0,uv.y));
    vec3 clearSky = mix(vec3(0.211,0.317,0.751),vec3(2.031,0.611,0.319),amber);
    vec3 cloud = vec3(0.019,0.063,0.173)*(1.11-0.91*front)+vec3(0.27,0.221,0.291)*amber;
    vec3 c = mix(clearSky,cloud,overcast*smoothstep(-0.019,0.211,uv.y));
    c += vec3(0.091,0.177,0.357)*smoothstep(0.47,0.739,swirl+0.21*front)*smoothstep(0.091,0.41,uv.y);
    return c+vec3(2.471,1.061,0.411)*bell(length((uv-vec2(0.021,0.039))*vec2(11.1,23.71)));
}

vec3 haze(vec3 c, vec3 ray, float d) {
    vec3 dusk = mix(vec3(0.111,0.179,0.317),vec3(0.319,0.231,0.239),pow(sat(ray.z),13.11));
    return mix(c,dusk,1.0-exp(-0.0171*max(0.0,d-5.71)*(0.37+0.71*rain)));
}

vec3 lightAt(vec3 p, vec3 n, vec3 ray, vec3 base, float gloss, float tight) {
    float k = clamp(floor((p.z-7.528)/9.222+0.5),0.0,6.0);
    vec3 r = reflect(ray,n);
    vec3 diffuse = base*vec3(0.133,0.219,0.419)*(0.411+0.591*sat(n.y+0.311));
    float fresnel = 0.119+0.881*pow(1.0-sat(-dot(ray,n)),5.0);
    vec3 ambient = vec3(0.261,0.331,0.617)*smoothstep(0.311,0.817,r.y)+vec3(1.371,0.411,0.137)*pow(sat(r.z),23.31);
    vec3 c = diffuse+ambient*gloss*fresnel;
    for (int j = -1; j<=1; j++) {
        float id = k+float(j);
        if (id<0.0 || id>6.0) { continue; }
        vec3 delta = lamp(id)-p;
        float dist = dot(delta,delta);
        vec3 l = delta*inversesqrt(max(0.00001,dist));
        float light = sat(dot(l,n));
        float spec = pow(sat(dot(r,l)),tight);
        float strength = 12.91*(1.0-smoothstep(8.171,13.71,abs(delta.z)))/(0.571+dist);
        c += sodium()*strength*(base*(0.111+light)+vec3(gloss*spec*(0.391+3.71*fresnel)));
    }
    return c;
}

// Solve the convex hull section directly, then shade the rivet rows and lap joints.
float shell(vec3 eye, vec3 ray, float limit) {
    vec2 w = vec2(0.041,0.00141);
    vec2 o = eye.yz-vec2(7.919,22.51);
    float a = dot(w*ray.yz,ray.yz);
    float b = 2.0*dot(w*ray.yz,o)-ray.x;
    float c = dot(w*o,o)+0.657-eye.x;
    float det = b*b-4.0*a*c;
    if (b>=0.0 || det<=0.0) { return limit; }
    float d = (2.0*c)/(-b+sqrt(det));
    vec3 p = eye+ray*d;
    if (p.y<0.619 || p.y>12.51 || p.z>65.31 || d<=0.0) { return limit; }
    return min(d,limit);
}

vec3 plating(vec3 p, vec3 ray) {
    vec3 n = normalize(vec3(-1.0,0.082*(p.y-7.919),0.00282*(p.z-22.51)));
    vec3 tangent = normalize(cross(vec3(0.0,1.0,0.0),n));
    vec3 up = cross(n,tangent);
    vec2 uv = vec2(p.z,p.y);
    vec2 plates = uv*vec2(0.369,1.131);
    plates.x += floor(plates.y)*0.411;
    vec2 edge = fract(plates)-vec2(0.5);
    vec2 wall = (vec2(0.5)-abs(edge))/vec2(0.369,1.131);
    float joint = min(wall.x,wall.y);
    vec2 bolt = vec2(fract(uv.x*9.1)-0.5,(wall.y-0.057)*9.1);
    if (wall.x<wall.y) { bolt = vec2((wall.x-0.051)*9.1,fract(uv.y*9.1)-0.5); }
    float head = 1.0-smoothstep(0.139,0.229,length(bolt));
    vec4 s = ore(uv*1.71);
    vec4 m = ore(uv*0.531);
    float red = 1.0-smoothstep(2.617,2.671,p.y+0.051*m.z-0.371*m.w);
    vec3 paint = mix(vec3(0.017,0.113,0.347),vec3(0.463,0.039,0.021),red);
    paint *= (0.731+0.411*hashCell(floor(plates)))*(0.37+0.719*m.y+0.471*s.z);
    // Beads follow the lap joints and descend through longer oxidized stains.
    vec2 streak = vec2(uv.x*17.11,uv.y*0.731+8.0*fract(time));
    vec4 rivulet = ore(streak);
    float bead = smoothstep(0.71,0.839,rivulet.x)*smoothstep(0.417,0.591,s.y)*rain;
    vec4 stains = ore(vec2(uv.x*2.17,uv.y*0.213));
    float decay = sat(m.w*(0.311+0.89*s.y)+0.311*s.w+0.591*smoothstep(0.59,0.791,stains.y)*weathering+0.39*(1.0-smoothstep(0.011,0.091,joint)));
    vec3 steel = mix(paint,vec3(0.197,0.071,0.041)*(0.411+s.z),decay);
    steel *= 0.191+0.811*smoothstep(0.001,0.019,joint);
    steel = mix(steel,vec3(0.179,0.111,0.071),head);
    steel *= 1.0-0.591*bead;
    steel *= 0.77+0.471*stains.y;
    steel += vec3(0.017,0.039,0.117)*(1.0-red)*(1.0-decay);
    float seam = bell((joint-0.021)*179.0);
    vec2 relief = vec2(0.017*(s.x-0.5)+bead*0.043+0.047*(m.y-0.5),0.043*(s.x-0.5))+head*bolt*3.91;
    if (wall.x<wall.y) { relief.x += 0.51*seam*sign(edge.x); }
    else { relief.y += 0.53*seam*sign(edge.y); }
    float retain = 1.0/(1.0+0.179*max(0.0,length(p-camera())-4.91));
    vec3 normal = normalize(n+(tangent*relief.x+up*relief.y)*retain);
    float shiny = 0.53+0.931*rain-0.39*decay;
    vec3 light = lightAt(p,normal,ray,steel,shiny,89.0);
    vec3 r = reflect(ray,normal);
    vec3 reflection = vec3(0.219,0.413,0.831)*smoothstep(-0.119,0.511,r.y);
    float lampZ = p.z+(-3.611-p.x)*r.z/min(-0.01,r.x);
    float glint = bell((fract((lampZ-7.528)/9.222+0.5)-0.5)*15.91);
    glint *= smoothstep(-1.711,7.528,lampZ)*(1.0-smoothstep(62.86,72.082,lampZ));
    float footprint = length(p-camera())/max(320.0,resolution.y);
    float rough = sat(0.039+0.071*m.w+1.311*footprint);
    glint = mix(glint,0.1,smoothstep(0.043,0.211,rough));
    reflection += sodium()*1.611*glint*bell((r.y-0.091)*5.331);
    float occlusion = smoothstep(0.47,2.311,p.y);
    light += vec3(0.591,0.711,1.111)*bead*retain*sat(stains.z)*smoothstep(0.611,0.841,stains.y);
    light += vec3(0.317,0.49,0.911)*head*sat(bolt.y*7.117)*retain;
    float cradle = abs(fract((p.z-7.117)/4.611+0.5)-0.5);
    light *= 1.0-0.69*bell((p.y-4.897)*1.371)*bell(cradle*11.311);
    return (light+reflection*shiny*pow(1.0-sat(dot(-n,ray)),3.1))*(0.13+0.871*occlusion);
}

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 25; g++) {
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
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}

vec4 rigging(vec3 ray, vec4 bg, int mirror, float clipT) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    float nearest = bg.a+clipT;
    vec3 eye = camera();
    if (mirror>0) { eye.y = -eye.y; cell.y += 46; }
    vec3 normal = vec3(0.0,1.0,0.0);
    vec3 point = vec3(0.0);
    float seed = 0.0;
    int kind = -1;
    for (int i = 0; i < 16; i++) {
        vec4 words = texelFetch(binsTex,cell+ivec2(56*i,0),0);
        if (dot(vec4(1.0),words)<0.5) { continue; }
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                int k = 20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 a = texelFetch(rigTex,ivec2(k,2*i),0);
                vec4 b = texelFetch(rigTex,ivec2(k,2*i+1),0);
                a -= vec4(eye,0.0);
                b -= vec4(eye,0.0);
                float tip = b.w;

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
                    if (hit < nearest && hit>clipT) {

                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = eye+ray*hit;
                        seed = hashCell(vec2(float(i),float(k)));
                        kind = i;
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }
    vec4 s = ore(point.zy*7.17+point.xy);
    vec3 base = vec3(0.051,0.069,0.091)+vec3(0.111,0.043,0.009)*s.w;
    vec3 c = lightAt(point,normal,ray,base,1.51,87.0);
    if (kind>=10) {
        vec3 r = reflect(ray,normal);
        float edge = bell((r.y-0.631)*11.91);
        c += mix(vec3(0.231,0.371,0.519),sodium(),sat(0.5-r.x))*(0.691+seed*0.471)*edge;
    }
    return vec4(haze(c,ray,nearest),nearest-clipT);
}

vec3 shadeMember(vec3 hit, vec3 eye, vec3 ray) {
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

    vec2 coord = q.xy;
    if (edge.x<min(edge.y,edge.z)) { coord = q.zy; }
    if (edge.y<min(edge.x,edge.z)) { coord = q.xz; }
    vec4 s = ore(coord*vec2(1.713,0.631));
    vec4 m = ore(coord*4.731);
    vec3 albedo = vec3(0.381,0.211,0.099);
    float gloss = 0.471;
    if (key==1.0) {
        float fibre = sin(coord.x*491.711+s.y*7.91);
        albedo *= 1.571*(0.411+0.931*s.y)*(0.771+0.117*fibre+0.291*m.y);
        float checkLine = smoothstep(0.617,0.731,ore(coord*vec2(5.711,0.191)).y);
        albedo *= 1.0-checkLine*0.631;
    }
    if (key==2.0) {
        albedo = mix(vec3(0.073,0.081,0.111),vec3(0.317,0.081,0.031),s.w);
        gloss = 1.37;
    }
    if (key==3.0) {
        vec2 uv = coord*vec2(0.931,1.31);
        uv.x += floor(uv.y)*0.439;
        vec2 seam = abs(fract(uv)-vec2(0.5));
        float grout = smoothstep(0.443,0.489,max(seam.x,seam.y)+0.077*(m.z-0.5));
        albedo = vec3(0.147,0.119,0.093)*(0.81+0.39*hashCell(floor(uv)))*(0.61+s.z)*(1.0-grout*0.73);
        vec4 streak = ore(vec2(p.z*3.119,p.y*0.271));
        float wet = sat(streak.y*1.7-0.53+0.31*m.y);
        albedo *= (0.411+0.671*smoothstep(0.0,1.139,p.y))*(0.79+0.31*m.y-0.591*wet);
        albedo += vec3(0.043,0.061,0.027)*streak.w*wet;
        gloss = 0.271+0.81*wet;
    }
    if (key==4.0) {
        float glass = sat(0.671+0.931*s.x-0.211*abs(st.x));
        float intensity = 5.711;
        if (p.y>7.0) { intensity = 3.911; }
        return sodium()*vec3(1.0,0.817,0.39)*intensity*glass;
    }
    vec3 tang = normalize(cross(normal,vec3(0.371,0.271,0.871)));
    vec3 b = cross(normal,tang);
    vec3 n = normalize(normal+0.231*(s.z-0.5)*tang+0.171*(m.x-0.5)*b);
    vec3 chamfer = smoothstep(vec3(0.941),vec3(1.0),abs(st))*sign(st);
    n = normalize(n+0.531*(chamfer.x*u.xyz+chamfer.y*v.xyz+chamfer.z*w.xyz));
    vec3 c = lightAt(p,n,ray,albedo*(0.311+0.311*m.z+0.711*s.x),gloss,47.0);
    if (key==1.0 || key==2.0) {
        float grazed = max(max(abs(st.x)*abs(st.y),abs(st.x)*abs(st.z)),abs(st.z)*abs(st.y));
        float rim = smoothstep(0.931,0.999,grazed+0.053*(s.y-0.5));
        float worn = rim*(0.271+0.71*m.z);
        c += (sodium()*0.711+vec3(0.079,0.131,0.251))*worn*sat(n.y+0.371);
        if (key==1.0) {
            float fastener = length(vec2(q.x,abs(q.y)-size.y+0.217));
            c *= 0.311+0.71*smoothstep(0.039,0.077,fastener);
            c += vec3(0.411,0.29,0.171)*bell((fastener-0.041)*173.1);
            c += vec3(0.091,0.051,0.039)*smoothstep(0.39,0.731,s.y);
            c += sodium()*0.411*smoothstep(0.61,0.99,abs(st.x))*(0.219+0.771*m.z)*sat(-st.x);
            c *= 0.471+0.581*sat(0.89*m.y+0.39*s.y);
        } else if (p.y<0.711 && p.x< -0.471 && normal.z< -0.531) {
            vec2 face = vec2(q.x,abs(q.y)-0.117);
            float rivet = length(vec2(abs(face.x)-0.139,face.y));
            c += vec3(0.217,0.171,0.131)*bell((rivet-0.037)*219.0)*sat(0.471+face.y*11.13);
            c += vec3(0.151,0.063,0.019)*m.w*s.y;
        }
    } else if (key==3.0) {
        float line = smoothstep(0.89,1.0,st.y);
        c += vec3(0.081,0.139,0.219)*line*(0.511+s.z);
        if (p.x>0.0) {
            c += vec3(0.141,0.091,0.059)*(0.137+0.479*s.y)*smoothstep(0.113,0.711,p.y);
            c *= 0.561+0.631*m.z+0.079*sin(36.7*p.y+m.x);

        }
    }
    return c*(0.37+0.71*smoothstep(0.0,0.341,p.y));
}
vec4 dock(vec3 eye, vec3 ray, float limit) {
    float stopT = limit;
    if (ray.y>0.001 && eye.y<0.619) {
        float t = (0.619-eye.y)/ray.y;
        vec3 p = eye+ray*t;
        if (p.z<65.31 && p.x>=skin(0.619,p.z)) { stopT = min(stopT,t); }
    }
    float wall = shell(eye,ray,stopT);
    vec3 hit = trace(eye,ray,wall);
    if (hit.y>=0.0) { return vec4(haze(shadeMember(hit,eye,ray),ray,hit.x),hit.x); }
    if (stopT==wall && stopT<limit) { return vec4(0.009,0.005,0.003,stopT); }
    if (wall<limit) { return vec4(haze(plating(eye+ray*wall,ray),ray,wall),wall); }
    return vec4(storm(ray),limit);
}
vec3 lampsAt(vec3 eye, vec3 ray, float limit) {
    vec3 sum = vec3(0.0);
    for (int j = 0; j<7; j++) {
        vec3 p = lamp(float(j))-eye;
        float d = dot(ray,p);
        if (d>limit+0.47 || d<0.1) { continue; }
        vec3 r = p-d*ray;
        float ds = dot(r,r);
        float cone = 0.47+0.019*d;
        float amount = 0.431*exp(-ds/(cone*cone))+1.711*exp(-ds*29.3);
        sum += sodium()*amount*(12.37/(7.311+d));
    }
    return sum;
}
float bitt(vec3 p) {
    float r = length(p.xz);
    float body = max(r-0.191+0.029*sin(5.411*p.y),abs(p.y-0.279)-0.271);
    float crown = length(vec2(max(0.0,r-0.153),p.y-0.537))-0.093;
    float footing = max(r-0.277,abs(p.y-0.067)-0.053);
    vec3 q = abs(p)-vec3(0.391,0.071,0.371);
    float base = max(max(q.x,q.y),q.z);
    vec2 bolt = abs(p.xz)-vec2(0.291,0.279);
    float pin = max(length(bolt)-0.041,p.y-0.151);
    return min(min(body,crown),min(footing,min(base,pin)));
}
vec4 mooring(vec3 eye, vec3 ray, vec4 hit) {
    vec3 origin = vec3(-1.571,0.0,3.811);
    vec3 o = eye-origin;
    vec3 mid = o-vec3(0.0,0.261,0.0);
    float d = -dot(mid,ray);
    vec3 miss = mid+ray*d;
    if (dot(miss,miss)>0.531 || d>hit.w+0.79) { return hit; }
    d = max(0.0,d-0.739);
    for (int i = 0; i<26; i++) {
        if (d>=hit.w) { break; }
        vec3 p = o+ray*d;
        float h = bitt(p);
        if (h<0.001) {
            vec3 world = p+origin;
            vec2 e = vec2(0.0021,0.0);
            vec3 n = normalize(vec3(bitt(p+e.xyy),bitt(p+e.yxy),bitt(p+e.yyx))-vec3(h)+vec3(0.0000001));
            vec4 m = ore(p.xy+p.zy*vec2(0.471,0.331));
            vec4 s = ore((p.xy+p.zy*vec2(0.471,0.331))*4.619);
            vec3 normal = normalize(n+0.111*(s.xyz-vec3(0.5)));
            vec3 r = reflect(ray,normal);
            vec3 rust = mix(vec3(0.039,0.051,0.073),vec3(0.291,0.079,0.021),m.w);
            vec3 c = lightAt(world,normal,ray,rust*(0.49+0.731*s.z),1.79,131.0);
            c += vec3(0.271,0.379,0.62)*smoothstep(0.37,0.731,r.y)*(0.211+0.49*s.x+0.471*s.z);
            c += sodium()*1.91*bell((r.y-0.29)*17.1)*smoothstep(0.21,0.91,-r.x);
            return vec4(c,d);
        }
        d += 0.831*h;
    }
    return hit;
}

vec2 rings(vec2 p) {
    vec2 grid = p*2.391;
    vec2 cell = floor(grid);
    vec2 f = fract(grid)-vec2(0.5);
    float id = hashCell(cell);
    vec2 v = f-vec2(0.131*sin(27.3*id),0.131*cos(51.1*id));
    float d = length(v);
    float u = fract(7.0*fract(time)+id);
    float wave = (d-u*0.337)*91.7;
    float swell = sin(wave)*bell(wave*0.27)*u*sat(1.0-u);
    return v/max(0.001,d)*swell;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float depth = min(91.0,eye.y/max(-ray.y,0.0001));
    vec4 hit = dock(eye,ray,depth);
    hit = mooring(eye,ray,hit);
    hit = rigging(ray,hit,0,0.0);
    vec3 c = hit.rgb;
    if (hit.w>=depth && depth<91.0) {
        vec3 p = eye+depth*ray;
        vec4 s = ore(p.xz*0.671);
        vec4 m = ore(p.xz*3.91);
        float wet = smoothstep(0.467,0.571,s.x+0.09*m.y+0.311*(rain-0.5));
        vec3 n = normalize(vec3(0.039*(m.x-0.5),1.0,0.029*(m.y-0.5))*(1.0-wet*0.91)+vec3(0.0,wet,0.0));
        vec2 ripple = rings(p.xz);
        n = normalize(n+0.119*rain*vec3(ripple.x,0.0,ripple.y));
        // Reproject each wave into the mirror view. Every reflected surface,
        // including the cable bins, then uses the same ray and waterline.
        vec3 virtualEye = vec3(eye.x,-eye.y,eye.z);
        vec3 ideal = vec3(ray.x,-ray.y,ray.z);
        vec3 delta = reflect(ray,n)-ideal;
        float fade = (1.0-smoothstep(11.0,67.0,depth))*min(1.0,depth*0.231);
        delta.y = max(-0.531*ideal.y,delta.y);
        vec3 r = normalize(ideal+fade*delta);
        float cut = eye.y/r.y;
        vec3 source = virtualEye+r*cut+vec3(0.0,0.0001,0.0);
        vec4 reflected = dock(source,r,91.0);
        reflected = mooring(source,r,reflected);
        reflected = rigging(r,reflected,1,cut);
        vec3 reflection = reflected.rgb+lampsAt(source,r,reflected.w);
        vec3 stone = lightAt(p,n,ray,vec3(0.111,0.109,0.139)*(0.19+1.131*s.y+0.31*m.z),0.311,37.0);
        float fresnel = 0.17+0.83*pow(sat(1.0+ray.y),3.0);
        c = mix(stone,reflection,sat((0.11+wet)*fresnel));
        float gravel = smoothstep(0.519,0.711,m.z+0.311*s.y-0.091*s.x);
        c += sodium()*(0.03+0.411*gravel*gravel)*bell((p.x+1.317)*1.911)*bell((p.z-4.11)*0.431)*(1.0-wet);
        float anchor = 1.0-0.841*bell(length(p.xz-vec2(-1.571,3.811))*2.171);
        float spill = sat(1.0-smoothstep(1.711,3.117,p.x));
        float puddle = bell((p.x+0.39)*2.211)*bell((p.z-3.117)*0.319);
        float scatter = smoothstep(0.319,0.791,0.35*m.z+0.65*m.x+0.17*s.y);
        float shine = bell((p.x+0.491+0.21*(s.y-0.5))*7.11);
        c += vec3(0.049,0.071,0.137)*scatter*(1.0-wet)*sq(sat(r.z));
        c += sodium()*(0.019+0.79*shine)*puddle*(0.094+0.731*scatter);
        c = haze(c*anchor*spill,ray,depth);
    }
    return vec4(c+lampsAt(eye,ray,hit.w),hit.w);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float heat;
uniform float glaze;
uniform float focus;
uniform float motes;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D clayTex;
uniform highp sampler2D hillsTex;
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

float turnTime() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
float gradeY(float z) { return 0.117*z; }
vec3 camera() {
    float t = turnTime();
    float z = -0.107+1.317*(approach-0.5)+0.113*sin(2.0*t);
    return vec3(0.517+0.651*(travel-0.5),1.117+0.411*(altitude-0.5)+gradeY(z),z);
}
vec3 viewRay(vec2 uv) {
    float t = turnTime();
    float narrow = 1.0-smoothstep(0.69,1.41,resolution.x/resolution.y);
    vec2 lens = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.397);
    vec2 yz = turn(vec2(lens.y,1.071-0.33*narrow),-0.091+0.021*cos(2.0*t));
    vec2 xz = turn(vec2(lens.x,yz.y),0.157+0.059*sin(t)+0.022*narrow);
    return normalize(vec3(xz.x,yz.x,max(0.003,xz.y)));
}
float kilnID(float z) { return clamp(floor((z-3.931)/3.371+0.5),0.0,4.0); }
vec3 mouth(float k) {
    float z = 3.931+3.371*k;
    return vec3(-1.861,gradeY(z)+0.971,z);
}
vec3 flameTint() { return vec3(1.0,0.211,0.017); }
float glow(float k) {
    float t = turnTime();
    float f = 0.131*sin(t*8.0+k*2.71)+0.071*cos(t*13.0-k*1.71)+0.037*sin(t*19.0+k*9.17);
    return (0.51+1.19*heat+f)*(0.471+0.27*cos(3.511*k)+0.27*bell(k*9.1));
}

vec4 clayAt(vec2 q) {
    vec2 st = abs(fract(q/9.0)*2.0-vec2(1.0));
    return texelFetch(clayTex,ivec2(st*959.99),0);
}
float fireSpread(float z, float k) {
    float offset = z-mouth(k).z;
    if (k==0.0 && offset<0.0) { return 1.0; }
    if (k==4.0 && offset>0.0) { return 1.0; }
    return 1.0-smoothstep(1.171,1.6855,abs(offset));
}
vec3 flameLight(vec3 p, vec3 n, vec3 ray, vec3 albedo, float wet) {
    float k = kilnID(p.z);
    vec3 source = mouth(k);
    vec3 delta = source-p;
    float dist = dot(delta,delta);
    vec3 lightDir = delta*inversesqrt(max(dist,0.00001));
    vec3 r = reflect(ray,n);
    float align = sat(dot(lightDir,r));
    float spread = fireSpread(p.z,k);
    float power = glow(k)*1.971*spread/(0.79+dist);
    vec3 sky = vec3(0.381,0.471,0.617)*(0.31+0.61*sat(0.47+0.53*n.y));
    float ambient = 0.41+0.591*smoothstep(0.13,1.71,1.591-p.x);
    vec3 c = albedo*sky*ambient;
    c += flameTint()*power*(albedo*(0.53+1.51*sat(dot(n,lightDir)))+vec3(wet*pow(align,17.0)*1.71));
    c += vec3(0.211,0.237,0.279)*ambient*wet*pow(sat(dot(r,normalize(vec3(0.041,0.491,1.0)))),11.71);
    return c;
}

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 11; g++) {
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

vec3 hearth(vec3 eye, vec3 ray, float start, float stopT, vec3 back, float id) {
    float depth = stopT;
    vec3 c = back;
    float t = turnTime();
    for (int j = 0; j<8; j++) {
        float k = float(j);
        float u = float(j%3)-1.0;
        float row = floor(k/3.0);
        vec3 base = vec3(-0.901+0.189*u,-0.719+0.157*row,0.071*sin(3.71*k));
        vec3 dir = normalize(vec3(0.093*cos(k*9.11),0.057*sin(k*4.931)-0.041,1.0));
        if (row==1.0) {
            base = vec3(-0.879,-0.559+0.023*u,0.317*u);
            dir = normalize(vec3(1.0,0.111*cos(4.71*k),0.171*u));
        }
        vec3 o = eye-base;
        float rad = 0.099+0.011*sin(1.731*k);
        float len = 0.371+0.033*cos(11.71*k);
        float side = dot(o,dir);
        float slope = dot(ray,dir);
        vec3 v = ray-dir*slope;
        vec3 a = o-dir*side;
        float A = max(dot(v,v),0.000001);
        float B = dot(v,a);
        float h = B*B-A*(dot(a,a)-rad*rad);
        if (h<0.0) { continue; }
        float root = sqrt(h);
        float inv = 1.0/(slope+0.0000001);
        float cap = -side*inv-abs(inv)*len;
        float s = max(cap,(-B-root)/A);
        if (s>=depth || s<start || s>min((-B+root)/A,-side*inv+abs(inv)*len)) { continue; }
        depth = s;
        vec3 n = normalize(a+v*s);
        if (cap>=s) { n = -sign(slope)*dir; }
        vec3 p = eye+ray*s;
        vec4 coal = clayAt(vec2(dot(p,dir)*0.611,p.y+0.47*p.z));
        float hot = smoothstep(0.47,0.61,coal.y)*sq(coal.w);
        float rim = pow(sat(1.0+dot(ray,n)),3.0);
        float rings = 0.5+0.5*cos(437.17*length(a+v*s)+5.71*coal.y);
        hot += 0.311*rings*coal.y*abs(dot(n,dir));
        c = vec3(0.017,0.009,0.004)+vec3(2.37,0.211,0.003)*(0.071*coal.z+2.71*hot+1.11*rim+0.117*coal.x)*glow(id);
    }
    float shear = 0.231*sin(t*3.0+id);
    float stepT = min(1.911,max(0.0,depth-start))/13.0;
    vec3 sum = vec3(0.0);
    float tau = 1.0;
    for (int j = 0; j<13; j++) {
        vec3 q = eye+ray*(start+(float(j)+0.5)*stepT);
        float y = q.y+0.811;
        vec2 st = vec2(q.z+0.531*q.x,y);
        vec4 s = clayAt(vec2(st.x*0.69+id,st.y*0.43-9.0*fract(time)));
        vec4 sw = clayAt(vec2(st.x*1.61+0.51*s.x+1.39,st.y*0.81-9.0*fract(time)+s.y*0.19));
        float plume = sq((q.z+shear*y+0.33*(s.x-0.47))*1.63)+sq((q.x+0.937)*3.011);
        float field = 1.081-0.863*y-plume+1.311*(s.x-0.5)+0.471*(sw.y-0.5)+0.31*(s.y-0.5);
        float tongues = bell((field-0.19)*9.31);
        float density = smoothstep(-0.131,0.341,field);
        vec3 hue = mix(vec3(1.617,0.121,0.003),vec3(4.711,2.171,0.097),smoothstep(0.13,0.711,field));
        hue += vec3(2.31,0.971,0.053)*tongues;
        float a = 1.0-exp(-stepT*(7.91+2.11*heat)*density);
        sum += hue*a*tau;
        tau *= 1.0-a;
    }
    return c*tau+sum*glow(id)*0.877;
}

vec3 brick(vec3 p, vec3 n, vec3 ray, vec2 uv, vec2 pattern, float age) {
    vec4 m = clayAt(uv*0.771);
    vec4 s = clayAt(uv*3.11);
    vec2 t = pattern;
    t.x += 0.491*floor(t.y);
    vec2 edge = abs(fract(t)-vec2(0.5));
    float joint = 0.5-max(edge.x,edge.y);
    float seed = hashCell(floor(t));
    float erosion = smoothstep(0.013,0.079,joint+0.19*(s.y-0.51)+0.051*(m.z-0.5));
    float cool = sat(m.x*1.711-0.39+0.11*seed);
    vec3 base = mix(vec3(0.211,0.059,0.021),vec3(0.319,0.179,0.113),seed);
    base = mix(base,vec3(0.039,0.031,0.029),sat(0.791*cool+age));
    base *= (0.531+0.73*s.z)*(0.41+0.89*s.y);
    base += vec3(0.31,0.31,0.241)*smoothstep(0.71,0.83,m.y+0.13*s.z);
    vec3 tangent = normalize(cross(n,vec3(0.211,0.619,0.781)));
    vec3 b = cross(n,tangent);
    vec3 g = normalize(n+(s.y-0.5)*tangent*0.73+(s.x-0.5)*b*0.79+(0.91-erosion)*tangent*0.41);
    float wet = sat(m.x+0.31*s.y-0.411);
    return flameLight(p,g,ray,base,wet)*(0.211+0.79*erosion);
}
vec4 paving(vec3 eye, vec3 ray, vec4 hit) {
    float down = 0.117*ray.z-ray.y;
    if (down<=0.0) { return hit; }
    float start = eye.y-gradeY(eye.z);
    float d = (start-0.071)/down;
    if (d>=hit.w) { return hit; }
    // Traverse the individual raised bricks in downhill order. The mortar bed
    // catches rays passing between their bevelled, rain-polished edges.
    vec2 freq = vec2(3.071,5.311);
    vec2 grid = vec2(0.0);
    vec2 tile = vec2(0.0);
    vec2 vel = ray.xz*freq;
    vec2 stepDir = step(vec2(0.0),vel);
    float h = 0.011;
    float bed = (start-h)/down;
    for (int i = 0; i<9; i++) {
        vec2 xy = (eye.xz+d*ray.xz)*freq;
        xy.x += 0.491*floor(xy.y);
        vec2 cell = floor(xy);
        vec2 delta = (cell+stepDir-xy)/(vel+vec2(0.0000001));
        float stopT = min(bed,d+min(delta.x,delta.y));
        float height = 0.031+0.027*hashCell(cell);
        float top = max(d,(start-height)/down);
        if (top<=stopT) {
            vec2 edge = abs(xy+(top-d)*vel-cell-vec2(0.5));
            float roundoff = 0.013*smoothstep(0.391,0.499,max(edge.x,edge.y));
            d = min(stopT,max(top,(start-height+roundoff)/down));
            h = height;
            break;
        }
        d = min(bed,stopT+0.000031);
        if (d>=min(hit.w,bed)) { break; }
    }
    if (d>=hit.w) { return hit; }
    vec3 p = eye+ray*d;
    grid = p.xz*freq;
    tile = grid;
    tile.x += 0.491*floor(tile.y);
    vec2 f = fract(tile)-vec2(0.5);
    vec2 wall = smoothstep(vec2(0.427),vec2(0.498),abs(f))*sign(f);
    vec3 n = normalize(vec3(wall.x*0.817,1.0,wall.y*0.817-0.117));
    vec4 s = clayAt(p.xz*1.71);
    vec4 m = clayAt(p.xz*0.591);
    vec3 c = brick(p,n,ray,p.xz,grid,-0.311);
    float puddle = smoothstep(0.379,0.667,m.y-3.11*h+0.091*s.y-0.21*length(wall));
    vec3 r = reflect(ray,normalize(vec3(0.11*(s.y-0.5),1.0,0.077*(m.y-0.5)-0.117)));
    vec3 dir = normalize(mouth(kilnID(p.z))-p);
    float light = 0.171+0.73*sq(sat(r.z));
    vec3 wet = vec3(0.317,0.381,0.419)*light;
    float attenuation = fireSpread(p.z,kilnID(p.z));
    wet += flameTint()*attenuation*6.71*pow(sat(dot(r,dir)),19.0)*glow(kilnID(p.z));
    c = mix(c,wet,0.811*puddle);
    c *= 0.37+0.61*smoothstep(0.017,0.43,1.139-p.x);
    float stack = abs(fract((p.z-5.597)/3.371+0.5)-0.5);
    c *= 1.0-0.771*smoothstep(4.61,5.2,p.z)*(1.0-smoothstep(0.06,0.19,stack))*(1.0-smoothstep(-1.41,-0.71,p.x));
    c *= 1.0-0.77*bell(length(p.xz-vec2(-1.191,6.317))*3.717);
    return vec4(c,d);
}
vec4 firebox(vec3 eye, vec3 ray, vec4 hit) {
    if (ray.x> -0.001) { return hit; }
    float depth = (-1.861-eye.x)/ray.x;
    if (depth>hit.w) { return hit; }
    vec3 p = eye+depth*ray;
    if (p.z>18.1) { return hit; }
    float rise = p.y-gradeY(p.z);
    if (rise>1.31) {
        vec2 o = vec2(eye.x+3.711,eye.y-gradeY(eye.z)-1.31);
        vec2 v = vec2(ray.x,ray.y-0.117*ray.z);
        float a = dot(v,v);
        float b = dot(o,v);
        float h = b*b-a*(dot(o,o)-1.85*1.85);
        if (h<0.0) { return hit; }
        depth = (-b-sqrt(h))/a;
        p = eye+depth*ray;
        if (p.z>18.1 || depth>=hit.w) { return hit; }
    }
    float k = kilnID(p.z);
    vec3 q = p-mouth(k);
    vec2 radial = vec2(q.z,max(0.0,q.y));
    float r = length(radial);
    if (r>1.289 || q.y< -0.881) {
        float u = max(p.y-gradeY(p.z)-1.31,0.0);
        vec3 n = normalize(vec3(p.x+3.711,u,-0.117*u));
        vec2 uv = vec2(p.z,q.y-q.x);
        vec3 c = brick(p,n,ray,uv,uv*vec2(2.75,5.71),0.111);
        c *= 0.81+0.191*noise2(uv*11.1);
        c += vec3(0.071,0.091,0.004)*smoothstep(0.53,0.691,clayAt(uv).x);
        return vec4(c,depth);
    }
    vec3 start = mouth(k);
    vec3 ro = eye-start;
    vec3 n = vec3(1.0,0.0,0.0);
    float reach = depth;
    float enter = depth;
    for (int j = 0; j<5; j++) {
        float layer = float(j);
        float rad = 1.091-0.131*min(layer,3.0);
        float t = (-0.097*layer-ro.x)/ray.x;
        vec3 here = ro+ray*t;
        if (length(vec2(max(here.y,0.0),here.z))>=rad) {
            reach = t;
            n = vec3(1.0,0.0,0.0);
            break;
        }
        float endX = 0.097*(layer+1.0);
        if (j==4) { endX = 1.913; enter = t; }
        reach = (-endX-ro.x)/ray.x;
        vec3 farP = ro+ray*reach;
        if (farP.y< -0.813 || length(vec2(max(farP.y,0.0),farP.z))>rad) {
            float a = dot(ray.yz,ray.yz);
            float b = dot(ro.yz,ray.yz);
            float disc = b*b-a*(dot(ro.yz,ro.yz)-rad*rad);
            float top = (-b+sqrt(max(0.0,disc)))/max(a,0.0000001);
            float side = (sign(ray.z)*rad-ro.z)/(ray.z+0.0000001);
            float floorT = (-0.813-ro.y)/(ray.y+0.0000001);
            if (ray.y<0.0 && floorT>t && floorT<reach) { reach = floorT; n = vec3(0.0,1.0,0.0); }
            if (ro.y+side*ray.y<=0.0 && side>t && side<reach) { reach=side; n=vec3(0.0,0.0,-1.0); }
            if (ro.y+top*ray.y>0.0 && top>t && top<reach) { reach=top; n=normalize(vec3(0.0,-ro.yz-top*ray.yz)); }
            break;
        }
    }
    if (reach>hit.w) { return hit; }
    vec3 wall = ro+reach*ray;
    vec3 wp = eye+ray*reach;
    vec2 axis = vec2(wall.z,max(0.0,wall.y));
    float angle = atan(axis.y,axis.x);
    float radius = length(axis);
    vec2 pattern = vec2(angle*6.37,(radius-0.697)*7.633);
    if (wall.y<0.0) { pattern.x = wall.y*5.631; }
    if (n.x<0.71) { pattern.y = wall.x*5.171; }
    vec3 c = brick(wp,n,ray,vec2(wall.z+wall.x,wall.y),pattern,0.09);
    c *= 0.49+0.51*sat(1.131+wall.x);
    c += flameTint()*(0.09+0.19*sat(-wall.x))*glow(k)*sat(1.19-0.71*radius);
    if (wall.x< -0.381) {
        c = hearth(ro,ray,max(enter,depth-0.31/ray.x),reach,c,k);
    }
    return vec4(c,reach);
}

// Integrate tilted plumes in the lee of each stack before the forward particles.
vec3 ash(vec3 eye, vec3 ray, vec3 bg, float stopT) {
    if (ray.y<0.109 || ray.x>0.211) { return bg; }
    vec3 color = bg;
    float t = turnTime();
    for (int i = 1; i >= 0; i--) {
        float k = float(i);
        float z = 9.761+5.971*k;
        float x = -3.711-0.417*k;
        float h = 4.951+0.117*z+0.811*k;
        float dist = (z-eye.z)/max(0.01,ray.z);
        vec3 p = eye+ray*dist-vec3(x,h,z);
        if (p.y< -0.611 || dist>stopT+1.931) { continue; }
        float sigma = 0.317+max(0.0,p.y)*0.517;
        float center = p.x-0.917*p.y;
        if (abs(center)>sigma*2.731) { continue; }
        float flow = p.y*0.611-9.0*fract(time);
        vec4 puff = clayAt(vec2(center*0.61+0.127*k,flow));
        vec4 curl = clayAt(vec2(center*1.171+puff.y,flow+0.171*puff.x));
        float shear = 0.17*sin(2.0*t+1.71*p.y+k)*p.y;
        float density = bell((center+shear+(puff.x-0.5)*1.371*sigma)/sigma);
        density *= smoothstep(-0.19,0.281,p.y)*smoothstep(-0.611,0.47,stopT-dist);
        density *= sat(0.131+1.311*puff.x+0.931*(curl.y-0.511))*exp(-0.411*max(0.0,p.y));
        color = mix(color,vec3(1.071,1.139,1.161)*(0.671+0.711*curl.x),sat(density));
    }
    return color;
}
vec4 buildings(vec3 eye, vec3 ray) {
    vec3 hit = trace(eye,ray,47.0);
    if (hit.y<0.0) {
        vec2 st = (ray.xy/max(0.001,ray.z)+vec2(1.313,0.0))/vec2(2.19,0.911);
        return vec4(texelFetch(hillsTex,ivec2(clamp(st,vec2(0.0),vec2(0.99991))*vec2(1280.0,384.0)),0).rgb,hit.x);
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

    vec2 tex = q.xy;
    if (edge.x<min(edge.y,edge.z)) { tex = q.zy; }
    if (edge.y<min(edge.z,edge.x)) { tex = q.xz; }
    if (key==3.0) {
        vec3 stone = brick(p,normal,ray,tex,tex*vec2(3.911,7.91),0.0);
        return vec4(stone,hit.x);
    }
    vec4 m = clayAt(tex*vec2(1.631,0.31));
    vec3 c = vec3(0.111,0.041,0.019)*(0.31+1.91*m.x)*(0.41+0.71*m.y);
    if (key==4.0) {
        vec2 local = vec2(q.x+q.z,q.y);
        vec2 cell = fract(local*vec2(0.581,0.811)+vec2(0.5));
        vec2 panel = abs(cell-vec2(0.5));
        float beam = smoothstep(0.419,0.477,max(panel.x,panel.y));
        float windowBox = 1.0-smoothstep(0.29,0.319,max(panel.x,panel.y));
        vec2 bars = abs(fract(local*vec2(9.31,4.51))-vec2(0.5));
        float glass = windowBox*(1.0-smoothstep(0.281,0.411,max(bars.x,bars.y)));
        vec3 plaster = vec3(0.617,0.51,0.39)*(0.571+0.531*m.x);
        c = mix(plaster,vec3(0.079,0.041,0.037),max(beam,windowBox));
        c += vec3(0.415,0.51,0.61)*glass;
    }
    if (key==2.0) {
        float ridge = sin(51.117*tex.x);
        c = vec3(0.091,0.081,0.071)*(0.51+0.41*ridge);
        normal = normalize(normal+u.xyz*ridge*0.619);
    }
    c = flameLight(p,normal,ray,c,0.13);
    return vec4(c,hit.x);
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 scene = buildings(eye,ray);
    scene = paving(eye,ray,scene);
    scene = firebox(eye,ray,scene);
    float haze = 0.0131*(0.731+0.611*clayAt((ray.xy+vec2(0.071*sin(turnTime()),0.081*cos(turnTime())))*vec2(2.171,5.171)).y);
    float mist = 1.0-exp(-haze*max(scene.w-7.137,0.0));
    vec3 veil = mix(scene.rgb,vec3(0.591,0.661,0.731),mist);
    return vec4(ash(eye,ray,veil,scene.w),scene.w);
}

void main() { fragColor = draw(v_texCoord); }

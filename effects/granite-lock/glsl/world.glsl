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
uniform highp sampler2D screenTex;
uniform highp sampler2D ashlarTex;
uniform highp sampler2D foldTex;
uniform highp sampler2D basinTex;
uniform highp sampler2D crestTex;
uniform highp sampler2D cornersTex;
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

vec3 camera() {
    float t = tide();
    return vec3(-2.465+0.876*(travel-0.5)+0.171*cos(t),1.916+0.487*(altitude-0.5),0.43+1.549*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float narrow = 1.0-smoothstep(0.69,1.31,resolution.x/resolution.y);
    vec2 screen = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.271);
    vec2 yz = turn(vec2(screen.y,1.024-0.031*narrow),-0.004+0.031*sin(tide()));
    vec2 xz = turn(vec2(screen.x,yz.y),-0.216-0.059*narrow+0.091*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,max(0.01,xz.y)));
}

vec3 lantern(float k) {
    return vec3(-3.913,4.105-0.387*k,5.918+2.177*k);
}
float swing(float k) { return 0.071*sin(tide()*3.0+k*2.73)+0.039*sin(5.0*tide()+k); }
float flame(float k) { return (0.961+0.041*sin(tide()*7.0+2.19*k)+0.037*sin(tide()*11.0+1.31*k))*(0.17+1.611*lamps); }

vec3 boxHit(vec3 eye, vec3 ray, int i, vec3 keep) {
    vec3 best = keep;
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
    if (i>=99 && (i%9==1 || i%9==6)) {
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
    return best;
}
vec3 primary(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 tile = clamp(ivec2((q+vec2(1.0))*384.0),ivec2(0),ivec2(767));
    for (int g = 0; g < 2; g++) {
        vec4 columns = texelFetch(screenTex,ivec2(tile.x,g),0);
        vec4 rows = texelFetch(screenTex,ivec2(tile.y,g+2),0);
        for (int lane = 0; lane < 3; lane++) {
            uint mask = uint(columns[lane]) & uint(rows[lane]);
            for (int j = 0; j < 21; j++) {
                if (mask==0u) { break; }
                uint next = mask & (mask-1u);
                int index = int(floatBitsToUint(float(next ^ mask))>>23u)-127;
                mask = next;
                best = boxHit(eye,ray,63*g+21*lane+index,best);
            }
        }
    }
    return best;
}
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
            best = boxHit(eye,ray,i,best);
        }
    }
    return best;
}

// Logarithmic radial spacing preserves detail in the nearer glens.
float ridgeDistance(float row) { return 13.0*exp2(row/47.0); }
vec2 compass(float col) {
    float a = (col-895.5)*(3.144/1792.0);
    return vec2(sin(a),cos(a));
}
vec4 ridgeAt(int i, int j, float f) {
    vec4 a = texelFetch(skyTex,ivec2(i,j),0);
    vec4 b = texelFetch(skyTex,ivec2(i+1,j),0);
    return mix(a,b,f);
}
vec4 ridge(vec3 ray) {
    float col = clamp(895.5+atan(ray.x,ray.z)*(1792.0/3.144),1.0,1789.99);
    int i = int(col);
    float f = fract(col);
    float height = ray.y/length(ray.xz);
    if (height > 0.74) { return vec4(-1.0); }
    for (int j = 0; j < 6; j++) {
        vec4 a = texelFetch(foldTex,ivec2(i,j),0);
        vec4 b = texelFetch(foldTex,ivec2(i+1,j),0);
        vec4 bounds = mix(a,b,f);
        for (int k = 0; k < 4; k++) {
            if (height > bounds[k]) { continue; }
            int line = j*32+k*8;
            vec4 prev = ridgeAt(i,line,f);
            for (int u = 1; u <= 8; u++) {
                int y = line+u;
                vec4 next = ridgeAt(i,y,f);
                if (next.x >= height) {
                    float w = sat((height-prev.x)/max(0.000001,next.x-prev.x));
                    return vec4(col,float(y-1)+w,mix(prev.zw,next.zw,w));
                }
                prev = next;
            }
        }
    }
    return vec4(-1.0);
}

vec3 squall(vec3 ray) {
    float t = tide();
    vec2 wind = vec2(sin(t),cos(t));
    float up = ray.y/max(0.001,length(ray.xz));
    float x = ray.x;
    float glow = bell((x-0.44)*5.98);
    float dusk = bell((up-0.326)*43.11)*glow;
    vec2 p = ray.xz/max(ray.y+0.021,0.104);
    p = p*vec2(2.98,4.716)+vec2(19.3,13.22)+wind*0.249;
    float roll = noise2(p*1.69-0.19*wind);
    float upper = fbm(p+vec2(0.37*roll));
    float lower = fbm(p*1.73+vec2(31.41,17.2)+wind*0.35);
    float cover = upper*0.72+lower*0.28;
    float shadow = fbm(p+vec2(0.16*(0.42-x),0.16)+vec2(0.37*roll));
    float w = cover+1.73*(up-0.385);
    float lip = bell((w-0.404)*22.0)*glow;
    float overcast = smoothstep(0.316,0.533,w);
    vec3 openSky = vec3(0.116,0.197,0.372)+vec3(3.11,0.847,0.183)*dusk;
    vec3 cloud = mix(vec3(0.119,0.209,0.394),vec3(0.009,0.017,0.061),smoothstep(0.277,0.717,cover+0.19*(shadow-0.5)));
    float bounce = (0.163+0.496*sat(0.84-shadow))*dusk+0.41*lip;
    return mix(openSky,cloud+vec3(1.61,0.522,0.132)*bounce,overcast);
}
vec3 vista(vec3 ray) {
    vec4 hit = ridge(ray);
    if (hit.x < 0.0) { return squall(ray); }
    int i = int(hit.x);
    int j = min(191,int(hit.y));
    float f = fract(hit.x);
    float r = ridgeDistance(hit.y);
    float stepZ = ridgeDistance(float(j+1))-ridgeDistance(float(j));
    float dz = (ridgeAt(i,j+1,f).y-ridgeAt(i,j,f).y)/stepZ;
    float side0 = ridgeAt(i+1,j,f).y-ridgeAt(i-1,j,f).y;
    float side1 = ridgeAt(i+1,j+1,f).y-ridgeAt(i-1,j+1,f).y;
    float dx = mix(side0,side1,fract(hit.y))/(r*(6.288/1792.0));
    vec2 dir = normalize(ray.xz);
    vec2 grad = -dx*vec2(dir.y,-dir.x)-dz*dir;
    vec3 n = normalize(vec3(grad.x,1.0,grad.y));
    vec3 p = camera()+ray*(r/length(ray.xz));
    float rock = fbm(vec2(p.x+0.53*p.z,p.y*0.77));
    float drift = 0.307*sin(tide());
    float mist = fbm(vec2(p.x*0.092+p.z*0.033+drift,p.y*0.431+0.11*cos(tide())));
    float snow = smoothstep(0.82,1.064,0.0063*p.y+0.379*rock+0.321*n.y)*(1.0-smoothstep(-0.132,0.16,ray.x));
    vec3 blue = mix(vec3(0.012,0.026,0.057),vec3(0.049,0.091,0.176),hit.z);
    vec3 crag = mix(blue,vec3(0.186,0.33,0.478),snow)*(0.63+0.42*n.y+0.54*(rock-0.46));
    float fog = smoothstep(0.392,0.671,mist)*bell(13.1*(ray.y-0.25+0.13*(mist-0.5)));
    float haze = sat(0.00264*r+0.69*fog);
    vec3 twilight = vec3(0.13,0.23,0.416)+vec3(0.522,0.181,0.114)*bell((ray.x-0.423)*7.73)*bell((ray.y-0.306)*20.4);
    return mix(crag,twilight,haze*0.48)+vec3(0.084,0.142,0.226)*fog;
}

vec4 stoneAt(vec2 texel) {
    vec2 p = clamp(texel,vec2(0.0),vec2(766.999));
    ivec2 i = ivec2(p);
    vec2 f = fract(p);
    vec4 low = mix(texelFetch(stoneTex,i,0),texelFetch(stoneTex,i+ivec2(1,0),0),f.x);
    vec4 high = mix(texelFetch(stoneTex,i+ivec2(0,1),0),texelFetch(stoneTex,i+ivec2(1,1),0),f.x);
    return mix(low,high,f.y);
}
vec4 mineral(vec2 q) {
    return stoneAt(abs(fract(q*0.179)*2.0-vec2(1.0))*767.0);
}

vec4 reliefAt(vec2 texel) {
    vec2 p = clamp(texel,vec2(0.0),vec2(958.999,430.999));
    ivec2 i = ivec2(p);
    vec2 f = fract(p);
    vec4 low = mix(texelFetch(ashlarTex,i,0),texelFetch(ashlarTex,i+ivec2(1,0),0),f.x);
    vec4 high = mix(texelFetch(ashlarTex,i+ivec2(0,1),0),texelFetch(ashlarTex,i+ivec2(1,1),0),f.x);
    return mix(low,high,f.y);
}
float cutDepth(vec2 start, vec2 velocity, float rate, float span) {
    float last = 0.0;
    float h = reliefAt(start).x;
    for (int k = 1; k <= 8; k++) {
        float d = span*float(k)*0.125;
        float gap = reliefAt(start+velocity*d).x-rate*d;
        if (gap < 0.0) { return mix(last,d,h/(h-gap)); }
        last = d;
        h = gap;
    }
    return last;
}

vec3 lampAt(float j) {
    float a = swing(j);
    return lantern(j)-vec3(sin(a),cos(a),0.0)*0.379;
}
vec3 hue() { return vec3(1.0,0.331,0.061); }
vec3 lit(vec3 p, vec3 n, vec3 ray, vec3 albedo, float wet, float metal) {
    vec3 r = reflect(ray,n);
    float rim = pow(sat(1.0+dot(n,ray)),3.0);
    vec3 sky = vec3(0.255,0.396,0.682)*(0.591+0.311*n.y);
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
        vec3 gold = hue()*(1.71*flame(j)/(0.139+s+0.073*s*s));
        c += gold*(albedo*sat(dot(key,n))+vec3(shine*(0.391+1.31*wet+0.19*metal)));
    }
    vec3 street = vec3(-4.29,2.45,2.67)-p;
    float invD = 1.0/(0.48+dot(street,street));
    vec3 soft = hue()*lamps*invD;
    c += soft*(albedo*(0.45+1.21*sat(dot(n,normalize(street))))+vec3(0.071*rim));
    vec3 slit = vec3(1.041,2.841,11.69)-p;
    c += hue()*(0.317*wet+0.41*metal)*pow(sat(dot(r,normalize(slit))),23.0)*bell(slit.x*0.77);
    return c;
}

vec4 solidsAt(vec3 eye, vec3 ray, float limit, vec3 record) {
    vec3 hit = record;
    if (hit.y<0.0) {
        if (ray.y>0.0) {
            vec3 slot = eye+ray*((11.97-eye.z)/max(ray.z,0.0001));
            if (abs(slot.x-1.041)<0.109 && slot.y<4.29) { return vec4(vec3(1.347,0.453,0.073)*bell((slot.y-3.51)*1.39),limit); }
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
        float rain = smoothstep(0.469,0.744,m.x+0.182*s.w);
        vec3 wick = glass*(0.32+5.93*core+0.277*rain)*(1.0-0.87*smoothstep(0.59,0.914,lip));
        float pane = min(frame.x,frame.z);
        float fret = 1.0-smoothstep(0.033,0.067,abs(pane-0.55+0.15*st.y));
        return vec4(wick*flame(j)*(1.0-0.567*fret),hit.x);
    }
    if (key == 3.0) {
        vec2 pos = vec2(p.z, p.y);
        vec3 h = vec3(0.0, 0.0, 1.0);
        vec3 j = vec3(0.0, 1.0, 0.0);
        if (abs(n.y) > 0.9) { pos = p.zx; j = vec3(1.0, 0.0, 0.0); }
        if (abs(n.z) > 0.9) { pos = p.xy; h = vec3(1.0, 0.0, 0.0); }
        if (abs(n.y)>0.9) { pos.y += 4.73-8.33*step(0.0,pos.y); }
        if (abs(n.z)>0.9) { pos.x += 5.21; }
        vec2 stoneloc = vec2(28.0,81.0)+pos*70.0;
        vec2 velocity = vec2(dot(h,ray),dot(j,ray))*70.0;
        float rate = max(0.13,-dot(normal,ray));
        float span = min(min(0.061/rate,hit.z),limit-hit.x);
        float retreat = cutDepth(stoneloc,velocity,rate,span);
        hit.x += retreat;
        p += ray*retreat;
        stoneloc += velocity*retreat;
        vec4 stone = reliefAt(stoneloc);
        vec2 stepUV = vec2(0.894,0.0);
        vec2 chisels = vec2(reliefAt(stoneloc+stepUV).x-reliefAt(stoneloc-stepUV).x,
                            reliefAt(stoneloc+stepUV.yx).x-reliefAt(stoneloc-stepUV.yx).x);
        float mortar = stone.y;
        float seed = stone.w;
        float seed2 = fract(seed*7.41);
        float moss = stone.z;
        vec2 spot = (stoneloc-vec2(28.0,81.0))/70.0;
        m = mineral(spot*0.67);
        s = mineral(spot*3.19);
        vec2 g = chisels*32.61+vec2(s.x-0.50,s.y-0.49)*0.891;
        n = normalize(n+g.x*h+g.y*j);
        vec3 darkGranite = vec3(0.042, 0.044, 0.056);
        vec3 paleGranite = vec3(0.268, 0.27, 0.289);
        vec3 lichenTint = vec3(0.24, 0.23, 0.17);
        albedo = mix(darkGranite, paleGranite, sat(s.x * 0.75 + m.y * 0.65 - 0.42 + 0.42 * seed));
        albedo = mix(albedo, lichenTint, smoothstep(0.62, 0.88, seed2 * 0.6 + m.z * 0.4) * 0.35);
        albedo = mix(albedo, vec3(0.166, 0.221, 0.016) * (0.55 + 1.15 * sq(s.y)), moss * (0.571+0.416*weather));
        float splashDark = 0.52 + 0.48 * smoothstep(level() + 0.05, level() + 0.85, p.y);
        ao = (0.281 + 0.719 * mortar) * (0.489 + 0.671 * seed) * (0.51 + 0.78 * s.w) * splashDark;
        wet = sat((m.x - 0.38) * 2.5 + 0.48 + 0.32 * normal.y + 0.28 * (s.w - 0.5) + (1.0 - splashDark) * 0.7);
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
        float shade = bell((p.x+4.461)*3.77)*smoothstep(0.681,0.921,p.y);
        c *= 1.0-0.19*shade;
        if (p.x>3.91) {
            float runoff = smoothstep(0.41,0.78,mineral(vec2(p.z*0.81,p.y*0.138)).z);
            float side = smoothstep(1.32,3.17,p.y+runoff);
            c += vec3(0.091,0.129,0.168)*side*(0.39+0.72*s.x)*sat(0.48+n.y);
            c = mix(c,vec3(0.107,0.124,0.017)*(0.24+1.31*s.y),0.69*side*runoff);
            float crossLight = bell((p.y-1.539)*0.957)*bell((p.z-8.47)*0.421);
            c += hue()*lamps*crossLight*(0.049+0.211*runoff)*sq(s.w+0.671*sat(n.y));
        }
        if (normal.y>0.9) {
            float puddle = smoothstep(0.414,0.56,0.51*m.x+0.41*m.y+0.13*s.y);
            c *= 0.68-0.331*puddle;
            vec3 forward = reflect(ray,normalize(vec3(0.33*(s.y-0.5),1.0,0.48*(m.y-0.5))));
            for (int k = 0; k<3; k++) {
                vec3 keyDir = normalize(lampAt(float(k))-p);
                float d = dot(keyDir,forward);
                c += hue()*(0.156*pow(sat(d),69.71)+1.581*pow(sat(d),191.1))*puddle;
            }
            float heat = bell((p.x+3.61)*3.1)*smoothstep(3.16,7.871,p.z);
            c += vec3(0.021,0.039,0.061)*puddle+hue()*lamps*heat*puddle*sq(s.w)*0.876;
            c *= 1.0-0.51*bell((p.x+3.428)*2.5)*bell((p.z-3.965)*2.43);
        } else {
            float leak = sq(sat((p.z-1.17)/8.71))*bell((p.y-1.611)*0.97);
            c += hue()*lamps*(0.041+0.381*s.w)*leak*sq(sat(m.y+s.x-0.571));
        }
    }
    if (key<3.0 && p.z>10.49) {
        float wetEdge = exp(-min(max(edge.x,edge.y),min(max(edge.y,edge.z),max(edge.z,edge.x)))*73.0);
        c += vec3(0.011,0.018,0.029)*(0.19+1.41*m.z+1.784*wetEdge);
        float runnel = bell((p.y-1.645-1.311*floor((p.y-0.994)/1.311))*23.1);
        c += vec3(0.081,0.126,0.162)*runnel*(0.24+0.83*s.x)*wet;
    }
    if (p.z>11.37) {
        float crack = abs(p.x-1.041);
        c += hue()*(1.89*bell(crack*43.0)+0.163*bell(crack*6.1))*bell((p.y-3.451)*1.631);
    }
    return vec4(c,hit.x);
}

// Each lintel has its own lip. The lowest outlets feed the wave
// surface and the ballistic particles with the same launch conditions.
vec4 spill(int k, int tier) {
    float wing = 1.0;
    if (k%2==0) { wing = -1.0; }
    float along = 0.834-0.097*wing+0.057*float(tier);
    if (k>=2) { along = 2.42+0.118*wing; }
    if (k>=4) { along = 1.418+0.137*wing; }
    if (k>=6) { along = 2.891+0.051*wing; }
    float lip = 0.703-0.134*float(tier);
    float angle = 0.213+0.011*pressure+0.0017*sin(2.0*tide());
    float y = 1.645+1.311*float(tier);
    float x = 1.041+wing*(0.009+0.021*pressure+cos(angle)*along-sin(angle)*lip);
    float z = 11.97-sin(angle)*along-cos(angle)*lip;
    float v = 0.094+pressure*(0.097+0.063*sin(17.91*float(k)));
    if (tier==0) { v = 0.428+pressure*(0.514+0.257*sin(17.91*float(k))); }
    if (k==8) { x = 1.041; z = 11.281; y = 2.471; }
    return vec4(x,y,z,v);
}
vec4 outlet(int k) { return spill(k,0); }

// Vertical noise is periodic in flight time. The water speeds up
// under gravity and every filament passes continuously through wrap.
float ribbon(float x, float y, float cycle) {
    vec2 p = vec2(x,y);
    vec2 a = floor(p);
    vec2 b = a+vec2(1.0);
    a.y -= cycle*floor(a.y/cycle);
    b.y -= cycle*floor(b.y/cycle);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}
vec3 cascade(vec3 eye, vec3 ray, vec4 hit) {
    if (ray.z < 0.01 || eye.z + hit.w * ray.z < 8.77) { return hit.rgb; }
    float slope = ray.y / ray.z;
    float mistCloud = 0.0;
    float veilAcc = 0.0;
    float threadAcc = 0.0;
    vec3 c = hit.rgb;
    float curT = tide();
    float midZ = 10.932;
    float guide = eye.y+slope*(midZ-eye.z);
    if (guide > 4.52+abs(slope) || guide < level()-0.29-abs(slope)) { return c; }
    for (int strand = 0; strand < 19; strand++) {
        int tier = 0;
        int k = strand;
        if (strand >= 9) { tier = 1; k = strand-9; }
        if (strand >= 13) { k += 2; }
        if (strand >= 15) { tier = 2; k = strand-15; }
        if (strand >= 17) { k += 4; }
        float floorY = level();
        if (tier>0) { floorY = 0.334+1.311*float(tier); }
        if (tier>0 && (guide < floorY-abs(slope)-0.071 || guide > floorY+1.393+abs(slope))) { continue; }
        if (tier==0 && guide>2.48+abs(slope)) { continue; }
        vec4 p = spill(k,tier);
        float id = float(strand);
        float a = p.w*slope;
        float h = p.y-eye.y-slope*(p.z-eye.z);
        float disc = a*a+19.62*h;
        if (disc <= 0.0) { continue; }
        float t = (a+sqrt(disc))/9.81;
        float z = p.z-p.w*t;
        float d = (z-eye.z)/ray.z;
        float y = p.y-4.905*t*t;
        if (t<=0.0 || d<0.0 || d>hit.w) { continue; }
        float fallSpread = 0.094*t;
        if (tier==0) { fallSpread = 0.274*t; }
        float span = 0.436+fallSpread+0.104*cos(id*5.31);
        if (k>5) { span = 0.097+fallSpread; }
        if (k==2 || k==3) { span += 0.132; }
        float x = (eye.x+ray.x*d-p.x)/span;
        if (abs(x)>2.4) { continue; }
        float wavelet = 0.043*sin(6.11*x+id+curT*3.0)+0.019*sin(22.31*x+4.0*curT);
        floorY += wavelet;
        if (y<floorY) { continue; }
        float aboveWater = (y - floorY) * 1.91;
        float puff = noise2(vec2(x * 2.4 + 0.24 * sin(curT * 2.0 + id), aboveWater * 3.8 + 0.48 * cos(curT * 3.0)));
        float mistStrength = 1.0;
        if (tier>0) { mistStrength = 0.31; }
        mistCloud += mistStrength*bell(aboveWater * (1.35 - 0.92 * puff)) * bell(x * 0.72) * (0.27 + 0.73 * puff);

        float u = x+0.023*sin(13.17*t+id+2.0*curT)+0.041*t*cos(3.0*curT+7.87*x);
        float bank = 1.0-smoothstep(0.061,1.09,abs(u));
        float lane = 12.4*u+id*17.44;
        float fall = t*0.431-fract(time);
        float run = ribbon(lane*0.763,fall*11.0,11.0);
        float spine = noise2(vec2(lane*0.591,id+1.314*t));
        float thread = ribbon(lane*1.67+0.461*run,fall*19.0,19.0);
        float drops = ribbon(lane*2.17+0.38*thread,fall*53.0,53.0);
        float env = bank*(0.064+0.936*smoothstep(0.397,0.723,spine+0.371*(run-0.5)));
        float splash = bell((y-2.87)*6.71)*step(3.319,p.y)+bell((y-1.57)*5.44)*step(2.117,p.y);
        float aerated = smoothstep(0.312,0.773,0.54*thread+0.46*run+0.29*(spine-0.49));
        float spray = smoothstep(floorY,floorY+0.061,y);
        veilAcc += env*(0.023+0.167*aerated+0.123*t)*spray;
        threadAcc += env*(0.079*aerated+0.263*sq(thread)+0.931*pow(drops,5.0)+0.178*exp(-9.17*t))*spray;
        float crash = (1.0-smoothstep(0.0,0.157,y-floorY))*bank;
        float lip = (1.0-smoothstep(0.0,0.043,p.y-y))*bank;
        threadAcc += (crash*0.51+lip*0.641)*sq(drops+0.21*thread);
        float shelf = bell((y-floorY)*13.71)*bank;
        threadAcc += shelf*(0.239+0.467*sq(drops))*(0.41+0.74*run);
        mistCloud += 0.693*shelf*(0.41+thread);
        mistCloud += splash*bell(x*1.061)*puff*0.431+0.453*crash*(0.36+run);
    }
    vec3 mistTint = vec3(0.29, 0.45, 0.63) + hue() * 0.12 * lamps;
    float along = eye.x+ray.x*(midZ-eye.z)/ray.z;
    vec3 bounced = hue()*lamps*bell((along-1.041)*1.31)*bell((guide-2.731)*1.417);
    vec3 outCol = mix(c+0.126*bounced, mistTint, sat(veilAcc * 0.68 + mistCloud * 0.253));
    outCol += vec3(0.84, 0.98, 1.24) * sat(threadAcc);
    return outCol;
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

vec2 basinUV(vec2 p) { return p*40.0+vec2(196.0,18.0); }

// Clip to the wave slab, skip dry blocks, then solve the bilinear
// interface in the traversed cells, including tangential crests.
float contact(vec3 eye, vec3 ray) {
    if (ray.y >= -0.01) { return 121.0; }
    float d = (eye.y-level()-0.121)/(-ray.y);
    float end = (eye.y-level()+0.121)/(-ray.y);
    vec2 inv = vec2(1.0)/max(abs(ray.xz),vec2(0.0000001));
    vec2 side = vec2(step(0.0,ray.x),1.0);
    vec2 v = 40.0*ray.xz;
    for (int k = 0; k < 224; k++) {
        if (d > end+0.0001) { break; }
        vec3 p = eye+ray*d;
        vec2 uv = basinUV(p.xz);
        if (uv.x < 0.0 || uv.x >= 383.0 || uv.y < 0.0 || uv.y >= 511.0) { break; }
        float high = texelFetch(crestTex,ivec2(uv*0.125),0).x;
        vec2 nextBlock = abs(side-fract(uv*0.125))*inv;
        float skip = 0.2*min(nextBlock.x,nextBlock.y);
        if (p.y+ray.y*skip > high) {
            d += skip+0.000003;
            continue;
        }
        vec2 a = fract(uv);
        vec2 nextCell = abs(side-a)*inv;
        float span = 0.025*min(nextCell.x,nextCell.y);
        vec4 h = texelFetch(cornersTex,ivec2(uv),0);
        float bend = h.w-h.z-h.y+h.x;
        vec2 grad = vec2(h.y-h.x,h.z-h.x);
        float c = p.y-h.x-dot(a,grad)-bend*a.x*a.y;
        if (c <= 0.0) { return d; }
        float b = ray.y-dot(v,grad)-bend*(v.x*a.y+v.y*a.x);
        float disc = b*b+4.0*bend*v.x*v.y*c;
        if (disc >= 0.0) {
            float denom = sqrt(disc)-b;
            if (denom*span >= 2.0*c) { return d+2.0*c/max(0.0000001,denom); }
        }
        d += span+0.000003;
    }
    return 121.0;
}

vec4 waterAt(vec2 texel) {
    vec2 p = clamp(texel,vec2(0.0),vec2(382.999,510.999));
    ivec2 i = ivec2(p);
    vec2 f = fract(p);
    vec4 low = mix(texelFetch(basinTex,i,0),texelFetch(basinTex,i+ivec2(1,0),0),f.x);
    vec4 high = mix(texelFetch(basinTex,i+ivec2(0,1),0),texelFetch(basinTex,i+ivec2(1,1),0),f.x);
    return mix(low,high,f.y);
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float dist = contact(eye,ray);
    vec3 record = primary(eye,ray,dist);
    if (record.y >= 0.0 || dist >= 121.0) {
        vec4 hit = solidsAt(eye,ray,dist,record);
        return vec4(sparkle(eye,ray,hit),hit.a);
    }
    vec3 p = eye+ray*dist;
    vec2 texel = basinUV(p.xz);
    vec4 current = waterAt(texel);
    vec2 e = vec2(0.92,0.0);
    vec2 slope = vec2(waterAt(texel+e).x-waterAt(texel-e).x,waterAt(texel+e.yx).x-waterAt(texel-e.yx).x);
    float t = tide();
    float wash = current.y;
    float foam = current.z;
    float curl = current.w;
    vec4 small = mineral(p.xz*vec2(1.14,3.19)+vec2(0.23*cos(t),0.43*sin(t))+vec2(0.149*curl));
    slope += (small.xy-vec2(0.5))*(0.029+0.019*wash);
    vec3 n = normalize(vec3(-slope.x,0.046,-slope.y));
    vec3 r = reflect(ray,n);
    float horizon = smoothstep(-0.181,0.033,r.y);
    r.y = max(0.001,r.y);
    r = normalize(r);
    vec4 mirrorHit = solidsAt(p,r,91.0,trace(p,r,91.0));
    vec3 sky = sparkle(p,r,mirrorHit);
    float f = 0.12+0.84*pow(sat(1.0+dot(n,ray)),4.4);
    vec3 basinBody = mix(vec3(0.003,0.021,0.039),vec3(0.008,0.105,0.139),sat(0.43*curl+0.316*wash));
    vec3 water = mix(basinBody,sky,horizon*f*0.944);
    water += vec3(0.018,0.163,0.208)*wash*(0.087+0.422*curl);
    float lace = bell(20.6*(small.x+0.286*small.z+foam*0.069-0.705));
    float bubbles = sat(foam*(0.21+1.29*small.x+1.19*small.w+0.911*lace));
    water = mix(water,vec3(0.62,0.82,0.94)*(0.59+0.41*small.y),bubbles);
    water += vec3(0.65,0.82,0.98)*wash*pow(sat(dot(r,normalize(vec3(0.31,0.33,1.0)))),84.0);
    float slit = (1.041-p.x)/max(0.12,11.97-p.z);
    float fire = 2.61*bell(18.1*(r.x-slit*r.z))*bell(3.72*(r.y-0.317));
    for (int j = 0; j < 3; j++) {
        vec3 key = normalize(lampAt(float(j))-p);
        fire += flame(float(j))*pow(sat(dot(key,r)),62.0);
        float x = p.x+max(0.0,9.1-p.z)*r.x;
        fire += 1.047*bell(5.291*(x+1.711-0.76*float(j)))*bell(3.9*(r.y-0.37));
    }
    water += hue()*lamps*fire*(0.067+2.167*small.x*small.w)*(1.0-bubbles);
    return vec4(water,dist);
}

void main() { fragColor = draw(v_texCoord); }

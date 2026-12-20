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
uniform float sag;
uniform float sunrise;
uniform float overgrowth;
uniform float haze;
uniform float enamel;
uniform float swing;
uniform highp sampler2D karstTex;
uniform highp sampler2D groveTex;
uniform highp sampler2D maskTex;
uniform highp sampler2D ridgeTex;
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
    for (int i = 0; i < 5; i++) {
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
float wrap(float v, float per) { return per*fract(v/per+0.5)-0.5*per; }
float bell(float v) { return exp(-v*v); }
float lineHeight(float z) {
    float x = wrap(z-10.0,48.0)/24.0;
    return (x*x-1.0)*(1.171+0.511*sag);
}
vec3 camera() {
    float z = 48.0*fract(travel);
    float t = cycle();
    return vec3(-2.031+0.17*sin(3.0*t)+0.191*(approach-0.5),lineHeight(z)-3.041+(altitude-0.5)*1.1,z);
}
vec3 viewRay(vec2 uv) {
    float t = cycle();
    float tall = 1.0-smoothstep(0.69,1.59,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.157*resolution.x);
    p = turn(p,0.023*sin(3.0*t+0.431)+0.009*cos(t));
    vec2 yz = turn(vec2(p.y,1.11-0.32*tall),0.117+0.037*sin(2.0*t+0.171)+0.031*tall);
    vec2 xz = turn(vec2(p.x,yz.y),-0.067-0.17*(approach-0.5)-0.071*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.277,0.042+0.073*sunrise,1.0)); }

vec4 field(vec2 p) {
    vec2 q = vec2(clamp(p.x*10.66666667+511.5,0.0,1022.99),p.y*10.66666667-0.5);
    vec2 f = fract(q);
    int k = int(q.x);
    int m = (int(floor(q.y))+512)%512;
    int n = (m+1)%512;
    vec4 a = mix(texelFetch(karstTex,ivec2(k,m),0),texelFetch(karstTex,ivec2(k+1,m),0),f.x);
    vec4 b = mix(texelFetch(karstTex,ivec2(k,n),0),texelFetch(karstTex,ivec2(k+1,n),0),f.x);
    return mix(a,b,f.y);
}
float rock(vec3 p) {
    vec4 m = field(p.xz);
    float ledge = 0.131*sin(1.647*p.y+11.11*m.z)+0.0691*sin(4.17*p.y+13.1*m.w);
    float a = m.x+ledge+min(0.0,0.0571*(p.y+14.0));
    float b = p.y-m.y;
    return max(a,b)+0.31*max(0.0,0.791-abs(a-b));
}
float trace(vec3 eye, vec3 ray) {
    float t = 0.49;
    float low = t;
    for (int i = 0; i < 101; i++) {
        vec3 p = eye+t*ray;
        if (p.y > 7.71 || abs(p.x)>47.91 || p.y < -39.0 || t>88.0) { break; }
        float d = rock(p);
        if (d <= 0.007) {
            for (int j = 0; j < 6; j++) {
                float m = (t+low)*0.5;
                if (rock(eye+ray*m) > 0.007) { low = m; } else { t = m; }
            }
            return t;
        }
        low = t;
        t += clamp(d*0.447,0.037+0.0017*t,3.71);
    }
    return 117.0;
}
vec3 limestone(vec3 p, vec3 ray, float depth) {
    float e = 0.027+0.00137*depth;
    vec3 v = vec3(e,0.0,0.0);
    vec3 a = vec3(rock(p+v),rock(p+v.yxy),rock(p+v.yyx));
    vec3 b = vec3(rock(p-v),rock(p-v.yxy),rock(p-v.yyx));
    vec3 n = normalize(a-b+vec3(0.00001));
    vec4 m = field(p.xz);
    vec2 q = vec2(p.x+abs(wrap(p.z,48.0))*0.771,p.y);
    float band = fbm(q*vec2(4.71,0.591));
    float grain = fbm(q*8.31);
    float leaf = smoothstep(0.531,0.761,m.w*0.431+0.48*grain+0.17*n.y+0.213*band+0.219*overgrowth-0.121);
    float fissure = smoothstep(0.29,0.551,m.z*0.31+band*0.43+grain*0.21);
    vec3 base = mix(vec3(0.041,0.031,0.023),vec3(0.71,0.557,0.431),fissure);
    vec3 green = mix(vec3(0.009,0.027,0.021),vec3(0.117,0.311,0.023),smoothstep(0.29,0.711,grain));
    base = mix(base,green,leaf);
    float lit = sat(dot(n,sun()));
    float occl = sat(1.171*rock(p+sun()*0.911));
    float rim = sq(1.0-sat(dot(-ray,n)));
    vec3 ambient = vec3(0.171,0.349,0.441)*(0.271+0.41*n.y+0.511*grain);
    vec3 direct = vec3(3.717,1.611,0.477)*(lit+0.11*leaf+0.11*rim)*occl;
    vec3 col = (direct+ambient)*base*(0.21+1.31*grain);
    float moss = smoothstep(0.311,0.711,grain+0.29*band-0.137);
    float breakup = noise2(q*27.71);
    vec3 stain = vec3(0.161,0.231,0.023)*sq(moss)*sq(breakup)*leaf;
    float glint = pow(sat(dot(reflect(ray,n),sun())),33.0);
    col += (stain+glint*vec3(0.917,0.611,0.213))*(1.0-smoothstep(17.0,39.0,depth));
    return col;
}
vec3 vista(vec3 ray) {
    float t = cycle();
    vec2 q = ray.xy/max(ray.z,0.29);
    float d = length(ray-sun());
    vec3 disk = vec3(21.71,13.31,4.73)*(1.0-smoothstep(0.008,0.011,d));
    vec3 fire = vec3(2.711,0.731,0.17);
    vec2 st = vec2(q.x,1.41*q.y)+0.0371*vec2(sin(t),cos(t));
    float f = fbm(st*4.271);
    float g = fbm(st*17.31+vec2(7.0));
    float clouds = f*0.69+g*0.31;
    vec3 c = mix(vec3(1.217,0.39,0.127),vec3(0.171,0.279,0.347),smoothstep(0.013,0.617,d));
    c += fire*bell(8.711*d)+fire*0.41*bell(q.y*6.11);
    vec3 cloud = mix(vec3(0.117,0.101,0.131),vec3(0.811,0.591,0.451),sat(1.871-2.47*clouds));
    float opacity = smoothstep(0.281,0.517,clouds)*smoothstep(0.017,0.151,q.y);
    c = mix(c,cloud,opacity)+fire*bell((clouds-0.397)*21.3)*opacity*bell(d*3.371);
    c += disk;
    for (int i = 0; i < 6; i++) {
        float id = float(i);
        float u = clamp(q.x*291.0+1023.5,0.0,2046.99);
        float height = mix(texelFetch(ridgeTex,ivec2(int(u),i),0).x,texelFetch(ridgeTex,ivec2(int(u)+1,i),0).x,fract(u));
        float coast = height-q.y;
        vec3 tint = vec3(0.291,0.331,0.361)+fire*0.31*bell(2.7*d);
        vec3 rockTint = mix(tint,vec3(0.019,0.091,0.093),0.31+0.101*id);
        c = mix(c,mix(rockTint,tint,sat(0.81*coast*11.7)),smoothstep(0.0,0.003,coast));
    }
    return c;
}
vec3 air(vec3 eye, vec3 ray, vec3 c, float depth) {
    float d = length(ray-sun());
    float t = cycle();
    vec3 sky = mix(vec3(0.141,0.267,0.319),vec3(0.971,0.491,0.273),bell(2.71*d));
    vec3 col = mix(c,sky,1.0-exp(-0.0051*max(0.0,depth-6.0)*haze));
    float shafts = noise2(vec2(43.0*(ray.x+0.411*ray.y)+0.14*sin(t),17.0));
    float through = bell(3.211*d)*(0.71+0.67*shafts);
    for (int i = 0; i < 5; i++) {
        float k = 5.0-float(i);
        float u = k*14.31;
        if (depth < u-7.0 || (eye.y+ray.y*u)>17.0) { continue; }
        vec3 p = eye+ray*u;
        float drape = bell((p.y+13.711+4.71*sin(k))*0.117);
        vec2 coord = vec2(p.x*0.0731+4.91*k,0.171*p.y)+0.21*vec2(sin(t+k),cos(t));
        float f = 0.49*noise2(coord)+0.271*noise2(coord*2.21)+0.139*noise2(coord*4.71)+0.071*noise2(coord*9.81);
        float density = smoothstep(0.341,0.611,f)*drape*smoothstep(u-7.0,u+7.0,depth);
        vec3 mist = mix(vec3(0.137,0.291,0.319),vec3(0.681,0.717,0.691),sat(1.511*f-0.271));
        mist += vec3(1.611,0.671,0.311)*through;
        col = mix(col,mist,haze*density*0.71);
    }
    float len = 1.0-exp(-0.016*depth);
    col += vec3(1.717,0.681,0.171)*len*(0.11+0.72*sunrise)*(through*0.29+1.117*bell(9.71*d));
    return col;
}

float limb(vec3 p, vec3 ray, vec3 axis) {
    vec3 b = axis-ray*dot(axis,ray);
    return sat(dot(b,p)/max(0.000001,dot(b,b)));
}
vec4 groveShade(vec3 eye, vec3 ray, vec4 bg) {
    if (ray.z <= 0.0) { return bg; }
    vec2 qdir = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 tile = clamp(ivec2(floor((qdir+vec2(1.0))*vec2(32.0,24.0))),ivec2(0),ivec2(63,47));
    vec4 result = bg;
    float layerDepth = bg.a;
    for (int k = 0; k < 4; k++) {
        vec4 bits = texelFetch(maskTex,tile+ivec2(k*64,0),0);
        for (int ch = 0; ch < 3; ch++) {
            uint data = uint(bits[ch]);
            if (data==0u) { continue; }
            for (int j = 0; j < 15; j++) {
                if (data == 0u) { break; }
                int tree = int(floatBitsToUint(float(data & (~data + 1u))) >> 23u)-127;
                data = data & (data-1u);
                int index = k*45+ch*15+tree;
                vec4 a = texelFetch(groveTex,ivec2(index%90,index/90),0);
                vec3 p = (vec3(eye.xy,0.0)-a.xyz)/a.w;
                vec3 center = vec3(0.0,0.57,0.0)-p;
                float d = dot(center,ray);
                if (d<0.0 || length(center-ray*d)>0.917 || (d-1.0)*a.w > result.a) { continue; }
                float id = float(index%90);
                float lean = 0.133*sin(id*53.11);
                if (id < 7.0) { lean = 0.631; }
                vec3 axis = vec3(lean,0.997,0.0);
                float s = limb(p,ray,axis);
                float nearest = result.a/a.w;
                vec3 col = vec3(0.011,0.013,0.007);
                vec3 v = p-axis*s;
                float t = -dot(v,ray);
                if (length(v+t*ray)<0.031-0.023*s) { nearest = min(nearest,t); }
                for (int i = 0; i < 6; i++) {
                    float b = float(i);
                    float z = id*17.71+b*2.39;
                    float h = 0.39+0.107*b;
                    vec3 delta = vec3(sin(z),0.27+0.171*cos(17.0*z),cos(z))*(0.341-0.041*b);
                    vec3 off = p-axis*h;
                    float u = limb(off,ray,delta);
                    vec3 stem = off-u*delta;
                    float along = -dot(ray,stem);
                    if (along < nearest && length(stem+ray*along) < 0.017-0.01*u) {
                        nearest = along;
                        col = vec3(0.019,0.017,0.013);
                    }
                    vec3 scale = vec3(1.0,2.371,1.0);
                    vec3 oc = (off-delta)*scale;
                    vec3 dir = ray*scale;
                    float mid = -dot(oc,dir)/dot(dir,dir);
                    float span = 0.297-0.021*b;
                    vec3 hit = oc+dir*mid;
                    float r = length(hit)/span;
                    if (r > 1.21 || mid > nearest+span) { continue; }
                    vec2 q = vec2(hit.x+hit.z*0.31,hit.y)/span+vec2(z,b);
                    float leaf = noise2(q*7.3);
                    float twig = noise2(q*21.17);
                    float wd = 0.59+0.57*leaf+0.071*twig;
                    if (r > wd) { continue; }
                    float depth = mid-span*sqrt(max(0.0,wd*wd-r*r))/length(dir);
                    if (depth >= nearest) { continue; }
                    nearest = depth;
                    float light = sat(0.21+(hit.y-hit.x)*1.71+0.39*(twig-0.5)+0.27*(leaf-0.5));
                    vec3 bark = vec3(0.004,0.021,0.019)+vec3(0.071,0.11,0.021)*light;
                    col = bark+vec3(0.531,0.391,0.041)*sq(light)*twig;
                }
                float depth = nearest*a.w;
                if (depth <= 0.0 || depth >= result.a-0.0001) { continue; }
                float amount = 1.0-smoothstep(49.0,71.0,depth);
                vec3 tint = vec3(0.091,0.217,0.221)+vec3(0.811,0.411,0.171)*bell(3.17*length(ray-sun()));
                col = mix(col,tint,1.0-exp(-0.013*max(depth-7.0,0.0)));
                result = vec4(mix(result.rgb,col,amount),depth);
                layerDepth = mix(bg.a,depth,amount);
            }
        }
    }
    return vec4(result.rgb,layerDepth);
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float dist = trace(eye,ray);
    vec3 fog = vec3(0.0);
    if (dist > 50.99 || abs(eye.x+dist*ray.x)>38.99) { fog = vista(ray); }
    vec3 col = fog;
    if (dist < 90.0) {
        vec3 p = eye+ray*dist;
        float fade = max(smoothstep(51.0,88.0,dist),smoothstep(39.0,47.0,abs(p.x)));
        col = mix(limestone(p,ray,dist),fog,fade);
        dist = mix(dist,117.0,fade);
    }
    vec4 result = groveShade(eye,ray,vec4(col,dist));
    return vec4(air(eye,ray,result.rgb,result.a),result.a);
}

void main() { fragColor = draw(v_texCoord); }

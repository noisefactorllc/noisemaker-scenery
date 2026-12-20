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
uniform highp sampler2D worldTex;
uniform highp sampler2D stoneTex;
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



float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

vec3 expose(vec3 c) {
    vec3 light = max(c,vec3(0.0));
    float peak = max(light.r,max(light.g,light.b));
    float y = dot(light,vec3(0.24,0.68,0.08));
    float hot = smoothstep(1.2,6.0,y);
    vec3 x = mix(light,vec3(y),0.26*hot);
    vec3 film = x*(x+vec3(0.046))/(x*(x+vec3(0.25))+vec3(0.32));
    vec3 colorGain = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}

float tide() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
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

// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 7; k++) {
        float z = float(k)*2.45+1.5;
        float dist = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        float span = 0.56+0.04*z;
        vec2 flow = (p-(vec2(1.3*sin(t+z),0.56*cos(t*2.0+z))))/span+vec2(z*17.0);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id,hashCell(cell+vec2(3.0,27.0)));
        vec2 delta = fract(flow)-vec2(0.5)-(shift-vec2(0.5))*0.65;
        delta += vec2(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        float blur = 0.0024*abs(dist-6.0*focus-1.2);
        float rad = (0.0027+0.004*id+blur+dist*0.00074)/span;
        float r = dot(delta,delta)/sq(rad);
        float shine = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3(0.47,0.531,0.671)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*motes;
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

vec3 mooring() { return vec3(-3.079,0.819,3.243); }

float davit(vec3 p) {
    float r = length(p.xz);
    float shaft = max(r-0.217,abs(p.y-0.331)-0.337);
    float collar = length(vec2(r-0.211,p.y-0.639))-0.091;
    float cap = max(r-0.237,abs(p.y-0.619)-0.107);
    float foot = max(r-0.291,abs(p.y-0.071)-0.051);
    float plinth = max(max(abs(p.x),abs(p.z))-0.319,abs(p.y-0.024)-0.051);
    return min(min(shaft,collar),min(cap,min(foot,plinth)))-0.009;
}
vec4 moorAt(vec3 ray, vec4 hit) {
    vec3 post = mooring();
    vec3 origin = camera()-post;
    vec3 rel = origin-vec3(0.0,0.361,0.0);
    float mid = -dot(rel,ray);
    vec3 m = rel+ray*mid;
    if (dot(m,m)>0.431 || mid-0.66>hit.w) { return hit; }
    float d = mid-0.66;
    for (int j = 0; j<19; j++) {
        if (d>=hit.w || d>mid+0.66) { break; }
        vec3 pos = origin+ray*d;
        float h = davit(pos);
        if (h<0.0011) {
            vec3 e = vec3(0.003,0.0,0.0);
            vec3 n = normalize(vec3(davit(pos+e)-davit(pos-e),davit(pos+e.yxz)-davit(pos-e.yxz),davit(pos+e.zyx)-davit(pos-e.zyx))+vec3(0.000001));
            vec4 s = mineral(pos.xy*2.43+pos.zy);
            float corrosion = smoothstep(0.47,0.71,0.671*s.x+0.331*s.w+0.131*s.y);
            vec3 albedo = mix(vec3(0.029,0.031,0.027),vec3(0.511,0.211,0.043),corrosion);
            n = normalize(n+0.23*(s.xyz-vec3(0.5)));
            vec3 c = lit(pos+post,n,ray,albedo,1.0,1.0);
            c *= 0.47+0.53*smoothstep(0.0,0.37,abs(pos.y-0.291));
            return vec4(c,d);
        }
        d += h;
    }
    return hit;
}
vec4 canopy(vec3 ray, vec4 bg) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    float nearest = bg.a;
    vec3 normal = vec3(0.0,1.0,0.0);
    vec3 point = vec3(0.0);
    vec3 tangent = vec3(0.0);
    int kind = -1;
    for (int i = 0; i < 18; i++) {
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
                    if (hit < nearest) {

                        vec3 p = camera()+ray*hit;
                        if ((i>=13 && (k%4)!=0) || (i>=5 && i<13 && k%3==0)) {
                            vec4 detail = mineral((p.xy+p.z*vec2(0.531,-0.271))*4.91);
                            if (h<0.961*w*w && detail.y+0.37*detail.w<0.571) { continue; }
                        }
                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = p;
                        tangent = normalize(axis);
                        kind = 0;
                        if (i>=3) { kind = 1; }
                        if (i>=5) { kind = 2; }
                        if (i>=5 && k%3==0) { kind = 3; }
                        if (i>=13) { kind = 4; }
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }
    vec4 s = mineral(point.xy*7.31+point.zx);
    vec3 baseColor = vec3(0.671,0.351,0.191);
    float iron = 0.0;
    if (kind==1) { baseColor = vec3(0.047,0.031,0.027); iron = 1.0; }
    if (kind==2) { baseColor = vec3(0.37,0.261,0.039); }
    if (kind==3) { baseColor = vec3(0.491,0.111,0.119); }
    if (kind==4) { return vec4(vec3(0.007,0.011,0.023)*(s.x+0.471*normal.y+0.391),nearest); }
    vec3 light = lit(point,normal,ray,baseColor,0.27+0.41*iron,iron);
    float twine = 0.71+0.31*sin(516.71*dot(point,tangent));
    if (kind!=0) { twine = 0.871; }
    return vec4(light*twine*(0.49+0.91*s.w),nearest);
}

vec3 sprayAt(vec3 ray, float depth) {
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    float sum = 0.0;
    if (depth*ray.z+camera().z<7.811 || ray.y>0.0) { return vec3(0.0); }
    for (int i = 18; i<27; i++) {
        vec4 words = texelFetch(binsTex,cell+ivec2(56*i,0),0);
        if (dot(vec4(1.0),words)<0.5) { continue; }
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j < 20; j++) {
                if (bits==0u) { break; }
                int k = 20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 a = texelFetch(woodTex,ivec2(k,2*i),0);
                float d = dot(a.xyz,ray);
                if (d>=depth || a.w<=0.0001) { continue; }
                vec3 delta = ray*d-a.xyz;
                float f = dot(delta,delta)/sq(a.w);
                if (f<1.0) { sum += sq(1.0-f); }
            }
        }
    }
    return vec3(0.41,0.681,1.11)*(1.0-exp(-sum*0.831));
}
vec4 kernel(float f) {
    float g = 1.0-f;
    return vec4(-0.5*f*g*g, g*(1.0+f*(1.0-1.5*f)), f*(1.0+g*(1.0-1.5*g)), -0.5*g*f*f);
}
vec4 reconstruct(vec2 uv) {
    ivec2 size = ivec2(textureSize(worldTex,0));
    vec2 p = uv*vec2(size)-vec2(0.5);
    ivec2 base = ivec2(floor(p));
    vec4 wx = kernel(fract(p.x));
    vec4 wy = kernel(fract(p.y));
    vec3 v = vec3(0.0);
    vec3 hi = vec3(0.0);
    vec3 lo = vec3(100.0);
    for (int j = 0; j < 4; j++) {
        for (int i = 0; i < 4; i++) {
            ivec2 pos = clamp(base+ivec2(i-1,j-1),ivec2(0),size-ivec2(1));
            vec3 c = texelFetch(worldTex,pos,0).rgb;
            if (i > 0 && i < 3 && j > 0 && j < 3) {
                lo = min(lo,c);
                hi = max(hi,c);
            }
            v += c*wx[i]*wy[j];
        }
    }
    float z = texelFetch(worldTex,clamp(ivec2(p+vec2(0.5)),ivec2(0),size-ivec2(1)),0).a;
    return vec4(clamp(v,lo,hi),z);
}
vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = reconstruct(uv);
    vec3 ray = viewRay(uv);
    sampleColor = canopy(ray,moorAt(ray,sampleColor));
    vec3 radiance = sampleColor.rgb+sprayAt(ray,sampleColor.a)+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

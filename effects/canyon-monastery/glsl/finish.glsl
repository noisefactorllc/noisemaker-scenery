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
uniform float erosion;
uniform float lamps;
uniform float sunlight;
uniform float haze;
uniform float motes;
uniform float focus;
uniform highp sampler2D worldTex;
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

float tau() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tau();
    float z = 4.17*approach-2.577;
    return vec3(-1.297+0.571*(travel-0.5)-0.307*z+0.131*sin(2.0*t),1.701+0.671*altitude+0.056*sin(8.0*t),z);
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.67,1.49,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.241);
    p = turn(p,0.019*sin(2.0*t)-0.016*cos(t));
    vec2 yz = turn(vec2(p.y,0.949-0.316*tall),0.017+0.121*(0.5-altitude)+0.043*cos(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.131-0.134*(travel-0.5)-0.219*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 7; k++) {
        float z = float(k)*2.45+1.5;
        float dist = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        float span = 0.47+0.027*z;
        vec2 flow = (p-(vec2(0.73*sin(t+z),0.39*cos(2.0*t+z))))/span+vec2(z*17.0);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id,hashCell(cell+vec2(3.0,27.0)));
        vec2 delta = fract(flow)-vec2(0.5)-(shift-vec2(0.5))*0.65;
        delta += vec2(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        float blur = 0.00089*abs(dist-6.0*focus-1.2);
        float rad = (0.0027+0.004*id+blur+dist*0.00074)/span;
        float r = dot(delta,delta)/sq(rad);
        float shine = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3(1.783,0.591,0.071)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*motes;
}

float faceX(float z) { return 4.331-0.307*z; }
vec3 keyLight() { return normalize(vec3(-0.761,0.441,0.681)); }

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

vec4 scree(vec3 eye, vec3 ray, vec4 background, float t) {
    if (ray.y > 0.036 || ray.x < -0.71 || ray.x > 0.83) { return background; }
    vec4 result = background;
    vec3 ground = eye+ray*background.a;
    float occlusion = 1.0;
    float visible = 1.0;
    for (int i = 0; i < 15; i++) {
        float id = float(i);
        float seed = hashCell(vec2(id,13.0));
        float rand = hashCell(vec2(id,27.0));
        float z = 1.82+0.64*id+0.411*rand;
        float h = clamp(floor((z-4.617)/0.483),0.0,6.0)*0.149;
        float edge = -3.651-0.419*rand+0.361*seed;
        float x = faceX(z)+edge-0.071;
        float r = 0.131+0.279*seed;
        if (i == 2 || i == 6) { r = 0.531; x -= 0.311; }
        if (i == 0) { r = 0.59; }
        vec3 center = vec3(x,h-0.211*r,z);
        vec3 rel = ground-center;
        vec3 radial = rel-dot(rel,keyLight())*keyLight();
        float shadeMask = smoothstep(-0.17,0.13,-dot(rel,keyLight()));
        float castShade = (1.0-smoothstep(0.513,1.36,dot(radial,radial)/(r*r)))*shadeMask;
        occlusion = min(occlusion,1.0-0.631*castShade);
        float nearZ = center.z-eye.z;
        if (nearZ < -r || nearZ > result.a*ray.z+1.7) { continue; }
        vec3 delta = eye+ray*nearZ/max(0.04,ray.z)-center;
        if (abs(delta.x) > 2.86*r || abs(delta.y) > 0.97+1.69*r) { continue; }
        vec3 origin = eye-center;
        float a = (rand-0.5)*1.71;
        vec3 q = vec3(turn(origin.xy,a),origin.z);
        vec3 v = vec3(turn(ray.xy,a),ray.z);
        vec3 width = vec3(0.911,0.491+0.371*rand,1.231)*r;
        // Chamfered blocks, split at a second oblique fracture plane.
        vec3 inv = sign(v)/max(abs(v),vec3(0.000001));
        vec3 b = -q*inv;
        vec3 e = abs(inv)*width;
        vec3 f = b-e;
        vec3 g = b+e;
        float lo = max(f.x,max(f.y,f.z));
        float hi = min(g.x,min(g.y,g.z));
        if (hi >= lo && lo > 0.0 && lo < result.a) {
            vec3 norm = vec3(0.0,0.0,-sign(v.z));
            if (lo == f.x) { norm = vec3(-sign(v.x),0.0,0.0); }
            else if (lo == f.y) { norm = vec3(0.0,-sign(v.y),0.0); }
            for (int j = 0; j < 4; j++) {
                float l = 1.571*float(j)+seed;
                vec3 axis = normalize(vec3(cos(l),0.911,sin(l)));
                float den = dot(axis,v);
                float cut = (r*(0.67+0.211*rand)-dot(axis,q))/(den+0.000001);
                if (den < 0.0 && cut > lo) { lo = cut; norm = axis; }
                if (den > 0.0) { hi = min(hi,cut); }
            }
            if (hi >= lo && lo < result.a) {
                vec3 p = eye+ray*lo;
                vec2 uv = vec2(p.x+0.711*p.z,p.y+0.271*p.z);
                float k = fbm(uv*vec2(7.61,24.71));
                float du = noise2(uv*171.711);
                vec3 n = normalize(vec3(turn(norm.xy,-a),norm.z)+vec3(k-0.5,du-0.5,0.0)*0.611);
                float ao = smoothstep(-0.217,0.21,p.y-h);
                float lit = sat(dot(n,keyLight()));
                vec3 albedo = mix(vec3(0.091,0.021,0.013),vec3(0.83,0.451,0.291),smoothstep(0.161,0.87,k+0.231*(du-0.5)));
                vec3 col = albedo*(vec3(0.461,0.253,0.241)+vec3(2.16,1.13,0.611)*lit*sunlight)*(0.62+0.38*ao);
                result = vec4(col,lo);
                visible = 0.0;
            }
        }
    }
    vec3 solid = result.rgb-visible*(1.0-occlusion)*background.rgb;
    // Back to front, after all opaque intersections are known.
    for (int i = 14; i >= 0; i--) {
        float id = float(i);
        float seed = hashCell(vec2(id,13.0));
        float rand = hashCell(vec2(id,27.0));
        float z = 1.82+0.64*id+0.411*rand;
        float h = clamp(floor((z-4.617)/0.483),0.0,6.0)*0.149;
        float edge = -3.651-0.419*rand+0.361*seed;
        float x = faceX(z)+edge-0.071;
        float r = 0.131+0.279*seed;
        if (i == 2 || i == 6) { r = 0.531; x -= 0.311; }
        if (i == 0) { r = 0.59; }
        vec3 center = vec3(x,h-0.211*r,z);
        float nearZ = center.z-eye.z;
        if (nearZ <= 0.0 || nearZ >= result.a*ray.z) { continue; }
        vec3 delta = eye+ray*nearZ/max(0.04,ray.z)-center;
        if (abs(delta.x) > 0.931+0.711*r || abs(delta.y) > 0.97+1.69*r) { continue; }
        float stalk = nearZ/max(0.04,ray.z);
        if (stalk > 0.071 && stalk < result.a && delta.y > 0.051 && delta.y < 0.881) {
            vec2 root = delta.xy-vec2(0.719*r+0.161,0.051);
            float s = root.x/max(0.091,root.y)-0.171*root.y*sin(t*2.0+id);
            float stem = floor(14.0*s);
            float lengthY = (0.191+0.291*hashCell(vec2(stem,id)))*bell(0.981*s);
            float d = abs(fract(14.0*s)-0.5)*max(0.091,root.y);
            float blade = (1.0-smoothstep(0.014,0.037+0.009*stalk,d))*(1.0-smoothstep(lengthY-0.041,lengthY,root.y));
            vec3 hay = mix(vec3(0.119,0.039,0.007),vec3(1.31,0.671,0.237),sat(root.y*1.43));
            solid = mix(solid,hay,0.89*blade);
        }
    }
    return vec4(solid,result.a);
}
// Swifts bank on different thermals. Project each pair of tapered,
// articulated wings through the same ray as the terrain.
vec3 flock(vec3 eye, vec3 ray, vec4 scene, float t) {
    if (ray.y < -0.061 || ray.x > 0.043 || scene.a < 14.0) { return scene.rgb; }
    float m = 0.0;
    for (int i = 0; i < 23; i++) {
        float k = float(i);
        float id = hashCell(vec2(k,34.0));
        float phase = t+1.93*id+0.097*k;
        float z = 26.13+6.11*sin(phase)+9.031*id;
        vec3 pos = vec3(-13.17+4.73*cos(phase)+2.631*cos(3.61*k),9.51+2.31*sin(2.0*phase+1.21*k)+1.71*cos(0.71*k),z);
        float d = (z-eye.z)/max(ray.z,0.05);
        if (d > scene.a) { continue; }
        vec2 q = (eye+ray*d-pos).xy;
        if (dot(q,q) > 0.751) { continue; }
        q = turn(q,sin(phase+k)*0.941)/(0.69+0.371*id);
        float u = abs(q.x)*2.137;
        float flap = 0.19*sin(8.0*t+6.21*id);
        float wing = abs(q.y-u*(flap+0.24-0.24*u))-0.057*(1.0-u);
        float hull = length(vec2(q.x*1.87,q.y))-0.096;
        float aa = d/max(resolution.y,120.0);
        float body = min(hull,max(wing,u-1.0));
        m = max(m,1.0-smoothstep(-aa,aa,body));
    }
    return mix(scene.rgb,vec3(0.059,0.031,0.049),m);
}
vec4 draw(vec2 uv) {
    vec4 field = reconstruct(uv);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float t = tau();
    vec4 layer = scree(eye,ray,field,t);
    vec3 c = flock(eye,ray,layer,t);
    vec3 radiance = c+scatter(eye,ray,layer.a,t);
    float grain = (hashCell(floor(uv*resolution))-0.5)*0.016;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

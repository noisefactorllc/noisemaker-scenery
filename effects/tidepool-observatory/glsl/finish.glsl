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
uniform highp sampler2D worldTex;
uniform highp sampler2D reefTex;
uniform highp sampler2D maskTex;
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

float tauTime() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = tauTime();
    return vec3(1.671*(travel-0.5)+0.091*cos(2.0*t),0.641+0.417*altitude+0.037*sin(2.0*t),1.191*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = tauTime();
    float narrow = 1.0-smoothstep(0.69,1.47,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.231);
    vec2 yz = turn(vec2(film.y,1.061-0.071*narrow),0.021+0.067*(altitude-0.371)+0.003*(approach-0.5)-0.079*narrow);
    vec2 xz = turn(vec2(film.x,yz.y),0.181*(travel-0.5)-0.211*narrow);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 center() { return vec3(1.721,2.173,7.293); }
vec3 solar() { return normalize(vec3(-0.649,0.057,1.0)); }
float seaLevel() { return 0.079*(tide-0.5)+0.013*sin(tauTime()*2.0); }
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

vec3 reef(vec3 eye, vec3 ray, vec4 scene) {
    float closest = scene.a;
    vec2 slope = ray.xy/(abs(ray.xy)+vec2(max(0.00001,ray.z)));
    ivec2 tile = clamp(ivec2(floor((slope+vec2(1.0))*vec2(26.0,21.0))),ivec2(0),ivec2(51,41));
    int winner = -1;
    float lateral = 0.0;
    float along = 0.0;
    vec3 n = vec3(0.0);
    for (int g = 0; g<14; g++) {
        vec4 words = texelFetch(maskTex,tile+ivec2(g*52,0),0);
        if (dot(words,vec4(1.0))<0.5) { continue; }
        for (int i = 0; i<4; i++) {
            uint bits = uint(words[i]);
            for (int j = 0; j<20; j++) {
                if (bits==0u) { break; }
                int k = g*80+i*20+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits=bits&(bits-1u);
                vec4 o = texelFetch(reefTex,ivec2(k,0),0);
                vec4 a = texelFetch(reefTex,ivec2(k,1),0);
                if (g==13) {
                    vec4 roll = texelFetch(reefTex,ivec2(k,3),0);
                    vec3 up = cross(roll.xyz,a.xyz);
                    vec3 q = eye-o.xyz;
                    float u0 = 0.5+dot(q,a.xyz)/o.w;
                    float du = dot(ray,a.xyz)/o.w;
                    float sag = 4.0*roll.w;
                    float aa = sag*du*du;
                    float bb = dot(ray,up)-du*(a.w+sag-2.0*sag*u0);
                    float cc = dot(q,up)-u0*(a.w+sag-sag*u0);
                    float disc = bb*bb-4.0*aa*cc;
                    if (disc<0.0) { continue; }
                    float high = -0.5*(bb+(2.0*step(0.0,bb)-1.0)*sqrt(disc));
                    for (int z = 0; z<2; z++) {
                        float t = high/max(0.00000001,aa);
                        if (z==1) {
                            if (abs(high)<0.00000001) { continue; }
                            t = cc/high;
                        }
                        if (t<0.001 || t>=closest) { continue; }
                        float s = u0+t*du;
                        if (s<=0.0 || s>=1.0) { continue; }
                        float swell = sin(s*3.14159);
                        float phase = float(k-1040)*1.731+tauTime();
                        float width = 0.0029*(1.0-s)+0.029*sq(swell)*(0.91+0.071*sin(19.0*s+phase));
                        float curl = 0.027*sin(6.31*s+phase)*s;
                        float across = dot(q+ray*t,roll.xyz)-curl;
                        if (abs(across)>width) { continue; }
                        float slope = (a.w+sag-2.0*sag*s)/o.w;
                        vec3 face = normalize(up-a.xyz*slope);
                        float local = across/width;
                        float fold = 0.41*local+0.31*cos(9.113*s+phase)+0.211*sin(3.0*local);
                        n = normalize(face+roll.xyz*fold);
                        if (dot(n,ray)>0.0) { n = -n; }
                        lateral = local;
                        along = s;
                        closest = t;
                        winner = k;
                    }
                    continue;
                }
                if (o.z>eye.z+ray.z*closest+0.17) { continue; }
                vec3 p = eye-o.xyz;
                float scale = o.w/a.w-1.0;
                vec3 u = p+a.xyz*(scale*dot(p,a.xyz));
                vec3 v = ray+a.xyz*(scale*dot(ray,a.xyz));
                float h = 1.0/dot(v,v);
                float m = -dot(u,v)*h;
                vec3 foot = u+m*v;
                float disc = sq(o.w)-dot(foot,foot);
                if (disc<=0.0) { continue; }
                float t = m-sqrt(disc*h);
                if (t<0.0 || t>=closest) { continue; }
                winner=k;
                closest=t;
                vec3 pos = u+t*v;
                along=dot(a.xyz,pos)/o.w;
                n=normalize(pos+a.xyz*(scale*dot(a.xyz,pos)));
            }
        }
    }
    if (winner<0) { return scene.rgb; }
    vec3 p = eye+closest*ray;
    vec3 r = reflect(ray,n);
    vec3 g = normalize(center()-p);
    float kind = texelFetch(reefTex,ivec2(winner,2),0).w;
    float wet = 0.57+0.43*noise2(p.xz*79.0);
    float lamp = pow(sat(dot(g,r)),29.0);
    float stripe = 0.79+0.21*cos(along*37.3);
    float glow = bell((r.y-0.57)*11.11)*sq(wet);
    vec3 c = vec3(0.017,0.021,0.057)*stripe+vec3(0.179,0.251,0.411)*glow;
    if (kind==0.0) { c += vec3(0.091,0.077,0.041)*bell((along-0.631)*31.11); }
    if (kind==1.0) {
        float lip = 1.0-smoothstep(0.731,0.911,along);
        c = vec3(0.517,0.419,0.319)*lip*(0.31+0.69*sat(n.y))*stripe*wet;
    }
    if (kind==3.0) {
        float light = sat(0.39+0.49*dot(n,g));
        float trans = sat(-dot(g,n));
        float midrib = bell(lateral*11.91);
        float edge = smoothstep(0.711,0.971,abs(lateral));
        float vein = sq(sat(cos(91.0*along-7.19*abs(lateral))));
        vec3 leaf = mix(vec3(0.019,0.021,0.003),vec3(0.117,0.091,0.011),light);
        c = leaf*(0.731+0.31*wet+0.171*vein)+vec3(0.211,0.317,0.419)*glow;
        c += vec3(0.117,0.073,0.011)*(0.517*midrib+0.619*edge+1.19*trans)*ember;
    }
    c += vec3(2.171,0.719,0.111)*lamp*ember;
    c += vec3(0.311,0.179,0.137)*bell(length(r-solar())*5.11);
    float water = 1.0-smoothstep(0.0,0.051,p.y-seaLevel());
    c += vec3(0.013,0.047,0.091)*water;
    return c*wet*(0.511+0.49*sat(along+0.371));
}

vec4 draw(vec2 uv) {
    vec4 c = texelFetch(worldTex,ivec2(uv*vec2(textureSize(worldTex,0))),0);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec3 shell = reef(eye,ray,c);
    vec3 line = center()-eye;
    float t = dot(ray,line);
    float radial = length(line-ray*t);
    float glow = exp(-3.91*radial)*smoothstep(t-2.1,t-0.217,c.a);
    shell += vec3(0.37,0.139,0.017)*glow*ember;
    float grit = hashCell(floor(uv*resolution))-0.5;
    return vec4(clamp(expose(shell)+vec3(grit*0.011),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

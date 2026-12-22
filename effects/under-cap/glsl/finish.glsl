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
uniform float filaments;
uniform float fluting;
uniform float spread;
uniform float undulation;
uniform float transmission;
uniform float dew;
uniform float veil;
uniform float focus;
uniform float aperture;
uniform float drift;
uniform highp sampler2D worldTex;
uniform highp sampler2D beadsTex;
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

float phase() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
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

vec3 camera() {
    float t = phase();
    float z = (approach-0.5)*1.131;
    return vec3(-0.133+0.761*(travel-0.5)+0.117*sin(2.0*t),0.611+0.381*altitude-0.091*cos(t),z);
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    float tall = 1.0-smoothstep(0.67,1.439,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.271*resolution.x);
    p = turn(p,0.033*sin(t+0.171)+0.013*cos(2.0*t));
    vec2 yz = turn(vec2(p.y,0.891-0.151*tall),-0.177+0.077*(altitude-0.5)-0.041*cos(t));
    vec2 xz = turn(vec2(p.x,yz.y),-0.043-0.171*tall-0.091*(0.5-travel));
    return normalize(vec3(xz.x,yz.x,xz.y));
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

// Young bracken within the near focal plane. Bend the rachis before
// measuring the individual pinnae and integrate their edges over the pupil.
vec3 frond(vec3 light, vec2 pos, float t, float layer) {
    vec2 p = pos;
    float reach = 0.891+0.041*sin(t+layer);
    p.y -= 0.114*sin(p.x*3.371+layer*0.43)+0.045*sin(t*2.0+p.x*1.871);
    float x = p.x-0.62*abs(p.y)-0.31*p.y*p.y;
    if (x < -0.51 || x > reach+0.09 || abs(p.y)>0.371) { return light; }
    float k = x*11.71+0.31*(2.0*step(0.0,p.y)-1.0);
    float row = floor(k);
    float rand = hashCell(vec2(row+11.0,23.0+2.0*layer+2.0*step(0.0,p.y)-1.0));
    float width = 1.0-smoothstep(0.19,reach,x);
    float span = (0.237+0.147*rand)*width+0.006;
    float u = abs(p.y)/span;
    float offset = fract(k)-0.5+0.077*sin(11.71*u+row);
    float blade = 0.379*(1.0-u*u)*(0.83+0.17*rand);
    float coc = 0.004+0.021*aperture;
    float d = max((abs(offset)-blade)*0.081,abs(p.y)-span);
    float spine = abs(p.y)-0.007*width;
    float mask = 1.0-smoothstep(-coc,coc,min(d,spine));
    mask *= (1.0-smoothstep(0.31,0.371,abs(p.y)))*(1.0-smoothstep(reach-0.041,reach,x))*smoothstep(-0.51,-0.25,x);
    float speck = bell(6.0*offset)*bell((u-0.53)*9.0)*dew;
    float gold = (0.23+0.77*rand)*sat(u)*sat(0.53+offset);
    vec3 col = mix(vec3(0.007,0.011,0.001),vec3(0.311,0.307,0.047),gold);
    col += vec3(0.61,0.479,0.133)*speck;
    float rim = bell(d*57.11)*width;
    col += vec3(0.271,0.217,0.051)*rim*rand;
    float bead = length(vec2(offset*0.071,(u-0.31-0.317*rand)*span));
    float radius = (0.011+0.013*aperture)*sqrt(width);
    float disc = (1.0-smoothstep(0.491*radius,0.003+radius,bead))*sq(rand);
    col += vec3(1.71,1.311,0.71)*disc*dew;
    return mix(light,col,0.997*mask);
}

// Trace both refractions through the bead. The ray leaving the rear
// interface samples the deflected backdrop, retaining off-axis highlights.
vec4 pearl(vec3 eye, vec3 ray, vec4 field, vec2 uv) {
    float best = field.a;
    vec3 n = vec3(0.0);
    float size = 0.0;
    ivec2 tile = ivec2(floor(24.0*ray.xy/max(ray.z,0.01)+vec2(48.0,16.0)));
    if (tile.x < 0 || tile.x >= 96 || tile.y < 0 || tile.y >= 88) { return field; }
    for (int k = 0; k < 3; k++) {
        vec4 words = texelFetch(binsTex,tile+ivec2(96*k,0),0);
        if (dot(words,vec4(1.0)) < 0.5) { continue; }
        for (int c = 0; c < 4; c++) {
            uint bits = uint(words[c]);
            for (int j = 0; j < 14; j++) {
                if (bits == 0u) { break; }
                int i = k*56+c*14+int(log2(float(bits & (0u-bits)))+0.1);
                bits = bits & (bits-1u);
                vec4 bead = texelFetch(beadsTex,ivec2(i,0),0);
                vec3 q = bead.xyz-eye;
                float d = dot(q,ray);
                if (d-bead.w >= best) { continue; }
                vec3 sep = q-d*ray;
                float disc = bead.w*bead.w-dot(sep,sep);
                if (disc < 0.0) { continue; }
                float root = sqrt(disc);
                if (d-root > 0.041 && d-root < best) {
                    best = d-root;
                    n = (-sep-ray*root)/bead.w;
                    size = bead.w;
                }
            }
        }
    }
    if (size <= 0.0 || dew <= 0.001) { return field; }
    vec3 sun = normalize(vec3(-0.617,0.641,0.997));
    vec3 inside = refract(ray,n,0.751);
    vec3 back = n-2.0*dot(n,inside)*inside;
    vec3 outRay = refract(inside,-back,1.33156);
    vec3 reflected = reflect(ray,n);
    vec2 off = (outRay.xy-ray.xy)*min(resolution.y,resolution.x*1.271)/resolution;
    ivec2 edge = ivec2(textureSize(worldTex,0))-ivec2(1);
    vec2 coord = clamp(uv+off*0.143,vec2(0.0),vec2(1.0));
    vec3 through = texelFetch(worldTex,ivec2(coord*vec2(edge)),0).rgb;
    float f = 0.071+0.781*pow(1.0-sat(dot(n,-ray)),3.91);
    vec3 light = mix(0.871*through+vec3(0.091,0.063,0.071),vec3(0.911,0.731,1.311),f);
    light += vec3(8.111,4.31,1.37)*pow(sat(dot(sun,outRay)),19.0);
    light += vec3(11.71,8.31,5.71)*pow(sat(dot(sun,reflected)),23.71);
    light += vec3(1.77,1.141,0.641)*smoothstep(0.91,0.99,reflected.y);
    return vec4(mix(field.rgb,light,smoothstep(0.01,0.471,dew)),best);
}

vec3 spores(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int i = 0; i < 13; i++) {
        float id = float(i);
        float z = 0.671+0.631*id;
        float d = (z-eye.z)/max(ray.z,0.07);
        if (d < 0.17 || d > depth) { continue; }
        vec2 q = eye.xy+d*ray.xy;
        float bank = q.y+q.x*0.53+0.147*sin(1.97*q.x+z+t);
        float stream = bell(2.19*(bank-1.591-0.33*sin(t+z)));
        float size = 0.063+0.103*hashCell(vec2(id,7.0));
        vec2 p = (q+vec2(0.671*cos(t+id),0.29*sin(t+id)+0.071*cos(t+q.x)))/size;
        vec2 cell = floor(p);
        float a = hashCell(cell);
        float b = hashCell(cell+vec2(7.0,31.0));
        vec2 delta = fract(p)-vec2(0.131)-vec2(a,b)*0.741;
        float blur = min(0.061,0.0047*abs(d-2.1-4.71*focus));
        float radius = 0.00139+0.00153*a+blur*0.37;
        float r = length(delta)*size/radius;
        float fade = smoothstep(0.17,0.691,d)*smoothstep(0.0,0.127,depth-d);
        float flicker = 0.461+0.53*sin(4.0*t+71.0*b);
        float weight = (0.019+stream*2.319*bell((ray.x+0.319)*3.71))*fade*sq(flicker)/(1.0+blur*91.71);
        light += mix(vec3(0.761,0.671,1.73),vec3(2.711,1.169,0.31),a)*weight*bell(r);
    }
    return light*drift;
}
vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 src = reconstruct(uv);
    vec4 drop = pearl(camera(),viewRay(uv),src,uv);
    vec3 light = drop.rgb;
    float plane = 2.1+4.71*focus;
    float coc = min(9.0,abs(1.0/max(0.171,src.a)-1.0/plane)*mix(23.71,14.91,smoothstep(9.0,21.0,src.a)))*aperture;
    float w = 1.0;
    ivec2 edge = ivec2(textureSize(worldTex,0))-ivec2(1);
    if (coc > 0.59 && drop.a >= src.a) {
        for (int i = 1; i < 18; i++) {
            float k = float(i);
            vec2 uv2 = vec2(cos(k*2.399963),sin(k*2.399963))*coc*sqrt(k/17.0);
            vec4 nearC = texelFetch(worldTex,clamp(pixel+ivec2(round(uv2)),ivec2(0),edge),0);
            float trust = smoothstep(-0.147,0.0,(nearC.a-src.a)/max(src.a,0.13));
            trust *= 1.0+smoothstep(0.731,2.311,nearC.r)*sat(3.711-src.a);
            light += trust*nearC.rgb;
            w += trust;
        }
    }
    vec3 col = light/w+spores(camera(),viewRay(uv),drop.a,phase());
    vec3 ray = viewRay(uv);
    vec2 q = ray.xy/max(0.07,ray.z)+0.197*(camera().xy-vec2(-0.13,0.81));
    q *= 1.0-0.09*camera().z;
    if (q.x < 0.13 && q.y > 0.109) { col = frond(col,turn(q-vec2(-1.171,0.737),0.041),phase(),0.0); }
    if (q.x > -0.13 && q.y < 0.53) { col = frond(col,turn(vec2(1.091,-0.229)-q,0.091),phase(),1.0); }
    return vec4(expose(col),1.0);
}

void main() { fragColor = draw(v_texCoord); }

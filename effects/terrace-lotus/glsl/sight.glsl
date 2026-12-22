#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float glide;
uniform float altitude;
uniform float sunrise;
uniform float mist;
uniform float ripples;
uniform float foliage;
uniform float clouds;
uniform float shimmer;
uniform highp sampler2D landTex;
uniform highp sampler2D ridgeTex;
uniform highp sampler2D rangeTex;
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

vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float season() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = season();
    return vec3(3.71*(glide-0.5)+0.27*sin(t),7.231+1.97*(altitude-0.5)+0.107*cos(t),0.0);
}
vec3 viewRay(vec2 uv) {
    float mobile = 1.0-smoothstep(0.571,1.57,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/max(min(resolution.y,resolution.x*1.21),resolution.x*0.513);
    vec2 yz = turn(vec2(film.y,0.981-0.119*mobile),0.221+0.173*(altitude-0.5)+0.061*mobile);
    vec2 xz = turn(vec2(film.x,yz.y),0.174*(glide-0.5)-0.037*mobile);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float terrace() { return 0.147; }

vec4 profile(int i,float f,int row) {
    vec3 a = texelFetch(landTex,ivec2(i,row),0).xyz;
    vec3 b = texelFetch(landTex,ivec2(i+1,row),0).xyz;
    return vec4(mix(a.xy,b.xy,f),(b.x-a.x)*(638.0/1.497)/a.y,mix(a.z,b.z,f));
}
// In each interval g is affine in z. Clip against the water level and
// the raised outer edge separately. Crossing a boundary under the cap
// gives the vertical face, even if it is thinner than a texel.
vec4 cutStep(vec4 a,vec4 b,float angle,float h,float slope,float lower,float finish) {
    float y = h+slope*a.y;
    float dy = slope*(b.y-a.y);
    float reach = (lower-a.y)/(b.y-a.y);
    float lo = max(0.0,reach);
    float best = min(1.0,(finish-a.y)/(b.y-a.y));
    float dg = b.x-a.x;
    float gx = (a.z+b.z)*0.5;
    float gz = dg/(b.y-a.y)-gx*angle;
    float tufts = a.w+b.w;
    float width = clamp((0.027+0.034*tufts)*length(vec2(gx,gz)),0.0121,0.287);
    float rim = 0.081+0.047*tufts;
    float init = floor(a.x+dg*lo);
    float last = floor(b.x);
    float side = 2.0*step(0.0,dg)-1.0;
    float inv = side/max(abs(dg),0.000001);
    vec4 hit = vec4(finish,0.0,0.0,0.0);
    int count = int(abs(last-init))+1;
    for (int j = 0; j<count; j++) {
        float lev = init+side*float(j);
        float wall = (lev-a.x)*inv;
        float nextWall = wall+inv;
        float crest = wall+width*inv;
        float start = max(lo,min(wall,nextWall));
        float stop = min(best,max(wall,nextWall));
        if (start>=best) { break; }
        if (stop<start) { continue; }
        float drop = max(0.0000001,-dy);
        float crossAt = max(start,(y-lev)/drop);
        if (crossAt<=stop && y+dy*crossAt<=lev+0.00003) {
            float kind = 0.0;
            if (y+dy*crossAt<lev-0.0001) { kind = 2.0; }
            hit = vec4(mix(a.y,b.y,crossAt),kind,a.x+crossAt*dg-lev-width,lev);
            best = crossAt;
        }
        float r = max(max(lo,min(wall,crest)),(y-lev-rim)/drop);
        if (r<=min(best,max(wall,crest)) && y+dy*r<=lev+rim+0.00003) {
            float kind = 1.0;
            if (y+dy*r<lev+rim-0.0001) { kind = 2.0; }
            hit = vec4(mix(a.y,b.y,r),kind,a.x+r*dg-lev,lev);
            best = r;
        }
    }
    return hit;
}

vec4 traceSection(float angle,float height,float slope,float lower,float finish) {
    float column = clamp(639.5+angle*(638.0/1.497),0.0,1278.999);
    int i = int(column);
    float f = fract(column);
    float h = height/terrace();
    float v = slope/terrace();
    int begin = max(0,int(log2(lower/2.93)*1.5-0.0001));
    for (int group = begin; group<12; group++) {
        vec4 big = texelFetch(rangeTex,ivec2(i,group),0);
        float endZ = big.z*1.58741;
        if (endZ<lower) { continue; }
        if (v+min(0.0,h/max(big.z,lower))>big.w) { break; }
        if (big.z>finish) { break; }
        float top = mix(big.x,big.y,f);
        if (top+0.251<h+min(v*max(lower,big.z),v*endZ)) { continue; }
        for (int j = 0; j<8; j++) {
            int row = group*8+j;
            vec4 box = texelFetch(ridgeTex,ivec2(i,row),0);
            if (box.w<lower || box.z>finish) { continue; }
            float high = mix(box.x,box.y,f);
            if (high+0.251<h+min(v*max(lower,box.z),v*box.w)) { continue; }
            vec4 a = profile(i,f,row*8);
            for (int k = 1; k<=8; k++) {
                vec4 b = profile(i,f,row*8+k);
                if (b.y>=lower && a.y<finish && floor(max(a.x,b.x))+0.176>=h+min(v*a.y,v*b.y)) {
                    vec4 hit = cutStep(a,b,angle,h,v,lower,finish);
                    if (hit.x<finish) { return hit; }
                }
                a = b;
            }
        }
    }
    return vec4(finish,-1.0,0.0,0.0);
}
float reflectedGrade(vec3 p,vec2 bearing) {
    vec2 wind = vec2(cos(season()),sin(season()));
    float grad = noise2(p.xz*vec2(11.71,39.331)-wind*0.271)-0.5;
    float rip = (0.013+0.023*ripples)/(1.0+p.z*0.081);
    return max(0.0001,-bearing.y+rip*grad);
}
// Store the two geometric depths at output resolution. A water hit
// encodes shore distance in z. On the bank z is the level index.
vec4 draw(vec2 pixel) {
    vec3 eye = camera();
    vec3 ray = viewRay(pixel/resolution);
    vec2 b = ray.xy/ray.z;
    vec4 hit = traceSection(b.x,eye.y,b.y,2.93,729.0);
    float across = 387.0;
    float aux = hit.w;
    if (hit.y==0.0) {
        aux = hit.z;
        if (hit.x<31.0) {
            vec3 p = eye+vec3(b,1.0)*hit.x;
            float up = reflectedGrade(p,b);
            float origin = terrace()*hit.w-hit.x*up;
            across = traceSection(b.x,origin,up,hit.x+max(0.0017,hit.x*0.00007),387.0).x;
        }
    }
    return vec4(hit.x,hit.y,aux,across);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

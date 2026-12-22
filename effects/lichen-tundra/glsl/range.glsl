#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float aurora;
uniform float lichen;
uniform float foliage;
uniform float ripples;
uniform float stars;
uniform highp sampler2D mistTex;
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

float wave() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float cp(float q) { return 6.28318530718*fract(q/24.0); }
float tile(vec2 p, vec2 count) {
    vec2 l = floor(p);
    vec2 f = fract(p);
    f *= f*(vec2(3.0)-2.0*f);
    vec2 a = l-count*floor(l/count);
    vec2 b = a+vec2(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}

float braid(float z) {
    float a = cp(z);
    return 0.497*sin(a*2.0-0.97)+0.307*cos(a*3.0+0.913)-0.533*sin(a-0.56);
}

vec3 camera() {
    float t = wave();
    float z = fract(travel)*24.0;
    float x = 0.617*braid(z+1.33)+2.511*(drift-0.5)+0.147*sin(t);
    float h = 1.313+0.719*(altitude-0.5)+0.079*cos(cp(z)*2.0-1.681);
    return vec3(x,h,z);
}

vec3 viewRay(vec2 uv) {
    float t = wave();
    float tall = 1.0-smoothstep(0.67,1.537,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.211*resolution.x);
    p = turn(p,0.0091*sin(t*2.0+0.37));
    vec2 yz = turn(vec2(p.y,1.031-0.193*tall),0.073+0.097*(altitude-0.51)+0.014*sin(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.026+0.057*tall-0.039*sin(t+0.71)+0.101*(drift-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
float anchor() { return floor(camera().z*32.0); }
vec4 clouds(vec2 p) {
    vec2 uv = fract(p)*640.0-vec2(0.5);
    ivec2 a = (ivec2(floor(uv))+ivec2(640))%ivec2(640);
    ivec2 b = (a+ivec2(1))%ivec2(640);
    vec4 x = texelFetch(mistTex,a,0);
    vec4 y = texelFetch(mistTex,ivec2(b.x,a.y),0);
    vec4 z = texelFetch(mistTex,ivec2(a.x,b.y),0);
    vec4 w = texelFetch(mistTex,b,0);
    vec2 f = fract(uv);
    return mix(mix(x,y,f.x),mix(z,w,f.x),f.y);
}

float arete(vec2 p, vec2 summit, vec2 span, float height) {
    vec2 q = (p-summit)/span;
    q.x += 0.277*q.y+0.093*sin(q.y*6.21);
    q.y += 0.193*sin(2.91*q.x);
    float cone = length(q)*0.47+(abs(q.x)+abs(q.y))*0.439+0.137*q.x+0.059*sin(q.x*7.41)*cos(q.y*8.31);
    return height*max(0.0,1.0-cone);
}

// Radial sections through the mountains in world metres. Store
// angular elevation along the ray, keeping occlusion in depth order.
vec4 draw(vec2 pixel) {
    float theta = (pixel.x/1536.0-0.5)*2.431;
    float r = 22.0+pixel.y*0.57;
    vec3 eye = camera();
    vec2 p = vec2(eye.x,2.937*sin(cp(eye.z)))+r*vec2(sin(theta),cos(theta));
    vec4 warp = clouds(p*0.0113);
    vec2 q = p+3.713*(warp.xy-vec2(0.5));
    float summit = arete(q,vec2(-55.1,71.0),vec2(31.1,23.1),10.93);
    summit = max(summit,arete(q,vec2(-34.1,76.7),vec2(21.67,19.1),10.18));
    summit = max(summit,arete(q,vec2(-21.911,113.3),vec2(16.73,21.0),8.281));
    summit = max(summit,arete(q,vec2(-3.717,71.3),vec2(16.71,17.91),6.33));
    summit = max(summit,arete(q,vec2(11.7,71.07),vec2(23.11,23.97),14.93));
    summit = max(summit,arete(q,vec2(25.3,81.7),vec2(21.57,21.93),15.77));
    summit = max(summit,arete(q,vec2(51.11,82.1),vec2(31.11,27.3),21.19));
    summit = max(summit,arete(q,vec2(-29.1,111.3),vec2(11.113,17.0),6.833));
    summit = max(summit,arete(q,vec2(-11.03,103.3),vec2(11.11,15.0),7.783));
    float valley = 0.063*abs(p.x+0.213*p.y)+0.011*p.y;
    float ridge = 0.067*abs(q.x+0.173*q.y)+1.137*abs(sin(q.x*0.291));
    summit = max(summit,arete(q,vec2(-45.1,69.3),vec2(16.31,23.17),11.717));
    summit = max(summit,arete(q,vec2(19.4,69.7),vec2(16.71,28.1),12.31));
    summit = max(summit,arete(q,vec2(34.1,72.1),vec2(23.1,26.4),13.0));
    float slope = max(valley,0.297*abs(p.x+0.112*p.y)-0.137*p.y);
    slope += 0.387*ridge*smoothstep(19.0,36.0,r);
    float flanks = abs(p.x+0.153*p.y);
    float bank = max(0.0,flanks-5.17)*(0.243+0.029*cos(p.y*0.739));
    float lip = smoothstep(22.0,33.71,r)*(1.0-smoothstep(41.717,53.177,r));
    float hill = bank*lip + smoothstep(22.0,38.0,r)*(0.71+0.389*ridge);
    summit = max(summit,arete(q,vec2(46.1,68.0),vec2(32.3,27.4),15.177));
    float terrain = max(summit,max(hill,0.77*slope*smoothstep(21.0,41.0,r)));
    vec4 rock = clouds(q*0.0531+0.021*warp.xy);
    float crest = 1.0-abs(rock.x*2.0-1.0);
    float detail = 0.869*(warp.z-0.5)+0.53*(warp.w-0.5)+0.61*(crest-0.69)+0.373*(rock.z-0.5)+0.291*(rock.w-0.5);
    float snow = smoothstep(0.173,0.519,r/113.0)*smoothstep(0.0,0.217,summit/21.0);
    terrain += (0.111+sqrt(max(0.0,terrain))*0.381)*detail*(0.37+0.61*snow);
    return vec4((terrain-eye.y)/r,terrain,snow,crest);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

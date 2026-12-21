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
uniform float curtain;
uniform float braid;
uniform float power;
uniform float beacon;
uniform float ripples;
uniform float wind;
uniform float snow;
uniform float focus;
uniform highp sampler2D weatherTex;
uniform highp sampler2D skyTex;
uniform highp sampler2D landTex;
uniform highp sampler2D spursTex;
out vec4 fragColor;

float phaseAngle() {
    return 6.28318530718*fract(time);
}

float zoom() {
    return mix(1.083,1.346,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.211+0.052*altitude)*resolution)*span/resolution.y;
}
float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}


vec4 field(vec2 p) {
    vec2 g = fract(p)*512.0;
    ivec2 i = ivec2(floor(g));
    ivec2 j = (i+ivec2(1)) & ivec2(511);
    vec2 f = fract(g);
    return mix(mix(texelFetch(weatherTex,i,0),texelFetch(weatherTex,ivec2(j.x,i.y),0),f.x),
               mix(texelFetch(weatherTex,ivec2(i.x,j.y),0),texelFetch(weatherTex,j,0),f.x),f.y);
}

vec4 atmosphere(vec2 uv) {
    ivec2 dims = ivec2(textureSize(skyTex,0));
    vec2 q = uv*vec2(dims)-vec2(0.5);
    ivec2 base = ivec2(floor(q));
    vec2 t = fract(q);
    ivec2 hi = dims-ivec2(1);
    ivec2 i = clamp(base,ivec2(0),hi);
    ivec2 j = clamp(base+ivec2(1),ivec2(0),hi);
    return mix(mix(texelFetch(skyTex,i,0),texelFetch(skyTex,ivec2(j.x,i.y),0),t.x),
               mix(texelFetch(skyTex,ivec2(i.x,j.y),0),texelFetch(skyTex,j,0),t.x),t.y);
}

vec3 night(vec2 p, vec2 uv) {
    vec3 sky = mix(vec3(0.042,0.098,0.195),vec3(0.012,0.023,0.051),smoothstep(0.0,0.68,p.y));
    vec3 air = atmosphere(uv).rgb;
    vec2 starPos = (p+vec2(0.08*(travel-0.5),0.0))*126.0;
    vec2 cell = floor(starPos);
    float h = hashCell(cell);
    vec2 delta = (fract(starPos)-vec2(0.105)-0.79*vec2(hashCell(cell+vec2(1.0)),hashCell(cell+vec2(4.0))));
    float b = 0.75+0.25*sin(h*412.0+phaseAngle()*3.0);
    float bright = smoothstep(0.85,1.0,h);
    float d2 = dot(delta,delta);
    float starlight = 1.0/(1.0+0.92*(sky.g+air.g));
    float disc = (1.37+0.91*h)*exp(-72.0*d2);
    vec3 spectral = mix(vec3(0.52,0.80,1.0),vec3(1.0,0.73,0.44),hashCell(cell+vec2(7.0,14.0)));
    sky += spectral*b*bright*bright*starlight*disc;
    if (h>0.998) {
        sky += spectral*b*0.27*starlight*exp(-18.0*d2);
    }
    vec2 moon = p-vec2(min(0.544,0.366+0.215*max(0.0,resolution.x/resolution.y-0.72))-0.06*travel,0.53+0.021*altitude);
    float r = length(moon);
    sky += vec3(0.16,0.36,0.50)*exp(-10.0*r)+vec3(0.81,0.88,0.76)*exp(-32.0*r);
    // Moon dogs appear where the slanting ice crystals refract the crescent.
    vec2 halo = moon*vec2(1.0,1.03);
    float frost = 0.48+field(vec2(halo.x*3.4,halo.y)).r;
    float arc = length(halo);
    float dog = exp(-134.0*abs(halo.y));
    sky += (0.036+0.18*dog)*frost*vec3(exp(-143.0*abs(arc-0.144)),exp(-128.0*abs(arc-0.15)),exp(-121.0*abs(arc-0.156)));
    if (r<0.046) {
        vec2 m = moon/0.044;
        vec3 normal = vec3(m,sqrt(max(0.0,1.0-dot(m,m))));
        vec2 atlas = m/(0.66+normal.z);
        vec3 crater = field(atlas*0.29+vec2(0.34,0.55)).rgb;
        float relief = field(atlas*0.083+vec2(0.4,0.6)).r;
        float light = dot(normal,normalize(vec3(0.84,-0.18,0.07)));
        float shelf = smoothstep(0.375,0.52,0.52*relief+0.48*crater.r);
        // Project crater bowls onto the sphere, so rims narrow towards
        // the limb. The sunward lip and the far interior catch opposite light.
        float rimLight = 0.0;
        for (int j = 0; j<2; j++) {
            float k = float(j);
            vec2 grid = atlas*(3.69+6.5*k)+vec2(7.83,18.15);
            vec2 tile = floor(grid);
            float rock = hashCell(tile);
            vec2 center = vec2(hashCell(tile+vec2(58.0)),hashCell(tile+vec2(124.0)));
            vec2 rel = fract(grid)-vec2(0.5)-0.26*(center-vec2(0.5));
            float size = 0.071+0.212*rock;
            float range = length(rel);
            float d = (range-size)/size;
            float facing = dot(rel,vec2(0.965,0.263))/max(0.001,range);
            float ridge = exp(-23.0*d*d)-0.79*exp(-14.0*(d+0.44)*(d+0.44));
            rimLight += ridge*facing*(0.22-0.092*k)*smoothstep(0.03,0.21,rock);
        }
        float maria = smoothstep(0.27,0.71,0.36*crater.r+0.64*relief);
        float day = max(0.0,light+smoothstep(-0.14,0.09,light)*(rimLight+0.27*(crater.r-0.48)));
        float mineral = 0.095+0.36*maria+0.14*shelf+0.31*crater.r+0.08*crater.b;
        vec3 earthshine = vec3(0.032, 0.088, 0.165) * max(0.05, mineral + 0.42 * rimLight);
        vec3 lunar = earthshine + vec3(2.85, 3.06, 3.38) * sqrt(day) * mineral;
        lunar += vec3(0.46, 0.66, 0.86) * exp(-7.5 * normal.z);
        float moonEdge = 1.0 - smoothstep(0.042, 0.045, r);
        sky = mix(sky, lunar, moonEdge);
    }
    // Aurora and ice crystals scatter light in front of the lunar disc.
    sky += air;
    // A brief meteor shower. The luminous head travels down the same
    // path as its fading wake. Each event dies before its phase wraps.
    if (p.y>0.25) {
        for (int j = 0; j<4; j++) {
            float k = float(j);
            float id = hashCell(vec2(k,86.0));
            float age = fract(fract(time)+0.286*k+0.09*id);
            if (age>=0.086) { continue; }
            float t = age/0.086;
            float flash = smoothstep(0.0,0.17,t)*(1.0-smoothstep(0.43,1.0,t));
            vec2 start = vec2(0.67-0.337*k+0.05*(0.5-travel),0.692-0.058*id);
            vec2 path = vec2(-0.34-0.17*id,-0.218-0.10*id);
            vec2 relative = p-start-path*t;
            vec2 forward = normalize(path);
            float tail = -dot(relative,forward);
            float off = abs(dot(relative,vec2(-forward.y,forward.x)));
            float burn = exp(-460000.0*dot(relative,relative));
            float streak = exp(-950.0*off-24.0*abs(tail))*smoothstep(-0.001,0.003,tail);
            sky += vec3(0.57,1.16,1.66)*(burn*4.0+streak*1.8)*flash;
        }
    }
    return sky;
}

vec4 draw(vec2 pixel) {
    vec2 p = projectView(pixel);
    if (p.y < -0.005) { return vec4(0.0,0.0,0.0,36.0); }
    vec3 col = night(p,pixel/resolution);
    float dist = 450.0;
    float ph = phaseAngle();
    vec3 skyFog = vec3(0.231,0.316,0.436);
    float mist = field(p*vec2(0.6,3.0)+vec2(0.05*cos(ph),0.06*sin(ph))).r;
    // Slicing successive ridges gives sharp parallax and fine backlit edges.
    // March the nearest ridges first. Only another antialiased silhouette
    // can contribute once a mountain fills the ray.
    // Frontmost intersection of the piecewise linear profile. A bound
    // skips an entire group only when every endpoint lies below this ray.
    int ix = int(pixel.x);
    int offset = -1;
    for (int band = 0; band < 12; band++) {
        vec4 peaks = texelFetch(spursTex,ivec2(ix,band),0);
        if (max(max(peaks.x,peaks.y),max(peaks.z,peaks.w))<p.y) { continue; }
        offset = 16*band;
        if (peaks.x>=p.y) { break; }
        offset += 4;
        if (peaks.y>=p.y) { break; }
        offset += 4;
        if (peaks.z>=p.y) { break; }
        offset += 4;
        break;
    }
    if (offset>=0) {
        int hit = offset;
        vec4 hi = texelFetch(landTex,ivec2(ix,offset),0);
        for (int i = 1; i<4; i++) {
            if (hi.r>=p.y) { break; }
            hit += 1;
            hi = texelFetch(landTex,ivec2(ix,hit),0);
        }
        int low = max(0,hit-1);
        vec4 lo = texelFetch(landTex,ivec2(ix,low),0);
        float t = clamp((p.y-lo.x)/max(0.000001,hi.x-lo.x),0.0,1.0);
        vec4 contact = mix(lo,hi,t);
        float z = (float(low)+t)/191.0;
        float x = contact.y;
        int left = max(0,ix-1);
        int right = min(int(resolution.x)-1,ix+1);
        vec2 a = mix(texelFetch(landTex,ivec2(left,low),0).xy,texelFetch(landTex,ivec2(left,hit),0).xy,t);
        vec2 b = mix(texelFetch(landTex,ivec2(right,low),0).xy,texelFetch(landTex,ivec2(right,hit),0).xy,t);
        float depth = 0.97+0.68*z-0.065*approach;
        float dx = depth*(b.x-a.x)/max(0.0001,b.y-a.y);
        float dz = 191.0*depth*(hi.x-lo.x)+0.68*p.y-0.68*p.x*dx;
        vec3 faceN = normalize(vec3(-dx,1.0,-dz));
        float aspect = dot(faceN,vec3(0.77,0.61,-0.18));
        float moonFace = smoothstep(-0.32,0.91,aspect);
        vec2 q = vec2(x-0.28*z,p.y*depth+0.57*z);
        float flutes = field(q*vec2(2.35,0.85)+vec2(0.42,0.19)).r;
        vec3 flakes = field(q*vec2(7.4,2.8)+vec2(0.41,0.63)).rgb;
        float couloir = 1.0-abs(2.0*field(q*vec2(4.2,2.21)+vec2(0.13,0.77)).r-1.0);
        float crag = field(q*vec2(16.0,8.2)+vec2(0.29,0.11)).r;
        float snowBias = faceN.y+0.39*couloir+0.24*flutes+0.29*flakes.r+0.18*contact.z+0.17*crag;
        float mantle = smoothstep(1.20,1.42,snowBias);
        vec3 rock = mix(vec3(0.006,0.015,0.036),vec3(0.091,0.129,0.18),moonFace)*(0.55+0.89*crag);
        vec3 powder = mix(vec3(0.081,0.133,0.219),vec3(0.62,0.78,0.92),moonFace);
        vec3 face = mix(rock,powder,mantle*(0.64+0.33*flakes.r));
        float timber = (1.0-smoothstep(0.06,0.16,p.y))*smoothstep(0.24,0.61,contact.z+0.43*contact.w);
        face = mix(face,vec3(0.009,0.024,0.042),timber*0.81);
        float vapor = exp(-p.y*15.0)*(0.21+0.92*mist);
        float stratiform = field(vec2(0.69*x,6.36*p.y)+vec2(0.032*cos(ph),0.031*sin(ph))).r;
        float haze = 0.37*z*z+0.32*vapor+0.83*exp(-34.0*abs(p.y-0.113+0.15*(mist-0.5)))*smoothstep(0.13,0.47,z);
        face = mix(face,skyFog,min(0.88,haze*(0.66+0.71*stratiform)));
        dist = 28.0+132.0*z;
        col = face;
    }

    // As the valley floor emerges from mist the treeline breaks into
    // distinct overlapping spruce crowns held in the same world coordinates.
    if (p.y<0.21) {
        for (int grove = 0; grove<4; grove++) {
            float k = float(grove);
            float pitch = 0.0062+0.0029*k;
            float x = p.x+(0.222+0.029*k)*(travel-0.5);
            float u = x/pitch+19.77*k;
            float salt = hashCell(vec2(317.0+floor(u),223.0+k));
            float section = (floor(u)+0.5-19.77*k)*pitch;
            float rise = smoothstep(0.205,0.767,abs(section));
            float thicket = field(vec2(0.44*section+0.31*k,0.24+0.23*k)).r;
            float y = 0.004+(0.091-0.029*k)*rise+0.063*(thicket-0.47);
            float height = (0.014+0.035*salt)*(0.09+0.91*rise);
            float t = (p.y-y)/height;
            if (t>=1.0 || t< -1.8) { continue; }
            float bough = fract(t*6.0+abs(fract(u)-0.5)*1.4+salt);
            float width = (0.37+0.31*bough)*clamp(1.0-t,0.0,1.0);
            float pine = smoothstep(-0.1,0.11,width-abs(fract(u)-0.5));
            vec3 needle = vec3(0.011,0.024,0.043)*(0.5+salt)+vec3(0.067,0.085,0.119)*bough*max(0.0,t);
            float cover = pine*rise*smoothstep(-1.8,-0.36,t)*smoothstep(0.0,0.084,p.y+0.042);
            col = mix(col,needle,cover*(0.52+0.13*k));
        }
    }
    // Amber beacons mark another settlement against the far waterline.
    if (p.y < 0.044) {
        float x = p.x+0.26*(travel-0.5);
        vec2 cell = vec2(floor(x*213.0),17.0);
        float randomLight = hashCell(cell);
        float shore = field(vec2(x*0.50,0.61)).r;
        float level = 0.004+0.016*shore*shore+0.006*randomLight;
        float lights = smoothstep(0.31,0.58,shore)*smoothstep(0.42,0.91,randomLight);
        float radius = length(vec2((fract(x*213.0)-0.5)/213.0,p.y-level));
        col += vec3(2.1,0.67,0.15)*lights*exp(-870.0*radius);
    }
    return vec4(col,dist);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

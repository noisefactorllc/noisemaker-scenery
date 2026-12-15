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
out vec4 fragColor;

float phaseAngle() {
    return 6.28318530718*fract(time);
}

float zoom() {
    return mix(0.92,1.16,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.277+0.055*altitude)*resolution)*span/resolution.y;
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
    vec3 sky = mix(vec3(0.10,0.30,0.43),vec3(0.004,0.01,0.058),smoothstep(0.0,0.54,p.y));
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
    vec2 moon = p-vec2(0.304-0.06*travel,0.395+0.021*altitude);
    float r = length(moon);
    sky += vec3(0.16,0.36,0.50)*exp(-10.0*r)+vec3(0.81,0.88,0.76)*exp(-32.0*r);
    // Moon dogs appear where the slanting ice crystals refract the crescent.
    vec2 halo = moon*vec2(1.0,1.03);
    float frost = 0.48+field(vec2(halo.x*3.4,halo.y)).r;
    float arc = length(halo);
    float dog = exp(-134.0*abs(halo.y));
    sky += (0.036+0.18*dog)*frost*vec3(exp(-143.0*abs(arc-0.144)),exp(-128.0*abs(arc-0.15)),exp(-121.0*abs(arc-0.156)));
    if (r<0.062) {
        vec2 m = moon/0.060;
        vec3 normal = vec3(m,sqrt(max(0.0,1.0-dot(m,m))));
        vec2 atlas = m/(0.66+normal.z);
        vec3 crater = field(atlas*0.29+vec2(0.34,0.55)).rgb;
        float relief = field(atlas*0.083+vec2(0.4,0.6)).r;
        float light = dot(normal,normalize(vec3(-0.83,-0.36,-0.31)));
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
            vec2 rel = fract(grid)-0.5-0.26*(center-0.5);
            float size = 0.071+0.212*rock;
            float range = length(rel);
            float d = (range-size)/size;
            float facing = dot(rel,vec2(-0.918,-0.396))/max(0.001,range);
            float ridge = exp(-23.0*d*d)-0.79*exp(-14.0*(d+0.44)*(d+0.44));
            rimLight += ridge*facing*(0.22-0.092*k)*smoothstep(0.03,0.21,rock);
        }
        float maria = smoothstep(0.27,0.71,0.36*crater.r+0.64*relief);
        float day = max(0.0,light+smoothstep(-0.14,0.09,light)*(rimLight+0.27*(crater.r-0.48)));
        float mineral = 0.095+0.36*maria+0.14*shelf+0.31*crater.r+0.08*crater.b;
        vec3 earthshine = vec3(0.025,0.094,0.172)*max(0.04,mineral+0.38*rimLight);
        vec3 lunar = earthshine+vec3(2.92,3.02,2.61)*sqrt(day)*mineral;
        lunar += vec3(0.34,0.54,0.64)*exp(-8.0*normal.z);
        sky = mix(lunar,sky,smoothstep(0.058,0.061,r));
    }
    // Only the background and stars are occulted by the moon.
    sky += air;
    // A brief meteor shower. The luminous head travels down the same
    // path as its fading wake. Each event dies before its phase wraps.
    if (p.y>0.25) {
        for (int j = 0; j<4; j++) {
            float k = float(j);
            float id = hashCell(vec2(k,86.0));
            float age = fract(time+0.286*k+0.09*id);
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
    vec3 skyFog = vec3(0.105,0.335,0.47);
    float mist = field(p*vec2(0.6,3.0)+vec2(0.05*cos(ph),0.06*sin(ph))).r;
    // Slicing successive ridges gives sharp parallax and fine backlit edges.
    // March the nearest ridges first. Only another antialiased silhouette
    // can contribute once a mountain fills the ray.
    float transmittance = 1.0;
    vec3 terrain = vec3(0.0);
    for (int i = 4; i>=0; i--) {
        float k = float(i);
        float x = p.x/(0.93+0.026*k*approach)+(travel-0.5)*(0.107+0.068*k);
        float y = p.y+0.004*k*altitude;
        vec2 coord = vec2(x*0.32+0.46*k,0.42*k+0.125);
        float shard = abs(fract(1.7*x+0.37*k+0.4)-0.5)*2.0;
        float side = smoothstep(0.02,0.64,abs(x+0.07));
        float elevation = field(coord).r;
        float spur = field(coord*4.6).r;
        float tooth = field(coord*15.7).r;
        float h = 0.057+0.205*side+0.12*(1.0-shard)+0.43*(elevation-0.46);
        h = (h+0.14*(spur-0.4)+0.077*(tooth-0.47)+0.029*field(coord*32.3).r)*(0.93-0.172*k);
        if (y>h+0.003) { continue; }
        float deep = max(0.0,h-y);
        vec2 q = vec2(x+0.23*y*(2.0*smoothstep(-0.56,0.56,sin(x*17.0+k*2.77))-1.0),y);
        float flutes = field(q*vec2(2.13,0.63)+vec2(k)).r;
        vec3 flakes = field(q*vec2(6.84,2.11)+vec2(0.44*k)).rgb;
        float fragment = field(q*vec2(15.0,6.6)).r;
        float dx = field(coord+vec2(0.003,0.0)).r-field(coord-vec2(0.003,0.0)).r;
        float slope = smoothstep(-0.10,0.13,-dx+0.31*(flutes-0.5)+0.18*(fragment-0.5));
        float mantle = smoothstep(0.53,0.60,0.50*flutes+0.32*flakes.r+0.21*slope+0.11*fragment+0.065*flakes.b-deep*1.24);
        vec3 rock = vec3(0.0025,0.006,0.026)*(0.5+0.4*flakes.r);
        vec3 ice = mix(vec3(0.033,0.085,0.166),vec3(0.35,0.63,0.77),slope);
        vec3 face = rock+ice*(0.039+0.19*flutes+0.85*mantle)*(1.12-0.215*k);
        face += ice*0.48*exp(-290.0*deep);
        float haze = 0.42*exp(-0.72*k)+0.78*exp(-y*16.0)*(0.28+mist*0.87);
        face += skyFog*haze*(1.12-0.18*k);
        float cover = 1.0-smoothstep(h-0.0015,h+0.0015,y);
        float rim = exp(-60.0*deep)*max(0.0,0.62-0.14*k);
        face += vec3(0.09,0.32,0.32)*power*rim*min(1.0,col.g);
        terrain += face*(cover*transmittance);
        if (cover>0.0 && dist>400.0) { dist = 160.0-31.0*k; }
        transmittance *= 1.0-cover;
        if (transmittance<=0.0) { break; }
    }
    col = terrain+col*transmittance;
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

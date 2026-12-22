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
uniform float surf;
uniform float sheen;
uniform float twilight;
uniform float incandescence;
uniform float steam;
uniform float ejecta;
uniform highp sampler2D benchTex;
uniform highp sampler2D seaTex;
uniform highp sampler2D mistTex;
uniform highp sampler2D depthTex;
uniform highp sampler2D vaporTex;
in vec2 v_texCoord;
out vec4 fragColor;

vec2 volumeAt(vec3 p) {
    vec3 q = min(fract(p)*64.0,vec3(63.99991));
    float z = floor(q.z);
    vec2 tile = vec2(z-8.0*floor(z/8.0),floor(z/8.0));
    vec2 coord = q.xy+tile*65.0;
    ivec2 i = ivec2(coord);
    vec2 u = fract(coord);
    vec4 a = mix(texelFetch(vaporTex,i,0),texelFetch(vaporTex,i+ivec2(1,0),0),u.x);
    vec4 b = mix(texelFetch(vaporTex,i+ivec2(0,1),0),texelFetch(vaporTex,i+ivec2(1,1),0),u.x);
    vec4 f = mix(a,b,u.y);
    return mix(f.xz,f.yw,fract(q.z));
}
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
float cycle(float s) { return 24.0*fract(s/24.0+0.5)-12.0; }
float cp(float q) { return 6.28318530718*fract(q/24.0); }
vec3 camera() {
    float t = wave();
    float coast = fract(travel);
    return vec3(3.173+2.471*(approach-0.5)+0.237*cos(2.0*t),3.321+1.421*altitude,24.0*fract(coast+0.6041666667));
}
vec3 viewRay(vec2 uv) {
    float t = wave();
    float tall = 1.0-smoothstep(0.61,1.51,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.217*resolution.x);
    p = turn(p,0.0071*sin(t*2.0+1.61));
    vec2 yz = turn(vec2(p.y,1.031-0.207*tall),0.217+0.071*tall+0.073*(altitude-0.5)+0.019*sin(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.137+0.071*tall+0.271*(approach-0.5)+0.071*sin(2.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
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
float weather(vec2 p, float size) {
    vec2 k = vec2(size);
    vec2 u = p*(size/24.0);
    return tile(u,k)*0.549+tile(u*2.0,k*2.0)*0.271+tile(u*4.0,k*4.0)*0.131+tile(u*8.0,k*8.0)*0.049;
}
vec4 terrain(vec2 p) {
    float xx = p.x;
    if (xx< -9.5875) { xx = min(-1.9875,-19.175-xx); }
    vec2 q = vec2(clamp(xx*40.0+383.5,0.0,766.99),fract(p.y/24.0)*960.0-0.5);
    vec2 w = fract(q);
    int i = (int(floor(q.x))+768)%768;
    int j = (i+1)%768;
    int a = (int(floor(q.y))+960)%960;
    int b = (a+1)%960;
    vec4 u = mix(texelFetch(benchTex,ivec2(i,a),0),texelFetch(benchTex,ivec2(j,a),0),w.x);
    vec4 v = mix(texelFetch(benchTex,ivec2(i,b),0),texelFetch(benchTex,ivec2(j,b),0),w.x);
    return mix(u,v,w.y);
}

vec4 ocean(vec2 p) {
    vec2 q = vec2(fract(p.x/24.0)*640.0-0.5,fract(p.y/24.0)*640.0-0.5);
    vec2 w = fract(q);
    int i = (int(floor(q.x))+640)%640;
    int j = (i+1)%640;
    int a = (int(floor(q.y))+640)%640;
    int b = (a+1)%640;
    vec4 u = mix(texelFetch(seaTex,ivec2(i,a),0),texelFetch(seaTex,ivec2(j,a),0),w.x);
    vec4 v = mix(texelFetch(seaTex,ivec2(i,b),0),texelFetch(seaTex,ivec2(j,b),0),w.x);
    return mix(u,v,w.y);
}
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

vec3 evening(vec3 ray) {
    vec2 p = ray.xy / max(ray.z, 0.23);
    float t = wave();
    vec2 c = vec2(p.x * 0.411, p.y) * 4.11 + vec2(0.14 * cos(t), 0.11 * sin(t));
    float cloud = fbm(c * 1.391 + vec2(17.0, 7.0));
    float veil = fbm(c * 5.71 + vec2(9.0 * cloud));
    vec4 skyField = clouds(vec2(p.x*0.393,p.y*1.511)+0.127*vec2(cloud,veil)+vec2(0.017*sin(t),0.023*cos(t)));
    float cover = smoothstep(0.351,0.591,cloud*0.371+veil*0.271+skyField.z*0.329+0.133*skyField.w);
    cover *= 1.0-0.877*bell(length(p-vec2(0.282,0.143))*7.73);
    float gap = 0.011+0.013*skyField.w+0.017*smoothstep(0.19,0.77,cloud);
    float ribbon = bell((ray.y - 0.010) * 61.0);
    vec3 west = vec3(2.47,0.147,0.021) * ribbon * (0.38 + 0.92 * twilight);
    west += vec3(0.721,0.167,0.019)*bell((ray.y-0.004)*213.0)*twilight;
    vec3 sky = vec3(0.026, 0.117, 0.337) * (0.62 + 1.05 * twilight);
    vec3 cloudDark = vec3(0.008, 0.018, 0.068);
    vec3 cloudRim = vec3(0.093, 0.087, 0.173) + vec3(0.68, 0.18, 0.04) * ribbon * twilight;
    vec3 vapor = mix(cloudRim, cloudDark, smoothstep(0.30, 0.62, cloud));
    vapor += vec3(0.035, 0.11, 0.32) * sq(veil)*(0.39+1.13*skyField.z);
    float underside = bell(21.0*(p.y-0.037))*skyField.y;
    float notch = skyField.w+0.43*skyField.x;
    vapor += vec3(0.191,0.101,0.079)*underside*(1.0-smoothstep(0.33,0.57,veil));
    vapor *= 0.577+0.539*notch;
    vec4 bank = clouds(vec2(p.x*0.913,p.y*6.317)+0.073*skyField.xy+vec2(0.013*sin(t),0.117));
    float puff = smoothstep(0.419,0.641,bank.z*0.61+skyField.x*0.51+0.193*(bank.w-0.513));
    gap = mix(gap,0.009+0.009*bank.w,puff);
    cover = max(cover,puff*bell((p.y-0.051)*21.0));
    vapor *= 0.59+0.631*bank.x;
    vec3 col = mix(sky*(1.0-0.91*ribbon)+west,vapor,cover*smoothstep(gap-0.009,gap+0.007,ray.y));
    // The cloud base recedes toward the horizon. March through
    // wind-sheared lobes and light them from the sunset below.
    if (p.y>0.004) {
        vec2 view = vec2(p.x,log(1.0+max(0.0,p.y)*9.0));
        vec2 breeze = vec2(0.027*cos(t),0.013*sin(t));
        vec2 window = view*vec2(0.291,0.177)+breeze;
        float shadow = 0.0;
        float moonGap = smoothstep(0.029,0.131,length(p-vec2(0.282,0.143)));
        float cloudBase = smoothstep(0.009,0.034,p.y);
        vec3 scatter = vec3(0.0);
        float trans = 1.0;
        for (int j = 0; j<7; j++) {
            float level = float(j)/6.0;
            vec2 spot = window+vec2(0.031,0.061)*level+vec2(0.051,0.033)*skyField.xy;
            vec4 cell = clouds(spot);
            vec4 textureBed = clouds(spot*3.71+0.069*cell.xy-vec2(0.131,0.217)*level);
            float d = 0.613*cell.z+0.431*cell.y+0.411*textureBed.z+0.233*textureBed.w;
            float alpha = smoothstep(0.771,1.079,d-0.23*sq(2.0*level-1.0))*cloudBase*moonGap;
            float lit = exp(-shadow*1.31-1.93*alpha);
            vec3 dusk = vec3(0.013,0.027,0.069)*(0.19+0.87*textureBed.w);
            dusk += vec3(0.109,0.239,0.593)*lit*cell.x;
            dusk += vec3(0.371,0.091,0.023)*lit*bell((p.y-0.011)*22.0)*twilight;
            scatter += trans*alpha*dusk;
            trans *= 1.0-alpha;
            shadow += alpha;
        }
        col = scatter+trans*col;
    }

    vec2 q = p - vec2(0.282, 0.143);
    float disc = 1.0 - smoothstep(0.011, 0.013, length(q));
    float moon = disc * smoothstep(0.011, 0.0127, length(q + vec2(0.002, -0.0023)));
    col += (vec3(2.4, 2.9, 4.1) * moon + vec3(0.065, 0.095, 0.22) * bell(length(q) * 36.0)) * (1.0 - 0.84 * cover);
    return col;
}
// A receding sea cliff with separate incandescent channels.
vec3 distantShore(vec3 src, vec3 ray, float d) {
    vec2 s = ray.xy/max(ray.z,0.213);
    if (d<11.0 || s.x>0.21 || s.y>0.29 || s.y< -0.21) { return src; }
    float t = wave();
    vec2 offset = vec2(0.017*sin(t),0.007*cos(t));
    vec4 g = clouds(vec2(0.29*s.x,0.41*s.y)+vec2(0.013,0.39)+offset*0.347);
    vec4 k = clouds(vec2(1.91*s.x,7.11*s.y)+0.091*g.xy);
    float slope = max(-s.x-0.079,0.0);
    float h = 0.183*slope*(0.59+0.717*g.y)+0.031*g.x;
    float yy = s.y+0.0081*g.w+0.0071*(k.x-0.5)+0.017*(g.z-0.5);
    float end = -0.143+0.139*g.y-0.671*abs(s.y+0.021)+0.091*(k.z-0.571)+0.119*smoothstep(0.31,0.713,g.z);
    float mask = smoothstep(0.0,0.0047,h-yy)*smoothstep(0.0,0.051,end-s.x);
    float shore = smoothstep(0.0,0.031,yy+0.079+0.051*g.x+0.021*g.w);
    vec3 coast = vec3(0.017,0.021,0.049)+vec3(0.061,0.079,0.113)*sq(g.z);
    coast *= 0.41+0.973*k.w;
    vec3 glow = vec3(0.0);
    float jag = clouds(vec2(s.x*2.391,0.713)).y;
    coast *= 0.471+1.13*k.y;
    coast += vec3(0.084,0.087,0.133)*k.w*sq(g.y);
    float stepY = h*0.419-0.057+0.023*(g.z-0.5)+0.011*g.x+0.013*(jag-0.5);
    float cliff = smoothstep(0.0,0.004,stepY-yy);
    float line = yy-stepY+0.003*k.y;
    float lobe = s.x-0.517*yy+0.0041*g.z+0.009*k.w;
    float creek = bell((lobe+0.539)*18.0)+bell((lobe+0.719)*17.3)+0.673*bell((lobe+0.271)*19.7);
    float channel = bell((lobe+0.533)*151.0)+0.893*bell((lobe+0.73)*91.0);
    channel += 0.761*bell((lobe+0.711)*181.0)+0.891*bell((lobe+0.273)*147.0);
    float fall = channel*cliff*(1.0-smoothstep(0.007,0.031,-line));
    float ribbon = bell(line*633.0)*smoothstep(0.433,0.811,g.w+k.z*0.371);
    float power = 0.237+0.873*k.x;
    float plume = bell((line-0.019)*21.0)*smoothstep(0.341,0.671,k.x+0.493*(g.w-0.5));
    float vapor = (bell(line*41.31)+1.611*plume)*(0.33+g.y)*steam*creek;
    coast *= 1.0-0.81*cliff*(0.831-0.617*k.x);
    glow += vec3(0.117,0.131,0.161)*vapor+vec3(6.83,0.963,0.047)*(0.971*ribbon*creek+1.131*fall)*incandescence*power;
    vec3 farFog = vec3(0.127,0.137,0.217)*(0.27+0.937*g.w);
    vec3 ridge = mix(coast+glow,farFog,(0.161+0.571*sq(g.z))*steam);
    return mix(src,ridge,smoothstep(11.0,33.0,d)*mask*shore);
}
vec2 impact(float id) {
    if (id < 0.5) { return vec2(0.77,3.19); }
    if (id < 1.5) { return vec2(3.671,5.89); }
    if (id < 2.5) { return vec2(0.411,15.51); }
    return vec2(3.511,18.11);
}
vec3 lava(float heat) {
    float h = heat * (0.52 + 0.90 * incandescence);
    return vec3(5.8 * sq(h) + 1.55 * h, 0.481 * h * h * h + 0.217 * sq(h), 0.041 * sq(sq(h)));
}

float microGrain(vec2 s) { return tile(s*47.0,vec2(1128.0)); }
vec3 basalt(vec3 p, vec3 ray, vec4 field, float d) {
    vec2 s = p.xz;
    float e = 0.019 + 0.0012 * d;
    vec2 shift = vec2(e, 0.0);
    vec4 a = terrain(s + shift);
    vec4 b = terrain(s - shift);
    vec4 c = terrain(s + shift.yx);
    vec4 g = terrain(s - shift.yx);
    vec3 n = normalize(vec3(b.x - a.x, 2.0 * e, g.x - c.x));
    float aug = cp(s.y);
    float grain = tile(s * 71.0, vec2(1704.0));
    float rough = weather(s, 191.0);
    float solid = smoothstep(0.041, 0.27, field.y);
    vec4 grainBed = clouds(vec2(s.x*0.471+p.y*0.211,s.y*(11.0/24.0)+p.y*0.379));
    float wear = smoothstep(0.113,0.87,grainBed.y);
    float hammer = (grainBed.w-0.49);
    float scale = (0.41+0.91*wear)*(1.0-0.811*solid)/(1.0+0.031*d);
    n = normalize(n+scale*vec3(0.573*hammer+0.237*(microGrain(s)-0.5),0.011,0.43*(grainBed.z-0.5)));
    vec3 r = reflect(ray,n);
    float fres = 0.097 + 0.89 * pow(1.0 - sat(dot(n, -ray)), 3.2);
    float anis = bell((r.x - 0.18) * 1.55) * bell((r.y - 0.31) * 5.4);
    float moon = pow(sat(dot(r,normalize(vec3(0.41,0.391,1.0)))),mix(87.0,31.0,smoothstep(4.0,15.0,d)));
    float pin = pow(sat(dot(r, normalize(vec3(-0.51, 0.671, 1.0)))), 44.0);
    float aa = smoothstep(4.91,13.7,d);
    float ao = smoothstep(-0.093, 0.027, field.x - 0.25 * (a.x + b.x + c.x + g.x));
    vec3 cool = vec3(0.181, 0.247, 0.357);
    vec3 rock = vec3(0.004, 0.007, 0.012) * (0.42 + 0.46 * rough + 0.48 * grain);
    rock += cool * (0.095 + fres * 1.15) * smoothstep(-0.16, 0.48, r.y) * sheen;
    rock += sheen * (vec3(0.053, 0.081, 0.131) * anis + vec3(1.531,1.811,2.211)*(moon+0.213*pin)*(1.0-0.89*aa)) * (0.38 + 0.68 * grain);
    float fire = 0.25 * (a.y + b.y + c.y + g.y);
    vec3 bounce = lava(fire) * 0.084 + vec3(0.38, 0.034, 0.007) * (0.42 + 0.72 * n.y) * terrain(s + vec2(0.117, 0.161)).y;
    float h = field.y * (0.691+0.24*grain+0.23*rough);
    vec2 q = vec2(p.x + p.y * 0.37, abs(cycle(p.z)) + p.y * 0.81);
    float pebble = fbm(q * 29.71);
    float steep = 1.0 - smoothstep(0.021, 0.711, n.y);
    float exposed = 1.0 - smoothstep(0.21, 0.791, field.y);
    float micro = tile(s * (1145.0 / 24.0), vec2(1145.0));
    float crack = bell(11.0 * (pebble - 0.49));
    float grainy = sat(0.27 + 0.83 * pebble + 0.219 * micro);
    rock *= (0.11+1.117*grainy)*(0.263+0.63*wear+1.113*grainBed.w);
    rock += vec3(0.09, 0.115, 0.17) * crack * sq(rough) * sheen;
    rock += vec3(0.04, 0.055, 0.105) * steep * pebble * pebble;
    float crust = sat(1.0 - 1.62 * smoothstep(0.59, 0.91, pebble + 0.191 * exposed));
    h *= mix(0.21,1.0,crust);
    float strand = smoothstep(0.417,0.76,grainBed.w*0.43+pebble*0.817);
    float liquid = smoothstep(0.19,0.791,field.w);
    vec2 moltenUV = vec2(0.269*p.x+p.z/24.0-fract(time),p.z*0.5+0.227*p.x+0.061*rough);
    vec4 flow = clouds(moltenUV);
    float filament = sat(1.0-6.17*abs(flow.x-0.57+0.211*(flow.w-0.49)));
    float raft = smoothstep(0.41,0.671,0.819*flow.z+0.371*flow.y+0.197*(grainBed.z-0.51));
    float cooling = (1.0-steep)*liquid;
    h *= (0.691+0.391*strand)*mix(1.0,0.283+0.891*raft,cooling);
    h += cooling*0.217*filament;
    h += field.w*0.197*strand*smoothstep(0.13,0.413,field.y);
    // Horizontal cooling joints cut across the vertical fissures,
    // even where the bed drops nearly vertically into the surf.
    if (steep>0.013) {
        vec2 wall = vec2(p.x*0.311+p.z*(7.0/24.0),p.y*0.831);
        vec4 gully = clouds(vec2(p.x*0.227+p.z*(2.0/24.0)+0.017*rough,p.y*0.164));
        vec4 joints = clouds(wall+0.039*(gully.xy-vec2(0.5)));
        float stone = sq(sat(0.49*joints.w+0.41*gully.z+0.33*joints.z));
        float split = bell((joints.x-0.511)*26.0)+bell((gully.y-0.57)*31.0);
        float shade = (0.47+1.91*stone)*(1.0-0.411*split);
        rock = mix(rock,(rock+vec3(0.073,0.067,0.091)*stone)*shade,steep);
        h *= 1.0-0.853*steep*(1.0-field.w)*smoothstep(0.13,0.531,split+joints.y);
        bounce += vec3(0.121,0.019,0.003)*stone*steep*sat(1.0-p.y)*incandescence;
    }
    vec2 face = vec2(p.x * 7.71 + sin(aug) * 13.71, p.y + 2.0 * fract(time));
    float thread = tile(face * vec2(3.0, 2.0), vec2(91.0, 4.0));
    float rim = smoothstep(0.07, 0.51, field.w) * steep;
    h += (0.611*thread-0.073)*rim;
    float drops = bell((thread-0.671)*11.73)*smoothstep(0.21,0.89,grainBed.y);
    h += 0.391*drops*rim;
    bounce += vec3(0.62, 0.095, 0.008) * rim * sq(rough);
    rock += vec3(0.173, 0.181, 0.213) * sheen * sq(rough) * bell(r.y * 5.2);
    h = max(0.0, h);
    h += 0.19 * bell((field.y - 0.511) * 10.3) * pow(grainy, 3.5);
    return rock * ao * (1.0 - 0.86 * solid) + lava(h) + bounce;
}
vec3 water(vec3 p, vec3 ray, vec4 field, float depth) {
    vec2 s = p.xz;
    vec4 h = ocean(s);
    float e = 0.015 + 0.0016 * depth;
    vec2 v = vec2(e, 0.0);
    float x = ocean(s - v).x - ocean(s + v).x;
    float y = ocean(s - v.yx).x - ocean(s + v.yx).x;
    vec3 n = normalize(vec3(x, 2.0 * e, y));
    vec3 r = reflect(ray, n);
    float fres = 0.022 + 0.90 * pow(1.0 - sat(dot(n, -ray)), 3.1);
    float crest = smoothstep(0.0, 0.29, p.y);
    vec3 body = mix(vec3(0.002, 0.014, 0.044), vec3(0.011, 0.213, 0.29), crest);
    float light = bell((r.y - 0.147) * 7.0);
    vec3 sky = vec3(0.016, 0.048, 0.125) + vec3(0.36, 0.46, 0.68) * light;
    sky += vec3(0.54, 0.13, 0.05) * bell(21.0 * r.y) * twilight;
    vec3 col = mix(body, sky, fres);

    float dist = max(-field.z, 0.0);
    float wake = bell(0.74 * dist);
    float lace = tile(s * 73.0, vec2(1752.0));
    vec4 eddy = clouds(vec2(s.x*0.117,s.y*0.125)+vec2(0.073*sin(wave()+h.z),-0.053*h.y));
    vec4 foamBed = clouds(vec2(s.x*0.731,s.y*0.75)+0.113*eddy.xy);
    float skin = 0.331*h.z+0.379*foamBed.w+0.571*eddy.z+0.317*lace;
    float scale = 0.457*h.w+0.619*wake;
    float foam = smoothstep(0.881,1.263,skin+scale);
    foam *= 0.371+0.881*smoothstep(0.27,0.71,eddy.y+0.59*(foamBed.y-0.5));
    vec3 surfWhite = vec3(0.56, 0.72, 0.94) * (0.197+0.541*h.z+0.43*foamBed.x);
    col = mix(col, surfWhite, foam);

    float reflection = smoothstep(0.08, 0.72, -r.x) * bell(dist * 0.36);
    float contact = sq(sat(1.0 - dist * 0.30));
    float shore = min(abs(cycle(p.z - 3.19)), abs(cycle(p.z - 15.51)));
    shore = min(shore, min(abs(cycle(p.z - 5.89)), abs(cycle(p.z - 18.11))));
    float ripple = tile(11.0 * s + vec2(0.71 * sin(wave()), 0.511 * cos(wave())), vec2(264.0));
    float fire = bell(0.62 * shore) * contact;
    col += vec3(3.731, 0.841, 0.177) * fire * sat(0.24 + 1.15 * foam + 0.68 * reflection) * incandescence;
    col += vec3(0.09, 0.15, 0.26) * sq(ripple) * sq(h.z);
    col += vec3(0.141, 0.233, 0.39) * smoothstep(0.34, 0.76, h.z) * foam;
    float froth = smoothstep(0.53, 0.761, ripple) * smoothstep(0.48, 0.70, h.z + 0.24 * h.w);
    float crestRim = bell((0.251*h.w+0.47*h.z+0.31*eddy.x+0.427*wake-0.711)*27.0);
    col += vec3(0.433,0.617,0.823)*(froth+crestRim*0.831)*(0.173+0.713*wake);
    col += vec3(0.211,0.319,0.473)*sq(foamBed.z)*sq(crest);
    col += vec3(1.25, 0.24, 0.05) * (reflection + 0.26 * wake) * field.w;
    return col;
}
// Integrate steam back to front. The column bends inland, then fans
// out in the crosswind. Small eddies ride up its sunken centre.
vec3 plumes(vec3 eye, vec3 ray, vec4 src, float jitter) {
    vec3 light = src.rgb;
    if (steam<0.001 || ray.z<0.01) { return light; }
    float t = wave();
    float clock = fract(time);
    int wrapped = 4;
    for (int k = 0; k<4; k++) {
        wrapped -= int(floor((impact(float(k)).y-eye.z+6.0)/24.0));
    }
    for (int i = 0; i<8; i++) {
        int order = wrapped+7-i;
        float id = float(order-4*int(floor(float(order)*0.25)));
        vec2 origin = impact(id);
        float z = 24.0*fract((origin.y-eye.z+6.0)/24.0)-6.0+24.0*(1.0-floor(float(i)*0.25));
        float center = z/ray.z;
        if (center<=4.31 || center>=31.0 || center-2.892>src.a) { continue; }
        vec3 start = vec3(eye.x-origin.x-0.317,eye.y,-z);
        float ht = 5.557+1.419*fract(0.713+id*0.431)+0.327*sin(id*3.31+2.0*t);
        vec3 mid = start+ray*center;
        if (mid.y>ht+3.73 || mid.y< -3.97 || abs(mid.x+0.337*mid.y)>6.371) { continue; }
        float opacity = (1.0-smoothstep(16.0,31.0,center))*smoothstep(4.311,7.91,center)*steam;
        float w = min(2.891,2.177/ray.z);
        float a = max(0.111,center-w);
        float b = min(center+w,src.a);
        if (b<=a) { continue; }
        float pitch = (b-a)/20.0;
        for (int j = 0; j<20; j++) {
            float d = b-(float(j)+jitter)*pitch;
            vec3 p = start+ray*d;
            if (p.y< -0.473 || p.y>=ht) { continue; }
            float lift = sat(p.y/ht);
            float wind = -0.361*p.y+0.281*sin(p.y*1.731-2.0*t+id)*lift;
            float x = p.x-wind+0.197*sin(p.y*1.617+id*2.13-2.0*t);
            float swell = 0.51+0.47*cos(p.y*3.317-3.0*t+1.31*id);
            float radius = 0.464+1.17*lift+0.393*bell((lift-0.063)*11.7)+0.19*swell;
            float r2 = (x*x+sq(p.z*1.21))/sq(radius);
            if (r2>3.17) { continue; }
            vec3 rise = vec3(x*0.139+id*0.371,p.y*0.131-clock,p.z*0.147+id*0.171);
            vec2 draft = volumeAt(rise);
            vec2 bend = vec2(draft.x-0.5,draft.y*0.029);
            vec2 finer = volumeAt(rise*2.0+vec3(bend*0.167,0.153));
            vec4 fine = clouds(rise.xy*3.0+bend*0.271+vec2(0.711,-0.423)*rise.z);
            float bulk = draft.x*1.131+finer.x*0.771+fine.z*0.187+fine.w*0.113-0.431;
            float profile = (1.0-smoothstep(0.571,1.0,lift))*smoothstep(-0.477,0.281,p.y);
            float density = smoothstep(0.461,0.769,bulk-0.263*r2+0.157*profile-0.039*lift);
            float spray = bell(2.11*(p.y-0.491))*smoothstep(0.37,0.71,fine.w)*bell(0.891*r2);
            float foot = smoothstep(0.841,2.17,p.y);
            float extinction = 1.0-exp(-pitch*((1.513+3.171*foot)*density+3.71*spray)*opacity*profile);
            float gradient = draft.y*0.13+finer.y*0.111;
            float facing = sat(0.461+0.731*gradient+0.491*(fine.y-0.5));
            float ao = exp(-0.731*density-0.271*fine.y);
            float silver = sat(0.511-0.937*gradient+0.731*(fine.w-0.5));
            vec3 ash = vec3(0.047,0.067,0.121)*(0.47+0.731*fine.w);
            ash += vec3(0.307,0.39,0.51)*(0.217+0.681*ao)*(0.147+0.791*silver+0.171*fine.z);
            float hot = max(0.0,0.771*density+0.511*(2.0-swell)*draft.x-0.971*facing);
            float energy = exp(-0.617*max(0.0,p.y-0.817)-0.617*r2+0.941*(finer.x-0.43)+0.771*(fine.z-0.49)-1.271*hot);
            energy *= 1.0-smoothstep(0.53,0.971,lift);
            vec3 fire = vec3(10.71,2.223,0.247)*energy*incandescence*(0.291+0.53*facing+0.391*ao);
            light = mix(light,ash+fire+vec3(0.617,0.577,0.553)*spray,extinction);
        }
    }
    return light;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    ivec2 pixel = ivec2(uv*vec2(textureSize(depthTex,0)));
    vec2 surface = texelFetch(depthTex,pixel,0).xy;
    float d = surface.x;
    vec3 col = vec3(0.0);
    if (d > 99.0) {
        col = evening(ray);
        if (ray.y < 0.001) {
            vec3 seaColor = mix(vec3(0.007,0.021,0.071),vec3(0.019,0.019,0.063),0.61*sat(-ray.x));
            col = mix(seaColor,col,smoothstep(-0.001,0.001,ray.y));
        }
    } else {
        vec3 p = eye+d*ray;
        vec4 a = terrain(p.xz);
        if (surface.y<0.5) {
            col = basalt(p,ray,a,d);
        } else {
            col = water(p,ray,a,d);
        }
        vec3 fog = vec3(0.023,0.033,0.063);
        col = mix(col,fog,1.0-exp(-0.013*max(0.0,d-4.73)));

    }
    if (ray.y < -0.0001 && d > 12.0) {
        float dist = eye.y/max(0.007,-ray.y);
        vec2 point = eye.xz+ray.xz*dist;
        float t = wave();
        vec2 wind = vec2(0.019*sin(t),0.027*cos(t));
        vec2 uvSea = vec2(point.x*0.021,point.y/24.0);
        vec4 spray = clouds(uvSea+wind);
        vec4 crossSea = clouds(uvSea*vec2(1.77,3.0)+0.061*spray.xy+wind.yx);
        vec4 fleck = clouds(uvSea*vec2(5.731,7.0)+0.19*crossSea.xy+wind);
        float ripple = smoothstep(0.37,0.733,0.571*crossSea.z+0.341*spray.y+0.27*fleck.x);
        float light = sq(ripple)*sq(crossSea.y+0.171*fleck.z)*(0.411+0.791*fleck.w);
        light *= 1.0-0.831*smoothstep(26.0,83.0,dist);
        vec3 waterline = vec3(0.011,0.039,0.099)+vec3(0.131,0.211,0.39)*light;
        waterline += vec3(0.231,0.043,0.007)*bell(0.711*max(point.x-3.17,0.0))*sq(light);
        waterline += vec3(0.193,0.271,0.371)*smoothstep(0.331,0.671,light*spray.z);
        float sunline = bell((ray.y+0.003)*133.0);
        waterline = mix(waterline,vec3(0.019,0.057,0.121)+vec3(0.23,0.043,0.017)*twilight*sunline,smoothstep(53.0,173.0,dist));
        float mainland = 1.0-smoothstep(-0.341,1.91,point.x);
        waterline = mix(waterline,vec3(0.041,0.037,0.093),mainland*0.817);
        float a = smoothstep(14.0,34.0,d)*smoothstep(0.0,0.003,-ray.y);
        col = mix(col,waterline,a);
    }
    col = distantShore(col,ray,d);
    float visible = mix(d,211.0,smoothstep(32.0,37.0,d));
    float jitter = 0.193+0.617*hashCell(vec2(pixel));
    return vec4(plumes(eye,ray,vec4(col,visible),jitter),visible);
}

void main() { fragColor = draw(v_texCoord); }

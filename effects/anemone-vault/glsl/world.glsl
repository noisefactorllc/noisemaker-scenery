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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float curl;
uniform float pulse;
uniform highp sampler2D landTex;
uniform highp sampler2D waveTex;
uniform highp sampler2D fluxTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D tilesTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D cavityTex;
uniform highp sampler2D crestTex;
in vec2 v_texCoord;
out vec4 fragColor;

vec4 solarLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(solarTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(solarTex,a,0),texelFetch(solarTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(solarTex,a+ivec2(0,1),0),texelFetch(solarTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 landLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(landTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(landTex,a,0),texelFetch(landTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(landTex,a+ivec2(0,1),0),texelFetch(landTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 fluxLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(fluxTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(fluxTex,a,0),texelFetch(fluxTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(fluxTex,a+ivec2(0,1),0),texelFetch(fluxTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
}

vec4 waveLinear(vec2 uv) {
    vec2 extent = vec2(textureSize(waveTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    ivec2 a = ivec2(floor(p));
    vec2 f = fract(p);
    vec4 lo = mix(texelFetch(waveTex,a,0),texelFetch(waveTex,a+ivec2(1,0),0),f.x);
    vec4 hi = mix(texelFetch(waveTex,a+ivec2(0,1),0),texelFetch(waveTex,a+ivec2(1),0),f.x);
    return mix(lo,hi,f.y);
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

vec3 camera() {
    float t = 6.28318530718*fract(time);
    return vec3(0.721*(travel-0.5)+0.13*cos(t),0.609+0.661*altitude+0.097*sin(2.0*t),1.71*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec2 film = (uv-vec2(0.5))*resolution/max(0.643*resolution.y,min(resolution.y,resolution.x*1.24));
    film = turn(film,0.021*cos(2.0*t+0.21));
    vec2 yz = turn(vec2(film.y,0.939),-0.041+0.044*(approach-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),0.103+0.104*sin(t+0.352));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float bell(float x) { return exp(-x*x); }
float tau() { return 6.28318530718*fract(time); }
float driftX(float z) {
    return 0.312*z-1.328*sin(z*0.267)-0.43+0.251*sin(0.743*z);
}
vec2 tunnel(vec3 p) { return vec2(p.x-driftX(p.z),1.367*(p.y-1.39)); }

// Pack the corner samples of every cell to interpolate with one lookup.
float cavityHeight(vec2 uv) {
    vec2 extent = vec2(textureSize(cavityTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    vec2 f = fract(p);
    vec4 c = texelFetch(cavityTex,ivec2(p),0);
    return mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}

// Polar angle without a transcendental per march step. Place the
// angular cut under the buried floor so carved pockets stay continuous.
float bearing(vec2 p) {
    vec2 a = abs(p);
    float u = min(a.x,a.y)/max(0.0001,max(a.x,a.y));
    float w = u*u;
    float phi = u*(0.999866+w*(-0.330299+w*(0.180141+w*(-0.085133+w*0.020835))));
    if (a.y>a.x) { phi = 1.57079633-phi; }
    if (p.x<0.0) { phi = 3.14159265-phi; }
    return sign(p.y)*phi;
}
vec2 fieldUV(vec3 p) {
    vec2 m = tunnel(p);
    float phi = 1.57079633+bearing(vec2(m.y,-m.x));
    return (vec2((phi+1.57079633)*81.48733086,166.0*sqrt(max(0.0,p.z+1.63)))+vec2(1.0))/vec2(514.0,1154.0);
}
vec4 stone(vec3 p) {
    return landLinear(fieldUV(p));
}
float hollow(vec3 p) {
    return cavityHeight(fieldUV(p))-length(tunnel(p));
}
float rockHit(vec3 eye, vec3 ray, float endDist) {
    float a = 0.18;
    if (eye.y<0.0) { a = max(a,-eye.y/max(ray.y,0.01)); }
    float d = a;
    for (int j = 0; j<46; j++) {
        if (j>=26 && eye.y<0.0) { break; }
        vec3 p = eye+ray*d;
        if (d>endDist || p.z>32.3) { break; }
        vec2 v = tunnel(p);
        float r = length(v);
        float h = 3.506-r;
        if (r>1.731) { h = cavityHeight(fieldUV(p))-r; }
        if (h<0.0) {
            for (int k = 0; k<4; k++) {
                float mid = 0.5*(a+d);
                if (hollow(eye+ray*mid)>0.0) { a = mid; } else { d = mid; }
            }
            return d;
        }
        if (d>=endDist) { break; }
        a = d;
        d = min(endDist,d+min(2.41,max(0.052+0.0202*d,h*0.652)));
    }
    return min(d,endDist);
}

vec4 lights(vec3 eye, vec3 ray, float depth, int side) {
    vec2 q = ray.xy/ray.z;
    int row = int(floor((q.y+0.5)*128.0));
    int tile = int(floor(q.x*14.0+20.0));
    if (tile<0 || tile>=40 || row<0 || row>=256) { return vec4(0.0,0.0,0.0,depth); }
    float offset = q.y-((float(row)+0.5)/128.0-0.5);
    row += side*256;
    float footprint = 1.528/min(resolution.y,1.24*resolution.x);
    if (side==1) { footprint = 0.00791; }
    vec3 lit = vec3(0.0);
    float t = tau();
    float closest = depth;
    for (int g = 0; g<5; g++) {
        if (g>=2 && 5.312+(float(g)*2.0-2.0)*3.42>eye.z+depth*ray.z+1.01) { break; }
        vec4 mask = texelFetch(tilesTex,ivec2(tile+40*g,row),0);
        if (dot(mask,vec4(1.0))<0.5) { continue; }
        for (int k = 0; k<4; k++) {
            uint bits = uint(mask[k]);
            for (int j = 0; j<24; j++) {
                if (bits==0u) { break; }
                uint first = bits & (~bits+1u);
                int id = g*96+k*24+int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                vec4 p = texelFetch(boundsTex,ivec2(id,row),0);
                float d = p.z/ray.z;
                if (d>depth+0.045) { continue; }
                float dy = p.w+offset;
                float dx = q.x-p.x-offset*p.y;
                float seed = hashCell(vec2(float(id),31.0));
                float thick = (0.0031+0.0061*seed)/p.z;
                float pitch = max(thick,footprint*0.584);
                float across = abs(dx)*inversesqrt(1.0+sq(p.y));
                float line = bell(across/pitch)*sat(thick/pitch);
                float gate = smoothstep(-pitch,pitch,dy);
                vec4 bulb = texelFetch(poseTex,ivec2(16,id),0);
                vec2 gap = q-(bulb.xy-eye.xy)/(bulb.z-eye.z);
                float size = (0.011+0.028*sq(bulb.w))/p.z;
                float aa = max(footprint*0.791,size);
                float r2 = dot(gap,gap)/sq(aa);
                float flash = 0.421+0.839*pulse+0.297*cos(2.0*t+17.01*seed);
                float flame = (0.5+0.84*seed)*flash;
                float shine = (1.0-smoothstep(0.281,1.0,r2))*sat(size/aa);
                float halo = exp(-0.139*r2)+0.151*exp(-0.031*r2);
                float along = 0.36+0.53*sq(sin(2.0*t-1.763*p.z*dy+3.8*seed));
                vec3 tipLight = vec3(4.81,2.73,0.37)*shine+vec3(0.263,0.129,0.006)*halo*sat(size/aa);
                vec3 sap = mix(vec3(1.0,0.565,0.006),vec3(0.714,0.945,0.003),smoothstep(0.0,0.892,dy*p.z));
                float fade = exp(-0.07*d)*(1.0-0.991*smoothstep(10.3,21.3,d))*smoothstep(-0.021,0.12,depth-d);
                lit += fade*flame*(tipLight+sap*line*gate*along);
                if (shine+line*gate>0.65) { closest = min(d,closest); }
            }
        }
    }
    return vec4(lit,closest);
}

vec3 stoneLight(vec3 p, vec3 ray, float d) {
    vec4 s = stone(p);
    float eps = 0.012+0.0029*d;
    vec3 e = vec3(eps,0.0,0.0);
    float h = hollow(p);
    vec3 n = normalize(vec3(hollow(p+e),hollow(p+e.yxy),hollow(p+e.yyx))-vec3(h)+vec3(0.00001));
    vec2 coord = fieldUV(p);
    vec2 uv = vec2(22.91*coord.x+0.41*p.y,p.z+0.36*p.x-0.21*p.y);
    float pit = noise2(uv*16.31+vec2(4.31*s.y));
    float grains = fbm(uv*23.31+vec2(1.73*pit,2.12*s.y));
    float ore = smoothstep(0.33,0.639,s.y+0.31*(grains-0.41));
    float gap = smoothstep(0.49,0.792,0.537*pit+0.41*grains);
    vec3 clay = mix(vec3(0.167,0.122,0.082),vec3(0.295,0.329,0.287),ore);
    clay = mix(clay,vec3(0.042,0.11,0.089),0.82*s.w);
    clay *= 0.453+0.77*grains+0.416*s.z;
    float occ = 0.18+0.82*sat(hollow(p+n*0.287)*3.11);
    occ *= 1.0-0.571*gap;
    n = normalize(n+vec3(0.24*(grains-0.49),0.19*(gap-0.3),0.13*(pit-0.51)));
    vec3 wet = reflect(ray,n);
    float fres = 0.118+0.603*pow(1.0-sat(dot(n,-ray)),3.0);
    vec3 blue = normalize(vec3(0.41,0.46,1.0));
    float shine = pow(sat(dot(wet,blue)),17.0);
    vec3 col = vec3(0.077,0.152,0.141)*clay+vec3(0.283,0.842,0.879)*(clay*sat(dot(n,blue))+vec3(fres*shine));
    float zone = max(0.0,(p.z-5.312)/3.42);
    float lampZ = 5.312+3.42*(floor(zone)+smoothstep(0.33,0.67,fract(zone)));
    vec3 bulb = vec3(driftX(lampZ),2.63,lampZ);
    bulb.x = mix(-2.617,bulb.x,smoothstep(5.312,8.732,lampZ));
    vec3 sun = normalize(bulb-p);
    float warm = sat(dot(sun,n));
    float hot = pow(sat(dot(wet,sun)),9.0+19.0*grains);
    float damp = 0.41+0.83*(1.0-smoothstep(0.15,0.86,p.y));
    float flux = (0.64+0.64*pulse)*9.23/(1.0+dot(bulb-p,bulb-p));
    col += vec3(1.081,0.81,0.309)*(clay*(0.13+0.75*warm)+vec3(0.89*hot*damp*fres))*flux;
    col += vec3(0.51,0.343,0.137)*sq(grains)*damp*(0.16+1.03*fres)*warm;
    float sidelight = bell((p.z-4.31)*0.471)*bell((p.x+3.21)*0.612);
    float luster = 0.11+1.47*sat(dot(n,normalize(vec3(0.827,0.631,0.391))));
    col += vec3(1.049,0.811,0.487)*sidelight*clay*luster*(0.47+1.11*fres);
    vec3 seep = vec3(0.117,0.691,0.761)*smoothstep(6.1,19.33,p.z);
    col += seep*(0.084+0.872*grains)*sat(dot(n,blue)+0.27)*damp;
    col *= 1.0-0.561*smoothstep(0.72,0.873,pit);
    return col*occ*(0.38+0.73*smoothstep(-0.03,0.21,p.y));
}
// Past the detailed lip, project onto receding fluted arches. Each
// opening is evaluated in its own plane for the direct and reflected eye.
vec3 outlet(vec3 eye, vec3 ray, vec3 water) {
    vec3 sky = water*1.686;
    for (int i = 0; i<4; i++) {
        float j = float(i);
        float z = 57.0-8.5*j;
        vec2 v = eye.xy+ray.xy*((z-eye.z)/ray.z);
        vec2 local = v-vec2(0.295*z+0.65*sin(j*2.11),1.13-0.19*j);
        local.y *= 1.473;
        float r = length(local);
        vec2 tangent = local/max(0.001,r);
        float a = noise2(7.18*tangent+vec2(j*31.75));
        float b = noise2(33.415*tangent+vec2(53.47*j));
        float gap = r-(2.71+0.292*j+0.793*a+0.211*b);
        float rim = bell(4.301*(gap-0.31));
        vec3 wall = vec3(0.031,0.312,0.332)*(0.817-0.181*j)*(0.441+0.769*a);
        wall += vec3(0.141,0.357,0.353)*rim*b;
        sky = mix(sky,wall,smoothstep(-0.063,0.131,gap));
    }
    return sky;
}
vec3 chamber(vec3 eye, vec3 ray, float depth) {
    vec3 p = eye+depth*ray;
    vec3 glow = normalize(vec3(0.316,0.015,1.0));
    float dist = length(ray-glow);
    vec3 skyColor = vec3(0.021,0.178,0.193)+vec3(0.13,0.396,0.433)*bell(9.31*dist);
    vec3 color = skyColor;
    if (p.z>19.1) { color = outlet(eye,ray,skyColor); }
    if (p.z<32.3) { color = mix(stoneLight(p,ray,depth),color,smoothstep(19.1,32.3,p.z)); }
    float haze = (0.011+0.036*veil)*min(20.0,max(depth-3.1,0.0));
    vec3 fog = vec3(0.023,0.119,0.127)*(0.19+0.37*bell(2.1*dist))+skyColor*0.271*bell(11.1*dist);
    color = mix(color,fog,1.0-exp(-haze));
    color += 0.133*skyColor*smoothstep(18.0,31.0,p.z);
    return color;
}

// Direction from the pool toward the glowing skylight.
vec3 airSun() { return normalize(vec3(0.241,0.693,1.0)); }
vec3 sunlight() { return -refract(-airSun(),vec3(0.0,1.0,0.0),0.75); }
vec2 slopeSun() { return sunlight().xz/sunlight().y; }
vec2 seaUV(vec2 p) {
    return (fract(p/vec2(6.0,9.0))*vec2(384.0,576.0)+vec2(1.0))/vec2(386.0,578.0);
}

vec4 waveAt(vec2 p) { return waveLinear(seaUV(p)); }

float causticAt(vec2 p, float depth) {
    vec2 uv = (fract(p/vec2(6.0,9.0))*vec2(144.0,216.0)+vec2(1.0))/vec2(146.0,218.0);
    vec2 flux = fluxLinear(uv).xy;
    return mix(flux.x,flux.y,smoothstep(3.14,7.31,depth));
}

// Pack the corner samples of every cell to interpolate with one lookup.
float crestHeight(vec2 uv) {
    vec2 extent = vec2(textureSize(crestTex,0));
    vec2 p = clamp(uv*extent-vec2(0.5),vec2(0.0),extent-vec2(1.001));
    vec2 f = fract(p);
    vec4 c = texelFetch(crestTex,ivec2(p),0);
    return mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}

float waterDist(vec3 eye, vec3 ray) {
    if (ray.y>=-0.011) { return 53.0; }
    float a = (eye.y-0.006)/(-ray.y);
    float b = (eye.y+0.006)/(-ray.y);
    if (a>47.0) { return 53.0; }
    for (int i = 0; i<7; i++) {
        float mid = 0.5*(a+b);
        vec3 p = eye+mid*ray;
        if (p.y>crestHeight(seaUV(7.0*p.xz))/7.0) { a = mid; } else { b = mid; }
    }
    return 0.5*(a+b);
}
float bedHeight(vec2 q) {
    float h = noise2(q*3.51);
    float w = noise2(q*8.37+vec2(h*0.931));
    return -1.03+0.44*h+0.19*w+0.191*noise2(q*1.9);
}
vec3 shallows(vec3 p, vec3 ray, vec3 n) {
    vec3 bent = refract(ray,n,0.75);
    float a = 0.0;
    float b = 1.83;
    for (int i = 0; i<8; i++) {
        float u = (a+b)*0.5;
        vec3 at = p+u*bent;
        if (at.y>bedHeight(at.xz)) { a = u; } else { b = u; }
    }
    vec3 stoneP = p+b*bent;
    vec2 q = stoneP.xz;
    vec2 e = vec2(0.0091,0.0);
    vec3 normal = normalize(vec3(bedHeight(q-e)-bedHeight(q+e),0.0182,bedHeight(q-e.yx)-bedHeight(q+e.yx)));
    float light = causticAt(7.0*(q-stoneP.y*slopeSun()),-7.0*stoneP.y);
    float m = noise2(q*33.7);
    float lum = (0.33+1.27*sat(dot(normal,sunlight())))*sq(light)*(0.61+m*0.51)*exp(-1.17*b);
    return vec3(0.018,0.253,0.214)*lum;
}
vec3 surfaceColor(vec3 eye, vec3 ray, float d) {
    vec3 p = eye+d*ray;
    vec3 w = waveAt(7.0*p.xz).xyz;
    vec3 fine = waveAt(17.0*p.xz).xyz;
    vec2 slope = w.yz+0.319*fine.yz;
    vec3 n = normalize(vec3(-slope.x,1.0,-slope.y));
    vec3 back = reflect(ray,n);
    vec2 q = back.xy/max(0.151,back.z);
    q = mix(vec2(ray.x,-ray.y)/ray.z,q,0.277);
    vec2 coord = vec2(0.5+q.x/2.6,max(0.0,q.y)/1.387);
    vec3 glint = solarLinear(coord).rgb;
    float fresnel = 0.026+0.952*pow(1.0-sat(dot(-ray,n)),4.11);
    vec3 bed = vec3(0.002,0.021,0.014);
    if (d<9.15) { bed += shallows(p,ray,n)*(1.0-smoothstep(3.0,9.15,d)); }
    float gold = smoothstep(0.053,0.389,glint.r-glint.b);
    float skirt = smoothstep(-0.061,0.027,n.z);
    vec3 col = mix(bed,glint*(1.0+2.41*gold*skirt),0.299+0.701*fresnel);
    col += vec3(0.014,0.016,0.017)*smoothstep(8.0,36.0,d);
    vec3 gate = vec3(0.069,0.323,0.329);
    col = mix(col,gate,smoothstep(17.31,45.41,d)*0.78);
    return col;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float water = waterDist(eye,ray);
    float depth = rockHit(eye,ray,water);
    vec3 color = vec3(0.0);
    if (water<52.0 && depth>=water) { color = surfaceColor(eye,ray,water); }
    else { color = chamber(eye,ray,depth); }
    // A pendant can cross the waterline in projection. Test it against
    // the nearest opaque hit and keep its own depth for drifting motes.
    vec4 sparks = lights(eye,ray,depth,0);
    return vec4(color+sparks.rgb,sparks.w);
}

void main() { fragColor = draw(v_texCoord); }

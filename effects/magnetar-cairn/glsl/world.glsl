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
uniform float umbra;
uniform float storm;
uniform float corona;
uniform float current;
uniform float flux;
uniform float lift;
uniform float mercury;
uniform float roughness;
uniform float dustfall;
uniform float focus;
uniform highp sampler2D bedTex;
uniform highp sampler2D debrisTex;
uniform highp sampler2D fieldTex;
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

float clockPhase() { return 6.28318530718*fract(time); }

vec3 camera() {
    float t = clockPhase();
    float x = 2.18*(travel-0.5)+0.366*sin(2.0*t);
    float y = 1.465+1.76*(altitude-0.5)+0.072*sin(t*3.0);
    float z = 2.99*(approach-0.5);
    return vec3(x,y,z);
}

vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float up = 1.0-smoothstep(0.62,1.55,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.188);
    p = turn(p,0.032*sin(2.0*t+0.451));
    vec2 yz = turn(vec2(p.y,0.967-0.437*up-0.061*(approach-0.5)),-0.003+0.064*(altitude-0.5)+0.024*cos(t+0.17));
    vec2 xz = turn(vec2(p.x,yz.y),0.127*(travel-0.5)+0.079*up+0.056*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
float ridge(float d, float w) { return exp(-sq(d/w)); }

vec3 eclipseAxis(float t) {
    return normalize(vec3(0.342+0.026*cos(t),0.332+0.019*sin(t),1.0));
}

// The cooling shadow is framed by a turbulent ring of prominences.
// Noise follows the unit direction along the rim, including the azimuth wrap.
vec3 photosphere(vec3 ray, float t) {
    vec3 axis = eclipseAxis(t);
    // Correct perspective stretch along the camera's off-axis tilt.
    float yaw = 0.127*(travel-0.5)+0.079*(1.0-smoothstep(0.62,1.55,resolution.x/resolution.y))+0.056*sin(t);
    float pitch = -0.003+0.064*(altitude-0.5)+0.024*cos(t+0.17);
    vec2 u = turn(axis.xz,-yaw);
    vec2 v = turn(ray.xz,-yaw);
    vec2 a = turn(vec2(axis.y,u.y),-pitch);
    vec2 b = turn(vec2(ray.y,v.y),-pitch);
    vec2 q = vec2(v.x,b.x)/max(0.12,b.y)-vec2(u.x,a.x)/max(0.12,a.y);
    float r = length(q);
    float extent = 0.052+0.054*umbra;
    float d = r-extent;
    vec2 polar = q/max(0.0001,r);
    vec2 spin = turn(polar,t);
    vec2 swell = vec2(cos(t),sin(t));
    float fire = fbm(spin*14.0+0.49*swell+vec2(d*23.0));
    float shard = noise2(polar*63.0+0.7*swell);
    float rayBand = exp(-max(d,0.0)*(48.0+106.0*(1.0-fire)));
    vec3 rim = vec3(2.92,1.03,0.841)*(0.095+1.62*sq(fire)+shard*0.346)*rayBand;
    rim += vec3(8.7,5.5,3.91)*exp(-abs(d)*682.0);
    vec3 inner = vec3(0.024,0.004,0.006)+vec3(0.051,0.004,0.001)*exp(min(0.0,d)*64.0);
    if (d < -0.003) { return inner; }
    vec2 p = turn(q,-2.02*exp(-2.19*r)+0.061*sin(t));
    vec2 swirl = p*vec2(3.42,6.76)+swell*0.277;
    vec2 warp = vec2(fbm(swirl*0.82),fbm(swirl*0.91+vec2(4.57)));
    vec2 vortex = swirl+2.22*warp;
    float curl = fbm(vortex);
    float halo = fbm(vortex+vec2(0.055,0.095)+0.09*polar);
    float band = smoothstep(0.43,0.831,curl)*0.69+0.29*curl;
    float under = sat(0.269+5.696*(curl-halo));
    float flashes = sat(4.71*(halo-curl));
    float low = exp(-2.08*max(ray.y,0.0));
    vec3 cloud = mix(vec3(0.071,0.003,0.005),vec3(1.141,0.014,0.015),sat(0.17+1.12*under-1.46*band));
    cloud += vec3(3.832,0.093,0.037)*sq(flashes);
    cloud += vec3(0.309,0.09,0.087)*sq(low);
    cloud *= (0.27+1.21*storm)*(0.415+low);
    return mix(inner,cloud+rim*(0.54+1.02*corona),smoothstep(-0.00107,0.0008,d));
}

vec3 peaks(vec3 ro, vec3 rd, float t) {
    vec2 p = rd.xy/rd.z;
    vec3 col = vec3(0.0);
    float transmission = 1.0;
    for (int j = 0; j < 4; j++) {
        if (p.y > 0.377) { break; }
        float f = float(3-j);
        float z = 289.0/(1.0+0.204*f*f);
        vec2 q = p*(1.0-ro.z/z)+ro.xy/z;
        float x = q.x;
        float shoulder = abs(sin(x*3.96+0.931*f));
        float h = 0.081+0.067*shoulder-0.0315*f+0.059*x;
        h += 0.081*exp(-sq(4.46*(x+0.83)));
        h += 0.069*exp(-sq(15.7*(x-0.686-0.066*f)));
        h -= 0.044*exp(-sq(7.3*(x+0.196)));
        if (p.y > h+0.121) { continue; }
        float m = q.x*12.18+f*16.27;
        float ridged = abs(fbm(vec2(m,2.7))-0.535);
        float tooth = 1.0-abs(2.0*noise2(vec2(1.634*m,f))-1.0);
        float cap = h+0.239*(ridged-0.123)+0.026*(tooth-0.48);
        float dh = cap-q.y;
        if (dh < -0.0015) { continue; }
        vec2 slope = vec2(m+4.6*dh,q.y*5.2);
        float stone = fbm(slope*6.3);
        float wall = fbm(vec2(m-4.0*dh,q.y*8.44)*2.8+vec2(stone));
        float talus = fbm(q*152.4+vec2(stone*2.14));
        float veins = smoothstep(0.715,0.825,wall*0.63+stone*0.34+talus*0.4-0.846*dh-0.2*f);
        float light = smoothstep(0.27,0.74,stone*0.49+wall*0.56);
        vec3 rock = vec3(0.009,0.006,0.012)+vec3(0.064,0.024,0.028)*(0.39+talus)*light;
        rock += vec3(0.226,0.141,0.124)*veins*sat(dh*36.7);
        float veil = fbm(vec2(1.22*m,q.y*65.0)+vec2(0.63*cos(t),0.128*sin(t)));
        float fog = (0.093+0.199*dustfall)*(0.28*z*0.012+2.32*exp(-17.4*q.y)+0.872*sq(veil));
        vec3 dust = mix(vec3(0.497,0.136,0.139),vec3(0.182,0.057,0.052),f*0.177);
        float hanging = fbm(vec2(m*0.52,72.0*q.y)+vec2(sin(t),f*11.0));
        float billow = sat(2.0*hanging-0.79)*exp(-10.0*max(0.0,q.y));
        vec3 ridge = mix(rock,dust,sat(fog));
        ridge += vec3(0.212,0.097,0.096)*billow;
        float coverage = smoothstep(-0.0014,0.0014,dh);
        col += transmission*coverage*ridge;
        transmission *= 1.0-coverage;
        if (transmission == 0.0) { return col; }
    }
    return col+transmission*photosphere(rd,t);
}

vec2 toBed(vec2 p) {
    return vec2(383.5+p.x/(0.016+0.0041*p.y),log((p.y+4.0)*0.4)/0.00561-0.5);
}

vec4 land(vec2 p) {
    vec2 u = clamp(toBed(p),vec2(0.0),vec2(766.99,638.99));
    vec2 f = fract(u);
    ivec2 a = ivec2(floor(u));
    vec4 c0 = mix(texelFetch(bedTex,a,0),texelFetch(bedTex,a+ivec2(1,0),0),f.x);
    vec4 c1 = mix(texelFetch(bedTex,a+ivec2(0,1),0),texelFetch(bedTex,a+ivec2(1),0),f.x);
    return mix(c0,c1,f.y);
}

float groundHit(vec3 ro, vec3 rd) {
    if (rd.y > 0.024) { return 202.0; }
    float d = 0.34;
    float last = d;
    for (int i = 0; i < 122; i++) {
        vec3 p = ro+rd*d;
        if (p.z > 81.0) { break; }
        float h = land(p.xz).x;
        if (p.y < h) {
            for (int j = 0; j < 6; j++) {
                float probe = 0.5*(last+d);
                vec3 q = ro+rd*probe;
                if (q.y < land(q.xz).x) { d = probe; } else { last = probe; }
            }
            return 0.5*(last+d);
        }
        last = d;
        d += max(0.019+0.035*d,0.42*(p.y-h));
    }
    return 202.0;
}

// The bright region in the chrome follows the coronal opening. The
// lower hemisphere sees ground iron and narrow strips of red horizon.
vec3 chrome(vec3 ray, float t) {
    float y = ray.y;
    vec3 axis = eclipseAxis(t);
    float alignment = sat(dot(ray,axis));
    float horizon = exp(-sq((y-0.11)*9.4));
    float flare = exp(-sq((length(axis-ray)-0.09)*25.0));
    float whorl = fbm(ray.xy*4.65+vec2(0.391*cos(t)+ray.z*2.04,sin(t)*0.24));
    float silver = smoothstep(0.14,0.76,y+0.44*(whorl-0.46));
    vec3 iron = mix(vec3(0.013,0.009,0.014),vec3(0.126,0.063,0.051),smoothstep(0.37,0.723,whorl));
    vec3 sky = mix(vec3(0.721,0.021,0.023),vec3(0.367,0.416,0.498),silver);
    sky *= 0.16+0.76*whorl;
    sky += vec3(0.563,0.51,0.487)*(pow(alignment,6.0)+0.27*silver);
    vec3 band = mix(iron,sky,smoothstep(0.04,0.087,y+0.078*(whorl-0.65)));
    band += horizon*vec3(1.09,0.121,0.043)*whorl;
    band += (6.55*flare+1.04*pow(alignment,46.0))*vec3(1.15,1.05,0.926);
    return band;
}

vec3 mineral(vec3 q, vec3 normal, vec3 view, float t, float seed) {
    vec2 p = vec2(q.x+0.563*q.y+seed,q.z+1.072*q.y);
    float nick = fbm(p*6.89);
    float chip = noise2((p+q.yz*0.793)*86.37);
    float foil = fbm(vec2(28.46*q.x+7.37*q.z,26.79*q.y-4.93*q.z)+vec2(nick*3.59));
    float face = noise2(p*13.51+vec2(nick*2.0));
    vec3 flake = vec3(chip-0.5,nick-0.42,foil-0.467);
    vec3 n = normalize(normal+flake*(0.268+0.68*roughness));
    vec3 axis = eclipseAxis(t);
    vec3 r = reflect(view,n);
    float day = sat(dot(axis,n));
    float fres = pow(1.0-sat(dot(-view,n)),3.8);
    float light = smoothstep(0.36,0.697,nick*0.52+foil*0.64);
    float gleam = pow(sat(dot(axis,r)),28.0);
    float paper = pow(sat(dot(normalize(vec3(-0.37,0.71,-0.282)),r)),10.0);
    vec3 base = mix(vec3(0.008,0.006,0.008),vec3(0.071,0.049,0.044),light);
    vec3 color = base*(0.36+0.336*n.y+0.56*face);
    color += vec3(0.714,0.044,0.014)*day*day*(0.24+0.86*chip)*(0.24+0.65*light);
    color += vec3(0.242,0.089,0.074)*fres*(0.34+0.7*face);
    color += vec3(0.601,0.557,0.64)*(0.28*paper+1.6*gleam)*(0.058+light*0.819)*sq(chip*1.23);
    color += vec3(0.448,0.072,0.041)*ridge(nick-0.594,0.018)*ridge(foil-0.426,0.045)*chip;
    return color;
}

vec3 ash(vec3 color, float depth, float h, float plume) {
    float optical = max(0.0,depth-4.4)*(0.011+0.009*dustfall);
    optical *= (0.52+plume*0.87)*exp(-max(0.0,h)*0.33);
    return mix(color,vec3(0.342,0.106,0.086)*(0.72+0.48*plume),sat(optical));
}

vec3 surface(vec3 p, vec3 rd, float d, float t) {
    vec2 g = p.xz;
    vec4 cell = land(g);
    float e = 0.012+d*0.0016;
    vec2 b = vec2(e,0.0);
    float dx = land(g+b).x-land(g-b).x;
    float dy = land(g+b.yx).x-land(g-b.yx).x;
    vec3 n = normalize(vec3(-dx,2.0*e,-dy));
    float height = cell.x;
    vec3 color = vec3(0.0);
    if (cell.y < 0.018) {
        float z = g.y;
        float a = 1.99*z+0.94*cell.z-2.0*t;
        float b0 = 5.83*z-3.3*cell.z+3.0*t;
        vec2 wave = (0.033+0.094*flux)*(0.5+0.5*sin(a))*cos(a)*vec2(0.94,1.99)+0.022*cos(b0)*vec2(-3.3,5.83);
        vec3 continuous = normalize(vec3(-wave.x,1.0,-wave.y));
        n = mix(continuous,n,0.29+0.54*smoothstep(-0.22,0.0,cell.y));
        float eddy = cell.z*4.26+3.48*sin(g.y*1.35-2.0*t);
        vec2 flow = vec2(2.63*cell.z+0.83*sin(eddy),1.76*g.y+0.72*sin(t));
        float capillary = fbm(flow*1.91);
        float skin = fbm(flow*7.84+vec2(capillary*1.125));
        float drag = 0.427*cos(2.26*g.y-2.0*t+capillary*4.19+0.453*cell.z);
        float shear = sin(2.39*cell.z+3.85*capillary+sin(t+g.y));
        n = normalize(mix(n,vec3(0.29*shear,1.0,0.02),0.51));
        vec3 film = normalize(n+vec3(capillary-0.5,0.0,skin-0.5)*0.369+vec3(0.0,0.01,drag));
        vec3 r = reflect(rd,film);
        color = chrome(r,t)*(0.136+0.735*mercury);
        color += vec3(0.425,0.323,0.316)*pow(sat(0.407+skin),7.1)*0.089;
        color += vec3(0.698,0.354,0.231)*ridge(cell.y+0.021,0.019);
        color *= 0.887+0.113*cos(17.0*cell.z+1.16*g.y+1.043*sin(eddy)+3.0*t);
    } else {
        vec3 rock = mineral(p*1.76,n,rd,t,0.0);
        float cavity = 1.0-smoothstep(0.177,0.442,height);
        float sheen = exp(-3.27*abs(cell.y));
        float grain = noise2(g*111.9);
        color = rock*(0.96-0.52*cavity);
        color += vec3(0.251,0.147,0.119)*sq(grain)*sq(grain)*(0.161+0.26*sheen);
        color += vec3(0.147,0.057,0.031)*sheen*sat(n.y);
    }
    float shadow = exp(-sq((p.x+5.74)*0.294)-sq((p.z-12.11)*0.237));
    vec3 contrast = color*(1.0-0.62*shadow);
    return ash(contrast,d,0.0,cell.w);
}

// Oblique joint planes intersect a narrowed base. Several sizes of
// fracture break their silhouette before the finer ore is shaded.
float block(vec3 p, float id, int i) {
    vec3 q = p;
    float turnB = 0.41*id-0.177;
    q = vec3(turn(p.xy,turnB),p.z);
    q = vec3(q.x,turn(q.yz,0.44*id-0.295));
    if (i < 15) {
        float taper = 0.652;
        if (i%3 == 0) { taper = 0.868; }
        float side = max(abs(q.x)-0.957,abs(q.z+0.211*q.x)-0.684);
        float end = max(abs(0.798*q.x+0.621*q.z)-0.793,abs(0.65*q.x-0.76*q.z)-0.78);
        float y = q.y+0.037*q.x+0.141*q.z;
        y -= 0.081*(0.5-abs(q.x))*sin(7.0*q.z+3.7*q.y);
        float heel = max(0.0,abs(q.x)-0.476);
        y += 0.17*heel;
        side = max(side,0.531*q.x-0.947*q.z-0.723);
        side = max(side,-0.361*q.x-0.892*q.z-0.631);
        float cap = max(y-0.244,-y-0.273);
        if (i%3 == 0) { cap = max(y-0.361,-y-0.673); }
        float d = max(max(side,end)-taper*y,cap);
        if (d > 0.216) { return d-0.105; }
        vec2 u = vec2(q.x-0.317*q.y,q.z+q.y*0.511)+vec2(22.0*id);
        float fissure = abs(noise2(vec2(q.x+0.911*q.z,q.y-0.31*q.z)*3.34)-0.427);
        float splinter = 1.0-smoothstep(0.003,0.113,fissure);
        float joint = abs(noise2(u*3.7)-0.56);
        d += 0.246*joint+0.037*noise2(u*9.43)+0.043*splinter-0.071;
        d = max(d,abs(0.524*q.x+0.664*q.y+0.536*q.z)-0.794);
        return d;
    }
    float d = max(abs(q.y+(0.62*id-0.269)*q.x-0.142*q.z)-0.543,max(abs(q.x)-0.856,abs(q.z)-0.685));
    d = max(d,abs(0.601*q.x-0.797*q.z+0.294*q.y)-0.783);
    d = max(d,abs(0.627*q.z+0.537*q.x+0.537*q.y)-0.692);
    d = max(d,abs(-0.426*q.y+0.824*q.z+0.367*q.x)-0.648);
    if (i < 144) {
        vec2 u = vec2(q.x-0.316*q.y,q.z+0.789*q.y);
        d += 0.199*noise2(u*3.49+vec2(id*57.5))+0.068*noise2((q.xy+q.yz*0.58)*6.45)-0.093;
    }
    return d;
}

vec3 facet(vec3 q, float id, int i) {
    vec2 k = vec2(0.004,-0.004);
    return normalize(k.xyy*block(q+k.xyy,id,i)+k.yyx*block(q+k.yyx,id,i)+k.yxy*block(q+k.yxy,id,i)+k.xxx*block(q+k.xxx,id,i));
}

vec4 obstacles(vec3 ro, vec3 rd, float t, float farD) {
    ivec2 tile = clamp(ivec2(floor(32.0*rd.xy/rd.z))+ivec2(48,40),ivec2(0),ivec2(95,79));
    float depth = farD;
    int which = -1;
    vec3 local = vec3(0.0);
    float angle = 0.0;
    float id = 0.0;
    for (int g = 0; g < 6; g++) {
        vec4 bins = texelFetch(fieldTex,tile+ivec2(96*g,0),0);
        for (int c = 0; c < 4; c++) {
            uint bits = uint(bins[c]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                // Extract only occupied slots. Powers of two are exact in a float.
                uint first = bits & (~bits+1u);
                int slot = int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                int i = g*96+c*24+slot;
                vec4 entry = texelFetch(debrisTex,ivec2(0,i),0);
                vec3 offset = entry.xyz-ro;
                float mid = dot(rd,offset);
                float r = entry.w;
                if (mid-1.56*r >= depth || mid < 0.0 || r < 0.001) { continue; }
                vec3 rel = (rd*mid-offset)/r;
                float rr = dot(rel,rel);
                if (rr > 2.4336 || (i >= 288 && rr > 1.0)) { continue; }
                float seed = hashCell(vec2(float(i),1.0));
                float x = -sqrt(max(0.0,2.4336-rr));
                bool found = false;
                float yaw = seed*5.1;
                if (i >= 384) {
                    if (rr < 1.0) {
                        x = -sqrt(1.0-rr);
                        found = true;
                    }
                } else if (i >= 288) {
                    // A Rosensweig spike, narrowed by the field at the tip.
                    for (int m = 0; m < 17; m++) {
                        vec3 q = rel+rd*x;
                        float h = sat(0.647-q.y);
                        float f = max(length(q.xz)-0.204*h*h-0.004,abs(q.y)-0.65);
                        if (f < 0.003) { found = true; break; }
                        x += f*0.733;
                        if (x > 1.56) { break; }
                    }
                } else {
                    if (i < 15) { yaw = float(i)*1.911-0.52+0.392*sin(t+seed*4.6); }
                    if (i >= 144) { yaw += t; }
                    vec3 base = vec3(turn(rel.xz,yaw),rel.y).xzy;
                    vec3 ray = vec3(turn(rd.xz,yaw),rd.y).xzy;
                    for (int m = 0; m < 49; m++) {
                        float d = block(base+x*ray,seed,i);
                        if (d < 0.0025) { found = true; break; }
                        x += 0.521*d;
                        if (x > 1.56 || mid+r*x > depth) { break; }
                    }
                }
                if (found && mid+r*x < depth) {
                    depth = mid+r*x;
                    which = i;
                    angle = yaw;
                    local = rel+rd*x;
                    id = seed;
                }
            }
        }
    }
    if (which < 0) { return vec4(0.0); }
    vec3 p = ro+rd*depth;
    vec3 color = vec3(0.0);
    if (which >= 384) {
        vec3 n = normalize(local);
        vec3 r = reflect(rd,n);
        color = chrome(r,t)*vec3(0.78,0.791,0.898);
        color += vec3(4.1,3.45,2.93)*pow(sat(dot(r,normalize(vec3(0.141,0.87,-0.45)))),17.0);
        color += vec3(0.224,0.115,0.116)*pow(1.0-sat(dot(-rd,n)),3.0);
    } else if (which >= 288) {
        vec3 n = normalize(vec3(local.x,length(local.xz)*(0.055+0.499*sat(0.647-local.y)),local.z));
        vec3 r = reflect(rd,n);
        color = vec3(0.002,0.002,0.003)+chrome(r,t)*(0.058+0.46*pow(1.0-sat(dot(-rd,n)),2.5));
    } else {
        vec3 q = vec3(turn(local.xz,angle),local.y).xzy;
        vec3 face = facet(q,id,which);
        vec3 n = vec3(turn(face.xz,-angle),face.y).xzy;
        color = mineral(q*1.86,n,rd,t,id*31.4);
        float sheen = fbm(vec2(4.17*q.y-2.84*q.z,2.63*q.x+1.68*q.y)+vec2(id));
        color += vec3(0.115,0.107,0.127)*sq(sheen)*sat(n.y+0.187);
        color += vec3(0.276,0.031,0.019)*sq(sat(n.x))*sq(sheen)*smoothstep(0.21,0.28,id);
        if (which < 288) {
            vec2 grain = vec2(q.x-0.44*q.z,q.y+0.478*q.z);
            float plate = fbm(grain*9.81);
            float glint = noise2(grain*109.77);
            float spec = smoothstep(0.49,0.95,dot(n,normalize(vec3(0.554,0.613,-0.381))));
            float top = smoothstep(0.15,0.91,n.y);
            color += vec3(0.378,0.246,0.252)*spec*(0.12+sq(plate))*(0.13+glint);
            color += vec3(0.075,0.089,0.125)*top*plate;
            color += vec3(0.851,0.096,0.034)*sq(sat(-0.92*n.x+0.272*n.y))*sq(plate);
            color += vec3(0.304,0.245,0.221)*smoothstep(0.785,1.0,glint)*sq(sat(n.x+n.y));
        }
        if (which < 15) {
            float cleavage = noise2(vec2(q.z+0.384*q.x,q.y)*18.21);
            float fleck = noise2(vec2(q.x-0.324*q.y,q.z+q.y)*121.53);
            vec3 silver = vec3(0.38,0.35,0.403)*sq(fleck)*sq(cleavage);
            color += silver*(0.31+1.93*sat(n.y+n.x*0.314));
            color += vec3(0.377,0.074,0.026)*sat(-n.y)*(0.092+0.793*sq(cleavage))*sat(n.z+0.817);
            float broken = abs(noise2(vec2(q.x+q.y,q.z-q.y)*3.34)-0.37);
            float crack = 1.0-smoothstep(0.001,0.028,broken);
            color *= 1.0-0.692*crack;
        }
    }
    return vec4(ash(color,depth,p.y,0.42),depth);
}

vec4 draw(vec2 uv) {
    vec3 ro = camera();
    vec3 rd = viewRay(uv);
    float t = clockPhase();
    float d = groundHit(ro,rd);
    vec4 stone = obstacles(ro,rd,t,d);
    if (stone.a > 0.0) { return stone; }
    if (d > 190.0) { return vec4(peaks(ro,rd,t),d); }
    vec3 p = ro+rd*d;
    vec3 ground = surface(p,rd,d,t);
    if (d > 34.0) {
        ground = mix(ground,peaks(ro,rd,t),smoothstep(34.0,74.0,d));
    }
    return vec4(ground,d);
}

void main() { fragColor = draw(v_texCoord); }

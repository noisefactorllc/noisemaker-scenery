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
uniform float ochre;
uniform float torch;
uniform float karst;
uniform float skylight;
uniform float embers;
uniform float pools;
uniform highp sampler2D paintTex;
uniform highp sampler2D rockTex;
uniform highp sampler2D contactTex;
uniform highp sampler2D vaporTex;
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

float cycle() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float cellAt(float x, float d) { return (fract(x/d+0.5)-0.5)*d; }
float tile(vec2 p, float size) {
    vec2 l = floor(p);
    vec2 f = fract(p);
    f *= f*(vec2(3.0)-2.0*f);
    vec2 a = l-floor(l/size)*size;
    vec2 b = a+vec2(1.0);
    b -= floor(b/size)*size;
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}
float mineral(vec2 p, float size) {
    vec2 v = vec2(p*size/12.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

vec3 camera() {
    float t = cycle();
    return vec3(-0.323+0.619*(approach-0.5)+0.181*sin(t*2.0),0.989+0.431*altitude+0.031*cos(t*5.0),12.0*fract(travel));
}
vec3 viewRay(vec2 uv) {
    float portrait = 1.0-smoothstep(0.63,1.317,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.23);
    p = turn(p,0.019*cos(cycle()));
    vec2 yz = turn(vec2(p.y,0.953-0.31*portrait),-0.089-0.037*sin(cycle()*2.0));
    vec2 xz = turn(vec2(p.x,yz.y),-0.637-0.031*cos(cycle())-0.157*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// The blue light and the ceiling share the same broken limestone opening.
vec2 rift(float z) {
    float t = z*0.5235987756;
    float fault = tile(vec2(1.0,z*2.0),24.0)-0.5;
    float lip = tile(vec2(13.0,z*7.0),84.0)-0.5;
    float mid = 0.497+0.137*sin(2.0*t+0.4)+0.11*cos(3.0*t)+0.127*fault;
    float span = 0.391+0.177*sin(t*4.0)+0.101*cos(t*7.0)+0.113*lip;
    return vec2(mid,max(0.063,span));
}
float fissure(vec2 p) {
    vec2 split = rift(p.y);
    return split.y-abs(p.x-split.x);
}
// Inside a grid cell the ray cuts each bilinear patch in a quadratic.
// Use the nearer positive root, including a tangent within the interval.

vec4 corners(ivec2 cell, int index) {
    int j = (cell.y%768+768)%768;
    int k = (j+1)%768;
    int i = cell.x;
    return vec4(texelFetch(rockTex,ivec2(i,j),0)[index],texelFetch(rockTex,ivec2(i+1,j),0)[index],
                texelFetch(rockTex,ivec2(i,k),0)[index],texelFetch(rockTex,ivec2(i+1,k),0)[index]);
}

// Intersect the enclosing gallery in its two wall charts and floor chart.
// Rising reflected rays can still graze the bank before reaching the roof.

vec2 chart(vec3 p, int id) {
    if (id==0 || id==3) { return p.yz; }
    return p.xz+vec2(3.75,0.0);
}
float stone(vec2 uv, int id) {
    vec2 g = uv*64.0;
    g.x = clamp(g.x,0.0,511.999);
    vec4 h = corners(ivec2(floor(g)),id);
    vec2 f = fract(g);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
vec3 normalAt(vec3 p, int id, float dist) {
    vec2 uv = chart(p,id);
    float eps = min(0.029,0.0083+0.00111*dist);
    vec2 dx = vec2(eps,0.0);
    float x = stone(uv-dx,id)-stone(uv+dx,id);
    float z = stone(uv-dx.yx,id)-stone(uv+dx.yx,id);
    if (id==0) { return normalize(vec3(-2.0*eps,x,z)); }
    if (id==3) { return normalize(vec3(2.0*eps,x,z)); }
    if (id==1) { return normalize(vec3(x,2.0*eps,z)); }
    return normalize(vec3(x,-2.0*eps,z));
}
// Never blend separate sides of a silhouette or across the waterline.
float related(vec3 s, vec3 anchor) {
    if (s.y!=anchor.y || s.z*anchor.z<0.0) { return 0.0; }
    return 1.0-smoothstep(0.063,0.237,abs(s.x-anchor.x)/max(0.571,anchor.x));
}
vec4 gatherHit(vec2 uv) {
    ivec2 dim = ivec2(textureSize(contactTex,0));
    vec2 pos = clamp(uv*vec2(dim)-vec2(0.5),vec2(0.0),vec2(dim)-vec2(1.001));
    ivec2 i = ivec2(pos);
    vec2 f = fract(pos);
    vec3 a = texelFetch(contactTex,i,0).xyz;
    vec3 b = texelFetch(contactTex,i+ivec2(1,0),0).xyz;
    vec3 c = texelFetch(contactTex,i+ivec2(0,1),0).xyz;
    vec3 d = texelFetch(contactTex,i+ivec2(1),0).xyz;
    vec3 anchor = texelFetch(contactTex,ivec2(pos+vec2(0.5)),0).xyz;
    vec4 area = vec4(1.0-f.x,f.x,1.0-f.x,f.x)*vec4(1.0-f.y,1.0-f.y,f.y,f.y);
    vec4 weights = area*vec4(related(a,anchor),related(b,anchor),related(c,anchor),related(d,anchor));
    float depth = dot(weights,vec4(a.x,b.x,c.x,d.x))/max(0.01,dot(weights,vec4(1.0)));
    float sky = dot(area,step(vec4(5.5),vec4(a.y,b.y,c.y,d.y)));
    return vec4(depth,anchor.y,anchor.z,sky);
}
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
vec4 readPaint(vec2 uv) {
    vec2 p = clamp(uv*vec2(896.0,448.0)-vec2(0.5),vec2(0.0),vec2(894.99,446.99));
    ivec2 i = ivec2(floor(p));
    vec2 f = fract(p);
    return mix(mix(texelFetch(paintTex,i,0),texelFetch(paintTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(paintTex,i+ivec2(0,1),0),texelFetch(paintTex,i+ivec2(1),0),f.x),f.y);
}
vec4 mural(vec2 pos) {
    float z = 12.0*fract((pos.x-0.47)/12.0);
    float bay = floor(z/4.0);
    float phase = 4.0*fract(z/4.0);
    float altitudeY = 1.917+0.073*sin(2.517*bay);
    float u = 1.0-(phase-0.017)/3.966;
    float v = 0.5-(pos.y-altitudeY)/1.811;
    v += (u-0.51)*0.039-0.193*sq(u-0.61);
    if (bay>0.5) {
        float h = max(0.0,0.39-v);
        v += (u-0.51)*(0.29-0.19*bay);
        v += 0.087*bay*smoothstep(0.83,1.0,u)*h;
        u += (bay-0.89)*smoothstep(0.61,1.0,v)*(0.51-u)*0.211*smoothstep(0.0,0.231,min(u,1.0-u));
        v -= 0.039*bay*bell((u-0.69)*17.0);
        v -= 0.031*bay*bell((u-0.891)*11.0);
        u += 0.051*bay*smoothstep(0.51,0.93,v)*bell((u-0.69)*13.0);
    }
    vec2 uv = vec2(u,v);
    if (min(u,v)<0.0 || max(u,v)>=1.0) { return vec4(0.0); }
    vec4 ink = readPaint(uv);
    vec2 fade = smoothstep(vec2(0.0),vec2(0.061),min(uv,vec2(1.0)-uv));
    return ink*fade.x*fade.y;
}

float handStroke(vec2 p, vec2 root, vec2 tip) {
    vec2 q = p-root;
    vec2 axis = tip-root;
    float t = sat(dot(q,axis)/dot(axis,axis));
    return length(q-axis*t)-mix(0.041,0.027,t);
}
float stencil(vec2 p) {
    vec2 q = turn(p,0.19);
    float d = (length(q*vec2(0.91,0.73))-0.131)*1.13;
    d = min(d,handStroke(q,vec2(-0.079,0.009),vec2(-0.233,0.113)));
    d = min(d,handStroke(q,vec2(-0.091,0.091),vec2(-0.147,0.359)));
    d = min(d,handStroke(q,vec2(-0.031,0.117),vec2(-0.031,0.401)));
    d = min(d,handStroke(q,vec2(0.039,0.119),vec2(0.079,0.367)));
    d = min(d,handStroke(q,vec2(0.092,0.081),vec2(0.171,0.291)));
    float mist = bell(length(q-vec2(0.0,0.071))*3.1);
    return smoothstep(-0.011,0.017,d)*smoothstep(0.117,0.611,mist);
}

float daub(vec2 p, float seed) {
    if (dot(p,p)>0.061) { return 0.0; }
    float mark = 1.0-smoothstep(0.031,0.049,length(p));
    for (int i = 0; i<6; i++) {
        float b = hashCell(vec2(float(i),seed));
        vec2 offset = turn(vec2(0.091+0.073*b,0.0),float(i)*1.04719755+0.229*b+seed);
        float dist = length((p-offset)*vec2(0.941,1.111));
        mark += (1.0-smoothstep(0.021+0.013*b,0.041+0.013*b,dist))*(0.411+0.559*b);
    }
    return mark;
}
// Oxide settles in the pores and erodes on the exposed ridges.
vec3 pigmentRefined(vec3 base, vec3 p, float grain, float wet) {
    vec4 ink = mural(p.zy+vec2(grain-0.5,wet-0.5)*0.021);
    vec2 upper = vec2(1.0-6.0*fract((p.z-2.701)/6.0)/2.491, (3.179-p.y)/1.11);
    if (min(upper.x, upper.y) >= 0.0 && max(upper.x, upper.y) < 1.0) {
        vec4 older = readPaint(upper);
        float age = 0.797*smoothstep(0.17,0.541,grain)*smoothstep(2.247,2.559,p.y);
        ink += older * smoothstep(0.0,0.037,min(upper.x,1.0-upper.x))*age * (1.0 - sat(ink.b));
    }

    float salt = tile(p.yz*31.0+vec2(p.x*4.19,0.0),372.0);
    float spatter = tile(p.yz * 92.0, 1104.0);

    float erosion = smoothstep(0.391, 0.591, 0.31*salt+0.271*grain+0.139*wet+0.31*spatter);
    float mask = 0.113 + 0.831 * erosion;

    vec3 rawOchre = mix(vec3(0.239, 0.043, 0.009), vec3(0.117, 0.013, 0.004), spatter);
    vec3 charcoal = vec3(0.006, 0.005, 0.007);
    vec3 wash = vec3(0.839,0.511,0.283)*(0.773+0.373*salt);
    vec3 calcite = mix(base,wash,sat(ink.b*(0.37+0.391*mask)));
    vec3 c = mix(calcite,rawOchre,sat((ink.r*1.237+ink.b*(0.147+0.14*salt))*mask));
    c = mix(c, charcoal, sat(1.27 * ink.g * (0.437+0.69*mask)));

    float printZ = cellAt(p.z - 1.791, 4.0);
    vec2 q = vec2(-printZ, p.y - 0.973) * 1.417;
    float hand = stencil(q + vec2(grain - 0.5, salt - 0.5) * 0.047)*(0.417+0.831*salt);

    vec2 spotHi = vec2(cellAt(p.z - 2.131, 4.0), p.y - 2.791);
    vec2 spotLo = vec2(cellAt(p.z-2.817,4.0),p.y-1.057);
    vec2 spread = vec2(grain-0.5,wet-0.5)*0.053;
    float dotsHi = daub(spotHi+spread,13.0);
    float dotsLo = daub(spotLo+spread,29.0);
    vec3 stencilOchre = vec3(0.143, 0.017, 0.003);
    c = mix(c, stencilOchre, sat((hand*1.23+dotsHi*1.89+dotsLo*1.93)*(0.359+0.691*mask)*ochre));
    return c * (0.56 + 0.88 * grain);
}

// Continuous mineral veins under the iron oxide. Keep all octaves locked
// to the same length of gallery as the horse and the wall relief.
vec4 weathering(vec3 p) {
    float poolBand = 1.0-smoothstep(0.39,1.171,p.y);
    vec2 bedding = vec2(0.617*p.x+0.931*p.y,p.z+0.373*p.x-0.301*p.y);
    float flint = mineral(bedding,9.0);
    vec2 warp = bedding+vec2(0.131*flint,0.071*flint);
    float chalk = mineral(warp,37.0);
    vec2 chip = volumeAt(p*(13.0/12.0)+vec3(0.117*chalk));
    vec2 speck = volumeAt(p*(97.0/12.0)+vec3(0.147*flint));
    float split = abs(0.493-(0.619*flint+0.381*chalk));
    float line = 1.0-smoothstep(0.0011,0.013,split+0.011*(chip.x-0.47));
    float vein = 1.0-smoothstep(0.003,0.031,abs(chalk-0.341+0.183*(flint-0.41)));
    float micro = tile(warp*273.0,3276.0);
    float pores = sat(0.437+1.37*(speck.x-0.431)+0.617*(micro-0.471));
    float grit = 0.517*chip.x+0.317*chalk+0.371*pores;
    float wet = sat(0.49*poolBand+0.34*chip.x+0.63*flint+0.271*grit);
    return vec4(grit,flint,wet,0.687*line+0.277*vein);
}
vec2 fireVisibility(vec3 p, vec3 dir, int id) {
    float shadow = 1.0;
    float ambient = 1.0;
    for (int j = 0; j<4; j++) {
        float d = 0.039+0.093*sq(float(j));
        vec3 u = p+dir*d;
        float height = -u.x;
        if (id==1) { height = u.y; }
        if (id==2) { height = -u.y; }
        if (id==3) { height = u.x; }
        float gap = height-stone(chart(u,id),id);
        shadow = min(shadow,smoothstep(-0.121,0.191,gap/d));
        ambient = min(ambient,0.19+0.81*smoothstep(-0.537,0.357,gap/d));
    }
    return vec2(shadow,ambient);
}

float shaft(vec3 p) {
    vec2 portal = p.xz+vec2(0.163,0.273)*(5.617-p.y);
    if (portal.x< -0.583 || portal.x>1.923) { return 0.0; }
    float gap = fissure(portal);
    float stria = tile(portal*vec2(31.0,2.0),24.0);
    return smoothstep(-0.191,0.123,gap)*(0.447+0.79*stria);
}
vec3 shade(vec3 eye, vec3 ray, vec2 hit) {
    vec3 p = eye+ray*hit.x;
    float t = cycle();
    vec3 sky = vec3(0.221,0.429,0.731)*skylight;
    // Backscattered light wraps the high edge of the opening.
    vec3 daylight = vec3(0.0);
    float scatter = 0.0;
    if (p.y>4.39 && (hit.y==6.0 || hit.y==2.0)) {
        float mineralRim = sat(0.481+3.19*fissure(p.xz));
        float cloud = volumeAt(p/3.0+vec3(0.0,fract(time),0.0)).x;
        float edge = 0.5*cloud+0.5*tile(p.xz*17.0,204.0);
        daylight = sky*(1.391+1.911*edge+1.711*mineralRim);
        if (hit.y==6.0) { return daylight; }
        float depth = 5.617-p.y;
        scatter = exp(-depth*(6.91+8.31*edge));
        scatter += 0.113*bell(depth*2.31)*(0.617+cloud);
        scatter = sat(scatter);
    }
    if (hit.y>=4.0) { return sky*(0.071+0.397*bell((p.y-1.071)*1.61)); }
    int id = int(hit.y);
    vec3 n = normalAt(p,id,hit.x);
    vec4 crust = weathering(p);
    float grain = crust.x;
    float flint = crust.y;
    float wet = crust.z;
    vec2 chip = volumeAt(p*(107.0/12.0));
    vec3 bump = vec3(grain-0.53,chip.y*0.09,chip.x-0.51);
    if (id==1) {
        float sand = tile(vec2(p.x*131.0+37.0*p.y,p.z*147.0+117.0*p.y),1764.0);
        grain = sat(0.51+1.453*(grain-0.531)+0.271*(sand-0.5));
        bump = vec3(grain-0.5,chip.y*0.19,chip.x+0.67*sand-0.821)*1.531;
        wet *= 0.79+0.21*smoothstep(0.23,0.71,grain+0.31*(sand-0.5));
    }
    vec3 normal = normalize(n+0.317*bump);
    vec3 base = mix(vec3(0.199,0.111,0.063),vec3(0.879,0.681,0.537),smoothstep(0.29,0.719,0.611*flint+0.391*grain));
    // Fade the paint into the overhang using clearance from the opposite
    // chart. Shadow the crease from either face with the same falloff.
    float joinAO = 1.0;
    float marble = smoothstep(1.713,2.951,p.x)*(1.0-smoothstep(2.579,3.731,p.y));
    if (id==0) {
        if (p.y>2.019) {
            float clearance = -stone(chart(p,2),2)-p.y;
            joinAO = smoothstep(0.0,0.451,clearance);
        }
        base = mix(base,pigmentRefined(base,p,grain,wet),0.317+0.683*joinAO);
    } else if (id==2) {
        if (p.x>1.471) {
            float clearance = -stone(chart(p,0),0)-p.x;
            joinAO = smoothstep(0.0,0.451,clearance);
        }
    }
    base *= (0.317+0.683*marble)*(0.473+0.527*joinAO);
    base *= (0.287+1.131*grain)*(1.0-0.863*crust.w);

    vec3 flame = camera()+vec3(1.571+0.11*cos(5.0*t),-0.119+0.157*sin(3.0*t),1.231+0.317*cos(4.0*t));
    vec3 l = flame-p;
    vec3 dir = normalize(l);
    vec2 vis = fireVisibility(p,dir,id);
    float glow = 0.937+0.051*sin(t*11.0)+0.037*sin(21.0*t+1.41)+0.021*cos(43.0*t);
    float diffuse = sat(dot(normal,dir));
    float lit = diffuse*vis.x+0.193*vis.y;
    float bias = 0.181+0.819*smoothstep(2.031,3.39,p.x+0.471);
    vec3 fire = vec3(15.39,8.417,3.31)*torch*glow/(1.131+dot(l,l));
    vec3 bounced = vec3(0.239,0.119,0.061)*torch*vis.y;
    float further = bell((hit.x-5.71)*0.53);
    bounced += vec3(1.11,0.413,0.111)*further*torch;
    float spill = smoothstep(1.173,2.571,abs(p.y-1.491));
    float dark = (1.0-0.781*spill)*(0.239+0.761*smoothstep(0.317,1.073,p.y));
    float light = shaft(p);
    vec3 key = normalize(vec3(0.163,1.0,0.273));
    float blue = sat(dot(normal,key)+0.137);
    vec3 r = reflect(ray,normal);
    float rim = pow(sat(dot(r,normalize(vec3(-0.271,0.191,0.771)))),7.3);
    float fres = pow(1.0-sat(dot(-ray,normal)),3.0);
    float shine = pow(sat(dot(r,dir)),47.0);
    float poolBand = bell((p.y-0.391)*2.19);
    float oil = pow(wet,7.0)*(0.081+1.493*poolBand+0.231*spill);
    if (id==1) { oil *= 0.49+0.791*grain; }
    float dist = smoothstep(3.31,11.31,hit.x);
    vec3 cool = sky*(0.013+blue*(1.171*light+0.593*dist)+0.093*dist);
    vec3 gloss = fire*(0.121*shine*vis.x+0.013*fres);
    gloss += sky*(0.47*rim+0.391*light*fres+0.039*poolBand*fres);
    vec3 heat = (fire*lit+bounced)*dark*(0.297+0.703*bias);
    float rake = smoothstep(0.17,0.661,abs(normal.x));
    vec3 pendant = mix(sky*0.691,vec3(0.657,0.271,0.051)*torch,smoothstep(-0.21,0.39,normal.x));
    float overhang = smoothstep(2.239,3.431,p.y)*(0.231+0.769*wet);
    float collar = (0.117+0.237*fres)*rake*(0.39+grain);
    float caveFire = smoothstep(1.939,2.487,p.x)*bell((p.y-0.263)*5.317)*torch*bell((p.z-camera().z-0.391)*1.63);
    float foot = smoothstep(0.17,0.43,p.y)*(1.0-smoothstep(0.61,0.93,p.y));
    heat *= 1.0-0.617*foot*sat(1.0-normal.y);
    float back = bell((p.y-1.3)*0.877)*dist;
    cool += sky*(0.317+0.731*rim)*back;
    gloss += sky*dist*(0.231*rim+0.197*fres);
    if (id==1) { heat += torch*vec3(1.831,0.661,0.191)*sat(normal.y); }
    vec3 lower = vec3(0.663,0.217,0.047)*poolBand*oil*(0.059+0.337*shine)*torch;
    vec3 color = base*(cool+heat+vec3(0.014))+gloss*oil+lower+vec3(1.813,0.397,0.061)*caveFire*(0.037+0.971*grain)+pendant*overhang*(collar+0.411*rim);
    return mix(color,daylight,scatter);
}
// Integrate lit dust along the eye ray. The same shaft test illuminates
// the nearest rock. Drift travels a full field period each loop.
vec3 veil(vec3 eye, vec3 ray, vec2 hit, vec3 color) {
    float farZ = min(hit.x,18.9);
    if (farZ<3.0 || ray.x>0.411) { return color; }
    float through = 1.0;
    vec3 sum = vec3(0.0);
    float span = farZ/14.0;
    float t = fract(time);
    vec3 sky = vec3(0.191,0.361,0.577)*skylight;
    for (int i = 0; i<14; i++) {
        float d = (float(i)+0.5)*span;
        vec3 p = eye+d*ray;
        vec3 q = p*vec3(0.117,0.193,0.08333333333)-vec3(t,0.0,0.0);
        vec2 vapor = volumeAt(q);
        float wet = bell((p.y-0.731)*1.513);
        float fog = smoothstep(0.27,0.711,vapor.x+0.131*wet);
        float beam = shaft(p)*smoothstep(1.791,5.31,d);
        float density = (0.071+0.143*wet+0.073*beam)*fog;
        float a = 1.0-exp(-density*span);
        float second = smoothstep(5.0,11.71,d);
        float cloud = smoothstep(0.271,0.733,vapor.x+0.071*vapor.y);
        vec3 source = sky*(0.073+1.511*beam+0.053*wet);
        source += vec3(0.437,0.671,0.941)*skylight*second*(0.079+0.913*cloud)*(wet+0.271);
        sum += source*a*through;
        through *= 1.0-a;
    }
    return mix(color,sum+through*color,smoothstep(3.0,6.31,farZ)*(1.0-smoothstep(0.191,0.411,ray.x)));
}
// Mirror the gallery across the pool. Each drop expands into a fading
// packet of capillaries. Both the drop positions and the wave slope wrap.
vec4 poolRefined(vec3 eye, vec3 ray, float depth) {
    vec3 p = eye+ray*depth;
    float t = cycle();
    vec2 q = p.xz*vec2(1.0,3.0);
    float surge = tile(q*3.5-vec2(0.0,0.331*sin(t)),126.0);
    float choppy = tile(q*6.5+vec2(0.317*cos(t*2.0),0.491*sin(t)),234.0);
    vec2 cell = floor(p.xz);
    float seed = hashCell(vec2(cell.x,cell.y-12.0*floor(cell.y/12.0)));
    float age = fract(5.0*fract(time)+seed*41.3);
    vec2 delta = fract(p.xz)-vec2(0.37+0.26*seed,0.51+0.11*cos(73.1*seed));
    float radius = length(delta);
    float s = radius-0.359*age;
    float ring = sin(s*229.7)*bell(s*17.0)*sq(sin(3.14159*age))*smoothstep(0.17,0.67,seed);
    vec2 ripple = 0.017*ring*delta/max(0.011,radius);
    vec3 n = normalize(vec3(0.017*(surge-0.5)+ripple.x,1.0,0.027*(choppy-0.5)+ripple.y));
    float fresnel = 0.147+0.791*pow(1.0-sat(-dot(ray,n)),3.0);
    float edge = smoothstep(0.0,0.141,0.163-stone(chart(p,1),1));
    return vec4(reflect(ray,n),pools*(fresnel+0.37)*(0.59+0.41*edge));
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 record = gatherHit(uv);
    vec2 h = record.xy;
    vec3 c = vec3(0.0);
    float z = h.x;
    vec3 origin = eye;
    vec3 dir = ray;
    float gain = 1.0;
    if (record.z<0.0) {
        z = (eye.y-0.163)/min(-0.0001,ray.y);
        vec4 bounce = poolRefined(eye,ray,-z);
        origin = eye-ray*z;
        dir = bounce.xyz;
        gain = bounce.w;
    }
    c = shade(origin,dir,h);
    if (record.w>0.0 && record.w<1.0) {
        float upper = smoothstep(4.51,5.551,origin.y+dir.y*h.x);
        vec3 lip = vec3(0.073,0.163,0.27)*skylight;
        if (h.y==6.0) { c = mix(lip,c,mix(sq(record.w),1.0,upper)); }
        else { c = mix(c,lip*4.1,record.w*(1.0-upper)); }
    }
    if (z<0.0) {
        c = vec3(0.013,0.009,0.009)+c*gain/(vec3(1.0)+0.419*c);
        h = vec2(-z,5.0);
    }
    return vec4(veil(eye,ray,h,c),z);
}

void main() { fragColor = draw(v_texCoord); }

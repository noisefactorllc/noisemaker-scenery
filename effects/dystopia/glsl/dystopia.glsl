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
uniform float rift;
uniform float sunHeight;
uniform float dust;
uniform float wind;
uniform float ash;
uniform float unfold;
uniform float upheaval;
uniform float particles;
uniform float focus;
uniform float aperture;
in vec2 v_texCoord;
out vec4 fragColor;

uniform highp sampler2D fieldTex;
uniform highp sampler2D blockTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D sunTex;
uniform highp sampler2D rangeTex;
uniform highp sampler2D peakTex;
uniform highp sampler2D cellTex;

// Explicit interpolation keeps the world grid continuous on nearest-sampled surfaces.
vec3 fields(vec2 uv) {
    vec2 xy = clamp(uv*768.0-vec2(0.5),vec2(0.0),vec2(766.999));
    ivec2 i = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec3 a = texelFetch(fieldTex,i,0).rgb;
    vec3 b = texelFetch(fieldTex,i+ivec2(1,0),0).rgb;
    vec3 c = texelFetch(fieldTex,i+ivec2(0,1),0).rgb;
    vec3 d = texelFetch(fieldTex,i+ivec2(1,1),0).rgb;
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

// Integer avalanche keeps the same masonry and rock field on both backends.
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

float strata(vec2 origin) {
    vec2 p = origin;
    float v = 0.0;
    float a = 0.52;
    for (int i = 0; i < 5; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

// A single pair of neighbouring cell distances controls both the
// displaced salt lip in the height field and its glancing highlights.
vec4 mineral(vec2 p) {
    vec2 base = floor(p);
    vec2 f = fract(p);
    float nearest = 8.0;
    float second = 8.0;
    vec2 pore = vec2(0.0);
    for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
            vec2 g = vec2(float(i),float(j));
            vec2 cell = base+g;
            vec2 seed = vec2(hashCell(cell+vec2(13.0,29.0)),hashCell(cell+vec2(57.0,83.0)));
            vec2 r = f-g-vec2(0.19)-0.62*seed;
            float d = dot(r,r);
            if (d < nearest) {
                second = nearest;
                nearest = d;
                pore = r;
            } else { second = min(second,d); }
        }
    }
    return vec4(sqrt(nearest),sqrt(second)-sqrt(nearest),pore);
}

float saltJoint(vec2 p) {
    vec2 warp = vec2(noise2(p*2.77),noise2(p*7.13));
    return mineral(p*vec2(0.504,0.604)+warp*vec2(0.073,0.028)).y;
}

float basin(vec2 p) {
    float phase = 6.28318530718*fract(time);
    float wave = sin(0.61*p.x+0.36*p.y-2.0*phase+1.6*sin(p.y*0.28+phase));
    float channel = abs(7.2*sin((p.x-1.85*sin(p.y*0.34)-0.055*p.y)*0.14));
    float heave = upheaval*pow(0.5+0.5*wave,4.0);
    float bed = smoothstep(0.92,6.4,channel+1.9*noise2(p*0.65));
    vec2 q = p*vec2(0.34,0.56);
    float ridge = strata(q+vec2(noise2(q*1.7),0.0));
    float rock = 0.035*ridge+bed*((1.42+2.0*heave)*ridge*ridge-0.085+0.47*heave);
    float joint = saltJoint(p);
    float lip = smoothstep(0.0,0.093,joint)*(1.0-smoothstep(0.098,0.31,joint));
    float uplift = 0.064*lip-0.017*(1.0-smoothstep(0.0,0.075,joint));
    // Crags rise in ledges along an inclined bedding plane.
    float layer = 3.52*rock+0.17*p.x-0.063*p.y+0.29*noise2(p*1.34);
    float face = rock+0.087*(smoothstep(0.39,0.61,fract(layer))-fract(layer));
    float shelf = smoothstep(0.17,0.59,rock)*(0.37+0.57*noise2(p*vec2(4.6,2.1)));
    return mix(rock,face,shelf)+uplift*(0.47+0.69*ridge)*(1.0-smoothstep(0.12,0.43,rock));
}

// Intersect tight group bounds before projecting a ray into each solid.
// Return the entry distance and block index. A negative index means sky.
vec2 city(vec3 eye, vec3 ray, float limit) {
    vec2 best = vec2(limit,-1.0);
    vec3 inv = vec3(1.0)/(ray+vec3(0.0000001));
    for (int g = 0; g < 16; g++) {
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 a = (lo.xyz-eye)*inv;
        vec3 b = (hi.xyz-eye)*inv;
        vec3 entry = min(a,b);
        vec3 leave = max(a,b);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(leave.x,min(leave.y,leave.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 p = eye-texelFetch(blockTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(blockTex,ivec2(1,i),0);
            vec4 v = texelFetch(blockTex,ivec2(2,i),0);
            vec4 w = texelFetch(blockTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,p),dot(v.xyz,p),dot(w.xyz,p));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 size = vec3(u.w,v.w,w.w);
            vec3 reciprocal = vec3(1.0)/(d+vec3(0.0000001));
            vec3 front = -o*reciprocal-size*abs(reciprocal);
            vec3 back = -o*reciprocal+size*abs(reciprocal);
            float t = max(front.x,max(front.y,front.z));
            if (t > 0.001 && t < best.x && t <= min(back.x,min(back.y,back.z))) {
                best = vec2(t,float(i));
            }
        }
    }
    return best;
}

// Project world positions onto the sun's orthographic depth grid. Compare
// depth before filtering so light leaks do not follow hard silhouettes.
float visibility(vec3 p, vec2 solar, float originX) {
    vec2 plane = p.xy-p.z*solar-vec2(originX,0.0);
    vec2 pos = plane*8.0+vec2(255.5,127.5);
    ivec2 i = clamp(ivec2(floor(pos)),ivec2(0),ivec2(510,254));
    vec2 f = fract(pos);
    vec4 z = vec4(texelFetch(sunTex,i,0).x,texelFetch(sunTex,i+ivec2(1,0),0).x,
                  texelFetch(sunTex,i+ivec2(0,1),0).x,texelFetch(sunTex,i+ivec2(1,1),0).x);
    vec4 occluded = smoothstep(vec4(0.13),vec4(0.54),z-vec4(p.z));
    float shade = mix(mix(occluded.x,occluded.y,f.x),mix(occluded.z,occluded.w,f.x),f.y);
    return 1.0-shade*(1.0-smoothstep(14.0,15.8,max(abs(plane.x)*0.5,abs(plane.y))));
}

vec3 stone(vec2 hit, vec3 world, vec3 ray, vec3 light, float sun, float px) {
    int i = int(hit.y);
    vec4 center = texelFetch(blockTex,ivec2(0,i),0);
    vec4 u = texelFetch(blockTex,ivec2(1,i),0);
    vec4 v = texelFetch(blockTex,ivec2(2,i),0);
    vec4 w = texelFetch(blockTex,ivec2(3,i),0);
    vec3 point = world-center.xyz;
    vec3 local = vec3(dot(u.xyz,point),dot(v.xyz,point),dot(w.xyz,point));
    vec3 edge = vec3(u.w,v.w,w.w)-abs(local);
    float bevel = min(0.042+0.4*px,0.38*min(u.w,min(v.w,w.w)));
    vec3 weight = sign(local)*(vec3(1.0)-smoothstep(vec3(0.0),vec3(bevel),edge));
    vec3 n = normalize(weight.x*u.xyz+weight.y*v.xyz+weight.z*w.xyz);
    vec2 p = local.xy;
    float circuit = center.w;
    if (edge.x < min(edge.y,edge.z)) { p = local.zy; circuit = 0.0; }
    if (edge.y < min(edge.x,edge.z)) { p = local.xz; circuit = 0.0; }
    if (i < 50) { p.y += center.y; }
    if (circuit > 0.0) { p.y += v.w-circuit; }
    vec2 patina = p+vec2(7.3,2.16)*float(i);
    float streak = strata(patina*vec2(10.0,0.39));
    vec2 panel = floor(patina*vec2(6.0,1.9));
    float plate = hashCell(panel);
    float rib = smoothstep(0.38,0.49,abs(fract(patina.x*6.0)-0.5));
    float cut = smoothstep(0.43,0.49,abs(fract(patina.y*1.9)-0.5));
    // Suppress subpixel ribs and indicators along grazing faces.
    float width = px/max(0.18,abs(dot(ray,n)));
    float detail = 1.0-smoothstep(0.026,0.124,width);
    float material = (0.18+1.76*streak*streak)*max(0.05,1.0+detail*(0.73*plate-0.65*rib-0.45*cut));
    // Edge wear catches the low, hot light reflected by the salt basin.
    float wear = exp(-abs(fract(patina.x*1.8)-0.19-0.014*plate)*31.0)*detail;
    material += wear*(0.1+0.55*plate);
    // Look past the chipped lip into recessed metal bays. Project the
    // view into each block's tangent frame, including the rotating gates.
    vec3 tangent = u.xyz;
    vec3 vertical = v.xyz;
    if (edge.x < min(edge.y,edge.z)) { tangent = w.xyz; }
    if (edge.y < min(edge.x,edge.z)) { vertical = w.xyz; }
    float facing = max(0.16,-dot(ray,n));
    vec2 parallax = vec2(dot(tangent,ray),dot(vertical,ray))/facing;
    vec2 bay = patina*vec2(1.87,0.76);
    vec2 inlay = (fract(bay)-vec2(0.5))*vec2(0.535,1.316);
    float id = hashCell(floor(bay));
    vec2 gutter = vec2(0.233,0.595)-abs(inlay);
    float reveal = min(gutter.x,gutter.y);
    float resolve = 1.0-smoothstep(0.047,0.174,width);
    float recess = smoothstep(0.29,0.7,id)*smoothstep(-width,width,reveal)*resolve;
    vec2 well = inlay+parallax*(0.019+0.034*id);
    float slat = abs(fract(9.4*well.y)-0.5);
    float louver = smoothstep(0.08,0.37,slat)*(1.0-smoothstep(0.014,0.064,width));
    float trim = exp(-abs(reveal+0.011)/max(0.005,width*0.55))*min(1.0,0.014/width);
    float abrasion = noise2(patina*vec2(74.0,15.0));
    material *= 1.0-recess*(0.31+0.53*louver);
    material *= 1.0+detail*0.47*(abrasion-0.5);
    // Vesicles in the basalt retain a broken, glassy lip on the side
    // facing the light. Resolve pits in the moving local tangent frame.
    vec4 pores = mineral(patina*vec2(4.4,3.6)+vec2(0.275*streak,0.171*abrasion));
    float pit = 1.0-smoothstep(0.055,0.215,pores.x);
    float crust = smoothstep(0.09,0.19,pores.x)*(1.0-smoothstep(0.19,0.25,pores.x));
    float erode = smoothstep(0.19,0.67,streak+0.19*(plate-0.5))*detail;
    vec3 wall = tangent*pores.z+vertical*pores.w;
    n = normalize(n+wall*(3.76*crust-6.31*pit)*erode+detail*(0.19*abrasion-0.095)*tangent);
    material *= 1.0-0.87*pit*erode;
    material += 0.95*crust*erode*(0.27+0.73*plate);
    float poreFacing = clamp(dot(normalize(wall+vec3(0.00001)),light),-1.0,1.0);
    float lipShadow = smoothstep(0.03,0.158,pores.x)*(1.0-smoothstep(0.158,0.249,pores.x));
    material *= 1.0-0.73*erode*lipShadow*max(poreFacing,0.0);
    float diffuse = max(0.0,dot(n,light))*sun;
    float rim = pow(1.0-clamp(-dot(ray,n),0.0,1.0),4.0);
    float fill = max(0.0,dot(n,vec3(0.965,0.15,0.19)));
    float bounce = fill*(0.57+0.43*smoothstep(0.05,2.1,world.y));
    if (i >= 50) { bounce *= 0.38; }
    vec3 col = (vec3(0.012,0.006,0.009)+vec3(0.95,0.237,0.039)*diffuse+vec3(0.56,0.127,0.024)*bounce)*material;
    float flutes = smoothstep(0.36,0.5,abs(fract(patina.x*1.8)-0.5));
    col *= 1.0-0.65*mix(0.14,flutes,1.0-smoothstep(0.06,0.29,width));
    col += vec3(1.3,0.39,0.10)*rim*(0.045+diffuse+0.23*bounce);
    // Broad reflected skylight separates oxidized plates even in full shade.
    vec3 bounceRay = reflect(ray,n);
    float skyBand = exp(-5.7*abs(bounceRay.y-0.11));
    float edgeSun = pow(max(0.0,dot(bounceRay,light)),42.0);
    float sheen = (0.25+0.75*plate)*(0.38+0.61*streak);
    float enamel = (0.048+0.19*skyBand)*sheen*(1.0-0.75*recess);
    col += vec3(0.56,0.294,0.195)*enamel*(0.29+0.71*material);
    col += vec3(1.41,0.67,0.22)*(0.025+0.15*bounce+0.41*diffuse)*trim*resolve*(0.39+id);
    col += vec3(3.8,1.34,0.32)*edgeSun*sun*(0.16+0.9*sheen);
    // The stepped slabs throw red spill onto the darker undersides.
    if (i>100 && i<120) {
        float radial = max(abs(local.x)/u.w,abs(local.z)/w.w);
        float cavity = exp(-11.0*abs(radial-0.73))*max(0.0,-n.y);
        float strips = 0.49+0.51*cos(12.5663706*fract(time)+float(i)*0.74+13.0*radial);
        col += vec3(0.78,0.081,0.01)*cavity*(0.04+0.49*strips)*(0.24+0.76*plate);
    }
    float shelf = abs(well.y-0.277+0.093*plate);
    float dial = exp(-shelf/max(0.007,width))*min(1.0,0.014/width);
    float slots = smoothstep(0.06,0.31,abs(fract(well.x*13.0)-0.5));
    float stream = 0.58+0.42*cos(18.84955592*fract(time)+id*71.0+4.0*well.x);
    col += vec3(3.87,0.89,0.102)*recess*stream*dial*slots*smoothstep(0.71,0.94,id)*detail;
    float beacon = 0.0;
    if (circuit < 0.0) {
        beacon = exp(-abs(p.x+0.19)/max(0.005,px*0.57))*smoothstep(4.0,4.1,p.y)*(1.0-smoothstep(8.8,8.81,p.y));
        beacon *= (0.34+0.66*smoothstep(0.05,0.10,fract(p.y*3.2)));
    }
    float lights = step(0.934,plate)*exp(-abs(fract(patina.y*1.9)-0.51)/max(0.018,width*0.67));
    if (circuit > 0.0) {
        float scan = 0.55+0.45*cos(12.5663706*fract(time)+p.x*3.0);
        float line = exp(-abs(p.y)/max(0.009,px*0.6))*min(1.0,0.022/max(px,0.001));
        col += vec3(5.3,0.46,0.022)*scan*(line+0.08*exp(-abs(p.y)*14.0));
    }
    if ((i < 50 || i >= 130) && world.y < 2.18) {
        float saltLine = 0.7+0.41*streak+0.25*abrasion;
        float height = world.y-saltLine;
        float clump = smoothstep(0.41,0.72,strata(patina*vec2(4.8,3.2)+vec2(2.3,1.1)));
        float deposit = clump*(1.0-smoothstep(-0.67,0.23,height));
        float rimSalt = exp(-14.0*abs(height))*(0.18+0.82*abrasion);
        vec3 crystal = vec3(1.61,1.06,0.664)*(0.236+1.02*diffuse+0.56*bounce);
        col = mix(col,crystal,clamp(0.77*deposit+0.6*rimSalt,0.0,0.88));
    }
    if (i >= 50 && i < 100 && i != 96) {
        // One distance vanishes on every panel. The second closest plane
        // measures proximity to a fracture along its perimeter.
        float seam = min(max(edge.x,edge.y),max(min(edge.x,edge.y),edge.z));
        float ember = 0.53+0.47*sin(12.5663706*fract(time)+float(i)*1.17);
        float fracture = noise2(patina*vec2(4.56,6.19)+vec2(0.63*streak,0.47*abrasion));
        float burn = 1.0-smoothstep(0.002,0.036+0.029*id,seam+0.149*(0.53-fracture));
        float interior = 1.0-smoothstep(-0.42,0.68,local.y/v.w);
        float broad = exp(-10.0*max(0.0,seam));
        col += vec3(3.37,1.17,0.237)*(0.77*burn+0.15*broad)*ember*(0.39+0.61*streak)*(0.18+0.82*interior)*smoothstep(0.44,0.81,fracture);
    }
    return col+vec3(4.3,0.14,0.009)*(beacon+lights*detail*min(1.0,0.028/max(width,0.001)));
}

vec4 scene(vec2 pixel) {
    float phase = 6.28318530718*fract(time);
    vec2 orbit = vec2(cos(phase),sin(phase));
    float aspect = resolution.x/resolution.y;
    float scale = max(1.0,1.37/aspect);
    vec2 uv = (pixel-vec2(0.5))*vec2(aspect,1.0)*scale;
    float footprint = abs(dFdy(uv.y));
    vec3 eye = vec3((travel-0.5)*72.0,1.9+3.9*altitude,(approach-0.5)*10.0);
    vec3 ray = normalize(vec3(uv.x-0.002*eye.x+0.09*orbit.y,uv.y+0.144,1.13));
    vec2 view = ray.xy/ray.z;
    vec2 solar = vec2(0.201,0.113+0.30*sunHeight);
    vec3 light = normalize(vec3(solar,1.0));
    float radius = length(view-solar);
    vec2 drift = vec2(0.62*wind,0.09*orbit.y);
    vec2 hit = city(eye,ray,150.0);
    float originX = floor(eye.x*8.0)*0.125;
    float limit = min(50.0,hit.x);
    float t = 0.2;
    bool ground = false;
    vec2 origin = floor(vec2((travel-0.5)*72.0,(approach-0.5)*10.0)*16.0)/16.0;
    float ceiling = 1.62+2.58*upheaval;
    if (ray.y < 0.09 && (ray.y < 0.0 || eye.y <= ceiling)) {
        if (ray.y < -0.001) { t = max(t,(ceiling-eye.y)/ray.y); }
        vec2 inv = vec2(1.0)/max(abs(ray.xz),vec2(0.000001));
        float signX = step(0.0,ray.x);
        float stride = min(inv.x,inv.y);
        float slope = min(0.0,ray.y)*stride;
        for (int i = 0; i < 320; i++) {
            if (t >= limit) { break; }
            vec3 q = eye+t*ray;
            if (ray.y >= 0.0 && q.y > ceiling) { break; }
            vec2 grid = (q.xz-origin)*16.0+vec2(383.5,-0.5);
            if (min(grid.x,grid.y) < 0.0 || max(grid.x,grid.y) >= 767.0) {
                float clearance = q.y-basin(q.xz);
                if (clearance < 0.001+t*0.00017) { ground = true; break; }
                t += max(0.014+t*0.004,clearance*0.59);
                continue;
            }
            vec4 cap = texelFetch(peakTex,ivec2(grid*0.125),0);
            if (q.y+slope > cap.z) { t += stride; continue; }
            if (q.y+0.5*slope > cap.y) { t += 0.5*stride; continue; }
            vec2 ring = abs(vec2(signX,1.0)-fract(grid*0.125))*inv;
            float escape = 0.5*min(ring.x,ring.y);
            if (q.y+min(0.0,ray.y)*escape > cap.x) {
                t += escape+0.000009;
                continue;
            }
            // Solve the ray's height above the bilinear patch between
            // consecutive grid crossings, including both tangency roots.
            vec2 f = fract(grid);
            vec2 edge = abs(vec2(signX,1.0)-f)*inv;
            float span = min(edge.x,edge.y)*0.0625;
            vec4 h = texelFetch(cellTex,ivec2(grid),0);
            vec2 v = ray.xz*16.0;
            vec2 delta = vec2(h.y-h.x,h.z-h.x);
            float twist = h.w-h.y-h.z+h.x;
            float c = q.y-h.x-dot(delta,f)-twist*f.x*f.y;
            if (c <= 0.0) { ground = true; break; }
            float b = ray.y-dot(delta,v)-twist*(v.x*f.y+v.y*f.x);
            float disc = b*b+4.0*twist*v.x*v.y*c;
            if (disc >= 0.0) {
                float divisor = sqrt(disc)-b;
                if (span*divisor >= 2.0*c) {
                    t += 2.0*c/max(0.0000001,divisor);
                    ground = t < limit;
                    break;
                }
            }
            t += span+0.000009;
        }
    }
    float glow = exp(-4.7*radius);
    vec3 haze = vec3(1.46,0.32,0.065)+vec3(1.9,0.95,0.24)*glow;
    vec3 col = haze;
    if ((!ground && hit.y < 0.0) || (ground && t > 21.0 && hit.x > 28.0)) {
        vec2 sky = view*vec2(2.8,6.4);
        float cloud = strata(sky-drift*0.25+vec2(3.0,1.4));
        float veil = strata(sky*vec2(1.6,3.8)+vec2(cloud*1.3,cloud)-drift);
        col = mix(haze,vec3(0.29,0.035,0.016),smoothstep(0.02,0.65,view.y+0.32*(cloud-0.5)));
        col *= exp((veil-0.5)*1.65+(cloud-0.5)*1.1);
        col += vec3(2.4,1.06,0.25)*glow*glow;
        float disc = 1.0-smoothstep(0.074,0.076+footprint,radius);
        float cirrus = strata(view*vec2(7.0,58.0)-drift+vec2(0.0,cloud*3.1+0.95*veil));
        disc *= 0.29+0.71*smoothstep(0.23,0.65,cirrus);
        col *= 0.72+0.47*cirrus;
        // Turbulent extinction across the sun and silver lining at the
        // edges of high cloud. Both move on the same orbit as the dust.
        float filaments = noise2(view*vec2(52.0,274.0)+vec2(4.7*veil,1.16*cloud)-drift*2.4);
        float obscurity = veil+0.39*(cirrus-0.5)+0.12*(filaments-0.5);
        float silver = exp(-8.0*abs(obscurity-0.48))*exp(-6.3*radius);
        col += vec3(1.32,0.652,0.19)*silver;
        float limb = sqrt(max(0.0,1.0-177.78*radius*radius));
        float transmit = 0.34+0.66*smoothstep(0.23,0.67,obscurity+view.y*0.27);
        col += vec3(11.7,8.6,4.65)*disc*transmit*(0.41+0.73*limb);
        col *= 0.87+0.22*filaments+0.062*silver;
        // Slant through two wind shears in the high deck. A second
        // density reading toward the sun picks out the underside of curls.
        vec2 shelfUV = sky*vec2(1.11,0.71)-drift*0.78+vec2(0.7*veil,0.48*cloud);
        vec2 shear = vec2(0.27*orbit.y,0.18*orbit.x);
        float high = strata(shelfUV+shear+vec2(0.23*cirrus,0.0));
        float facing = strata(shelfUV+shear+vec2(0.23*cirrus,0.0)+vec2(0.09,-0.14));
        float thickness = smoothstep(0.37,0.73,high+0.18*veil+0.12*filaments);
        float edgeLit = smoothstep(0.018,0.207,high-facing+0.082*(cirrus-0.5));
        float lid = smoothstep(0.071,0.48,view.y)*(1.0-smoothstep(0.83,1.65,view.y));
        col *= 1.0-0.74*thickness*lid;
        col += vec3(3.02,0.978,0.211)*edgeLit*lid*exp(-3.06*radius)*(0.41+0.69*filaments);
        col += vec3(0.58,0.193,0.027)*lid*pow(smoothstep(0.26,0.66,cirrus),3.0)*exp(-2.8*radius);
        // Receding escarpments and the fine, irregular line of the buried city.
        for (int i = 0; i < 3; i++) {
            float k = float(i);
            if (view.y > 0.27) { break; }
            vec4 rangeInfo = texelFetch(rangeTex,ivec2(int(pixel.x*resolution.x),i),0);
            float x = rangeInfo.x;
            float edge = rangeInfo.y;
            float tower = rangeInfo.z;
            float shelf = rangeInfo.w;
            float h = edge-view.y;
            if (h < -0.006) { continue; }
            float ledge = noise2(vec2(x*163.0+k,view.y*45.0));
            float furrow = noise2(vec2(89.0*x+11.0*h,17.0*h+k));
            float tilt = view.y+0.074*x+0.037*shelf;
            float gullies = noise2(vec2(x*12.0,tilt*94.0+0.38*ledge));
            float bed = noise2(vec2(16.1*x,185.0*tilt+0.21*furrow+1.3*gullies));
            float pylon = exp(-210.0*abs(h))*tower;
            float wall = (0.59-0.165*k)*(0.44+0.176*furrow+0.43*gullies+0.49*bed+0.077*ledge);
            wall *= 1.0-0.47*tower*exp(-57.0*abs(h));
            float rimRock = exp(-124.0*abs(h))*(0.24+0.68*bed);
            vec3 face = haze*wall+vec3(0.46,0.131,0.042)*(rimRock+pylon);
            float mist = smoothstep(0.012,0.146,h+0.03*(ledge-0.5));
            vec3 ridgeColor = mix(face,haze*0.78,mist*(0.73-0.11*k));
            col = mix(col,ridgeColor,smoothstep(-0.002,0.0,h+0.005*(ledge-0.5)));
        }
    }
    vec3 background = col;
    float dist = min(hit.x,150.0);
    if (!ground && hit.y >= 0.0) {
        vec3 world = eye+hit.x*ray;
        col = stone(hit,world,ray,light,visibility(world,solar,originX),hit.x*footprint);
    }
    if (ground) {
        dist = t;
        vec3 q = eye+t*ray;
        vec2 p = q.xz;
        float e = max(0.036,t*footprint);
        vec2 dx = vec2(e,0.0);
        vec2 dz = dx.yx;
        float grit = strata(p*17.0);
        // Sample the height cache for both the shading normal and low-angle
        // horizon occlusion. Spread the taps as their projected footprint grows.
        vec2 terrainUV = (p-origin)/48.0+vec2(0.5,0.0);
        float nx = fields(terrainUV-dx/48.0).r-fields(terrainUV+dx/48.0).r;
        float nz = fields(terrainUV-dz/48.0).r-fields(terrainUV+dz/48.0).r;
        vec3 n = normalize(vec3(nx,2.0*e,nz)+e*0.83*(grit-0.5)*vec3(1.0,0.0,-1.0));
        float shadow = visibility(q,solar,originX);
        float valley = 0.0;
        float relief = 0.0;
        float span = 0.17;
        for (int j = 0; j < 5; j++) {
            vec2 offset = span*light.xz/48.0;
            float rise = (fields(terrainUV+offset).r-q.y)/span;
            valley = max(valley,rise-light.y);
            relief += max(0.0,rise+(fields(terrainUV-offset).r-q.y)/span);
            span *= 2.15;
        }
        float inside = 1.0-smoothstep(0.38,0.49,max(abs(terrainUV.x-0.5),terrainUV.y-0.5));
        float ao = 1.0-inside*0.58*smoothstep(0.06,1.15,relief);
        shadow *= 1.0-inside*0.87*smoothstep(0.0,0.24,valley);
        // Wind ripples run obliquely across the dune faces. Fade the
        // high frequencies by their grazing-angle footprint.
        float spanPx = t*footprint/max(0.16,abs(dot(n,ray)));
        float resolve = 1.0-smoothstep(0.032,0.137,spanPx);
        float scarp = noise2(p*vec2(3.2,1.3));
        float ripples = dot(p,vec2(24.0,41.0))+5.1*scarp+0.78*sin(phase*2.0+4.0*p.x);
        float flute = 0.77*cos(ripples)+0.23*sin(2.0*ripples);
        float reliefMask = resolve*(0.34+0.66*smoothstep(0.038,0.22,q.y));
        n = normalize(n+vec3(0.101,0.0,0.178)*flute*reliefMask);
        float diffuse = max(0.0,dot(n,light))*shadow;
        float sand = strata(p*vec2(1.8,4.2)+vec2(grit));
        float bright = smoothstep(0.31,0.69,sand+0.53*(grit-0.5));
        col = vec3(0.009,0.006,0.008)+vec3(1.14,0.24,0.042)*ao*(0.065+diffuse)*(0.09+bright*1.6);
        float salt = 1.0-smoothstep(0.023,0.048,fields(terrainUV).r+0.055*(grit-0.5));
        // A rough reflective film pools on the salt flats. Trace the
        // skyline only here, keeping reflected silhouettes in world space.
        vec3 reflected = reflect(ray,n);
        float highlight = pow(max(0.0,dot(reflected,light)),135.0);
        col += vec3(0.61,0.23,0.065)*shadow*highlight*bright;
        if (salt > 0.01) {
            vec3 surface = normalize(vec3(0.0,1.0,0.0)+n*0.17+vec3(0.0,0.0,0.12)*(sand-0.5));
            vec3 bounce = reflect(ray,surface);
            vec2 mirror = city(q+0.05*bounce,bounce,56.0);
            float opening = 0.075+0.925*smoothstep(0.0,58.0,mirror.x);
            float glint = exp(-9.0*abs(bounce.x-solar.x));
            float gleam = smoothstep(0.988,0.999,dot(bounce,light));
            vec3 sheen = vec3(1.9,0.65,0.14)*(0.27+glint*1.68)+vec3(5.6,2.3,0.63)*gleam;
            col += salt*opening*sheen*bright*(0.29+0.71*shadow);
        }
        // Evaporation leaves a pale crust around the low basins and
        // catches airborne sand just above the advancing lip.
        float crust = exp(-abs(q.y-0.061-0.056*scarp)*42.0);
        float driftSand = noise2(p*vec2(0.52,3.87)+vec2(2.61*wind,orbit.x*0.62+0.62*grit));
        float spume = smoothstep(0.46,0.86,driftSand)*exp(-3.3*max(q.y,0.0));
        col += vec3(0.62,0.246,0.075)*(0.45*crust*bright+0.34*spume*dust)*(0.17+0.83*shadow);
        float joint = saltJoint(p);
        float flatSalt = smoothstep(0.61,0.879,n.y)*(1.0-smoothstep(0.119,0.47,q.y));
        float fissure = (1.0-smoothstep(0.008,0.049+0.4*spanPx,joint))*resolve;
        float lip = smoothstep(0.035,0.093,joint)*(1.0-smoothstep(0.099,0.24,joint));
        float halite = flatSalt*resolve;
        float glaze = halite*(0.58+0.42*bright)*lip;
        vec3 crystals = vec3(1.75,1.19,0.718)*(0.28+1.09*diffuse+0.23*shadow);
        col = mix(col,crystals,glaze*(0.73+0.26*grit));
        float spark = pow(max(0.0,dot(reflected,light)),26.0);
        col *= 1.0-0.78*fissure*flatSalt;
        col += vec3(2.46,0.74,0.14)*fissure*halite*(0.08+1.46*spark)*(0.24+0.76*shadow);
        float stone = smoothstep(0.04,0.59,q.y);
        float rockDust = strata(vec2(p.x+0.61*p.y,q.y)*vec2(7.3,26.7)+vec2(0.32*scarp,0.17*grit));
        float band = exp(-29.0*abs(q.y-0.21-0.22*scarp+0.18*rockDust));
        float shell = smoothstep(0.43,0.79,0.71*grit+0.44*rockDust);
        vec3 chalk = vec3(1.34,0.86,0.44)*(0.19+diffuse+0.15*shadow);
        col = mix(col,chalk,resolve*stone*shell*(0.26+0.68*band));
        col += vec3(0.418,0.143,0.058)*resolve*ao*(0.52+0.68*diffuse)*rockDust;
        float sharp = noise2(p*vec2(84.0,97.0));
        float quartz = smoothstep(0.822,0.98,sharp)*resolve*shadow;
        float facets = pow(max(0.0,dot(reflected,light)),17.0);
        col += vec3(3.19,1.45,0.48)*quartz*(0.17+1.56*facets);
        col *= 1.0+reliefMask*(0.23*flute+0.21*(sharp-0.5));
        float fault = abs(sin(0.61*p.x+0.36*p.y-2.0*phase+1.6*sin(p.y*0.28+phase))+0.34*(sand-0.5));
        col += vec3(2.3,0.12,0.005)*upheaval*exp(-fault*28.0)*smoothstep(0.37,0.67,grit);
    }
    // Integrate windblown sheets only up to the first visible surface.
    float optical = 0.0;
    float sunlit = 0.0;
    float mass = 0.0;
    // Limit integration to the dust volume covered by the cache.
    float path = min(dist,59.0);
    if (ray.y > 0.0) { path = min(path,(12.0-eye.y)/ray.y); }
    if (ray.y < 0.0) { path = min(path,(-0.2-eye.y)/ray.y); }
    for (int i = 0; i < 16; i++) {
        float f = (float(i)+0.5)/16.0;
        vec3 q = eye+ray*path*f*f;
        float layer = exp(-max(q.y,0.0)*0.73);
        vec2 p = vec2(q.x*0.084+q.z*0.033,q.y*0.69+q.z*0.047)-drift*1.7;
        vec2 atlas = (p+vec2(10.0,3.0))/vec2(24.0,16.0);
        vec3 weather = fields(atlas);
        float billow = weather.g;
        float gale = smoothstep(0.53,1.23,weather.b);
        float density = smoothstep(0.32,0.78,billow+0.24*(gale-0.29));
        layer *= 0.67+1.33*gale;
        float thickness = path*2.0*f/16.0;
        optical += thickness*layer*density;
        float scattering = thickness*(0.142+0.76*density)*exp(-max(0.0,q.y)*0.22);
        mass += scattering;
        sunlit += scattering*visibility(q,solar,originX);
    }
    float fog = dist*(0.0001+0.0006*dust+0.009*smoothstep(23.0,85.0,dist))+optical*(0.021+0.115*dust);
    if (ground) {
        col *= 0.77+0.23*smoothstep(3.0,17.0,dist);
        float farFade = smoothstep(21.0,49.0,dist);
        if (hit.x < 100.0) { farFade *= smoothstep(28.0,70.0,hit.x); }
        col = mix(col,background,farFade);
        fog = mix(fog,optical*0.13,farFade);
    }
    if (!ground && hit.y < 0.0) { fog = optical*0.13; }
    // A shallow bank of suspended sand obscures the far edge of the plain.
    float bank = exp(-abs(view.y+0.027)*27.0)*smoothstep(12.0,45.0,dist);
    float exposure = sunlit/max(0.001,mass);
    float extinction = fog+bank*(0.58+1.41*dust);
    vec3 suspended = haze*(0.33+0.74*exposure);
    col = mix(col,suspended,1.0-exp(-extinction));
    // Dust is strongly forward scattering near the disc. Integrate only
    // illuminated segments, fading the beams into the far extinction.
    float forward = 1.0/(1.0+22.0*radius*radius);
    float shaft = (sunlit-0.38*mass)*exp(-0.49*extinction);
    col += vec3(0.233,0.119,0.038)*max(0.0,shaft)*dust*forward*forward;
    float source = dust*forward*exp(-0.79*extinction);
    col += vec3(1.34,0.55,0.14)*source*sunlit*0.129;
    col *= exp(-0.13*source*(mass-sunlit));
    col *= max(0.0,1.0-0.29*dot(uv,uv)/(scale*scale));
    return vec4(col,dist);
}

void main() { fragColor = scene(v_texCoord); }

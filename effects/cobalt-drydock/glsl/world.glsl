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
uniform float weathering;
uniform float rain;
uniform float focus;
uniform float lamps;
uniform highp sampler2D alloyTex;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D rigTex;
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

float cycle() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
vec3 camera() {
    float t = cycle();
    return vec3(0.351+0.537*(travel-0.5),0.871+0.319*(altitude-0.5)+0.027*sin(4.0*t),2.117*(approach-0.5)+0.231*sin(2.0*t));
}
vec3 viewRay(vec2 uv) {
    float t = cycle();
    float portrait = 1.0-smoothstep(0.67,1.511,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.29);
    vec2 yz = turn(vec2(film.y,0.979-0.213*portrait),-0.173+0.013*cos(t));
    vec2 xz = turn(vec2(film.x,yz.y),0.051+0.027*sin(t+0.13));
    return normalize(vec3(xz.x,yz.x,max(0.001,xz.y)));
}
// The inboard ends of the shores and the shell use this same quadratic section.
float skin(float y, float z) { return 0.657+0.041*sq(y-7.919)+0.00141*sq(z-22.51); }
float spacing(float i) { return 7.117+4.611*i; }
vec3 lamp(float i) { return vec3(-3.611,4.731,spacing(i*2.0)+0.411); }
vec3 sodium() { return vec3(1.0,0.363,0.101)*(0.137+1.61*lamps); }


// Use a continuous footprint for broad stains, painted plates,
// and the moving boundary between rough concrete and standing water.
vec4 wash(vec2 p) {
    vec2 q = abs(fract(p/8.0)*2.0-vec2(1.0))*894.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    vec4 a = mix(texelFetch(alloyTex,i,0),texelFetch(alloyTex,i+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(alloyTex,i+ivec2(0,1),0),texelFetch(alloyTex,i+ivec2(1,1),0),f.x);
    return mix(a,b,f.y);
}

// Evaluate the storm on an oblique deck above the dock. Sample
// the lit edges toward the break in the overcast at the far gate.
float cloudColumn(vec2 p) {
    vec4 a = wash(p);
    vec4 b = wash(p*2.311+vec2(0.17*a.x));
    return 0.591*a.x+0.213*b.x+0.153*wash(p*6.731).x+0.043*b.z;
}
vec3 storm(vec3 ray) {
    float t = cycle();
    vec2 uv = ray.xy/max(0.011,ray.z);
    vec2 sky = vec2(uv.x,uv.y*1.63)/(0.73+abs(uv.y))+vec2(0.133*cos(t),0.113*sin(t));
    float cloud = cloudColumn(sky*3.97+vec2(1.381,0.717));
    float edge = cloudColumn(sky*3.97+vec2(1.361,0.683));
    float castLight = sat(0.51+2.531*(cloud-edge));
    float lid = smoothstep(0.213,0.731,cloud);
    float amber = exp(-7.331*abs(uv.y));
    vec3 clearSky = mix(vec3(0.089,0.171,0.393),vec3(0.879,0.397,0.219),amber);
    vec3 cloudLight = vec3(0.021,0.061,0.157)*(1.67-1.33*lid)*castLight+vec3(0.311,0.099,0.051)*amber;
    vec3 c = mix(clearSky,cloudLight,lid*smoothstep(-0.003,0.097,uv.y));
    c += vec3(0.103,0.259,0.631)*castLight*(1.0-lid)*smoothstep(0.051,0.417,uv.y);
    float veil = smoothstep(0.013,0.127,uv.y);
    c *= 1.0-0.34*(1.0-veil);
    c += vec3(0.217,0.071,0.019)*exp(-27.1*abs(uv.y-0.031))*edge;
    return c+vec3(0.971,0.269,0.071)*bell(length((uv-vec2(0.019,0.027))*vec2(12.7,34.11)));
}

vec3 haze(vec3 c, vec3 ray, float d) {
    vec3 dusk = mix(vec3(0.111,0.179,0.317),vec3(0.277,0.226,0.277),pow(sat(ray.z),13.11));
    return mix(c,dusk,1.0-exp(-0.0141*max(0.0,d-6.31)*(0.37+0.71*rain)));
}

vec3 lightAt(vec3 p, vec3 n, vec3 ray, vec3 base, float gloss, float tight) {
    float k = clamp(floor((p.z-7.528)/9.222+0.5),0.0,6.0);
    vec3 r = reflect(ray,n);
    vec3 diffuse = base*vec3(0.149,0.227,0.389)*(0.447+0.61*sat(n.y+0.27));
    float fresnel = 0.119+0.881*pow(1.0-sat(-dot(ray,n)),5.0);
    vec3 ambient = vec3(0.261,0.331,0.617)*smoothstep(0.311,0.817,r.y)+vec3(0.479,0.239,0.107)*pow(sat(r.z),28.31);
    vec3 c = diffuse+ambient*gloss*fresnel;
    for (int j = -1; j<=1; j++) {
        float id = k+float(j);
        if (id<0.0 || id>6.0) { continue; }
        vec3 delta = lamp(id)-p;
        float dist = dot(delta,delta);
        vec3 l = delta*inversesqrt(max(0.00001,dist));
        float light = sat(dot(l,n));
        float spec = pow(sat(dot(r,l)),tight);
        float strength = 12.91*(1.0-smoothstep(8.171,13.71,abs(delta.z)))/(0.571+dist);
        c += sodium()*strength*(base*(0.153+light)+vec3(gloss*spec*(0.391+3.71*fresnel)));
    }
    return c;
}

// Solve the convex hull section directly, then shade the rivet rows and lap joints.
float shell(vec3 eye, vec3 ray, float limit) {
    vec2 w = vec2(0.041,0.00141);
    vec2 o = eye.yz-vec2(7.919,22.51);
    float a = dot(w*ray.yz,ray.yz);
    float b = 2.0*dot(w*ray.yz,o)-ray.x;
    float c = dot(w*o,o)+0.657-eye.x;
    float det = b*b-4.0*a*c;
    if (b>=0.0 || det<=0.0) { return limit; }
    float d = (2.0*c)/(-b+sqrt(det));
    vec3 p = eye+ray*d;
    if (p.y<0.619 || p.y>12.51 || p.z>65.31 || d<=0.0) { return limit; }
    return min(d,limit);
}

vec3 plating(vec3 p, vec3 ray) {
    vec3 n = normalize(vec3(-1.0,0.082*(p.y-7.919),0.00282*(p.z-22.51)));
    vec3 tangent = normalize(cross(vec3(0.0,1.0,0.0),n));
    vec3 up = cross(n,tangent);
    vec2 uv = vec2(p.z,p.y);
    vec2 plates = uv*vec2(0.369,1.131);
    plates.x += floor(plates.y)*0.411;
    vec2 edge = fract(plates)-vec2(0.5);
    vec2 wall = (vec2(0.5)-abs(edge))/vec2(0.369,1.131);
    float joint = min(wall.x,wall.y);
    vec2 bolt = vec2(fract(uv.x*9.1)-0.5,(wall.y-0.057)*9.1);
    if (wall.x<wall.y) { bolt = vec2((wall.x-0.051)*9.1,fract(uv.y*9.1)-0.5); }
    float head = 1.0-smoothstep(0.139,0.229,length(bolt));
    vec4 s = wash(uv*1.71);
    vec4 m = wash(uv*0.531);
    float red = 1.0 - smoothstep(2.617, 2.671, p.y + 0.065 * m.z - 0.42 * m.w);
    vec3 paint = mix(vec3(0.013, 0.093, 0.293), vec3(0.557, 0.046, 0.013), red);
    paint *= (0.70 + 0.44 * hashCell(floor(plates))) * (0.36 + 0.72 * m.y + 0.46 * s.z);
    vec2 streak = vec2(uv.x * 17.11, uv.y * 0.731 + 8.0 * fract(time));
    vec4 rivulet = wash(streak);
    float bead = smoothstep(0.71, 0.839, rivulet.x) * smoothstep(0.417, 0.591, s.y) * rain;
    vec4 stains = wash(vec2(uv.x * 3.671, uv.y * 0.171));
    // Runoff bleeds from fastener rows onto the paint below.
    float flake = smoothstep(0.52, 0.78, stains.y + 0.25 * m.w) * (0.45 + 0.75 * weathering);
    float jointRust = (1.0 - smoothstep(0.010, 0.115, joint)) * (0.27 + 0.38 * weathering);
    float decay = sat(m.w * (0.173 + 0.617 * s.y) + 0.19 * s.w + 0.29 * flake + jointRust);
    vec3 rustCol = mix(vec3(0.145, 0.048, 0.024), vec3(0.365, 0.115, 0.032), smoothstep(0.28, 0.78, s.z * 0.6 + m.y * 0.4));
    vec3 steel = mix(paint, rustCol, decay);
    steel *= 0.18 + 0.82 * smoothstep(0.001, 0.020, joint);
    steel = mix(steel, vec3(0.165, 0.095, 0.058), head);
    steel *= 1.0 - 0.58 * bead;
    steel *= 0.74 + 0.48 * stains.y;
    steel += vec3(0.016, 0.038, 0.118) * (1.0 - red) * (1.0 - decay);
    float pit = smoothstep(0.419,0.713,0.69*s.z+0.31*stains.y);
    float lap = smoothstep(0.003,0.039,wall.y)*(1.0-smoothstep(0.039,0.079,wall.y));
    float seam = bell((joint-0.021)*179.0);
    vec2 relief = vec2(0.079*(s.y-0.5)+bead*0.069+0.139*(m.y-0.5),0.081*(s.x-0.5)+lap*0.047)+head*bolt*3.91;
    if (wall.x<wall.y) { relief.x += 0.41*seam*sign(edge.x); }
    else { relief.y += 0.53*seam*sign(edge.y); }
    relief += vec2(pit-0.5,m.z-0.5)*(0.017+0.077*decay);
    float retain = 1.0/(1.0+0.179*max(0.0,length(p-camera())-4.91));
    vec3 normal = normalize(n+(tangent*relief.x+up*relief.y)*retain);
    float shiny = 0.431+0.817*rain-0.39*decay;
    vec3 light = lightAt(p,normal,ray,steel,shiny,89.0);
    // Rain deposits iron along the lower edge. Scoring runs in
    // the direction of gravity and exposes cool bare metal.
    float score = smoothstep(0.547,0.831,0.719*stains.y+0.417*s.z);
    float line = bell((wall.y-0.031)*87.61);
    float stripe = bell((fract((p.z-7.117)/4.611+0.5)-0.5)*19.1);
    float stiffener = stripe*(1.0-smoothstep(1.11,3.39,p.y));
    light *= 1.0-0.71*stiffener;
    light += vec3(0.093,0.159,0.293)*(0.471+0.611*score)*line*retain;
    vec3 r = reflect(ray,normal);
    vec3 reflection = vec3(0.119,0.197,0.321)*smoothstep(-0.119,0.511,r.y);
    float lampZ = p.z+(-3.611-p.x)*r.z/min(-0.01,r.x);
    float glint = bell((fract((lampZ-7.528)/9.222+0.5)-0.5)*15.91);
    glint *= smoothstep(-1.711,7.528,lampZ)*(1.0-smoothstep(62.86,72.082,lampZ));
    float footprint = length(p-camera())/max(320.0,resolution.y);
    float rough = sat(0.041+0.097*m.w+1.311*footprint);
    glint = mix(glint,0.1,smoothstep(0.043,0.211,rough));
    reflection += sodium()*1.611*glint*bell((r.y-0.061)*4.671);
    float occlusion = smoothstep(0.41,2.113,p.y);
    float scab = smoothstep(0.61,0.84,0.79*s.z+0.377*stains.w);
    light += mix(vec3(0.009,0.047,0.157),vec3(0.159,0.014,0.003),red)*(1.0-0.811*decay)*(0.39+0.891*m.x);
    light += vec3(0.237,0.113,0.043)*decay*scab*retain;
    light *= 0.641+0.231*pit+0.17*stains.z;
    light += vec3(0.671,0.817,1.169)*bead*retain*sat(stains.z)*smoothstep(0.611,0.841,stains.y);
    light += vec3(0.317,0.49,0.771)*head*sat(bolt.y*7.117)*retain;
    float cradle = abs(fract((p.z-7.117)/4.611+0.5)-0.5);
    light *= 1.0-0.69*bell((p.y-4.897)*1.371)*bell(cradle*11.311);
    return (light+reflection*shiny*pow(1.0-sat(dot(-n,ray)),3.1))*(0.21+0.79*occlusion);
}

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 27; g++) {
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 t0g = (lo.xyz-eye)*inv;
        vec3 t1g = (hi.xyz-eye)*inv;
        vec3 entry = min(t0g,t1g);
        vec3 exitT = max(t0g,t1g);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 rel = eye-texelFetch(poseTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(poseTex,ivec2(1,i),0);
            vec4 v = texelFetch(poseTex,ivec2(2,i),0);
            vec4 w = texelFetch(poseTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 extent = vec3(u.w,v.w,w.w);
            vec3 invLocal = vec3(1.0)/(d+vec3(1e-8));
            vec3 m = -o*invLocal;
            vec3 r = abs(invLocal)*extent;
            vec3 a = m-r;
            vec3 b = m+r;
            float nearT = max(a.x,max(a.y,a.z));
            float farT = min(b.x,min(b.y,b.z));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}

vec4 rigging(vec3 ray, vec4 bg, int mirror, float clipT) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    float nearest = bg.a+clipT;
    vec3 eye = camera();
    if (mirror>0) { eye.y = -eye.y; cell.y += 46; }
    vec3 normal = vec3(0.0,1.0,0.0);
    vec3 point = vec3(0.0);
    float seed = 0.0;
    int kind = -1;
    for (int i = 0; i < 16; i++) {
        vec4 words = texelFetch(binsTex,cell+ivec2(56*i,0),0);
        if (dot(vec4(1.0),words)<0.5) { continue; }
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                int k = 20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 a = texelFetch(rigTex,ivec2(k,2*i),0);
                vec4 b = texelFetch(rigTex,ivec2(k,2*i+1),0);
                a -= vec4(eye,0.0);
                b -= vec4(eye,0.0);
                float tip = b.w;

                vec3 axis = b.xyz-a.xyz;
                vec3 proj = axis-ray*dot(ray,axis);
                float s = sat(-dot(proj,a.xyz)/max(0.000001,dot(proj,proj)));
                vec3 c = a.xyz+s*axis;
                float d = dot(ray,c);
                float w = mix(a.w,tip,s);
                vec3 delta = ray*d-c;
                float h = w*w-dot(delta,delta);
                if (h>0.0 && d-w < nearest && d > 0.1) {
                    float hit = d-sqrt(h);
                    if (hit < nearest && hit>clipT) {

                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = eye+ray*hit;
                        seed = hashCell(vec2(float(i),float(k)));
                        kind = i;
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }
    vec4 s = wash(point.zy*7.17+point.xy);
    vec3 base = vec3(0.051,0.069,0.091)+vec3(0.111,0.043,0.009)*s.w;
    vec3 c = lightAt(point,normal,ray,base,1.51,87.0);
    if (kind<4) {
        float rim = pow(1.0-sat(dot(normal,-ray)),2.41);
        float bulb = bell(length(point-lamp(0.0))*0.397);
        vec3 patina = vec3(0.061,0.029,0.011)*weathering*(0.21+0.79*s.z);
        c += (patina+vec3(0.021,0.053,0.107)*rim)*(0.79+0.71*s.x);
        c += sodium()*(0.039+0.373*rim)*bulb*(0.27+0.87*s.z);
    }
    if (kind>=10) {
        vec3 r = reflect(ray,normal);
        float edge = bell((r.y-0.519)*6.31);
        c += vec3(0.059,0.071,0.113)*s.z*sat(r.z);
        c += mix(vec3(0.39,0.511,0.719),sodium(),sat(0.5-r.x))*(0.691+seed*0.471)*edge;
    }
    return vec4(haze(c,ray,nearest),nearest-clipT);
}

vec3 shadeMember(vec3 hit, vec3 eye, vec3 ray) {
    vec3 p = eye+hit.x*ray;

    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex,ivec2(0,i),0);
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 rel = p-origin.xyz;
    vec3 q = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    vec3 size = vec3(u.w,v.w,w.w);
    vec3 st = q/size;
    float key = origin.w;

    vec3 edge = size-abs(q);
    vec3 normal = u.xyz*sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sign(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sign(q.z); }

    vec2 coord = q.xy;
    if (edge.x<min(edge.y,edge.z)) { coord = q.zy; }
    if (edge.y<min(edge.x,edge.z)) { coord = q.xz; }
    vec4 s = wash(coord*vec2(1.713,0.631));
    vec4 m = wash(coord*4.731);
    vec3 albedo = vec3(0.381,0.211,0.099);
    float gloss = 0.471;
    if (key==1.0) {
        vec4 wet = wash(coord*vec2(4.91,0.117));
        vec4 knot = wash(coord*vec2(2.117,0.559));
        float grain = coord.x+0.011*(wet.y-0.5)+0.037*(knot.x-0.5);
        float tip = 1.0-smoothstep(7.0,22.0,hit.x);
        vec4 check = wash(vec2(grain*12.11,coord.y*0.49));
        float groove = sat(0.731*check.y+0.519*wet.z-0.171*check.x);
        float plank = smoothstep(0.591,0.749,0.71*wet.y+0.29*knot.x);
        float fibre = mix(0.531,groove,tip);
        albedo = mix(vec3(0.097,0.067,0.051),vec3(0.461,0.283,0.159),sat(0.591*wet.x+0.539*s.y));
        albedo *= (0.61+0.97*fibre)*(1.0-0.737*plank);
        albedo *= (0.613+0.61*m.z)*(0.471+0.53*smoothstep(0.0,0.817,p.y));
        normal = normalize(normal+u.xyz*0.167*(fibre-0.49)+w.xyz*0.109*(m.y-0.53));
        gloss = 0.19+0.571*wet.x*rain;
    }
    if (key==2.0) {
        albedo = mix(vec3(0.073,0.081,0.111),vec3(0.317,0.081,0.031),s.w);
        gloss = 1.37;
    }
    if (key==3.0) {
        // The stepped face has a high water line and fractured mortar.
        vec2 stoneUV = coord*vec2(0.631,0.917);
        stoneUV.x += floor(stoneUV.y)*0.479+0.043*(m.x-0.5);
        vec2 lip = fract(stoneUV)-vec2(0.5);
        vec2 cut = abs(lip)-vec2(0.451);
        float grout = smoothstep(-0.021,0.046,max(cut.x,cut.y)+0.097*(m.z-0.5));
        vec4 wet = wash(vec2(p.z*3.47,p.y*0.213));
        vec4 stone = wash(vec2(p.z,p.y)*5.791);
        vec3 tideColor = mix(vec3(0.086,0.091,0.103),vec3(0.167,0.169,0.181),hashCell(floor(stoneUV)));
        float seep = sat(wet.y*1.871-0.561+0.263*m.y);
        float tidal = 1.0-smoothstep(0.81,2.671,p.y+0.59*(wet.x-0.5));
        float algae = tidal*smoothstep(0.27,0.691,wet.w+0.33*s.y);
        float mica = smoothstep(0.531,0.891,0.63*stone.z+0.37*m.z);
        albedo = tideColor*(0.471+0.83*s.z+0.37*stone.z)*(1.0-grout*0.73);
        albedo *= 1.13-0.41*seep-0.291*tidal;
        albedo = mix(albedo,vec3(0.063,0.103,0.043)*(0.37+0.891*m.z),algae*0.79);
        albedo += vec3(0.091,0.047,0.023)*smoothstep(0.651,0.879,wet.x)*seep*weathering;
        vec2 bump = sign(lip)*exp(-vec2(719.0)*cut*cut)*(0.121+0.13*stone.z);
        vec3 chisel = vec3(0.0,bump.y+0.247*(stone.z-0.5),bump.x+0.21*(m.y-0.5));
        normal = normalize(normal+chisel*abs(normal.x));
        gloss = 0.273+0.617*seep+0.717*mica;
    }
    if (key==5.0) {
        // Water darkens the checks in the end grain and between tiers.
        vec2 grain = coord*vec2(1.17,9.31);
        vec4 wood = wash(grain+vec2(0.29*s.x,0.413*s.y));
        float crack = smoothstep(0.531,0.791,wood.x+0.139*m.y);
        float chip = smoothstep(0.73,1.03,abs(st.y)+0.131*(s.x-0.5));
        albedo = mix(vec3(0.071,0.051,0.039),vec3(0.419,0.239,0.103),sat(0.31*s.x+0.79*wood.z));
        albedo *= (1.0-0.71*crack)*(1.0-0.47*chip)*(0.39+0.731*m.z);
        gloss = 0.47+rain*0.61;
    }
    if (key==4.0) {
        float glass = sat(0.671+0.931*s.x-0.211*abs(st.x));
        float intensity = 9.71;
        if (p.y>7.0) { intensity = 4.611; }
        return sodium()*vec3(1.0,0.817,0.39)*intensity*glass;
    }
    vec3 tang = normalize(cross(normal,vec3(0.371,0.271,0.871)));
    vec3 b = cross(normal,tang);
    vec3 n = normalize(normal+0.231*(s.z-0.5)*tang+0.211*(m.x-0.5)*b);
    vec3 chamfer = smoothstep(vec3(0.941),vec3(1.0),abs(st))*sign(st);
    n = normalize(n+0.531*(chamfer.x*u.xyz+chamfer.y*v.xyz+chamfer.z*w.xyz));
    vec3 c = lightAt(p,n,ray,albedo*(0.311+0.311*m.z+0.711*s.x),gloss,47.0);
    if (key==1.0 || key==2.0) {
        float grazed = max(max(abs(st.x)*abs(st.y),abs(st.x)*abs(st.z)),abs(st.z)*abs(st.y));
        float rim = smoothstep(0.931,0.999,grazed+0.053*(s.y-0.5));
        float worn = rim*(0.119+0.81*m.z);
        c += (sodium()*0.711+vec3(0.079,0.131,0.251))*worn*sat(n.y+0.371);
        if (key==1.0) {
            float fastener = length(vec2(q.x,abs(q.y)-size.y+0.217));
            c *= 0.311+0.71*smoothstep(0.039,0.077,fastener);
            c += vec3(0.411,0.29,0.171)*bell((fastener-0.041)*173.1);
            c += vec3(0.129,0.089,0.069)*smoothstep(0.39,0.731,s.y);
            c += sodium()*0.547*smoothstep(0.61,0.99,abs(st.x))*(0.219+0.771*m.z)*sat(-st.x);
            c *= 0.471+0.581*sat(0.89*m.y+0.39*s.y);
        } else if (p.y<0.711 && p.x< -0.471 && normal.z< -0.531) {
            vec2 face = vec2(q.x,abs(q.y)-0.117);
            float rivet = length(vec2(abs(face.x)-0.139,face.y));
            c += vec3(0.217,0.171,0.131)*bell((rivet-0.037)*219.0)*sat(0.471+face.y*11.13);
            c += vec3(0.151,0.063,0.019)*m.w*s.y;
        }
    } else if (key==3.0) {
        float line = smoothstep(0.943,1.0,st.y+0.061*(s.z-0.531));
        c += vec3(0.049,0.071,0.099)*line*(0.179+0.811*m.z)*sat(0.279+0.731*s.y);
        // Vertical runoff breaks up the courses below the metal cap.
        vec4 leach = wash(vec2(p.z*2.117,p.y*0.137));
        float track = smoothstep(0.381,0.691,0.79*leach.y+0.273*s.y);
        float chalk = smoothstep(0.39,0.73,m.y+0.19*m.w);
        float shoulder = bell((fract((p.z-7.528)/9.222+0.5)-0.5)*3.711);
        float drain = 0.21+0.73*smoothstep(0.17,0.713,track+0.131*s.w);
        c *= (0.339+0.551*shoulder)*(1.19-0.591*drain);
        c += (vec3(0.031,0.049,0.097)*chalk+vec3(0.019,0.043,0.011)*leach.w)*(0.131+0.869*track);
        c += vec3(0.093,0.081,0.063)*line*chalk*(0.21+0.711*s.z);
        float mist = smoothstep(0.611,0.87,0.611*s.z+0.39*m.z+0.079*leach.x);
        c += (vec3(0.109,0.141,0.209)+sodium()*0.43*shoulder)*mist*drain;
        float salt = smoothstep(0.479,0.827,s.z*0.57+m.z*0.43);
        c += vec3(0.061,0.089,0.131)*salt*(0.131+0.617*rain)*sat(1.27-0.33*p.y);
    }
    if (key==5.0) {
        float edgeLight = smoothstep(0.73,0.997,st.y+0.173*(m.y-0.5));
        c += (sodium()*0.187+vec3(0.031,0.073,0.119))*edgeLight*(0.311+0.791*m.z);
        c += (vec3(0.393,0.227,0.132)+0.371*sodium())*albedo*(0.431+0.531*s.z);
        float growth = smoothstep(0.311,0.713,m.x+s.w*0.17)*(1.0-smoothstep(0.091,0.781,p.y));
        c *= mix(vec3(0.777),vec3(0.417,0.591,0.319),growth)*(0.191+0.809*smoothstep(-1.0,-0.57,st.y));
    }
    if (key==2.0 && p.y<0.11 && size.z>33.0 && p.x>0.0) {
        float strip = smoothstep(0.03,0.071,p.y);
        float score = 0.24+0.751*wash(p.xz*vec2(7.119,0.073)).y;
        vec3 railGlint = mix(vec3(0.261,0.379,0.597),sodium(),sat(0.19+0.71*s.x));
        float flash = bell((fract((p.z-3.6)/7.113+0.5)-0.5)*6.417);
        c += railGlint*strip*score*sat(n.y+0.531)*(0.131+0.497*flash+0.617*m.z);
        c += vec3(0.327,0.477,0.721)*score*smoothstep(0.71,0.99,abs(st.x))*strip*sat(n.y);
    }
    return c*(0.37+0.71*smoothstep(0.0,0.341,p.y));
}
vec4 dock(vec3 eye, vec3 ray, float limit) {
    float stopT = limit;
    if (ray.y>0.001 && eye.y<0.619) {
        float t = (0.619-eye.y)/ray.y;
        vec3 p = eye+ray*t;
        if (p.z<65.31 && p.x>=skin(0.619,p.z)) { stopT = min(stopT,t); }
    }
    float wall = shell(eye,ray,stopT);
    vec3 hit = trace(eye,ray,wall);
    if (hit.y>=0.0) { return vec4(haze(shadeMember(hit,eye,ray),ray,hit.x),hit.x); }
    if (stopT==wall && stopT<limit) { return vec4(0.009,0.005,0.003,stopT); }
    if (wall<limit) { return vec4(haze(plating(eye+ray*wall,ray),ray,wall),wall); }
    return vec4(storm(ray),limit);
}
vec3 lampsAt(vec3 eye, vec3 ray, float limit) {
    vec3 sum = vec3(0.0);
    for (int j = 0; j<7; j++) {
        vec3 p = lamp(float(j))-eye;
        float d = dot(ray,p);
        if (d>limit+0.47 || d<0.1) { continue; }
        vec3 r = p-d*ray;
        float ds = dot(r,r);
        float cone = 0.47+0.019*d;
        float amount = 0.471*exp(-ds/(cone*cone))+4.417*exp(-ds*36.7);
        float skirt = bell((r.x-0.23*r.y)/(0.17+0.29*abs(r.y)));
        amount += 0.197*skirt*bell((r.y+0.689)*0.637)*rain;
        sum += sodium()*amount*(12.37/(7.311+d));
    }
    return sum;
}
float bitt(vec3 p) {
    float r = length(p.xz);
    float body = max(r-0.191+0.029*sin(5.411*p.y),abs(p.y-0.279)-0.271);
    float crown = length(vec2(max(0.0,r-0.123),p.y-0.517))-0.137;
    float footing = max(r-0.29,abs(p.y-0.097)-0.071);
    float fillet = length(vec2(r-0.173,p.y-0.171))-0.057;
    footing = min(footing,fillet);
    vec3 q = abs(p)-vec3(0.391,0.071,0.371);
    float base = length(max(q+vec3(0.013),vec3(0.0)))+min(0.0,max(max(q.x,q.y),q.z)+0.013)-0.013;
    vec2 bolt = abs(p.xz)-vec2(0.291,0.279);
    float pin = max(length(bolt)-0.041,p.y-0.151);
    return min(min(body,crown),min(footing,min(base,pin)));
}
vec4 mooring(vec3 eye, vec3 ray, vec4 hit) {
    vec3 origin = vec3(-1.911,0.0,3.811);
    vec3 o = eye-origin;
    vec3 mid = o-vec3(0.0,0.261,0.0);
    float d = -dot(mid,ray);
    vec3 miss = mid+ray*d;
    if (dot(miss,miss)>0.531 || d>hit.w+0.79) { return hit; }
    d = max(0.0,d-0.739);
    for (int i = 0; i<26; i++) {
        if (d>=hit.w) { break; }
        vec3 p = o+ray*d;
        float h = bitt(p);
        if (h<0.001) {
            vec3 world = p+origin;
            vec2 e = vec2(0.0021,0.0);
            vec3 n = normalize(vec3(bitt(p+e.xyy),bitt(p+e.yxy),bitt(p+e.yyx))-vec3(h)+vec3(0.0000001));
            vec4 m = wash(p.xy+p.zy*vec2(0.471,0.331));
            vec4 s = wash((p.xy+p.zy*vec2(0.471,0.331))*4.619);
            vec3 normal = normalize(n+0.317*(s.xyz-vec3(0.5))+0.123*(m.xyz-vec3(0.5)));
            vec3 r = reflect(ray,normal);
            vec3 rust = mix(vec3(0.041,0.049,0.067),vec3(0.247,0.083,0.029),m.w);
            vec3 c = lightAt(world,normal,ray,rust*(0.49+0.731*s.z),1.17,101.0);
            c += vec3(0.171,0.241,0.319)*smoothstep(0.37,0.731,r.y)*(0.211+0.49*s.x+0.471*s.z);
            float scuff = bell((length(p.xz)-0.211)*29.17);
            c += vec3(0.19,0.113,0.069)*s.w*scuff*(0.31+s.z);
            c += vec3(0.121,0.093,0.081)*s.z*sat(r.z)*(0.291+m.z);
            c += sodium()*(0.171+1.11*m.z)*bell((r.x+0.731)*6.1)*sat(r.y+0.29);
            c += sodium()*2.171*bell((r.y-0.29)*11.1)*smoothstep(0.21,0.91,-r.x);
            return vec4(c,d);
        }
        d += 0.831*h;
    }
    return hit;
}

vec2 rings(vec2 p) {
    vec2 grid = p*2.391;
    vec2 cell = floor(grid);
    vec2 f = fract(grid)-vec2(0.5);
    float id = hashCell(cell);
    vec2 v = f-vec2(0.131*sin(27.3*id),0.131*cos(51.1*id));
    float d = length(v);
    float u = fract(7.0*fract(time)+id);
    float wave = (d-u*0.337)*91.7;
    float swell = sin(wave)*bell(wave*0.27)*u*sat(1.0-u);
    return v/max(0.001,d)*swell;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float depth = min(91.0,eye.y/max(-ray.y,0.0001));
    vec4 hit = dock(eye,ray,depth);
    hit = mooring(eye,ray,hit);
    hit = rigging(ray,hit,0,0.0);
    vec3 c = hit.rgb;
    if (hit.w >= depth && depth < 91.0) {
        vec3 p = eye + depth * ray;
        vec4 s = wash(p.xz * 0.54);
        vec4 m = wash(p.xz * 3.85);
        vec4 grit = wash(p.xz * (vec2(6.3, 3.7)));
        grit.z = mix(grit.z, 0.5, smoothstep(5.0, 25.0, depth));
        // Concrete slab expansion joints + drainage channel pooling puddles near the rail tracks & bollard apron.
        vec2 slabUV = p.xz * vec2(0.55, 0.36);
        vec2 slabEdge = abs(fract(slabUV) - vec2(0.5));
        float joint = smoothstep(0.472, 0.498, max(slabEdge.x, slabEdge.y));
        float railChannel = exp(-sq((p.x - 0.211) * 1.15)) * 0.123 + exp(-sq((p.x - 1.508) * 1.45)) * 0.073;
        float runoff = wash(p.xz*vec2(1.419,0.411)+vec2(m.x*0.33)).x;
        float puddleField = s.x * 0.527 + m.y * 0.117 + runoff * 0.296 + railChannel + 0.267 * (rain - 0.511) - joint * 0.127 + 0.039 * (grit.z-0.5);
        float puddleMask = smoothstep(0.469, 0.512, puddleField);
        float dampRim = smoothstep(0.36, 0.52, puddleField) * (1.0 - puddleMask);

        vec3 concreteN = normalize(vec3(0.11 * (m.x - 0.5) + 0.06 * (grit.x - 0.5), 1.0, 0.09 * (m.y - 0.5) + 0.06 * (grit.y - 0.5)));
        vec3 n = normalize(mix(concreteN, vec3(0.0, 1.0, 0.0), puddleMask));
        vec2 ripple = rings(p.xz);
        n = normalize(n + (0.227 * puddleMask + 0.018 * dampRim) * rain * vec3(ripple.x, 0.0, ripple.y));

        // Keep the waterline and the mirrored cable bins on the same ray.
        vec3 virtualEye = vec3(eye.x, -eye.y, eye.z);
        vec3 ideal = vec3(ray.x, -ray.y, ray.z);
        vec3 delta = reflect(ray, n) - ideal;
        float fade = (1.0 - smoothstep(11.0, 67.0, depth)) * min(1.0, depth * 0.231);
        delta.y = max(-0.531 * ideal.y, delta.y);
        vec3 r = normalize(ideal + fade * delta);
        float cut = eye.y / r.y;
        vec3 source = virtualEye + r * cut + vec3(0.0, 0.0001, 0.0);
        vec4 reflected = dock(source, r, 91.0);
        reflected = mooring(source, r, reflected);
        reflected = rigging(r, reflected, 1, cut);
        vec3 reflection = reflected.rgb + lampsAt(source, r, reflected.w);

        vec3 concCol = vec3(0.077, 0.081, 0.087) * (0.28 + 0.86 * s.y + 0.34 * m.z + 0.22 * grit.z);
        concCol *= (1.0 - 0.42 * joint) * (1.0 - 0.36 * dampRim);
        vec3 stone = lightAt(p, concreteN, ray, concCol, 0.37 + 0.57 * dampRim, 26.0);
        float fresnel = 0.251 + 0.749 * pow(sat(1.0 + ray.y), 2.93);
        float reflAmt = mix(0.089 + 0.217 * dampRim, 0.97, puddleMask) * fresnel;
        c = mix(stone, reflection, sat(reflAmt));

        float gravel = smoothstep(0.49, 0.713, grit.z * 0.55 + m.z * 0.30 + s.y * 0.15);
        c += sodium() * (0.04 + 0.48 * gravel * gravel) * bell((p.x + 1.317) * 1.911) * bell((p.z - 4.11) * 0.431) * (1.0 - puddleMask);
        float anchor = 1.0 - 0.841 * bell(length(p.xz - vec2(-1.911, 3.811)) * 2.171);
        float spill = sat(1.0 - smoothstep(1.83, 3.719, p.x));
        float damp = (0.41+0.517*rain)*bell((p.z-4.571)*0.73);
        float gleam = smoothstep(0.49,0.831,0.79*grit.z+0.491*m.z);
        c += damp*(vec3(0.093,0.141,0.247)+sodium()*bell((p.x+1.411)*1.611))*gleam*(0.73-0.491*puddleMask);
        float scatter = smoothstep(0.279,0.821,0.331*m.z+0.637*grit.z+0.191*s.y);
        // The wet dock stretches each floodlamp along the sightline.
        // Rough aggregate throws off small sharp glints beside the pools.
        float flare = 0.0;
        float cool = 0.0;
        float splinter = (grit.z-0.5)*0.013+(m.z-0.5)*0.037;
        for (int k = 0; k<5; k++) {
            vec3 incident = normalize(lamp(float(k))-p);
            vec3 mirrored = reflect(ray,vec3(0.0,1.0,0.0));
            vec3 err = mirrored-incident;
            float crossFall = bell((err.x+splinter*0.83)*(47.0+39.0*puddleMask));
            float spread = bell(err.y*(7.311+6.71*puddleMask));
            flare += crossFall*spread/(1.0+0.43*float(k));
            cool += bell((err.x+splinter)*7.1)*bell(err.y*2.31);
        }
        float fracture = 0.173+0.827*smoothstep(0.361,0.637,0.413*grit.z+0.531*m.y+0.121*s.x);
        float glint = fracture*mix(0.011+0.297*gravel,0.231+1.53*scatter,puddleMask);
        c += vec3(0.053,0.107,0.199)*scatter*(0.13+0.531*puddleMask)*(0.37+cool);
        c += sodium()*(1.71+2.41*rain)*flare*glint;
        float warped = 0.671*m.z+0.39*grit.y;
        float steel = bell((p.x-0.21)*13.7)+bell((p.x-1.509)*13.7);
        float rim = smoothstep(0.281,0.491,puddleField)*(1.0-puddleMask);
        float fleck = smoothstep(0.61,0.93,warped)*sat(1.17-depth*0.047);
        c += mix(vec3(0.079,0.169,0.313),sodium(),sat(0.31+0.69*cool))*fleck*(0.11+0.71*rim);
        c *= 1.0-0.61*steel;
        c = haze(c * anchor * spill, ray, depth);
    }
    return vec4(c+lampsAt(eye,ray,hit.w),hit.w);
}

void main() { fragColor = draw(v_texCoord); }

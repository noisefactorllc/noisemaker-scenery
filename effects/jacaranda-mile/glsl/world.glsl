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
uniform float flowers;
uniform float breeze;
uniform float sunlight;
uniform float petals;
uniform float wetness;
uniform float lamps;
uniform highp sampler2D woodTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D mirrorTex;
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

float season() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float center(float z, float size) { return size*(fract(z/size+0.5)-0.5); }
float street(float z) {
    float a = 6.28318530718*fract(z/40.0);
    return 0.91*sin(a-0.17)+0.481*cos(a*2.0+1.271);
}
vec3 camera() {
    float z = 40.0*fract(travel);
    return vec3(street(z)+1.351*(approach-0.5),1.091+1.071*altitude+0.039*sin(4.0*season()),z);
}
vec3 viewRay(vec2 uv) {
    float t = season();
    float tall = 1.0-smoothstep(0.67,1.51,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.137*resolution.x);
    p = turn(p,0.017*sin(2.0*t+0.411));
    float angle = 0.051*cos(2.0*t)+(street(40.0*fract(travel)+15.0)-camera().x)/15.0;
    vec2 yz = turn(vec2(p.y,1.061-0.291*tall),-0.077-0.041*cos(t)-0.071*tall);
    vec2 xz = turn(vec2(p.x,yz.y),-angle);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.34,0.391,1.0)); }

vec3 shadeTrunk(vec3 p, vec3 n, vec3 axis, vec3 ray) {
    vec3 t = normalize(cross(axis,vec3(0.271,0.211,0.837)));
    vec3 b = cross(t,axis);
    float s = dot(p,axis);
    float a = dot(t,p)+0.39*dot(b,p)+0.073*dot(b,n);
    a += 0.087*noise2(vec2(a*7.0,s*3.0));
    vec2 st = vec2(a,s);
    float groove = fbm(st*vec2(41.11,6.93));
    float hair = noise2(st*vec2(211.17,21.71));
    float ridges = sat(0.61*groove+0.41*hair+0.11*noise2(p.xz*127.1));
    float l = sat(dot(n,sun())+0.79*(hair-0.461)+0.141);
    float rim = pow(1.0-sat(dot(-ray,n)),3.0);
    vec3 bark = mix(vec3(0.017,0.011,0.019),vec3(0.33,0.189,0.091),smoothstep(0.29,0.747,ridges));
    vec3 shade = vec3(0.491,0.521,0.811)*(0.757+0.37*n.y);
    vec3 highlight = vec3(4.13,2.711,1.31)*l*(0.19+0.81*smoothstep(0.27,0.61,groove));
    return bark*(shade+highlight)+vec3(0.371,0.171,0.071)*rim*l;
}
vec3 clusters(vec3 p, vec3 n, vec3 ray, float id) {
    vec2 uv = p.xy+p.z*vec2(-0.311,-0.71);
    vec2 layer = p.zy+p.x*vec2(0.391,0.781);
    float spray = 0.57*fbm(uv*7.171)+0.43*fbm(layer*5.911);
    float petal = 0.46*noise2(uv*77.71)+0.54*noise2(layer*51.77);
    float moss = noise2(uv*2.71);
    float key = sat(dot(sun(),n)+0.27+0.711*(petal-0.47));
    float hot = bell(3.491*length(ray-sun()));
    vec3 cool = vec3(0.049,0.009,0.141);
    vec3 warm = vec3(0.711,0.237,1.191);
    float k = smoothstep(0.377,0.777,0.511*spray+0.311*petal+0.31*moss);
    vec3 c = mix(cool,warm,k);
    float green = smoothstep(0.641,0.74,0.731*hashCell(vec2(id,11.0))+0.47*moss);
    c = mix(c,mix(vec3(0.019,0.051,0.009),vec3(1.371,1.311,0.09),k),green);
    float hole = smoothstep(0.37,0.591,spray);
    float f = 0.331+0.131*n.y+0.291*petal;
    vec3 sunlit = vec3(2.911,1.671,1.31)*key*(0.14+0.71*hole);
    vec3 haze = vec3(0.319,0.19,0.711)*hole*petal*(1.0-0.77*green);
    vec3 glint = vec3(2.271,0.671,0.31)*hot*sq(petal)*hole;
    return c*(vec3(0.571,0.791,1.31)*f+sunlit)+haze+glint;
}
vec4 canopy(vec3 ray, vec4 bg, int mirrorEye) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    cell.y += 46*mirrorEye;
    float dy = 2.0*camera().y*float(mirrorEye);
    float nearest = bg.a;
    vec3 normal = vec3(0.0,1.0,0.0);
    vec3 point = vec3(0.0);
    vec3 tangent = vec3(0.0);
    float leaf = -1.0;
    for (int i = 0; i < 16; i++) {
        vec4 words = texelFetch(binsTex,cell+ivec2(56*i,0),0);
        if (dot(vec4(1.0),words)<0.5) { continue; }
        for (int lane = 0; lane < 4; lane++) {
            uint bits = uint(words[lane]);
            for (int j = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                int k = 20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                vec4 a = texelFetch(woodTex,ivec2(k,2*i),0);
                vec4 b = texelFetch(woodTex,ivec2(k,2*i+1),0);
                a.y += dy;
                b.y += dy;
                float tip = b.w;
                if (k >= 24) { tip = 0.019; }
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
                    if (hit < nearest) {
                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = ray*hit-a.xyz;
                        tangent = normalize(axis);
                        leaf = -1.0;
                    }
                }
                if (k < 24 || b.z-b.w*1.13 > nearest*ray.z) { continue; }
                float radius = b.w*(0.73+0.391*flowers);
                vec3 scale = vec3(1.0,1.411,1.0);
                vec3 v = b.xyz*scale;
                vec3 dir = ray*scale;
                float u = dot(v,dir)/dot(dir,dir);
                if (u < 0.0 || u-radius > nearest) { continue; }
                vec3 off = (u*dir-v)/radius;
                float r2 = dot(off,off);
                if (r2>1.0) { continue; }
                vec2 uv = off.xy+vec2(-0.311,-0.791)*off.z+vec2(float(k),float(i%8));
                vec2 cut = off.zy+vec2(0.391,0.781)*off.x+vec2(float(k)*0.39,0.0);
                float leafage = noise2(uv*6.917);
                float pod = noise2(cut*19.31);
                float high = 0.017+0.337*leafage+0.437*pod+0.197*noise2(uv*39.73);
                if (r2 >= high || pod+leafage<0.391) { continue; }
                float entry = u-radius*sqrt((high-r2)/dot(dir,dir));
                if (entry>=nearest) { continue; }
                nearest = entry;
                point = ray*entry-b.xyz;
                normal = normalize(point*scale*scale);
                leaf = float(k+80*(i%8));
            }
        }
    }
    if (nearest >= bg.a) { return bg; }
    vec3 c = vec3(0.0);
    if (leaf < 0.0) {
        c = shadeTrunk(point,normal,tangent,ray);
        float h = camera().y*(1.0-2.0*float(mirrorEye))+nearest*ray.y;
        c *= 0.33+0.67*smoothstep(0.091,0.719,h);
    }
    else { c = clusters(point,normal,ray,leaf); }
    float amount = 1.0-smoothstep(39.0,54.0,nearest);
    return vec4(mix(bg.rgb,c,amount),mix(bg.a,nearest,amount));
}

vec3 sky(vec3 ray) {
    float d = length(ray-sun());
    vec3 light = vec3(19.71,8.11,2.471)*bell(d*31.31)+vec3(3.17,1.17,0.31)*bell(d*6.9);
    float cloud = fbm(ray.xy*6.137);
    vec3 c = mix(vec3(0.171,0.331,0.791),vec3(1.711,1.351,1.511),cloud);
    c += light*sunlight;
    return c;
}

// Blend the two ends of the avenue before the origin is recycled.
float grainAt(vec2 p, float f) {
    vec2 q = vec2(p.x,40.0*fract(p.y/40.0));
    float a = noise2(q*f);
    if (q.y < 35.0) { return a; }
    return mix(a,noise2((q-vec2(0.0,40.0))*f),smoothstep(35.0,40.0,q.y));
}
float dapples(vec3 p) {
    vec2 s = p.xz+sun().xz*((5.57-p.y)/sun().y);
    s += breeze*vec2(0.171*cos(season()*3.0+0.12*s.x),0.089*sin(season()*4.0));
    float m = grainAt(s,0.657);
    float n = grainAt(s,1.71);
    float k = grainAt(s,7.73);
    return smoothstep(0.453,0.606,0.491*m+0.337*n+0.172*k);
}
float bands(float d, float r, float aa) {
    return 1.0-smoothstep(max(0.0,r-aa),r+aa,abs(d));
}
// Shadows lock to the foot of each trunk and lamp, including at the loop join.
float rootShadow(vec3 p) {
    float side = sign(p.x);
    float n = floor((p.z-6.811-0.431*side)/10.0+0.5);
    float id = 8.0*fract(n*0.25)+step(0.0,side);
    float z = 6.811+10.0*n+side*0.431+1.317*(hashCell(vec2(id,11.0))-0.5);
    float x = street(z)+side*(4.811+0.31*hashCell(vec2(id,3.0)));
    vec2 s = p.xz-vec2(x,z);
    float a = bell(1.231*length(s));
    vec2 shadow = s+sun().xz*clamp(-dot(s,sun().xz),0.0,4.0);
    float b = bell(length(shadow)*1.211);
    float lz = 1.83+0.39*side;
    float dz = center(p.z-lz,10.0);
    float dx = p.x-street(p.z-dz)-side*4.27;
    float c = bell(3.31*length(vec2(dx,dz)));
    return 1.0-sat(0.91*a+0.57*b+0.97*c);
}
vec3 pave(vec3 p, vec3 ray, float d, vec3 reflected) {
    float x = abs(p.x-street(p.z));
    float pw = max(0.001,d/resolution.y);
    float footprint = pw/max(0.19,-ray.y);
    float wet = grainAt(p.xz,1.391)*0.48+grainAt(p.xz,5.91)*0.141+grainAt(p.xz,0.59)*0.381;
    float b = mix(grainAt(p.xz,61.3),0.5,smoothstep(0.013,0.051,footprint));
    float aggregate = grainAt(p.xz,21.71);
    float grain = mix(aggregate,0.5,smoothstep(0.021,0.09,footprint));
    float a = mix(grainAt(p.xz,153.0),grain,smoothstep(0.005,0.019,footprint));
    float mottling = smoothstep(0.371,0.691,0.29*wet+0.41*b+0.31*a);
    float edge = smoothstep(2.49,3.817,x);
    float puddle = smoothstep(0.677,0.714,wet+0.193*edge)*wetness;
    float soot = sat(0.11+0.62*mottling+0.251*wet);
    vec3 base = mix(vec3(0.032,0.021,0.021),vec3(0.171,0.153,0.191),soot);
    float grit = 0.73+0.59*a;
    if (p.y > 0.05) {
        float blocks = min(abs(center(p.z,1.0)),abs(center(x,0.71)));
        float seam = bands(blocks,0.011,pw)*min(1.0,0.027/pw);
        base = mix(vec3(0.291,0.211,0.181),vec3(0.131,0.117,0.111),mottling)*grit*(1.0-0.59*seam);
        puddle *= 0.11;
    }
    float cover = smoothstep(2.13,4.29,x);
    float violet = smoothstep(0.801-0.279*cover,0.85-0.279*cover,mottling*0.281+a*0.241+b*0.271+wet*0.311);
    float flakes = violet*flowers;
    float direct = dapples(p)*sunlight*(1.0-smoothstep(29.0,51.0,d));
    float fresnel = pow(1.0-sat(-ray.y),3.0);
    vec3 color = mix(base,vec3(0.481,0.191,0.791)*(0.311+1.13*sq(a)),flakes);
    vec3 diffuse = vec3(0.341,0.371,0.611)+vec3(4.791,2.77,1.611)*direct;
    float shine = bell((ray.x+0.233)*7.61)*bell((ray.y+0.291)*3.71);
    float chroma = 0.31+0.971*fresnel;
    float gloss = (0.61+1.19*b)*mottling*(0.331+0.631*wetness);
    vec3 spec = vec3(1.93,1.17,0.49)*direct*gloss*(shine+0.17);
    color = color*diffuse+spec+vec3(0.039,0.043,0.131)*wetness*fresnel;
    color = mix(color,reflected*chroma,puddle*(1.0-flakes));
    color *= 1.0-0.711*bell((x-3.81)*9.1);
    float s = abs(x-0.83);
    float groove = bands(s,0.103,pw);
    float track = bands(s,0.047,pw);
    float line = bands(s-0.033,0.009,pw)*min(1.0,0.011/pw);
    float bright = smoothstep(0.21,0.77,grainAt(vec2(x*11.0,p.z),0.71));
    float gold = 0.271+0.93*direct+bright*0.91;
    vec3 glint = vec3(1.1,0.537,0.231)*gold*(0.137+0.97*shine)+vec3(0.151,0.141,0.211)*grit;
    color = mix(color,color*0.21,groove);
    color = mix(color,glint,track)+line*vec3(2.3,1.41,0.611)*gold;
    return color*rootShadow(p);
}
vec4 ground(vec3 eye, vec3 ray, vec4 bg, vec3 reflected) {
    if (ray.y>=-0.006) { return bg; }
    float d = -eye.y/ray.y;
    vec3 p = eye+ray*d;
    float h = (0.159-eye.y)/ray.y;
    vec3 q = eye+ray*h;
    if (abs(q.x-street(q.z)) > 3.81) {
        d = h;
        p = q;
    } else if (abs(p.x-street(p.z)) > 3.81) {
        for (int i = 0; i < 7; i++) {
            float mid = (d+h)*0.5;
            vec3 t = eye+ray*mid;
            if (abs(t.x-street(t.z)) > 3.81) { d = mid; } else { h = mid; }
        }
        p = eye+ray*d;
        float join = bands(center(p.z,0.8),0.013,d/resolution.y);
        float level = smoothstep(0.0,0.161,p.y);
        vec3 stone = vec3(0.241,0.187,0.171)*(0.39+0.931*level)*(0.39+mix(grainAt(vec2(p.y,p.z),57.11),0.5,smoothstep(6.0,20.0,d)));
        return vec4(stone*(0.39+1.51*dapples(p))*(1.0-0.73*join),d);
    }
    if (d > bg.a) { return bg; }
    return vec4(pave(p,ray,d,reflected),d);
}

vec3 masonry(vec2 p, float side, float pw) {
    vec2 tile = vec2(0.371,0.141);
    vec2 q = p/tile;
    q.x += 0.5*floor(q.y);
    vec2 bond = abs(fract(q)-vec2(0.5))*tile;
    float seam = min(0.5*tile.x-bond.x,0.5*tile.y-bond.y)+0.007*noise2(p*39.11);
    float value = hashCell(floor(q));
    vec3 tileCol = mix(vec3(0.471,0.237,0.121),vec3(0.371,0.117,0.037),sat(side));
    tileCol *= (0.53+0.61*value)*(0.491+0.917*noise2(p*17.61));
    vec3 stucco = vec3(0.237,0.179,0.131);
    return mix(tileCol,stucco,bands(seam,0.007,pw)*min(1.0,0.013/pw));
}
vec3 house(vec2 zy, float side, float aa) {
    float u = abs(center(zy.x,2.5));
    float v = center(zy.y-2.31,3.917);
    if (zy.y<1.017) { return masonry(zy*0.411,side,aa); }
    float bay = 16.0*fract(floor(zy.x/2.5+0.5)/16.0);
    float hue = hashCell(vec2(bay,side));
    vec3 c = masonry(zy,side,aa);
    float arch = length(vec2(u,max(0.0,v-0.53)));
    float bottom = -0.89;
    bool door = (zy.y<3.71 && fract(bay/4.0)<0.211);
    if (door) { bottom = -1.243; }
    float radius = max(arch,-v+bottom+0.69);
    if (radius < 0.89) {
        float trim = 0.57+0.29*cos(54.0*radius)+0.11*noise2(41.0*zy);
        c = vec3(0.891,0.691,0.451)*trim;
        if (radius < 0.671) {
            float mullion = max(bands(center(v-0.43,0.63),0.027,aa),bands(u,0.031,aa));
            c = mix(vec3(0.017,0.023,0.041),vec3(0.181,0.231,0.271),sq(noise2(zy*3.17)));
            c += vec3(0.971,0.371,0.113)*lamps*pow(hue,7.0);
            c = mix(c,vec3(0.41,0.29,0.173),mullion);
            if (door && v<0.61) {
                vec2 panel = abs(vec2(u-0.297,center(v-0.07,0.91)));
                float frame = max(panel.x*2.0,panel.y);
                c = mix(vec3(0.011,0.071,0.057),vec3(0.231,0.019,0.011),step(0.51,hue));
                c *= 0.81+0.47*cos(frame*37.0);
            }
            c *= 0.171+0.711*smoothstep(0.0,0.37,0.671-radius);
        }
    }
    c *= 0.31+0.79*smoothstep(0.0,0.711,1.67-v);
    return c;
}

// Intersect the tread, riser and cheek of each sandstone step independently.
// Along a flight this short a ray can meet at most one entrance per tread.
vec4 stoops(vec3 eye, vec3 ray, vec4 houseHit) {
    if (abs(ray.x)<0.117 || ray.y>0.051 || ray.z<0.011) { return houseHit; }
    float side = sign(ray.x);
    vec4 bg = houseHit;
    float run = 0.319;
    float rise = 0.133;
    float start = (6.839-eye.x*side)/abs(ray.x);
    float dw = run/abs(ray.x);
    float zEye = eye.z+side*0.87;
    for (int j = 0; j<9; j++) {
        float low = start+float(j)*dw;
        if (low>=bg.a || low>37.0) { break; }
        float high = low+dw;
        float z = center(zEye+(low+high)*0.5*ray.z,10.0);
        float front = (low+high)*0.5+(-0.957-z)/ray.z;
        float back = front+1.914/ray.z;
        float y = 0.159+rise*(1.0+float(j));
        float tread = (y-eye.y)/min(ray.y,-0.0001);
        float nearD = max(max(low,front),tread);
        if (nearD>=min(min(back,high),bg.a) || eye.y+nearD*ray.y>y+0.00003) { continue; }
        vec3 p = eye+ray*nearD;
        vec2 q = vec2(p.x+p.y,center(p.z+side*0.87,10.0));
        float grain = 0.48+0.29*noise2(q*5.711)+0.47*noise2(q*51.117);
        float seam = bands(y-p.y,0.017,nearD/resolution.y);
        vec3 stone = vec3(0.311,0.171,0.107);
        if (nearD==tread) { stone = vec3(0.631,0.441,0.311); }
        else if (nearD==front) { stone = vec3(0.179,0.093,0.059); }
        else { stone *= 0.51+seam; }
        stone *= vec3(0.41,0.471,0.71)+vec3(2.17,1.47,0.71)*sunlight*dapples(p);
        float fade = 1.0-smoothstep(27.0,37.0,nearD);
        bg = mix(bg,vec4(stone*grain,nearD),fade);
        break;
    }
    return bg;
}
vec4 terrace(vec3 eye, vec3 ray, vec4 bg) {
    if (abs(ray.x)<0.07) { return bg; }
    float side = sign(ray.x);
    vec4 seen = bg;
    for (int layer = 0; layer<4; layer++) {
        float x = 9.71;
        if (layer == 1) { x = 8.45; }
        if (layer == 2) { x = 7.97; }
        if (layer == 3) { x = 7.03; }
        float d = (x*side-eye.x)/ray.x;
        if (d>=seen.a || d>71.0) { continue; }
        vec3 p = eye+ray*d;
        // Meet at the dividing pier, away from the cut glass and panel paint.
        float z = 40.0*fract((p.z+side*0.87+1.25)/40.0)-1.25;
        float aa = max(0.002,d/resolution.y);
        vec2 zy = vec2(z,p.y);
        float col = abs(center(z-1.25,2.5));
        float gate = abs(center(z,10.0));
        float v = center(p.y-4.311,3.917);
        if (p.y<2.311) { v = p.y-4.311; }
        float cv = abs(v);
        vec3 c = vec3(0.0);
        float opacity = 1.0;
        if (layer==0) {
            if (p.y>8.23) { continue; }
            c = house(zy,side,aa);
        } else if (layer==1) {
            if (p.y>8.37) { continue; }
            float post = bands(col,0.059+0.093*bell((cv-0.39)*7.7),aa);
            float cornice = bands(v,0.143,aa);
            float rail = max(bands(v-0.913,0.039,aa),bands(v-0.211,0.027,aa));
            float rod = bands(center(z,0.25),0.019,aa);
            float ring = length(vec2(center(z+0.125,0.25),center(v,0.297)));
            float scroll = bands(ring-0.097,0.019,aa);
            float lace = max(rod,scroll)*bands(v-0.49,0.41,aa);
            float hem = 0.247+0.071*cos(31.416*z)+0.291*bell(col*4.13);
            float frieze = max(scroll,rod)*bands(v+0.149,hem,aa);
            opacity = max(max(post,cornice),max(rail,max(lace,frieze)));
            c = vec3(0.93,0.811,0.711)*(0.79+0.171*cos(col*53.1)+0.151*sin(v*37.7));
            c *= 1.0-0.67*bands(v+0.073,0.031,aa);
            c *= 1.0-0.61*bands(v+0.191,0.017,aa);
            if (cv < 0.17) { c *= vec3(0.61,0.49,0.33); }
        } else if (layer==2) {
            float n = fbm(zy*vec2(1.21,1.73));
            if (p.y>1.49+n*1.691 || gate<0.91) { continue; }
            float speck = noise2(zy*43.11);
            float leaf = noise2(zy*vec2(18.11,27.17));
            float hot = smoothstep(0.49,0.731,0.311*n+0.39*leaf+0.39*speck);
            c = mix(vec3(0.011,0.031,0.017),vec3(0.417,0.441,0.017),sq(hot)*n*1.19);
            c += vec3(0.571,0.091,0.231)*smoothstep(0.71,0.817,0.717*speck+0.271*leaf)*hot;
        } else {
            if (gate<0.91 || p.y>2.131) { continue; }
            float column = bands(col,0.17,aa);
            if (p.y < 0.917+0.51*column) {
                c = masonry(zy*0.47,side,aa)*vec3(1.19,1.571,1.93);
                float moss = noise2(zy*vec2(3.71,0.931));
                c *= (0.39+0.817*noise2(zy*51.31))*(0.57+0.911*moss);
                c *= 1.0-0.41*bell((col-0.179)*37.0)*column;
                c *= 0.59+0.831*bands(p.y-0.861,0.041,aa);
            } else {
                float tip = 0.019+0.041*bell((p.y-1.87)*13.0);
                opacity = max(bands(center(z,0.25),tip,aa),max(bands(p.y-1.73,0.039,aa),bands(p.y-1.19,0.027,aa)));
                opacity *= 1.0-smoothstep(1.811,2.131,p.y);
                c = vec3(0.013,0.013,0.017)+vec3(0.079,0.049,0.021)*bands(p.y-1.761,0.017,aa);
            }
        }
        if (opacity<0.01) { continue; }
        float light = 0.357+0.73*dapples(p);
        c *= vec3(0.251,0.261,0.419)+vec3(2.11,1.371,0.681)*light*sunlight*(0.67+0.17*side);
        opacity *= 1.0-smoothstep(51.0,71.0,d);
        seen = mix(seen,vec4(c,d),opacity);
    }
    return seen;
}


float lanternProfile(float y) {
    float body = 0.067+0.039*bell((y-0.39)*0.97);
    body += 0.111*(1.0-smoothstep(0.83,0.971,y))+0.071*bell(13.1*(y-0.21));
    body += 0.067*bell((y-1.03)*19.0)+0.079*bell((y-3.131)*17.0);
    if (y>3.191) {
        body = 0.171+0.121*sat((y-3.191)/0.57)+0.049*bell((y-3.79)*41.0);
        body *= 1.0-smoothstep(3.791,4.041,y);
        body += 0.043*bell((y-4.039)*19.1);
    }
    return body;
}
vec4 lanterns(vec3 eye, vec3 ray, vec4 bg) {
    vec4 front = bg;
    float cosY = length(ray.xz);
    vec2 rd = ray.xz/max(0.001,cosY);
    for (int j = 0; j<8; j++) {
        float side = 2.0*float(j%2)-1.0;
        float z = 1.83+10.0*float(j/2)+0.39*side;
        vec2 pos = vec2(street(z)+4.27*side-eye.x,40.0*fract((z-eye.z+1.0)/40.0)-1.0);
        float along = dot(rd,pos);
        float crossX = pos.x*rd.y-pos.y*rd.x;
        if (abs(crossX)>1.11 || along<0.537) { continue; }
        float d = along/cosY;
        if (d-0.53 > front.a) { continue; }
        float h = eye.y+ray.y*d;
        if (h<0.0 || h>4.77) { continue; }
        float beam = lamps*bell(3.0*length(vec2(crossX,h-3.51)));
        vec3 fire = vec3(3.17,1.319,0.271);
        front = vec4(front.rgb+fire*0.19*beam,front.a);
        float w = lanternProfile(h);
        float r = crossX/max(0.001,w);
        float aa = 0.79*d/resolution.y;
        float occ = bands(crossX,w,aa);
        if (occ<0.01 || h>4.11) { continue; }
        float facing = sqrt(max(0.0,1.0-r*r));
        float gloss = bell((r+0.471)*19.0)+0.47*bell((r-0.73)*31.0);
        float ribs = 0.31+0.271*pow(abs(sin(r*14.17)),7.0);
        vec3 c = vec3(0.071,0.071,0.091)*(ribs+0.311*abs(r))+vec3(0.581,0.309,0.119)*gloss;
        if (h>3.247 && h<3.739) {
            float glass = smoothstep(0.041,0.147,abs(abs(r)-0.481))*smoothstep(0.017,0.159,1.0-abs(r));
            float core = bell(11.1*(h-3.471))*bell(2.67*r);
            c += glass*(vec3(0.271,0.161,0.091)*facing+fire*lamps*(0.29+core*3.111));
        }
        float a = occ*(1.0-smoothstep(31.0,37.71,d));
        front = mix(front,vec4(c,d-w*facing/cosY),a);
    }
    return front;
}

vec3 glimmer(vec2 uv, vec3 eye, vec3 ray) {
    vec2 offset = vec2(0.0);
    if (ray.y < -0.017) {
        vec2 p = eye.xz-ray.xz*(eye.y/ray.y);
        offset = vec2(grainAt(p,57.0),grainAt(p,21.0))-vec2(0.5);
    }
    ivec2 size = ivec2(textureSize(mirrorTex,0));
    vec2 p = clamp(uv*vec2(size)-vec2(0.5)+offset*vec2(1.1,3.1),vec2(0.0),vec2(size)-vec2(1.01));
    ivec2 v = ivec2(floor(p));
    vec2 f = fract(p);
    return mix(mix(texelFetch(mirrorTex,v,0).rgb,texelFetch(mirrorTex,v+ivec2(1,0),0).rgb,f.x),
               mix(texelFetch(mirrorTex,v+ivec2(0,1),0).rgb,texelFetch(mirrorTex,v+ivec2(1),0).rgb,f.x),f.y);
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 bg = vec4(sky(ray),111.0);
    bg = stoops(eye,ray,terrace(eye,ray,bg));
    vec3 reflected = glimmer(uv,eye,ray);
    bg = ground(eye,ray,bg,reflected);
    vec4 src = lanterns(eye,ray,canopy(ray,bg,0));
    float d = length(ray-sun());
    float mist = 1.0-exp(-0.0147*max(0.0,src.a-4.71));
    vec3 haze = vec3(0.911,0.661,0.553);
    vec3 c = mix(src.rgb,haze,mist*0.49);
    float y = ray.y/max(0.01,ray.z);
    if (src.a>39.0 && y<0.291) {
        float hill = 0.121+0.071*sin(11.31*ray.x)+0.077*fbm(vec2(ray.x*17.0,4.71));
        float cloud = fbm(vec2(ray.x*113.1,y*87.1));
        vec3 ridge = mix(vec3(0.171,0.091,0.231),vec3(1.191,0.771,0.371),cloud*cloud);
        ridge += vec3(0.771,0.391,0.131)*smoothstep(0.69,0.741,cloud);
        vec3 hillCol = mix(haze,ridge,smoothstep(-0.047,0.141,y));
        c = mix(c,hillCol,smoothstep(39.0,63.0,src.a)*(1.0-smoothstep(hill,hill+0.011,y)));
    }
    c += vec3(0.59,0.217,0.081)*bell(d*6.11)*sunlight;
    return vec4(c,src.a);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float wind;
uniform float ember;
uniform highp sampler2D poseTex;
uniform highp sampler2D tilesTex;
uniform highp sampler2D grainsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(0.823*(travel-0.5)+0.127*sin(phase),0.933+0.274*altitude+0.21*sq(approach),1.071*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.029*wind*sin(2.0*phase+0.64));
    vec2 yz = turn(vec2(film.y,0.946),0.046+0.061*approach);
    vec2 xz = turn(vec2(film.x,yz.y),0.087*sin(phase+0.48));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float bell(float x) { return exp(-x*x); }
float tau() { return 6.28318530718*fract(time); }

vec3 arch(vec3 a, vec3 b, vec3 c, float u) {
    return mix(mix(a,b,u),mix(b,c,u),u);
}
vec3 sundir() { return normalize(vec3(-0.032,0.366,1.0)); }

// Solve the closest approach to the arch in the plane normal to the ray.
// Two subarcs keep both sides of the folded blades reachable.
vec4 stalks(vec3 eye, vec3 ray, float depth) {
    ivec2 tile = clamp(ivec2(floor(ray.xy/ray.z*32.0))+ivec2(48,40),ivec2(0),ivec2(95,79));
    float pitch = 1.022/min(resolution.y,1.24*resolution.x);
    vec4 hit = vec4(depth,-1.0,0.0,0.0);
    for (int g = 0; g<10; g++) {
        float row = floor(1.5*float(g));
        if (eye.z+hit.x*ray.z<0.391+0.271*row+0.024*row*row) { break; }
        vec4 mask = texelFetch(tilesTex,tile+ivec2(96*g,0),0);
        if (dot(mask,vec4(1.0))<0.5) { continue; }
        for (int k = 0; k<4; k++) {
            uint bits = uint(mask[k]);
            for (int j = 0; j<24; j++) {
                if (bits==0u) { break; }
                uint first = bits & (~bits+1u);
                int id = g*96+k*24+int(floatBitsToUint(float(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                int organ = id%4;
                vec4 root = texelFetch(poseTex,ivec2(0,id),0);
                vec3 a = root.xyz-eye;
                if (a.z>hit.x*ray.z+0.83) { continue; }
                vec4 elbow = texelFetch(poseTex,ivec2(1,id),0);
                vec4 tip = texelFetch(poseTex,ivec2(2,id),0);
                vec3 b = elbow.xyz-eye;
                vec3 c = tip.xyz-eye;
                vec3 q = a-ray*dot(a,ray);
                vec3 v = 2.0*(b-a);
                vec3 w = a+c-2.0*b;
                vec3 qv = v-ray*dot(v,ray);
                vec3 qw = w-ray*dot(w,ray);
                for (int h = 0; h<2; h++) {
                    float lo = 0.5*float(h);
                    vec3 start = q+lo*(qv+qw*lo);
                    vec3 dir = qv+qw*(0.5+2.0*lo);
                    float u = lo+clamp(-dot(start,dir)/max(0.000001,dot(dir,dir)),0.0,0.5);
                    for (int it = 0; it<2; it++) {
                        vec3 local = q+u*(qv+u*qw);
                        vec3 tangent = qv+2.0*u*qw;
                        u = clamp(u-dot(local,tangent)/max(0.000001,dot(tangent,tangent)),lo,lo+0.5);
                    }
                    if (u==0.5 && dot(q+0.5*(qv+0.5*qw),qv+qw)*(float(h)-0.5)>0.0) { continue; }
                    vec3 p = a+u*(v+u*w);
                    float z = dot(p,ray);
                    if (z<0.12 || z>hit.x+3.37*root.w) { continue; }
                    vec3 diff = ray*z-p;
                    float width = root.w;
                    if (organ==0) { width *= 1.0-0.51*u; }
                    if (organ==1) { width *= (0.29+0.74*sqrt(sat(1.0-sq(2.0*u-1.0))))*(1.0-0.48*u*u); }
                    if (organ>=2) {
                        width *= (0.46+0.54*abs(cos(tip.w*8.0+u*4.287)))*(0.731+1.23*u)*(1.0-u*u);
                    }
                    float distance2 = dot(diff,diff);
                    float bound = width*1.92;
                    if (organ==1 && id<273) { bound = max(bound,root.w*(1.13+0.76*u)); }
                    if (distance2>sq(bound+pitch*z)) { continue; }
                    if (organ==1 && id<273) {
                        int base = int(floor(72.0*u));
                        for (int si = -11; si<=4; si++) {
                            int tooth = base+si;
                            if (tooth<0 || tooth>71) { continue; }
                            vec4 baseSeed = texelFetch(grainsTex,ivec2(tooth*2,id/4),0);
                            vec3 seg = texelFetch(grainsTex,ivec2(tooth*2+1,id/4),0).xyz-baseSeed.xyz;
                            vec3 offset = baseSeed.xyz-eye;
                            vec3 proj = seg-ray*dot(ray,seg);
                            float s = sat(-dot(offset,proj)/max(0.0000001,dot(proj,proj)));
                            vec3 e = offset+seg*s;
                            float drop = dot(e,ray);
                            vec3 delta = e-drop*ray;
                            float seedWidth = baseSeed.w*(0.074+0.931*sqrt(sat(1.0-sq(3.04*s-0.765))))*(1.0-0.731*s);
                            float radius = max(seedWidth,pitch*drop*(0.36+0.17*(1.0-s)));
                            float d2 = dot(delta,delta);
                            if (d2>radius*radius) { continue; }
                            float nearZ = drop-sqrt(max(0.0,radius*radius-d2));
                            if (nearZ<hit.x) { hit = vec4(nearZ,float(id),s,float(tooth)+2.0); }
                        }
                        width *= 0.51;
                    }
                    vec3 bt = normalize(cross(v+2.0*u*w,ray));
                    float across = dot(diff,bt)/max(width,pitch*z);
                    float form = 0.0;
                    if (organ==1 && id>=273) {
                        float roll = 0.36*across+tip.w;
                        float kernel = u*22.0+roll+0.41*sin(13.0*u+elbow.w*31.0);
                        float key = hashCell(vec2(floor(kernel),float(id)));
                        float d = abs(fract(kernel)-0.5);
                        float awn = sin(6.2831853*(kernel*2.0+roll*3.41+across*across));
                        float barbs = smoothstep(0.81-2.0*pitch*z,0.99,awn);
                        width *= 0.539+key*0.171+0.412*sqrt(sat(1.0-4.0*d*d))+0.216*barbs*key;
                        form = key+0.161*barbs;
                    }
                    width = max(width,0.46*pitch*z);
                    if (distance2>width*width) { continue; }
                    float front = z-sqrt(max(0.0,width*width-distance2));
                    if (front<hit.x) { hit = vec4(front,float(id),u,form); }
                }
            }
        }
    }
    return hit;
}

vec4 bedAt(vec2 p) {
    return landLinear((p*58.0+vec2(320.0,83.0))/vec2(640.0,720.0));
}
float terrain(vec3 eye, vec3 ray) {
    if (ray.y> -0.038) { return 99.0; }
    float a = max(0.25,(eye.y-0.35)/(-ray.y));
    float d = a;
    for (int j = 0; j<61; j++) {
        vec3 p = eye+ray*d;
        if (p.z>10.73 || abs(p.x)>5.43) { break; }
        float y = p.y-bedAt(p.xz).x;
        if (y<=0.0) {
            for (int k = 0; k<4; k++) {
                float mid = (a+d)*0.5;
                vec3 hit = eye+ray*mid;
                if (hit.y>bedAt(hit.xz).x) { a = mid; } else { d = mid; }
            }
            return d;
        }
        a = d;
        // A shallow ray crosses more ground per vertical step. Restrict
        // the near steps to the width of the clinker height samples.
        float footprint = mix(0.058,0.016,smoothstep(0.12,0.38,-ray.y));
        d += footprint+max(y-0.041,0.0)*0.84;
    }
    return 99.0;
}
vec3 cinder(vec3 p, vec3 ray) {
    vec4 at = bedAt(p.xz);
    vec2 e = vec2(0.018,0.0);
    float dx = bedAt(p.xz-e).x-bedAt(p.xz+e).x;
    float dz = bedAt(p.xz-e.yx).x-bedAt(p.xz+e.yx).x;
    float grit = noise2(p.xz*117.19);
    vec3 n = normalize(vec3(dx+0.019*(grit-0.5),0.036,dz));
    float skylight = 0.046+0.331*sq(sat(dot(n,sundir())));
    float fleck = pow(sat(dot(reflect(ray,n),sundir())),13.0)*sq(grit);
    vec3 ash = vec3(0.153,0.136,0.131)*(0.118+1.01*at.g*grit)*skylight;
    return ash+vec3(0.4,0.313,0.26)*fleck+vec3(0.791,0.054,0.014)*ember*at.w;
}
vec3 frontier(vec3 eye, vec3 ray, vec2 uv) {
    vec3 sky = solarLinear(uv).rgb;
    float t = tau();
    vec2 slope = ray.xy/ray.z;
    if (slope.y>0.29) { return sky; }
    for (int j = 2; j>=0; j--) {
        float rank = float(j);
        float z = 16.0+rank*18.0;
        float x = (eye.x+(z-eye.z)*slope.x)/z;
        float a = 21.13*rank+4.13*x;
        float ridge = 0.065+0.024*rank+0.044*sin(3.1*x-0.91*rank)+0.021*cos(8.14*x+0.93*rank);
        ridge += 0.036*noise2(vec2(a*1.8,rank))+0.009*noise2(vec2(a*12.1,rank));
        float v = (eye.y+(z-eye.z)*slope.y)/z;
        float grit = noise2(vec2(931.0*x,41.0*rank));
        ridge += 0.005*sq(grit);
        float below = ridge-v;
        if (below< -0.049) { continue; }
        float washed = noise2(vec2(a,31.0*v)+vec2(2.81*ridge));
        float furrows = sq(noise2(vec2(98.0*x+53.0*v,84.0*v+10.71*washed)));
        float streak = noise2(vec2(233.0*x,213.0*v));
        vec3 slopeCol = vec3(0.074,0.069,0.065)*(0.143+0.691*washed+0.52*furrows+0.32*streak);
        slopeCol += vec3(0.039,0.041,0.048)*(rank+0.46)*bell(9.0*below);
        sky = mix(sky,slopeCol,smoothstep(-0.0012,0.0012,below));
        if (j==1) {
            float front = noise2(vec2(x*32.1,6.34))+0.3*noise2(vec2(129.0*x,1.9));
            float flicker = noise2(vec2(x*166.0+0.296*cos(4.0*t),57.0*v+sin(3.0*t)));
            float tongues = 0.016*sq(front)*smoothstep(0.51,0.73,front)*sq(flicker);
            float flame = bell((below+0.27*tongues-0.003)/(0.001+0.78*tongues));
            sky += vec3(4.91,0.587,0.036)*flame*ember*front*sq(grit+0.011);
            sky += vec3(0.129,0.028,0.008)*ember*sq(front)*bell(below*27.0);
        }
    }
    return sky;
}
vec3 husk(vec4 hit, vec3 eye, vec3 ray) {
    int id = int(hit.y);
    int organ = id%4;
    vec4 a = texelFetch(poseTex,ivec2(0,id),0);
    vec4 b = texelFetch(poseTex,ivec2(1,id),0);
    vec4 c = texelFetch(poseTex,ivec2(2,id),0);
    float u = hit.z;
    vec3 center = arch(a.xyz,b.xyz,c.xyz,u);
    vec3 p = eye+hit.x*ray;
    vec3 axis = normalize(mix(b.xyz-a.xyz,c.xyz-b.xyz,u));
    float kernel = hit.w;
    float bristle = 0.0;
    if (organ==1 && hit.w>1.5) {
        int tooth = int(hit.w)-2;
        vec4 baseSeed = texelFetch(grainsTex,ivec2(tooth*2,id/4),0);
        vec4 endSeed = texelFetch(grainsTex,ivec2(tooth*2+1,id/4),0);
        center = mix(baseSeed.xyz,endSeed.xyz,u);
        axis = normalize(endSeed.xyz-baseSeed.xyz);
        kernel = endSeed.w;
        bristle = smoothstep(0.49,0.631,u);
    }
    vec3 radial = normalize(p-center);
    vec3 n = radial;
    float az = dot(radial,normalize(cross(axis,vec3(0.17,0.13,1.0))));
    vec2 st = vec2(az,u);
    float grain = noise2(st*vec2(11.57,164.31)+vec2(35.0*c.w));
    float fiber = noise2(st*vec2(32.3,13.4)+vec2(7.3*grain,0.0));
    float chop = noise2(st*vec2(5.3,38.7));
    float curl = 0.079*grain+0.094*sin(az*16.1+u*4.7);
    n = normalize(radial+axis*curl+vec3(0.19*(fiber-0.5)));
    float sheen = pow(sat(dot(reflect(ray,n),sundir())),13.0);
    float edge = pow(1.0-sat(-dot(n,ray)),3.0);
    float gloss = 0.737*sheen+0.241*edge+0.179*pow(sat(n.y),4.0)*chop;
    // Lengthwise fire-polished fibers split the lobe along the stalk.
    vec3 halfLight = normalize(sundir()-ray);
    float ribbon = bell(dot(halfLight,axis)*5.3)*pow(sat(dot(n,halfLight)),4.0);
    gloss += (0.71+0.85*chop)*ribbon*(0.04+0.52*sq(fiber));
    float diffuse = 0.543+1.01*sat(dot(n,sundir()));
    vec3 col = vec3(0.079,0.068,0.061)*(0.35+0.81*chop)*diffuse*(0.54+0.81*fiber);
    col += vec3(0.683,0.481,0.433)*gloss*(0.31+1.4*grain);
    float glow = 0.087*smoothstep(0.734,0.892,grain+0.171*chop)*fiber;
    if (organ==1) {
        col += vec3(0.49,0.32,0.19)*grain*(0.19+0.74*kernel)*bristle;
        float seam = sin(149.0*u+az*4.21+1.83*chop);
        float hot = smoothstep(0.551,0.867,0.491*kernel+0.37*grain+0.22*chop+0.097*seam);
        float burn = 0.526+0.326*sin(3.0*tau()+float(id)*4.71-6.41*u);
        col *= vec3(0.93,0.803,0.747);
        float shell = smoothstep(0.11,0.71,dot(sundir(),n)+0.37)*kernel;
        col += vec3(0.369,0.062,0.017)*shell*(0.16+0.738*grain);
        col += vec3(0.327,0.019,0.007)*grain*(0.08+edge)*kernel;
        glow += smoothstep(0.03,0.91,hot)*(0.137+1.57*sq(grain)+0.68*edge+0.38*bristle)*burn;
    }
    col += ember*vec3(1.931,0.073,0.017)*glow;
    return col*(0.15+0.85*smoothstep(-0.03,0.68,p.y));
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float d = terrain(eye,ray);
    vec4 hit = stalks(eye,ray,d);
    vec3 color = vec3(0.0);
    if (hit.y>=0.0) { color = husk(hit,eye,ray); }
    else if (d<50.0) { color = cinder(eye+ray*d,ray); }
    else { color = frontier(eye,ray,uv); }
    if (hit.x<40.0) {
        color = mix(color,vec3(0.224,0.206,0.223),veil*smoothstep(0.74,7.11,hit.x)*0.96);
    }
    return vec4(color,hit.x);
}

void main() { fragColor = draw(v_texCoord); }

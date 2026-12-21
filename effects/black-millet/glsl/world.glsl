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
uniform highp sampler2D hillTex;
uniform highp sampler2D crestTex;
uniform highp sampler2D clumpTex;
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
vec3 sundir() { return normalize(vec3(-0.078,0.324,1.0)); }


// Let the awn catch the wind independently of the kernel below it.
// Its taper flattens toward a fine specular tip.
vec4 filament(vec3 eye, vec3 ray, vec3 a, vec3 b, float pixel, vec4 current, int id, int tooth) {
    vec3 q = a-eye;
    vec3 v = b-a;
    vec3 u = v-ray*dot(ray,v);
    float f = sat(-dot(q,u)/max(0.00000001,dot(u,u)));
    vec3 p = q+v*f;
    float z = dot(p,ray);
    if (z<=0.12 || z>current.x+0.001) { return current; }
    vec3 e = p-ray*z;
    float radius = max(0.00076*(1.0-0.84*f),0.521*pixel*z);
    float disc = sq(radius)-dot(e,e);
    if (disc<=0.0) { return current; }
    float depth = z-sqrt(disc);
    if (depth>=current.x) { return current; }
    return vec4(depth,float(id),f,float(tooth)+82.0);
}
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
                if (organ==1 && id<273) {
                    int stem = id/4;
                    vec4 seeds = texelFetch(clumpTex,tile+ivec2((stem%12)*96,(stem/12)*80),0);
                    for (int m = 0; m<3; m++) {
                        uint word = uint(seeds[m]);
                        for (int stepIndex = 0; stepIndex<24; stepIndex++) {
                            if (word==0u) { break; }
                            uint lsb = word & (~word+1u);
                            int tooth = m*24+int(floatBitsToUint(float(lsb))>>23u)-127;
                            word = word & (word-1u);
                            vec4 baseSeed = texelFetch(grainsTex,ivec2(tooth*3,id/4),0);
                            vec3 seg = texelFetch(grainsTex,ivec2(tooth*3+1,id/4),0).xyz-baseSeed.xyz;
                            if (id<48) {
                                vec3 spike = texelFetch(grainsTex,ivec2(tooth*3+2,id/4),0).xyz;
                                hit = filament(eye,ray,baseSeed.xyz+0.517*seg,spike,pitch,hit,id,tooth);
                            }
                            vec3 offset = baseSeed.xyz-eye;
                            vec3 proj = seg-ray*dot(ray,seg);
                            float s = sat(-dot(offset,proj)/max(0.0000001,dot(proj,proj)));
                            vec3 e = offset+seg*s;
                            float drop = dot(e,ray);
                            vec3 delta = e-drop*ray;
                            float seedWidth = baseSeed.w*(0.043+0.89*sqrt(sat(1.0-sq(3.04*s-0.765))))*(1.0-0.731*s);
                            float radius = max(seedWidth,pitch*drop*(0.36+0.17*(1.0-s)));
                            float d2 = dot(delta,delta);
                            if (drop<0.12 || d2>radius*radius) { continue; }
                            float nearZ = drop-sqrt(max(0.0,radius*radius-d2));
                            if (nearZ<hit.x) { hit = vec4(nearZ,float(id),s,float(tooth)+2.0); }
                        }
                    }
                }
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
                    if (z<0.12 || z>hit.x+4.78*root.w) { continue; }
                    vec3 diff = ray*z-p;
                    float width = root.w;
                    if (organ==0) { width *= 1.0-0.51*u; }
                    if (organ==1) { width *= (0.29+0.74*sqrt(sat(1.0-sq(2.0*u-1.0))))*(1.0-0.48*u*u); }
                    if (organ>=2) {
                        width *= (0.46+0.54*abs(cos(tip.w*8.0+u*4.287)))*(0.731+1.23*u)*(1.0-u*u);
                    }
                    float distance2 = dot(diff,diff);
                    float bound = width*1.92;
                    if (organ==1 && id<273) { width *= 0.51; }
                    if (distance2>sq(bound+pitch*z)) { continue; }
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
    vec3 ash = vec3(0.279,0.257,0.246)*(0.118+1.01*at.g*grit)*skylight;
    return ash+vec3(0.54,0.426,0.321)*fleck+vec3(0.742,0.072,0.018)*ember*at.w;
}
// Intersect a sloping ray with the ridge profile before adding the
// smoke layer. Reconstruct the cross-slope normal in physical units.
vec3 frontier(vec3 eye, vec3 ray, vec2 uv) {
    vec3 sky = solarLinear(uv).rgb;
    vec2 slope = ray.xy/ray.z;
    if (slope.y>0.349) { return sky; }
    float t = tau();
    float ix = clamp(slope.x*424.0+639.5,1.0,1277.99);
    int col = int(ix);
    float blend = fract(ix);
    vec3 heat = vec3(0.0);
    for (int j = 0; j<48; j++) {
        vec4 h0 = texelFetch(crestTex,ivec2(col,j),0);
        vec4 h1 = texelFetch(crestTex,ivec2(col+1,j),0);
        vec4 z4 = vec4(8.5,8.83,9.16,9.49)+vec4(float(j)*1.32);
        vec4 y4 = vec4(eye.y)+(z4-vec4(eye.z))*slope.y;
        vec4 line = mix(h0,h1,blend)-y4;
        if (max(max(line.x,line.y),max(line.z,line.w))<0.0) { continue; }
        for (int k = 0; k<4; k++) {
            if (line[k]<0.0) { continue; }
            int row = 4*j+k;
            ivec2 i = ivec2(col,row);
            vec4 a = texelFetch(hillTex,i,0);
            vec4 b = texelFetch(hillTex,i+ivec2(1,0),0);
            vec4 survey = mix(a,b,blend);
            float z = z4[k];
            float x = eye.x+(z-eye.z)*slope.x;
            float y = y4[k];
            float rise = y-survey.x;
            if (survey.y>0.001) {
                float flame = noise2(vec2(6.83*x+0.71*sin(t*4.0+4.47*y),11.7*y+2.51*cos(t*2.0)));
                float lick = noise2(vec2(18.0*x+0.36*cos(6.0*t+y),19.0*y-0.88*sin(4.0*t)));
                float span = 0.69*survey.y*(0.28+0.72*sq(flame+0.173*lick));
                float hot = smoothstep(-0.067,0.043,span-max(rise,0.0));
                heat += ember*vec3(3.47,0.597,0.044)*sq(survey.y)*(0.08+sq(lick))*hot;
            }
            if (rise>0.0) { continue; }
            float along = texelFetch(hillTex,ivec2(col,min(191,row+1)),0).x-texelFetch(hillTex,ivec2(col,max(0,row-1)),0).x;
            float dx = (b.x-a.x)*424.0/max(z-eye.z,1.0);
            vec3 n = normalize(vec3(-dx,1.0,dx*slope.x-along/0.66));
            float key = sat(dot(n,normalize(vec3(-0.64,0.479,0.57))));
            float grit = noise2(vec2(x*12.6+y*8.11,y*29.0));
            float fold = sq(noise2(vec2(x*2.913-y*3.81+2.31*survey.z,y*6.4+z*0.22)));
            vec3 stone = vec3(0.097,0.089,0.088)*(0.341+0.83*survey.z+0.87*fold)*(0.36+0.844*key)*(0.538+0.78*grit);
            float breeze = noise2(vec2(0.57*x+0.43*sin(t)+0.42*survey.z,3.63*y+0.17*cos(t)));
            float smoke = bell((y-1.21-1.19*survey.z)*1.69)*smoothstep(10.0,19.0,z)*(0.46+0.91*breeze);
            float veilZ = sat(0.171+0.617*smoke+0.318*smoothstep(25.0,63.0,z));
            vec3 col = mix(stone,vec3(0.311,0.314,0.339),veilZ);
            col += vec3(0.135,0.035,0.016)*ember*exp(-0.45*abs(z-32.3));
            return col+heat;
        }
    }
    return sky+heat;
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
        bool silk = hit.w>=82.0;
        int tooth = int(hit.w)-2;
        if (silk) { tooth -= 80; }
        vec4 baseSeed = texelFetch(grainsTex,ivec2(tooth*3,id/4),0);
        vec4 endSeed = texelFetch(grainsTex,ivec2(tooth*3+1,id/4),0);
        if (silk) {
            vec3 spike = texelFetch(grainsTex,ivec2(tooth*3+2,id/4),0).xyz;
            vec3 pivot = mix(baseSeed.xyz,endSeed.xyz,0.517);
            baseSeed = vec4(pivot,baseSeed.w);
            endSeed = vec4(spike,endSeed.w);
        }
        center = mix(baseSeed.xyz,endSeed.xyz,u);
        axis = normalize(endSeed.xyz-baseSeed.xyz);
        kernel = endSeed.w;
        bristle = smoothstep(0.49,0.631,u);
        if (silk) { bristle = 1.0; }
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
    vec3 halfLight = normalize(sundir()-ray+vec3(0.00001,0.0,0.0));
    float ribbon = bell(dot(halfLight,axis)*5.3)*pow(sat(dot(n,halfLight)),4.0);
    gloss += (0.71+0.85*chop)*ribbon*(0.04+0.52*sq(fiber));
    float diffuse = 0.543+1.01*sat(dot(n,sundir()));
    vec3 col = vec3(0.107,0.092,0.084)*(0.35+0.81*chop)*diffuse*(0.54+0.81*fiber);
    col += vec3(0.917,0.831,0.758)*gloss*(0.31+1.4*grain);
    float glow = 0.087*smoothstep(0.734,0.892,grain+0.171*chop)*fiber;
    if (organ==1) {
        col += vec3(0.658,0.46,0.32)*grain*(0.19+0.74*kernel)*bristle;
        float seam = sin(149.0*u+az*4.21+1.83*chop);
        float hot = smoothstep(0.551,0.867,0.557*kernel+0.31*grain+0.221*chop+0.097*seam);
        float burn = 0.526+0.326*sin(3.0*tau()+float(id)*4.71-6.41*u);
        col *= vec3(0.93,0.803,0.747);
        float shell = smoothstep(0.11,0.71,dot(sundir(),n)+0.37)*kernel;
        col += vec3(0.369,0.062,0.017)*shell*(0.16+0.738*grain);
        col += vec3(0.327,0.019,0.007)*grain*(0.08+edge)*kernel;
        glow += smoothstep(0.03,0.91,hot)*(0.112+1.32*sq(grain)+0.71*edge+0.54*bristle)*burn;
    }
    if (organ>=2) {
        float rib = exp(-sq((az+0.17)*16.3));
        float line = noise2(vec2(53.0*az,11.3*u));
        col *= 0.41+0.79*line+0.42*rib;
        col += vec3(0.178,0.135,0.127)*edge*line;
    }
    if (organ==1) {
        col += vec3(1.81,1.13,0.766)*edge*sq(kernel)*pow(fiber,3.0);
        glow += 0.43*sq(kernel)*bristle*edge;
    }
    if (organ==1 && bristle<0.529) {
        float glint = smoothstep(0.61,0.907,0.46*fiber+0.41*grain+0.48*kernel);
        col += vec3(0.991,0.593,0.372)*pow(sat(dot(halfLight,n)),5.71)*glint;
        glow += 0.108*glint*sq(0.54+0.51*kernel);
    }
    if (organ==1 && hit.w>1.5) {
        float stripe = 0.68+0.32*cos(az*11.76+1.69*u);
        float scale = 0.33+0.64*stripe*sq(0.42+0.75*chop);
        col *= scale;
        glow *= (0.469+0.64*scale+0.37*bristle);
        float rim = sat(0.35+dot(n,normalize(vec3(-0.429,0.75,0.43))));
        col += vec3(0.471,0.184,0.043)*sq(rim)*grain;
        if (hit.w>=82.0) {
            col += vec3(0.414,0.213,0.082)*pow(fiber,3.0);
            glow += 0.28*sq(kernel);
            float taper = (0.26+0.89*kernel)*(1.0-0.65*u);
            glow *= taper;
            col *= 0.075+0.61*taper;
        }
    }
    col += ember*vec3(2.161,0.093,0.027)*glow;
    return col*(0.27+0.73*smoothstep(-0.03,0.68,p.y));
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
        color = mix(color,vec3(0.193,0.188,0.191),veil*smoothstep(0.74,7.11,hit.x)*0.96);
    }
    return vec4(color,hit.x);
}

void main() { fragColor = draw(v_texCoord); }

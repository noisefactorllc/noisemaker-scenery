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
uniform float heat;
uniform float glaze;
uniform float focus;
uniform float motes;
uniform highp sampler2D worldTex;
uniform highp sampler2D clayTex;
uniform highp sampler2D latheTex;
uniform highp sampler2D sieveTex;
uniform highp sampler2D woodTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D flameTex;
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

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float turnTime() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }
float gradeY(float z) { return 0.117*z; }
vec3 camera() {
    float t = turnTime();
    float z = -0.041+0.79*(approach-0.5)+0.071*sin(2.0*t);
    return vec3(0.503+0.399*(travel-0.5),1.213+0.371*(altitude-0.5)+gradeY(z),z);
}

vec3 viewRay(vec2 uv) {
    float t = turnTime();
    float narrow = 1.0-smoothstep(0.69,1.41,resolution.x/resolution.y);
    vec2 lens = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.397);
    vec2 yz = turn(vec2(lens.y,1.076-0.427*narrow),-0.087+0.013*cos(2.0*t));
    vec2 xz = turn(vec2(lens.x,yz.y),0.163+0.031*sin(t)+0.022*narrow);
    return normalize(vec3(xz.x,yz.x,max(0.003,xz.y)));
}

float kilnID(float z) { return clamp(floor((z-3.481)/3.371+0.5),0.0,4.0); }
vec3 mouth(float k) {
    float z = 3.481+3.371*k;
    return vec3(-1.761,gradeY(z)+1.113,z);
}
vec3 flameTint() { return vec3(1.0,0.211,0.017); }
float glow(float k) {
    float t = turnTime();
    float f = 0.131*sin(t*8.0+k*2.71)+0.071*cos(t*13.0-k*1.71)+0.037*sin(t*19.0+k*9.17);
    return (0.51+1.19*heat+f)*(0.701+0.19*cos(3.511*k)+0.121*bell(k*9.1));
}

vec4 clayAt(vec2 p) {
    vec2 q = abs(fract(p/9.0)*2.0-vec2(1.0))*958.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(clayTex,i,0),texelFetch(clayTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(clayTex,i+ivec2(0,1),0),texelFetch(clayTex,i+ivec2(1,1),0),f.x),f.y);
}
vec4 flameAt(vec2 p) {
    vec2 q = clamp(p*252.0+vec2(255.5,0.5),vec2(0.0),vec2(510.999,494.999));
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(flameTex,i,0),texelFetch(flameTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(flameTex,i+ivec2(0,1),0),texelFetch(flameTex,i+ivec2(1,1),0),f.x),f.y);
}
float sideOf(float x) { return 2.0*step(0.0,x)-1.0; }
float reciprocal(float x) { return sideOf(x)/max(0.00000001,abs(x)); }
vec3 inverseRay(vec3 d) {
    return (2.0*step(vec3(0.0),d)-vec3(1.0))/max(abs(d),vec3(0.00000001));
}
float fireSpread(float z, float k) {
    float offset = z-mouth(k).z;
    if (k==0.0 && offset<0.0) { return 1.0; }
    if (k==4.0 && offset>0.0) { return 1.0; }
    return 1.0-smoothstep(1.171,1.6855,abs(offset));
}
vec3 flameLight(vec3 p, vec3 n, vec3 ray, vec3 albedo, float wet) {
    float k = kilnID(p.z);
    vec3 source = mouth(k);
    vec3 delta = source-p;
    float dist = dot(delta,delta);
    vec3 lightDir = delta*inversesqrt(max(dist,0.00001));
    vec3 r = reflect(ray,n);
    float align = sat(dot(lightDir,r));
    float spread = fireSpread(p.z,k);
    float power = glow(k)*0.917*spread/(0.79+dist);
    vec3 sky = vec3(0.481,0.521,0.617)*(0.31+0.61*sat(0.47+0.53*n.y));
    float ambient = 0.871+0.219*smoothstep(0.13,1.71,1.591-p.x);
    vec3 c = albedo*sky*ambient;
    c += flameTint()*power*(albedo*(0.431+1.31*sat(dot(n,lightDir)))+vec3(wet*pow(align,17.0)*1.71));
    c += vec3(0.211,0.237,0.279)*ambient*wet*pow(sat(dot(r,normalize(vec3(0.041,0.491,1.0)))),11.71);
    return c;
}

vec3 expose(vec3 c) {
    vec3 light = max(c,vec3(0.0));
    float peak = max(light.r,max(light.g,light.b));
    float y = dot(light,vec3(0.24,0.68,0.08));
    float hot = smoothstep(1.2,6.0,y);
    vec3 x = mix(light,vec3(y),0.26*hot);
    vec3 film = x*(x+vec3(0.046))/(x*(x+vec3(0.25))+vec3(0.32));
    vec3 colorGain = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    vec3 outputRGB = sqrt(mix(film,colorGain,0.22-0.17*hot));
    // Leave room for the bloom and vibrance passes above the hot coals.
    float peakOutput = max(outputRGB.x,max(outputRGB.y,outputRGB.z));
    float shoulder = max(0.0,peakOutput-0.77);
    return outputRGB*((0.77+shoulder/(1.0+3.1*shoulder))/max(0.77,peakOutput));
}

// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 7; k++) {
        float z = float(k)*2.45+1.5;
        float dist = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        float span = 0.56+0.04*z;
        vec2 flow = (p-(vec2(1.3*sin(t+z),0.56*cos(t*2.0+z))))/span+vec2(z*17.0);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id,hashCell(cell+vec2(3.0,27.0)));
        vec2 delta = fract(flow)-vec2(0.5)-(shift-vec2(0.5))*0.65;
        delta += vec2(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        float blur = 0.0024*abs(dist-6.0*focus-1.2);
        float rad = (0.0027+0.004*id+blur+dist*0.00074)/span;
        float r = dot(delta,delta)/sq(rad);
        float shine = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        float mask = 1.0-smoothstep(0.069,0.096,length(delta));
        light += mask*vec3(3.71,0.729,0.049)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*motes;
}

vec3 shadeGlazedJar(vec3 eye, vec3 ray, float depth, vec3 localP, vec3 normal, vec4 key, int id, float inside) {
    vec3 p = eye + depth * ray;
    float u = localP.y / key.x;
    vec2 ring = localP.xz * inversesqrt(max(0.00000001, dot(localP.xz, localP.xz)));
    vec4 m = clayAt(localP.xy + vec2(localP.z, float(id)));
    vec4 s = clayAt((localP.xy + localP.zy * vec2(0.531, -0.631)) * 3.39);
    float angle = atan(ring.y,sideOf(ring.x)*max(abs(ring.x),0.00001));
    float band = 40.0*(0.5+angle*0.159154943);
    float drip = 0.0;
    float bead = 0.0;
    float runEdge = 0.0;
    for (int i = 0; i<3; i++) {
        float k = floor(band)+float(i)-1.0;
        float slot = k-40.0*floor(k/40.0);
        float reach = hashCell(vec2(slot,float(id)+91.0));
        float bulge = hashCell(vec2(slot,float(id)+123.0));
        float tube = band-k-0.193-0.61*bulge+0.21*(m.y-0.51)+0.081*(s.x-0.5);
        float deep = max(0.0,0.87-u-0.761*reach*reach-0.091*bulge);
        float r = length(vec2(tube,deep*17.31));
        float width = 0.117+0.291*bulge+0.217*sat((u-0.671)*5.1);
        float delta = r-width;
        float amount = 1.0-smoothstep(-0.09,0.071,delta);
        drip = max(drip,amount);
        float drop = bell(11.71*delta);
        bead = max(bead,drop);
        runEdge += tube*drop;
    }
    drip = max(drip,smoothstep(0.74,0.91,u+0.11*m.x));
    bead *= 1.0-smoothstep(0.71,0.91,u);
    float ridge = sin(localP.y * 112.0 + 1.31 * m.x + key.z);
    float thrownLine = 0.021;
    if (id==1) { thrownLine = 0.131; }
    vec3 tangent = vec3(-ring.y, 0.0, ring.x);
    vec3 n = normalize(normal + vec3(0.0, thrownLine * ridge + 0.083 * bead, 0.0) + tangent * (0.19 * (m.x - 0.5) + 0.31 * runEdge) + 0.137 * (s.xyz - vec3(0.5)));

    // Deep stoneware & jewel-like vitreous Oribe-celadon, olive-ash & rust-tenmoku glazes.
    vec3 clayColor = mix(vec3(0.30, 0.12, 0.055), vec3(0.56, 0.36, 0.18), key.z);
    vec3 overGlaze = vec3(0.52, 0.44, 0.26);
    if (id == 6) { clayColor = vec3(0.085, 0.072, 0.060); overGlaze = vec3(0.28, 0.24, 0.18); }
    if (id == 0) { clayColor = vec3(0.271, 0.039, 0.019); overGlaze = vec3(0.62, 0.42, 0.20); }
    if (id == 1) { clayColor = vec3(0.11, 0.18, 0.065); overGlaze = vec3(0.36, 0.42, 0.22); }
    if (id == 2) { clayColor = vec3(0.011, 0.171, 0.129); overGlaze = vec3(0.39, 0.61, 0.449); }
    if (key.y == 1.0) { clayColor = vec3(0.48, 0.58, 0.44); overGlaze = vec3(0.64, 0.68, 0.56); }
    vec3 albedo = mix(clayColor, mix(clayColor * 0.55, overGlaze, 0.619), drip * glaze);
    albedo = mix(albedo, overGlaze * 1.18, bead * glaze * 0.073);
    albedo *= (0.78 + 0.95 * m.x) * (1.0 - 0.38 * m.w);

    vec3 c = flameLight(p, n, ray, albedo, 0.0);
    float layer = smoothstep(0.311,0.671,0.719*m.y+0.33*s.x);
    c *= 0.341+0.739*layer;
    vec3 r = reflect(ray, n);
    float fresnel = 0.319 + 0.681 * pow(sat(1.0 + dot(ray, n)), 4.4);
    float smoothness = 0.28 + 0.72 * glaze;
    c += vec3(0.117, 0.093, 0.053) * bead * smoothness * (0.28 + 0.72 * s.y) * sat(0.55 + n.y);

    vec3 sky = vec3(0.47, 0.57, 0.73) * smoothstep(0.26, 0.36, r.y) * smoothstep(-0.73, -0.30, r.z);
    sky += vec3(2.11, 2.51, 2.97) * bell((r.y - 0.55) * 65.0) * smoothstep(-0.59, 0.21, r.z);
    sky += vec3(0.113, 0.151, 0.173) * smoothstep(0.13, 0.71, -r.z) * smoothstep(-0.31, -0.14, r.y);
    sky *= (0.55 + 0.45 * smoothstep(0.27, 0.39, fract(4.71 * r.z + 1.93 * r.x))) * (0.35 + 1.15 * m.y);
    vec3 lamp = mouth(0.0) - p;
    vec3 dir = normalize(lamp);
    float dotL = sat(dot(r, dir));
    float high = pow(dotL, 128.0) * smoothstep(-0.27, 0.16, r.y + 0.19 * s.y);
    vec3 reflection = vec3(1.12, 0.32, 0.032) * glow(0.0) * (38.0 * high + 2.4 * pow(dotL, 8.0));
    reflection *= (0.74 + 0.58 * sin(turnTime() * 4.0 + r.y * 19.71 + 7.37 * s.x)) * (0.54 + 0.84 * s.y);
    if (r.x< -0.19) {
        float flight = (-2.511-p.x)/r.x;
        vec3 land = p+r*flight-mouth(0.0);
        vec4 kiln = flameAt(vec2(0.79*land.z,land.y+0.917));
        float slit = smoothstep(-0.93,-0.719,land.y);
        reflection += vec3(17.71,4.31,0.231)*(kiln.y+0.61*kiln.z)*slit;
    }
    vec4 field = clayAt(vec2(localP.x-0.731*localP.z,localP.y)*1.391);
    float kilnEdge = smoothstep(0.71,0.971,dotL);
    float run = smoothstep(0.39,0.63,0.411*m.x+0.31*s.y+0.43*field.y);
    float filament = bell((r.y-dir.y-0.061*s.y)*17.3);
    float windowBand = smoothstep(0.117,0.391,r.y)*(1.0-smoothstep(0.51,0.737,r.y));
    float rimLight = bell((r.y-0.59-0.371*r.x)*39.31);
    sky += vec3(0.89,1.031,1.21)*rimLight*step(0.0,r.y);
    sky *= 0.41+1.43*layer;
    float spall = sq(smoothstep(0.39,0.81,0.631*field.w+0.41*field.y+0.111*s.z));
    sky += vec3(2.11,2.19,2.31)*spall*(windowBand+0.13);
    reflection += vec3(1.71,0.31,0.037)*glow(0.0)*kilnEdge*(0.39+0.79*filament);
    reflection *= 0.27+1.71*sq(field.x)+3.711*spall;
    float occlusion = (0.44 + 0.56 * smoothstep(0.0, 0.28, u)) * (1.0 - 0.90 * inside);
    if (key.y == 1.0) { c += clayColor * 0.14; sky *= 0.24; }
    c += (sky + reflection) * fresnel * smoothness * (0.71 + 0.29 * drip + 0.19 * bead);
    vec4 fleck = clayAt(3.19*vec2(localP.y,localP.x-0.531*localP.z));
    float sampleR = pow(sat(0.67*s.z+0.231*fleck.x+0.17*fleck.y),6.0);
    float windowLight = smoothstep(-0.131,0.71,r.y+0.291*fleck.x);
    float bandLight = smoothstep(0.0,0.91,n.y)*0.69+smoothstep(0.59,0.89,u)*0.31;
    vec3 enamel = mix(vec3(0.29,0.27,0.23),vec3(0.451,0.651,0.891),windowLight);
    c += enamel*sat(glaze*1.31)*(windowLight*0.29+bandLight)*sampleR;
    c *= 0.39+0.971*fleck.z;
    c += overGlaze*sq(run)*glaze*drip*sat(0.71-0.53*n.x)*sq(s.y);
    if (id==2 || id==0) {
        vec4 runs = clayAt(vec2(2.19*localP.x-1.71*localP.z+0.031*s.x,localP.y*0.217));
        float glazeDepth = (0.231+1.171*sq(runs.y))*drip*glaze;
        c *= 1.0-0.57*glazeDepth;
        c += overGlaze*glazeDepth*(0.17+0.611*sq(runs.x))*(0.431+1.19*field.y);
    }
    c += albedo*(0.047+0.091*s.y)*sat(0.57-0.49*n.x+0.47*n.y);
    float highlight = sq(sat(dot(normalize(vec3(-0.329,0.771,0.719)),r)));
    c += vec3(2.1,2.3,2.71)*pow(highlight,31.0)*glaze;
    float sparkle = smoothstep(0.811,0.957,0.63*fleck.z+0.47*s.z);
    c += vec3(1.51,0.77,0.231)*sparkle*kilnEdge*sq(sat(dotL));
    c += vec3(0.81,0.93,1.091)*sparkle*sq(windowLight);
    return c * occlusion;
}

// Analytic truncated cones joined by a continuous normal profile.
vec4 thrown(vec3 eye, vec3 ray, vec4 hit) {
    vec2 uv = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 tile = clamp(ivec2((uv+vec2(1.0))*vec2(64.0,46.0)),ivec2(0),ivec2(127,91));
    vec4 words = texelFetch(sieveTex,tile,0);
    float depth = hit.w;
    int id = -1;
    vec3 normal = vec3(0.0);
    vec3 localP = vec3(0.0);
    vec4 key = vec4(0.0);
    float inside = 0.0;
    for (int lane = 0; lane<4; lane++) {
        uint bits = uint(words[lane]);
        for (int j = 0; j<20; j++) {
            if (bits==0u) { break; }
            int k = 20*lane+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
            bits = bits & (bits-1u);
            vec4 pos = texelFetch(latheTex,ivec2(0,k),0);
            vec4 param = texelFetch(latheTex,ivec2(1,k),0);
            vec3 o = eye-pos.xyz;
            if (o.z+depth*ray.z< -1.11*pos.w) { continue; }
            float inv = 1.0/max(0.000001,dot(ray.xz,ray.xz));
            float closest = -dot(o.xz,ray.xz)*inv;
            vec2 center = o.xz+closest*ray.xz;
            float disc = sq(pos.w*1.07)-dot(center,center);
            if (disc<0.0) { continue; }
            float y = o.y+closest*ray.y;
            float dy = abs(ray.y)*sqrt(disc*inv);
            if (y+dy<0.0 || y-dy>param.x*1.01) { continue; }
            vec4 a = texelFetch(latheTex,ivec2(2,k),0);
            for (int i = 0; i<18; i++) {
                vec4 b = texelFetch(latheTex,ivec2(i+3,k),0);
                if (y+dy>=min(a.y,b.y) && y-dy<=max(a.y,b.y)) {
                    float dr = b.x-a.x;
                    float stepY = b.y-a.y;
                    float radius = a.x*stepY+dr*(y-a.y);
                    float speed = dr*ray.y;
                    float A = sq(stepY)/inv-speed*speed;
                    float B = -radius*speed;
                    float C = dot(center,center)*sq(stepY)-radius*radius;
                    float H = B*B-A*C;
                    if (H>0.0 && abs(A)>0.000000000001) {
                        float root = sqrt(H);
                        for (int s = 0; s<2; s++) {
                            float d = closest+(-B+root*(2.0*float(s)-1.0))/A;
                            float u = (o.y+ray.y*d-a.y)/stepY;
                            if (d<depth && d>0.0 && u>=0.0 && u<=1.0) {
                                depth = d;
                                localP = o+ray*d;
                                vec2 radial = normalize(localP.xz);
                                vec2 n = normalize(mix(a.zw,b.zw,u));
                                normal = vec3(n.x*radial.x,n.y,n.x*radial.y);
                                key = param;
                                id = k;
                                inside = step(14.5,float(i));
                            }
                        }
                    }
                }
                a = b;
            }
            if (ray.y< -0.00001) {
                float floorT = (param.x*0.21-o.y)/ray.y;
                if (floorT>0.0 && floorT<depth && length(o.xz+floorT*ray.xz)<a.x) {
                    id = k;
                    depth = floorT;
                    localP = o+ray*depth;
                    key = param;
                    inside = 1.0;
                    normal = vec3(0.0,1.0,0.0);
                }
            }
        }
    }
    if (id<0) { return hit; }
    vec3 c = shadeGlazedJar(eye,ray,depth,localP,normal,key,id,inside);
    return vec4(c,depth);
}

vec4 canopy(vec3 ray, vec4 bg) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 cell = clamp(ivec2(floor((q+vec2(1.0))*vec2(28.0,23.0))),ivec2(0),ivec2(55,45));
    float nearest = bg.a;
    vec3 normal = vec3(0.0,1.0,0.0);
    vec3 point = vec3(0.0);
    vec3 tangent = vec3(0.0);
    float seed = 0.0;
    float radial = 0.0;
    int kind = -1;
    for (int i = 0; i < 12; i++) {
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
                float tip = b.w;

                vec3 axis = b.xyz-a.xyz;
                bool leaf = (i>=3 && i<11 && k>=2 && (k-2)%13!=0) || (i==11);
                if (leaf) {
                    vec3 mid = a.xyz+0.47*axis;
                    float advance = dot(ray,mid);
                    float sta = dot(axis,axis);
                    vec3 offset = mid-ray*advance;
                    if (dot(offset,offset)>0.32*sta || advance>nearest+0.63 || advance<0.13) { continue; }
                    float key = hashCell(vec2(float(i),float(k)));
                    vec3 up = vec3(0.57*(key-0.5),1.0,0.69*(key-0.37));
                    if (i==11) { up = vec3(0.0,1.0,0.0); }
                    vec3 width = normalize(cross(axis,up))*sqrt(sta);
                    vec3 n = normalize(cross(width,axis));
                    float speed = dot(n,ray);
                    if (abs(speed)<0.0001) { continue; }
                    float hit = dot(n,a.xyz)/speed;
                    if (hit<0.1 || hit>=nearest) { continue; }
                    vec3 q = ray*hit-a.xyz;
                    float u = dot(axis,q)/sta;
                    float v = abs(dot(width,q))/sta;
                    if (u<0.0 || u>1.0 || v>0.423) { continue; }
                    // Lobes around a shared petiole, veins follow the lobe axes.
                    vec2 d = vec2(u-0.347,v);
                    float spine = min(u-0.347,0.991-u)-2.37*v;
                    vec2 l = vec2(0.791*d.x+0.611*d.y,0.791*d.y-0.611*d.x);
                    vec2 m = vec2(0.211*d.x+0.977*d.y,0.211*d.y-0.977*d.x);
                    vec2 btm = vec2(-0.591*d.x+0.807*d.y,-0.591*d.y-0.807*d.x);
                    float wing = min(l.x,0.519-l.x)-2.471*abs(l.y);
                    float low = min(m.x,0.417-m.x)-2.117*abs(m.y);
                    float spur = min(btm.x,0.291-btm.x)-1.97*abs(btm.y);
                    float edge = max(max(spine,wing),max(low,spur));
                    edge = max(edge,0.077-0.59*length(d));
                    if (edge<0.0 && (u>0.35 || v>0.011)) { continue; }
                    nearest = hit;
                    radial = edge;
                    point = camera()+ray*hit;
                    normal = n;
                    seed = key;
                    kind = 4;
                    continue;
                }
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

                        vec3 p = camera()+ray*hit;
                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = p;
                        tangent = normalize(axis);
                        seed = hashCell(vec2(float(i),float(k)));
                        radial = length(c-ray*d)/w;
                        kind = 0;
                        if (i==0 && k<24) { kind = 1; }
                        if (i==0 && k>=24) { kind = 2; }
                        if (i==2) { kind = 3; }
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }

    vec4 s = clayAt(point.xy*2.01+point.zx);
    vec3 base = vec3(0.071,0.031,0.019);
    if (kind==1) {
        vec3 n = normalize(normal+0.043*(s.xyz-vec3(0.5)));
        vec3 r = reflect(ray,n);
        vec3 c = flameLight(point,n,ray,vec3(0.117,0.139,0.051),0.39);
        c += vec3(0.391,0.471,0.631)*smoothstep(0.291,0.511,r.y)*smoothstep(-0.57,-0.279,r.z);
        c += vec3(1.71,1.39,1.31)*pow(sat(dot(r,normalize(vec3(-0.67,0.87,0.43)))),93.0);
        c += flameTint()*3.71*glow(0.0)*pow(sat(dot(r,normalize(mouth(0.0)-point))),79.0);
        float grazing = pow(sat(1.0+dot(ray,n)),2.31);
        c += vec3(0.27,0.311,0.339)*grazing*s.z;
        c += vec3(0.91,0.39,0.13)*sq(sat(r.y))*sq(s.y)*s.w;
        return vec4(c*(0.231+0.731*s.x+0.61*s.z),nearest);
    }
    if (kind==2) {
        vec4 splits = clayAt(point.zy*3.711);
        float cut = smoothstep(0.0,0.97,abs(dot(tangent,normal)));
        base = vec3(0.339,0.157,0.073)*(0.191+1.117*sq(splits.z)+0.411*s.y);
        base += vec3(0.391,0.291,0.159)*splits.w*cut;
        float tip = smoothstep(0.291,0.571,dot(tangent,normal));
        base += vec3(0.49,0.339,0.211)*tip*(0.89+0.19*sin(radial*51.3+7.11*s.x));
    }
    if (kind==3) { base = vec3(0.197,0.159,0.133);
        float mist = 1.0-exp(-0.0131*max(nearest-7.137,0.0));
        return vec4(mix(base*(0.19+0.79*s.x+2.31*sq(s.z)*sat(normal.y+0.31)),vec3(0.591,0.661,0.731),mist),nearest);
     }
    if (kind==4) {
        vec3 leaf = mix(vec3(0.171,0.009,0.003),vec3(2.119,0.199,0.011),seed*seed);
        vec4 veins = clayAt(point.xz*6.391+point.yy);
        float flame = smoothstep(0.1,0.91,radial*4.11+0.397*veins.y);
        leaf *= 0.391+0.79*veins.x+0.291*flame;
        if (point.y<2.73) {
            leaf *= 0.41+0.717*veins.z;
            leaf += vec3(0.271,0.171,0.091)*veins.w*sq(s.y);
        }
        return vec4(leaf*(0.153+0.471*s.y+0.271*normal.y+0.17*s.z+0.371*radial),nearest);
    }
    vec3 wood = flameLight(point,normal,ray,base,0.039)*(0.211+0.731*s.y+0.331*s.z);
    wood += vec3(0.271,0.221,0.131)*sq(s.x)*sq(sat(normal.y+0.311));
    return vec4(wood,nearest);
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    float coc = min(1.391,abs(sampleColor.w-0.871-6.91*focus)*0.163);
    if (coc>0.311) {
        ivec2 span = ivec2(textureSize(worldTex,0));
        ivec2 lim = span-ivec2(1);
        vec3 detail = vec3(0.0);
        for (int i = 0; i<4; i++) {
            float a = 1.57079633*float(i)+0.291;
            vec2 dir = vec2(cos(a),sin(a));
            ivec2 loc = clamp(ivec2(floor(vec2(pixel)+vec2(0.5)+dir*coc)),ivec2(0),lim);
            detail += texelFetch(worldTex,loc,0).rgb;
        }
        sampleColor = vec4(mix(sampleColor.rgb,0.25*detail,0.471*smoothstep(0.311,1.459,coc)),sampleColor.w);
    }
    sampleColor = thrown(camera(),viewRay(uv),sampleColor);
    sampleColor = canopy(viewRay(uv),sampleColor);
    vec3 radiance = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

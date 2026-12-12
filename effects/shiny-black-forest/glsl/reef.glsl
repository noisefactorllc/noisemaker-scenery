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
uniform float bloom;
uniform float fracture;
uniform float fissure;
uniform float power;
uniform float current;
uniform float spores;
uniform float focus;
uniform float hue;
uniform float gloss;
uniform float halo;
uniform float trailIntensity;
uniform highp sampler2D shapeTex;
uniform highp sampler2D bedTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D orbitTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

vec2 spin(vec2 p, float a) {
    return vec2(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

vec3 spectrum(float t) {
    float a = 6.2831853*(t+hue-0.5);
    float blue = 0.5+0.5*cos(a);
    float rose = pow(max(0.0,sin(a)),5.0);
    return mix(vec3(0.32,0.018,1.0),vec3(0.005,0.83,1.0),blue*blue)+rose*vec3(0.93,0.008,0.07);
}

vec3 camera(float phase) {
    return vec3(44.0*(travel-0.5),2.1+4.8*altitude,8.0*(approach-0.5));
}

vec3 sight(vec2 uv, float phase) {
    return normalize(vec3(uv.x+0.105*sin(phase),uv.y+0.062-0.11*altitude,1.08));
}
// The eddies control where sparks appear. Only their centres move with the
// current. Measure the light in an orthonormal plane so every head stays round.
vec4 streamField(vec2 p, float k, float period, float phase) {
    float offsetX = 9.3*k+2.0*sin(phase+1.8*k)+2.5*current;
    float offsetY = 4.2+1.9*sin(k*2.7+phase);
    vec2 eddy = vec2(period*(fract((p.x-offsetX)/period+0.5)-0.5),p.y-offsetY);
    float twist = 1.0-smoothstep(0.0,0.46*period,length(eddy));
    float turn = (2.8+2.1*current+1.1*sin(phase+2.0*k))*cos(3.14*k);
    vec2 q = p+spin(eddy,turn*twist*twist)-eddy;
    float u = 6.28318530718*(q.x-1.7*current)/period-phase+2.4*k;
    float path = q.y-4.1-1.8*sin(u)-0.76*sin(2.0*u+0.9*k+phase)-1.35*cos(2.9*k);
    float filament = path+0.16*sin(6.0*u+phase)+0.08*sin(11.0*u-phase);
    return vec4(exp(-1.9*path*path),exp(-49.0*filament*filament),
                0.19*k+0.23*sin(u)+0.13*cos(phase+k)+0.08*path,u);
}

float flowAngle(float k, float phase) {
    return 0.26*sin(phase+1.9*k)+0.11*sin(2.0*phase+k);
}

vec2 transport(float k, float phase) {
    return vec2(phase*10.18591635788,3.1*sin(2.0*phase+k)+1.6*cos(phase+2.7*k));
}


// A row can slide past its neighbours. Its constant offset breaks vertical
// alignment even at the turning points of the current.
float drift(float row, float k, float phase) {
    float r = hashCell(vec2(row,113.0+k));
    return 17.0*r+1.55*sin(2.0*phase+6.2831853*r);
}

vec2 orbitAt(vec2 id, float age) {
    float sampleTime = age*62.5;
    float row = id.y-128.0*floor(id.y/128.0);
    float band = floor(sampleTime);
    float bandRow = floor(band*0.5);
    ivec2 ij = ivec2(vec2(id.x+64.0*(band-2.0*bandRow),row+128.0*bandRow));
    vec4 pair = texelFetch(orbitTex,ij,0);
    return mix(pair.xy,pair.zw,fract(sampleTime));
}

vec2 sparkId(float column, float row, float k) {
    return vec2(column-64.0*floor(column/64.0),row+193.0*k);
}

vec3 plankton(vec3 color, vec3 eye, vec3 ray, float dist, float phase, float px) {
    vec3 result = color;
    if (spores <= 0.0 || ray.z <= 0.001) { return result; }
    float focal = 0.72+23.0*focus*focus;
    for (int i = 0; i < 5; i++) {
        float k = float(i);
        if (i > 0) { k = 2.0*k-1.0; }
        float z = 6.0-1.73*(k-3.0)+0.77*max(3.0-k,0.0)*max(3.0-k,0.0);
        float depth = z-eye.z;
        float t = depth/ray.z;
        if (depth < 0.22 || t >= dist) { continue; }
        vec2 p = eye.xy+t*ray.xy;
        float fade = smoothstep(0.22,0.95,depth)*smoothstep(0.0,0.44,dist-t);
        fade *= smoothstep(0.0,0.68,p.y)*(1.0-smoothstep(10.0,17.0,p.y));
        if (fade < 0.001) { continue; }
        float pitch = 0.29+0.08*sin(k*4.7);
        float period = pitch*64.0;
        vec4 mist = streamField(p,k,period,phase);
        float pulse = 0.52+0.48*sin(3.0*mist.w-phase+0.7*k);
        result += spectrum(mist.z)*(0.002*mist.x+0.012*mist.y)*pulse*spores*fade*smoothstep(1.0,6.0,depth);

        // Search the neighbouring orbits in the moving current.
        vec2 pivot = vec2(0.0,4.1);
        float angle = flowAngle(k,phase);
        vec2 shift = transport(k,phase);
        vec2 grid = spin(p-pivot,-angle)/pitch-shift;
        for (int y = 0; y < 2; y++) {
            float row = floor(grid.y)+float(y);
            float slide = drift(row,k,phase);
            for (int x = 0; x < 2; x++) {
                float column = floor(grid.x-slide)+float(x);
                vec2 id = sparkId(column,row,k);
                float seed = hashCell(id);
                if (seed > spores*1.085+0.055) { continue; }
                vec2 center = vec2(column+slide,row)+orbitAt(id,0.0);
                vec2 head = center+shift;
                vec2 delta = grid-center;
                float rr = dot(delta,delta);
                if (rr > 0.105) { continue; }
                vec4 field = streamField(pivot+pitch*spin(head,angle),k,period,phase);
                float density = spores*(0.045+0.65*field.x+0.39*field.y);
                float visibility = fade*smoothstep(-0.055,0.055,density-seed);
                if (visibility < 0.001) { continue; }

                // Circular Gaussian core and a softer concentric halo. Defocus spreads
                // the same light over a larger disc, with a pixel footprint for distant sparks.
                float a = hashCell(id+vec2(7.0,39.0));
                float b = hashCell(id+vec2(61.0,11.0));
                float c = hashCell(id+vec2(19.0,83.0));
                float beat = 3.0*phase+6.28318530718*a+1.6*k;
                float size = 0.012+0.014*c+0.023*pow(c,9.0);
                float blur = min(0.052,0.040*abs(1.0-depth/focal));
                float aa = min(0.055,0.82*px*depth/pitch);
                float width2 = size*size+blur*blur+aa*aa;
                float radius2 = rr/width2;
                float core = exp(-1.65*radius2);
                float haloLight = exp(-0.24*radius2)*(1.0-smoothstep(0.035,0.095,rr));

                float flicker = 0.5+0.5*cos(beat+2.0*sin(field.w));
                vec3 pigment = spectrum(field.z+0.24*(b-0.5));
                float energy = visibility*size*size/width2*(3.2+7.0*flicker*flicker);
                vec3 spark = (pigment+vec3(0.76))*core+pigment*0.21*haloLight;
                result = result*(1.0-0.52*visibility*core)+spark*energy;
            }
        }
    }
    return result;
}
// A black crystal is the intersection of four pairs of diagonal planes.
// Defer the optical work until the nearest facet is known.
struct Hit {
    float t;
    int index;
};

vec4 diagonals(vec3 p) {
    return vec4(p.x+p.y,p.x-p.y,-p.x+p.y,-p.x-p.y)+vec4(p.z);
}

Hit crystal(Hit best, vec3 eye, vec3 ray, int index) {
    vec4 sphere = texelFetch(shapeTex,ivec2(0,index),0);
    vec3 delta = eye-sphere.xyz;
    float along = clamp(-dot(delta,ray),0.0,best.t);
    vec3 gap = delta+ray*along;
    if (dot(gap,gap)>sphere.w) { return best; }
    vec4 U = texelFetch(shapeTex,ivec2(1,index),0);
    vec4 V = texelFetch(shapeTex,ivec2(2,index),0);
    vec4 W = texelFetch(shapeTex,ivec2(3,index),0);
    vec3 o = vec3(dot(delta,U.xyz),dot(delta,V.xyz),dot(delta,W.xyz));
    vec3 d = vec3(dot(ray,U.xyz),dot(ray,V.xyz),dot(ray,W.xyz));
    vec4 a = diagonals(o);
    vec4 b = diagonals(d);
    vec4 ib = vec4(1.0)/(b+vec4(0.00000001));
    vec4 nearT = (-sign(b)-a)*ib;
    vec4 farT = (sign(b)-a)*ib;
    float t = max(max(nearT.x,nearT.y),max(nearT.z,nearT.w));
    if (t<0.001 || t>=best.t || t>min(min(farT.x,farT.y),min(farT.z,farT.w))) { return best; }
    return Hit(t,index);
}

bool intersectsBranch(vec3 eye, vec3 inv, float limit, int row) {
    vec3 a = (texelFetch(boundsTex,ivec2(0,row),0).xyz-eye)*inv;
    vec3 b = (texelFetch(boundsTex,ivec2(1,row),0).xyz-eye)*inv;
    vec3 lo = min(a,b);
    vec3 hi = max(a,b);
    return max(0.0,max(lo.x,max(lo.y,lo.z))) <= min(limit,min(hi.x,min(hi.y,hi.z)));
}

Hit garden(vec3 eye, vec3 ray, float limit) {
    Hit best = Hit(limit,-1);
    vec3 inv = vec3(1.0)/(ray+vec3(0.00000001));
    for (int i = 0; i < 5; i++) {
        if (!intersectsBranch(eye,inv,best.t,172+i)) { continue; }
        for (int j = 0; j < 30; j++) {
            int row = i*30+j;
            if (!intersectsBranch(eye,inv,best.t,row)) { continue; }
            for (int m = 0; m < 8; m++) { best = crystal(best,eye,ray,row*8+m); }
        }
    }
    for (int group = 0; group < 6; group++) {
        if (!intersectsBranch(eye,inv,best.t,177+group)) { continue; }
        int last = min(group*4+4,22);
        for (int i = group*4; i < last; i++) {
            if (!intersectsBranch(eye,inv,best.t,150+i)) { continue; }
            for (int j = 0; j < 13; j++) { best = crystal(best,eye,ray,1200+i*13+j); }
        }
    }
    return best;
}

// Convolve each strip with the reflected pixel cone. A polished bevel
// can turn through an entire light source inside a single pixel.
float stripLight(float distanceToStrip, float width, float spread) {
    float filtered = width+spread;
    return exp(-abs(distanceToStrip)/filtered)*width/filtered;
}

vec3 studio(vec3 r, float phase, float spread) {
    float az = r.x+0.43*r.z+0.28*sin(phase);
    float band = r.y+0.21*r.x-0.16*r.z;
    float soft = exp(-9.0*abs(band-0.54));
    float strip = stripLight(band-0.54,0.00465,spread)+0.62*stripLight(band-0.59,0.00313,spread);
    float blade = stripLight(az+0.21,0.0082,spread)*smoothstep(-0.3,0.5,r.y);
    return vec3(0.61,0.76,1.0)*(0.047*soft+4.6*strip+5.8*blade)
        +spectrum(0.36+0.19*r.x)*(0.11*stripLight(r.y+0.32,0.0256,spread)+2.1*stripLight(az-0.53,0.00658,spread));
}

// Project the reflected ray onto the moving fracture field. The same
// height and radiance atlas lights the floor, its mist and its reflection.
vec3 reflectedBed(vec3 p, vec3 r, vec2 origin, float phase) {
    if (r.y >= -0.015 || p.y < 0.0) { return vec3(0.0); }
    float t = -p.y/r.y;
    vec2 position = p.xz+t*r.xz;
    vec2 xy = (position-origin)*12.0+vec2(255.5,-0.5);
    float border = max(abs(xy.x-255.5),abs(xy.y-255.5));
    if (border >= 254.0) { return vec3(0.0); }
    ivec2 i = ivec2(floor(xy));
    vec2 f = fract(xy);
    float a = mix(texelFetch(bedTex,i,0).g,texelFetch(bedTex,i+ivec2(1,0),0).g,f.x);
    float b = mix(texelFetch(bedTex,i+ivec2(0,1),0).g,texelFetch(bedTex,i+ivec2(1,1),0).g,f.x);
    float light = mix(a,b,f.y);
    float fade = (1.0-smoothstep(211.0,254.0,border))*smoothstep(0.015,0.21,-r.y);
    vec3 tint = spectrum(0.48+0.29*sin(position.x*0.21+phase));
    return tint*power*fade*(0.14+0.92*fissure)*light*(0.32+2.1*light);
}

// Follow the refracted ray to its first exit plane in the same octahedron.
// Its optical thickness sets absorption. The back facet returns a second,
// colour-separated image of the light strips when it reaches the critical angle.
vec3 glass(Hit hit, vec3 ray, vec3 p, float phase, float footprint) {
    vec3 delta = p-texelFetch(shapeTex,ivec2(0,hit.index),0).xyz;
    vec4 U = texelFetch(shapeTex,ivec2(1,hit.index),0);
    vec4 V = texelFetch(shapeTex,ivec2(2,hit.index),0);
    vec4 W = texelFetch(shapeTex,ivec2(3,hit.index),0);
    vec3 q = vec3(dot(delta,U.xyz),dot(delta,V.xyz),dot(delta,W.xyz));
    vec3 f = abs(q)*vec3(W.w,V.w,W.w*0.71);
    float bevel = max(0.026*W.w,0.48*footprint);
    vec3 facets = sign(q)*smoothstep(vec3(0.0),vec3(bevel),f);
    vec3 n = normalize(U.xyz*facets.x+V.xyz*facets.y+W.xyz*facets.z);
    float cosine = clamp(-dot(ray,n),0.0,1.0);
    float fresnel = 0.048+0.952*pow(1.0-cosine,5.0);
    float edge = min(f.x,min(f.y,f.z))*max(0.16,cosine);
    float width = max(0.005,footprint*0.57);
    float line = exp(-edge/width)*min(1.0,0.016/width);
    vec3 tint = spectrum(0.35+0.31*sin(p.x*0.22+phase)+0.15*U.w);
    float pulse = 0.5+0.5*cos(phase*2.0-p.y*0.91+U.w*6.28);
    vec3 r = normalize(reflect(ray,n)+0.046*vec3(3.1*sin(0.31*p.x),p.y-4.0,sin(p.z)));
    vec2 origin = floor(camera(phase).xz*12.0)/12.0;
    float facetDistance = min(f.x,min(f.y,f.z));
    float shoulder = 1.0-smoothstep(0.0,bevel+footprint,facetDistance);
    float spread = 0.105*shoulder*footprint/bevel+0.015*min(1.0,footprint/W.w);
    vec3 environment = studio(r,phase,spread)+reflectedBed(p,r,origin,phase);
    vec3 col = vec3(0.001,0.001,0.003)+environment*(0.22+gloss*(0.72+2.1*fresnel));
    col += tint*(0.062*fresnel+power*(0.164+3.09*pulse*pulse)*line);
    float lobe = 1.0+145.0*spread*spread;
    col += vec3(0.37,0.72,1.0)*pow(max(0.0,dot(r,normalize(vec3(-0.3,0.72,-0.6)))),145.0/lobe)*6.0*gloss/lobe;

    vec3 inside = refract(ray,n,0.641);
    vec3 d = vec3(dot(inside,U.xyz),dot(inside,V.xyz),dot(inside,W.xyz));
    vec4 planes = diagonals(d);
    vec4 exitT = (vec4(1.0)-diagonals(q)*sign(planes))/max(abs(planes),vec4(0.000001));
    float lengthInGlass = max(0.0,min(min(exitT.x,exitT.y),min(exitT.z,exitT.w)));
    vec3 exitPoint = q+lengthInGlass*d;
    vec3 back = normalize(U.xyz*sign(exitPoint.x)+V.xyz*sign(exitPoint.y)+W.xyz*sign(exitPoint.z));
    vec3 bounce = reflect(inside,back);
    float critical = 1.0-smoothstep(0.735,0.80,dot(inside,back));
    float distanceInRadii = lengthInGlass/max(W.w,0.001);
    vec3 throughput = exp(-(vec3(3.08)-1.68*tint)*distanceInRadii);
    float band = bounce.y+0.21*bounce.x-0.16*bounce.z-0.54;
    vec3 split = vec3(band)+vec3(-0.018,0.0,0.023)*(1.0-cosine);
    float innerLobe = 1.0+52.0*spread;
    vec3 glint = exp((-52.0/innerLobe)*abs(split))/innerLobe;
    float returnBand = bounce.x+0.43*bounce.z+0.28*sin(phase);
    glint += vec3(0.22,0.71,1.0)*stripLight(returnBand+0.21,0.0256,spread);
    float internalEdge = min(abs(exitPoint.x),min(abs(exitPoint.y),abs(exitPoint.z)));
    float innerWidth = max(0.019,width/W.w);
    float filament = exp(-internalEdge/innerWidth)*min(1.0,0.034/innerWidth);
    vec3 light = gloss*glint*(1.05+1.8*critical)+power*tint*(0.018+1.59*filament);
    vec3 continuation = mix(inside,bounce,critical);
    light += 1.56*reflectedBed(p+inside*lengthInGlass,continuation,origin,phase);
    col += (1.0-fresnel)*throughput*light;
    return col;
}

// The two nearest nuclei define a bisector. Each plate has its own tilted
// mirror normal, with a bevel and a pulsing light source below the gap.
vec4 floorCell(vec2 p, float phase) {
    vec2 q = p*0.43;
    vec2 cell = floor(q);
    float first = 100.0;
    float second = 100.0;
    vec2 a = vec2(0.0);
    vec2 b = vec2(0.0);
    float id = 0.0;
    for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
            vec2 key = cell+vec2(float(i),float(j));
            float seed = hashCell(key);
            vec2 d = key+vec2(0.5)+0.34*vec2(cos(seed*6.28+0.23*sin(phase)),sin(seed*6.28+0.23*sin(phase)))-q;
            float ds = dot(d,d);
            if (ds < first) { second = first; b = a; first = ds; a = d; id = seed; }
            else if (ds < second) { second = ds; b = d; }
        }
    }
    float edge = (second-first)/max(0.01,2.0*length(a-b));
    return vec4(normalize(b-a),edge,id);
}

float bedHeight(vec2 p, vec2 origin) {
    vec2 xy = (p-origin)*12.0+vec2(255.5,-0.5);
    ivec2 i = clamp(ivec2(floor(xy)),ivec2(0),ivec2(510));
    vec2 f = fract(xy);
    float a = texelFetch(bedTex,i,0).r;
    float b = texelFetch(bedTex,i+ivec2(1,0),0).r;
    float c = texelFetch(bedTex,i+ivec2(0,1),0).r;
    float d = texelFetch(bedTex,i+ivec2(1,1),0).r;
    float fade = 1.0-smoothstep(210.0,254.0,max(abs(xy.x-256.0),abs(xy.y-256.0)));
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y)*fade;
}

float terrain(vec3 eye, vec3 ray, float limit) {
    if (ray.y >= -0.001) { return limit; }
    vec2 origin = floor(eye.xz*12.0)/12.0;
    float t = (eye.y-0.83)/(-ray.y);
    for (int i = 0; i < 48; i++) {
        if (t >= limit) { return limit; }
        vec3 p = eye+t*ray;
        float gap = p.y-bedHeight(p.xz,origin);
        if (gap < 0.006) { return t; }
        t += max(0.012,gap*0.64);
    }
    return min(limit,-eye.y/ray.y);
}

// Integrate a shallow layer of light above the active fractures. The upper
// limit is the first surface so the light disappears behind passing shards.
vec3 underglow(vec3 eye, vec3 ray, float dist, float phase) {
    vec2 origin = floor(eye.xz*12.0)/12.0;
    float start = max(0.0,dist-4.2);
    float energy = 0.0;
    if (eye.y+dist*ray.y > 3.6 || dist > 40.0) { return vec3(0.0); }
    for (int j = 0; j < 9; j++) {
        float f = (float(j)+0.5)/9.0;
        vec3 p = eye+mix(start,dist,1.0-f*f)*ray;
        vec2 xy = (p.xz-origin)*12.0+vec2(255.5,-0.5);
        ivec2 i = clamp(ivec2(floor(xy)),ivec2(0),ivec2(510));
        vec2 q = fract(xy);
        vec2 a = mix(texelFetch(bedTex,i,0).rg,texelFetch(bedTex,i+ivec2(1,0),0).rg,q.x);
        vec2 b = mix(texelFetch(bedTex,i+ivec2(0,1),0).rg,texelFetch(bedTex,i+ivec2(1,1),0).rg,q.x);
        vec2 field = mix(a,b,q.y);
        energy += f*field.y*exp(-2.4*max(0.0,p.y-field.x))*(1.0-smoothstep(215.0,253.0,abs(xy.x-256.0)));
    }
    vec3 endPoint = eye+ray*dist;
    return spectrum(0.48+0.29*sin(endPoint.x*0.21+phase))*energy*power*0.52*(1.0-smoothstep(26.0,40.0,dist));
}

// Linear knots keep the distant slopes cut like the foreground glass.
float ridge(float x, float seed) {
    float i = floor(x);
    return mix(hashCell(vec2(i,seed)),hashCell(vec2(i+1.0,seed)),fract(x));
}

// Each range occupies a fixed world plane. Project from the moving eye
// so the nearer crest can slide across the distant citadels.
vec4 skyline(vec3 rgb, float depth, vec3 eye, vec3 ray, float phase, float px) {
    vec4 result = vec4(rgb,depth);
    if (depth < 39.0 || ray.y > 0.36) { return result; }
    for (int i = 2; i >= 0; i--) {
        float k = float(i);
        float z = 44.0+25.0*k+6.0*k*k;
        float t = (z-eye.z)/ray.z;
        if (t >= depth && depth < 159.99) { continue; }
        vec2 q = (eye.xy+t*ray.xy)/z;
        float x = q.x+2.73*k;
        float aa = px*t*ray.z/z;
        float mass = ridge(x*4.7,17.0);
        float crag = ridge(x*18.0,21.0);
        float crest = 0.027+0.019*k+0.143*mass*mass+0.046*crag+0.014*ridge(x*73.0,32.0);
        float h = q.y-crest;
        if (h > 0.16) { continue; }
        vec3 tint = spectrum(0.44+0.19*sin(4.1*x+phase)+0.12*k);
        // Broken crowns grow in families along the summit.
        float u = (x-h*(crag-0.5)*0.44)*104.0;
        float id = floor(u);
        float r = hashCell(vec2(id,73.0));
        float family = ridge(x*12.0,41.0);
        float height = (0.009+0.13*family*family*family)*(0.12+0.88*r*r);
        float v = h/height;
        float side = fract(u)-0.5;
        float blade = max((abs(side)-0.35+0.25*max(v,0.0))/104.0,h-height+0.009*abs(side));
        // Broad split obelisks interrupt the smaller needles.
        float tower = x*5.3;
        float lot = floor(tower);
        float mark = hashCell(vec2(lot,121.0));
        float axis = fract(tower)-0.5+(mark-0.5)*h*2.8;
        float rise = 0.105*smoothstep(0.46,0.96,mark);
        float split = abs(axis-0.022);
        float crown = max((abs(axis)-0.064+0.41*h)/5.3,h-rise+0.22*abs(axis+0.031));
        crown = max(crown,min((0.007-split)/5.3,h-0.36*rise));
        float edge = min(h,min(blade,crown));
        float cover = 1.0-smoothstep(-aa,aa,edge);
        float mist = exp(-19.0*max(0.0,h));
        float fold = ridge((x+0.56*h)*39.0,54.0);
        float face = smoothstep(0.44,0.48,fold+0.19*crag);
        float veil = 0.004+0.017*k+0.042*exp(-32.0*abs(q.y-0.042));
        vec3 rock = tint*(veil+0.026*face*mass+0.025*step(side,0.0)*step(0.0,h));
        if (crown < blade && h > 0.0) {
            rock = tint*(veil+0.038*step(axis,-0.028)+0.32*power*exp(-abs(axis+0.029)*190.0));
        }
        float seam = exp(-abs(h)*290.0)*smoothstep(0.51,0.81,fold);
        float beacon = exp(-abs(v-0.76)*16.0-abs(side)*6.0)*smoothstep(0.016,0.05,height);
        rock += tint*power*(0.20*seam+1.8*beacon*(0.65+0.35*sin(2.0*phase+id)));
        vec3 back = result.rgb+tint*0.095*mist*(1.0-smoothstep(0.10,0.16,h));
        float base = smoothstep(0.0,0.035,q.y);
        result = vec4(mix(result.rgb,mix(back,rock,cover),base),mix(result.a,min(t,depth),step(0.5,cover*base)));
    }
    return result;
}

// A pulse lights each receiving star, including where branches reconnect.
// Distances accumulate along branches so a fork splits the pulse in time.
vec3 starLink(vec2 p, vec2 a, vec2 b, float path, float arrival, float beat, float aa, vec3 tint, float weight) {
    vec2 ab = b-a;
    float u = clamp(dot(p-a,ab)/max(dot(ab,ab),0.000001),0.0,1.0);
    vec2 d = p-a-u*ab;
    float rr = dot(d,d);
    if (rr > 0.095) { return vec3(0.0); }
    float along = mix(path,arrival,u);
    float wave = 0.5+0.5*cos(beat-1.34*along);
    float flash = pow(wave,26.0);
    float width = max(0.009,0.56*aa);
    float wire = exp(-rr/(width*width))*0.014/width;
    return tint*weight*((0.29+0.91*flash)*wire+0.021*wave*exp(-rr*108.0));
}

vec3 starNode(vec2 d, float path, float beat, float aa, vec3 tint, float size) {
    float rr = dot(d,d);
    if (rr > 0.18) { return vec3(0.0); }
    float pulse = pow(0.5+0.5*cos(beat-1.34*path),12.0);
    float radius = 0.021*size;
    float w = radius*radius+0.38*aa*aa;
    float core = exp(-rr/w)*radius*radius/w;
    float glow = exp(-rr*100.0/(size*size));
    return (0.78+2.2*pulse)*((tint+vec3(0.75))*3.6*core+tint*0.19*glow);
}

vec3 starGraph(vec2 q, float layer, float phase, float px) {
    float span = 0.44-0.12*layer;
    float cell = floor(q.x/span+0.37*layer);
    float seed = hashCell(vec2(cell,231.0+layer));
    float r = hashCell(vec2(cell,321.0+layer));
    vec2 origin = vec2((cell+0.5-0.37*layer)*span,0.229+0.155*r);
    float scale = span*(0.066+0.051*seed);
    vec2 delta = (q-origin)/scale;
    if (dot(delta,delta) > 17.5) { return vec3(0.0); }
    float angle = 4.7*seed+2.4*r+0.14*sin(phase+cell);
    vec2 p = spin(delta,-angle);
    float aa = px/scale;
    float beat = 3.0*phase+17.0*r;
    vec3 tint = spectrum(0.12+0.39*seed+0.065*sin(phase+cell))+vec3(0.09,0.12,0.19);
    vec2 prev = vec2(-2.21,0.65*(r-0.5));
    float path = 0.0;
    vec3 light = starNode(p-prev,path,beat,aa,tint,1.1);
    for (int j = 1; j <= 5; j++) {
        float i = float(j);
        float a = hashCell(vec2(cell,411.0+13.0*layer+i));
        float b = hashCell(vec2(cell,531.0+13.0*layer+i));
        vec2 node = vec2(-2.24+0.87*i+0.37*(b-0.5),1.43*(a-0.5));
        node += 0.12*vec2(cos(phase+7.0*b),sin(phase+9.0*a));
        float lastPath = path;
        path += length(node-prev);
        // Reject whole branches before shading individual wires and stars.
        if (p.x < node.x-2.0 || p.x > node.x+2.4) { prev = node; continue; }
        if (abs(p.y) < 1.27) {
            light += starLink(p,prev,node,lastPath,path,beat,aa,tint,1.0);
            light += starNode(p-node,path,beat,aa,tint,0.78+1.18*b*b);
        }
        if (j < 5 && (j == 2 || b > 0.56)) {
            float side = 2.0*step(0.5,a)-1.0;
            vec2 leaf = node+vec2(0.91*(r-b),side*(0.54+0.83*b));
            float branch = path+length(leaf-node);
            light += starLink(p,node,leaf,path,branch,beat,aa,tint,0.78);
            light += starNode(p-leaf,branch,beat,aa,tint,0.85+0.42*a);
            if (b > 0.68) {
                light += starLink(p,prev,leaf,lastPath,branch,beat,aa,tint,0.45);
            } else {
                vec2 tip = leaf+vec2(0.48+0.45*a,side*(r-0.28));
                tip *= min(1.0,3.48/max(0.01,length(tip)));
                light += starLink(p,leaf,tip,branch,branch+length(tip-leaf),beat,aa,tint,0.71);
                light += starNode(p-tip,branch+length(tip-leaf),beat,aa,tint,0.78);
            }
        }
        prev = node;
    }
    return light*(1.0-0.48*layer)*(0.48+0.66*power);
}

vec4 scene(vec2 uv, float px) {
    float phase = 6.28318530718*fract(time);
    vec3 eye = camera(phase);
    vec3 ray = sight(uv,phase);
    Hit hit = garden(eye,ray,160.0);
    float plane = terrain(eye,ray,hit.t);
    float dist = min(plane,hit.t);
    vec2 sky = ray.xy/ray.z;
    float haze = exp(-5.8*abs(sky.y-0.027));
    float curtains = noise2(vec2(14.0*sky.x+0.63*sky.y+sin(phase),sky.y*0.6+cos(phase)));
    vec3 air = spectrum(0.48+0.26*sin(3.1*sky.x+phase))*(0.021+0.11*curtains*curtains);
    vec3 col = air*haze+vec3(0.001,0.001,0.004);
    // Place the charts beyond the last ridge. The skyline, glass and ground
    // occlude them before the foreground sparks are composited.
    if (dist >= 160.0 && sky.y > 0.045) {
        vec2 offset = eye.xy-eye.z*sky;
        col += starGraph(sky+offset/174.0,0.0,phase,px/1.08);
        col += starGraph(sky+offset/315.0,1.0,phase,px/1.08);
    }
    if (hit.t < 160.0 && hit.t <= plane) {
        col = glass(hit,ray,eye+dist*ray,phase,px*dist);
        col = mix(col,air*(0.39+haze),1.0-exp(-0.00013*dist*dist));
    } else if (plane < 160.0) {
        vec3 p = eye+plane*ray;
        vec4 tile = floorCell(p.xz,phase);
        float wave = 0.5+0.5*sin(0.82*p.x+0.41*p.z-3.0*phase+1.3*sin(p.z*0.45+phase));
        float width = 0.003+0.026*fissure*(0.25+wave);
        float aa = max(0.001,plane*px*0.42/max(0.24,-ray.y));
        float core = (1.0-smoothstep(width,width+aa,tile.z))*width/(width+aa*0.42);
        float light = (core*6.2+0.15*exp(-tile.z*25.0))*(0.09+2.0*wave*wave);
        float lift = 0.5+0.5*sin(phase*2.0+tile.w*19.0);
        // A narrow polished lip catches a second reflection outside the hot seam.
        float rim = exp(-abs(tile.z-width-0.012)*49.0);
        float slope = 0.12+0.37*lift+0.41*rim;
        vec2 tilt = tile.xy*slope+0.09*vec2(sin(tile.w*91.0+phase),cos(tile.w*67.0-phase));
        vec3 n = normalize(vec3(tilt.x,1.0,tilt.y));
        vec3 r = reflect(ray,n);
        float fresnel = pow(1.0-clamp(-dot(n,ray),0.0,1.0),5.0);
        float reflectance = gloss*(0.14+0.46*fresnel);
        vec3 tint = spectrum(0.42+0.29*sin(p.x*0.21+phase)+0.12*tile.w);
        vec3 reflected = studio(r,phase,min(0.08,0.23*aa));
        if (r.y > 0.02 && plane < 34.0) {
            vec3 origin = p+0.04*r;
            Hit mirror = garden(origin,r,48.0);
            if (mirror.index >= 0) {
                float footprint = (plane+mirror.t)*px;
                vec3 reflection = glass(mirror,r,origin+r*mirror.t,phase,footprint);
                reflected = mix(reflected,reflection,1.0-smoothstep(23.0,34.0,plane));
            }
        }
        // Attenuate the light leaking through the ground beneath each rooted cluster.
        float contact = 0.0;
        for (int row = 0; row < 3; row++) {
            float j = float(row);
            float column = clamp(floor((p.x-4.1*j)/11.0+4.0),0.0,7.0);
            float k = column+8.0*j;
            vec2 base = vec2((column-3.5)*11.0+4.1*j,10.0+15.0*j+5.2*sin(k*4.7));
            float h = (1.0+2.3*hashCell(vec2(k,11.0)))*(1.0+0.72*j);
            vec2 offset = (p.xz-base)/h;
            if (k < 22.0) { contact += exp(-6.0*dot(offset,offset)); }
        }
        float opening = 1.0-0.85*min(1.0,contact);
        col = reflected*reflectance+tint*(light+0.12*rim*wave)*power*opening;
        col += air*0.32*pow(1.0+ray.y,4.0);
        col = mix(col,air,1.0-exp(-0.00071*plane*plane));
    }
    col += underglow(eye,ray,dist,phase);
    vec4 ranges = skyline(col,dist,eye,ray,phase,px);
    col = ranges.rgb;
    dist = ranges.a;
    return vec4(plankton(col,eye,ray,dist,phase,px),dist);
}

vec4 draw(vec2 pixel) {
    vec2 dims = max(vec2(1.0),floor(resolution*1.0));
    float px = max(1.0,1.28*resolution.y/resolution.x)/dims.y;
    return scene((pixel-0.5*dims)*px,px);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

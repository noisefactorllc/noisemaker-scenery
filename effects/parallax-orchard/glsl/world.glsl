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
uniform float sunset;
uniform float storm;
uniform float curl;
uniform float ferrous;
uniform float sway;
uniform float charge;
uniform float buoyancy;
uniform highp sampler2D skyTex;
uniform highp sampler2D sandTex;
uniform highp sampler2D seedTex;
uniform highp sampler2D maskTex;
uniform highp sampler2D peakTex;
uniform highp sampler2D tuftTex;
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

float sweep() { return 6.28318530718*fract(time); }
float bell(float d) { return exp(-d*d); }

float origin() { return 42.0*fract(travel); }
vec3 camera() {
    float t = sweep();
    return vec3(1.471*(approach-0.5)+0.419*cos(t),0.917+1.171*altitude+0.117*sin(2.0*t),origin());
}
vec3 viewRay(vec2 uv) {
    float t = sweep();
    float tall = 1.0-smoothstep(0.731,1.491,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.23*resolution.x);
    p = turn(p,0.017*sin(t));
    vec2 yz = turn(vec2(p.y,1.03-0.291*tall),-0.011-0.057*sin(t*2.0)-0.109*tall);
    vec2 xz = turn(vec2(p.x,yz.y),0.071*cos(t+1.1)+0.041*sin(2.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 west() { return normalize(vec3(0.279,0.039,1.0)); }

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
    vec2 v = vec2(p*size/42.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

vec4 relief(vec2 p) {
    vec2 q = fract(p/42.0+vec2(0.5,0.0))*768.0-vec2(0.5);
    vec2 f = fract(q);
    ivec2 a = (ivec2(floor(q))+ivec2(768))%ivec2(768);
    ivec2 b = (a+ivec2(1))%ivec2(768);
    return mix(mix(texelFetch(sandTex,a,0),texelFetch(sandTex,ivec2(b.x,a.y),0),f.x),
               mix(texelFetch(sandTex,ivec2(a.x,b.y),0),texelFetch(sandTex,b,0),f.x),f.y);
}

vec3 sky(vec3 d) {
    float theta = 0.0;
    if (dot(d.xz,d.xz)>0.00000001) { theta = atan(d.x,d.z); }
    float h = (2.0*step(0.0,d.y)-1.0)*(sqrt(0.271*0.271+2.916*abs(d.y))-0.271)/1.458;
    vec2 p = vec2(864.0*((2.0*step(0.0,theta)-1.0)*(sqrt(1.183*1.183+7.8343706*abs(theta))-1.183)/3.9171853+1.0)-0.5,clamp(256.0*(h+1.0)-0.5,0.0,510.99));
    vec2 f = fract(p);
    int u = (int(floor(p.x))+1728)%1728;
    int v = (u+1)%1728;
    int j = int(floor(p.y));
    vec3 top = mix(texelFetch(skyTex,ivec2(u,j),0).rgb,texelFetch(skyTex,ivec2(v,j),0).rgb,f.x);
    vec3 low = mix(texelFetch(skyTex,ivec2(u,j+1),0).rgb,texelFetch(skyTex,ivec2(v,j+1),0).rgb,f.x);
    return mix(top,low,f.y);
}

// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
float duneHit(vec3 eye, vec3 ray, float limit) {
    vec2 gridOrigin = eye.xz/0.0546875+vec2(383.5,-0.5);
    vec2 velocity = ray.xz/0.0546875;
    vec2 dir = step(vec2(0.0),velocity);
    vec2 inv = (dir*2.0-vec2(1.0))/max(abs(velocity),vec2(0.0000001));
    float span = min(29.1,limit);
    // The dune octaves sum to one or less. Even at a crest, the
    // relief plus needle bed cannot reach above this plane.
    float a = 0.0;
    if (eye.y>1.023) {
        if (ray.y>=0.0) { return 111.0; }
        a = (1.023-eye.y)/ray.y;
    }
    float checkTo = 0.0;
    for (int k = 0; k<798; k++) {
        if (a>=span) { break; }
        float h = eye.y+ray.y*a;
        if (ray.y>0.0 && h>1.023) { break; }
        vec2 g = gridOrigin+velocity*(a+0.000026);
        if (a>=checkTo-0.000001) {
            vec2 tile = floor(g*0.125);
            vec2 boundary = ((tile+dir)*8.0-gridOrigin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            float ceiling = texelFetch(peakTex,(ivec2(tile)+ivec2(192))%ivec2(96),0).x;
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        vec2 cell = floor(g);
        vec2 next = (cell+dir-gridOrigin)*inv;
        float b = min(span,min(next.x,next.y));
        ivec2 i = (ivec2(cell)+ivec2(1536))%ivec2(768);
        ivec2 j = (i+ivec2(1))%ivec2(768);
        float h00 = texelFetch(sandTex,i,0).x;
        float h10 = texelFetch(sandTex,ivec2(j.x,i.y),0).x;
        float h01 = texelFetch(sandTex,ivec2(i.x,j.y),0).x;
        float h11 = texelFetch(sandTex,j,0).x;
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            vec2 uv = gridOrigin+velocity*a-cell;
            vec2 sl = vec2(h10-h00,h01-h00);
            float twist = h00-h10-h01+h11;
            float c = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            float m = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            float q = -twist*velocity.x*velocity.y;
            float disc = m*m-4.0*q*c;
            if (disc>=0.0) {
                float denom = sqrt(disc)-m;
                if (denom>0.0000001) {
                    float root = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 111.0;
}
vec3 groundNormal(vec2 p,float eps) {
    vec2 e = vec2(eps,0.0);
    float dx = relief(p-e).x-relief(p+e).x;
    float dz = relief(p-e.yx).x-relief(p+e.yx).x;
    return normalize(vec3(dx,2.0*eps,dz));
}
vec3 iron(vec3 p,vec3 ray,vec4 data,float d,float blur) {
    float footprint = min(0.119,d/(min(resolution.x,resolution.y)*max(0.17,-ray.y)));
    float scatter = smoothstep(0.007,0.083,footprint);
    float broad = max(scatter,blur);
    vec3 n = groundNormal(p.xz,0.047+0.067*broad);
    vec3 r = reflect(ray,n);
    float fres = pow(sat(1.0+dot(ray,n)),2.8);
    float dust = tile(p.xz*41.0,1722.0);
    float grain = tile(p.xz*83.0,3486.0);
    float mica = pow(sat((dust+grain)*0.544),13.0);
    float foil = mix(grain,0.51,broad);
    float flake = mix(dust,0.53,broad);
    vec3 rock = vec3(0.022,0.016,0.031)*(0.39+0.73*flake);
    vec3 light = sky(r);
    vec3 broadLight = vec3(0.193,0.157,0.267)*(0.17+0.471*smoothstep(-0.29,0.29,r.y));
    broadLight += vec3(0.68,0.253,0.111)*bell(length(r-west())*4.71);
    light = mix(light/(vec3(1.0)+0.57*light),broadLight,0.71);
    vec3 color = rock+light*(0.113+0.937*fres)*(0.27+0.66*foil);
    color += vec3(3.14,2.63,3.63)*mica*(0.089+1.567*smoothstep(0.27,0.877,data.y))*(1.0-0.981*broad)*(0.23+0.77*fres);
    float scud = mineral(p.xz*vec2(1.0,3.0)+vec2(42.0*fract(time),0.097*sin(sweep())),13.0);
    float wind = 0.11+0.89*sq(scud);
    float crest = smoothstep(0.011,0.77,data.y);
    color += vec3(0.34,0.249,0.319)*wind*crest*(0.23+0.97*fres);
    color += vec3(2.131,0.113,0.031)*charge*sq(data.a)*(0.009+1.31*sq(sq(dust))*sq(grain));
    return color;
}
// A crust of magnetic needles grows around exposed grains on each crest.
// Contain each cluster inside its cell so hidden roots need no depth bias.
vec4 bristles(vec3 eye,vec3 ray,vec4 bg) {
    if (ray.y>0.19) { return bg; }
    vec2 offset = (eye.xz/0.0546875+vec2(383.5,-0.5))*0.125;
    vec2 velocity = ray.xz/0.4375;
    vec2 dir = step(vec2(0.0),velocity);
    vec2 inv = (dir*2.0-vec2(1.0))/max(abs(velocity),vec2(0.0000001));
    float depth = bg.a;
    float a = 0.0;
    if (eye.y>1.541) {
        if (ray.y>=0.0) { return bg; }
        a = (1.541-eye.y)/ray.y;
    }
    vec3 c = bg.rgb;
    for (int i = 0; i<52; i++) {
        if (a>=min(depth,14.71)) { break; }
        vec2 cell = floor(offset+(a+0.000019)*velocity);
        vec2 farEdge = (cell+dir-offset)*inv;
        float b = min(farEdge.x,farEdge.y);
        ivec2 index = (ivec2(cell)+ivec2(192))%ivec2(96);
        vec4 tuftCell = texelFetch(peakTex,index,0);
        float low = eye.y+min(a*ray.y,b*ray.y);
        a = max(a+0.00001,b);
        if (tuftCell.y<0.049 || low>tuftCell.x+0.51) { continue; }
        vec2 ij = vec2(index);
        float strength = smoothstep(0.049,0.43,tuftCell.y)*(0.31+0.69*ferrous);
        float amp = (0.151+0.351*strength);
        if (low>tuftCell.x+amp) { continue; }
        vec2 corner = 0.4375*(cell-offset);
        for (int j = 0; j<23; j++) {
            ivec2 addr = ivec2(index.x*23+j,index.y);
            vec4 footData = texelFetch(tuftTex,addr,0);
            vec4 tipData = texelFetch(tuftTex,addr+ivec2(0,96),0);
            vec3 edge = tipData.xyz;
            vec3 anchor = footData.xyz+vec3(corner.x,-eye.y,corner.y);
            vec3 across = edge-ray*dot(ray,edge);
            float u = sat(-dot(anchor,across)/max(0.0000001,dot(across,across)));
            vec3 p = anchor+edge*u;
            float d = dot(ray,p);
            if (d<=0.01 || d>=depth) { continue; }
            float px = d/min(resolution.y,resolution.x);
            vec3 foot = p-d*ray;
            float side = length(foot);
            float z = tipData.w;
            float rad = (0.013+0.014*z)*(0.071+0.941*sq(1.0-u));
            if (side>rad+px) { continue; }
            float alpha = sat(0.5+(rad-side)/px)*sat(2.0*rad/px);
            alpha *= smoothstep(0.049,0.13,tuftCell.y)*(1.0-smoothstep(9.31,14.71,d));
            vec3 n = cross(ray,edge);
            float x = dot(foot,n)/max(0.0000001,length(n)*rad);
            float h = footData.w;
            float w = hashCell(ij+vec2(-float(j),131.0));
            // Broaden the steel reflection as the taper falls below pixel
            // width. Preserve its integrated light and the tip coverage.
            float ratio = px/max(0.00001,rad);
            float roll = sqrt(1.0+5.41*ratio*ratio);
            float focused = bell((x-0.49+0.14*w)*5.71/roll)/roll;
            float flash = mix(focused,0.151,smoothstep(0.71,1.71,ratio));
            vec3 steel = vec3(0.031,0.021,0.043)*(0.39+z)+vec3(0.781,0.711,0.87)*flash*(0.41+0.97*h);
            steel += vec3(2.171,0.843,0.331)*sq(u)*pow(z,9.0);
            c = mix(c,steel,alpha);
            if (alpha>0.57) { depth = d; }
        }
    }
    return vec4(c,depth);
}
vec3 distantLight(vec3 ray) {
    vec3 ridge = sky(ray);
    float basin = 1.0-smoothstep(-0.131,-0.069,ray.y);
    float haze = 0.21*bell((ray.y+0.039)*19.31);
    return mix(ridge,vec3(0.301,0.147,0.241),sat(0.397*basin+0.39*haze));
}
vec4 horizon(vec3 eye, vec3 ray) {
    float d = duneHit(eye,ray,29.1);
    vec3 distant = distantLight(ray);
    vec3 c = distant;
    if (d<30.0) {
        vec3 p = eye+ray*d;
        vec4 data = relief(p.xz);
        float grain = tile(p.xz*53.0,2226.0);
        c = iron(p,ray,data,d,0.0);
        vec3 spot = vec3(0.0);
        for (int k = 0; k<8; k++) {
            vec4 seed = texelFetch(seedTex,ivec2(k,0),0);
            vec4 prop = texelFetch(seedTex,ivec2(k,1),0);
            vec2 sep = (p.xz-eye.xz-seed.xz)/seed.w;
            float power = dot(sep-vec2(0.9,0.0),sep-vec2(0.9,0.0));
            float spark = sq(data.a)*sq(grain)*0.39;
            float flash = 0.391+0.61*sq(cos(2.0*sweep()+prop.w*27.31));
            spot += vec3(2.13,0.109,0.027)*exp(-1.91*power)*flash*(0.019+spark)*prop.x;
        }
        c += spot*charge;

        float veil = 0.133+0.89*mineral(p.xz+vec2(42.0*fract(time),0.371*cos(sweep())),13.0);
        c = mix(c,vec3(0.477,0.283,0.371),smoothstep(8.93,23.39,d)*veil);
        c = mix(c,distant,smoothstep(16.0,29.0,d));
    }
    return bristles(eye,ray,vec4(c,d));
}
vec3 localFrame(vec3 p, float tilt) {
    return vec3(turn(p.xy,tilt),p.z);
}
// Axial ribs and the narrow swept calyx use a single continuous profile.
vec2 profile(vec3 p, float spin) {
    float y = p.y;
    float crest = smoothstep(0.39,1.13,y);
    float neck = crest*sqrt(crest);
    vec2 q = p.xz-vec2((0.331+0.331*curl)*neck-0.131*crest,0.19*neck);
    float u = sat((y+1.061)/2.191);
    float bearing = 0.0;
    if (dot(q,q)>0.00000001) { bearing = atan(q.x,q.y); }
    float phase = 10.0*bearing+spin-(2.117+2.74*curl)*y-0.31*sin(y*3.31+0.17*cos(spin));
    float groove = 0.5+0.5*cos(phase);
    float r = pow(max(0.0,sin(3.14159265*u)),1.131)*(1.079-0.163*y);
    float calyx = smoothstep(0.67,1.051,y)*(1.0-smoothstep(1.089,1.13,y));
    r += 0.047*calyx;
    float lobe = r*(1.015-0.107*sq(sq(groove))-0.056*groove);
    float shell = length(q)-lobe;
    return vec2(max(shell,max(y-1.13,-1.061-y)),groove);
}

vec3 chrome(vec3 p, vec3 ray, vec4 prop, float size, float d) {
    float e = min(0.032, 0.00145 * d / size);
    vec3 h = vec3(e, 0.0, 0.0);
    vec3 n = normalize(vec3(
        profile(p + h, prop.y).x - profile(p - h, prop.y).x,
        profile(p + h.yxz, prop.y).x - profile(p - h.yxz, prop.y).x,
        profile(p + h.yzx, prop.y).x - profile(p - h.yzx, prop.y).x
    ) + vec3(0.000001));
    n = localFrame(n, -prop.z);

    float ndv = sat(dot(n, -ray));
    float rim = 1.0 - ndv;
    float fres = 0.26 + 0.74 * pow(rim, 3.2);
    vec3 r = reflect(ray, n);
    float brush = fbm(vec2(17.1*p.x+14.31*p.z,31.17*p.y+12.31*p.x));
    float patina = 0.051*(brush-0.5)*(1.0-smoothstep(5.0,31.0,d));
    r = normalize(r+vec3(0.67*patina,patina+0.089*ndv+0.039*(brush-0.5),-0.37*patina));

    float seam = profile(p, prop.y).y;

    float cleft = smoothstep(0.68, 0.99, seam);
    float lobeAO = 1.0 - 0.751 * cleft;

    vec3 envSky = sky(r);
    vec3 refl = envSky*vec3(3.17,3.31,3.71);
    float cloudHighlight = pow(sat(envSky.b*0.75+envSky.r*0.45),1.45);
    // The weathered coat reflects a wider arc than polished metal. Split
    // the reflection with the real silhouette from the panorama.
    float scuff = noise2(p.xy*vec2(31.37,17.7)+vec2(17.1*p.z,31.7*p.z));
    float distortion = 0.153*(brush-0.5)+0.037*(scuff-0.5);
    vec3 coatRay = normalize(vec3(r.x,0.461*r.y+distortion+0.031,r.z));
    vec3 lacquer = sky(coatRay);
    float hills = smoothstep(0.091,0.517,lacquer.r+0.121*scuff-0.037);
    float horizonRibbon = bell((coatRay.y-0.061)*10.41)*hills;
    float coat = bell((r.y-0.047)*4.017);
    refl = mix(refl,3.21*lacquer,0.81*coat);
    refl *= mix(vec3(1.0),vec3(1.0,0.831,0.293),horizonRibbon);
    refl += vec3(2.17,0.483,0.057)*horizonRibbon*(0.31+sunset)*(0.439+1.191*scuff);
    vec3 start = camera()+ray*d;
    float path = duneHit(start,r,18.0);
    if (path<19.0) {
        vec3 hit = start+r*path;
        vec4 data = relief(hit.xz);
        vec3 bounce = iron(hit,r,data,path,0.791);
        refl = mix(bounce*1.531,refl,smoothstep(11.7,18.0,path));
    }
    float lightwell = smoothstep(0.11,0.33,r.y)*smoothstep(0.067,0.43,envSky.b);
    refl += vec3(0.439,0.421,0.581)*lightwell;
    float eyeSpec = pow(sat(dot(r,normalize(vec3(-0.38,0.58,0.72)))),48.0);
    float sunSpec = pow(sat(dot(r,west())),91.0);
    refl += vec3(1.71,1.41,2.77)*eyeSpec*storm;
    refl += vec3(3.85,1.95,0.78)*sunSpec*sunset;
    vec3 silverF0 = mix(vec3(0.88, 0.91, 0.974), vec3(0.98, 0.96, 1.04), fres);
    vec3 chromeCol = refl * silverF0 * (0.59 + 0.67 * fres) * lobeAO;

    chromeCol += vec3(0.78, 0.74, 0.98) * pow(rim, 3.6) * (0.45 + 0.65 * cloudHighlight);

    float seamLine = bell((seam - 0.74) * 61.0);
    float sparkField = fbm(p.xy * vec2(88.0, 38.0) + vec2(6.4 * p.z));
    float rubyNode = pow(sat(sparkField + 0.14), 10.5);
    float lowerBelly = smoothstep(0.18, 0.92, -p.y);
    float voltage = charge * (0.49 + 0.23 * sin(sweep() * 3.0 + prop.w * 31.0));
    vec3 rubyEmber = vec3(4.6, 0.14, 0.12);
    chromeCol += rubyEmber * voltage * lowerBelly * (seamLine * 0.75 + 0.031 * cleft + 1.761 * rubyNode);

    chromeCol += vec3(5.2, 1.45, 1.65) * voltage * lowerBelly * pow(sat(sparkField + 0.10), 16.0);

    float occluded = smoothstep(0.79,0.993,seam)*(1.0-smoothstep(0.61,1.073,abs(p.y)));
    return chromeCol*(1.0-0.891*occluded)+rubyEmber*voltage*0.601*occluded*rubyNode;
}

vec4 orchard(vec3 ray, vec4 bg) {
    if (ray.z <= 0.0) { return bg; }
    vec2 q = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 uv = clamp(ivec2(floor((q+vec2(1.0))*vec2(48.0,32.0))),ivec2(0),ivec2(95,63));
    vec4 words = texelFetch(maskTex,uv,0);
    float depth = bg.a;
    vec4 pick = vec4(0.0);
    vec3 point = vec3(0.0);
    float radius = 1.0;
    for (int i = 0; i<4; i++) {
        uint bits = uint(words[i]);
        for (int j = 0; j<20; j++) {
            if (bits==0u) { break; }
            int k = i*20+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
            bits = bits & (bits-1u);
            vec4 pod = texelFetch(seedTex,ivec2(k,0),0);
            float dist = dot(ray,pod.xyz);
            if (dist<0.0 || dist-1.57*pod.w>depth) { continue; }
            vec3 v = (ray*dist-pod.xyz)/pod.w;
            float sqr = 2.31-dot(v,v);
            if (sqr<=0.0) { continue; }
            vec4 prop = texelFetch(seedTex,ivec2(k,1),0);
            if (prop.x<0.001) { continue; }
            vec3 start = localFrame(v,prop.z);
            vec3 dir = localFrame(ray,prop.z);
            float low = -sqrt(sqr);
            float high = min(-low,(depth-dist)/pod.w);
            float t = low;
            float bias = min(0.021,0.0011+0.00019*dist/pod.w);
            for (int s = 0; s<54; s++) {
                if (t>high) { break; }
                float f = profile(start+t*dir,prop.y).x;
                if (f < bias) {
                    for (int b = 0; b<4; b++) {
                        float m = 0.5*(low+t);
                        if (profile(start+m*dir,prop.y).x<bias) { t=m; } else { low=m; }
                    }
                    depth = dist+t*pod.w;
                    point = start+dir*t;
                    radius = pod.w;
                    pick = prop;
                    break;
                }
                low = t;
                t += max(0.0027,f*0.358);
            }
        }
    }
    if (pick.x<=0.0) { return bg; }
    vec3 c = chrome(point,ray,pick,radius,depth);
    float fog = 1.0-exp(-0.0271*max(0.0,depth-6.1));
    c = mix(c,vec3(0.331,0.171,0.291),fog);
    return vec4(c,depth);
}
vec4 draw(vec2 uv) {
    vec3 ray = viewRay(uv);
    vec4 bg = horizon(camera(),ray);
    return orchard(ray,bg);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float sunlight;
uniform float ripples;
uniform float wind;
uniform float motes;
uniform float focus;
uniform highp sampler2D stoneTex;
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

vec3 camera() {
    float t = fract(time)*6.28318531;
    return vec3(4.74+0.69*(travel-0.5)+0.081*cos(t*2.0),0.83+0.77*altitude+0.055*cos(t*3.0),0.32+10.3*approach+0.39*sin(t));
}

vec3 viewRay(vec2 uv) {
    float t = fract(time)*6.28318531;
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.33);
    film = turn(film,0.013*sin(t+1.1));
    vec2 yz = turn(vec2(film.y,1.013),-0.064-0.049*(altitude-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),0.197-0.084*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float arch(vec2 p, float r) {
    vec2 v = vec2(abs(p.x)+0.51*r,max(0.0,p.y));
    return length(v)-1.51*r;
}

vec4 stoneAt(vec2 uv) {
    // Interpolate the periodic stone field explicitly for both texture backends.
    vec2 texel = fract(uv)*512.0-vec2(0.5);
    ivec2 c = ivec2(floor(texel));
    vec2 f = fract(texel);
    ivec2 p = ivec2(fract((vec2(c)+vec2(0.5))/512.0)*512.0);
    ivec2 h = ivec2(fract((vec2(c)+vec2(1.5))/512.0)*512.0);
    vec4 a = mix(texelFetch(stoneTex,p,0),texelFetch(stoneTex,ivec2(h.x,p.y),0),f.x);
    vec4 b = mix(texelFetch(stoneTex,ivec2(p.x,h.y),0),texelFetch(stoneTex,h,0),f.x);
    return mix(a,b,f.y);
}

float triangle(float a) { return abs(fract(a)-0.5); }
float stepHeight(float z, float bank) {
    return 0.189+3.84*bank+0.32*floor(24.0*triangle((z+4.4*bank)/8.8)+0.5);
}

// Ray distance, face, rounded edge, local cavity light.
// Walk the treads inside the short interval bounded by each gallery wall.
vec4 masonry(vec3 ro, vec3 rd, float farT) {
    float capT = min(farT,(48.0-ro.z)/rd.z);
    float side = sign(rd.x);
    float dx = max(0.0001,abs(rd.x));
    vec3 inv = vec3(1.0)/max(abs(rd),vec3(0.0001));
    for (int k = 0; k < 3; k++) {
        float bank = float(k);
        float lo = (5.91+1.27*bank-side*ro.x)/dx;
        float hi = min(capT,lo+1.27/dx);
        if (lo >= capT) { break; }
        vec3 q = ro+rd*lo;
        float base = 0.189+3.84*bank;
        if (q.y > base+3.86 && rd.y >= 0.0) { continue; }
        float start = lo;
        float stride = 8.8/24.0;
        float index = floor((q.z+4.4*bank)/stride+0.5);

        if (q.y < base+0.05 && k > 0) {
            // Alcoves belonging to the tier just below this gallery.
            float center = (fract((q.z+4.4*bank)/8.8+0.5)-0.5)*8.8;
            float recess = arch(vec2(center,q.y-base+1.44),0.74);
            if (recess < 0.0) {
                float inside = min(0.71,-recess/max(0.11,rd.z))*min(inv.x,1.9);
                if (lo+inside < capT) { return vec4(lo+inside,4.0,-recess,0.071+0.19*exp(7.0*recess)); }
            }
            return vec4(lo,1.0,min(abs(recess),abs(q.y-base)),0.71);
        }
        for (int i = 0; i < 25; i++) {
            if (start >= hi) { break; }
            float height = stepHeight(index*stride-4.4*bank,bank);
            float nextZ = (index+0.5)*stride-4.4*bank;
            float nextT = min(hi,(nextZ-ro.z)*inv.z);
            float y = ro.y+rd.y*start;
            if (y <= height) {
                vec3 pos = ro+rd*start;
                float edge = min(height-y,abs(pos.z-nextZ));
                float depth = abs(pos.x)-5.91-1.27*bank;
                float occlusion = 0.58+0.42*smoothstep(0.0,0.62,1.27-depth);
                if (i > 0) {
                    return vec4(start,3.0,min(height-y,depth),occlusion);
                }
                float opening = 8.8*(fract((pos.z+4.4*bank)/8.8)-0.5);
                float arcade = arch(vec2(opening,pos.y-base-1.41),0.96);
                if (arcade < 0.0 && pos.y < height-0.21) {
                    float recess = min(1.08,-arcade*1.51);
                    return vec4(min(start+recess,capT),4.0,abs(arcade),0.09+0.31*exp(7.0*arcade));
                }
                return vec4(start,1.0,min(height-y,abs(arcade)),occlusion);
            }
            if (rd.y < -0.0001) {
                float topT = (ro.y-height)*inv.y;
                if (topT >= start && topT < nextT) {
                    vec3 pos = ro+rd*topT;
                    float zEdge = stride*0.5-abs(pos.z+4.4*bank-index*stride);
                    float depth = abs(pos.x)-5.91-1.27*bank;
                    float ao = smoothstep(0.0,0.32,1.27-depth);
                    return vec4(topT,2.0,min(zEdge,depth),0.44+0.56*ao);
                }
            }
            index += 1.0;
            start = nextT;
        }
    }
    for (int j = 0; j < 3; j++) {
        float layer = float(j);
        float dist = (9.72+layer*0.51-side*ro.x)/dx;
        if (dist >= capT) { break; }
        vec3 p = ro+rd*dist;
        float z = p.z/5.13+0.5;
        float x = (fract(z)-0.5)*5.13;
        float top = 17.61+0.61*step(0.71,fract(z*5.0))+1.17*hashCell(vec2(floor(z),side));
        float arc = arch(vec2(x,p.y-14.03),1.66-0.14*layer);
        if (p.y < top && (p.y < 11.63 || arc > 0.0)) {
            return vec4(dist,5.0,min(abs(arc),top-p.y),1.0-0.17*layer);
        }
    }
    // A stepped reveal, a deep vaulted throat, and an opening to the dunes.
    for (int i = 0; i < 6; i++) {
        float j = float(i);
        float z = 48.0+0.38*j+0.14*j*j;
        float d = (z-ro.z)*inv.z;
        if (d <= 0.0) { continue; }
        if (d >= farT) { break; }
        vec3 p = ro+rd*d;
        float outer = abs(p.x);
        float cap = 20.81+0.71*step(0.51,fract(p.x*0.61))+0.26*noise2(p.xz);
        if (outer > 7.29) { cap -= 2.38; }
        if (outer > 10.51) { cap += 3.51; }
        float w = 4.64-0.26*min(3.0,j);
        float opening = arch(vec2(p.x,p.y-9.36+0.38*min(j,3.0)),w);
        if (p.y < cap && opening > 0.0) { return vec4(d,6.0,min(opening,cap-p.y),0.17+0.83*exp(-0.71*j)); }
    }
    return vec4(farT,0.0,0.0,1.0);
}

vec4 quay(vec3 ro, vec3 rd, float farT) {
    vec4 closest = vec4(farT,0.0,0.0,1.0);
    if (rd.y > 0.081 && ro.y > 1.26) { return closest; }
    float side = sign(rd.x);
    float distanceX = max(0.0001,abs(rd.x));
    vec3 lateral = vec3(side*ro.x,ro.y,ro.z);
    vec3 forward = vec3(distanceX,rd.y,rd.z);
    vec3 inverseDir = vec3(1.0)/(forward+vec3(0.00000017));
    for (int j = 0; j < 4; j++) {
        float tier = float(j);
        float baseX = 5.033+0.315*tier;
        float rise = 0.177+tier*0.227;
        float lo = max(0.0,(baseX-0.067-lateral.x)/distanceX);
        if (rd.y < -0.001) { lo = max(lo,(ro.y-rise-0.043)/(-rd.y)); }
        if (lo > closest.x || ro.z+rd.z*lo > 48.0) { continue; }
        float span = 1.13+0.12*tier;
        float z0 = floor((ro.z+rd.z*lo+0.29*tier)/span);
        for (int i = 0; i < 3; i++) {
            float id = z0+float(i);
            float z = (id+0.5)*span-0.29*tier;
            if (z > 48.0) { break; }
            float r = hashCell(vec2(id,11.0*tier+side));
            float chip = hashCell(vec2(id+7.0,5.0*tier));
            float top = rise+0.069*(r-0.5);
            if (tier > 0.5 && triangle((z+3.46)/8.8) < 0.23) { continue; }
            vec3 low = vec3(baseX-0.059*chip,-0.31,z-0.5*span+0.006);
            float width = 0.38;
            if (j == 0) { width = 1.06; }
            vec3 high = vec3(baseX+width,top,z+0.5*span-0.002);
            vec3 nearP = min((low-lateral)*inverseDir,(high-lateral)*inverseDir);
            vec3 farP = max((low-lateral)*inverseDir,(high-lateral)*inverseDir);
            float d = max(nearP.x,max(nearP.y,nearP.z));
            float endT = min(farP.x,min(farP.y,farP.z));
            if (d < 0.0001 || d >= min(endT,closest.x)) { continue; }
            vec3 pos = lateral+d*forward;
            float wx = pos.x-low.x;
            float wy = top-pos.y;
            float wz = min(pos.z-low.z,high.z-pos.z);
            float rough = noise2((pos.xz+vec2(pos.y))*19.53);
            float cut = 0.007+0.047*sq(rough)+0.018*chip;
            float erosion = max(0.0,cut-min(wx+wy,min(wz+wx,wz+wy)));
            float dt = erosion / max(0.32,distanceX-rd.y);
            if (d+dt >= endT) { continue; }
            float face = 7.0;
            float rim = min(wy,wz);
            if (nearP.y == d) { face = 8.0; rim = min(wx,wz); }
            if (nearP.z == d) { face = 9.0; rim = min(wx,wy); }
            closest = vec4(d+dt,face,max(0.0,rim-cut*0.63),0.69+0.31*chip);
        }
    }
    return closest;
}

vec4 trace(vec3 ro, vec3 rd, float farT) {
    if (ro.z > 54.0) { return vec4(farT,0.0,0.0,1.0); }
    vec4 hit = masonry(ro,rd,farT);
    vec4 lip = quay(ro,rd,hit.x);
    if (lip.x < hit.x) { return lip; }
    return hit;
}

float filigree(vec2 q) {
    vec2 p = abs(fract(q)-vec2(0.5));
    float star = min(abs(max(p.x,p.y)-0.34),abs((p.x+p.y)*0.7071-0.34));
    float dotwork = abs(length(p)-0.186);
    return 1.0-smoothstep(0.006,0.061,min(star,dotwork));
}

vec3 carved(vec3 p, vec3 rd, vec4 hit, float t) {
    float m = hit.y;
    vec3 n = vec3(-sign(p.x),0.0,0.0);
    vec2 q = p.zy;
    if (m == 2.0 || m == 8.0) { q = p.xz; n = vec3(0.0,1.0,0.0); }
    if (m == 3.0 || m == 6.0 || m == 9.0) { q = p.xy; n = vec3(0.0,0.0,-1.0); }
    float bank = floor((abs(p.x)-5.87)/1.27);
    float side = sign(p.x);
    float footprint = hit.x/(max(0.16,abs(dot(n,rd)))*resolution.y);
    vec2 brick = q*vec2(1.61,3.125);
    if (m > 6.0) { brick = vec2(0.47,0.47); }
    brick.x += 0.47*floor(brick.y)+0.11*bank;
    vec2 cell = floor(brick);
    float id = hashCell(cell);
    vec4 cut = stoneAt(0.116*q+vec2(0.64*id));
    float fade = smoothstep(0.004,0.059,footprint);
    vec4 small = stoneAt(0.37*q+vec2(cut.g*0.009));
    small = mix(small,vec4(0.51,0.51,0.50,0.031),0.71*fade);
    cut = mix(cut,vec4(0.49,0.51,0.50,0.031),0.54*smoothstep(0.016,0.15,footprint));
    vec2 bevel = (vec2(0.5)-abs(fract(brick)-vec2(0.5)))*vec2(0.621,0.32);
    float crack = min(bevel.x,bevel.y)+0.029*(cut.g-0.5);
    float edge = min(crack,hit.z+0.046*(small.x-0.61));
    float blur = min(0.041,footprint*0.57);
    float pointing = smoothstep(-0.004-blur,0.018+blur,edge);
    pointing = mix(pointing,0.91,0.44*fade);
    float wet = 1.0-smoothstep(0.19,0.58,p.y-0.11*cut.g);
    float chipped = 1.0-smoothstep(0.007,0.036,hit.z+0.041*(small.y-0.49));
    float broad = stoneAt(q*0.032).x;
    float carving = 0.0;
    float lip = 0.0;
    float ao = hit.w;
    if (m == 6.0) {
        float ring = arch(vec2(p.x,p.y-9.36),4.64);
        float border = min(6.86-abs(p.x),19.99-p.y);
        float channel = min(ring,border);
        float em = abs(fract(channel*2.7)-0.5);
        float frieze = smoothstep(0.12,0.14,channel)*step(0.29,channel);
        carving = frieze*filigree(q*1.86);
        lip = exp(-13.0*em)+exp(-26.0*abs(ring-0.22));
        if (border < -0.09) { lip = exp(-13.0*abs(fract(q.y)-0.5)); carving = 0.0; }
    }
    if (m == 1.0 || m == 5.0 || m == 4.0) {
        float rise = p.y-0.189-3.84*bank;
        float band = abs(fract((p.y-0.16)/3.84+0.5)-0.5);
        float arc = arch(vec2(8.8*(fract((p.z+4.4*bank)/8.8)-0.5),rise-1.41),0.96);
        if (m == 5.0) { arc = arch(vec2(5.13*(fract(p.z/5.13+0.5)-0.5),p.y-14.03),1.66); }
        lip = 0.86*exp(-54.0*abs(band-0.061))+exp(-24.0*abs(arc-0.079));
        float belt = max(1.0-smoothstep(0.035,0.069,band),1.0-smoothstep(0.27,0.34,abs(arc)));
        carving = belt*filigree(q*3.15);
        if (m == 4.0) { carving = filigree(2.77*q); }
    }
    float warmth = 0.19+0.71*cut.x+0.13*id;
    vec3 limestone = mix(vec3(0.41,0.18,0.061),vec3(1.01,0.67,0.34),warmth);
    limestone *= (0.37+0.56*cut.g+0.47*small.g+0.31*id)*(0.36+0.64*pointing);
    limestone *= (1.0-0.44*cut.a)*(1.0-0.23*small.a)*(1.0-0.62*carving+0.51*lip);
    limestone *= 1.0-0.48*wet;
    float pore = smoothstep(0.22,0.43,small.g+0.12*cut.b);
    limestone *= 0.27+0.73*pore;
    vec3 light = normalize(vec3(0.49,0.56,0.91));
    float scatter = 0.42*(cut.y-0.5)+0.31*(small.z-0.5);
    vec3 normal = normalize(n+vec3(scatter,0.49*chipped+0.47*(small.g-0.47),-0.47*(cut.b-0.5)));
    float lit = sat(dot(normal,light));
    float occlusion = 1.0;
    if (p.x < -5.0 && p.z < 47.0) {
        float d = (9.72-p.x)/light.x;
        vec3 projected = p+light*d;
        float opening = arch(vec2(5.13*(fract(projected.z/5.13+0.5)-0.5),projected.y-14.03),1.72);
        occlusion = max(smoothstep(17.21,17.86,projected.y),1.0-smoothstep(-0.035,0.28,opening));
        occlusion *= 1.0-smoothstep(43.0,51.0,projected.z);
        occlusion = 0.34+0.66*occlusion;
    }
    if (p.x > 0.0 && p.z < 47.0) {
        occlusion = 0.13+0.63*smoothstep(10.9,14.8,p.y);
    }
    if (m == 6.0) { lit = 0.034+0.11*chipped+0.057*lip; }
    vec3 ambient = mix(vec3(0.122,0.174,0.247),vec3(0.71,0.41,0.186),0.18+0.29*broad);
    ambient += vec3(0.021,0.13,0.116)*exp(-0.63*p.y)*(0.56+0.44*sin(p.z*6.11+3.0*t));
    float tread = 0.0;
    if (m == 1.0 && bank >= 0.0) {
        float head = stepHeight(p.z,bank)-p.y;
        tread = 1.0-smoothstep(0.41,0.47,head);
        float gap = abs(0.49-head);
        limestone *= 0.43+0.57*smoothstep(0.013,0.064,gap);
        limestone *= 0.77+0.27*tread;
        occlusion *= 0.081+0.91*smoothstep(0.37,1.39,head)+0.84*tread;
    }
    if (m == 2.0) {
        occlusion = mix(0.47,0.87,step(p.x,0.0));
        limestone += vec3(0.074,0.017,0.004)*wet;
    }
    if (m == 6.0) {
        float radius = arch(vec2(p.x,p.y-9.36),4.64);
        float frame = min(6.86-abs(p.x),19.99-p.y);
        float ring = min(radius,frame);
        float bevelBand = abs(fract(ring*2.13)-0.5);
        if (frame > -0.12 && radius > -0.081) {
            limestone *= 1.0+0.75*filigree(q*2.99)*step(0.18,ring);
            limestone *= 0.57+0.48*smoothstep(0.12,0.19,bevelBand);
            limestone += vec3(0.71,0.43,0.12)*smoothstep(0.36,0.46,bevelBand);
        }
    }
    if (m == 1.0 && p.x > 0.0) {
        float inlay = abs(fract((p.y+0.14)/3.84)-0.5);
        float motif = filigree(q*2.91);
        float band = 1.0-smoothstep(0.051,0.064,inlay);
        float strip = 1.0-smoothstep(0.002,0.006,abs(inlay-0.073));
        limestone *= 1.0-0.54*band*motif+0.98*strip;
        limestone += vec3(0.03,0.021,0.017)*strip;
    }
    float shadow = 0.116+0.884*smoothstep(0.0,1.16,ao);
    vec3 color = limestone*(ambient*shadow+vec3(5.49,2.63,0.83)*lit*occlusion*ao);
    color += vec3(0.91,0.57,0.21)*(0.18+wet)*sq(chipped)*sq(small.z)*ao;
    color *= (0.73+0.41*small.z)*(0.71+0.61*broad);
    if (m > 6.0) {
        float erode = sat(sq(small.x)+sq(cut.g)+0.16*small.a);
        float sparkle = sq(sq(small.y))*sq(cut.z);
        float enamel = smoothstep(0.24,0.59,cut.g);
        limestone *= 0.47+0.46*enamel;
        sparkle *= 1.0-smoothstep(4.7,13.2,hit.x);
        float glint = 0.19+1.51*max(0.0,normal.y);
        color = limestone*(vec3(0.09,0.123,0.19)+vec3(0.82,0.43,0.25)*glint*erode);
        color *= 0.47+0.73*sq(1.0-cut.a)+0.25*broad;
        color += vec3(1.82,1.11,0.69)*sparkle*(0.14+1.13*wet+1.61*chipped);
        color += vec3(0.79,0.51,0.24)*sq(chipped)*cut.g*(0.11+0.57*small.z);
    }
    return color;
}

vec3 sun() { return normalize(vec3(-0.076,0.189+0.068*sunlight,1.0)); }
vec3 desert(vec3 eye, vec3 ray, float t) {
    float r = length(ray-sun());
    vec2 q = ray.xy/ray.z;
    vec3 sky = mix(vec3(4.11,2.17,0.78),vec3(0.97,0.53,0.27),smoothstep(0.13,0.81,q.y));
    sky += vec3(1.81,1.14,0.76)*exp(-4.1*r);
    sky += vec3(4.67,4.63,3.18)*exp(-73.0*max(0.0,r-0.017));
    if (q.y < 0.18) {
        for (int j = 0; j < 5; j++) {
            float k = float(j);
            float x = eye.x+q.x*(186.0-27.0*k-eye.z);
            float y = 0.116-0.020*k+0.013*sin(x*0.19+4.74*k)+0.009*cos(0.43*x);
            if (q.y < y) {
                sky = mix(vec3(3.33,1.54,0.41),vec3(0.47,0.16,0.031),k*0.21);
                sky *= 0.71+0.41*sat(0.6+0.41*sin(x*0.19)+0.21*cos(0.43*x));
            }
        }
        for (int j = 0; j < 5; j++) {
            float k = float(j);
            float seed = hashCell(vec2(k,8.32));
            float x = -6.3+k*2.91+1.26*seed;
            float z = 62.0+k*1.01;
            vec2 uv = eye.xy+q*(z-eye.z)-vec2(x,2.61);
            float h = 2.19+2.41*seed;
            float dx = uv.x+0.071*uv.y*uv.y/h;
            float leaf = 0.0;
            if (abs(dx) < 0.091 && uv.y < h && uv.y > -0.43) { leaf = 1.0; }
            vec2 p = vec2(uv.x+0.071*h,uv.y-h);
            for (int i = 0; i < 11; i++) {
                vec2 f = turn(p,-float(i)*0.36-0.19*k+0.056*sin(2.0*t+k+float(i)));
                float y = f.y+0.53*f.x*f.x;
                if (f.x > 0.0 && f.x < 0.91+0.32*seed && abs(y) < 0.056+0.23*sin(f.x*2.5)*noise2(f*31.0)) { leaf = 1.0; }
            }
            sky = mix(sky,vec3(0.45,0.18,0.053),leaf);
        }
    }
    if (q.y > 0.31) {
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float a = hashCell(vec2(61.0,fi));
            vec2 v = q-vec2(-0.41+0.034*fi+0.24*cos(t),0.423+0.047*a+0.038*sin(t+fi*0.43));
            v.x += 0.016*a;
            float chord = abs(v.x)/0.0061;
            if (chord < 1.0) {
                float wing = 0.0019*sin(chord*3.11)+0.0041*sin(7.0*t+fi*0.39)*chord;
                sky *= 0.001+0.999*smoothstep(0.00096,0.0024,abs(v.y-wing));
            }
        }
    }
    return sky;
}

vec3 haze(vec3 eye, vec3 ray, float d, vec3 col, float t) {
    float pulse = fbm(vec2(8.1*ray.x,17.4*ray.y)+vec2(1.11*sin(t),0.67*cos(t)));
    float spray = exp(-7.4*abs(ray.y))*pulse;
    float flare = exp(-7.91*length(ray-sun()));
    float amount = (0.17+veil)*(0.0036+0.045*spray*spray+0.0061*flare)*d;
    vec3 warm = vec3(1.81,0.71,0.15)*(0.31+0.36*pulse+0.91*flare);
    vec3 color = mix(col,warm,1.0-exp(-amount));
    color += vec3(2.11,0.86,0.13)*sq(flare)*smoothstep(0.3,16.0,d)*(0.11+0.31*veil);
    // Integrate dust only where a ray can see the open arcade.
    float lengthT = min(d,43.0);
    float phase = 0.27*noise2(ray.xy*173.0);
    float shafts = 0.0;
    for (int i = 0; i < 16; i++) {
        vec3 p = eye+ray*(lengthT*(float(i)+phase+0.36)/16.0);
        float w = p.x+9.78;
        vec2 projected = vec2(p.z-0.47*w,p.y+0.93*w);
        float hole = arch(vec2(5.13*(fract(projected.x/5.13+0.5)-0.5),projected.y-14.03),1.63);
        float shaft = (1.0-smoothstep(-0.41,0.71,hole))*smoothstep(10.92,12.37,projected.y);
        float sand = noise2(p.xy*0.66+p.yz*0.24+vec2(sin(t),cos(t)));
        shafts += shaft*(0.17+sq(sand))*(0.41+0.93*pulse);
    }
    color += vec3(1.98,0.84,0.19)*shafts*veil*lengthT*0.0017;
    return color;
}

// Each cloth is parameterized by distance from its header and by drop.
// Follow the wind-displaced sheet along the eye ray before testing the hem.
vec4 linen(vec3 ro, vec3 rd, float farT, float t) {
    vec4 result = vec4(0.0,0.0,0.0,farT);
    if (rd.y <= 0.0) { return result; }
    for (int i = 0; i < 10; i++) {
        float k = floor(float(i)*0.5);
        float side = 1.0-4.0*fract(float(i)*0.5);
        float z = 18.1+6.11*k+1.97*side;
        float dist = (z-ro.z)/rd.z;
        if (dist < 0.0 || dist > result.w+1.06) { continue; }
        float id = hashCell(vec2(k,side));
        float width = 1.17+1.21*id;
        vec3 header = ro+rd*dist;
        if (side*header.x < -1.0 || header.y < 1.0 || header.y > 18.0) { continue; }
        float end = 9.91-side*header.x;
        float bar = abs(header.y-15.57);
        if (end > -0.13 && end < width+0.42 && bar < 0.059 && dist < result.a) {
            result = vec4(vec3(0.117,0.043,0.004)*(0.41+1.91*step(0.0,header.y-15.57)),dist);
        }
        if (length(vec2(end-width-0.41,bar)) < 0.122 && dist < result.a) {
            result = vec4(0.41,0.17,0.013,dist);
        }
        float amp = wind*(0.54+0.46*id);
        float u = 0.0;
        float v = 0.0;
        float fold = 0.0;
        for (int j = 0; j < 4; j++) {
            vec3 p = ro+rd*dist;
            v = (15.57-p.y)/(7.38+2.11*id);
            float stream = amp*(0.61*sin(6.41*v-2.0*t+id*8.0)+0.51*sin(8.14*v-t+k));
            u = (9.71-side*p.x-v*(3.51+1.26*stream))/(1.17+1.21*id);
            fold = u*(10.31+11.31*id)+3.1*stream+1.21*sin(v*7.4+u*3.1+k-2.0*t)+0.41*cos(6.11*v+t+id);
            float wave = v*amp*(1.41+0.72*sin(6.14*v+u*0.81-t+k));
            dist = (z+smoothstep(0.0,0.23,v)*(0.109*sin(fold)+0.026*sin(2.91*fold))+wave-ro.z)/rd.z;
        }
        if (u < 0.0 || u > 1.0 || v < -0.006 || v > 1.13 || dist > result.w) { continue; }
        float thread = noise2(vec2(u*121.0,id));
        float hem = 0.364+0.27*u+0.19*sin(1.04*k+u*1.73)+0.29*thread*thread+0.064*sin(21.0*u);
        if (v > hem || (thread < 0.096 && v > 0.38)) { continue; }
        vec3 dye = mix(vec3(0.117,0.001,0.001),vec3(1.26,0.113,0.007),id);
        float n = 0.57*cos(fold)+0.27*cos(2.91*fold)+0.31;
        float matte = 0.6+0.53*noise2(vec2(48.0*u,138.0*v));
        float sunward = 0.28+0.83*step(side,0.0);
        vec3 col = dye*(0.069+1.71*sat(n)*sat(n))*matte*sunward;
        col += vec3(0.81,0.13,0.021)*sunward*sq(thread)*sq(v);
        if (v < 0.012) { col = vec3(0.12,0.033,0.003); }
        result = vec4(col,dist);
    }
    return result;
}

vec3 basin(vec3 pos, vec3 rd, float t) {
    vec2 flow = vec2(sin(t),cos(t));
    vec2 x = pos.xz*vec2(3.91,9.71);
    float a = noise2(x+flow*1.29);
    float b = noise2(1.21*x-flow*2.4+vec2(0.79*a));
    float wave = 0.16*sin(36.0*pos.z+3.1*a+4.0*t)+0.63*b+0.21*a;
    vec3 n = normalize(vec3(0.056*(a-0.5)*ripples,1.0,(wave-0.44)*0.18*ripples));
    vec3 bounce = reflect(rd,n);
    bounce = normalize(vec3(bounce.x,max(0.004,bounce.y),max(0.021,bounce.z)));
    vec3 ro = pos+vec3(0.0,0.002,0.0);
    vec4 h = trace(ro,bounce,109.0);
    vec3 light = vec3(0.0);
    if (h.y > 0.5) { light = carved(ro+bounce*h.x,bounce,h,t); }
    else { light = desert(ro,bounce,t); }
    vec4 reflectedCloth = linen(ro,bounce,h.x,t);
    if (reflectedCloth.a < h.x) { light = reflectedCloth.rgb; h.x = reflectedCloth.a; }
    light = haze(ro,bounce,min(h.x,46.0),light,t);
    vec3 below = refract(rd,n,0.75);
    vec2 bed = pos.xz+below.xz*(1.7/abs(below.y));
    float silt = fbm(3.63*bed);
    // Refract through the moving surface into a caustic network on the bed.
    vec2 tile = bed*1.73+vec2(0.14*a,0.22*b);
    float nearD = 6.0;
    float nextD = 6.0;
    for (int k = 0; k < 9; k++) {
        float i = float(k);
        vec2 cell = floor(tile)+vec2(floor(i/3.0),i-floor(i/3.0)*3.0)-vec2(1.0);
        float r = hashCell(cell);
        vec2 point = cell+vec2(0.5)+0.42*vec2(sin(r*81.0+t),cos(r*48.33+t));
        float d = dot(point-tile,point-tile);
        nextD = min(nextD,max(d,nearD));
        nearD = min(nearD,d);
    }
    float caustic = exp(-27.0*abs(nearD-nextD));
    vec3 pool = vec3(0.002,0.184,0.138)*(0.21+2.4*silt*silt);
    pool += vec3(0.11,1.24,0.26)*caustic*(0.21+silt);
    float fres = 0.12+0.83*pow(1.0-sat(-dot(rd,n)),3.5);
    vec3 water = mix(pool,light,fres);
    return water+vec3(4.9,2.7,0.73)*exp(-93.0*length(bounce-sun()));
}
vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 rd = viewRay(uv);
    float waterT = (eye.y-0.01)/max(-rd.y,0.0001);
    vec4 h = trace(eye,rd,min(109.0,waterT));
    vec3 p = eye+rd*h.x;
    vec3 color = vec3(0.0);
    if (h.y > 0.5) { color = carved(p,rd,h,t); }
    else if (waterT < 109.0 && p.z < 54.0) {
        // Resolve glints over the footprint of each water pixel. Sample each
        // reflected ray at its own intersection, without accumulating old frames.
        for (int i = 0; i < 3; i++) {
            vec2 tap = turn(vec2(0.36,0.097),2.0943951*float(i));
            vec3 ray = viewRay(uv+tap/resolution);
            float d = (eye.y-0.01)/max(-ray.y,0.0001);
            color += basin(eye+ray*d,ray,t)/3.0;
        }
        if (p.z > 46.0) {
            float shore = smoothstep(46.0,54.0,p.z);
            color = mix(color,desert(eye,rd,t),shore);
            h.x = mix(h.x,109.0,shore);
        }
    }
    else { color = desert(eye,rd,t); }
    vec4 cloth = linen(eye,rd,h.x,t);
    if (cloth.a < h.x) { color = cloth.rgb; h.x = cloth.a; }
    color = haze(eye,rd,min(h.x,47.0),color,t);
    return vec4(color,h.x);
}

void main() { fragColor = draw(v_texCoord); }

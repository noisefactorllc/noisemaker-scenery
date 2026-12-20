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
uniform float runnel;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
uniform highp sampler2D visibilityTex;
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
    return vec3(0.96*(travel-0.5),0.575+0.28*(altitude-0.5),1.7*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    vec2 yz = turn(vec2(film.y,1.02),-(0.156+0.03*(altitude-0.5)));
    vec2 xz = turn(vec2(film.x,yz.y),0.13*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 sun() { return normalize(vec3(0.613,0.554,1.0)); }

vec2 candidates(vec3 ray) {
    if (ray.z <= 0.001) { return vec2(262143.0,131071.0); }
    vec2 coord = (ray.xy/ray.z)/vec2(0.04,0.05)+vec2(64.0,32.0);
    if (coord.x < 0.0 || coord.y < 0.0 || coord.x >= 128.0 || coord.y >= 64.0) {
        return vec2(262143.0,131071.0);
    }
    return texelFetch(visibilityTex,ivec2(coord),0).xy;
}
vec3 trace(vec3 eye, vec3 ray, float limit, vec2 mask) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 35; g++) {
        if (g < 18) {
            if ((uint(mask.x) & (1u << uint(g))) == 0u) { continue; }
        } else {
            if ((uint(mask.y) & (1u << uint(g-18))) == 0u) { continue; }
        }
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
            vec3 a = o/extent;
            vec3 b = d/extent;
            float scale = 1.0/dot(b,b);
            float mid = -dot(a,b)*scale;
            vec3 foot = a+b*mid;
            float r2 = 1.0-dot(foot,foot);
            if (r2 <= 0.0) { continue; }
            float halfT = sqrt(r2*scale);
            float nearT = mid-halfT;
            float farT = mid+halfT;
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}

float floorAt(vec2 p) {
    vec2 pixel = clamp(p/0.033+vec2(206.5,31.5),vec2(0.0),vec2(510.999,446.999));
    ivec2 i = ivec2(floor(pixel));
    vec2 f = fract(pixel);
    return mix(mix(texelFetch(landTex,i,0).r,texelFetch(landTex,i+ivec2(1,0),0).r,f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0).r,texelFetch(landTex,i+ivec2(1,1),0).r,f.x),f.y);
}

float terrain(vec3 eye, vec3 ray, float limit) {
    float d = 0.15;
    float last = 0.0;
    for (int k = 0; k < 72; k++) {
        d = min(d,min(13.5,limit));
        vec3 p = eye+ray*d;
        float h = p.y-floorAt(p.xz);
        if (h < 0.0) {
            for (int i = 0; i < 7; i++) {
                float mid = (last+d)*0.5;
                vec3 pos = eye+ray*mid;
                if (pos.y > floorAt(pos.xz)) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit || d >= 13.5) { break; }
        last = d;
        d += max(0.019+d*0.049,h*0.52);
    }
    return 180.0;
}

float shaft(vec3 p) {
    vec2 at = (p.xy-p.z*sun().xy/sun().z)/0.045333333+vec2(287.5,220.0);
    vec2 pos = clamp(at,vec2(0.0),vec2(382.999,286.999));
    ivec2 i = ivec2(floor(pos));
    vec2 f = fract(pos);
    vec2 a = texelFetch(solarTex,i,0).rg;
    vec2 b = texelFetch(solarTex,i+ivec2(1,0),0).rg;
    vec2 c = texelFetch(solarTex,i+ivec2(0,1),0).rg;
    vec2 d = texelFetch(solarTex,i+ivec2(1,1),0).rg;
    vec4 lit = vec4(a.y,b.y,c.y,d.y)*smoothstep(vec4(-0.04),vec4(0.11),vec4(p.z+0.083)-vec4(a.x,b.x,c.x,d.x));
    float sunlit = mix(mix(lit.x,lit.y,f.x),mix(lit.z,lit.w,f.x),f.y);
    return mix(sunlit,0.22,smoothstep(0.0,16.0,length(pos-at)));
}

// A split runs with the grain, while moss and water respond to gravity.
vec3 weather(vec3 p, vec3 n, vec3 ray, float grain, float stain, float moss, float roughness, vec3 bark) {
    float glow = shaft(p);
    float incidence = max(0.0,dot(n,sun()));
    float fresnel = sq(1.0-abs(dot(ray,n)));
    float glaze = sat(dot(reflect(ray,n),sun()));
    float wet = 1.0-smoothstep(0.08,0.42,p.y);
    float nap = sat(moss+0.58*sq(grain)-wet*0.61);
    vec3 lichen = mix(vec3(0.027,0.041,0.005),vec3(0.35,0.49,0.016),sq(grain+0.18));
    vec3 base = mix(bark,lichen,nap);
    float sky = 0.062+0.41*sat(n.y+0.38);
    float indirect = 0.34+0.61*stain;
    vec3 light = vec3(0.34,0.47,0.63)*sky*indirect;
    vec3 gold = vec3(1.0,0.72,0.32);
    light += gold*glow*(0.36+3.56*incidence);
    vec3 color = base*light*(0.31+grain*1.19)*(1.0-0.41*wet);
    vec3 reflection = vec3(0.17,0.32,0.38)*sky+gold*glow*0.76;
    color += reflection*fresnel*(0.045+0.41*wet+0.46*nap);
    color += gold*(0.31+glow)*pow(glaze,22.0+91.0*roughness)*(0.18+1.56*wet);
    return color;
}

// Fine grain falls below a pixel at walking distance. Keep its average
// energy and evaluate the low frequencies that survive the footprint.
float fineGrain(vec2 p) {
    vec2 q = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
    return 0.54*noise2(p)+0.27*noise2(q)+0.095;
}

vec3 redwood(vec3 p, vec3 ray, vec3 hit) {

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

    vec3 grad = st/size;
    vec3 normal = normalize(grad.x*u.xyz+grad.y*v.xyz+grad.z*w.xyz);

    vec2 projected = vec2(q.x*0.83+q.z*0.52,q.y+key*4.81);
    if (key > 2.7) { projected = vec2(q.x+q.z,q.y+0.744*q.z); }
    float stain = fbm(projected*vec2(2.4,1.38));
    float knots = fbm(projected*vec2(8.0,2.76)+vec2(stain*1.36));
    float grain = fineGrain(projected*72.0+vec2(3.41*knots));
    float grooves = fbm(projected*vec2(45.0,3.85)+vec2(4.02*knots,0.47*stain));
    float ridge = smoothstep(0.27,0.68,grooves);
    float moss = smoothstep(0.56,0.79,stain+normal.y*0.22+grain*0.14-0.058*p.y);
    vec3 wood = mix(vec3(0.007,0.002,0.001),vec3(0.46,0.116,0.029),ridge*ridge);
    vec3 bumpy = normalize(normal+vec3(0.22*(grain-0.5),0.31*(knots-0.5),0.0)+u.xyz*(grooves-0.5)*1.12);
    if (key > 2.7) {
        wood = mix(vec3(0.052,0.073,0.067),vec3(0.27,0.23,0.17),smoothstep(0.28,0.69,knots));
        moss *= smoothstep(0.03,0.25,p.y);
        bumpy = normalize(normal+0.29*vec3(grain-0.5,knots-0.5,grooves-0.5));
    }
    // Split ridges catch a hairline of light. Pin the breakup to the
    // world rather than restarting the grain at each section of a root.
    vec2 cut = vec2(p.x*0.78+p.z*0.61,p.y);
    cut.x += 0.071*noise2(p.xy*vec2(3.7,1.1)+vec2(p.z));
    float fissure = noise2(cut*vec2(17.0,1.9)+vec2(stain*2.1));
    float fiber = noise2(cut*vec2(174.0,9.7)+vec2(7.0*fissure,0.0));
    float pits = noise2((p.xy+p.z*vec2(0.64,0.23))*214.0);
    float patina = smoothstep(0.36,0.71,grain+0.32*(pits-0.5));
    vec3 col = weather(p,bumpy,ray,grain,stain,moss,knots,wood);
    col *= 0.43+0.77*patina+0.36*pits;
    float glancing = sq(sat(dot(bumpy,sun())+0.37));
    if (key < 2.7) {
        float seam = smoothstep(0.49,0.89,fiber)*sq(ridge);
        col *= 0.58+0.75*fiber;
        col += vec3(0.87,0.24,0.047)*seam*(0.13+glancing)*(0.27+0.91*grain);
        col *= 0.56+0.86*smoothstep(0.18,0.59,fissure);
        col += vec3(0.32,0.089,0.012)*sq(fissure)*sq(fiber)*patina;
        col += vec3(0.29,0.39,0.015)*moss*patina*max(0.0,normal.y+0.16)*pits;
    } else {
        float sheen = pow(sat(dot(bumpy,normalize(sun()-ray+vec3(0.0,0.036,0.0)))),26.0);
        col += vec3(0.73,0.69,0.53)*sheen*sq(pits);
    }
    return col;
}

vec3 mossyBank(vec3 p, vec3 ray) {
    vec2 stepX = vec2(0.024,0.0);
    vec3 n = normalize(vec3(floorAt(p.xz-stepX)-floorAt(p.xz+stepX),0.048,floorAt(p.xz-stepX.yx)-floorAt(p.xz+stepX.yx)));
    float clump = fbm(p.xz*6.2);
    float grain = fineGrain(p.xz*73.0+vec2(clump*1.71));
    float moss = smoothstep(0.27,0.68,clump+0.21*n.y);
    vec3 earth = vec3(0.104,0.047,0.021)*sq(0.36+clump);
    return weather(p,n,ray,grain,clump,moss,0.59,earth);
}

// Reproject successive stands beyond the near ray bounds. The stream mouth
// stays clear of the last trees, leaving a shaft of cool skylight.
vec3 valley(vec3 eye, vec3 ray, float t) {
    vec2 uv = ray.xy/max(0.16,ray.z);
    float opening = exp(-sq(9.0*(uv.x-0.396))-sq(4.8*(uv.y-0.11)));
    float sunD = length(ray-sun());
    vec3 col = vec3(0.42,0.61,0.69)+vec3(3.54,2.84,2.41)*opening;
    col += vec3(2.7,1.81,1.08)*exp(-4.4*sunD);
    for (int k = 0; k < 7; k++) {
        float f = float(k);
        float z = 66.2-8.4*f;
        vec2 p = eye.xy+uv*(z-eye.z);
        float x = p.x*0.31+2.1*f;
        float axis = x+0.082*p.y*sin(f+1.47)+0.025*noise2(p*vec2(1.4,0.53));
        float id = floor(axis);
        float seed = hashCell(vec2(id,f));
        float width = 0.028+0.101*seed;
        float dist = abs(fract(axis)-0.17-0.63*seed);
        float branch = noise2(p*vec2(0.31,0.59)+vec2(f));
        float spray = noise2(p*vec2(1.75,3.12)+vec2(sin(t)*0.17*wind));
        float leaf = noise2(p*vec2(8.4,10.4));
        float bed = 0.8+0.161*abs(p.x-0.34*z)+1.33*spray;
        float edge = smoothstep(bed,bed+0.16,p.y);
        float cover = 1.0-smoothstep(width-0.005,width+0.005,dist);
        float canopy = smoothstep(0.84,0.94,0.62*branch+0.43*spray+0.34*leaf);
        float shade = max(1.0-edge,max(cover,canopy));
        vec3 bark = mix(vec3(0.019,0.047,0.039),vec3(0.17,0.34,0.39),1.0-f*0.157);
        bark *= 0.74+0.66*leaf;
        bark += vec3(0.21,0.31,0.031)*canopy*sq(leaf)*exp(-sunD*2.1);
        bark += vec3(0.69,0.58,0.32)*exp(-9.0*sunD)*spray;
        col = mix(col,bark,shade*(0.39+f*0.097)*(1.0-0.89*opening));
    }
    return col;
}

vec3 backscatter(vec3 p, vec3 ray, vec3 hit) {
    // The rough stream reflects the broad bands of the trunk and the
    // backlit moss. Resolve the water surface ripples at full resolution.
    vec4 root = texelFetch(poseTex,ivec2(0,int(hit.y)),0);
    float vertical = noise2(vec2(5.4*p.x+2.7*p.z,0.68*p.y));
    float moss = sat(1.0-0.61*p.y)*smoothstep(0.31,0.71,vertical);
    vec3 base = mix(vec3(0.077,0.033,0.011),vec3(0.17,0.26,0.013),moss);
    if (root.w > 2.7) { base = vec3(0.042,0.047,0.033); }
    float dapple = shaft(p);
    float azimuth = max(0.0,dot(ray,sun()));
    return base*(0.16+dapple*sq(0.42+vertical))+vec3(0.45,0.32,0.14)*dapple*pow(azimuth,13.0);
}

// Advect periodic wave trains downstream and refract them around the shoals.
vec3 creek(vec3 p, vec3 ray, float t, float level) {
    float bottom = floorAt(p.xz);
    float gravel = noise2(p.xz*11.0);
    float riffle = smoothstep(-0.08,0.057,bottom);
    vec2 v = p.xz;
    float phase = 2.0*t;
    float bend = fbm(v*vec2(3.71,1.36)+vec2(cos(t),sin(t))*0.34);
    float wave = sin(29.4*v.y+4.9*v.x+15.0*bend+3.0*phase);
    float fine = cos(74.0*v.y-13.9*v.x+12.0*gravel+5.0*phase);
    float crossFlow = sin(32.4*v.x+9.24*v.y+11.0*bend+phase);
    float rough = 0.46+0.66*riffle;
    vec3 up = normalize(vec3(0.036*crossFlow*rough,1.0,(0.037*wave+0.036*fine+0.018*crossFlow)*rough));
    vec3 bounce = reflect(ray,up);
    bounce.y = max(0.003,bounce.y);
    bounce = normalize(bounce);
    vec3 hit = trace(p,bounce,32.0,vec2(262143.0,131071.0));
    vec3 refl = vec3(0.114,0.25,0.21);
    float toward = abs(bounce.x-0.364);
    float glitter = exp(-8.1*toward)*sq(0.62+0.42*wave);
    if (hit.y > -0.5) {
        vec3 rp = p+bounce*hit.x;
        refl = mix(backscatter(rp,bounce,hit),refl,1.0-exp(-0.067*hit.x));
    } else {
        refl += vec3(1.07,0.81,0.37)*glitter;
    }
    float fresnel = 0.087+0.76*pow(max(0.0,1.0+ray.y),3.2);
    vec2 uv = p.xz+up.xz*0.22;
    float pebbles = noise2(uv*14.5+vec2(0.61*gravel));
    vec3 bed = mix(vec3(0.003,0.027,0.031),vec3(0.47,0.25,0.061),sq(pebbles)*gravel);
    float caustic = exp(-7.4*abs(wave+0.43*fine));
    bed += vec3(0.16,0.21,0.076)*caustic*gravel;
    float glints = noise2(v*vec2(81.0,143.0)+vec2(wave+sin(t),fine));
    float glare = sq(sq(sat(0.09+0.37*wave+0.42*fine+0.64*(glints-0.4))));
    vec3 water = mix(bed,refl,fresnel)+vec3(3.4,2.1,0.88)*glare*(0.066+1.93*glitter);
    float foam = exp(-31.0*abs(level-bottom))*smoothstep(0.45,0.81,gravel+0.18*fine);
    return water+vec3(0.38,0.51,0.52)*foam;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float level = 0.082*runnel;
    float waterT = min(54.0,(eye.y-level)/max(0.00001,-ray.y));
    vec3 hit = trace(eye,ray,waterT,candidates(ray));
    float landT = terrain(eye,ray,hit.x);
    float depth = min(hit.x,landT);
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (landT < hit.x) {
        color = mossyBank(p,ray);
    } else if (hit.y >= 0.0) {
        color = redwood(p,ray,hit);
    } else if (waterT < 54.0) {
        color = creek(p,ray,t,level);
    } else {
        color = valley(eye,ray,t);
    }
    return vec4(color,depth);
}

void main() { fragColor = draw(v_texCoord); }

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
uniform float ascend;
uniform float bankAngle;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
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




// The procession ascends on a rising curve. Keep the distant bends
// in the same frame as the nearest steps and the wind-carved valley.
float procession(float z, float t) {
    float a = 0.197*z+0.471*sin(t)+0.131*cos(2.0*t);
    return 0.061*z-(2.17+0.041*z)*sin(a)+0.37*sin(t*2.0+0.051*z);
}


vec3 camera() {
    float t = 6.28318530718*fract(time);
    float z = 0.78*(approach-0.5);
    return vec3(0.53*procession(z,t)+0.197+0.82*(travel-0.5),0.961+0.539*altitude+0.023*sin(t*16.0),z);
}
vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.29);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.064*bankAngle*sin(phase+0.37));
    vec2 yz = turn(vec2(film.y,0.947),-(0.214+0.033*sin(phase*2.0)));
    vec2 xz = turn(vec2(film.x,yz.y),0.021+0.019*cos(phase+0.71));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 37; g++) {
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
            // Four tapered faces converge at the finial.
            if (extent.x < 0.51) {
                for (int side = 0; side < 4; side++) {
                    float signX = 1.0-2.0*float(side%2);
                    vec3 n = vec3(signX,0.499*extent.x/extent.y,0.0);
                    if (side > 1) { n = vec3(0.0,0.499*extent.x/extent.y,signX); }
                    float den = dot(d,n);
                    float cut = (extent.x*0.5-dot(o,n))/(den+1e-8);
                    if (den < 0.0) { nearT = max(nearT,cut); } else { farT = min(farT,cut); }
                }
            }
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}


vec3 sun() { return normalize(vec3(0.347,0.437,1.0)); }

float transmission(vec3 p) {
    vec2 xy = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    ivec2 base = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec4 z = vec4(texelFetch(solarTex,base,0).x,texelFetch(solarTex,base+ivec2(1,0),0).x,
                  texelFetch(solarTex,base+ivec2(0,1),0).x,texelFetch(solarTex,base+ivec2(1,1),0).x);
    vec4 amount = smoothstep(vec4(-0.15),vec4(0.36),vec4(p.z)-z+vec4(0.29));
    float light = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    float border = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}



float floorAt(vec2 p) {
    vec2 pixel = clamp(p/0.084+vec2(319.5,85.5),vec2(0.0),vec2(638.999,510.999));
    ivec2 i = ivec2(floor(pixel));
    vec2 f = fract(pixel);
    return mix(mix(texelFetch(landTex,i,0).r,texelFetch(landTex,i+ivec2(1,0),0).r,f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0).r,texelFetch(landTex,i+ivec2(1,1),0).r,f.x),f.y);
}


float terrain(vec3 eye, vec3 ray, float limit) {
    // Bound the step by clearance and the steepest slip face. Close
    // to a crest, the hit tolerance keeps grazing rays from stalling.
    float d = 0.35;
    float last = 0.0;
    for (int k = 0; k < 512; k++) {
        if (eye.y+ray.y*d>6.93) { break; }
        d = min(d,min(38.0,limit));
        vec3 p = eye+ray*d;
        float h = p.y-floorAt(p.xz);
        if (h < 0.00119) {
            for (int i = 0; i < 7; i++) {
                float mid = (last+d)*0.5;
                vec3 pos = eye+ray*mid;
                if (pos.y > floorAt(pos.xz)) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit || d >= 38.0) { break; }
        last = d;
        d += max(0.004,h/(2.55+max(0.0,-ray.y)));
    }
    return 180.0;
}




// The near wall and the outer ejecta respond with opposite slopes.
vec3 impacts(vec2 q, float seed) {
    vec2 grid = floor(q);
    vec2 f = fract(q)-vec2(0.5);
    vec2 jitter = vec2(hashCell(grid+vec2(seed,0.0)),hashCell(grid+vec2(0.0,seed)));
    vec2 r = f-0.227*(jitter-vec2(0.5));
    float radius = 0.067+0.211*sq(jitter.x);
    float d = length(r)/radius;
    float edge = exp(-sq((d-1.0)*7.3));
    float bowl = 1.0-smoothstep(0.39,1.02,d);
    float slope = (0.071+bowl-edge*0.71)*dot(r,vec2(0.413,0.891))/radius;
    float fade = 1.0-smoothstep(1.07,1.37,d);
    return vec3(edge,bowl,slope)*fade;
}
vec2 kintsugiVoronoi(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    float d1 = 8.0;
    float d2 = 8.0;
    float cid = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 g = vec2(float(x), float(y));
            vec2 o = vec2(hashCell(i + g + vec2(3.1, 7.7)), hashCell(i + g + vec2(19.3, 11.9)));
            vec2 r = g + vec2(0.16) + 0.68 * o - f;
            float d = dot(r, r);
            if (d < d1) {
                d2 = d1;
                d1 = d;
                cid = hashCell(i + g + vec2(41.0, 13.0));
            } else if (d < d2) {
                d2 = d;
            }
        }
    }
    return vec2(sqrt(d2) - sqrt(d1), cid);
}

vec3 horizon(vec3 eye, vec3 ray, float t) {
    vec2 slope = ray.xy / max(0.15, ray.z);
    float h = max(0.0, ray.y);
    float radius = length(ray - sun());
    vec2 q = vec2(slope.x, 1.8 * slope.y) * 2.4 + vec2(0.26 * cos(t), 0.19 * sin(t));
    float vapor = fbm(q + vec2(fbm(q * 1.36) * 1.25));
    float edge = fbm(q * vec2(2.6, 8.3) + vec2(vapor * 1.54));
    float cloud = smoothstep(0.44, 0.80, vapor * 0.72 + edge * 0.34);

    vec3 color = mix(vec3(0.002, 0.005, 0.021), vec3(0.047, 0.111, 0.271), exp(-4.6 * h));
    color = mix(color, color * 0.38 + vec3(0.039, 0.117, 0.429) * (0.23 + 0.56 * edge) * exp(-4.0 * radius), cloud * 0.78);

    vec2 index = vec2(floor(382.0 * slope.x), floor(382.0 * slope.y));
    float seed = hashCell(index);
    vec2 site = fract(382.0 * slope) - vec2(0.5);
    float star = smoothstep(0.984, 1.0, seed) * exp(-16.0 * dot(site, site));
    color += vec3(0.58, 0.78, 1.08) * star * (0.68 + 0.32 * cos(t * 3.0 + seed * 93.0));

    vec3 moon = normalize(vec3(0.397,0.509,1.0));
    vec3 east = normalize(vec3(moon.z,0.0,-moon.x));
    vec3 north = cross(moon,east);
    vec2 orbit = vec2(dot(ray,east),dot(ray,north))/0.161;
    float edgeD = length(orbit);
    if (edgeD < 1.35) {
        float heightD = sqrt(max(0.0, 1.0 - min(1.0, dot(orbit, orbit))));
        vec3 moonN = vec3(orbit, heightD);
        float mariaNoise = fbm(orbit * 3.6 + vec2(0.22 * heightD));
        float craters = fbm(orbit * 11.5 - vec2(mariaNoise * 1.4));
        vec2 coords = orbit*1.031+vec2(0.11,-0.177)*heightD;
        vec3 scars = impacts(coords*6.3,3.0)+0.54*impacts(coords*17.0,19.0)+0.37*impacts(coords*51.0,37.0);
        float dust = noise2(coords*151.0);
        float upland = fbm(coords*34.91+vec2(0.73*craters));
        float mare = smoothstep(0.441,0.589,0.53*mariaNoise+0.311*craters+0.173*upland);
        vec3 lamp = normalize(vec3(0.317,0.83,0.419));
        float incidence = smoothstep(-0.37,0.891,dot(moonN,lamp)+(dust-0.5)*0.11+0.217*scars.z);
        float crust = dot(scars,vec3(0.33,-0.117,0.31))+0.13*dust+0.83*upland;
        float ejecta = max(0.0,sin(coords.x*31.0+upland*37.0))*smoothstep(0.571,0.721,craters);
        vec3 low = vec3(0.491,0.089,0.041);
        vec3 high = vec3(1.77,0.63,0.193);
        vec3 moonCol = mix(low,high,mare);
        moonCol *= max(0.017,0.339+crust+0.517*ejecta)*((0.133+1.511*incidence)*(0.41+0.63*smoothstep(-0.39,0.211,dot(lamp,moonN))));
        moonCol += vec3(2.31,1.111,0.411)*exp(-55.0*abs(edgeD-0.983))*incidence;
        float moonMask = (1.0 - smoothstep(0.986, 1.002, edgeD)) * (1.0 - 0.10 * cloud);
        color = mix(color, moonCol, moonMask);
        color += vec3(1.55, 0.58, 0.18) * 0.16 * exp(-7.5 * abs(edgeD - 1.0));
    }

    for (int j = 0;j<4;j++) {
        float u = float(j);
        float base = 0.189-0.039*u;
        float x = (eye.x+slope.x*(92.0-13.0*u))*0.137+u*3.47;
        float ridge = base+0.029-0.051*abs(sin(x+0.31*sin(x*1.831+u)))+0.019*sin(x*1.113+0.371*u);
        float light = smoothstep(-0.73,0.96,cos(x)+0.931*cos(x*1.831+0.371*u));
        vec3 sand = mix(vec3(0.002,0.004,0.039),vec3(0.047,0.093,0.417),light);
        sand += vec3(0.023,0.051,0.191)*exp(-abs(slope.y-ridge)*191.0);
        color = mix(color,sand,smoothstep(-0.0011,0.0011,ridge-slope.y));
    }
    return color;
}
vec3 ground(vec3 p, vec3 ray, float t, float sunlit) {
    vec2 d = vec2(0.081, 0.0);
    vec3 baseN = normalize(vec3(floorAt(p.xz - d) - floorAt(p.xz + d), 0.162, floorAt(p.xz - d.yx) - floorAt(p.xz + d.yx)));
    float field = fbm(p.xz * 1.45);
    float ripPhase = p.x*47.91+p.z*21.13+0.73*sin(t)+1.491*field+9.31*sin(p.x*1.071+p.z*0.73);
    float ripWave = sin(ripPhase)*(1.0-smoothstep(7.0,17.0,p.z));
    float ripSlope = cos(ripPhase)*(1.0-smoothstep(7.0,17.0,p.z));
    float fine = fbm(p.xz * 14.2);
    vec3 norm = normalize(baseN + vec3(ripSlope * 0.22, 0.0, ripSlope * 0.11));

    vec3 sandLight = normalize(vec3(0.371,0.29,0.791));
    float light = sat(dot(norm,sandLight))*sunlit;
    float facing = sat(dot(baseN,sandLight)*1.31);
    float horizonSlope = -1.0;
    for (int j = 0;j<7;j++) {
        float i = float(j);
        float stride = 0.173+0.101*i*i;
        float dune = floorAt(p.xz+stride*sandLight.xz);
        horizonSlope = max(horizonSlope,(dune-p.y)/stride);
    }
    float ambient = 1.0-smoothstep(0.21,0.61,horizonSlope);
    float crest = pow(sat(1.0-dot(baseN,-ray)),4.1);
    float glare = pow(max(0.0, dot(reflect(ray, norm), sun())), 18.0);
    vec3 deepDune = vec3(0.006, 0.018, 0.105);
    vec3 royalDune = vec3(0.038, 0.125, 0.520);
    vec3 soil = mix(deepDune, royalDune, sat(0.25 + 0.55 * smoothstep(0.24, 0.78, field) + 0.20 * ripWave));
    vec3 col = soil * (0.77 + 0.37 * fine * fine) * (0.39 + 1.37 * light) + vec3(0.047,0.131,0.47) * glare * fine * sunlit;

    float band = 0.59+0.311*sin(0.571*p.x-0.29*p.z+1.49*baseN.z);
    col *= 0.871+1.13*facing;
    col += vec3(0.061,0.091,0.361)*band*(0.537+0.477*ripWave)*(0.417+0.831*facing);
    col += (0.3+0.67*facing)*vec3(0.071,0.147,0.63)*crest*(0.37+0.311*ripWave);
    col *= 0.91+0.411*ambient;
    col += vec3(0.031,0.057,0.217)*(1.0-ambient)*crest;
    float riverPath = p.x - (1.311*sin(p.z*0.337+1.13)+2.53);
    float riverBand = exp(-sq(riverPath / 0.61));
    float dustNoise = noise2(p.xz * 18.5 + vec2(0.35 * sin(t), -0.65 * cos(t)));
    float spark = pow(sat(noise2(p.xz * 42.0 + vec2(dustNoise * 3.1, 0.45 * sin(t)))), 8.0);
    float coreDust = exp(-sq(riverPath / 0.291)) * (0.35 + 0.65 * dustNoise);
    col += vec3(0.089, 0.419, 2.97) * riverBand * (0.053 * coreDust + 0.019 * spark);
    float baseShade = 0.0;
    float bounce = 0.0;
    for (int j = 192; j<222; j++) {
        vec3 center = texelFetch(poseTex,ivec2(0,j),0).xyz;
        vec2 offset = p.xz-center.xz;
        if (abs(offset.y)>2.91 || abs(offset.x)>2.81) { continue; }
        float span = texelFetch(poseTex,ivec2(1,j),0).w;
        float along = max(0.0,-dot(offset,vec2(0.471,0.882)));
        float radial = length(offset+along*vec2(0.471,0.882));
        baseShade = max(baseShade,exp(-sq(radial/(span+0.093+along*0.117))-sq(along*0.67)));
        bounce += exp(-dot(offset,offset)*2.71);
    }
    col += vec3(0.079,0.037,0.017)*bounce;
    return col*(1.0-0.83*baseShade);
}


vec3 objectLight(vec3 p, vec3 ray, vec3 hit, float t, float sunlit) {
    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex, ivec2(0, i), 0);
    vec4 u = texelFetch(poseTex, ivec2(1, i), 0);
    vec4 v = texelFetch(poseTex, ivec2(2, i), 0);
    vec4 w = texelFetch(poseTex, ivec2(3, i), 0);
    vec3 rel = p - origin.xyz;
    vec3 q = vec3(dot(u.xyz, rel), dot(v.xyz, rel), dot(w.xyz, rel));
    vec3 size = vec3(u.w, v.w, w.w);
    float key = origin.w;

    vec3 edge = size - abs(q);
    vec3 normal = u.xyz * sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz * sign(q.y); }
    if (edge.z < min(edge.x, edge.y)) { normal = w.xyz * sign(q.z); }
    if (key > 40.0) {
        float taperSlope = 0.499 * size.x / max(0.01, size.y);
        if (abs(q.x) >= abs(q.z)) {
            normal = normalize(u.xyz * sign(q.x) + v.xyz * taperSlope);
        } else {
            normal = normalize(w.xyz * sign(q.z) + v.xyz * taperSlope);
        }
    }

    float d = hit.x;
    float aa = max(0.001,d/max(151.0,resolution.y));
    vec2 tile = vec2(q.x+0.31*q.z,q.z+q.y)+vec2(key*0.731,key*0.171);
    float warp = fbm(tile*2.8);
    vec2 uv = tile*1.391+vec2(0.49*warp,-0.45*warp);
    vec2 vor = kintsugiVoronoi(uv);
    float grain = mix(noise2(tile*97.0),0.47,smoothstep(2.49,8.931,d));
    float fine = fbm(tile*7.17);
    if (key>40.0) {
        vec2 facUV = vec2(q.x+q.z,q.y*0.97);
        float scar = fbm(facUV*6.7);
        vec2 fVor = kintsugiVoronoi(facUV*11.0+vec2(1.79*scar));
        float fac = (fVor.y-0.5)*0.47+(scar-0.5)*1.23;
        vec3 goldN = normalize(normal+fac*u.xyz+w.xyz*(warp-0.5)*0.71+v.xyz*(fine-0.5)*0.71);
        vec3 refl = reflect(ray,goldN);
        vec3 sunDir = normalize(vec3(0.017,0.317,-0.961));
        float spec = pow(sat(dot(refl,sunDir)),39.0);
        float broad = smoothstep(0.131,0.95,dot(goldN,sunDir));
        float stripe = sq(sat(1.0-abs(refl.x+0.37*refl.z)*2.471));
        float sheen = 0.16+0.81*sat(dot(normal,sunDir));
        vec3 col = mix(vec3(0.011,0.003,0.001),vec3(1.57,0.597,0.081),broad*sheen);
        col *= (0.67+0.51*sunlit)*(0.131+1.09*scar);
        col += vec3(3.73,1.99,0.611)*(stripe*(0.29+fVor.y)*sheen+spec);
        float fill = sat(dot(goldN,normalize(vec3(-0.761,0.317,-0.59))));
        float creased = sq(sat(0.317+1.11*scar+0.41*(fVor.y-0.53)));
        col += vec3(0.331,0.117,0.049)*sq(fill)*creased*sat(-normal.x);
        col += vec3(0.13,0.19,0.41)*sat(refl.y)*0.171;
        col *= 0.089+0.497*abs(normal.z);
        float seams = exp(-sq(fVor.x*15.0));
        float bruise = smoothstep(0.33,0.76,0.53*warp+0.47*scar);
        float streak = smoothstep(0.41,0.77,0.31*scar+0.69*fVor.y);
        col *= 0.231+0.931*bruise+0.431*streak;
        col *= (1.0-0.319*seams+0.731*(fVor.y-0.5));
        col += vec3(0.611,0.331,0.113)*pow(sat(1.0-abs(dot(ray,normal))),3.7);
        float point = smoothstep(0.411,0.993,q.y/size.y);
        float rivermark = smoothstep(0.0,0.43,0.43+q.y/size.y+0.71*(scar-0.5));
        col *= 0.47+0.53*rivermark;
        col += vec3(3.31,1.97,1.49)*point*point*sat(-normal.z);
        if (key>41.5) {
            float contact = smoothstep(-0.023,0.531,p.y-floorAt(p.xz));
            col = col*(0.23+0.77*contact)+vec3(0.011,0.021,0.071)*(1.0-abs(normal.z));
        }
        return mix(col,vec3(0.79,0.411,0.121)*sheen,smoothstep(11.0,29.0,d));
    }
    float fissure = 1.0-smoothstep(0.0,0.021+aa,vor.x);
    float secondary = 1.0-smoothstep(0.0,0.029+aa,kintsugiVoronoi(uv*3.1+vec2(fine*0.713)).x);
    float metal = sat(fissure+0.319*secondary)*mix(0.173,0.931,grain)*exp(-0.0029*d*d);
    float calcite = smoothstep(0.667,0.763,0.43*fine+0.57*vor.y)*smoothstep(0.327,0.679,warp);
    float pyrite = smoothstep(0.819,0.94,grain)*0.49;
    vec3 stone = mix(vec3(0.001,0.003,0.029),vec3(0.011,0.091,0.797),sat(0.29+0.61*(vor.y-0.35)+1.41*(fine-0.421)));
    stone = mix(stone,vec3(0.471,0.417,0.37)*(0.611+0.631*grain),calcite);
    stone *= 0.47+0.61*grain+0.39*warp;
    vec3 stoneN = normalize(normal+vec3(grain-0.5,fine-0.5,warp-0.5)*0.311);
    float illum = 0.471+0.21*sunlit+0.43*sat(stoneN.y);
    float sheen = pow(sat(dot(reflect(ray,stoneN),sun())),7.0);
    float lateral = smoothstep(0.71,1.0,abs(dot(normal,u.xyz)));
    float fillet = exp(-sq(max(edge.y,edge.z)/(0.012+0.43*aa)));
    float rim = exp(-sq((q.y-size.y)/(0.013+0.39*aa)))*exp(-sq((q.z+size.z)/(0.027+0.39*aa)));
    vec3 gold = vec3(2.311,1.119,0.191)*(0.23+grain*0.91+0.931*sheen*sunlit);
    vec3 col = stone*illum+vec3(0.117,0.091,0.171)*sheen;
    col = mix(col,gold,sat(metal+pyrite*0.37));
    col += vec3(0.931,0.671,0.411)*rim*(0.241+0.69*grain);
    col += vec3(0.231,0.271,0.413)*fillet*0.391;
    col += vec3(0.071,0.037,0.019)*lateral;
    float goldEdge = smoothstep(0.953,1.0,abs(q.x/size.x));
    lateral = max(lateral,goldEdge);
    vec3 farStone = mix(vec3(0.02,0.061,0.197),vec3(0.029,0.039,0.099),lateral);
    farStone += vec3(0.211,0.117,0.047)*goldEdge*smoothstep(0.47,0.97,q.y/size.y);
    return mix(col,farStone,smoothstep(9.0,31.0,d));
}
vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float land) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.013*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(0.003,0.017,0.097)*(0.5+vapor),path);

    float fade = smoothstep(53.0,93.0,depth);
    if (land>0.0) { fade = smoothstep(28.0,37.0,depth); }
    if (fade > 0.0 && depth < 179.0) { color = mix(color,horizon(eye,ray,t)*(1.0-path)+path*vec3(0.003,0.017,0.097)*(0.5+vapor),fade); }
    return color;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec3 hit = trace(eye,ray,180.0);
    float landT = terrain(eye,ray,hit.x);
    float depth = min(hit.x,landT);
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (landT < hit.x) {
        color = ground(p,ray,t,transmission(p));
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    float land = 1.0-step(hit.x,landT);
    return vec4(mist(eye,ray,color,depth,t,land),depth);
}

void main() { fragColor = draw(v_texCoord); }

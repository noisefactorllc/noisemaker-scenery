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
uniform float traffic;
uniform float wave;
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




vec3 camera() {
    float t = 6.28318530718*fract(time);
    return vec3(0.79*(travel-0.5),1.32+0.32*altitude+0.071*wave*sin(5.0*t),0.71*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float t = 6.28318530718*fract(time);
    film = turn(film,wave*(0.014*sin(3.0*t)+0.007*cos(7.0*t)));
    vec2 yz = turn(vec2(film.y,0.879),-(0.109+0.012*wave*cos(5.0*t)));
    vec2 xz = turn(vec2(film.x,yz.y),0.113*(travel-0.5)-0.031);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 sun() { return normalize(vec3(0.945,0.145,1.0)); }

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 35; g++) {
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
                if (g >= 26 && g < 32) {
                    int part = (i-312)%24;
                    if (part <= 7) {
                        // Clip the four corners of the hull and passenger decks.
                        // The same planes cut primary, reflected and solar rays.
                        float run = 0.22;
                        float rake = 0.56;
                        if (part < 2) { run = 1.22; rake = 0.69; }
                        for (int j = 0; j < 4; j++) {
                            vec2 signs = vec2(1.0-2.0*float(j%2),1.0-2.0*float(j/2));
                            vec2 wall = signs*vec2(rake,1.0);
                            float depth = dot(wall,d.xz);
                            float gap = dot(vec2(rake,1.0),extent.xz)-rake*run-dot(wall,o.xz);
                            if (depth < 0.0) { nearT = max(nearT,gap/min(-0.00000001,depth)); }
                            else { farT = min(farT,gap/max(0.00000001,depth)); }
                        }
                        if (nearT >= min(farT,best.x)) { continue; }
                    }
                }
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}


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




vec3 tap(vec2 p) {
    vec2 coord = p-vec2(0.0,(2.14/3.14)*max(p.y-18.0,0.0));
    vec2 st = clamp(coord/0.045+vec2(447.5,47.5),vec2(0.0),vec2(894.999,766.999));
    ivec2 i = ivec2(st);
    vec2 f = fract(st);
    vec3 a = texelFetch(landTex,i,0).xyz;
    vec3 b = texelFetch(landTex,i+ivec2(1,0),0).xyz;
    vec3 c = texelFetch(landTex,i+ivec2(0,1),0).xyz;
    vec3 d = texelFetch(landTex,i+ivec2(1,1),0).xyz;
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

float sea(vec3 eye, vec3 ray, float limit) {
    if (ray.y > -0.0001) { return 180.0; }
    float head = (eye.y-0.367)/(-ray.y);
    float stop = min(limit,(eye.y+0.222)/(-ray.y));
    if (head >= stop) { return 180.0; }
    if (ray.z*head+eye.z > 61.0) {
        float dFar = (eye.y-0.049)/(-ray.y);
        if (dFar < limit) { return dFar; }
        return 180.0;
    }
    float last = head;
    float d = head;
    for (int i = 0; i < 41; i++) {
        vec3 p = eye+ray*d;
        float h = p.y-tap(p.xz).x;
        if (h <= 0.0) {
            for (int k = 0; k < 6; k++) {
                float mid = 0.5*(last+d);
                vec3 q = eye+ray*mid;
                if (q.y > tap(q.xz).x) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= stop) { break; }
        last = d;
        d = min(stop,d+max((stop-head)/39.0,h*0.55));
    }
    return 180.0;
}

vec3 horizon(vec3 eye, vec3 ray, float t) {
    vec2 dir = ray.xy/max(0.15,ray.z);
    float py = max(0.0,dir.y);
    vec2 flow = vec2(0.21*sin(t),0.12*cos(t));
    vec2 uv = dir*vec2(3.1,7.1)+flow;
    float cloud = fbm(uv+vec2(0.51*noise2(uv*2.17+flow)));
    float shade = fbm(uv*vec2(1.91,3.6)+vec2(2.31,0.7)*cloud);
    float wisps = noise2(vec2(uv.x*6.9,uv.y*21.0+6.81*cloud));
    float glow = exp(-3.74*length(ray-sun()));
    float west = smoothstep(-0.87,1.09,dir.x);
    float sunset = exp(-3.26*py)*west;
    vec3 sky = mix(vec3(0.32,0.31,0.39),vec3(0.026,0.132,0.33),smoothstep(0.015,0.43,py));
    sky += vec3(1.93,0.401,0.062)*sq(sunset)+vec3(2.1,0.78,0.13)*glow;
    float mask = smoothstep(0.36,0.72,0.67*cloud+0.39*shade+0.12*wisps);
    float edge = smoothstep(0.17,0.72,shade+0.21*wisps-0.14*cloud);
    vec3 cloudTint = mix(vec3(0.058,0.122,0.248),vec3(0.33,0.115,0.152),sunset+0.26*west);
    cloudTint += vec3(2.85,0.654,0.124)*(0.21*west+1.53*glow)*sq(edge);
    sky = mix(sky,cloudTint,mask*0.79);
    sky += vec3(3.01,0.83,0.072)*glow*glow*glow*(0.29+0.54*(1.0-mask)+0.33*wisps);
    if (dir.y > 0.294 || ray.z < 0.09) { return sky; }
    // Several shorelines slide separately, including the reflected view.
    for (int j = 0; j < 3; j++) {
        float k = float(j);
        float z = 113.0-23.0*k;
        vec2 p = eye.xy+dir*(z-eye.z);
        float x = 0.456*p.x+11.1*k;
        float id = floor(x);
        float f = fract(x)-0.5;
        float seed = hashCell(vec2(id,k));
        float district = exp(-sq(0.043*p.x))+0.36*exp(-sq(0.035*p.x-1.03));
        float top = 1.65+(0.67+district*1.03)*sq(seed)*(14.0-4.24*k);
        float shoulder = smoothstep(0.16,0.49,abs(f));
        float roof = top-0.65*shoulder;
        float spire = (1.0-smoothstep(0.003,0.041,abs(f)))*step(0.71,seed);
        float base = 0.81+noise2(vec2(x*0.22,k))*1.52;
        float facade = step(abs(f),0.321+0.164*hashCell(vec2(id,6.7+k)));
        float h = mix(base,roof+2.47*spire,facade);
        if (p.y > h) { continue; }
        vec2 w = vec2(6.0*x+0.5,2.87*p.y+10.0*k);
        float resident = hashCell(floor(w));
        float floorLit = hashCell(vec2(id,floor(w.y)));
        float windowLight = smoothstep(0.51,0.83,resident+0.37*floorLit);
        vec2 cut = abs(fract(w)-vec2(0.5));
        float pane = (1.0-smoothstep(0.083,0.49,cut.x))*(1.0-smoothstep(0.04,0.46,cut.y));
        vec3 bulb = mix(vec3(2.51,1.42,0.57),vec3(1.57,2.17,3.12),step(0.76,floorLit));
        vec3 dark = mix(vec3(0.022,0.034,0.066),vec3(0.153,0.149,0.182),0.76-0.31*k);
        dark *= 0.44+0.57*seed+0.29*step(-0.21,f);
        dark += vec3(0.72,0.223,0.07)*glow*sq(sat(1.0+f))*0.43;
        float reflection = exp(-sq((p.y-0.71)*2.9));
        vec3 shore = vec3(1.85,0.77,0.193)*reflection*sq(resident);
        sky = dark+bulb*windowLight*pane*(0.08+0.265*seed)*step(p.y,roof)+shore;
        sky += vec3(2.9,0.33,0.037)*spire*exp(-sq(5.07*(p.y-h)));
    }
    // Shells are cut from a fan of curved roofs at different depths.
    if (dir.x < -0.14 && dir.x > -0.91 && dir.y < 0.18) {
        for (int i = 0; i < 5; i++) {
            float k = float(i);
            vec2 p = eye.xy+dir*(52.0-1.77*k-eye.z);
            float x = p.x+28.5-2.58*k;
            float level = p.y-0.96;
            float size = 2.39+3.82*exp(-sq(0.48*(k-2.0)));
            float y = level/size;
            float turnSide = 1.0-2.0*step(2.5,k);
            float lobe = x*turnSide/size;
            float heel = -0.83+0.78*y-0.16*y*y;
            float lip = 0.68-0.91*y*y;
            float width = lip-heel;
            float span = (lobe-heel)/max(0.02,width);
            if (y >= 0.0 && y < 1.0 && span > 0.0 && span < 1.0) {
                float rib = sat(0.71+0.28*cos(41.0*span+2.8*y));
                float light = smoothstep(0.1,0.52,span)*(1.0-0.57*smoothstep(0.57,0.81,span));
                float glint = exp(-57.0*abs(1.0-span));
                vec3 porcelain = mix(vec3(0.089,0.117,0.171),vec3(0.96,0.864,0.77),light);
                sky = porcelain*(0.65+0.49*rib)+glint*vec3(1.97,1.12,0.51);
                float cove = 0.75*sq(sat(1.0-2.64*(1.0-span)));
                float glass = (1.0-smoothstep(0.18+cove,0.23+cove,y))*smoothstep(0.06,0.32,span);
                sky = mix(sky,vec3(0.023,0.027,0.046)+vec3(0.37,0.14,0.041)*exp(-sq(23.0*(y-cove-0.177))),glass);
            }
            if (abs(x) < 3.62 && p.y <= 0.96 && p.y >= 0.0) {
                float windowLight = step(0.34,fract(p.x*2.37))*smoothstep(0.31,0.73,p.y);
                sky = vec3(0.041,0.033,0.041)+vec3(1.51,0.62,0.152)*windowLight;
            }
        }
    }
    return sky;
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
    vec3 st = q / max(size, vec3(0.001));
    float key = origin.w;

    vec3 edge = size - abs(q);
    vec3 normal = u.xyz * sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz * sign(q.y); }
    if (edge.z < min(edge.x, edge.y)) { normal = w.xyz * sign(q.z); }

    float rake = 0.56;
    float run = 0.22;
    if (i >= 312 && i < 384 && (i-312)%24 < 2) { run = 1.22; rake = 0.69; }
    if (i >= 312 && i < 384 && (i-312)%24 <= 7 && edge.x*rake+edge.z-rake*run < 0.00037) {
        normal = normalize(rake*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    vec2 face = vec2(q.x + q.z, q.y);
    float grit = fbm(face * 8.4);
    float ndl = sat(dot(normal, sun()));
    float rim = pow(1.0 - sat(dot(-ray, normal)), 3.0);
    vec3 sunsetWarm = vec3(1.95, 0.72, 0.22);
    vec3 bulb = vec3(3.15, 1.32, 0.34);

    if (key < 2.5) {
        float longAxis = q.y;
        float crossAxis = q.x+q.z;
        if (key == 0.0) { longAxis = p.x*0.851024+p.z*0.525126; crossAxis = q.z; }
        vec2 plate = vec2(longAxis*3.2,12.0*crossAxis);
        vec2 bolt = fract(plate)-vec2(0.5);
        float stud = exp(-31.0*dot(bolt,bolt));
        float web = abs(abs(st.x)-0.82);
        float seam = 1.0-smoothstep(0.025,0.09,web);
        float scuff = noise2(plate*vec2(0.64,2.95));
        vec3 steel = mix(vec3(0.013,0.022,0.043),vec3(0.084,0.088,0.093),grit);
        steel *= (0.69+0.81*scuff)*(0.51+1.7*ndl*sunlit);
        steel += sunsetWarm*(0.18*ndl*sunlit+0.115*rim)*(0.39+0.76*grit);
        steel += (0.122*seam+0.087*stud)*(0.44+0.69*scuff)*vec3(1.0,0.7,0.41);
        if (key == 0.0 || key == 0.5) {
            float uBridge = dot(p.xz-vec2(0.0,15.94),vec2(0.851024,0.525126));
            float panel = abs(fract(uBridge*1.4285714)-0.5);
            steel *= 0.41+0.59*smoothstep(0.01,0.088,panel);
            float xBrace = abs(fract(2.0*uBridge+0.62*q.z)-0.5);
            steel += vec3(0.06,0.041,0.025)*smoothstep(0.42,0.49,xBrace);
            float span = abs(fract(uBridge/2.8+0.5)-0.5);
            float dr = sq(2.8*span)+sq((p.y-6.72)*1.6);
            if (key == 0.5) {
                float chase = sq(sq(sat(cos(0.72*uBridge-2.0*t+traffic*3.0))));
                steel += bulb*(0.59+0.41*chase)*(11.1*exp(-126.0*dr)+0.42*exp(-6.1*dr));
            }
        }
        return steel;
    }
    if (key < 3.0) {
        float course = p.y*2.8;
        vec2 tile = vec2(1.61*face.x+0.5*floor(course),course);
        vec2 grout = abs(fract(tile)-vec2(0.5));
        float slab = 1.0-smoothstep(0.43,0.49,max(grout.x,grout.y));
        float lit = exp(-2.4*abs(6.2-p.y));
        return vec3(0.176,0.145,0.124)*(0.4+0.52*slab+0.56*grit)*(0.47+1.31*ndl)+vec3(0.81,0.34,0.091)*lit*sat(1.0-0.72*abs(st.z));
    }
    if (key == 7.5) { return vec3(4.53,1.97,0.399)*(0.24+0.76*smoothstep(0.0,0.31,1.0-min(abs(st.x),abs(st.z)))); }
    if (key == 7.0) { return vec3(12.0,6.5,3.76); }
    if (key == 8.0) { return vec3(6.4,0.09,0.043); }
    if (key == 9.0) { return vec3(0.044,4.9,1.23); }
    if (key == 6.0) { return vec3(0.027,0.082,0.086)*(0.54+ndl+grit); }
    if (key == 6.5) { return mix(vec3(0.019,0.031,0.049),vec3(0.65,0.32,0.18),1.0-smoothstep(0.18,0.27,abs(st.y-0.3))); }
    // Heritage emerald-and-cream harbor ferries (keys 3.0, 4.0, 5.0)
    if (key == 3.0) {
        // Deep glossy heritage emerald hull with dark anti-fouling boot-top, cream rub-rail & brass portholes
        float bootTop = 1.0 - smoothstep(-0.62, -0.32, st.y);
        float creamStripe = smoothstep(0.56, 0.72, st.y);
        float porthole = (1.0 - smoothstep(0.11, 0.19, length(vec2(fract(q.x * 1.15) - 0.5, (st.y - 0.12) * 1.6))));
        vec3 hullCol = mix(vec3(0.012, 0.115, 0.088), vec3(0.018, 0.022, 0.032), bootTop);
        hullCol = mix(hullCol, vec3(0.68, 0.56, 0.34), creamStripe);
        hullCol *= (0.45 + 0.85 * ndl + 0.45 * grit);
        float glint = pow(sat(dot(reflect(ray,normal),sun())),12.0);
        hullCol += sunsetWarm*(0.087*rim+0.26*glint);
        float ring = abs(length(vec2(fract(q.x*2.23)-0.5,(st.y-0.018)*0.93))-0.111);
        hullCol += vec3(0.58,0.37,0.13)*exp(-sq(19.0*ring));
        return hullCol*(1.0-0.68*porthole);
    }
    if (key == 4.0 || key == 4.5) {
        // Warm cream passenger cabin with finely mullioned glowing golden saloon windows & cozy interior depth
        float winBand = (1.0 - smoothstep(0.54, 0.72, abs(st.y))) * smoothstep(0.06, 0.15, abs(fract(q.x * 2.42) - 0.5));
        float endWindow = (1.0 - smoothstep(0.52, 0.72, abs(st.y))) * smoothstep(0.08, 0.18, abs(fract(q.z * 1.45) - 0.5));
        float paneMask = mix(winBand, endWindow, step(edge.x, edge.z));
        float bayId = hashCell(vec2(floor(q.x * 2.42) + float(i) * 3.0, float(i)));
        float interiorWarm = 0.046 + 0.67 * sq(bayId) + 0.083 * (1.0 - abs(st.y));
        vec3 creamSiding = vec3(0.58, 0.50, 0.38) * (0.45 + 0.75 * ndl + 0.30 * grit);
        vec3 saloonGlow = vec3(2.48, 1.24, 0.43) * interiorWarm * (0.72 + 0.38 * grit);
        float glazing = (q.x+q.z)*4.84;
        float mullion = smoothstep(0.009,0.069,abs(fract(glazing)-0.5));
        float silhouette = 1.0-smoothstep(0.35,0.74,abs(fract(glazing*0.32+0.17*bayId)-0.5)+0.69*abs(st.y+0.5));
        vec3 room = saloonGlow*mullion*(1.0-0.87*silhouette);
        if (key == 4.5) { room *= vec3(0.082,0.12,0.18); }
        return mix(creamSiding*0.71,room,paneMask);
    }
    // White-painted upper deck overhangs, railings & wheelhouse trim catching golden sunset light
    vec3 trimCol = vec3(0.68, 0.62, 0.50) * (0.31 + 0.46 * ndl + 0.26 * grit) + sunsetWarm * 0.12 * rim;
    return trimCol + bulb * 0.068 * smoothstep(0.6, 1.0, -normal.y);
}


vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {

    vec2 slope = ray.xy/max(0.14,ray.z);
    vec2 windUV = vec2(cos(t),sin(t));
    float vapor = noise2(slope*vec2(9.1,17.0)+windUV*0.32);
    float path = 1.0-exp(-min(depth,52.0)*0.012*(0.22+veil)*(0.56+0.84*vapor));
    vec3 color = mix(col,vec3(0.14,0.13,0.16)*(0.5+vapor),path);

    return color;
}



// The quay and its hardware share a local vertical section. Coils sit
// on the flared foot of the casting and unwind along the stone coping.
vec3 mooring(vec3 p) {
    vec2 q = p.xz-vec2(-2.11,3.42);
    return vec3(dot(q,vec2(0.773643,0.633622)),p.y-0.555,dot(q,vec2(-0.633622,0.773643)));
}
float postProfile(vec3 p) {
    float x = length(p.xz);
    float hub = length(vec2(max(0.0,x-0.226),p.y-0.513))-0.072;
    float foot = length(vec2(max(0.0,x-0.267),p.y-0.036))-0.038;
    float throat = 0.178+0.064*smoothstep(0.32,0.53,p.y)+0.047*(1.0-smoothstep(0.03,0.21,p.y));
    float stem = max(x-throat,abs(p.y-0.272)-0.24);
    return min(min(hub,foot),stem);
}
float hawser(float z) {
    float s = max(0.0,-z);
    return 0.258-0.51*smoothstep(0.13,1.71,s)+0.093*sin(4.41*s)*smoothstep(0.0,0.57,s);
}
vec2 coil(vec3 p) {
    float r = length(p.xz);
    float h = p.y-0.131;
    float lower = length(vec2(r-0.258,h));
    float upper = length(vec2(r-0.239,h-0.111));
    float phase = atan(p.z,p.x+0.0000001);
    float angle = atan(h,r-0.258+0.0000001);
    if (upper < lower) { angle = atan(h-0.111,r-0.239+0.0000001); }
    float path = 16.0*phase;
    float uncoil = length(vec2(p.x-hawser(p.z),p.y-0.057-0.074*exp(-sq(p.z*1.7))));
    float dist = min(lower,upper);
    if (p.z < 0.0 && uncoil < dist) {
        dist = uncoil;
        angle = atan(p.y-0.057-0.074*exp(-sq(p.z*1.7)),p.x-hawser(p.z)+0.0000001);
        path = 62.0*p.z;
    }
    float strand = 3.0*angle-path;
    return vec2(dist-0.052-0.0063*cos(strand),strand);
}
vec2 iron(vec3 p) {
    float post = postProfile(p);
    vec2 rope = coil(p);
    if (rope.x < post) { return vec2(rope.x,4.0); }
    return vec2(post,3.0);
}
vec2 berth(vec3 eye, vec3 ray, float limit) {
    vec2 hit = vec2(limit,0.0);
    vec3 aim = vec3(0.773643,0.0,0.633622);
    float dist = dot(eye,aim)-1.25*aim.x;
    float v = dot(ray,aim);
    if (ray.y < -0.001) {
        float deck = (0.555-eye.y)/ray.y;
        if (deck > 0.0 && deck < limit && dist+v*deck < 0.0) { hit = vec2(deck,1.0); }
    }
    if (v < -0.001 && dist >= 0.0) {
        float wall = -dist/v;
        if (wall < hit.x && eye.y+ray.y*wall < 0.555) { hit = vec2(wall,2.0); }
    }
    if (ray.y > -0.0001) { return hit; }
    vec3 o = mooring(eye);
    vec3 d = vec3(v,ray.y,dot(ray.xz,vec2(-0.633622,0.773643)));
    if (abs(d.x) < 0.54 && d.z > 0.41) {
        // Intersect the barrel and cap before marching the close hardware.
        float inv = 1.0/max(0.001,dot(d.xz,d.xz));
        float top = (0.57-o.y)/d.y;
        for (int j = 1; j <= 15; j++) {
            vec2 axis = vec2(0.17,2.09*float(j));
            vec2 w = o.xz-axis;
            float mid = -dot(d.xz,w)*inv;
            vec2 near = w+d.xz*mid;
            float disc = 0.015625-dot(near,near);
            if (disc < 0.0) { continue; }
            float halfSpan = sqrt(disc*inv);
            float enter = max(top,mid-halfSpan);
            if (enter < hit.x && enter < mid+halfSpan) { hit = vec2(enter,5.0); }
        }
    }
    vec3 m = (vec3(0.0,0.29,-1.28)-o)/(d+vec3(0.0000001));
    vec3 s = vec3(0.41,0.308,1.64)/abs(d+vec3(0.0000001));
    vec3 nearT = m-s;
    vec3 farT = m+s;
    float a = max(nearT.x,max(nearT.y,nearT.z));
    float end = min(hit.x,min(farT.x,min(farT.y,farT.z)));
    for (int i = 0; i < 54; i++) {
        if (a >= end) { break; }
        vec2 k = iron(o+d*a);
        if (k.x < 0.00044) { return vec2(a,k.y); }
        a += 0.68*k.x;
    }
    return hit;
}
vec3 dock(vec3 p, vec3 ray, float tag, float t) {
    vec3 q = mooring(p);
    if (tag > 4.5) {
        vec3 x = vec3(q.x-0.17,q.y,q.z-2.09*round(q.z/2.09));
        float cap = smoothstep(0.552,0.57,q.y);
        float lip = exp(-sq(62.0*(q.y-0.491)))+exp(-sq(44.0*(q.y-0.052)));
        float flash = pow(sat(0.97+6.4*x.x+2.9*x.z),5.0);
        return (vec3(0.013,0.021,0.034)+vec3(0.165,0.081,0.027)*flash+vec3(0.177,0.124,0.095)*lip)*(0.61+noise2(x.xy*32.0))+cap*vec3(0.27,0.34,0.46);
    }
    if (tag > 2.5) {
        vec2 h = vec2(0.0014,0.0);
        vec3 grad = vec3(iron(q+h.xyy).x-iron(q-h.xyy).x,iron(q+h.yxy).x-iron(q-h.yxy).x,iron(q+h.yyx).x-iron(q-h.yyx).x);
        float pits = fbm(q.xz*46.7+q.yy*41.0);
        float flake = noise2(q.xy*126.0+q.zy*108.0);
        vec3 local = normalize(grad+vec3(pits-0.48,flake-0.47,pits-0.39)*0.0017);
        vec3 n = vec3(0.773643*local.x-0.633622*local.z,local.y,0.633622*local.x+0.773643*local.z);
        float rim = sq(1.0-sat(-dot(n,ray)));
        vec3 r = reflect(ray,n);
        float lit = sat(0.047+dot(n,sun()));
        float ao = smoothstep(-0.091,0.25,q.y);
        float glint = exp(-4.6*abs(r.y-0.23))*sat(r.x+0.48);
        if (tag > 3.5) {
            float twist = coil(q).y;
            float fibre = 0.73+0.44*cos(twist)+0.096*cos(11.0*twist+2.4*flake);
            vec3 hemp = vec3(0.43,0.239,0.105)*fibre*(0.5+0.73*flake);
            return hemp*(vec3(0.56,0.59,0.72)*sat(0.61+n.y)+vec3(2.42,1.34,0.42)*lit)+rim*vec3(0.23,0.127,0.081);
        }
        float leak = noise2(q.xz*30.7+q.yy*2.73);
        float rust = smoothstep(0.48,0.69,0.48*pits+0.43*leak+0.14*flake);
        vec3 base = mix(vec3(0.012,0.018,0.029),vec3(0.215,0.06,0.021),rust*(0.41+0.6*flake));
        vec3 env = vec3(0.063,0.113,0.21)*sat(0.35+r.y)*ao+vec3(1.23,0.61,0.24)*glint*ao;
        vec3 col = base*(0.27+1.76*lit+0.43*ao)+env*(0.54-0.41*rust)*(0.41+0.74*rim);
        return col+vec3(2.82,0.96,0.21)*sq(lit)*rim;
    }
    vec2 uv = q.xz;
    if (tag > 1.5) { uv.x = p.y; }
    vec2 tile = uv*vec2(2.08,1.37);
    tile.y += floor(tile.x)*0.5;
    vec2 f = abs(fract(tile)-vec2(0.5));
    float gap = smoothstep(0.468,0.496,max(f.x,f.y));
    float grain = fbm(uv*37.0);
    float wet = smoothstep(0.31,0.69,fbm(uv*2.1)+0.16*grain);
    vec3 stone = vec3(0.091,0.056,0.036)*(0.32+0.77*grain+0.54*hashCell(floor(tile)));
    vec3 n = normalize(vec3(0.069*(grain-0.46),1.0,0.082*(wet-0.55)));
    vec3 r = reflect(ray,n);
    float fade = smoothstep(0.253,0.53,length(q.xz));
    float contact = length(vec2(q.x-hawser(q.z),max(q.z,0.0)));
    float lamp = noise2(vec2(39.0*r.x+11.0*r.z,3.7*p.y));
    vec3 sheen = vec3(0.093,0.153,0.27)+vec3(2.67,0.96,0.27)*pow(lamp,9.0)*smoothstep(0.27,0.72,noise2(uv*3.1));
    vec3 col = stone+sheen*(0.16+1.084*wet)*sq(1.0-abs(ray.y))*step(tag,1.1);
    return col*(1.0-gap*0.89)*(0.22+0.78*fade)*smoothstep(0.0,0.118,contact);
}

// Foliage is integrated only within the rounded crown intervals.
// A stem fixed to the promenade carries each wind-swept cluster.
vec3 trees(vec3 eye, vec3 ray, float depth, float t, vec3 color) {
    if (ray.x > -0.39 || depth < 11.0 || ray.y > 0.34 || ray.y < -0.136) { return color; }
    vec3 col = color;
    for (int i = 4; i >= 0; i--) {
        float k = float(i);
        vec3 foot = vec3(-10.54,0.555,12.49)+vec3(-0.633622,0.0,0.773643)*(k*2.86);
        vec3 rel = eye-foot;
        float h = 2.42+0.52*sin(k*4.41);
        float l = -dot(rel.xz,ray.xz)/max(dot(ray.xz,ray.xz),0.01);
        vec3 p = rel+l*ray;
        if (l < depth && p.y > 0.0 && p.y < h && length(p.xz) < 0.115-0.023*p.y) { col = vec3(0.015,0.019,0.021); }
        vec3 center = vec3(0.14,h,0.01);
        float along = dot(center-rel,ray);
        vec3 mid = rel+along*ray-center;
        float chord = 2.79-dot(mid,mid);
        if (chord < 0.001 || along-sqrt(chord) > depth) { continue; }
        for (int j = 0; j < 7; j++) {
            float v = 0.88-0.295*float(j);
            float off = sqrt(chord)*v;
            if (along+off > depth) { continue; }
            vec3 q = mid+off*ray;
            vec2 leaves = q.xy+q.z*vec2(0.31,-0.49)+vec2(17.1*k+0.043*sin(t+q.y),0.0);
            float branch = 0.76*noise2(leaves*2.39)+0.32*noise2(leaves*18.1);
            float density = 1.18-length(q*vec3(0.87,1.14,1.0))+1.39*(branch-0.51);
            float tip = sat(0.14+0.44*(q.x+q.y)+0.23*v);
            vec3 leaf = mix(vec3(0.006,0.017,0.022),vec3(0.43,0.211,0.038),sq(tip)*branch);
            col = mix(col,leaf,smoothstep(0.041,0.214,density));
        }
    }
    return col;
}

// Place the diffraction lobes at the lamp locations so a crossing
// girder can occlude the entire source before it spreads on the lens.
vec3 sparks(vec3 eye, vec3 ray, float depth) {
    if (ray.y < -0.055) { return vec3(0.0); }
    vec3 lamp = vec3(0.0);
    for (int i = 4; i < 16; i++) {
        float s = (float(i)-8.0)*2.8;
        vec3 delta = vec3(0.851024*s+1.195,6.718,15.94+0.525126*s-1.934)-eye;
        float d = length(delta);
        vec2 spot = ray.xy/ray.z-delta.xy/delta.z;
        float radius = length(spot);
        if (radius > 0.065 || d > depth+0.45) { continue; }
        float along = 0.0;
        vec2 axis = turn(spot,0.33);
        for (int j = 0; j < 3; j++) {
            along += exp(-sq(axis.y/0.00102)-abs(axis.x)*63.0);
            axis = vec2(0.5*axis.x-0.8660254*axis.y,0.8660254*axis.x+0.5*axis.y);
        }
        float core = exp(-sq(radius/0.0031));
        float light = (2.86*core+0.81*along+0.47*exp(-79.0*radius))*sat(11.0/d);
        float see = smoothstep(-0.45,0.08,depth-d)*(1.0-smoothstep(0.043,0.065,radius));
        lamp += vec3(2.94,1.41,0.344)*light*see;
    }
    if (ray.x < -0.39) {
        for (int i = 0; i < 3; i++) {
            vec3 delta = vec3(-2.11,2.945,3.42)+vec3(-0.633622,0.0,0.773643)*(9.12+5.23*float(i))-eye;
            float d = length(delta);
            float r = length(ray-delta/d);
            float flare = (0.68*exp(-168.0*r)+0.087*exp(-52.0*r))*(1.0-smoothstep(0.041,0.081,r));
            lamp += vec3(1.12,0.51,0.126)*flare*sat(11.0/d)*smoothstep(-0.47,-0.17,depth-d);
        }
    }
    return lamp;
}

vec3 wash(vec3 eye, vec3 ray, float depth, float t, vec3 color) {
    if (ray.y > -0.035) { return color; }
    vec2 direction = vec2(0.773643,0.633622);
    float v = dot(ray.xz,direction);
    float start = (1.25*direction.x-dot(eye.xz,direction))/max(v,0.001);
    if (v < 0.019 || start > depth+0.056 || start > 12.0) { return color; }
    vec3 col = color;
    for (int i = 0; i < 6; i++) {
        float k = float(i);
        float lane = 0.91-0.153*k;
        float d = start+lane/v;
        if (d > depth) { continue; }
        vec3 p = eye+d*ray;
        if (p.y > 1.13 || p.y < 0.0) { continue; }
        float s = dot(p.xz,vec2(-0.633622,0.773643));
        float wavelet = 3.1*s-3.0*t+0.62*sin(5.21*s+2.0*t);
        float pulse = sq(0.5+0.5*cos(wavelet-lane*1.22));
        float top = 0.215+(0.33+0.38*wave)*pulse*(1.0-smoothstep(0.19,1.12,lane));
        vec2 w = vec2(s-0.29*lane+0.11*cos(t),p.y+0.23*lane-0.29*pulse)+vec2(k*7.6);
        float flakes = noise2(w*63.0);
        float body = noise2(w*vec2(12.0,7.1))+0.33*(flakes-0.39);
        float foam = smoothstep(0.28,0.65,body)*(1.0-smoothstep(top-0.16,top+0.131,p.y+0.088*(0.47-body)));
        float alpha = (0.072+0.32*pulse)*foam*sat(3.71*p.y);
        float drop = smoothstep(0.77,0.96,flakes)*exp(-sq((p.y-top)/0.19))*pulse;
        vec3 lace = mix(vec3(0.17,0.33,0.58),vec3(1.21,1.22,1.23),sat(0.46*body+0.48*flakes));
        col = mix(col,lace,sat(alpha+drop)*smoothstep(0.0,0.146,depth-d)*(1.0-smoothstep(8.4,11.9,d)));
    }
    return col;
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec2 pier = berth(eye,ray,180.0);
    float waterT = sea(eye,ray,pier.x);
    vec3 hit = trace(eye,ray,min(waterT,pier.x));
    float depth = hit.x;
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (pier.y > 0.0 && pier.x < waterT) {
        color = dock(p,ray,pier.y,t);
    } else if (waterT < 180.0) {
        vec2 flow = vec2(sin(t*2.0),cos(t*2.0));
        float span = min(0.32,0.034+depth*0.002);
        vec2 dx = vec2(span,0.0);
        vec3 field = tap(p.xz);
        float roll = field.z;
        float foam = field.y;
        float chop = noise2(p.xz*vec2(5.2,19.5)-flow*1.2+vec2(3.6*roll));
        float micro = noise2(p.xz*vec2(18.0,54.0)+flow*1.8);
        float foamNoise = fbm(p.xz*vec2(3.8,7.2)-flow*0.9);
        float gx = tap(p.xz-dx).x-tap(p.xz+dx).x;
        float gz = tap(p.xz-dx.yx).x-tap(p.xz+dx.yx).x;
        vec3 normal = normalize(vec3(gx,2.0*span,gz));
        vec3 up = normalize(mix(vec3(0.0,1.0,0.0),normal,mix(0.426,0.206,smoothstep(9.0,27.0,depth)))+vec3(0.181*(chop-0.5),0.0,0.117*(micro-0.5)));
        vec3 r = reflect(ray,up);
        r.y = abs(r.y)+0.014;
        r = normalize(r);
        vec3 rh = trace(p+r*0.031,r,65.0);
        vec3 reflected = vec3(0.0);
        if (rh.y > -0.5) { reflected = objectLight(p+r*(rh.x+0.031),r,rh,t,1.0); }
        else { reflected = horizon(p,r,t); }
        float fres = 0.059+0.79*pow(1.0-sat(dot(-ray,up)),3.6);
        fres *= 1.0-0.37*smoothstep(19.0,63.0,depth);
        vec3 deepSea = mix(vec3(0.006,0.023,0.047),vec3(0.037,0.139,0.241),sat(0.16+0.46*chop+0.12*roll));
        color = mix(deepSea,reflected,fres*0.84);
        float cell = sat(0.43*foamNoise+0.34*micro+0.23*chop);
        float crackle = 1.0-smoothstep(0.017,0.058,abs(foamNoise+0.21*micro-0.58));
        float lace = smoothstep(0.13,0.92,foam*(0.13+0.89*cell+0.31*crackle));
        lace *= (0.26+0.61*smoothstep(0.34,0.67,cell)+0.24*crackle);
        float bow = smoothstep(6.0,12.0,p.z)*smoothstep(0.18,1.54,foam);
        lace = mix(lace,1.0,bow*(0.28+0.65*cell));
        float cap = smoothstep(0.61,0.83,roll*0.46+chop*0.29+foamNoise*0.25)*(0.41+0.54*wave);
        vec3 froth = mix(vec3(0.51,0.64,0.83),vec3(1.12,0.94,0.82),0.26+0.63*exp(-3.5*length(r-sun())));
        color = mix(color,froth,sat(lace*0.92+cap*0.43));
        color += vec3(5.1,1.74,0.486)*exp(-11.1*length(r-sun()))*sq(chop)*(0.61+0.77*micro);
    } else {
        color = horizon(eye,ray,t);
    }
    color = trees(eye,ray,depth,t,color);
    color = wash(eye,ray,depth,t,color)+sparks(eye,ray,depth);
    return vec4(mist(eye,ray,color,depth,t,hashCell(floor(uv*resolution))),depth);
}

void main() { fragColor = draw(v_texCoord); }

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float icebergs;
uniform float glacierBlue;
uniform float ripples;
uniform float twilight;
uniform float warmth;
uniform highp sampler2D floeTex;
uniform highp sampler2D groupTex;
uniform highp sampler2D ridgeTex;
uniform highp sampler2D grainTex;
uniform highp sampler2D cloudTex;
uniform highp sampler2D stonesTex;
uniform highp sampler2D bandsTex;
uniform highp sampler2D boundTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float wrapMod(float x, float m) { return x-m*floor(x/m); }
float bell(float x) { return exp(-x*x); }
float phase() { return 6.28318530718*fract(time); }
float shore(float x) {
    float t = x*0.2617993878;
    return 2.411+0.191*sin(t)+0.139*sin(3.0*t+0.36)+0.085*sin(8.0*t+2.17);
}

float noise2Z(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    float y0 = wrapMod(i.y, repY);
    float y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2(i.x, y0)), hashCell(vec2(i.x + 1.0, y0)), u.x),
        mix(hashCell(vec2(i.x, y1)), hashCell(vec2(i.x + 1.0, y1)), u.x),
        u.y
    );
}

vec4 mineral(vec2 p) {
    vec2 q = abs(fract(p*0.5)*2.0-vec2(1.0))*574.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(grainTex,i,0),texelFetch(grainTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(grainTex,i+ivec2(0,1),0),texelFetch(grainTex,i+ivec2(1,1),0),f.x),f.y);
}

vec3 skyLight(vec3 ray) {
    float az = atan(ray.x,max(ray.z,0.00001));
    vec2 q = clamp(vec2(((az+0.479)/2.24+0.5)*704.0,sqrt(abs(ray.y))*176.0)-vec2(0.5),vec2(0.0),vec2(702.99,174.99));
    ivec2 uv = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(cloudTex,uv,0).rgb,texelFetch(cloudTex,uv+ivec2(1,0),0).rgb,f.x),
        mix(texelFetch(cloudTex,uv+ivec2(0,1),0).rgb,texelFetch(cloudTex,uv+ivec2(1,1),0).rgb,f.x),f.y);
}

vec4 massif(ivec2 p) {
    return texelFetch(ridgeTex,clamp(p,ivec2(0),ivec2(1791,160)),0);
}

// Follow a radial cross-section through the moraine, tongue and cirque.

vec3 valley(vec3 ray) {
    vec3 col = skyLight(ray);
    if (ray.y > 0.41) { return col; }
    float az = atan(ray.x, max(0.0001, ray.z)) + 0.479;
    float x = clamp((az / 2.24 + 0.5) * 1792.0 - 0.5, 0.0, 1790.99);
    float y = max(-0.017, ray.y);
    for (int group = 0; group < 5; group++) {
        ivec2 tile = ivec2(int(x),group);
        vec4 tops = mix(texelFetch(boundTex,tile,0),texelFetch(boundTex,tile+ivec2(1,0),0),fract(x));
        for (int m = 0; m < 4; m++) {
            if (tops[m]<y) { continue; }
            int row = group*32+m*8;
            float lastH = -0.033;
            for (int k = 0; k <= 8; k++) {
                int i = row+k;
                ivec2 cell = ivec2(int(x), i);
                vec4 a = massif(cell);
                vec4 b = massif(cell + ivec2(1, 0));
                float h = mix(a.x, b.x, fract(x));
                if (h >= y) {
                    float v = sat((y - lastH) / max(0.00001, h - lastH));
                    vec4 data = mix(a, b, fract(x));
                    vec4 previous = mix(massif(cell - ivec2(0, 1)), massif(cell + ivec2(1, -1)), fract(x));
                    vec4 soil = mix(previous, data, v);
                    float dz = h - lastH;
                    float dx = mix(massif(cell+ivec2(1,-1)).x-massif(cell-ivec2(0,1)).x,b.x-a.x,v);
                    float hard = 1.0-smoothstep(0.12,0.671,soil.y);
                    vec3 n = normalize(vec3(-dx*(236.0+246.0*hard), 1.0, -dz*(59.0+46.0*hard)));
                    float sun = sat(dot(n, normalize(vec3(-0.92, 0.21, 0.053))));
                    float snow = smoothstep(0.179, 0.543, soil.y - (0.38 - 0.213 * soil.w) * (1.0 - n.y) + 0.40 * (soil.z - 0.72));
                    // Crisp dark Icelandic basalt ridges contrasting with bright blue-white glacier tongue.
                    vec3 rock = vec3(0.021, 0.029, 0.046) * (0.68 + 0.88 * soil.z);
                    vec3 crevasse = mix(vec3(0.076, 0.121, 0.173), vec3(0.234, 0.276, 0.337), smoothstep(0.22, 0.78, soil.z));
                    vec3 outcrop = mix(rock, crevasse, snow);
                    vec3 key = vec3(0.31, 0.36, 0.43) * (0.64 + 0.36 * sat(n.y)) + vec3(0.68, 0.461, 0.321) * sun * (0.55 + 0.55 * twilight);
                    // Light trapped in the blue snout keeps steep, shaded
                    // cavities translucent even below the powder line.
                    vec3 scatter = vec3(0.062,0.125,0.173)*(0.41+0.764*sat(soil.z));
                    outcrop = mix(outcrop,scatter,soil.w*(0.91-0.82*snow));
                    outcrop *= key;
                    vec4 talus = mineral(vec2(az*2.381+0.009*soil.z,0.911*y+0.113*float(i)));
                    float ashLine = smoothstep(0.59,0.78,talus.y+0.23*(1.0-talus.z));
                    outcrop *= (0.68+0.641*talus.x)*(1.0-snow*ashLine*0.409);
                    outcrop += vec3(0.006,0.011,0.024)*(1.0-snow)*sq(sat(1.0-n.y));
                    float f = float(i) / 160.0;
                    // The distant slopes share the horizon skylight.
                    float haze = smoothstep(0.08, 1.0, f) * (0.129 + 0.107 * (1.0 - smoothstep(-0.005, 0.11, ray.y)));
                    vec3 horizonMist = mix(col, vec3(0.048, 0.078, 0.126), 0.93);
                    return mix(outcrop, horizonMist, haze);
                }
                lastH = h;
            }
        }
    }
    return col;
}

vec4 slab(int i, int j) { return texelFetch(floeTex,ivec2(j,i),0); }

vec3 relative(vec3 p, vec3 origin) {
    vec3 delta = p-origin;
    return vec3(wrapMod(delta.x+12.0,24.0)-12.0,delta.yz);
}

// Lobes of ablation in the local frame of each floe. The same
// ellipsoids carve the silhouette, its reflection and the buried edge.
vec4 pocket(int i, int k) {
    float a = hashCell(vec2(float(i),float(k)+43.0));
    float b = hashCell(vec2(float(i),float(k)+63.0));
    if (k==0) { return vec4(-0.416+0.27*b,0.192+0.144*a,-0.723+0.107*b,0.154+0.071*a); }
    if (k==1) { return vec4(0.216+0.22*b,0.174+0.15*a,-0.731+0.137*b,0.174+0.071*a); }
    return vec4(0.23*(b-0.5),0.213+0.12*a,-0.732,0.166+0.081*b);
}

vec3 stretch(int k) {
    if (k==2) { return vec3(0.881,0.721,1.19); }
    return vec3(0.811,0.51,1.1);
}

// Intersect the front and rear faces of each convex cut, retaining
// the entry facet and the chord length through cold ice.
vec4 traceIce(vec3 eye, vec3 ray, float limit, bool gems, bool secondary) {
    vec4 best = vec4(limit,-1.0,0.0,0.0);
    if (ray.z<0.005) { return best; }
    float slope = ray.x/ray.z;
    uint mask = 16777215u;
    int bias = 0;
    if (!secondary) {
        float az = atan(ray.x,ray.z);
        int lane = int(clamp(((az+0.479)/2.24+0.5)*1536.0,0.0,1535.0));
        vec2 bits = texelFetch(bandsTex,ivec2(lane,0),0).xy;
        mask = uint(bits.x);
        if (gems) { mask = uint(bits.y); }
    }
    if (secondary && gems && limit<=3.0 && eye.z>=0.0 && eye.z<4.5) {
        int col = int(clamp(wrapMod(eye.x,24.0)/0.1875,0.0,127.0));
        int row = int(clamp(eye.z/0.375,0.0,11.0));
        vec4 localBits = texelFetch(bandsTex,ivec2(128*row+col,0),0);
        mask = uint(localBits.z);
        if (ray.x>=0.0) { mask = uint(localBits.w); }
    }
    if (gems) { bias = 21; }
    while (mask!=0u) {
        uint bit = mask & (~mask+1u);
        int cluster = bias+int(floatBitsToUint(float(bit))>>23u)-127;
        mask ^= bit;
        vec4 center = texelFetch(groupTex,ivec2(0,cluster),0);
        vec4 extent = texelFetch(groupTex,ivec2(1,cluster),0);
        float dz = center.z-eye.z;
        if (dz+extent.z<0.0 || dz-extent.z>ray.z*best.x) { continue; }
        float gap = wrapMod(eye.x+dz*slope-center.x+12.0,24.0)-12.0;
        if (abs(gap)>extent.x+extent.z*abs(slope)) { continue; }
        float rise = ray.y/ray.z;
        if (abs(eye.y+rise*dz-center.y)>extent.y+extent.z*abs(rise)) { continue; }
        for (int i = int(center.w); i<int(extent.w); i++) {
            vec4 sphere = slab(i,0);
            // Bound the periodic copies by the ray segment crossing
            // the slab's Z interval. Oblique views can see two images.
            float front = max(0.0,(sphere.z-eye.z-sphere.w)/ray.z);
            float back = min(best.x,(sphere.z-eye.z+sphere.w)/ray.z);
            if (front>back) { continue; }
            float xc = eye.x-sphere.x;
            float begin = ceil((xc+min(front*ray.x,back*ray.x)-sphere.w)/24.0);
            float stop = floor((xc+max(front*ray.x,back*ray.x)+sphere.w)/24.0);
            for (float copyId = begin; copyId<=stop; copyId+=1.0) {
                float shift = 24.0*copyId;
                vec3 o = eye-sphere.xyz-vec3(shift,0.0,0.0);
                float ahead = -dot(ray,o);
                if (ahead< -sphere.w || ahead>best.x+sphere.w) { continue; }
                vec3 d = o+ray*ahead;
                if (dot(d,d)>sphere.w*sphere.w) { continue; }
                float lo = -1000.0;
                float hi = 1000.0;
                float face = 0.0;
                float blend = sphere.w*0.131;
                for (int j = 1; j<13; j++) {
                    vec4 plane = slab(i,j);
                    float u = dot(o,plane.xyz);
                    float v = dot(ray,plane.xyz);
                    float div = 1.0/max(abs(v),0.0000001);
                    if (v<0.0) { div = -div; }
                    float m = -u*div;
                    float span = abs(plane.w*div);
                    float inT = m-span;
                    float outT = m+span;
                    if (inT>lo) { face = -sign(div)*float(j); }
                    float inlet = max(0.0,1.0-abs(lo-inT)/blend);
                    float exitR = max(0.0,1.0-abs(hi-outT)/blend);
                    lo = max(lo,inT)+0.25*blend*sq(inlet);
                    hi = min(hi,outT)-0.25*blend*sq(exitR);
                    if (lo>=hi) { break; }
                }
                if (lo<hi && hi>0.001 && lo<best.x) {
                    // An undercut at the waterline and the uneven cleavage of
                    // the surface trim the same solid in both views.
                    vec3 q = (o+ray*max(0.0,lo))/sphere.w;
                    vec2 erosionUV = vec2(q.x+0.49*q.z,q.y-0.557*q.z);
                    vec4 peel = mineral(erosionUV*0.343+vec2(float(i)));
                    float loss = 0.004+0.067*sq(peel.x)+0.004*(1.0-peel.z);
                    if (gems) {
                        float split = sat(1.0-abs(q.x-0.347*q.y+0.249*q.z)*3.971);
                        vec4 chip = mineral(0.107*erosionUV+vec2(0.73*float(i)));
                        float edge = smoothstep(0.32,0.88,chip.x+0.63*(peel.y-0.41));
                        loss += 0.251*split*split*sat(q.y+0.271)+0.043*sq(1.0-peel.z)+0.123*abs(peel.y-0.464);
                        loss += 0.137*edge+0.061*(1.0-chip.z);
                    } else {
                        loss += 0.084*sq(peel.y)*sat(q.y+0.071)+0.057*bell((eye.y+ray.y*lo-0.083)*9.13);
                    }
                    float cut = sphere.w*loss;
                    lo += cut;
                    hi -= cut;
                    if (lo>=hi || lo>=best.x || hi<=0.0) { continue; }
                    if (!gems) {
                        vec3 u = slab(i,1).xyz;
                        vec3 v = slab(i,2).xyz;
                        vec3 w = slab(i,3).xyz;
                        vec3 pivot = o+lo*ray;
                        vec3 p = vec3(dot(u,pivot),dot(v,pivot),dot(w,pivot))/sphere.w;
                        vec3 dir = vec3(dot(u,ray),dot(v,ray),dot(w,ray));
                        float head = 0.0;
                        float tail = (hi-lo)/sphere.w;
                        vec3 entrances = vec3(100.0);
                        vec3 exits = vec3(100.0);
                        for (int k = 0; k<3; k++) {
                            vec4 pit = pocket(i,k);
                            vec3 base = (p-pit.xyz)*stretch(k);
                            vec3 along = dir*stretch(k);
                            float aa = dot(along,along);
                            float bb = dot(base,along);
                            float cc = dot(base,base)-sq(pit.w);
                            float disc = bb*bb-aa*cc;
                            if (disc<=0.0) { continue; }
                            float chord = sqrt(disc);
                            entrances[k] = (-bb-chord)/aa;
                            exits[k] = (-bb+chord)/aa;
                        }
                        // Advance through the union of overlapping hollows.
                        for (int hop = 0; hop<3; hop++) {
                            float prev = head;
                            for (int k = 0; k<3; k++) {
                                if (entrances[k]<=head && exits[k]>head) {
                                    head = exits[k];
                                    face = 13.0+float(k);
                                }
                            }
                            if (head==prev) { break; }
                        }
                        for (int k = 0; k<3; k++) {
                            if (entrances[k]>head) { tail = min(tail,entrances[k]); }
                        }
                        hi = lo+tail*sphere.w;
                        lo += head*sphere.w;
                    }
                    if (lo<hi && lo<best.x && hi>0.0) {
                        best = vec4(max(0.0,lo),float(i),face,hi-lo);
                    }
                }
            }
        }
    }
    return best;
}

vec4 floorNode(ivec2 i) {
    return texelFetch(stonesTex,ivec2(i.x%1536,i.y),0);
}
vec4 bed(vec2 p) {
    vec2 q = vec2(wrapMod(p.x*64.0-0.5,1536.0),clamp(p.y*64.0+31.5,0.0,318.999));
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(floorNode(i),floorNode(i+ivec2(1,0)),f.x),
               mix(floorNode(i+ivec2(0,1)),floorNode(i+ivec2(1,1)),f.x),f.y);
}

vec3 sunDir() { return normalize(vec3(-0.882,0.137,0.47)); }

vec3 basalt(vec3 p, vec3 ray) {
    vec2 e = vec2(0.011, 0.0);
    vec4 rock = bed(p.xz);
    float dx = bed(p.xz + e).x - bed(p.xz - e).x;
    float dz = bed(p.xz + e.yx).x - bed(p.xz - e.yx).x;
    float wet = 1.0 - smoothstep(0.022, 0.148, p.y + 0.028 * (rock.w - 0.5));
    float grit = noise2Z(p.zx * 116.0, 2784.0);
    float micro = noise2Z(p.zx * 240.0, 5760.0);
    // Sharper cobble crowns with dark wet volcanic interstices.
    vec3 n = normalize(vec3(-dx * 1.28, 0.024, -dz * 1.28) + 0.0024 * vec3(grit - 0.5, 0.0, rock.a - 0.5));
    float spot = pow(sat(dot(n, normalize(sunDir() - ray))), 92.0 + 165.0 * wet);
    float rim = 1.0 - sat(dot(-ray, n));
    float sheen = (0.021 + 0.296 * pow(rim, 3.4)) * (0.28 + 0.72 * wet);
    vec3 spec = skyLight(reflect(ray, n)) * sheen + vec3(0.419, 0.345, 0.267) * spot * (0.6 + 0.6 * warmth);
    float pebble = smoothstep(0.18, 0.86, rock.z);
    float occlusion = (0.48 + 0.52 * n.y) * (0.561 + 0.529 * pebble);
    vec3 sand = vec3(0.026, 0.027, 0.036) * (0.46 + 1.15 * rock.y + 0.34 * micro);
    sand *= mix(1.0, 0.52, wet);
    // Thin glossy sheet of receding tide film mirroring sky along the shoreline shelf.
    float silt = 1.0 - smoothstep(0.014, 0.056, p.y + 0.005 * (grit - 0.5));
    vec3 film = skyLight(reflect(ray, normalize(vec3((rock.a - 0.5) * 0.045, 1.0, 0.028 + 0.08 * (grit - 0.5)))));
    float scatter = smoothstep(0.13,0.47,rock.z);
    spec *= 0.11+0.89*scatter;
    spec += vec3(0.026,0.041,0.059)*pebble*pow(sat(n.y),6.0);
    float skim = (1.0-scatter)*bell((p.y-0.019)*28.0);
    float grain = noise2Z(p.zx*348.0,8352.0);
    vec3 beachGrit = vec3(0.119,0.103,0.083)*smoothstep(0.68,0.95,grain)*sq(grit);
    return beachGrit+film*skim*0.195+occlusion * (sand + spec + film * silt * 0.108) * (0.271 + 0.637 * grit + 0.61 * micro);
}

vec3 iceSurface(vec3 p, vec3 ray, vec4 hit, bool clear) {
    int i = int(hit.y);
    vec4 center = slab(i, 0);
    vec3 local = relative(p, center.xyz);
    vec3 axis = sign(hit.z) * slab(i, min(12,int(abs(hit.z)))).xyz;
    vec3 u = slab(i, 1).xyz;
    vec3 v = slab(i, 2).xyz;
    vec3 w = slab(i, 3).xyz;
    vec3 q = vec3(dot(local, u), dot(local, v), dot(local, w)) / center.w;
    if (hit.z>=13.0) {
        int slot = int(hit.z-13.0);
        vec3 tangent = (pocket(i,slot).xyz-q)*stretch(slot)*stretch(slot);
        axis = normalize(u*tangent.x+v*tangent.y+w*tangent.z+vec3(0.00001));
    }
    vec2 uv = vec2(q.x + q.z * 0.83, q.y - 0.337 * q.z) * 0.327 + vec2(hit.y * 0.324, 0.491);
    vec4 frost = mineral(uv);
    vec4 grit = mineral(uv * 3.671);
    vec4 flutes = mineral(uv * vec2(1.73, 0.378));
    float fine = grit.y + 0.26 * frost.a;
    float cracks = sat((1.0 - frost.z) * 0.87 + (1.0 - grit.z) * 0.37);
    vec3 radial = vec3(0.0);
    for (int j = 1; j < 13; j++) {
        vec4 plane = slab(i, j);
        float depth = dot(plane.xyz, local);
        float edge = sat(1.0 - (plane.w - abs(depth)) / (center.w * 0.20));
        radial += plane.xyz * (sign(depth) * edge * edge);
    }
    vec3 rounded = normalize(radial + 0.01 * axis);
    float wave = flutes.x * 0.613 + flutes.y - 0.831;
    // Crisper glassy bevels on clear beach diamonds vs scalloped faces on bergs.
    float facetMix = 0.082;
    if (hit.z>=13.0) { facetMix = 0.286; }
    float nPerturb = 1.0;
    if (clear) {
        facetMix = 0.44;
        nPerturb = 0.395;
    }
    vec3 n = normalize(mix(rounded, axis, facetMix) + nPerturb * (u * wave * 1.15 + v * (fine - 0.62) * 0.92 + w * (frost.x - 0.5) * 0.58));
    float grazing = 1.0 - sat(-dot(n, ray));
    vec3 r = reflect(ray, n);
    float roughness = clamp(0.18 + 0.58 * (grit.y - 0.281) + 0.14 * cracks, 0.12, 0.72);
    if (clear) { roughness = clamp(0.08 + 0.24 * cracks + 0.18 * (grit.y - 0.35), 0.06, 0.38); }
    float alpha2 = sq(sq(roughness));
    vec3 halfDir = normalize(sunDir() - ray);
    float lobe = (alpha2 - 1.0) * sq(sat(dot(n, halfDir))) + 1.0;
    float shine = min(2.6, 0.028 * alpha2 / (lobe * lobe)) * sat(dot(n, sunDir()));
    vec3 glint = vec3(1.24, 0.74, 0.40) * shine * (0.65 + 0.55 * warmth);
    float factor = 0.026 + 0.91 * pow(grazing, 4.2);
    vec3 sky = skyLight(r);

    if (clear) {
        // Crystal-clear refractive Diamond Beach glass ice with dark wet basalt
        // seen cleanly through the core and sparkling sunset bevel edges.
        vec3 facet = n;
        if (dot(ray, n) > -0.011) { facet = axis; }
        vec3 through = refract(ray, facet, 0.763);
        float chord = 2.0 * center.w;
        vec3 rear = -axis;
        for (int j = 1; j < 13; j++) {
            vec4 plane = slab(i, j);
            float cosExit = dot(through, plane.xyz);
            float path = (plane.w - sign(cosExit) * dot(local, plane.xyz)) / max(0.00001, abs(cosExit));
            if (path < chord && abs(cosExit) > 0.00001) {
                chord = max(0.0, path);
                rear = sign(cosExit) * plane.xyz;
            }
        }
        vec3 exitPoint = p + chord * through;
        float ct = sat(dot(rear, through));
        vec3 bent = refract(through, -rear, 1.31);
        vec3 bounce = reflect(through, rear);
        float total = 1.0 - smoothstep(0.58, 0.67, ct);
        vec3 behind = normalize(mix(bent, through, total) + through * 0.0001);
        vec3 ground = exitPoint + behind * clamp((exitPoint.y - bed(exitPoint.xz).x) / max(-behind.y, 0.075), 0.0, 0.341);
        vec3 below = mix(basalt(ground, behind), skyLight(behind), smoothstep(-0.10, 0.08, behind.y));
        // Optical glass transmission (low extinction so dark sand reads right through).
        vec3 absorb = exp(-chord * vec3(1.18, 0.52, 0.28));
        below = below * absorb + vec3(0.016, 0.056, 0.082) * (vec3(1.0) - absorb);
        vec3 prism = skyLight(bounce);
        below += prism * (0.047 + 0.35 * total) * smoothstep(-0.28, 0.48, bounce.y);
        // Sharp internal crystal fracture plane + fine sparse trapped air bubbles.
        float bubbles = smoothstep(0.74, 0.95, 0.92 * grit.y + 0.20 * frost.x);
        vec4 fracture = mineral(vec2(0.341*q.x+0.713*q.z,0.327*q.y+0.41*q.x)+vec2(float(i)));
        float shear = q.y+0.37*q.x+0.29*q.z+0.04*(grit.y-0.39);
        float fault = (1.0-smoothstep(0.001,0.012,abs(shear-0.042-0.17*frost.x)))*smoothstep(0.19,0.48,flutes.x);
        fault += (1.0-fracture.z)*smoothstep(0.32,0.82,frost.y);
        vec3 mid = q+0.41*chord*vec3(dot(u,through),dot(v,through),dot(w,through))/center.w;
        float bubble = mineral(vec2(0.81*mid.x-0.57*mid.z,mid.y+0.13*mid.z)).z;
        fault += (1.0-bubble)*smoothstep(0.438,0.81,grit.y);
        float bevel = smoothstep(0.45, 0.94, length(radial));
        float backSun = pow(sat(0.44 + 0.56 * dot(n, sunDir())), 3.2);
        vec3 core = below + prism * (0.021 + 0.08 * backSun);
        core += vec3(0.24, 0.32, 0.42) * (0.55 * bubbles + 0.387 * fault + 0.22 * bevel * grazing);
        // Warm rose-gold sunset bevel caustic catching sharp faceted rims.
        core += vec3(1.42, 0.82, 0.40) * backSun * (0.174 * bevel + 0.24 * fault + 0.18 * bubbles) * (0.55 + 0.65 * warmth);
        float crust = smoothstep(0.501,0.792,grit.y+0.256*frost.x);
        float rimFlash = bell((grazing-0.712)*13.71);
        float rimLine = bell(63.0*hit.w/center.w);
        core += vec3(0.81,0.793,0.728)*(rimLine+0.089*bell(7.6*hit.w/center.w));
        core += vec3(0.391,0.466,0.518)*sq(grazing)*sq(sq(crust));
        core += vec3(0.953,0.861,0.757)*(rimFlash+0.087*bevel)*sq(sq(fracture.a));
        return mix(core, sky * 1.08, factor) + 1.65 * glint;
    }

    // Sculpted glacial lagoon icebergs: crisp volcanic ash strata + turquoise undercuts.
    float az = hashCell(vec2(floor(hit.y / 5.0), 0.57));
    float bedding = q.y * (1.13 - az) + q.x * (az + 0.167) + q.z * 0.184 + 0.59 * (frost.x - 0.5) + 0.193 * (grit.y - 0.5);
    float carbon = 1.0 - smoothstep(0.015, 0.056, min(abs(bedding), abs(bedding - 0.071) * 2.37));
    float ash = carbon * smoothstep(0.20, 0.68, flutes.x + 0.12 * az);
    float rim = smoothstep(0.36, 0.84, n.y + 0.391 * (grit.y - 0.417));
    float frostCover = sat(0.42 * rim + 0.38 * flutes.y + 0.14 * cracks + 0.38 * (flutes.x - 0.511)) * smoothstep(0.0, 0.36, p.y);
    vec3 albedo = mix(vec3(0.135, 0.175, 0.235), vec3(0.074, 0.153, 0.177), glacierBlue);
    vec3 deep = albedo * exp(-vec3(1.52, 0.58, 0.44) * hit.w);
    vec3 light = vec3(0.84, 0.92, 1.04) * (0.36 + 0.64 * sat(n.y));
    light += vec3(1.16, 0.68, 0.44) * sat(dot(n, sunDir())) * (0.45 + 0.75 * twilight);
    vec3 col = mix(0.228 * albedo + deep, vec3(0.46, 0.50, 0.58), frostCover);
    col *= light * (0.36 + 0.92 * frost.y + 0.40 * grit.y);
    // Glowing sea-green/teal translucent undercut along the lagoon waterline.
    float melt = 1.0 - smoothstep(0.032, 0.28, p.y + 0.075 * (frost.x - 0.5));
    col += vec3(0.012, 0.059, 0.077) * (0.35 + 0.65 * glacierBlue) * (melt * 1.15 + 0.28 * (1.0 - rim));
    col = mix(col, vec3(0.012, 0.015, 0.024), ash * 0.789);
    col += (sky * ((1.0 - roughness) * 0.24 * factor) + glint * 0.48) * (1.0 - 0.88 * ash);
    float vein = 0.39 * q.y + 0.221 * q.x + 0.671 * q.z + 0.047 * flutes.x + 0.016 * (grit.y - 0.51);
    float seam = 1.0 - smoothstep(0.002, 0.015, abs(vein - 0.147 * az));
    col *= 1.0 - 0.438 * seam * smoothstep(0.28, 0.68, frost.x);
    col += vec3(0.173, 0.194, 0.214) * frostCover * sat((n.y - 0.30) * 1.55) * smoothstep(0.30, 0.62, grit.y);
    float furrows = bell((flutes.x+0.21*grit.y-0.637)*22.0);
    float cavities = smoothstep(0.36,0.87,wave+0.52);
    col *= 1.0-0.212*furrows-0.09*cavities;
    col *= 0.818+0.182*smoothstep(0.04,0.71,frost.x+0.281*n.y);
    float waterline = smoothstep(-0.02, 0.175, p.y);
    return col * (0.297 + 0.703 * waterline);
}

vec3 camera() {
    float t = phase();
    return vec3(9.672+24.0*fract(travel)-0.713*sin(t),0.881+altitude*0.673+0.037*cos(2.0*t),0.07*sin(t));
}
vec3 glacialIce(vec3 eye, vec3 ray, vec4 hit) {
    vec3 p = eye+ray*hit.x;
    vec3 shade = iceSurface(p,ray,hit,false);
    return mix(shade,vec3(0.103,0.134,0.181),0.63*smoothstep(12.0,51.0,hit.x));
}

vec4 draw(vec2 pixel) {
    float az = 2.24*(pixel.x/1024.0-0.5)-0.479;
    float y = 0.89*sq(pixel.y/192.0);
    float r = sqrt(1.0-y*y);
    vec3 ray = vec3(sin(az)*r,y,cos(az)*r);
    vec3 eye = camera()*vec3(1.0,-1.0,1.0);
    float d = -eye.y/y;
    vec3 start = eye+ray*d;
    if (d<73.0 && y<0.73) {
        vec4 ice = traceIce(start,ray,81.0,false,false);
        if (ice.y>=0.0) {
            ice.x += d;
            return vec4(glacialIce(eye,ray,ice),ice.x);
        }
    }
    return vec4(valley(ray),239.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

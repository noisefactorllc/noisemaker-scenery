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
uniform float breeze;
uniform float opening;
uniform float sunlight;
uniform float hover;
uniform float flutter;
uniform float pollen;
uniform float focus;
uniform highp sampler2D sceneTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float rnd(float j) {
    return hashCell(vec2(j,87.0));
}

float sat(float a) {
    return clamp(a,0.0,1.0);
}

float sq(float x) {
    return x*x;
}

vec2 unit(float a) {
    return vec2(cos(a),sin(a));
}

vec2 spin(vec2 p, float a) {
    vec2 cs = unit(a);
    return vec2(dot(vec2(cs.x,-cs.y),p),dot(cs.yx,p));
}

float sector(float a, float n) {
    return (fract(a*n*0.159154943+0.5)-0.5)*(6.2831853/n);
}

float oval(vec2 p, vec2 r) {
    return (length(p/r)-1.0)*min(r.x,r.y);
}

float lineDist(vec2 p, vec2 a, vec2 b) {
    vec2 v = b-a;
    return length(p-a-v*sat(dot(p-a,v)/max(1e-9,dot(v,v))));
}

float ink(float d, float aa) {
    return 1.0-smoothstep(-aa,aa,d);
}

float glow(float r, float s) {
    return 1.0/(1.0+sq(r/s));
}

float angleOf(vec2 p) {
    return atan(p.y,p.x+1e-8);
}

float scaleView() {
    return max(1.0/resolution.y,1.12/resolution.x);
}

vec2 view(vec2 pixel) {
    return (pixel-0.5*resolution)*scaleView();
}

vec3 sampleScene(vec2 pixel) {
    ivec2 size = textureSize(sceneTex,0);
    vec2 q = pixel*vec2(size)/resolution-vec2(0.5);
    vec2 f = fract(q);
    ivec2 i = clamp(ivec2(floor(q)),ivec2(0),size-ivec2(1));
    ivec2 j = clamp(ivec2(floor(q))+ivec2(1),ivec2(0),size-ivec2(1));
    return mix(mix(texelFetch(sceneTex,i,0).rgb,texelFetch(sceneTex,ivec2(j.x,i.y),0).rgb,f.x),
               mix(texelFetch(sceneTex,ivec2(i.x,j.y),0).rgb,texelFetch(sceneTex,j,0).rgb,f.x),f.y);
}

float magnification() {
    float ratio = resolution.x/resolution.y;
    float frame = min(max(1.12,ratio)/1.76,1.0);
    return frame*(0.92+0.17*approach);
}

vec2 flower() {
    return vec2(0.39+0.066*(breeze-0.5),-0.231+0.017*sin(12.566371*fract(time)));
}

vec2 thorax(float t) {
    return flower()+vec2(-0.575-0.119*hover,0.355+0.107*hover+0.019*sin(8.0*t));
}

// Ease the camera into the swept envelope of the wings, independent
// of the current beat, so the framing follows the bee without jitter.
float protect(float x, float limit) {
    return min(x,limit)-0.045*sq(max(0.0,1.0-abs(x-limit)/0.18));
}

vec2 meadow(vec2 pix) {
    float t = 6.2831853*fract(time);
    float mag = magnification();
    vec2 track = vec2(0.149*(travel-0.5),0.069*(altitude-0.5));
    vec2 anchor = thorax(t);
    float lift = 0.345+0.064*flutter-0.102*hover+0.013*sin(7.0*t);
    track.x = anchor.x+protect(track.x-anchor.x,0.88/mag-0.548);
    track.y = anchor.y-protect(anchor.y-track.y,0.5/mag-lift);
    return view(pix)/mag+track;
}

vec3 dusting(vec3 base, vec2 p, float pitch, float density, float light, float aa) {
    if (density<0.001) { return base; }
    vec2 st = p/pitch;
    vec2 corner = floor(st-vec2(0.5));
    vec3 c = base;
    for (int j = 0; j<4; j++) {
        float row = floor(float(j)*0.5);
        vec2 cell = corner+vec2(float(j)-2.0*row,row);
        float h = hashCell(cell);
        float keep = smoothstep(h,h+0.09,density);
        if (keep>0.0) {
            float seed = hashCell(cell+vec2(153.0,27.0));
            float f = fract(seed*121.77);
            vec2 shift = vec2(fract(seed*27.2),fract(seed*47.31));
            vec2 w = st-cell-vec2(0.123)-0.754*shift;
            float size = 0.106+0.122*f;
            float a = min(0.14,0.68*aa/pitch);
            vec2 g = spin(w,6.2831853*seed);
            float d = length(g*vec2(0.89,1.19))-size;
            float shadow = length(w+vec2(0.066,0.097))-size;
            c *= 1.0-0.52*keep*ink(shadow,0.122);
            float sun = sat(0.49+dot(w,vec2(0.46,0.74))/size);
            vec3 shell = mix(vec3(0.33,0.044,0.002),vec3(1.84,0.74,0.018),sun);
            shell += vec3(2.75,2.11,0.59)*glow(length(w-size*vec2(0.29,0.44)),0.44*size);
            shell += vec3(0.57,0.221,0.036)*glow(d,0.026);
            c = mix(c,shell*light*(0.6+0.69*seed),keep*ink(d,a));
        }
    }
    return c;
}

// A bead magnifies the ribs behind it. The dark meniscus and displaced
// caustic sit on opposite sides of the sun's reflection.
vec2 dewPoint(vec2 v, float key, float radius) {
    vec2 center = vec2(0.44+0.36*rnd(key+116.0),0.045*sin(key*17.1));
    return (v-center)/radius;
}
vec3 nectar(vec3 base, vec2 drop, vec2 sun, float a) {
    float r = length(drop);
    if (r>2.46) { return base; }
    vec2 lens = vec2(dot(drop,vec2(sun.y,-sun.x)),dot(drop,sun));
    float shadow = length(lens+vec2(0.0,0.46));
    float fire = length(lens+vec2(0.1,0.76));
    vec3 c = base*(1.0-0.66*ink(shadow-1.12,0.39));
    c += vec3(1.84,0.96,0.24)*glow(fire,0.28)*ink(r-1.0,0.64);
    vec3 refracted = base*(0.57+0.33*sat(0.5-lens.y));
    refracted += vec3(0.097,0.26,0.305)*sq(sat(lens.y+0.33));
    refracted += vec3(1.81,1.08,0.51)*glow(fire,0.34);
    refracted *= 1.0-0.76*glow(r-0.89,0.108);
    refracted += vec3(3.99,3.21,2.66)*glow(length(lens-vec2(0.14,0.51)),0.155);
    refracted += vec3(0.6,0.74,0.85)*glow(r-0.98,0.036);
    return mix(c,refracted,ink(r-1.0,a));
}

// Unfold each petal about its own midrib. Adjacent sectors overlap,
// so evaluate the neighbouring blades at the seams as well.
vec3 corolla(vec3 base, vec2 p, float a, float k) {
    float t = 6.2831853 * fract(time);
    float count = 17.0 - 4.0 * k;
    float offset = 0.026 + 0.246 * k + 0.039 * sin(t * 2.0);
    vec2 q = vec2(p.x, (p.y + (0.126 - 0.065 * k) * p.x * p.x - 0.042 * k) * 2.06);
    q.y -= 0.073*sq(q.x)*ink(q.y+0.041,0.28);
    float radial = length(q);
    if (radial > 1.66 || radial < 0.183) { return base; }
    float sectorPos = (angleOf(q) - offset) * count * 0.15915494;
    float nearPetal = floor(sectorPos + 0.5);
    vec3 c = base;
    for (int j = 0; j < 3; j++) {
        float idx = nearPetal + float(j) - 1.0;
        float key = floor(fract((idx + 0.25) / count) * count) + 87.0 * k;
        float seed = rnd(key + 27.0);
        float sway = sin(3.0 * t + seed * 21.0);
        vec2 axis = unit(6.2831853 * idx / count + offset + 0.047 * (seed - 0.5));
        float reach = 0.974 + 0.261 * seed + 0.184 * opening - 0.229 * k + 0.044 * breeze * sway + 0.09*max(0.0,-axis.x);
        float x = dot(q, axis);
        float u = (x - 0.189) / (reach - 0.189);
        if (u < 0.0 || u > 1.12) { continue; }
        float bend = sq(u) * (0.122 * (seed - 0.5) + 0.023 * sway) + 0.036 * sin(5.0 * u + seed * 12.0);
        float y = dot(q, vec2(-axis.y, axis.x)) - bend;
        float tip = smoothstep(0.61, 1.0, u);
        float width = (0.166 + 0.044 * k + 0.025 * seed) * (0.52 + 0.68 * u);
        float split = 0.055 * glow(y - 0.007, 0.014) + 0.026 * glow(abs(y) - 0.083, 0.011);
        float petalEnd = 1.0 - tip * (split + 0.006 * sin(87.0 * y + key) + 0.002 * cos(159.0 * y));
        float arc = 2.0 * u / petalEnd - 1.0;
        float d = (length(vec2(arc, y / width)) - 1.0) * width * (1.0 + 0.84 * tip);
        if (d > 0.091) { continue; }
        float dropRadius = 0.015 + 0.029 * sq(rnd(key + 314.0));
        vec2 drop = dewPoint(vec2(u, y), key, dropRadius);
        vec2 tiny = (drop - vec2(1.36, 0.67)) * 2.73;
        float condensation = k * step(0.32, rnd(key + 77.0));
        float side = y / width;
        side -= 0.31 * drop.y * sat(1.0 - dot(drop, drop)) * condensation;
        float creases = side + 0.032 * sin(9.0 * u + 9.0 * side + key) + 0.017 * sin(17.0 * u + 17.0 * side);
        float ribs = 16.1 * creases + 0.6 * sin(6.0 * u + key);
        float veil = noise2(vec2(13.1 * creases + seed * 31.0, 7.7 * u));
        float gills = 0.42 * sin(ribs) + 0.27 * sin(2.37 * ribs + seed) + 0.17 * sin(4.73 * ribs + 11.0 * u);
        float fold = cos(4.0 * side) - 0.34 * cos(8.0 * side);
        float tilt = 0.51 * axis.y + 0.36 * axis.x + 0.14 * sway;
        float bounce = 0.38 + 0.25 * tilt + 0.16 * k + 0.07 * seed + 0.18 * tip;
        float scatter = sat(bounce + 0.088 * gills + 0.095 * fold - 0.12 * side * axis.x);
            vec3 ivory = mix(vec3(0.201, 0.148, 0.079), vec3(0.78, 0.676, 0.53), sq(scatter));
        ivory += vec3(0.24, 0.215, 0.175) * scatter + vec3(0.125, 0.092, 0.044) * veil;
        float tipLight = sat(0.48 + 0.66 * tilt + 0.34 * sunlight);
        ivory += vec3(0.36, 0.325, 0.23) * sq(tipLight) * smoothstep(0.24, 1.0, u);
        // Delicate warm honey-amber nectar guides near the golden capitulum throat.
        float guide = abs(creases) - 0.43 * smoothstep(0.05, 0.73, u);
        float branch = abs(fract(guide * 3.18 + 0.5) - 0.5);
        float vein = glow(branch, 0.081) + 0.71 * glow(creases, 0.062);
        float throat = sat(1.0 - 2.05 * u + 0.22 * veil + 0.08 * sin(ribs) + 0.06 * seed);
        vec3 honeyThroat = mix(vec3(0.48, 0.24, 0.032), vec3(0.92, 0.64, 0.18), sat(2.2 * u + 0.20 * gills));
        honeyThroat += vec3(0.42, 0.28, 0.06) * sq(veil) * vein;
        vec3 blade = mix(ivory, honeyThroat, throat * 0.78);
        // Subtle warm translucent vein grooves and silky surface micro-striations.
        float occlusion = smoothstep(0.09,0.75,u+0.16*side);
        blade *= vec3(0.728,0.596,0.428)*(0.398+0.602*occlusion)*(0.68+0.41*sat(0.65+fold-side*axis.x));
        blade *= 1.0 - 0.14 * vein * (0.35 + 0.65 * throat);
        blade += vec3(0.26, 0.19, 0.07) * glow(guide, 0.116) * sq(sat(1.25 - u)) * (0.45 + 0.55 * sunlight);
        blade += vec3(0.32, 0.28, 0.18) * (0.25 + 0.65 * tipLight) * glow(creases, 0.034);
        float filament = 0.5 + 0.5 * cos(81.0 * creases + 0.4 * sin(ribs * 4.0));
        float skin = noise2(vec2(63.0 * creases + 3.0 * sin(14.0 * u), 73.0 * u + key));
        blade *= 0.80 + 0.14 * filament + 0.08 * veil + 0.13 * skin;
        float rim = glow(d, 0.006)+0.44*glow(d+0.023,0.012)*sq(veil);
        blade += vec3(1.62, 1.04, 0.46) * rim * (0.18 + 0.64 * tipLight) * sat(1.74 * u);
        float coc = a + 0.033 * focus * sat(1.61 * q.y) + 0.012 * tip + (1.0 - k) * 0.012;
        blade *= 0.55 + 0.35 * k;
        if (k > 0.5 && d < 0.0) {
            vec2 local = vec2(u * 0.93, y) + vec2(1.79, 3.83) * seed;
            float amount = pollen * sq(sat(1.18 - u)) * (0.28 + 1.08 * veil);
            blade = dusting(blade, local, 0.055, amount, 0.46 + 0.62 * tipLight, a);
        }
        if (condensation > 0.0 && d < 0.0) {
            vec2 sunVec = vec2(0.471 * axis.x + 0.882 * axis.y, 0.882 * axis.x - 0.471 * axis.y);
            blade = nectar(blade, drop, sunVec, a / dropRadius);
            blade = nectar(blade, tiny, sunVec, 2.73 * a / dropRadius);
        }
        float shadow = glow(d, 0.026) * ink(d - 0.038, 0.032) * ink(u - 1.036, 0.079);
        float gate = ink(abs(idx-sectorPos)-1.391,0.107)*smoothstep(0.0,0.039,u)*ink(u-1.09,0.029);
        c *= 1.0 - 0.44 * shadow * gate;
        c = mix(c, blade, ink(d, coc)*gate);
    }
    return c;
}
vec3 filaments(vec3 base, vec2 p, float a, float side) {
    if (abs(p.x)>0.671 || abs(p.y)>0.536) { return base; }
    float t = 6.2831853*fract(time);
    vec3 c = base;
    for (int j = 0; j<23; j++) {
        float id = float(j)+31.0*side;
        float h = rnd(id+117.0);
        vec2 dir = unit(3.14159265*(float(j)+0.12+0.67*h)/23.0);
        dir.y *= side;
        vec2 root = dir*vec2(0.337,0.174)+vec2(0.0,0.053);
        vec2 d = p-root;
        if (abs(d.x)>0.318 || abs(d.y)>0.316) { continue; }
        float pulse = sin(t*3.0+5.0*dir.x-4.0*dir.y+1.69*h);
        vec2 span = vec2(0.136*dir.x+0.031*pulse,0.097+0.086*dir.y);
        span *= (0.31+0.52*h)*(0.78+0.37*opening);
        vec2 bend = vec2(0.042*dir.x+0.013*pulse,-0.069)*(0.6+0.45*h);
        vec2 chord = d-span*sat(dot(d,span)/dot(span,span));
        if (dot(chord,chord)>0.010609) { continue; }
        float arc = 1.0;
        vec2 last = vec2(0.0);
        for (int i = 1; i<=6; i++) {
            float u = float(i)/6.0;
            vec2 knot = u*span+2.0*u*(1.0-u)*bend;
            arc = min(arc,lineDist(d,last,knot));
            last = knot;
        }
        float fade = sat(dot(d,span)/dot(span,span));
        vec3 stalk = mix(vec3(0.193,0.018,0.008),vec3(1.44,0.623,0.051),fade);
        c = mix(c,stalk,ink(arc-0.0038+0.0016*fade,a));
        float width = 0.0057+0.0061*h;
        vec2 cup = spin(d-span,0.61*dir.x);
        float bud = length(cup*vec2(0.87,1.07));
        vec3 pearl = mix(vec3(0.621,0.118,0.003),vec3(0.918,0.331,0.026),smoothstep(0.59,0.94,h));
        pearl *= 0.38+1.4*sat(cup.y/width+0.38);
        pearl += vec3(1.58,0.96,0.14)*glow(length(cup-vec2(0.23,0.46)*width),0.37*width);
        c = mix(c,pearl,ink(bud-width,a));
        c += vec3(0.155,0.083,0.021)*glow(bud,width*1.7)*ink(bud-0.061,0.027)*pollen*(1.0+0.77*pulse);
    }
    return c;
}

vec3 shadeFloretCrown(vec2 head, vec2 xy, float key, float param, float dist, float edge, float width, float aspect, float a) {
    float lift = 0.25 + 0.75 * sat(0.57 + xy.y * 0.45 + 0.27 * xy.x - 0.36 * dot(xy, xy));
    float sunlightGate = (0.38 + 0.51 * sunlight) * (0.58 + 0.78 * key) * lift;
    float lobe = cos(5.0 * angleOf(head) + 21.0 * key);
    float rad = length(head) - 0.108 * lobe;
    float inner = glow(rad - 0.646, 0.185);
    float cap = ink(rad - 0.992, 0.75 * a / (width * aspect));
    float rib = 0.55 + 0.42 * glow(edge - 0.37, 0.23) + 0.23 * sq(cos(8.0 * edge));
    vec3 stemShade = mix(vec3(0.068, 0.008, 0.003), vec3(1.18, 0.32, 0.012), sq(param) * rib);
    stemShade += vec3(1.48, 0.62, 0.08) * glow(dist, 0.004) * param;
    float textureLight = 0.51 + 0.64 * noise2(4.2 * head + vec2(key * 11.0));
    float flare = sat(0.48 + 0.49 * lobe + 0.46 * head.y + 0.29 * head.x);
    vec3 crown = vec3(0.055, 0.006, 0.002) + vec3(1.67, 0.533, 0.012) * inner * (0.42 + 0.80 * flare);
    crown += vec3(1.27, 0.431, 0.075) * glow(rad - 0.89, 0.101) * flare;
    float glint = length(head - vec2(0.181, 0.16));
    crown += vec3(3.15, 2.18, 0.44) * glow(glint, 0.175) * smoothstep(0.24, 0.88, key);
    // Glistening sunlit nectar dew bead perched on selected upper florets.
    float beadOn = step(0.39, key) * smoothstep(-0.69, 0.33, xy.y + 0.25 * xy.x);
    vec2 beadP = (head - vec2(0.06, 0.28)) * 1.12;
    float beadR = length(beadP);
    float beadMask = ink(beadR - 0.56, 0.16) * beadOn;
    vec3 beadCol = vec3(0.95, 0.52, 0.08) * (0.45 + 0.55 * sat(-beadP.y + 0.35));
    beadCol += vec3(4.2, 3.3, 1.8) * glow(length(beadP - vec2(0.16, 0.24)), 0.16);
    crown = mix(crown, beadCol, beadMask * 0.86);
    crown *= 0.68+0.19*sq(lobe)+0.19*glow(rad-0.78,0.09);
    vec3 dew = nectar(crown,head*1.18,vec2(0.293,0.956),a/width);
    crown = mix(crown,dew,0.18+0.71*smoothstep(0.15,0.84,key))*vec3(1.0,0.721,0.237);
    crown *= 0.73+0.73*noise2(13.0*head+vec2(key*148.0));
    stemShade += vec3(0.546,0.198,0.006)*textureLight*param;
    vec3 gold = mix(stemShade, crown, cap) * sunlightGate * textureLight;
    return dusting(gold, head * width + vec2(key), 0.023, pollen * 0.75, 0.36 + 0.82 * lift, a);
}

// The unopened florets form a second, tighter spiral. Squared radius
// gives the index, so only a thin annulus can contribute to this pixel.
vec3 heart(vec3 base, vec2 v, float a) {
    vec2 g = (v-vec2(0.0,0.132))*vec2(1.0,1.662);
    g.y += 0.69*sq(g.x);
    float pitch = 0.0152;
    vec2 st = spin(g/pitch,0.36*length(g)+0.11*opening);
    float r = length(st);
    if (r>16.67) { return base; }
    float start = floor(sq(max(0.0,r-1.35)));
    vec2 ray = unit(start*2.39996323);
    float best = 1.711;
    vec2 hit = vec2(0.0);
    float id = 0.0;
    for (int i = 0; i<91; i++) {
        float m = start+float(i);
        if (m>sq(r+1.35) || m>=237.0) { break; }
        vec2 xy = ray*sqrt(m+0.5);
        ray = vec2(-0.73736888*ray.x-0.67549029*ray.y,0.67549029*ray.x-0.73736888*ray.y);
        vec2 d = st-xy;
        float z = dot(d,d);
        if (z<best) { hit = d; id = m; best = z; }
    }
    float key = rnd(id+91.0);
    float rad = sqrt(best);
    float lobe = cos(angleOf(hit)*5.0+6.16*key);
    float rim = rad-0.756-0.116*lobe;
    float incidence = sat(0.28+dot(hit,vec2(0.77,0.81))+0.49*key);
    float recess = glow(rad,0.472);
    vec3 husk = mix(vec3(0.262,0.066,0.001),vec3(0.891,0.321,0.006),incidence);
    husk *= 1.0-0.72*recess;
    husk += vec3(0.71,0.31,0.016)*glow(rim,0.152)*incidence;
    husk += vec3(1.23,0.64,0.13)*sq(key)*glow(length(hit-vec2(0.23,0.41)),0.17);
    husk *= (0.407+0.557*sunlight+0.092*sin(r*0.866))*(0.55+0.66*key)*(0.56+0.72*noise2(st*3.3));
    vec3 c = mix(base,husk,ink(rim-0.23,a*1.09/pitch));
    return dusting(c,st*pitch,0.023,pollen*0.54*ink(r-15.21,1.32),0.628,a);
}

vec3 capitulum(vec3 base, vec2 p, float a) {
    vec2 v = p-vec2(0.0,0.024);
    // Let the soft shadow extend past the bounds of the florets.
    float dome = oval(v,vec2(0.339,0.197));
    float occlusion = glow(dome+0.01,0.057)*ink(dome-0.161,0.086);
    vec3 c = base*(1.0-0.76*occlusion);
    if (abs(v.x)>0.493 || abs(v.y)>0.421) { return c; }
    float t = 6.2831853*fract(time);
    c = mix(c,vec3(0.065,0.008,0.002),ink(dome,0.022));
    vec2 summit = vec2(v.x,v.y-0.132+0.69*sq(v.x));
    float capR = length(summit*vec2(1.0,1.662));
    if (capR<0.265) { c = heart(c,v,a); }
    vec2 ray = vec2(1.0,0.0);
    float best = -1.0;
    float dist = 1.0;
    float param = 0.0;
    vec2 head = vec2(0.0);
    vec2 xy = vec2(0.0);
    float key = 0.0;
    float width = 0.0;
    float edge = 0.0;
    float aspect = 1.0;
    for (int m = 0; m<111; m++) {
        float seed = float(m);
        float r2 = 0.218+0.782*(seed+0.5)/111.0;
        vec2 uv = ray*sqrt(r2);
        ray = vec2(-0.73736888*ray.x-0.67549029*ray.y,0.67549029*ray.x-0.73736888*ray.y);
        vec2 root = vec2(0.302*uv.x,0.162*uv.y+0.041*(1.0-r2));
        vec2 d = v-root;
        if (abs(d.x)>0.173 || abs(d.y)>0.213) { continue; }
        if (d.y< -0.071 || abs(d.x)>0.067+0.105*abs(uv.x)) { continue; }
        float h = rnd(seed+359.0);
        vec2 axis = vec2(0.072*uv.x,0.064+0.052*uv.y-0.022*r2);
        float open = 0.845+0.34*opening+0.26*h;
        vec2 stem = axis*open;
        stem.x += 0.007*sin(3.0*t+12.0*h+uv.x*4.0);
        float s = sat(dot(d,stem)/dot(stem,stem));
        float size = 0.013+0.0085*h+0.012*r2;
        vec2 cup = (d-stem)/size;
        float rim = 0.833-0.202*uv.y-0.103*r2;
        cup.y /= rim;
        float outside = length(d-stem*s)-size*(0.51+0.39*s);
        float top = length(cup);
        float border = (top-1.0)*size*rim;
        if (min(outside,border)>a+0.003) { continue; }
        float scallop = cos(5.0*angleOf(cup)+21.0*h);
        float silhouette = min(outside,border-0.003*scallop);
        float z = 0.48-0.26*uv.y-0.194*r2+0.081*s+0.034*h-0.36*smoothstep(-a,a,silhouette);
        float above = smoothstep(0.159,0.226,capR);
        z -= 0.49*(1.0-above)*smoothstep(-0.521,-0.119,uv.y);
        if (z>best) {
            best = z;
            dist = silhouette;
            param = s;
            edge = dot(d-stem*s,vec2(stem.y,-stem.x))/(size*length(stem));
            head = cup;
            xy = uv;
            key = h;
            width = size;
            aspect = rim;
        }
    }
    if (best<0.0) { return c; }
    vec3 gold = shadeFloretCrown(head,xy,key,param,dist,edge,width,aspect,a);
    float cover = ink(dist,a)*smoothstep(0.0,0.124,best+0.024);
    float emergence = smoothstep(0.139,0.239,capR+0.012*key);
    cover *= mix(1.0,emergence,smoothstep(-0.67,-0.21,xy.y));
    gold += vec3(0.82,0.352,0.035)*glow(dist,0.0021)*sq(param)*sat(0.44+xy.y);
    return mix(c,gold,cover);
}

vec3 daisy(vec3 under, vec2 p, float a) {
    vec3 c = under;
    float stem = abs(p.x-0.17*p.y-0.08*sin(2.0*p.y))-0.046;
    vec3 green = mix(vec3(0.008,0.026,0.012),vec3(0.118,0.15,0.029),smoothstep(-0.031,0.055,stem));
    c = mix(c,green,ink(max(p.y,stem),a+0.042*abs(p.y)));
    if (abs(p.x)>1.68 || abs(p.y)>1.19) { return c; }
    c = corolla(c,p,a,0.0);
    c = corolla(c,p,a,1.0);
    vec2 disc = p*vec2(0.823,0.972);
    c = filaments(c,disc,0.87*a,1.0);
    c = capitulum(c,disc,0.87*a);
    return filaments(c,disc,0.87*a,-1.0);
}

// Moss grows on a set of rounded stones. Sample the same weathered
// surface for the silhouette, the local gradient and the damp hollows.
vec3 hummock(vec3 base, vec2 coord, float t) {
    if (coord.x>0.083 || coord.y>0.163) { return base; }
    vec2 p = coord+vec2(0.82,-0.07)+vec2(0.085*(travel-0.5),0.047*(altitude-0.5));
    vec3 c = base;
    for (int j = 0; j<7; j++) {
        float k = float(j);
        float rand = hashCell(vec2(k,27.1));
        float h = 0.143+0.214*rand;
        float lean = -0.08*rand+0.02*breeze+0.009*sin(3.0*t+7.0*rand);
        vec2 b = vec2(0.026*k-0.057,-0.423);
        vec2 v = p-b;
        float u = clamp(v.y/h,0.0,1.0);
        float shift = lean*u*u+0.063*u*(1.0-u);
        float width = (0.0051-0.0021*u)*(1.0+0.37*rand);
        float s = v.x-shift;
        float stem = length(vec2(s,v.y-u*h))-width;
        if (stem>0.057) { continue; }
        float blur = 0.0019+0.0041*rand;
        vec3 stemColor = vec3(0.043,0.019,0.004)+vec3(1.29,0.582,0.113)*glow(s-width,0.0011+blur*0.29);
        c = mix(c,stemColor,ink(stem,blur));
        vec2 bud = (v-vec2(lean,h))/(0.015+0.013*rand);
        bud.y += 0.26*bud.x;
        float g = noise2(bud*6.0);
        float d = length(bud*vec2(1.0,1.5))-0.77-0.41*g;
        vec3 cup = vec3(0.191,0.051,0.003)*(0.19+g)+vec3(1.06,0.58,0.19)*glow(d,0.16)*sat(bud.y+0.51+0.52*bud.x);
        cup += vec3(1.57,1.28,0.716)*sq(sq(g))*smoothstep(-0.52,0.48,bud.y);
        c = mix(c,cup,ink(d,blur*61.0));
    }
    if (p.x>0.516 && p.y> -0.481) { return c; }
    float coarse = 0.53*noise2(p*18.0)+0.31*noise2(p*46.0)+0.16*noise2(p*90.0);
    float medium = noise2(p*106.0);
    float grain = 0.36*medium+0.64*noise2(p*281.0);
    float cover = 0.065*(coarse-0.5)+0.016*medium+0.008*grain;
    // Extend the bank into damp leaf litter on tall frames.
    if (p.y< -0.46) {
        float rise = max(-p.y-0.49,0.0);
        float root = 0.16+0.236*smoothstep(0.0,0.44,rise)+0.083*sin(8.1*rise);
        float grade = p.x-root+0.32*(coarse-0.5)-0.042*(medium-0.5);
        float mask = ink(max(grade,p.y+0.545),0.021);
        float strata = noise2(vec2((p.x+0.08*coarse)*35.0,13.0*p.y));
        float damp = smoothstep(0.28,0.85,coarse+0.44*medium-0.29*grain);
        vec3 bed = mix(vec3(0.073,0.031,0.013),vec3(0.102,0.136,0.012),damp);
        bed *= (0.28+grain)*sq(0.19+strata)*(0.22+0.75*glow(grade,0.127));
        bed += vec3(0.78,0.417,0.084)*sq(medium)*sq(grain)*glow(grade+0.009,0.023);
        c = mix(c,bed,mask);
    }
    for (int j = 0; j<4; j++) {
        float k = float(j);
        vec2 b = vec2(0.072*k-0.064,-0.556-0.049*k+0.137*sin(1.1*k+0.39));
        vec2 radii = vec2(0.224-0.004*k,0.146+0.025*cos(k*3.1));
        vec2 q = (p-b)/radii;
        float rd = length(q);
        float d = (rd-1.0)*radii.y-cover;
        if (d>0.023) { continue; }
        vec3 normal = normalize(vec3(q,0.09+sqrt(sat(1.0-dot(q,q))))+vec3(0.57*(grain-0.45),0.69*(medium-0.58),0.14*coarse));
        float crest = sat(dot(normal,vec3(0.624,0.775,-0.076)));
        float leaf = smoothstep(0.35,0.77,coarse+0.43*q.y-0.22*medium);
        vec3 rock = mix(vec3(0.008,0.004,0.002),vec3(0.195,0.099,0.046),coarse*grain);
        rock += vec3(0.46,0.349,0.26)*glow(normal.x-0.61,0.094)*sq(crest)*sq(grain);
        vec3 moss = vec3(0.112,0.142,0.009)*sq(medium)+vec3(0.241,0.136,0.011)*grain;
        vec3 pebble = mix(rock,moss,leaf)*(0.14+1.35*sq(crest))*(0.5+grain);
        pebble += vec3(2.37,1.17,0.365)*sq(sq(grain))*crest*glow(d+0.014,0.031);
        float rim = glow(d,0.003)*crest;
        pebble += vec3(0.85,0.375,0.022)*rim;
        c *= 1.0-0.56*glow(d,0.012)*ink(d-0.018,0.005);
        c = mix(c,pebble,ink(d,0.0024+0.0014*k));
        float phi = angleOf(q)+0.007*sin(46.0*q.x);
        float station = phi*109.0+4.9*grain+1.7*medium;
        float id = floor(station);
        float seed = hashCell(vec2(id,k));
        float hair = abs(fract(station)-0.5)-0.169;
        float tips = ink(hair,0.31)*ink(d-0.019*seed,0.004)*smoothstep(-0.005,0.001,d);
        c = mix(c,vec3(1.41,0.714,0.133)*sq(crest)*seed,tips*leaf);
    }
    return c;
}

vec4 draw(vec2 pixel) {
    vec2 p = meadow(pixel);
    float t = 6.2831853*fract(time);
    vec3 c = sampleScene(pixel);
    for (int j = 0; j<5; j++) {
        if (j>=3 && p.y> -0.47) { break; }
        float l = float(j);
        float freq = 4.4-0.85*min(2.71,l)+0.157*sin(l*8.1);
        vec2 q = p*vec2(freq,1.0)+vec2(0.71*l-0.32*travel,0.08*l);
        float id = floor(q.x);
        float h = hashCell(vec2(id*3.0+19.0,l+28.0));
        float scatter = hashCell(vec2(id+214.0,l+75.0));
        float s = 0.058+0.03*h+0.028*l;
        vec2 v = vec2((fract(q.x)-0.5)/freq,q.y+0.088+0.21*l-0.31*h+0.17*step(2.5,l)+0.256*(scatter-0.5));
        v.x += 0.018*sin(2.0*t+15.0*h+v.y*3.0)+0.012*breeze;
        float haze = (0.19+0.093*l)*ink(p.y+0.66*step(2.5,l)-0.49*(1.0-step(2.5,l)),0.138);
        vec2 head = spin(v/(s*(0.72+0.39*scatter)),0.648-h*1.237);
        float rim = oval(head,vec2(0.723,0.364));
        float soft = 0.29+0.54*focus;
        vec3 bud = mix(c,vec3(0.026,0.066,0.018),ink(max(head.y,abs(head.x)-0.052),0.32));
        float lobe = sin(9.0*angleOf(head)+h*43.0);
        bud = mix(bud,vec3(0.287,0.227,0.104)*(0.49+0.86*scatter),ink(rim-0.066*lobe,soft));
        bud = mix(bud,vec3(0.29,0.109,0.014),ink(length(head)-0.31,soft));
        c = mix(c,bud,haze*(1.0-smoothstep(0.39,0.5,abs(fract(q.x)-0.5))));
    }
    c = hummock(c,p,t);
    vec2 v = spin(p-flower(),-0.43+0.135*breeze);
    c = daisy(c,v/0.674,0.83*scaleView()/(magnification()*0.674)+0.0011*focus);
    vec2 shade = (p-thorax(t)+vec2(0.101,0.35))*vec2(3.47,6.2);
    c *= 1.0-0.53*exp(-dot(shade,shade))*(1.0-hover);
    if (p.y< -0.572) {
        float fall = smoothstep(0.598,1.34,-p.y);
        vec3 shadeLeaf = vec3(0.005,0.014,0.001);
        for (int i = 0; i<8; i++) {
            float k = float(i);
            float h = rnd(17.0+k);
            vec2 start = vec2(0.83-0.17*k,-1.27+0.19*h);
            vec2 axis = unit(0.61+1.74*h+0.047*sin(2.0*t+k));
            vec2 delta = p-start;
            float w = dot(delta,axis);
            float s = dot(delta,vec2(-axis.y,axis.x))-0.124*sin(w*4.0+12.0*h);
            float edge = oval(vec2(w,s),vec2(0.723,0.041+0.063*h));
            vec3 blade = shadeLeaf+vec3(0.129,0.157,0.016)*glow(s-0.024,0.034)*(0.51+0.42*cos(s*63.0));
            blade += vec3(0.254,0.175,0.035)*glow(edge,0.013)*sat(0.43+8.0*s);
            c = mix(c,blade,ink(edge,0.026+0.032*h)*fall);
        }
        c *= 1.0-0.42*fall;
    }
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

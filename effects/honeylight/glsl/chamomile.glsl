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

vec2 meadow(vec2 pix) {
    float width = smoothstep(0.76,1.68,resolution.x/resolution.y);
    float lens = (0.84+0.16*width)*(0.86+0.28*approach);
    // Leave space for the full wing stroke during the climb.
    float clearance = smoothstep(0.035,0.51,hover);
    float magnify = 1.05+(0.127-0.091*clearance)*approach;
    vec2 track = vec2((0.13+0.23*width)*(travel-0.5),0.106*(altitude-0.5));
    vec2 aim = vec2(0.066+0.081*(1.0-width),0.042+0.009*hover);
    return (view(pix)/lens+track)/magnify+aim;
}
vec2 flower() {
    return vec2(0.213+0.092*(breeze-0.5),-0.125+0.022*sin(12.566371*fract(time)));
}

// Tangent-space dust. Shade each grain as a translucent husk with a
// raised rim and a small contact shadow. Coordinates follow the carrier.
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
    float t = 6.2831853*fract(time);
    float count = 17.0-4.0*k;
    float offset = 0.113+0.246*k+0.039*sin(t*2.0);
    vec2 q = vec2(p.x,(p.y+(0.226-0.098*k)*p.x*p.x-0.042*k)*2.15);
    float radial = length(q);
    if (radial>1.51 || radial<0.183) { return base; }
    float nearPetal = floor((angleOf(q)-offset)*count*0.15915494+0.5);
    vec3 c = base;
    for (int j = 0; j<3; j++) {
        float idx = nearPetal+float(j)-1.0;
        float key = floor(fract((idx+0.25)/count)*count)+87.0*k;
        float seed = rnd(key+27.0);
        float sway = sin(3.0*t+seed*21.0);
        vec2 axis = unit(6.2831853*idx/count+offset+0.047*(seed-0.5));
        float reach = 0.943+0.212*seed+0.184*opening-0.229*k+0.044*breeze*sway;
        float x = dot(q,axis);
        float u = (x-0.189)/(reach-0.189);
        if (u<0.0 || u>1.12) { continue; }
        float bend = sq(u)*(0.122*(seed-0.5)+0.023*sway)+0.036*sin(5.0*u+seed*12.0);
        float y = dot(q,vec2(-axis.y,axis.x))-bend;
        float tip = smoothstep(0.61,1.0,u);
        float width = (0.141+0.053*k+0.025*seed)*(0.51+0.69*u);
        float split = 0.057*glow(y-0.007,0.014)+0.028*glow(abs(y)-0.083,0.011);
        float petalEnd = 1.0-tip*(split+0.006*sin(87.0*y+key)+0.002*cos(159.0*y));
        float arc = 2.0*u/petalEnd-1.0;
        float d = (length(vec2(arc,y/width))-1.0)*width*(1.0+0.84*tip);
        if (d>0.091) { continue; }
        float dropRadius = 0.014+0.027*sq(rnd(key+314.0));
        vec2 drop = dewPoint(vec2(u,y),key,dropRadius);
        vec2 tiny = (drop-vec2(1.36,0.67))*2.73;
        float condensation = k*step(0.39,rnd(key+77.0));
        float side = y/width;
        side -= 0.31*drop.y*sat(1.0-dot(drop,drop))*condensation;
        float creases = side+0.032*sin(9.0*u+9.0*side+key)+0.017*sin(17.0*u+17.0*side);
        float ribs = 16.1*creases+0.6*sin(6.0*u+key);
        float veil = noise2(vec2(13.1*creases+seed*31.0,7.7*u));
        float gills = 0.42*sin(ribs)+0.27*sin(2.37*ribs+seed)+0.17*sin(4.73*ribs+11.0*u);
        float fold = cos(4.0*side)-0.34*cos(8.0*side);
        float tilt = 0.51*axis.y+0.36*axis.x+0.14*sway;
        float bounce = 0.27+0.23*tilt+0.14*k+0.07*seed+0.19*tip;
        float scatter = sat(bounce+0.091*gills+0.092*fold-0.14*side*axis.x);
        vec3 porcelain = mix(vec3(0.047,0.043,0.115),vec3(0.781,0.699,0.593),sq(scatter));
        porcelain += vec3(0.167,0.149,0.144)*scatter+vec3(0.102,0.073,0.039)*veil;
        float tipLight = sat(0.44+0.66*tilt+0.3*sunlight);
        porcelain += vec3(0.267,0.24,0.169)*sq(tipLight)*smoothstep(0.31,1.0,u);
        // The nectar guides branch at the throat and lose pigment at the tips.
        float guide = abs(creases)-0.43*smoothstep(0.05,0.73,u);
        float branch = abs(fract(guide*3.18+0.5)-0.5);
        float vein = glow(branch,0.081)+0.71*glow(creases,0.062);
        float throat = sat(1.0-1.27*u+0.32*veil+0.15*sin(ribs)+0.09*seed);
        vec3 violet = mix(vec3(0.071,0.004,0.029),vec3(0.263,0.047,0.225),sat(2.9*u+0.19*gills));
        violet += vec3(0.56,0.201,0.166)*sq(veil)*vein;
        vec3 blade = mix(porcelain,violet,throat);
        blade *= 1.0-0.51*vein*throat;
        float interference = 0.5+0.5*sin(13.0*u+1.72*side+3.0*seed-0.63*sway);
        vec3 prism = mix(vec3(0.011,0.193,0.29),vec3(0.29,0.031,0.122),interference);
        blade += prism*glow(guide,0.116)*sq(sat(1.42-u));
        blade += vec3(0.021,0.163,0.21)*glow(d+0.012,0.018)*throat;
        blade += vec3(0.121,0.031,0.191)*sq(gills)*tip;
        blade += vec3(0.36,0.239,0.291)*(0.22+0.7*tipLight)*glow(creases,0.033);
        float filament = 0.5+0.5*cos(81.0*creases+0.4*sin(ribs*4.0));
        float skin = noise2(vec2(63.0*creases+3.0*sin(14.0*u),73.0*u+key));
        blade *= 0.741+0.18*filament+0.099*veil+0.174*skin;
        float rim = glow(d,0.006);
        blade += vec3(1.44,0.789,0.34)*rim*(0.12+0.58*tipLight)*sat(1.74*u);
        float coc = a+0.033*focus*sat(1.61*q.y)+0.012*tip+(1.0-k)*0.012;
        blade *= 0.54+0.46*k;
        if (k>0.5 && d<0.0) {
            vec2 local = vec2(u*0.93,y)+vec2(1.79,3.83)*seed;
            float amount = pollen*sq(sat(1.125-u))*(0.24+1.04*veil);
            blade = dusting(blade,local,0.057,amount,0.4+0.55*tipLight,a);
        }
        if (condensation>0.0 && d<0.0) {
            vec2 sun = vec2(0.471*axis.x+0.882*axis.y,0.882*axis.x-0.471*axis.y);
            blade = nectar(blade,drop,sun,a/dropRadius);
            blade = nectar(blade,tiny,sun,2.73*a/dropRadius);
        }
        float shadow = glow(d,0.026)*ink(d-0.038,0.032)*ink(u-1.036,0.079);
        c *= 1.0-0.49*shadow;
        c = mix(c,blade,ink(d,coc));
    }
    return c;
}

// Each point in the spiral roots a separate tubular floret. Project the
// stalk and its crown before testing which one hides the others.
// Fine stamens unfurl around the disk. The near arc crosses the front
// of the crown while the opposite arc is occluded by the florets.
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
        vec2 span = vec2(0.19*dir.x+0.031*pulse,0.108+0.104*dir.y);
        span *= (0.31+0.52*h)*(0.78+0.37*opening);
        vec2 bend = vec2(0.042*dir.x+0.013*pulse,-0.069)*(0.6+0.45*h);
        float arc = 1.0;
        vec2 last = vec2(0.0);
        for (int i = 1; i<=6; i++) {
            float u = float(i)/6.0;
            vec2 knot = u*span+2.0*u*(1.0-u)*bend;
            arc = min(arc,lineDist(d,last,knot));
            last = knot;
        }
        float fade = sat(dot(d,span)/dot(span,span));
        vec3 stalk = mix(vec3(0.193,0.018,0.008),vec3(1.44,0.623,0.089),fade);
        c = mix(c,stalk,ink(arc-0.0038+0.0016*fade,a));
        float width = 0.007+0.008*h;
        vec2 cup = spin(d-span,0.61*dir.x);
        float bud = length(cup*vec2(0.87,1.07));
        vec3 pearl = mix(vec3(0.713,0.133,0.008),vec3(0.056,0.62,0.69),smoothstep(0.59,0.94,h));
        pearl *= 0.38+1.4*sat(cup.y/width+0.38);
        pearl += vec3(4.0,2.31,0.789)*glow(length(cup-vec2(0.23,0.46)*width),0.37*width);
        c = mix(c,pearl,ink(bud-width,a));
        c += vec3(0.155,0.083,0.021)*glow(bud,width*1.7)*ink(bud-0.061,0.027)*pollen*(1.0+0.77*pulse);
    }
    return c;
}

vec3 capitulum(vec3 base, vec2 p, float a) {
    vec2 v = p-vec2(0.0,0.024);
    // Let the soft shadow extend past the bounds of the florets.
    float dome = oval(v,vec2(0.339,0.197));
    float occlusion = glow(dome+0.01,0.057)*ink(dome-0.161,0.086);
    vec3 c = base*(1.0-0.76*occlusion);
    if (abs(v.x)>0.483 || abs(v.y)>0.418) { return c; }
    float t = 6.2831853*fract(time);
    c = mix(c,vec3(0.065,0.008,0.002),ink(dome,0.022));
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
        float r2 = (seed+0.5)/111.0;
        vec2 uv = ray*sqrt(r2);
        ray = vec2(-0.73736888*ray.x-0.67549029*ray.y,0.67549029*ray.x-0.73736888*ray.y);
        vec2 root = vec2(0.302*uv.x,0.162*uv.y+0.041*(1.0-r2));
        vec2 d = v-root;
        if (abs(d.x)>0.119 || abs(d.y)>0.205) { continue; }
        float h = rnd(seed+359.0);
        vec2 axis = vec2(0.072*uv.x,0.064+0.059*uv.y-0.051*r2);
        float open = 0.845+0.34*opening+0.26*h;
        vec2 stem = axis*open;
        stem.x += 0.007*sin(3.0*t+12.0*h+uv.x*4.0);
        float s = sat(dot(d,stem)/dot(stem,stem));
        float size = 0.025+0.012*h;
        vec2 cup = (d-stem)/size;
        float rim = 0.84-0.29*uv.y-0.173*r2;
        cup.y /= rim;
        float outside = length(d-stem*s)-size*(0.51+0.39*s);
        float top = length(cup);
        float border = (top-1.0)*size*rim;
        if (min(outside,border)>a) { continue; }
        float scallop = cos(5.0*angleOf(cup)+21.0*h);
        float silhouette = min(outside,border-0.003*scallop);
        float z = 0.48-0.26*uv.y-0.194*r2+0.081*s+0.034*h-0.36*smoothstep(-a,a,silhouette);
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
    float lift = 0.27+0.72*sat(0.57+xy.y*0.45+0.27*xy.x-0.36*dot(xy,xy));
    float sunlightGate = (0.38+0.56*sunlight)*(0.59+0.77*key)*lift;
    float lobe = cos(5.0*angleOf(head)+21.0*key);
    float rad = length(head)-0.108*lobe;
    float inner = glow(rad-0.646,0.185);
    float cap = ink(rad-0.992,0.75*a/(width*aspect));
    float rib = 0.57+0.39*glow(edge-0.37,0.23)+0.23*sq(cos(8.0*edge));
    vec3 stemShade = mix(vec3(0.089,0.009,0.005),vec3(1.13,0.241,0.006),sq(param)*rib);
    stemShade += vec3(1.36,0.482,0.052)*glow(dist,0.004)*param;
    float textureLight = 0.69+0.53*noise2(4.2*head+vec2(key*11.0));
    float flare = sat(0.48+0.49*lobe+0.46*head.y+0.29*head.x);
    vec3 crown = vec3(0.071,0.006,0.003)+vec3(2.06,0.682,0.027)*inner*(0.41+0.79*flare);
    crown += vec3(1.31,0.543,0.128)*glow(rad-0.89,0.101)*flare;
    float glint = length(head-vec2(0.181,0.16));
    crown += vec3(2.82,1.81,0.27)*glow(glint,0.183)*smoothstep(0.27,0.89,key);
    vec3 gold = mix(stemShade,crown,cap)*sunlightGate*textureLight;
    gold = dusting(gold,head*width+vec2(key),0.039,pollen*0.53,0.43+0.96*lift,a);
    return mix(c,gold,ink(dist,a));
}

vec3 daisy(vec3 under, vec2 p, float a) {
    vec3 c = under;
    float stem = abs(p.x-0.17*p.y-0.08*sin(2.0*p.y))-0.046;
    vec3 green = mix(vec3(0.008,0.026,0.012),vec3(0.118,0.15,0.029),smoothstep(-0.031,0.055,stem));
    c = mix(c,green,ink(max(p.y,stem),a+0.042*abs(p.y)));
    if (abs(p.x)>1.58 || abs(p.y)>1.08) { return c; }
    c = corolla(c,p,a,0.0);
    c = corolla(c,p,a,1.0);
    c = filaments(c,p,a,1.0);
    c = capitulum(c,p,a);
    return filaments(c,p,a,-1.0);
}

vec4 draw(vec2 pixel) {
    vec2 p = meadow(pixel);
    float t = 6.2831853*fract(time);
    vec3 c = sampleScene(pixel);
    for (int j = 0; j<5; j++) {
        if (j>=3 && p.y> -0.47) { break; }
        float l = float(j);
        vec2 q = p*vec2(4.4-0.85*min(2.7,l),1.0)+vec2(0.71*l-0.32*travel,0.08*l);
        float id = floor(q.x);
        float h = hashCell(vec2(id,l));
        float s = 0.058+0.03*h+0.028*l;
        vec2 v = vec2((fract(q.x)-0.5)/(4.4-0.85*min(2.7,l)),q.y+0.088+0.21*l-0.31*h+0.17*step(2.5,l));
        v.x += 0.018*sin(2.0*t+15.0*h+v.y*3.0)+0.012*breeze;
        float haze = (0.21+0.16*l)*ink(p.y+0.66*step(2.5,l)-0.49*(1.0-step(2.5,l)),0.138);
        vec2 head = spin(v/s,0.46-h*0.87);
        float rim = oval(head,vec2(0.86,0.375));
        float soft = 0.29+0.54*focus;
        vec3 bud = mix(c,vec3(0.026,0.066,0.018),ink(max(head.y,abs(head.x)-0.052),0.32));
        bud = mix(bud,vec3(0.351,0.241,0.133),ink(rim,soft));
        bud = mix(bud,vec3(0.29,0.109,0.014),ink(length(head)-0.31,soft));
        c = mix(c,bud,haze*(1.0-smoothstep(0.39,0.5,abs(fract(q.x)-0.5))));
    }
    vec2 v = spin(p-flower(),-0.21+0.17*breeze);
    c = daisy(c,v/0.304,0.89*scaleView()/0.304+0.002*focus);
    vec2 shade = (v+vec2(0.124+0.21*hover,0.026))*vec2(4.6,10.5);
    c *= 1.0-0.53*exp(-dot(shade,shade))*(1.0-hover);
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

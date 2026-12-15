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

vec3 film(vec3 c) {
    vec3 x = max(c,vec3(0.0));
    vec3 mapped = x*(x*2.51+vec3(0.03))/(x*(2.43*x+vec3(0.59))+vec3(0.14));
    return sqrt(clamp(mapped,vec3(0.0),vec3(1.0)));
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

// Project a curved comb of hairs onto a band of the coat. The band
// wraps at the nape. Keep the follicles and their highlights in body space.
vec3 brush(vec3 base, float phi, float depth, float count, float span, float key, float sun, vec3 pigment, float aa) {
    if (depth< -0.32 || depth>1.44) { return base; }
    float meridian = phi*0.159154943*count;
    float root = floor(meridian);
    vec3 c = base;
    for (int j = -2; j<=2; j++) {
        float slot = root+float(j);
        float seed = hashCell(vec2(floor(fract((slot+0.25)/count)*count),key));
        float bend = fract(37.129*seed)-0.5;
        float t = (depth+0.32*fract(seed*211.8))/(0.49+0.94*seed*seed);
        if (t>0.0 && t<1.0) {
            float across = (meridian-slot-0.15-0.7*fract(seed*57.03));
            across -= bend*t*(3.18-0.52*t)+0.34*t*t*(fract(seed*13.17)-0.5);
            float thickness = (0.00181+0.00287*fract(seed*97.7))*(1.0-0.89*t*t);
            float lateral = abs(across)*span;
            float filterWidth = 0.68*aa;
            float cover = ink(lateral-thickness,filterWidth)*sat(1.96*thickness/aa+0.15);
            float sheen = glow(t-0.62+0.44*bend,0.14);
            vec3 strand = pigment*(0.19+1.92*sq(fract(seed*8.16)))*(0.31+t);
            strand += vec3(1.55,0.761,0.208)*sun*(0.246+0.8*t+0.57*sheen)*(0.13+1.41*seed);
            c = mix(c,strand,cover*smoothstep(0.0,0.19,t));
        }
    }
    return c;
}

// Combed surface fibres sweep across the crown, crossing the finer pile.
vec3 floss(vec3 base, vec2 p, float stepSize, float light, vec3 pigment, float a) {
    float station = p.x/stepSize;
    float start = floor(station);
    vec3 c = base;
    for (int i = 0; i<3; i++) {
        float row = start+float(i)-1.0;
        float seed = hashCell(vec2(row,87.0));
        float across = p.y+0.019*sin(p.x*14.0+19.0*seed+6.0*p.y);
        float phase = 6.2831853*(0.5+across/2.37)+seed;
        float k = 114.0+row;
        c = brush(c,phase,0.84*(station-row),273.0,0.00868,k,light,pigment,a);
    }
    return c;
}

vec3 mantle(vec3 base, vec2 b, float t, float a) {
    vec2 q = b*vec2(0.795,1.0);
    float r = length(q);
    if (r>0.489) { return base; }
    vec2 n = q/max(r,0.001);
    float incidence = dot(n,vec2(0.46,0.888));
    float arc = angleOf(q);
    float cowlick = 0.035*sin(arc*7.0+0.39*sin(t*6.0))+0.016*sin(arc*19.0-13.0*r);
    float wave = 0.04*sin(3.0*t+5.0*arc)+0.016*sin(47.0*t);
    float phi = arc-r*(1.05+1.17*n.y)+cowlick+wave*smoothstep(0.22,0.415,r);
    float sun = sat(0.08+1.25*incidence)*(0.45+0.8*sunlight);
    float nap = noise2(q*42.0+vec2(12.5*r,-8.0*r));
    float vane = noise2(139.0*unit(phi)+vec2(8.0*r,0.0));
    float rim = smoothstep(0.185,0.316,r);
    float gold = sat(0.38+0.35*incidence+0.69*nap-0.19*sq(sin(3.0*arc+1.26)));
    vec3 pile = mix(vec3(0.014,0.004,0.001),vec3(0.455,0.178,0.023),sq(gold));
    vec3 wool = pile*(0.073+0.37*nap+0.59*sq(vane));
    wool += vec3(0.81,0.423,0.087)*rim*sun*sq(vane);
    vec3 c = mix(base,wool,ink(r-0.24-0.034*nap-0.026*vane,a));
    // Short overlapping underfur, then longer, sparser backlit guard hairs.
    for (int j = 0; j<3; j++) {
        float k = float(j);
        float radius = 0.239-0.049*k;
        float count = 188.0-27.0*k;
        float u = (r-radius)/(0.069+0.023*nap);
        float angle = phi+0.17*k+0.021*k*sin(arc*4.0+7.0*r+2.1*k);
        c = brush(c,angle,u,count,6.2831853*max(r,0.085)/count,11.0+k,sun*(0.026+rim*0.76),pile,a);
    }
    float reach = 0.079+0.048*nap+0.019*n.y;
    c = brush(c,phi+0.55+0.091*sin(6.0*arc-6.5*r),(r-0.251)/reach,139.0,0.014,72.0,sun*rim,pile,a);
    c = brush(c,phi-0.72+0.23*r,(r-0.238)/(0.056+0.036*nap),217.0,0.0096,46.0,sun*rim*0.67,pile,a);
    float jacket = ink(r-0.229-0.048*nap,0.047);
    if (jacket>0.0) {
        vec2 lay = vec2(-b.x,b.y+0.27*b.x+0.102*sin(6.0*b.x-2.1*b.y)+0.042*sin(10.0*b.y+3.1*b.x));
        float skylight = sat(0.57+2.0*b.y+0.35*b.x);
        vec3 down = mix(vec3(0.019,0.004,0.001),vec3(0.415,0.165,0.027),skylight*nap);
        float glint = glow(lay.y-0.087,0.079);
        float curl = noise2(lay*vec2(21.0,141.0));
        vec3 shade = down*(0.23+0.68*curl)+vec3(0.038,0.035,0.041)*glint*curl;
        c = mix(c,shade,jacket*ink(r-0.189,0.066));
        vec3 overcoat = floss(c,lay,0.078,(0.088+0.49*rim)*skylight*nap,down+glint*vec3(0.057,0.041,0.037),a);
        lay.y += 0.019*sin(lay.x*15.0+8.0*lay.y)+0.31*lay.x+0.057;
        vec3 tufts = floss(overcoat,lay,0.097,0.19*sq(skylight),0.73*down,a);
        c = mix(c,mix(overcoat,tufts,0.7),jacket);
    }
    float clumps = smoothstep(0.26,0.85,noise2(b*vec2(14.0,18.0)));
    return dusting(c,b,0.057,pollen*clumps*0.88*ink(r-0.29,0.019),0.34+sun,a);
}

vec3 gauze(vec3 c, vec2 v, float angle, float span, float a) {
    vec2 p = spin(v,-angle);
    float x = p.x;
    if (x< -0.015 || x>1.353) { return c; }
    p.y = (p.y-0.206*x*(1.28-x))/span;
    float width = 0.049+0.152*x;
    float d = oval(p-vec2(0.653,0.0),vec2(0.646,width));
    if (d>0.05) { return c; }
    float y = p.y;
    // The branching veins cast a fine shadow into the iridescent membrane.
    float costa = abs(y-0.039*x+0.041*sin(5.38*x));
    float radial = abs(y+0.091*x-0.018*sin(9.4*x));
    float vein = min(min(costa,radial),abs(d+0.014)*1.42);
    float branch = lineDist(p,vec2(0.357,-0.044),vec2(0.659,0.117));
    branch = min(branch,lineDist(p,vec2(0.659,0.117),vec2(1.047,0.127)));
    branch = min(branch,lineDist(p,vec2(0.728,-0.059),vec2(0.843,0.121)));
    branch = min(branch,lineDist(p,vec2(1.012,-0.091),vec2(1.106,0.171)));
    branch = min(branch,lineDist(p,vec2(0.912,-0.157),vec2(0.806,-0.06)));
    branch = min(branch,lineDist(p,vec2(0.938,0.123),vec2(0.879,0.188)));
    branch = min(branch,lineDist(p,vec2(1.047,0.127),vec2(1.233,0.055)));
    float mesh = noise2(vec2(41.0*x,71.0*y));
    float filmAngle = 0.78*span+0.38*cos(5.0*x)+1.14*y+0.067*sin(8.0*x+17.0*y);
    float rib = 0.5+0.5*sin(179.0*x+56.0*y+cos(44.0*y));
    vec3 opal = 0.47*cos(vec3(0.23,2.34,4.38)+vec3(filmAngle*9.21+0.3*rib))+vec3(0.54);
    float light = 0.12+0.67*glow(filmAngle-0.49,0.168)+0.23*glow(filmAngle-0.81,0.075);
    vec3 w = 0.69*c+(vec3(0.059,0.057,0.052)+opal*0.185)*light*(0.73+0.29*mesh+0.23*rib);
    w += vec3(0.051,0.122,0.154)*glow(d+0.036,0.025)*x;
    vein = min(vein,branch*1.36);
    w *= 1.0-0.47*glow(vein,0.009);
    w = mix(w,vec3(0.037,0.016,0.007),ink(vein-0.0035,1.26*a)*0.78);
    w += vec3(0.127,0.111,0.073)*glow(vein-0.0041,0.0017)*mesh;
    w += vec3(1.77,1.21,0.531)*glow(d,0.0038)*sat(0.31+3.2*abs(y));
    return mix(c,w,ink(d,1.26*a));
}

vec3 hive(vec3 under, vec2 p, float t, float a) {
    vec3 c = under;
    float beat = sin(47.0*t+1.37*sin(3.0*t));
    vec2 rootWing = vec2(-0.035,0.16);
    vec3 dark = vec3(0.009,0.004,0.001);
    float dust = noise2(96.0*p);
    float sting = lineDist(p,vec2(-1.142,0.052),vec2(-1.268,0.029));
    c = mix(c,dark,ink(sting-0.008,a));
    // Fore, middle and pollen-bearing hind legs on both sides.
    for (int j = 0; j<6; j++) {
        float n = float(j)-3.0*floor(float(j)/3.0);
        float side = floor(float(j)/3.0);
        float gait = sin(t*5.0+n*1.87+2.0*side);
        vec2 hip = vec2(-0.147+0.17*n,-0.098);
        vec2 elbow = hip+vec2(-0.239+0.18*n+0.109*side,-0.173-0.043*gait);
        vec2 knee = elbow+vec2(-0.131+0.144*n+0.077*side,-0.166+0.041*gait);
        vec2 foot = knee+vec2(-0.16+0.096*n,-0.098-0.042*sin(7.0*t+side+n));
        vec2 axis = normalize(knee-elbow);
        vec2 v = p-elbow;
        float taper = sat(dot(v,axis)/length(knee-elbow));
        float pad = lineDist(p,elbow,knee)-0.014-0.012*taper;
        float upper = lineDist(p,hip,elbow)-0.023;
        float joint = min(length(p-knee)-0.022,length(p-elbow)-0.023);
        vec2 instep = mix(knee,foot,0.52)+vec2(-0.008,0.003);
        float claw = min(lineDist(p,knee,instep)-0.014,lineDist(p,instep,foot)-0.009);
        claw = min(claw,lineDist(p,foot,foot+vec2(0.043,-0.027))-0.006);
        float arm = min(min(upper,joint),min(pad,claw));
        if (arm<0.053) {
            float hairs = dot(v,axis)*69.0+pad*39.0;
            float seed = hashCell(vec2(floor(hairs),n));
            float bristles = abs(fract(hairs)-0.16-0.68*fract(seed*51.13));
            float lengthwise = sat(1.0-abs(taper-0.5)*2.0);
            float bristle = ink(bristles-0.138,0.216)*ink(pad-0.046*sq(seed),a)*lengthwise;
            c = mix(c,vec3(0.097,0.041,0.009),bristle);
            float shin = dot(v,vec2(-axis.y,axis.x));
            vec3 chitin = dark+vec3(0.138,0.061,0.012)*glow(arm,0.0035)*(0.27+0.63*dust);
            chitin += vec3(0.164,0.106,0.057)*glow(shin-0.011,0.003)*lengthwise*ink(pad,a);
            chitin += vec3(0.087,0.031,0.011)*glow(joint-0.004,0.0031)*sq(dust);
            c = mix(c,chitin,ink(arm-0.004*dust,a));
        }

        if (j==0) {
            vec2 sack = spin(p-mix(knee,elbow,0.34),0.72);
            float d = oval(sack,vec2(0.108,0.073));
            vec3 pollenBall = vec3(0.659,0.189,0.004)*(0.31+0.81*dust+4.3*sack.y);
            pollenBall = dusting(pollenBall*0.51,sack,0.031,1.11,0.43+sat(sack.y*6.1+0.26),a);
            pollenBall = dusting(pollenBall,sack+vec2(1.0),0.052,0.58,0.57+sat(sack.y*9.0),a);
            c = mix(c,pollenBall,ink(d+0.022*dust-0.013,a));
        }
    }
    c = gauze(c,p-rootWing,2.15+0.319*beat*flutter,0.77+0.16*beat,a);
    vec2 q = spin(p+vec2(0.688,-0.043),0.016+0.074*sin(4.0*t));
    float u = q.x/0.56;
    vec2 shell = vec2(u,q.y/max(0.183,0.283*(1.0+0.17*u)));
    float radius = length(shell);
    if (radius<1.39) {
        float arc = angleOf(shell);
        float v = shell.y;
        float sweep = 0.132*sin(arc)*(radius-0.46);
        float phi = arc-sweep+0.037*sq(radius)*sin(arc*6.0+1.31);
        float bristle = noise2(vec2(v*93.0-u*17.0,13.0*u));
        float small = noise2(vec2(48.0*v,7.0*u));
        float comb = u*3.39-0.49*v*v+0.52+0.073*sin(u*9.0+0.62*v);
        comb -= 0.086*bristle+0.037*small;
        float joint = fract(comb);
        float strand = noise2(vec2(26.0*q.x+4.0*v,v*66.0));
        float d = (radius-1.0)*0.316+0.011*sq(1.0-joint);
        float sheen = glow(v-0.454+0.058*u,0.178);
        float stripe = smoothstep(0.26,0.77,joint+strand*0.14)*ink(joint-0.96,0.048);
        vec3 cuticle = mix(vec3(0.009,0.003,0.001),vec3(0.45,0.117,0.007),stripe);
        cuticle *= (0.29+0.71*sat(v+0.51))*(0.52+0.79*strand);
        cuticle += vec3(0.071,0.091,0.081)*sheen*(0.45+strand);
        cuticle += vec3(0.96,0.482,0.109)*(glow(joint-0.94,0.061)+glow(d,0.014))*sat(v)*sq(strand);
        c = mix(c,cuticle,ink(d-0.011*strand,a));
        float sun = sq(sat(v+0.21))*smoothstep(0.75,1.1,radius);
        vec3 fuzz = 0.83*cuticle+vec3(0.015,0.004,0.001);
        c = brush(c,phi-0.049*radius,(radius-0.893)/0.177,293.0,0.009,31.0,sun,fuzz,a);
        c = brush(c,phi+0.036*sin(16.0*arc-6.0*radius),(radius-0.959)/0.162,208.0,0.0127,37.0,0.57*sun,fuzz,a);
        if (d<0.042) {
            vec2 lay = vec2(-q.x,q.y*(1.0+0.51*sq(q.x))+0.007*sin(q.x*13.0+v*3.0));
            float stripeFur = smoothstep(0.21,0.69,joint+0.22*strand)*ink(joint-0.95,0.068);
            vec3 down = mix(vec3(0.014,0.006,0.002),vec3(0.57,0.179,0.013),stripeFur);
            down = down*(0.43+0.7*sat(v+0.284))+vec3(0.082,0.105,0.095)*sheen;
            vec3 nap = floss(c,lay,0.065,0.19*sun+0.033*sat(v+0.3),down,a);
            float fringe = fract(0.54-comb-0.086*bristle-0.037*small)-0.54;
            float combY = q.y-0.002*sin(q.x*33.0+11.0*v)+0.038*q.x*v;
            vec3 ebony = vec3(0.018,0.008,0.003)+vec3(0.08,0.091,0.103)*sheen;
            vec3 tips = brush(nap,combY*2.84-0.083,fringe*4.29+0.326,233.0,0.00948,212.0,0.096*sun,ebony,a);
            tips = brush(tips,combY*2.84+0.22,fringe*4.7+0.368,249.0,0.0089,217.0,0.054*sun,0.71*ebony,a);
            vec3 honey = vec3(0.58,0.162,0.021)*(0.17+0.73*sat(v+0.54));
            tips = brush(tips,combY*2.84-0.21,(fringe+0.34)*3.1,209.0,0.0109,223.0,0.071*sun,honey,a);
            c = mix(c,mix(nap,tips,0.83),ink(d-0.014*strand,0.014));
        }
        float cluster = smoothstep(0.51,0.84,noise2(q*21.0))*ink(d,0.022);
        c = dusting(c,q,0.045,pollen*0.38*cluster,0.35+0.62*sat(v),a);
    }
    vec2 b = spin(p,0.19);
    c = mantle(c,b,t,a);

    for (int j = 0; j<2; j++) {
        float k = float(j);
        vec2 base = vec2(0.447,0.082);
        vec2 tip = vec2(0.771+0.057*k,0.111-0.178*k+0.028*sin(5.0*t+k));
        vec2 bend = vec2(0.604+0.092*k,0.246-0.162*k);
        float feeler = min(lineDist(p,base,bend)-0.009,length(p-bend)-0.012);
        vec2 seg = tip-bend;
        vec2 bow = vec2(-seg.y,seg.x)*0.52;
        float w = sat(dot(p-bend,seg)/dot(seg,seg));
        vec2 loc = bend+seg*w+bow*w*(1.0-w);
        float ridges = 0.5+0.5*cos(63.0*w);
        feeler = min(feeler,length(p-loc)-0.0085-0.002*sq(w)+0.0007*sq(ridges));
        vec3 horn = dark+vec3(0.054,0.023,0.003)*glow(feeler,0.0037)*(0.35+0.66*ridges);
        c = mix(c,horn,ink(feeler,a));
    }
    vec2 skull = spin(p-vec2(0.375,-0.071),-0.34);
    vec2 face = skull/vec2(0.204+0.068*skull.y,0.233);
    float head = length(face)-1.0;
    float mouth = lineDist(p,vec2(0.511,-0.207),vec2(0.604,-0.327));
    float tongue = lineDist(p,vec2(0.597,-0.318),vec2(0.776,-0.493));
    float jaw = min(mouth-0.026,tongue-0.007);
    c = mix(c,dark+vec3(0.23,0.064,0.015)*glow(jaw,0.003),ink(jaw,a));
    if (head<0.61) {
        float r = length(face);
        float arc = angleOf(face)+0.12*head;
        float sun = sat(face.x*0.76+face.y*0.59+0.12);
        float hair = noise2(unit(arc)*73.0+vec2(21.0*head));
        vec3 lint = mix(vec3(0.021,0.009,0.003),vec3(0.221,0.141,0.052),sat(0.23+sun+0.13*hair));
        vec3 chin = lint*(0.36+0.44*dust+hair)*glow(head+0.21,0.29);
        c = mix(c,chin,ink(head-0.046*hair,a*4.6));
        c = brush(c,arc-0.19*head,(r-0.73)/0.31,154.0,0.009,43.0,0.25*sun,lint,a);
        c = brush(c,arc+0.04*sin(11.0*arc+4.0*head),(r-0.91)/0.277,118.0,0.012,69.0,0.74*sun,lint,a);
        c = dusting(c,skull,0.041,0.59*pollen*ink(head-0.046,0.11),0.41+sun,a);
        // Ommatidia compress at grazing incidence. The sun and horizon
        // reflect across the facets as one continuous, convex dark surface.
        vec2 eye = (skull-vec2(-0.022,0.049))/vec2(0.117,0.164);
        eye.x += 0.22*eye.y*eye.y;
        float lens = length(eye)-1.0;
        if (lens<0.21) {
            vec2 grid = eye*vec2(5.13,7.15)*(1.0+0.38*dot(eye,eye));
            vec2 stepUV = vec2(1.0,1.732051);
            vec2 tile = grid-stepUV*floor(grid/stepUV+vec2(0.5));
            vec2 alt = grid-stepUV*(floor(grid/stepUV)+vec2(0.5));
            if (dot(alt,alt)<dot(tile,tile)) { tile = alt; }
            float mosaic = hashCell(floor(2.0*(grid-tile)+vec2(31.1)));
            float facet = max(abs(tile.x),dot(abs(tile),vec2(0.5,0.866)));
            float bevel = ink(facet-0.39,0.105);
            vec2 dome = eye+tile*0.057;
            float sky = smoothstep(0.0,0.64,dome.y+0.25*dome.x);
            float point = length(dome-vec2(0.144,0.589));
            vec3 iris = mix(vec3(0.003,0.002,0.005),vec3(0.013,0.056,0.075),sky);
            iris += vec3(0.066,0.041,0.059)*glow(lens+0.067,0.066);
            iris += vec3(0.23,0.361,0.33)*glow(dome.y-0.49+0.33*dome.x-0.24*sq(dome.x),0.059);
            iris *= (0.53+0.69*mosaic)*(0.56+0.52*bevel);
            iris += vec3(2.99,2.41,1.31)*glow(point,0.067);
            c *= 1.0-0.74*glow(lens-0.018,0.108)*ink(lens-0.124,0.086);
            c = mix(c,iris,ink(lens,6.0*a));
        }
    }

    vec2 root = p-rootWing;
    c = gauze(c,root*1.34,2.98+0.3*beat*flutter,0.64,a);
    return gauze(c,root,2.62+0.403*beat*flutter,0.73-0.176*beat,a);
}
// Dust leaves the flower in looping eddies. Each seed has its own
// launch point, age, spin and depth relative to the focal plane.
vec3 pollenCloud(vec3 base, vec2 v, float t, float a) {
    if (v.x< -0.591 || v.x>0.484 || v.y< -0.142 || v.y>0.563 || pollen<0.002) { return base; }
    vec3 c = base;
    float breath = 0.59+0.33*(1.0-hover)+0.08*sin(6.0*t);
    for (int j = 0; j<77; j++) {
        float key = float(j);
        float h = hashCell(vec2(key,13.0));
        float seed = hashCell(vec2(key,99.0));
        float age = fract((2.0+floor(3.0*seed))*fract(time)+h);
        float surge = age*(1.75-0.75*age);
        float wind = 6.2831853*seed;
        float k = fract(27.12*h);
        float x = (seed-0.5)*(0.217+age*0.431)-0.091*surge;
        float drift = 0.044*sin(9.0*age+wind+2.0*t)+0.139*(breeze-0.5);
        x += drift*surge;
        if (abs(v.x-x)>0.033) { continue; }
        float y = 0.079-0.054*abs(seed-0.5)+0.047*cos(wind*4.0);
        y += (0.139+0.312*k)*age-0.14*age*age+surge*0.042*sin(7.0*age+wind+t);
        vec2 delta = v-vec2(x,y);
        if (abs(delta.y)>0.033) { continue; }
        float z = fract(h*11.78);
        float defocus = abs(z-focus);
        float size = 0.00108+0.00168*sq(k)+0.00042*z;
        float blur = 0.66*a+sq(defocus)*0.0081;
        vec2 w = spin(delta,wind+age*13.0);
        float d = length(w*vec2(0.823,1.173));
        float alpha = smoothstep(0.0,0.12,age)*(1.0-smoothstep(0.64,1.0,age));
        alpha *= pollen*breath*(1.0-smoothstep(0.02,0.032,length(delta)));
        float fade = size/(size+0.86*blur);
        float glint = glow(length(delta-vec2(0.33,0.39)*size),size*0.38+blur);
        vec3 grain = mix(vec3(0.37,0.083,0.001),vec3(1.8,0.579,0.018),sat(0.55+delta.y/size));
        grain += vec3(3.48,2.52,0.91)*glint*(0.52+0.48*cos(23.0*age+wind));
        float coverage = ink(d-size-0.53*blur,blur);
        c = mix(c,grain,sat(1.46*fade*alpha*coverage));
        c += vec3(0.39,0.175,0.025)*alpha*glow(d,size+blur)*fade;
    }
    return c;
}

vec4 draw(vec2 pixel) {
    vec2 p = meadow(pixel);
    float t = 6.2831853*fract(time);
    vec3 c = texelFetch(sceneTex,ivec2(pixel),0).rgb;
    c = pollenCloud(c,p-flower(),t,scaleView());
    vec2 loc = flower()+vec2(-0.146-0.194*hover,0.191+0.089*hover+0.022*sin(8.0*t));
    vec2 q = spin((p-loc)/0.205,0.307-0.22*hover+0.058*sin(7.0*t));
    if (dot(q,q)<2.61) { c = hive(c,q,t,scaleView()*4.83); }
    for (int i = 0; i<6; i++) {
        float l = float(i);
        vec2 v = (p+vec2(0.094*l*travel,0.0))*(4.9+l)+unit(2.0*t+l)*0.28+vec2(l*11.7,3.0*fract(time));
        vec2 id = floor(v);
        float h = hashCell(vec2(id.x,3.0*fract(id.y/3.0)+l*8.0+0.1));
        float r = length(fract(v)-vec2(0.19+0.62*h,0.45+0.26*cos(34.0*h)));
        float dof = abs(l/5.0-focus);
        c += vec3(0.71,0.416,0.101)*pollen*sq(sq(h))*smoothstep(0.66,0.92,h)*glow(r,0.005+0.031*dof)*ink(r-0.123,0.046)/(0.26+1.23*dof);
    }
    return vec4(film(c*1.09),1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

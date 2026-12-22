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
uniform float solar;
uniform float mist;
uniform float torrent;
uniform float breeze;
uniform float flock;
uniform float petals;
uniform float focus;
uniform float ink;
uniform float grain;
out vec4 fragColor;

// Keep the paper fibres and the silhouettes in register on both backends.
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

float strata(vec2 origin) {
    vec2 p = origin;
    float v = 0.0;
    float a = 0.52;
    for (int i = 0; i < 5; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float scaleFactor() {
    return max(1.0,1.14*resolution.y/resolution.x);
}

vec2 sheet(vec2 pixel) {
    return (pixel-0.5*resolution)*(scaleFactor()/resolution.y);
}

float stroke(float d, float r, float aa) {
    return 1.0-smoothstep(r-aa,r+aa,d);
}

// A wet stroke can turn sharply at the joint and taper to a dry point.

float brush(vec2 p, vec2 a, vec2 b, float ra, float rb) {
    vec2 axis = b-a;
    float along = clamp(dot(p-a,axis)/max(0.00001,dot(axis,axis)),0.0,1.0);
    return length(p-a-along*axis)-mix(ra,rb,along);
}

// The shoulder, wrist and tips follow the same stroke with a delay.
// The near and far wings separate in projection as the pair banks.
vec3 primaries(vec3 bg, vec2 q, float side, float beat, float bank, float aa) {
    float lead = sin(beat);
    float wrist = sin(beat-0.47);
    float curl = sin(beat-0.86);
    float tilt = side*bank;
    float lift = 0.46*lead+tilt;
    vec2 joint = vec2(-0.084+0.16*side,0.25*lift);
    vec2 shoulder = vec2(-0.053,0.015);
    vec2 bend = joint+vec2(0.114+0.134*side-0.063*cos(beat),0.31*(0.78*wrist+tilt));
    float fore = brush(q,shoulder,joint,0.093,0.118);
    float arm = brush(q,joint,bend,0.118,0.082);
    float wing = min(fore,arm);
    vec3 jet = vec3(0.024,0.043,0.047);
    vec3 shadow = vec3(0.46,0.55,0.514);
    vec3 feather = mix(vec3(0.824,0.84,0.746),vec3(1.0,0.977,0.863),0.5+0.5*side);
    float plume = 2.0;
    float barbs = 2.0;
    float groove = 2.0;
    for (int i = 0; i<9; i++) {
        float f = float(i)*0.125;
        float s = sin(3.14159265*f);
        vec2 base = mix(bend,joint,f*0.63)+vec2(0.018-0.116*f,0.0);
        vec2 tip = bend+vec2(0.20*side-0.548*f+0.038,0.52*(0.84*curl+tilt)*(1.0-0.46*f+0.19*s));
        tip += vec2(-0.039,0.04*side)*sin(beat-0.91-f*0.3);
        vec2 elbow = mix(base,tip,0.55)+vec2(0.019,0.025*lift);
        float shaft = min(brush(q,base,elbow,0.059,0.052),brush(q,elbow,tip,0.052,0.001));
        vec2 rootFeather = mix(shoulder,bend,0.74-0.63*f)+vec2(0.047,0.017*lift);
        vec2 quill = mix(elbow,base,0.66);
        barbs = min(barbs,brush(q,rootFeather,quill,0.002,0.011));
        plume = min(plume,shaft);
        groove = min(groove,brush(q,base,elbow,0.012,0.002));
    }
    vec3 tips = mix(jet,shadow,0.47*stroke(groove,0.0,aa));
    vec3 c = mix(bg,tips,stroke(plume,0.0,aa));
    vec2 aft = joint+vec2(-0.12,-0.011);
    float cover = min(wing,min(brush(q,aft,bend,0.079,0.069),brush(q,shoulder,aft,0.086,0.079)));
    c = mix(c,jet,stroke(cover,0.012,aa));
    float stripe = stroke(groove,0.0,aa)*smoothstep(-0.12,-0.029,cover);
    feather = mix(feather,shadow,0.47*stripe+0.22*smoothstep(-0.074,0.0,cover));
    feather = mix(feather,shadow,0.68*stroke(barbs,0.0,aa));
    return mix(c,feather,stroke(cover,-0.007,aa));
}

vec3 crane(vec3 bg, vec2 p, float companion, float phase, float aa) {
    // The turn back to the start happens beyond either margin even when
    // the stage is unusually wide. The second crane follows its own arc.
    float halfSpan = 0.5*resolution.x*aa+0.28;
    float cycle = fract(time);
    float passT = fract(cycle+0.5+(0.132-0.239*companion)/(2.0*halfSpan));
    float x = (2.0*passT-1.0)*halfSpan;
    float glide = phase*2.0-0.68*companion;
    float beat = phase*(18.0+3.0*companion)+1.8*sin(glide)+0.97+1.61*companion;
    float y = 0.283+0.046*sin(glide)+0.017*cos(phase*3.0+companion)+0.073*companion-0.006*sin(beat-0.4);
    float span = (0.093+0.014*flock)*(1.0-0.32*companion);
    vec2 q = (p-vec2(x,y))/span;
    if (abs(q.x)>1.55 || abs(q.y)>1.55) { return bg; }
    float angle = 0.175*cos(glide)-0.104*sin(phase*3.0+companion);
    q = vec2(q.x*cos(angle)+q.y*sin(angle),q.y*cos(angle)-q.x*sin(angle));
    float bank = 0.49+0.13*sin(phase+companion);
    float px = 0.78*aa/span;
    vec3 c = primaries(bg,q,1.0,beat,bank,px);
    vec3 jet = vec3(0.021,0.043,0.052);
    vec3 cream = vec3(1.0,0.976,0.859);
    // Trailing legs and hooked toes turn slightly with the breeze.
    for (int i = 0; i<2; i++) {
        float k = float(i);
        vec2 heel = vec2(-0.90-0.064*k,-0.075+0.048*k+0.027*sin(glide+0.55*k));
        float leg = brush(q,vec2(-0.17,0.0),heel,0.014,0.007);
        float toe = brush(q,heel,heel-vec2(0.09,0.038),0.015,0.002);
        c = mix(c,jet,stroke(min(leg,toe),0.0,px));
    }
    float body = min(brush(q,vec2(-0.402,-0.016),vec2(-0.022,0.0),0.022,0.117),
                     brush(q,vec2(-0.022,0.0),vec2(0.201,0.013),0.117,0.058));
    c = mix(c,jet,stroke(body,0.011,px));
    c = mix(c,mix(vec3(0.655,0.72,0.69),cream,smoothstep(-0.092,-0.027,q.y)),stroke(body,-0.004,px));
    vec2 head = vec2(0.729,0.116+0.031*sin(glide));
    vec2 base = vec2(0.201,0.015);
    vec2 bend = vec2(0.456,0.123);
    vec2 bill = head+vec2(0.258,-0.018);
    float neck = min(brush(q,base,bend,0.051,0.027),brush(q,bend,head,0.027,0.031));
    float eye = length(q-head);
    c = mix(c,jet,stroke(min(neck,eye-0.048),0.004,px));
    c = mix(c,jet,stroke(brush(q,head,bill,0.021,0.0005),0.0,px));
    c = mix(c,cream,stroke(brush(q,bend+vec2(0.0,0.017),head+vec2(0.0,0.024),0.011,0.012),0.0,px));
    c = mix(c,vec3(0.91,0.078,0.024),stroke(length((q-head-vec2(-0.003,0.035))*vec2(0.65,1.0)),0.03,px));
    c = mix(c,cream,stroke(eye,0.010,px));
    c = mix(c,vec3(0.831,0.516,0.134),stroke(brush(q,head+vec2(0.039,0.009),bill,0.008,0.0),0.0,px));
    return primaries(c,q,-1.0,beat,bank,px);
}

// The first wash sets broad, asymmetric outcrops. Break only the
// shoulders with smaller ledges, leaving the valley open to the light.
float crown(float x, float centre, float width) {
    float v = (x-centre)/width;
    return exp(-v*v*(0.39+v*v*0.43));
}

float ridgePine(vec2 v, float seed, float aa) {
    if (abs(v.x)>0.79 || v.y< -0.19 || v.y>1.19) { return 0.0; }
    float x = v.x-0.31*(seed-0.5)*v.y-0.057*sin(7.77*v.y+12.93*seed);
    float d = max(abs(x)-0.041*(1.1-v.y),v.y-1.0);
    float height = v.y+0.119*abs(x);
    float indexY = floor(height*6.0);
    float h = abs(fract(height*6.0)-0.43)+0.251*(noise2(v*21.0)-0.5);
    float spread = (0.31+0.219*sin(indexY*18.37+seed*121.0))*(1.21-height);
    float width = abs(x-0.081*sin(17.41*indexY));
    float branch = max(0.161*(h-0.41),width-spread+0.217*h);
    branch = max(branch,max(0.211-height,height-1.09));
    return stroke(min(d,branch),0.0,aa);
}

float ridgeHeight(float x, float k) {
    float side = 2.0*step(0.0,x)-1.0;
    float reach = abs(x);
    float shoulder = smoothstep(0.127,0.471,reach-0.039*k);
    float high = 0.591-0.019*side+0.039*(k-3.0);
    float level = crown(reach,high,0.119);
    float ridge = strata(vec2(x*4.117,21.71*k));
    float grit = noise2(vec2(x*33.17,13.71*k));
    float height = -0.081-0.023*k+(0.197+0.016*k)*shoulder;
    height += 0.039*cos(17.0*x+4.71*k)+(ridge-0.47)*(0.149+0.151*shoulder);
    if (k>2.5) {
        float mass = 0.203*level+0.131*crown(reach,0.416,0.077)+0.107*crown(reach,0.833,0.129);
        height = -0.137+0.119*shoulder+mass*(0.901-0.15*side)+0.133*(ridge-0.49);
    }
    height += (grit-0.53)*0.031;
    return height;
}

vec4 mountain(vec2 p, float k, float phase, float aa) {
    float shift = (travel-0.5)*(0.039+0.077*k);
    float x = p.x+shift;
    float side = 2.0*step(0.0,x)-1.0;
    float reach = abs(x);
    float shoulder = smoothstep(0.127,0.471,reach-0.039*k);
    float high = 0.591-0.019*side+0.039*(k-3.0);
    float height = ridgeHeight(x,k);
    float d = height-p.y;
    if (d< -0.159) { return vec4(0.0); }
    float skew = x+side*(0.137*p.y+0.217*p.y*p.y);
    float chisel = strata(vec2(skew*18.1,p.y*13.17+21.0*k));
    float chip = noise2(vec2(x*131.0,113.0*p.y));
    float contour = d+0.057*(chisel-0.417)+0.007*(chip-0.511);
    float edge = smoothstep(-aa,aa,contour);
    float copse = 0.0;
    if (k>1.5 && shoulder>0.1 && abs(d)<0.154) {
        float id = floor(x*8.0);
        float seed = hashCell(vec2(id,k+51.0));
        float crownX = (id+0.41+0.17*seed)/8.0;
        float h = 0.033+0.026*seed;
        float rootY = ridgeHeight(crownX,k)-0.019;
        vec2 b = vec2(x-crownX,p.y-rootY);
        copse = ridgePine(b/h,seed,aa/h)*smoothstep(0.071,0.457,shoulder);
    }
    if (edge+copse<=0.0) { return vec4(0.0); }
    vec2 uv = vec2(skew*13.0,3.7*p.y+11.37*k);
    float shelf = strata(vec2(x*9.17,27.1*p.y+11.31*k));
    float folded = uv.x+0.691*(chisel-0.49)+0.361*shelf+0.131*sin(uv.y*7.0+5.31*noise2(uv));
    float tilt = fract(folded-0.31*side*uv.y);
    float plane = smoothstep(0.09,0.611,tilt)*(1.0-smoothstep(0.831,1.0,tilt));
    if (side>0.0) { plane = 1.0-plane; }
    float exposed = noise2(uv);
    float roll = 0.5-0.44*clamp((reach-high)*8.11,-1.0,1.0);
    float shade = smoothstep(0.287,0.731,0.103*plane+0.317*exposed+0.437*chisel+0.153*roll);
    float overlap = smoothstep(0.431,0.617,shelf);
    vec3 slate = mix(vec3(0.237,0.257,0.217),vec3(0.641,0.641,0.511),shade);
    vec3 col = mix(slate,vec3(0.937,0.797,0.637),shade*(0.691+0.29*chisel));
    col *= 0.811+0.091*overlap+0.131*chip+0.179*chisel;
    float fault = stroke(abs(tilt-0.143),0.019,13.0*aa);
    float split = stroke(abs(shelf-0.457),0.023,0.037);
    col *= 1.0-0.593*fault*(1.0-smoothstep(0.29,0.63,chisel))-0.197*split*exposed;
    col = mix(col,vec3(0.251,0.311,0.207),0.819*smoothstep(0.511,0.771,shelf+0.241*(chip-0.5))*smoothstep(0.451,0.617,chisel));
    col = mix(col,vec3(0.167,0.201,0.146),copse*0.93);
    edge = max(edge,copse);
    // A split lip of pale water breaks into spray on the lower ledge.
    if (k>2.5 && abs(reach-0.467)<0.091) {
        float seam = reach-0.467-0.029*side;
        float fallY = 0.087-0.017*side;
        float stream = seam-0.0011*sin(47.1*p.y+k)-0.039*(p.y-fallY);
        float water = noise2(vec2(517.0*stream+11.71*k,0.71));
        float span = 0.006+0.013*torrent+0.0041*water;
        float fall = stroke(abs(stream),span,aa);
        float run = 0.811+0.189*sin(197.0*p.y+phase*11.0+9.0*water);
        float strand = 0.71+0.29*smoothstep(0.23,0.657,water);
        strand *= 1.0-0.371*stroke(abs(stream-0.317*span),0.0017,aa);
        fall *= smoothstep(-0.017,0.021,fallY-p.y+0.013*water);
        col = mix(col,vec3(1.0,0.981,0.883),fall*run*strand);
    }
    vec3 cloud = vec3(0.941,0.883,0.761);
    vec2 drift = vec2(0.331*sin(phase+k),0.317*cos(phase));
    float smoke = strata(p*vec2(5.11,27.1)+drift+vec2(5.19*k));
    float fog = smoothstep(0.017,0.171,-p.y+0.026*k+0.137*(smoke-0.5));
    float fade = 0.209+0.209*k+0.211*shoulder;
    float strength = fade*(1.0-0.89*fog)*(1.0-0.371*mist);
    vec3 mistColor = mix(cloud,vec3(0.821,0.851,0.811),0.19+0.111*k);
    return vec4(mix(mistColor,col,strength),edge);
}
vec3 sky(vec2 p, float phase, float aa) {
    vec2 sun = vec2(0.013-0.051*(travel-0.5),0.223+0.093*(solar-0.5));
    vec3 paper = vec3(0.997,0.947,0.811);
    float n = strata(p*vec2(2.4,13.0)+vec2(sin(phase),0.32*cos(phase)));
    vec3 c = mix(paper,vec3(0.803,0.671,0.491),smoothstep(0.017,0.661,p.y+0.151*(n-0.5)));
    float dist = length(p-sun);
    float radius = 0.181+0.051*approach;
    float grainWash = strata(p*vec2(27.1,33.1));
    float disc = stroke(dist+0.0027*(grainWash-0.41),radius,aa);
    float pool = smoothstep(-0.173,0.141,p.y-sun.y);
    vec3 cinnabar = mix(vec3(1.0,0.727,0.51),vec3(0.881,0.293,0.217),pool);
    cinnabar += vec3(0.191,0.237,0.163)*(grainWash-0.511);
    c = mix(c,cinnabar,disc);
    float cloud = strata(p*vec2(4.6,70.0)+vec2(1.5*sin(phase),cos(phase)));
    float ribbon = exp(-47.0*(p.y-0.201)*(p.y-0.201));
    c = mix(c,paper,(0.231+0.59*ribbon)*smoothstep(0.503,0.781,0.46*n+0.54*cloud));
    c += vec3(0.113*(n-0.5));
    // A distant flock wheels in front of the sun.
    vec2 flight = p-vec2(0.458*cos(phase+1.1)-0.096,0.344+0.055*sin(phase));
    if (abs(flight.x)<0.31 && abs(flight.y)<0.24) {
        for (int i = 0; i<18; i++) {
            float k = float(i);
            float seed = hashCell(vec2(k,71.0));
            float v = (k-8.5)/8.5;
            vec2 q = flight-vec2(v*0.24+0.023*sin(k+phase),-0.11*abs(v)+0.12*(seed-0.5)+0.06*sin(phase*2.0+v*1.9));
            float span = (0.005+0.011*seed)*(0.58+flock);
            float u = abs(q.x)/span;
            if (u>=1.08) { continue; }
            float beat = sin(phase*11.0+7.0*seed);
            float f = q.y-span*(0.67*beat*u+0.34*sin(3.14*u)+0.14*q.x/span);
            float wing = stroke(abs(f),span*0.114*max(0.0,1.0-u),aa*0.66)*(1.0-smoothstep(0.78,1.08,u));
            c = mix(c,vec3(0.045,0.068,0.063),wing);
        }
    }
    return c;
}

vec4 draw(vec2 pixel) {
    vec2 p = sheet(pixel);
    float aa = scaleFactor()/resolution.y;
    float phase = 6.28318530718*fract(time);
    float waterline = -0.291-0.073*(altitude-0.5);
    if (p.y<waterline-0.011-aa) { return vec4(0.0,0.0,0.0,1.0); }
    float farWater = -0.131-0.031*(altitude-0.5);
    float depth = max(0.0,farWater-p.y);
    vec2 q = p;
    float waves = 0.0;
    if (depth>0.0) {
        vec2 flow = vec2(0.431*sin(phase),0.719*cos(phase));
        waves = strata(p*vec2(9.17,157.71)+flow)-0.49;
        q += vec2(0.053*waves,depth*(2.15+1.111*waves));
    }
    vec2 land = q*mix(1.05,0.92,approach)+vec2(0.0,0.03*(altitude-0.5));
    vec3 c = vec3(0.0);
    float clearPaper = 1.0;
    for (int i = 3; i>=0; i--) {
        vec4 layer = mountain(land,float(i),phase,aa);
        c += layer.rgb*(clearPaper*layer.a);
        clearPaper *= 1.0-layer.a;
        if (clearPaper<=0.0) { break; }
    }
    if (clearPaper>0.0) { c += clearPaper*sky(q,phase,aa); }
    if (depth>0.0) {
        float reach = smoothstep(0.0,0.211,depth);
        c = mix(c,vec3(0.471,0.571,0.531),0.141+0.417*reach);
        float glitter = exp(-19.0*(q.x+waves*0.117)*(q.x+waves*0.117));
        c = mix(c,vec3(0.977,0.831,0.553),glitter*(0.39+waves));
        c += vec3(0.37*waves+0.117*smoothstep(0.091,0.331,waves));
    }
    c = crane(c,p,1.0,phase,aa);
    c = crane(c,p,0.0,phase,aa);
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

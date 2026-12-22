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
uniform highp sampler2D rangeTex;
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

float river() {
    return -0.291-0.073*(altitude-0.5);
}

float stroke(float d, float r, float aa) {
    return 1.0-smoothstep(r-aa,r+aa,d);
}

float bar(vec2 v, vec2 extent, float aa) {
    vec2 d = abs(v)-extent;
    return stroke(max(d.x,d.y),0.0,aa);
}

float twig(vec2 p, vec2 a, vec2 b, float ra, float rb, float aa) {
    vec2 ax = b-a;
    float t = clamp(dot(p-a,ax)/dot(ax,ax),0.0,1.0);
    return stroke(length(p-a-t*ax),mix(ra,rb,t),aa);
}

// Tapered posts, scarf joints, a rope with suspended paper offerings,
// and the swept silhouette of the black coping.
vec3 torii(vec3 bg, vec2 p, float aa, float phase) {
    if (abs(p.x)>0.31 || p.y<0.0 || p.y>0.46) { return bg; }
    vec3 red = vec3(0.779,0.311,0.197);
    vec3 umber = vec3(0.417,0.131,0.071);
    vec3 black = vec3(0.151,0.141,0.119);
    vec3 gold = vec3(0.96,0.674,0.295);
    vec3 c = bg;
    // Shorter posts stand behind the uprights in pairs.
    float x = abs(p.x);
    float brace = x-0.193;
    float postB = x-0.129;
    if (p.y<0.241) {
        float shaft = bar(vec2(brace,p.y-0.089),vec2(0.011,0.103),aa);
        float rear = bar(vec2(postB,p.y-0.079),vec2(0.008,0.083),aa);
        float rail = min(abs(p.y-0.046),abs(p.y-0.131));
        float tie = bar(vec2(x-0.163,rail),vec2(0.047,0.009),aa);
        c = mix(c,black,max(max(shaft,rear),tie));
        float paint = bar(vec2(brace,p.y-0.091),vec2(0.0087,0.098),aa);
        paint = max(paint,bar(vec2(postB,p.y-0.084),vec2(0.0057,0.073),aa));
        paint = max(paint,bar(vec2(x-0.163,rail),vec2(0.043,0.006),aa));
        c = mix(c,mix(umber,red,max(smoothstep(-0.013,0.004,brace),stroke(rail,0.005,aa))),paint);
        c = mix(c,black,bar(vec2(brace,p.y-0.193+0.21*abs(brace)),vec2(0.019,0.008),aa));
        c = mix(c,black,bar(vec2(postB,p.y-0.157),vec2(0.014,0.006),aa));
        c = mix(c,gold,bar(vec2(brace,p.y-0.191),vec2(0.013,0.001),aa));
    }
    float post = x-0.149+0.037*p.y;
    float span = 0.0179-0.012*p.y;
    float beam = stroke(abs(post),span,aa)*stroke(p.y,0.37,aa);
    vec3 lacquer = mix(umber,red,smoothstep(-0.62,-0.24,post/span));
    lacquer += vec3(0.134,0.092,0.044)*stroke(abs(post-0.71*span),0.0015,aa);
    float grainLine = noise2(vec2(616.0*post,p.y*13.0));
    lacquer *= 0.86+0.22*grainLine;
    c = mix(c,black,stroke(abs(post),span+0.002,aa)*stroke(p.y,0.37,aa));
    c = mix(c,lacquer,beam);
    float foot = bar(vec2(post,p.y-0.046),vec2(0.024,0.037),aa);
    foot = max(foot,bar(vec2(post,p.y-0.009),vec2(0.032,0.01),aa));
    foot = max(foot,bar(vec2(post,p.y-0.083),vec2(0.027,0.003),aa));
    c = mix(c,black,foot);
    c = mix(c,gold,beam*stroke(abs(p.y-0.091),0.0016,aa));
    c = mix(c,black,bar(vec2(post,p.y-0.346),vec2(0.029,0.009),aa));
    c = mix(c,umber,bar(vec2(post,p.y-0.359),vec2(0.036,0.006),aa));
    c = mix(c,umber,bar(vec2(x,p.y-0.288),vec2(0.204,0.013),aa));
    c = mix(c,red,bar(vec2(x,p.y-0.291),vec2(0.205,0.010),aa));
    c = mix(c,black,bar(vec2(x-0.192,p.y-0.289),vec2(0.005,0.013),aa));
    c = mix(c,gold,bar(vec2(x,p.y-0.331),vec2(0.026,0.045),aa));
    c = mix(c,black,bar(vec2(x,p.y-0.331),vec2(0.022,0.041),aa));

    // Highlights gather on the engraved caps of the posts.
    float metal = bar(vec2(post,p.y-0.077),vec2(0.022,0.0038),aa);
    metal = max(metal,bar(vec2(post,p.y-0.019),vec2(0.022,0.0014),aa));
    c = mix(c,vec3(0.74,0.391,0.134),metal);
    c = mix(c,gold,stroke(length(vec2(post,p.y-0.05)),0.0035,aa));
    float arch = p.y-0.374-0.033*pow(x/0.284,3.0);
    c = mix(c,red,bar(vec2(x,arch),vec2(0.25,0.013),aa));
    c = mix(c,black,bar(vec2(x,arch-0.017),vec2(0.286,0.011+0.016*x),aa));
    c = mix(c,gold,bar(vec2(x,arch-0.029-0.016*x),vec2(0.286,0.001),aa)*0.89);
    float rib = sin(x*377.0);
    float tile = bar(vec2(x,arch-0.018),vec2(0.263,0.009),aa)*smoothstep(0.51,0.87,rib);
    c = mix(c,vec3(0.291,0.331,0.273),tile);
    float roof = arch-0.028-0.017*x;
    c = mix(c,vec3(0.239,0.301,0.267),bar(vec2(x,roof),vec2(0.289,0.0061),aa));
    c = mix(c,black,bar(vec2(x,roof-0.007),vec2(0.291,0.0017),aa));
    c = mix(c,gold,bar(vec2(x,roof-0.004),vec2(0.29,0.00071),aa)*0.591);
    c = mix(c,black,bar(vec2(x,arch-0.018),vec2(0.053,0.017),aa));
    c = mix(c,red,bar(vec2(x,arch-0.016),vec2(0.049,0.011),aa));
    // A scalloped band carved into the underside of the lacquered roof.
    float scallop = length(vec2((fract(x*63.0)-0.5)/63.0,arch+0.001));
    float lip = bar(vec2(x,arch+0.006),vec2(0.25,0.006),aa);
    c = mix(c,umber,0.84*lip);
    c = mix(c,gold,0.371*lip*stroke(abs(scallop-0.0063),0.00084,aa));
    // Gilded plum blossom crest recessed in the lintel.
    vec2 seal = p-vec2(0.0,0.328);
    if (length(seal)<0.023) {
        float dist = length(seal);
        float blossom = abs(dist-0.017);
        for (int i = 0; i<5; i++) {
            float a = 1.25663706*float(i);
            blossom = min(blossom,length(seal-0.0072*vec2(sin(a),cos(a)))-0.0030);
        }
        c = mix(c,gold,stroke(blossom,0.00105,aa));
    }
    // Copper heads on the ends of the lintel and on the top rail.
    c = mix(c,gold,stroke(length(vec2(x-0.146,p.y-0.292)),0.004,aa));
    c = mix(c,gold,bar(vec2(x-0.268,arch-0.017),vec2(0.0022,0.014),aa));
    // Twist the strands along the catenary. A fold in each paper strip
    // reverses the direction of its edge and catches the pale sky.
    float line = p.y-0.222-2.811*x*x;
    if (x<0.143 && p.y>0.137 && p.y<0.314) {
        float a = p.x+0.049*(p.x*19.7)*x*x;
        float cord = fract(57.71*(a+line*0.417));
        float w = 0.0081+0.0013*cos(6.283185*cord);
        c = mix(c,black,stroke(abs(line),w+0.00171,aa));
        float flax = 0.377+0.411*cos(4.71*(cord-0.417))+0.13*cos(line*411.0);
        vec3 straw = mix(vec3(0.417,0.237,0.107),vec3(0.997,0.871,0.579),flax);
        c = mix(c,straw,stroke(abs(line),w,aa));
        float knot = floor((p.x+0.019)/0.038);
        float dy = p.y-0.222-2.811*knot*knot*0.038*0.038;
        float dx = p.x-0.038*knot+dy*0.23*breeze*sin(phase*4.0+knot);
        float pleat = -dy*63.0;
        float val = fract(pleat);
        float stripe = fract(floor(pleat)*0.5);
        if (abs(knot)==1.0) {
            float zig = dx+(val-0.5)*(0.011-0.047*stripe);
            vec2 strip = vec2(zig,dy+0.031);
            c = mix(c,black,bar(strip,vec2(0.0067,0.026),aa));
            vec3 ivory = mix(vec3(0.997,0.967,0.871),vec3(0.717,0.691,0.577),stripe+0.331*val);
            c = mix(c,ivory,bar(strip,vec2(0.0051,0.0247),aa));
        } else if (abs(knot)<2.5) {
            float tail = abs(dx)+0.231*dy;
            float bunch = max(tail-0.001,abs(dy+0.027)-0.019);
            c = mix(c,black,stroke(bunch,0.0019,aa));
            c = mix(c,straw,stroke(bunch,0.0,aa));
            c = mix(c,umber,bar(vec2(dx,dy+0.015),vec2(0.0061,0.0027),aa));
        }
    }
    // Ribbed paper lanterns swing below the tie beam of the gate.
    // Use the same rotation for the knot, the shade and its silk tassel.
    if (x>0.031 && x<0.159 && p.y>0.099 && p.y<0.291) {
        float side = 2.0*step(0.0,p.x)-1.0;
        float turn = breeze*(0.127*sin(3.0*phase+side)+0.044*cos(7.0*phase+side));
        vec2 delta = p-vec2(side*0.097,0.259);
        vec2 lamp = vec2(dot(delta,vec2(cos(turn),sin(turn))),dot(delta,vec2(-sin(turn),cos(turn))));
        lamp.y += 0.074;
        float hang = stroke(abs(lamp.x),0.0015,aa)*bar(lamp-vec2(0.0,0.046),vec2(0.003,0.029),aa);
        float y = lamp.y+0.038;
        float trail = lamp.x+0.006*breeze*sin(phase*5.0+side+39.0*y)*smoothstep(0.0,0.016,-y);
        float braid = bar(vec2(trail,y),vec2(0.0031-0.055*y,0.012),aa);
        c = mix(c,red,braid);
        c = mix(c,black,hang);
        c = mix(c,gold,stroke(length(lamp-vec2(0.0,0.064)),0.0037,aa));
        float shade = length(lamp*vec2(1.0,0.69));
        c = mix(c,black,stroke(shade,0.0178,aa));
        float shine = stroke(length((lamp+vec2(0.003,0.0))*vec2(1.0,0.58)),0.006,0.009);
        float reeds = cos(lamp.y*1000.0+3.0*lamp.x*lamp.x*1530.0);
        vec3 light = mix(red,vec3(1.0,0.79,0.337),shine)*(0.92+0.084*reeds);
        c = mix(c,light,stroke(shade,0.0158,aa));
        float cap = bar(vec2(lamp.x,abs(lamp.y)-0.022),vec2(0.0107,0.0034),aa);
        c = mix(c,black,cap);
        c = mix(c,gold,bar(vec2(lamp.x,abs(lamp.y)-0.023),vec2(0.009,0.00084),aa));
        c = mix(c,gold,stroke(length(lamp+vec2(0.0,0.029)),0.0031,aa));
        c = mix(c,umber,0.69*bar(vec2(trail+0.0016,y+0.003),vec2(0.00071,0.009),aa));
    }
    return c;
}

// Each broad bough forks into branchlets. A low, uneven crown of needles
// grows at the tips. The lighter marks follow the grain of the bent trunk.
float trunk(float y, float seed, float phase) {
    float bend = 0.24*sin(35.0*seed);
    float sway = 0.057*breeze*sin(phase*3.0+seed*6.0);
    return bend*y+0.055*sin(y*8.0+seed*7.0)+0.012*sin(y*27.0+seed*5.0)+sway*y*y;
}

float pad(vec2 q, float span, float aa) {
    vec2 v = q/vec2(span,span*0.52);
    if (abs(v.x)>1.41 || abs(v.y)>1.32) { return 0.0; }
    float front = 0.435+0.119*cos(9.0*v.x)+0.071*cos(20.0*v.x+1.4);
    float canopy = length(vec2(v.x,v.y-front*0.43));
    float dry = noise2(v*vec2(17.0,10.0));
    float fine = noise2(v*vec2(53.0,34.0));
    float edge = canopy+0.241*(dry-0.5)+0.105*(fine-0.5);
    float mass = min(front+0.49,0.91);
    float clipY = smoothstep(-0.46,-0.20,v.y+0.37*(fine-0.5));
    return stroke(edge,mass,aa/span)*clipY;
}

float pine(vec2 p, float seed, float phase, float aa) {
    if (p.y < -0.04 || p.y>1.19 || abs(p.x)>0.86) { return 0.0; }
    float x = trunk(p.y,seed,phase);
    float width = 0.037*(1.0-p.y)+0.004;
    float tree = stroke(abs(p.x-x),width,aa)*stroke(p.y,1.0,aa);
    if (tree>0.0) {
        float bark = noise2(vec2((p.x-x)*373.0,p.y*11.0));
        tree *= 1.0-0.22*smoothstep(0.64,0.91,bark);
    }
    for (int i = 0; i<8; i++) {
        float k = float(i);
        float rnd = hashCell(vec2(k,seed*322.0));
        float h = 0.24+0.098*k+0.055*(rnd-0.5);
        if (p.y<h-0.21 || p.y>h+0.27) { continue; }
        float d = 1.0-4.0*fract(0.5*k);
        if (seed<0.43) { d = -d; }
        float len = (0.081+0.48*(1.0-h))*(0.74+0.61*rnd);
        float lift = 0.03+0.069*sin(k*7.5+seed*24.0)+0.027*breeze*sin(phase*3.0+11.0*seed+h);
        vec2 q = vec2((p.x-trunk(h,seed,phase))*d,p.y-h);
        // Exclude points beyond the widest needle pad and the twig base.
        if (q.x < -0.104-aa || q.x>len+0.23*len+0.104+aa) { continue; }
        vec2 rootJoint = vec2(0.0);
        vec2 elbow = vec2(0.42*len,lift*0.74+0.026);
        vec2 tip = vec2(len,lift);
        vec2 fork = vec2(len*0.61,lift+0.071);
        float w = 0.0034+0.026*len;
        tree = max(tree,twig(q,rootJoint,elbow,w,0.62*w,aa));
        tree = max(tree,twig(q,elbow,tip,w*0.65,0.002,aa));
        tree = max(tree,twig(q,elbow,fork,w*0.48,0.0015,aa));
        tree = max(tree,pad(q-tip,0.073+0.16*len,aa));
        tree = max(tree,pad(q-fork,0.04+0.15*len,aa));
        tree = max(tree,pad(q-elbow,0.031+0.11*len,aa));
    }
    vec2 crown = vec2(trunk(1.0,seed,phase),1.0);
    tree = max(tree,pad(p-crown,0.121,aa));
    return tree;
}
// Layered planes of warm granite. A single broken outline encloses
// the lighter top facet, iron seams and dark contact wash.
vec3 boulder(vec3 paper, vec2 p, vec2 pos, vec2 scale, float seed, float aa) {
    vec2 q = (p-pos)/scale;
    if (abs(q.x)>1.331 || abs(q.y)>1.331) { return paper; }
    vec2 v = q;
    v.x += (0.211-0.431*seed)*q.y;
    float f = strata(v*3.13+vec2(13.7*seed));
    float n = noise2(v*17.71);
    float h = max(abs(v.x)*0.931+0.149*abs(v.y),abs(v.y)+0.171*abs(v.x));
    float d = max(h,0.771*abs(v.x-0.119)+0.73*abs(v.y));
    d += 0.231*(f-0.47)+0.037*(n-0.51)-0.947;
    float px = aa/scale.y;
    float crack = abs(v.x+0.317*v.y+0.379*seed+0.317*f-0.31);
    float ridge = q.y+0.217*q.x-0.119+0.541*(f-0.49);
    vec3 stone = mix(vec3(0.229,0.237,0.199),vec3(0.763,0.671,0.547),smoothstep(-0.611,0.371,ridge));
    stone *= 0.711+0.417*f+0.177*n;
    stone = mix(stone,vec3(0.231,0.307,0.133),smoothstep(0.73,1.11,n+0.71*ridge)*0.81);
    float shadow = stroke(crack,0.011,px)*smoothstep(-0.27,0.19,ridge);
    float joinLine = stroke(abs(ridge),0.023,px)*smoothstep(0.17,0.61,f);
    stone *= (1.0-0.591*shadow)*(1.0-0.311*joinLine);
    vec3 c = mix(paper,vec3(0.147,0.131,0.103),stroke(d,0.037,px));
    c = mix(c,stone,stroke(d,-0.031,px));
    return c;
}
vec3 blades(vec3 paper, vec2 p, float seed, float phase, float px) {
    if (abs(p.x)>0.047 || p.y<0.0 || p.y>0.069) { return paper; }
    float lean = 0.157*breeze*sin(phase*3.0+seed);
    float mass = 0.0;
    for (int i = 0; i<9; i++) {
        float id = float(i);
        float a = (id-4.0)/4.0;
        float rand = hashCell(vec2(id,seed));
        float lengthY = 0.017+0.037*(1.0-a*a)*(0.57+0.431*rand);
        float v = p.y/lengthY;
        if (v>=1.0) { continue; }
        float x = 0.043*lean*v*v+0.041*a*v*(0.411+0.41*v);
        float blade = stroke(abs(p.x-x),0.00161*(1.0-v),px);
        mass = max(mass,blade*(0.43+0.57*rand));
    }
    return mix(paper,vec3(0.117,0.181,0.063),mass);
}

vec4 draw(vec2 pixel) {
    vec2 p = sheet(pixel);
    vec3 c = texelFetch(rangeTex,ivec2(pixel),0).rgb;
    float phase = 6.28318530718*fract(time);
    float aa = scaleFactor()/resolution.y;
    // Pull the dolly back inside the paper when a portrait crop narrows it.
    float pan = (travel-0.5)*0.349/scaleFactor();
    float zoom = 0.887+0.221*approach;
    vec2 world = vec2(p.x/zoom+pan+0.007/scaleFactor(),(p.y-river())/zoom);
    if (world.y<0.0 || world.y>0.747+aa) { return vec4(c,0.0); }
    vec2 isle = vec2(world.x-0.643-0.817*pan,world.y-0.114);
    // Beyond the upper ledge, only the lintel and pagoda can cover a pixel.
    if (world.y>0.467+aa && abs(world.x)>0.312 && abs(isle.x)>0.161) {
        return vec4(c,0.0);
    }
    vec3 dark = vec3(0.113,0.099,0.071);
    vec2 q = world;
    float rough = 0.0;
    float grit = 0.0;
    if (world.y<0.30+aa) {
        rough = strata(q*vec2(10.0,19.0));
        grit = noise2(q*vec2(180.0,96.0));
    }
    vec3 distant = c;

    vec3 slate = vec3(0.207,0.249,0.217);
    vec3 behind = c;
    // A projecting headland reaches the far bank. Carry the same
    // foot and roof profile into its rippled image below the shore.
    float ripple = 0.0;
    float waveline = 0.0071*(noise2(isle*vec2(71.0,11.17))-0.47);
    float reflection = max(0.0,waveline-isle.y);
    if (reflection>0.0) {
        ripple = strata(isle*vec2(11.13,181.1)+vec2(sin(phase),cos(phase)))-0.5;
        isle += vec2(0.073*ripple,(3.273+1.211*ripple)*reflection);
    }
    if (abs(isle.x)<0.53) {
        float xx = isle.x+0.061*isle.y;
        float fog = strata(isle*vec2(9.11,53.1));
        float gr = strata(isle*vec2(17.3,21.1));
        float stepX = xx+0.043*(gr-0.53);
        float flank = smoothstep(0.021,0.291,abs(stepX-0.031));
        float cliff = 0.217-0.311*flank+0.19*max(stepX,0.0)-0.11*smoothstep(0.311,0.47,abs(stepX));
        cliff += (0.119*gr+0.057*fog-0.081)*smoothstep(0.041,0.11,abs(xx));
        float shadow = smoothstep(0.073,0.237,abs(xx));
        float wash = strata(isle*vec2(61.3,23.1)+vec2(0.67*gr));
        float slope = 0.41*gr+0.211*wash+0.317*fog;
        vec3 verdure = mix(slate,vec3(0.713,0.679,0.441),smoothstep(0.231,0.671,slope));
        float terrace = smoothstep(0.31,0.69,gr+0.231*(wash-0.43));
        verdure = mix(verdure,vec3(0.739,0.647,0.517),0.711*terrace*shadow);
        verdure *= 0.719+0.437*wash;
        float route = isle.x+0.019+0.043*sin(47.1*isle.y)+0.017*(gr-0.49);
        float path = stroke(abs(route),0.011+0.021*isle.y,0.007);
        float tread = abs(fract(isle.y*111.0+0.31*gr)-0.5);
        vec3 trail = vec3(0.719,0.627,0.49)*(0.57+0.47*wash+0.17*smoothstep(0.21,0.31,tread));
        verdure = mix(verdure,trail,path*smoothstep(0.021,0.11,isle.y));
        float cover = stroke(isle.y,cliff,aa*1.7);
        c = mix(c,verdure,cover);
        if (isle.y<0.351) {
            for (int j = 0; j<9; j++) {
                float k = float(j);
                float seed = hashCell(vec2(k,171.0));
                float side = 2.0*step(0.5,fract(0.5*k))-1.0;
                float x = side*(0.069+0.021*k+0.017*seed);
                float y = 0.171-0.249*smoothstep(0.021,0.291,abs(x-0.031))+0.14*max(x,0.0);
                vec2 root = vec2(x,max(0.013,y));
                float h = 0.073+0.089*seed;
                vec2 b = (isle-root)/h;
                float pineInk = pine(b,seed,phase,aa/h);
                c = mix(c,mix(vec3(0.179,0.211,0.119),vec3(0.349,0.357,0.217),wash),pineInk);
                c = boulder(c,isle,root,vec2(0.081,0.067)*(0.33+0.819*seed),seed,aa);
            }
        }
    }
    if (abs(isle.x)<0.151 && isle.y>0.143 && isle.y<0.611) {
        float px = aa/zoom;
        float x = abs(isle.x);
        vec3 copper = vec3(0.697,0.457,0.271);
        vec3 shade = vec3(0.311,0.181,0.119);
        // Stacked discs gather around the bronze mast above the ridge.
        float z = isle.y-0.469;
        float spire = bar(vec2(x,z-0.049),vec2(0.0021,0.064),px);
        float bead = abs(fract(z*111.0)-0.5);
        float rings = stroke(x,0.011-0.083*z,px)*stroke(bead,0.201,px*89.0);
        rings *= smoothstep(0.011,0.017,z)*stroke(z,0.101,px);
        c = mix(c,shade,max(spire,rings));
        c = mix(c,copper,stroke(length(vec2(x,z-0.114)),0.0041,px));
        for (int i = 0; i<5; i++) {
            float k = float(i);
            float h = isle.y-0.237-0.047*k;
            if (h < -0.071 || h>0.061) { continue; }
            float w = 0.113-0.0097*k;
            float a = x/w;
            if (a>1.119) { continue; }
            float peak = (0.017+0.023*step(3.5,k))*exp(-a*2.31)+0.017*a*a*a*a;
            float rib = h-peak;
            float wall = bar(vec2(x,h+0.021),vec2(0.391*w,0.034),px);
            c = mix(c,shade,wall);
            float column = isle.x*3.47/w;
            float bay = abs(fract(column)-0.5);
            float lit = bar(vec2(x,h+0.029),vec2(0.337*w,0.013),px);
            lit *= stroke(bay,0.381,px*3.11/w);
            float cell = hashCell(vec2(floor(column)+24.0,k+7.0));
            lit *= 0.613+0.297*cell+0.087*sin(phase*2.0+cell*31.0);
            c = mix(c,vec3(1.0,0.801,0.511),lit);
            float beam = bar(vec2(x,h+0.031),vec2(0.471*w,0.0027),px);
            float rail = max(beam,bar(vec2(x,h+0.026),vec2(0.461*w,0.0097),px)*stroke(bay,0.109,px*3.37/w));
            c = mix(c,shade,rail);
            c = mix(c,copper,bar(vec2(x,h+0.019),vec2(0.487*w,0.0011),px));
            float thickness = 0.017-0.011*a;
            float eave = max(x-w,abs(rib)-thickness);
            float tiles = abs(fract(x*117.0)-0.5);
            c = mix(c,shade,stroke(eave,0.0021,px));
            vec3 roof = mix(slate,vec3(0.431,0.471,0.411),0.39+tiles);
            c = mix(c,roof,stroke(eave,0.0,px));
            c = mix(c,copper,bar(vec2(x,rib+thickness-0.001),vec2(w,0.001),px));
            float bell = bar(vec2(x-w*0.911,h-0.001),vec2(0.001,0.011),px);
            c = mix(c,shade,bell);
            c = mix(c,copper,stroke(length(vec2(x-w*0.911,h+0.011)),0.0031,px));
        }
    }
    float haze = 1.0-smoothstep(0.0,0.111,isle.y);
    c = mix(c,behind,0.417*haze);
    if (reflection>0.0) {
        float blend = mix(0.0,0.577+0.097*smoothstep(0.017,0.11,reflection),smoothstep(0.0,0.013,reflection));
        c = mix(c,behind,blend);
    }
    if (q.y<0.32 && abs(q.x)<0.54) {
        for (int i = 0;i<8;i++) {
            float k = float(i);
            float seed = hashCell(vec2(k,42.0));
            float tx = 0.241+0.033*k;
            if (i>3) { tx = -tx+0.127; }
            vec2 b = vec2(tx,0.074-0.28*(abs(tx)-0.17));
            float ht = 0.097+0.101*seed;
            vec3 branch = mix(vec3(0.131,0.151,0.077),vec3(0.467,0.479,0.271),smoothstep(0.037,0.17,q.y)*(0.31+0.69*noise2(q*vec2(177.13,291.11))));
            c = mix(c,branch,pine((q-b)/ht,seed,phase,aa/ht));
        }
    }

    vec2 local = vec2(q.x,(q.y-0.093)*1.111);
    c = torii(c,local,aa/zoom,phase);
    float ax = abs(q.x);
    float px = aa/zoom;
    if (q.y<0.189 && ax<0.49) {
        float stairs = 0.153-0.39*q.y;
        float shelf = 0.097-0.497*max(0.0,ax-0.239);
        float weeds = 0.059*(rough-0.5)+0.029*(grit-0.41);
        float land = q.y-shelf-weeds;
        land = max(land,q.y-0.091-0.061*smoothstep(0.123,0.227,ax));
        land = max(land,ax-0.409+0.017*rough);
        float shade = smoothstep(0.21,0.691,rough+0.431*(grit-0.531));
        vec3 island = mix(vec3(0.179,0.203,0.113),vec3(0.563,0.571,0.316),shade);
        island *= 0.697+0.339*grit+0.129*smoothstep(0.031,0.097,q.y);
        c = mix(c,dark,stroke(land,0.0017,px));
        c = mix(c,island,stroke(land,0.0,px));
        vec2 bank = vec2(ax,q.y);
        float signX = 2.0*step(0.0,q.x)-1.0;
        for (int j = 0; j<9; j++) {
            float id = float(j);
            float seed = hashCell(vec2(id,signX+3.0));
            float x = 0.181+0.097*float(j%3)+0.079*(seed-0.5);
            float y = 0.079-0.031*floor(id/3.0)-0.31*(x-0.179);
            vec2 extent = vec2(0.029+0.053*seed,0.017+0.043*seed*seed);
            vec2 root = vec2(x,max(0.003,y));
            c = boulder(c,bank,root,extent,seed,px);
            c = blades(c,bank-root-vec2(0.011,extent.y*0.49),id+3.0*signX,phase,px);
        }
        float paving = q.y+0.00073*(grit-0.5);
        float stepId = min(4.0,floor(max(0.0,paving)*61.1));
        float v = clamp(paving*61.1-stepId,0.0,1.0);
        float cut = ax-stairs;
        float gap = abs(fract((q.x+0.0023*(rough-0.5))*(8.131+stepId*0.57)+0.417*stepId)-0.5);
        float ashlar = 0.23*rough+0.131*grit+0.061*smoothstep(0.173,0.53,gap);
        vec3 tread = vec3(0.537,0.468,0.357)+vec3(ashlar);
        tread *= 0.637+0.299*smoothstep(0.231,0.473,v);
        tread *= 1.0-0.611*stroke(gap,0.007,9.0*px);
        tread *= 1.0-0.53*stroke(min(v,1.0-v),0.067,px*53.0);
        tread += vec3(0.151*stroke(abs(v-0.47),0.037,51.0*px));
        float crossJoint = abs(fract(paving*147.0)-0.5);
        float tileTop = smoothstep(0.081,0.084,paving);
        tread *= 1.0-tileTop*0.341*stroke(crossJoint,0.041,px*111.0);
        float seam = max(cut,q.y-0.097);
        c = mix(c,tread,stroke(seam,0.0,px));
        float kerb = max(abs(cut-0.013)-0.013,q.y-0.089);
        c = mix(c,dark,stroke(kerb,0.0011,px));
        c = mix(c,vec3(0.417,0.397,0.317)+vec3(ashlar-0.091),stroke(kerb,-0.0017,px));
        c *= 1.0-0.411*bar(vec2(cut-0.019,q.y-0.043),vec2(0.004,0.043),px);
        c = mix(c,vec3(0.907,0.813,0.641),bar(vec2(cut-0.004,q.y-0.043),vec2(0.002,0.041),px));
        float lip = 0.0017*sin(q.x*137.1)+0.0091*rough+0.0031*grit;
        c = mix(c,vec3(0.471,0.439,0.311),stroke(q.y,lip,px)*stroke(ax,0.397,0.041));
    }
    // A jointed stone shaft, flared canopy and a pierced firebox.
    vec2 lamp = vec2(abs(q.x)-0.229,q.y-0.169);
    if (abs(lamp.x)<0.071 && abs(lamp.y)<0.131) {
        float x = abs(lamp.x);
        float y = lamp.y;
        float b = 0.009+0.011*smoothstep(0.041,0.071,-y);
        float stem = max(x-b,abs(y+0.053)-0.033);
        float base = max(x-0.031,abs(y+0.089)-0.006);
        float sill = max(x-0.031,abs(y+0.023)-0.0049);
        float window = max(x-0.019,abs(y)-0.019);
        float flare = 0.019+0.027*exp(-59.11*x)+0.0047*smoothstep(0.031,0.043,x);
        float roof = max(x-0.041,abs(y-flare)-0.0059-0.151*(0.039-x));
        float ball = length(lamp-vec2(0.0,0.057))-0.0091;
        float d = min(min(min(stem,base),sill),min(window,min(roof,ball)));
        float grainLine = noise2(lamp*211.0);
        vec3 stone = vec3(0.321,0.301,0.243)+vec3(0.23*grainLine+0.171*smoothstep(-0.009,0.003,lamp.x));
        c = mix(c,dark,stroke(d,0.0019,px));
        c = mix(c,stone,stroke(d,0.0,px));
        c = mix(c,dark,bar(lamp,vec2(0.014,0.014),px));
        c = mix(c,dark,bar(vec2(x,y+0.035),vec2(0.017,0.002),px));
        float slit = bar(vec2(x-0.0053,y),vec2(0.0043,0.011),px);
        vec3 warmth = vec3(1.0,0.71+0.09*cos(phase*7.0+13.0*q.x),0.209);
        c = mix(c,warmth,slit);
        c += vec3(0.34,0.139,0.018)*exp(-2137.0*dot(lamp,lamp));
    }
    float mask = smoothstep(0.014,0.21,length(c-distant));
    return vec4(c,mask);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

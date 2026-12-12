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
    return -0.31-0.09*(altitude-0.5);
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
    vec3 red = vec3(0.80,0.102,0.054);
    vec3 umber = vec3(0.44,0.052,0.040);
    vec3 black = vec3(0.037,0.048,0.051);
    vec3 gold = vec3(0.96,0.674,0.295);
    vec3 c = bg;
    float x = abs(p.x);
    float post = x-0.157+0.066*p.y;
    float span = 0.0208-0.014*p.y;
    float beam = stroke(abs(post),span,aa)*stroke(p.y,0.37,aa);
    vec3 lacquer = mix(umber,red,smoothstep(-0.62,-0.24,post/span));
    lacquer += vec3(0.134,0.092,0.044)*stroke(abs(post-0.71*span),0.0015,aa);
    float grainLine = noise2(vec2(616.0*post,p.y*13.0));
    lacquer *= 0.86+0.22*grainLine;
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
    float arch = p.y-0.374-0.052*pow(x/0.284,3.0);
    c = mix(c,red,bar(vec2(x,arch),vec2(0.25,0.013),aa));
    c = mix(c,black,bar(vec2(x,arch-0.017),vec2(0.286,0.011+0.016*x),aa));
    c = mix(c,gold,bar(vec2(x,arch-0.029-0.016*x),vec2(0.286,0.001),aa)*0.89);
    float rib = sin(x*377.0);
    float tile = bar(vec2(x,arch-0.018),vec2(0.263,0.009),aa)*smoothstep(0.51,0.87,rib);
    c = mix(c,vec3(0.222,0.219,0.184),tile);
    // A scalloped band carved into the underside of the lacquered roof.
    float scallop = length(vec2((fract(x*63.0)-0.5)/63.0,arch+0.001));
    float lip = bar(vec2(x,arch+0.006),vec2(0.25,0.006),aa);
    c = mix(c,umber,0.84*lip);
    c = mix(c,gold,0.79*lip*stroke(abs(scallop-0.0063),0.00084,aa));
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
    float line = p.y-0.213-2.18*x*x;
    if (x<0.132) {
        c = mix(c,black,stroke(abs(line),0.0036,aa));
        c = mix(c,gold,stroke(abs(line-0.002),0.0017,aa));
        float knot = floor((p.x+0.024)/0.048);
        float dy = p.y-0.213-2.18*knot*knot*0.048*0.048;
        float dx = p.x-0.048*knot+dy*0.26*breeze*sin(phase*4.0+knot)+0.0031*(fract(floor(dy*131.0)*0.5)-0.25)*3.0;
        c = mix(c,black,bar(vec2(dx,dy+0.019),vec2(0.0047,0.019),aa));
        c = mix(c,vec3(1.0,0.933,0.764),bar(vec2(dx,dy+0.02),vec2(0.0036,0.015),aa));
    }
    // Ribbed paper lanterns swing from the curved tips of the gate.
    // Use the same rotation for the knot, the shade and its silk tassel.
    if (x>0.168 && x<0.30 && p.y>0.24 && p.y<0.42) {
        float side = sign(p.x);
        float turn = breeze*(0.127*sin(3.0*phase+side)+0.044*cos(7.0*phase+side));
        vec2 delta = p-vec2(side*0.229,0.391);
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
    float front = 0.47+0.19*cos(9.0*v.x)+0.13*cos(20.0*v.x+1.4);
    float canopy = length(vec2(v.x,v.y-front*0.43));
    float dry = noise2(v*vec2(17.0,10.0));
    float fine = noise2(v*vec2(53.0,34.0));
    float edge = canopy+0.69*(dry-0.5)+0.37*(fine-0.5);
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
vec4 draw(vec2 pixel) {
    vec2 p = sheet(pixel);
    vec3 c = texelFetch(rangeTex,ivec2(pixel),0).rgb;
    float phase = 6.28318530718*fract(time);
    float aa = scaleFactor()/resolution.y;
    // Pull the dolly back inside the paper when a portrait crop narrows it.
    float pan = (travel-0.5)*0.83/scaleFactor();
    float zoom = 0.77+0.34*approach;
    vec2 world = vec2(p.x/zoom+pan+0.124/scaleFactor(),(p.y-river())/zoom);
    if (world.y<0.0 || world.y>0.60+aa) { return vec4(c,0.0); }
    vec2 isle = vec2(world.x-0.71-0.32*pan,world.y);
    // Beyond the upper ledge, only the lintel and pagoda can cover a pixel.
    if (world.y>0.32+aa && abs(world.x)>0.312 && abs(isle.x)>0.141) {
        return vec4(c,0.0);
    }
    vec3 dark = vec3(0.038,0.075,0.075);
    vec2 q = world;
    float rough = 0.0;
    float grit = 0.0;
    if (world.y<0.30+aa) {
        rough = strata(q*vec2(10.0,19.0));
        grit = noise2(q*vec2(180.0,96.0));
    }
    float rock = 0.116-0.28*max(0.0,abs(q.x)-0.17)+0.069*(rough-0.5)+0.017*(grit-0.5);
    vec3 distant = c;
    float hill = 0.23-0.61*abs(isle.x)+0.089*(rough-0.5)+0.019*(grit-0.5);
    vec3 slate = vec3(0.125,0.232,0.227);
    c = mix(c,mix(slate,vec3(0.33,0.411,0.376),rough),stroke(world.y,hill,aa));
    if (abs(isle.x)<0.14 && isle.y>0.16 && isle.y<0.56) {
        float px = aa/zoom;
        float x = abs(isle.x);
        vec3 copper = vec3(0.711,0.487,0.236);
        vec3 shade = vec3(0.095,0.180,0.183);
        // Stacked discs gather around the bronze mast above the ridge.
        float z = isle.y-0.453;
        float spire = bar(vec2(x,z-0.030),vec2(0.0021,0.047),px);
        float bead = abs(fract(z*142.0)-0.5);
        float rings = stroke(x,0.013-0.14*z,px)*stroke(bead,0.19,px*112.0);
        rings *= smoothstep(0.01,0.015,z)*stroke(z,0.066,px);
        c = mix(c,shade,max(spire,rings));
        c = mix(c,copper,stroke(length(vec2(x,z-0.074)),0.0049,px));
        for (int i = 0; i<4; i++) {
            float k = float(i);
            float h = isle.y-0.264-0.054*k;
            if (h < -0.078 || h>0.055) { continue; }
            float w = 0.123-0.018*k;
            float a = x/w;
            if (a>1.06) { continue; }
            float peak = 0.033*exp(-a*3.0)+0.024*a*a*a*a;
            float rib = h-peak;
            float wall = bar(vec2(x,h+0.037),vec2(0.46*w,0.038),px);
            c = mix(c,shade,wall);
            float column = isle.x*78.0;
            float bay = abs(fract(column)-0.5);
            float lit = bar(vec2(x,h+0.024),vec2(0.407*w,0.011),px);
            lit *= stroke(bay,0.382,px*61.0);
            float cell = hashCell(vec2(floor(column)+24.0,k+7.0));
            lit *= 0.53+0.37*cell+0.088*sin(phase*2.0+cell*31.0);
            c = mix(c,vec3(1.0,0.77,0.381),lit);
            float rail = bar(vec2(x,h+0.037),vec2(0.57*w,0.0021),px);
            rail = max(rail,bar(vec2(x,h+0.033),vec2(0.557*w,0.0064),px)*stroke(bay,0.073,px*56.0));
            c = mix(c,shade,rail);
            c = mix(c,copper,bar(vec2(x,h+0.028),vec2(0.563*w,0.001),px)*0.74);
            float eave = bar(vec2(x,rib),vec2(w,0.013*(1.0-0.78*a)),px);
            float tiles = abs(fract(x*103.0)-0.5);
            c = mix(c,mix(shade,slate,0.28+1.1*tiles),eave);
            c = mix(c,copper,eave*stroke(abs(rib-0.011+0.010*a),0.0012,px)*0.8);
            float bell = bar(vec2(x-w*0.918,h-0.007),vec2(0.001,0.010),px);
            c = mix(c,shade,bell);
            c = mix(c,copper,stroke(length(vec2(x-w*0.918,h+0.004)),0.0035,px));
        }
    }
    if (q.y<0.32 && abs(q.x)<0.54) {
        for (int i = 0;i<8;i++) {
            float k = float(i);
            float seed = hashCell(vec2(k,42.0));
            float tx = 0.225+0.041*k;
            if (i>3) { tx = -tx+0.153; }
            vec2 b = vec2(tx,0.074-0.28*(abs(tx)-0.17));
            float ht = 0.084+0.119*seed;
            c = mix(c,dark,pine((q-b)/ht,seed,phase,aa/ht));
        }
    }
    vec2 local = vec2(q.x,q.y-0.124);
    c = torii(c,local,aa/zoom,phase);
    vec3 stone = mix(dark,vec3(0.302,0.373,0.316),smoothstep(0.44,0.72,rough*0.75+0.25*grit));
    c = mix(c,stone,stroke(q.y,rock,aa));
    c = mix(c,dark,bar(vec2(q.x,local.y+0.013),vec2(0.208,0.017),aa));
    if (q.y<0.13) {
        float stepId = floor(q.y*80.0);
        float w = 0.131-stepId*0.004;
        float joints = 1.0-smoothstep(0.0,0.049,abs(fract(q.x*18.0+0.47*stepId)-0.5));
        float ns = 0.13*grit+0.095*rough-0.22*joints;
        ns -= 0.092*stroke(fract(q.y*80.0),0.21,0.12);
        ns += 0.07*noise2(vec2(q.x*277.0,stepId))*stroke(abs(q.x),0.045,0.056);
        vec3 steps = vec3(0.25,0.304,0.257)+vec3(ns+0.27*smoothstep(0.71,0.81,fract(q.y*80.0)));
        c = mix(c,steps,stroke(abs(q.x),w,aa));
        c = mix(c,dark,stroke(abs(abs(q.x)-w),0.006,aa));
    }
    // The pair of carved stone lanterns catches warm light from the shrine.
    vec2 lamp = vec2(abs(q.x)-0.180,q.y-0.166);
    if (abs(lamp.x)<0.046 && abs(lamp.y)<0.07) {
        float eaves = 0.021+0.012*exp(-abs(lamp.x)*149.0);
        float foot = bar(lamp+vec2(0.0,0.034),vec2(0.007,0.022),aa);
        foot = max(foot,bar(lamp+vec2(0.0,0.018),vec2(0.021,0.003),aa));
        foot = max(foot,bar(lamp+vec2(0.0,0.046),vec2(0.016,0.009),aa));
        foot = max(foot,bar(lamp,vec2(0.014,0.017),aa));
        foot = max(foot,bar(lamp-vec2(0.0,eaves),vec2(0.025,0.005),aa));
        foot = max(foot,stroke(length(lamp-vec2(0.0,0.04)),0.005,aa));
        c = mix(c,dark,foot);
        float slit = bar(vec2(abs(lamp.x)-0.0053,lamp.y),vec2(0.0038,0.012),aa);
        vec3 warmth = vec3(1.0,0.71+0.09*cos(phase*7.0+13.0*q.x),0.209);
        c = mix(c,warmth,slit);
        float falloff = exp(-2490.0*dot(lamp,lamp));
        c += vec3(0.34,0.139,0.018)*falloff;
    }
    // Store foreground coverage for the drifting petals.
    float mask = smoothstep(0.014,0.21,length(c-distant));
    return vec4(c,mask);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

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
uniform float palette;
uniform float light;
uniform float inclination;
uniform float precession;
uniform float corona;
uniform float incense;
uniform float polish;
uniform float dust;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

float rnd(float j) {
    return hashCell(vec2(j,87.0));
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 p) {
    vec2 q = p;
    float a = 0.52;
    float h = 0.0;
    for (int i = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2(3.75);
        a *= 0.5;
    }
    return h;
}

float sq(float x) {
    return x*x;
}

vec2 unit(float a) {
    return vec2(cos(a),sin(a));
}

float sector(float a, float n) {
    return (fract(a*n*0.159154943+0.5)-0.5)*(6.2831853/n);
}

float ink(float d, float aa) {
    return 1.0-smoothstep(-aa,aa,d);
}

float glow(float r, float s) {
    return 1.0/(1.0+sq(r/s));
}

float angleOf(vec2 p) {
    if (abs(p.x)<0.0000001) { return 1.570796327*(step(0.0,p.y)-step(p.y,0.0)); }
    return atan(p.y,p.x);
}

float scaleView() {
    return max(1.0/resolution.y,1.12/resolution.x);
}

vec2 view(vec2 pixel) {
    return (pixel-0.5*resolution)*scaleView();
}

// The rose window is on the far wall. Turn the camera up slightly
// so the verticals converge as the eye moves down the aisle.
vec3 eyePoint() {
    return vec3(0.35*(travel-0.5),-0.087+0.134*(altitude-0.5),1.0-0.96/(0.82+0.31*approach));
}

vec2 pitch() {
    return unit(0.096+0.014*(altitude-0.5));
}

vec2 nave(vec2 pixel) {
    vec2 s = view(pixel);
    vec2 cs = pitch();
    vec3 eye = eyePoint();
    vec2 ray = vec2(s.x,cs.x*s.y+0.96*cs.y)/max(0.08,0.96*cs.x-cs.y*s.y);
    return eye.xy+ray*(1.0-eye.z);
}
vec2 centre() {
    return vec2(0.0,0.103);
}

vec2 spin(vec2 p, float a) {
    vec2 cs = unit(a);
    return vec2(dot(vec2(cs.x,-cs.y),p),dot(cs.yx,p));
}

vec3 glasswork(vec2 p, float a, float t) {
    float r = length(p);
    float theta = angleOf(p);
    float ray = sector(theta,16.0);
    vec2 q = unit(ray)*r;
    vec2 heart = q-vec2(0.583,0.0);
    // A lancet is the intersection of arcs through two offset centres.
    float petal = length(vec2(heart.x,abs(heart.y)+0.384))-0.475;
    float pearl = length(q-vec2(0.721,0.0))-0.057;
    vec2 spandrel = unit(sector(theta+0.19634954,16.0))*r-vec2(0.776,0.0);
    float cusp = length(spandrel)-0.104;
    float cinque = length(unit(sector(angleOf(spandrel),5.0))*length(spandrel)-vec2(0.052,0.0))-0.032;
    vec2 nail = unit(sector(theta,48.0))*r-vec2(0.934,0.0);
    float bead = length(nail)-0.044;
    float crown = length(q-vec2(0.286,0.0))-0.049;
    float tracery = min(min(abs(petal),abs(cusp)),min(abs(crown),abs(bead)));
    tracery = min(tracery,min(abs(pearl),min(abs(r-0.882),abs(r-0.991))));
    float lead = min(abs(petal+0.027),abs(cusp+0.019));
    lead = min(lead,min(abs(cinque),abs(bead+0.022)));
    float panel = 19.0*r+0.29*sin(32.0*theta);
    float facet = floor(panel)+67.0*floor(theta*10.18591636+0.5);
    float shade = rnd(facet);
    float grit = noise2(p*vec2(147.0,209.0));
    float stria = noise2(p*vec2(63.0,36.0));
    // Cobalt pot metal, flashed ruby, pale silver stain.
    vec3 blue = mix(vec3(0.012,0.064,0.43),vec3(0.043,0.243,0.35),palette);
    vec3 garnet = mix(vec3(0.58,0.065,0.018),vec3(0.25,0.017,0.039),palette);
    vec3 jewel = blue*(0.18+0.52*shade);
    if (petal<0.0) { jewel = mix(blue,garnet,smoothstep(0.32,0.64,0.54+0.33*sin(panel*0.93)+0.15*shade)); }
    if (cusp<0.0 || bead<0.0) { jewel = blue*1.74; }
    if (pearl<0.0 || crown<0.0 || cinque<0.0) { jewel = vec3(1.48,0.85,0.41)*(0.28+shade); }
    // The light crosses successive panes as the window turns.
    float azimuth = 8.0*theta-3.0*t+3.14*r;
    float chase = sq(sq(0.5+0.5*sin(azimuth+1.02*sin(16.0*theta+t))));
    float sun = glow(r-0.5-0.37*sin(4.0*t+8.0*theta),0.099);
    jewel *= 0.61+0.67*chase+0.48*sun;
    jewel += vec3(0.461,0.17,0.032)*glow(r-0.71,0.118)*chase;
    float seam = min(abs(sin(panel*3.141593))*0.017,abs(sin(theta*32.0+1.570796))*0.031*r);
    jewel *= 0.18+0.82*smoothstep(0.001,0.006,min(lead,seam));
    jewel *= sq(0.36+0.73*grit+0.51*stria)*(0.29+1.13*light+0.15*cos(24.0*r-4.0*t));
    // Small diamonds of silver stain between the lead cames.
    float shard = r*24.0+noise2(p*46.0)*0.16;
    float cutA = abs(fract(theta*7.6394373+shard*0.69)-0.5);
    float cutB = abs(fract(theta*7.6394373-shard*0.69)-0.5);
    float diamond = min(cutA,cutB);
    float leadLine = 1.0-smoothstep(0.006,0.062,diamond);
    vec3 silver = vec3(1.47,1.02,0.62)*smoothstep(0.61,0.94,shade)*smoothstep(0.4,0.66,stria);
    jewel = jewel*(1.0-0.44*leadLine)+silver*(0.31+0.87*light)+jewel.rrb*0.047;
    jewel += vec3(1.38,0.692,0.169)*exp(-sq((r-0.247)*6.12))*(0.12+0.72*chase)*light;
    vec3 stone = vec3(0.003,0.004,0.009)+vec3(0.13,0.102,0.09)*glow(tracery-0.009,0.002);
    return mix(jewel,stone,ink(tracery-0.009,a));
}
vec4 draw(vec2 pixel) {
    vec2 p = nave(pixel);
    vec2 v = p-centre();
    float a = scaleView();
    float t = 6.2831853*fract(time);
    float r = length(v);
    float theta = angleOf(v);
    float stone = fbm(p*vec2(54.0,31.0));
    float seam = abs(fract(0.5+p.y*21.0)-0.5);
    vec3 c = vec3(0.038,0.032,0.026)*(0.44+0.63*stone)*(0.37+0.63*smoothstep(0.0,0.062,seam));
    float voussoir = abs(fract(theta*10.18591636+0.5)-0.5);
    float block = noise2(p*vec2(365.0,271.0));
    float ashlar = 0.34+0.53*stone+0.32*block;
    c *= ashlar*(0.6+0.4*smoothstep(0.0,0.063,voussoir));
    if (p.y< -0.099 && r>0.337) {
        float riser = abs(fract((p.y+0.174)*78.0+0.5)-0.5);
        c *= 0.66+0.74*smoothstep(0.0,0.18,riser);
        c += vec3(0.08,0.054,0.026)*glow(riser-0.063,0.05);
    }
    float radius = length(vec2(abs(p.x)+0.092,p.y-0.124));
    float surround = min(abs(radius-0.424),abs(radius-0.461));
    float arch = smoothstep(0.12,0.18,p.y);
    c *= 1.0-arch*0.61*glow(surround,0.016);
    c += vec3(0.108,0.079,0.049)*arch*glow(surround-0.004,0.0023)*ashlar;
    if (p.y< -0.104 && r>0.329) {
        vec2 stepUV = vec2(abs(p.x),p.y+0.209);
        float plinth = max(stepUV.x-0.118,stepUV.y-0.021);
        float cornice = max(stepUV.x-0.124,abs(stepUV.y-0.023)-0.003);
        float panel = max(abs(stepUV.x-0.054)-0.043,abs(stepUV.y-0.0115)-0.006);
        vec3 shade = vec3(0.037,0.026,0.017)*ashlar+vec3(0.076,0.047,0.021)*glow(panel,0.00092);
        c = mix(c,shade,ink(plinth,a));
        c += vec3(0.063,0.042,0.027)*ink(cornice,a)*ashlar;
    }
    if (r<0.293) { c = glasswork(spin(v/0.293,0.072*sin(2.0*t)+0.113*palette),a*2.45,t); }
    if (r>0.291 && r<0.344) {
        float rib = min(abs(r-0.3),min(abs(r-0.315),abs(r-0.336)));
        float tile = abs(sin(theta*55.0));
        c += vec3(0.151,0.136,0.123)*(0.24+0.85*stone)*glow(rib,0.0029)*smoothstep(0.0,0.26,tile);
        c += vec3(0.089,0.045,0.017)*glow(abs(r-0.324),0.0031)*sq(sq(tile));
    }
    c += vec3(0.059,0.041,0.022)*glow(r-0.287,0.026)*light;
    float x = abs(p.x);
    if (x>0.347) {
        // The side walls recede along the same depth axis as the piers.
        vec3 eye = eyePoint();
        float along = 0.0;
        vec2 wall = p;
        float bay = 0.2;
        if (x>0.547) {
            float dist = ((2.0*step(0.0,p.x)-1.0)*0.547-eye.x)/(p.x-eye.x);
            along = (1.0-dist)*(1.0-eye.z);
            wall = vec2(along,mix(eye.y,p.y,dist));
            a *= 0.5+0.74*dist;
            float grain = noise2(wall*vec2(112.0,83.0));
            float joint = abs(fract(wall.y*21.0+0.5)-0.5);
            c = vec3(0.087,0.072,0.054)*(0.36+0.56*grain)*(0.53+0.47*smoothstep(0.0,0.071,joint));
            bay = 0.181;
        } else {
            along = x-0.347;
        }
        float k = floor(along/bay);
        float u = (fract(along/bay)-0.5)*0.161;
        float d = length(vec2(abs(u)+0.077,max(0.0,wall.y-0.106)))-0.132;
        d = max(d,-0.174-wall.y);
        float small = abs(abs(u)-0.025);
        float leaf = length(vec2(small+0.064,max(0.0,wall.y-0.089)))-0.086;
        float mullion = length(vec2(u,wall.y-0.159))-0.014;
        float sill = abs(wall.y+0.168);
        float relief = min(abs(d-0.006),abs(d-0.015));
        float grey = fbm(wall*vec2(69.0,62.0));
        c *= 1.0-0.54*glow(d-0.023,0.006);
        c += vec3(0.092,0.074,0.048)*(0.43+grey)*(glow(relief,0.002)+glow(sill,0.0034));
        float pane = abs(sin(251.0*u)*sin(103.0*wall.y+cos(127.0*u)));
        float jewel = sin(33.0*wall.y+k+palette*4.0+cos(157.0*u));
        vec2 medallion = vec2(u,0.63*(wall.y+0.017));
        float rho = length(medallion);
        float clover = length(abs(medallion)-vec2(0.017))-0.017;
        float motif = min(abs(rho-0.043),abs(clover));
        jewel = mix(jewel,0.67+0.31*cos(131.0*rho+0.99*k),ink(clover,a));
        vec3 lancet = mix(vec3(0.035,0.231,0.418),vec3(0.391,0.036,0.024),smoothstep(0.48,0.82,jewel));
        lancet *= smoothstep(0.028,0.24,pane)*(0.21+1.03*noise2(wall*154.0))*light;
        lancet += vec3(0.68,0.54,0.34)*glow(abs(jewel)-0.372,0.069)*noise2(wall*54.0);
        lancet *= 0.05+0.95*ink(min(leaf,mullion),a);
        float tint = noise2(wall*vec2(195.0,117.0));
        vec2 diamond = vec2(u*101.0,wall.y*61.0);
        vec2 lattice = abs(fract(vec2(diamond.x+diamond.y,diamond.x-diamond.y))-vec2(0.5));
        float lead = min(lattice.x,lattice.y);
        float bar = min(abs(fract(wall.y*15.0+0.5)-0.5)*0.067,abs(u));
        float opening = ink(min(leaf,mullion),a);
        lancet = (lancet*0.66+vec3(0.61,0.485,0.359)*sq(tint)*opening*(0.24+light))*smoothstep(0.0,0.11,lead);
        lancet += vec3(1.17,0.71,0.171)*glow(motif,0.0017)*(0.49+tint)*light;
        lancet *= 0.18+0.82*smoothstep(0.0007,0.0025,bar);
        c = mix(c,lancet,ink(d,a));
        if (wall.y>0.234) {
            float sillY = abs(wall.y-0.249);
            float clerestory = max(length(vec2(abs(u)+0.037,max(0.0,wall.y-0.354)))-0.077,0.266-wall.y);
            float rib = min(abs(u),abs(abs(u)-0.021));
            vec3 upper = mix(vec3(0.162,0.218,0.296),vec3(0.81,0.568,0.256),tint);
            upper *= (0.24+light)*smoothstep(0.003,0.11,lead)*smoothstep(0.002,0.004,rib);
            c = mix(c,upper,ink(clerestory,a));
            c += vec3(0.084,0.062,0.049)*ashlar*(glow(sillY,0.0018)+glow(clerestory-0.005,0.0021));
        }
        c += vec3(0.089,0.068,0.047)*glow(d-0.006,0.004);
    }
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

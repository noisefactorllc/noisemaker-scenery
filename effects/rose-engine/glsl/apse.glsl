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
    return atan(p.y,p.x+1e-8);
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
    vec3 c = vec3(0.018,0.023,0.038)*sq(0.21+stone)*(0.37+0.63*smoothstep(0.0,0.062,seam));
    if (r<0.293) { c = glasswork(spin(v/0.293,0.072*sin(2.0*t)+0.113*palette),a*2.45,t); }
    if (r>0.291 && r<0.344) {
        float rib = min(abs(r-0.3),min(abs(r-0.315),abs(r-0.336)));
        float tile = abs(sin(theta*55.0));
        c += vec3(0.106,0.119,0.156)*(0.24+0.85*stone)*glow(rib,0.0029)*smoothstep(0.0,0.26,tile);
        c += vec3(0.089,0.045,0.017)*glow(abs(r-0.324),0.0031)*sq(sq(tile));
    }
    c += vec3(0.012,0.062,0.138)*glow(r-0.287,0.039)*light;
    float x = abs(p.x);
    if (x>0.347) {
        // The side walls recede along the same depth axis as the piers.
        vec3 eye = eyePoint();
        float along = 0.0;
        vec2 wall = p;
        float bay = 0.2;
        if (x>0.547) {
            float dist = (sign(p.x)*0.547-eye.x)/(p.x-eye.x);
            along = (1.0-dist)*(1.0-eye.z);
            wall = vec2(along,mix(eye.y,p.y,dist));
            a *= 0.5+0.74*dist;
            float block = noise2(wall*vec2(112.0,83.0));
            float joint = abs(fract(wall.y*21.0+0.5)-0.5);
            c = vec3(0.017,0.022,0.039)*(0.36+0.56*block)*(0.53+0.47*smoothstep(0.0,0.071,joint));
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
        float pane = abs(sin(251.0*u)*sin(103.0*wall.y+cos(127.0*u)));
        float jewel = sin(47.0*wall.y+k+palette*4.0+cos(205.0*u));
        vec3 lancet = mix(vec3(0.035,0.231,0.418),vec3(0.391,0.036,0.024),smoothstep(0.48,0.82,jewel));
        lancet *= smoothstep(0.028,0.24,pane)*(0.21+1.03*noise2(wall*154.0))*light;
        lancet += vec3(0.68,0.54,0.34)*glow(abs(jewel)-0.372,0.069)*noise2(wall*54.0);
        lancet *= 0.05+0.95*ink(min(leaf,mullion),a);
        c = mix(c,lancet,ink(d,a));
        c += vec3(0.027,0.056,0.109)*glow(d-0.006,0.004);
    }
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

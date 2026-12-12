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
uniform highp sampler2D printTex;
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

float twig(vec2 p, vec2 a, vec2 b, float ra, float rb, float aa) {
    vec2 ax = b-a;
    float t = clamp(dot(p-a,ax)/dot(ax,ax),0.0,1.0);
    return stroke(length(p-a-t*ax),mix(ra,rb,t),aa);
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

// Shear each moving lattice into the current and displace the petal
// independently. The lattice wraps by a whole hash period at the seam.
vec3 leaves(vec3 bg, vec2 p, float phase, float aa, float mask, float nearMask) {
    vec3 c = bg;
    if (petals<=0.0) { return c; }
    for (int i = 0;i<6;i++) {
        float k = float(i);
        float z = k/5.0;
        float pitch = 0.083+0.268*z*z;
        vec2 q = (p+vec2((travel-0.5)*(0.66+1.14*z),0.13*altitude))/pitch;
        float cycle = phase*0.15915494309;
        q += vec2(-7.0,5.0)*cycle;
        // Keep the current's shear bounded even on the nearest plane.
        vec2 stream = vec2(0.61*sin(p.y*5.0+phase+k),0.56*cos(p.x*6.0-2.0*phase+k));
        q += stream*(0.71/(1.0+2.3*pitch));
        vec2 cell = floor(q);
        vec2 id = cell-vec2(7.0,5.0)*floor(cell/vec2(7.0,5.0))+vec2(19.0*k);
        float seed = hashCell(id);
        if (seed>petals*0.73) { continue; }
        float a = hashCell(id+vec2(59.0,12.0));
        float b = hashCell(id+vec2(87.0,31.0));
        float twirl = phase*(3.0+floor(4.0*a))+23.0*b;
        vec2 r = (fract(q)-vec2(0.5)-0.58*(vec2(a,b)-vec2(0.5))-0.059*vec2(cos(twirl),sin(twirl)))*pitch;
        float size = pitch*(0.019+0.057*b);
        float blur = 0.53*abs(focus-z)*size;
        if (length(r)>1.4*(size+blur+aa)) { continue; }
        vec2 axis = vec2(cos(twirl),sin(twirl));
        vec2 uv = vec2(dot(r,axis),dot(r,vec2(-axis.y,axis.x)))/size;
        uv.y += 0.19*(uv.x*uv.x-0.31)*sin(3.0*phase+a*16.0);
        float d = length(vec2(uv.x,uv.y*(1.74+1.09*abs(sin(phase*5.0+31.0*a)))))-0.8+0.24*uv.x;
        float coverage = stroke(d*size,0.0,aa+blur)*smoothstep(seed,seed+0.07,petals*0.73);
        coverage *= size*size/(size*size+blur*blur+0.18*aa*aa);
        if (k<2.0) { coverage *= 1.0-mask; }
        if (k<4.0) { coverage *= 1.0-nearMask; }
        vec3 tint = mix(vec3(0.67,0.047,0.024),vec3(1.0,0.492,0.065),a);
        float vein = stroke(abs(uv.y),0.022,aa/size);
        tint = mix(tint,vec3(0.992,0.602,0.125),0.58*vein*z);
        c = mix(c,tint,coverage*(0.61+0.36*z));
    }
    return c;
}

vec4 draw(vec2 pixel) {
    vec2 p = sheet(pixel);
    float phase = 6.28318530718*fract(time);
    float aa = scaleFactor()/resolution.y;
    float depth = river()-p.y;
    vec4 printed = texelFetch(printTex,ivec2(pixel),0);
    vec3 c = printed.rgb;
    float nearMask = 0.0;
    if (depth>0.0) {
        vec2 flow = vec2(0.52*sin(phase),0.88*cos(phase));
        float ripples = noise2(p*vec2(19.0,313.0)+flow);
        float turbulence = strata(p*vec2(8.1,102.0)+flow);
        float waves = (ripples-0.5)*0.62+(turbulence-0.5)*0.96;
        vec2 q = p+vec2(0.029*waves,depth*(2.12+0.66*waves)+0.004*waves);
        ivec2 hi = ivec2(textureSize(printTex,0))-ivec2(1);
        ivec2 uv = ivec2(clamp(q/aa+0.5*resolution,vec2(0.0),vec2(hi)));
        vec3 mirrored = texelFetch(printTex,uv,0).rgb;
        c = mix(mirrored,vec3(0.258,0.419,0.423),0.24+0.55*smoothstep(0.05,0.56,depth));
        c += vec3(waves*0.24);
        // Broken strokes of gold follow the lantern reflections downstream.
        float dock = q.x/(0.77+0.34*approach)+((travel-0.5)*0.83+0.124)/scaleFactor();
        float dx = abs(dock)-0.180+0.035*waves;
        float flare = exp(-1040.0*dx*dx-7.0*abs(depth-0.13));
        float cuts = smoothstep(0.18,0.5,abs(waves)+0.18*turbulence);
        c += vec3(0.79,0.372,0.086)*flare*cuts;
        c = mix(c,vec3(1.0,0.921,0.692),smoothstep(0.42,0.63,waves));
    }
    // A close stand of windblown pines slides past the water.
    if (p.y<0.67) {
        for (int i = 0;i<5;i++) {
            float k = float(i);
            float seed = hashCell(vec2(k,168.0));
            float ht = 0.28+0.78*seed+0.34*(scaleFactor()-1.0);
            float x = 0.776+0.22*k;
            if (i>1) { x = -x+0.33; }
            vec2 v = vec2(p.x-x+(travel-0.5)*0.89,p.y+0.5*scaleFactor()+0.11+0.1*altitude)/ht;
            float a = pine(v,seed,phase,aa/ht);
            nearMask = max(nearMask,a);
            c = mix(c,vec3(0.028,0.054,0.06),a);
        }
    }
    c = leaves(c,p,phase,aa,printed.a,nearMask);
    float fleck = hashCell(floor(pixel))-0.5;
    float fibre = noise2(p*vec2(64.0,650.0))-0.5;
    float wash = strata(p*14.0)-0.5;
    vec3 paper = vec3(0.985,0.954,0.865);
    c = mix(paper,c,0.82+0.24*ink);
    c += (0.042*fleck+0.073*fibre+0.069*wash)*vec3(grain);
    return vec4(clamp(c,vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

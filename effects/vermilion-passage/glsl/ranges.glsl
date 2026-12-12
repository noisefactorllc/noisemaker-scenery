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
    float passT = fract(time+0.5+(0.132-0.239*companion)/(2.0*halfSpan));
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

// Slow ridges and fast cliff faces cross one another along the gorge.
// Local rock coordinates keep the brush marks attached to each cliff.
vec4 mountain(vec2 p, float k, float phase, float aa) {
    float x = p.x+(travel-0.5)*(0.065+0.15*k)+k*3.7;
    float gap = 0.13+0.045*k;
    float m = x-3.7*k-0.09;
    float canyon = smoothstep(0.0,gap+0.24,abs(m));
    float w = 0.18+0.085*k;
    float id = floor(x/w);
    float u = fract(x/w)-0.5;
    float seed = hashCell(vec2(id,k+91.0));
    float h = noise2(vec2(x*3.2,15.0*k));
    float cut = strata(vec2(x*16.0,47.0*k));
    float summit = 0.17-0.10*k+0.43*h+0.23*(cut-0.5);
    summit -= (0.16+0.08*k)*(1.0-canyon);
    if (summit-p.y < -0.015) { return vec4(0.0); }
    float rib = strata(vec2(x*55.0+16.0,p.y*3.1+35.0*k));
    summit -= (0.12+0.05*k)*smoothstep(0.05+0.16*seed,0.5,abs(u)+0.1*(rib-0.5));
    float d = summit-p.y;
    if (d < -0.015) { return vec4(0.0); }
    float needles = noise2(vec2(x*470.0,p.y*95.0));
    float edge = smoothstep(-aa,aa,d+0.017*(needles-0.54));
    if (edge<=0.0) { return vec4(0.0); }
    float textureWash = strata(vec2(x*21.0+rib*1.3,p.y*12.0));
    float shade = smoothstep(0.26,0.73,0.31*textureWash+0.36*rib+0.16*needles+0.17*(1.0-cut));
    float vein = smoothstep(0.55,0.64,rib+0.15*(textureWash-0.5));
    float carve = smoothstep(0.42,0.84,needles)*smoothstep(0.55,0.78,textureWash);
    vec3 fog = vec3(0.977,0.936,0.802);
    vec3 pigment = mix(vec3(0.59,0.71,0.65),vec3(0.025,0.117,0.144),k/3.0);
    vec3 col = mix(pigment,vec3(0.7,0.80,0.66),0.04+0.28*shade+0.16*vein+0.39*carve);
    col *= 0.85+0.23*smoothstep(0.0,0.026,d);
    // A wash gathers in the split grain of the rock. Leave streaks
    // of bare paper on the narrow side of the ridges.
    float slip = p.y*0.36+rib*0.092+textureWash*0.041;
    float seam = noise2(vec2(135.0*x+7.0*slip,10.0*slip));
    float stain = smoothstep(0.54,0.78,seam)*smoothstep(0.36,0.68,rib);
    col = mix(col,vec3(0.043,0.132,0.157),0.45*stain);
    float rim = smoothstep(0.52,0.79,1.0-seam)*smoothstep(0.46,0.72,shade);
    col = mix(col,vec3(0.952,0.903,0.71),0.46*rim);
    // Broken streaks descend at different speeds in the same channel.
    if (k > 1.5 && seed > 0.30) {
        float level = 0.079+0.12*seed-0.119*(k-2.0);
        float xf = (u-0.04)*w+0.0022*(textureWash-0.5);
        float line = noise2(vec2(xf*720.0,seed*96.0));
        float spray = 0.81+0.19*sin(p.y*146.0+phase*10.0+line*8.0);
        float fall = stroke(abs(xf),0.011+0.013*torrent+0.004*line,aa);
        fall *= smoothstep(-0.012,0.0,level-p.y+0.008*(line-0.5));
        col = mix(col,vec3(0.98,0.995,0.905),fall*spray*(0.48+0.5*line));
    }
    vec2 drift = vec2(1.12*sin(phase+k),0.55*cos(phase));
    float vapour = strata(p*vec2(3.8,22.0)+drift+vec2(k*5.0));
    float bank = smoothstep(0.02,0.36,d+0.22*(vapour-0.5));
    float heightFog = smoothstep(0.0,0.19,0.10*(1.0-k)-p.y+0.19*(vapour-0.43));
    float fogAmount = 0.13+0.39*bank+0.46*heightFog+mist*0.18;
    float strength = min(0.99,0.58+0.14*k)*(1.0-0.95*min(1.0,fogAmount));
    return vec4(mix(fog,col,strength),edge);
}

vec3 sky(vec2 p, float phase, float aa) {
    vec2 sun = vec2(0.155-0.032*(travel-0.5),0.222+0.16*(solar-0.5));
    vec3 paper = vec3(0.991,0.946,0.822);
    vec3 c = mix(paper,vec3(0.898,0.805,0.632),smoothstep(0.14,0.74,p.y));
    float n = strata(p*vec2(2.4,13.0)+vec2(sin(phase),0.32*cos(phase)));
    float dist = length(p-sun);
    float disc = stroke(dist,0.169+0.032*approach,aa);
    vec3 cinnabar = mix(vec3(1.0,0.46,0.21),vec3(0.82,0.095,0.067),smoothstep(-0.18,0.13,p.y-sun.y));
    c = mix(c,cinnabar,disc);
    float cloud = strata(p*vec2(4.6,70.0)+vec2(1.5*sin(phase),cos(phase)));
    c = mix(c,paper,0.88*smoothstep(0.58,0.78,0.46*n+0.54*cloud));
    c += vec3(0.047*(n-0.5));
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
    float waterline = -0.31-0.09*(altitude-0.5);
    // Only the crest of a ripple samples below the waterline.
    if (p.y<waterline-0.006-aa) { return vec4(0.0,0.0,0.0,1.0); }
    float phase = 6.28318530718*fract(time);
    vec2 land = p*mix(1.05,0.92,approach)+vec2(0.0,0.03*(altitude-0.5));
    // Each cliff already contains its atmospheric wash. Only the
    // antialiased edge needs another ridge behind it.
    vec3 c = vec3(0.0);
    float clearPaper = 1.0;
    for (int i = 3; i>=0; i--) {
        vec4 layer = mountain(land,float(i),phase,aa);
        c += layer.rgb*(clearPaper*layer.a);
        clearPaper *= 1.0-layer.a;
        if (clearPaper<=0.0) { break; }
    }
    if (clearPaper>0.0) { c += clearPaper*sky(p,phase,aa); }
    c = crane(c,p,1.0,phase,aa);
    c = crane(c,p,0.0,phase,aa);
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

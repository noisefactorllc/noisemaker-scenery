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
uniform float dawn;
uniform float patina;
uniform float mist;
uniform float rings;
uniform float ripples;
uniform float petals;
uniform float motes;
uniform float focus;
in vec2 v_texCoord;
out vec4 fragColor;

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

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float clockPhase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float t = clockPhase();
    return vec3((travel-0.5)*1.98,0.638+0.29*(altitude-0.5)+0.033*sin(3.0*t),2.44*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float upright = 1.0-smoothstep(0.6,1.48,resolution.x/resolution.y);
    vec2 p = turn((uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.16),0.014*sin(2.0*t));
    vec2 yz = turn(vec2(p.y,0.989+0.028*upright),-0.085-0.068*upright+0.016*cos(2.0*t));
    vec2 xz = turn(vec2(p.x,yz.y),0.084*(travel-0.5)-0.205*upright+0.014*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sunway() {
    return normalize(vec3(-0.367,0.184+0.172*dawn,1.0));
}

// Inverse perspective from the sunward slopes. Each profile has its own
// distance to the boat so that the gaps change as the boat crosses the bay.
float summit(float x, float width) {
    float d = abs(x)/width;
    return 1.0/sqrt(1.0+sq(sq(d)));
}


// A V of egrets crosses the pass. The outer primaries open behind the
// elbow on the downstroke, slightly out of phase from bird to bird.
float feather(vec2 q, vec2 a, vec2 b, float r0, float r1) {
    vec2 v = b-a;
    float f = sat(dot(q-a,v)/max(0.00001,dot(v,v)));
    return length(q-a-f*v)-mix(r0,r1,f);
}

vec3 flight(vec3 base, vec3 eye, vec3 ray, float t) {
    vec3 result = base;
    if (ray.y < 0.071 || ray.y > 0.489) { return result; }
    for (int j = 0; j < 5; j++) {
        float k = float(j);
        float side = 1.0-4.0*fract(0.5*k);
        float z = 27.0+1.61*k+7.4*sin(t+0.1);
        float d = (z-eye.z)/max(0.1,ray.z);
        vec3 bird = vec3(12.6*sin(t+0.016*k)-0.11*k,6.57+0.44*k+0.585*cos(t*2.0+0.44*k),z);
        bird.x += side*k*1.104;
        bird.y += side*0.537+0.068*sin(14.0*t+k);
        vec2 q = (eye.xy+d*ray.xy-bird.xy)*1.396;
        if (abs(q.x) > 1.19 || abs(q.y) > 1.11) { continue; }
        float beat = t*14.0+1.146*k+0.36*cos(t*2.0+k);
        float stroke = sin(beat);
        vec2 v = turn(q,0.15*sin(3.0*t+1.47*k));
        vec2 a = vec2(abs(v.x),v.y);
        vec2 elbow = vec2(0.464,0.137+0.27*stroke);
        vec2 tip = vec2(1.004-0.28*sq(stroke),0.109+0.687*sin(beat-0.45));
        float wing = min(feather(a,vec2(0.0),elbow,0.044,0.084),feather(a,elbow,tip,0.082,0.002));
        float body = length(q*vec2(0.69,1.0))-0.112;
        float throat = feather(q,vec2(0.0,0.025),vec2(0.043,0.169),0.043,0.062);
        float contour = min(min(body,throat),wing);
        float day = sat(0.42+1.6*v.y+0.27*stroke+0.19*v.x);
        vec3 white = mix(vec3(0.531,0.362,0.224),vec3(2.2,1.33,0.927),day);
        white += vec3(0.476,0.322,0.154)*smoothstep(-0.06,0.0,contour);
        float mask = 1.0-smoothstep(-0.041,0.041,contour);
        result = mix(result,white,mask*smoothstep(0.0,11.0,d));
    }
    return result;
}

vec3 hills(vec3 eye, vec3 ray, float t) {
    vec2 p = ray.xy/max(ray.z,0.1);
    vec3 light = sunway();
    float sep = length(ray-light);
    float air = exp(-sep*4.25);
    vec2 weather = vec2(p.x*3.5+0.21*sin(t),p.y*9.0+0.22*cos(t));
    float vapor = fbm(weather+vec2(fbm(weather*1.75)));
    vec3 sky = mix(vec3(1.43,0.481,0.126),vec3(0.58,0.254,0.337),smoothstep(0.19,0.66,p.y+vapor*0.15));
    sky += vec3(0.48,0.105,0.106)*smoothstep(0.27,0.71,vapor);
    float cirrus = fbm(weather*vec2(2.8,4.2)+vec2(0.12*cos(t),vapor*3.77));
    sky = mix(sky,vec3(0.8,0.209,0.126)+vec3(0.7,0.53,0.318)*vapor,0.86*smoothstep(0.428,0.78,cirrus));
    sky += vec3(1.025,0.356,0.103)*air + vec3(5.7,3.6,1.35)*exp(-35.0*sep);
    sky += vec3(14.0,11.0,6.0)*(1.0-smoothstep(0.015,0.018,sep));
    if (p.y > 0.86) { return sky; }
    for (int j = 0; j < 5; j++) {
        float f = float(j);
        float z = 535.0/(1.0+0.49*f*f);
        if (z <= eye.z) { continue; }
        vec2 q = p*(1.0-eye.z/z)+eye.xy/z;
        float x = q.x;
        float r = x+f*17.0;
        float h = 0.0;
        if (j == 0) { h = 0.071+0.37*summit(x-0.76,0.58); }
        if (j == 1) { h = 0.052+0.211*summit(x-0.02,0.25)+0.47*summit(x-0.67,0.32); }
        if (j == 2) { h = 0.023+0.427*summit(x-0.32,0.201)+0.17*summit(x-0.81,0.34); }
        if (j == 3) { h = -0.027+0.555*summit(x+0.821,0.256)+0.507*summit(x-0.948,0.31); }
        if (j == 4) { h = -0.04+0.248*summit(x+0.915,0.348)+0.18*summit(x-0.064,0.172)+0.212*summit(x-0.72,0.36); }
        if (q.y > h+0.126) { continue; }
        h += 0.117*(fbm(vec2(r*8.7,7.913*f))-0.462);
        float crowns = noise2(vec2(r*155.0,f));
        h += 0.008*crowns+0.003*noise2(vec2(r*485.0,f));
        // Distinct clumped tree canopies round off the limestone crest.
        vec2 copse = vec2(r*78.0, f);
        float lobe = 0.0;
        for (int s = -1; s < 2; s++) {
            vec2 cell = floor(copse)+vec2(float(s),0.0);
            float u = abs(copse.x-cell.x-0.5);
            lobe = max(lobe,0.012*sqrt(max(0.0,sq(0.47+0.84*hashCell(cell))-u*u)));
        }
        h += lobe;
        float bank = h-q.y;
        if (bank < -0.002) { continue; }
        vec2 uv = vec2(r,q.y);
        float grove = fbm(uv*48.0);
        float cut = fbm(uv*vec2(52.0,8.0)+vec2(0.64*grove));
        float crown = smoothstep(0.38,0.64,grove+0.4*cut-0.24+0.5*exp(-bank*19.0));
        float leaf = sq(sat(1.8*grove-0.46));
        float flute = fbm(uv*vec2(185.0,17.0)+vec2(grove));
        float leaflets = noise2(uv*332.0);
        leaf += sq(sat((leaflets-0.27)*1.18))*0.39;
        vec3 slope = mix(vec3(0.091,0.067,0.057),vec3(0.473,0.237,0.149),sq(cut)*(0.352+1.64*flute));
        slope = mix(slope,vec3(0.025,0.028,0.022)+leaf*vec3(0.122,0.109,0.036),crown);
        float fog = fbm(uv*vec2(8.7,17.0)+vec2(0.42*cos(t),0.11*sin(t)+f));
        float wisp = smoothstep(0.52,0.81,fog+0.12-0.42*q.y);
        float extinction = (0.276+mist)*((0.13+0.59*exp(-9.0*q.y))*z*0.016+1.01*wisp+1.5*exp(-19.0*max(0.0,q.y)));
        vec3 veil = mix(vec3(0.417,0.279,0.313),vec3(0.91,0.488,0.346),exp(-q.y*6.5));
        veil += vec3(1.34,0.492,0.095)*air;
        vec3 ridge = mix(veil,slope,exp(-extinction));
        ridge += vec3(0.565,0.208,0.041)*air*air;
        sky = mix(sky,ridge,smoothstep(-0.0017,0.0017,bank)*smoothstep(0.0,10.0,z-eye.z));
    }
    // A bank of ground fog masks the open water behind the last bells.
    float ground = exp(-max(0.0,ray.y)*55.0-fbm(p*vec2(8.0,27.0))*0.69);
    sky = mix(sky,vec3(0.803,0.419,0.299)+vec3(0.47,0.154,0.034)*air,ground);
    return flight(sky,eye,ray,t);
}

vec4 bell(int j) {
    if (j == 0) { return vec4(3.938,-0.145,8.48,3.035); }
    if (j == 1) { return vec4(-12.2,-0.21,20.54,2.82); }
    if (j == 2) { return vec4(-9.1,-0.375,31.75,2.31); }
    if (j == 3) { return vec4(-5.9,-0.42,47.0,1.82); }
    return vec4(1.42,-0.24,43.8,1.69);
}

float lean(int j) {
    if (j == 0) { return -0.041; }
    if (j == 2) { return 0.263; }
    return 0.05*sin(4.0*float(j));
}

// Cast bronze. The lip, shoulder, finial and lifting eye all participate
// in the silhouette of both the direct and water-reflected rays.
float casting(vec3 p) {
    float r = length(p.xz);
    float d = (r+0.235*p.y-1.022)*0.96;
    d = min(d,max(r+0.235*p.y-1.035,abs(p.y-0.451)-0.014));
    d = min(d,max(r+0.235*p.y-1.035,abs(p.y-0.668)-0.012));
    {
        float shoulder = length(vec2(max(0.0,r-0.234),max(0.0,p.y-0.617)))-0.636;
        shoulder -= 0.37*max(0.0,0.635-p.y);
        float shoulderMix = sat(0.5+0.5*(d-shoulder)/0.047);
        d = mix(shoulder,d,shoulderMix)+0.047*shoulderMix*(1.0-shoulderMix);
        d = min(d,max(r-0.368,abs(p.y-1.225)-0.056));
        d = min(d,max(r-0.323,abs(p.y-1.262)-0.05));
        vec2 arch = vec2(p.x*0.85,p.y-1.454);
        float eye = length(vec2(length(arch)-0.178,p.z))-0.052;
        float crown = length(vec2(length(arch)-0.178,p.z))-0.069;
        eye = min(eye,max(crown,abs(p.x)-0.038));
        vec2 coil = vec2(abs(p.x)-0.215,p.y-1.396);
        eye = min(eye,length(vec2(length(coil)-0.043,p.z+0.059))-0.021);
        eye = min(eye,length(vec3(coil,p.z+0.048))-0.033);
        float cuff = length(vec3(abs(p.x)-0.198,p.y-1.333,p.z))-0.094;
        d = min(d,min(eye,cuff));
    }
    d = min(d,length(vec2(max(0.0,r-1.001),p.y-0.042))-0.029);
    return d;
}

vec3 castNormal(vec3 p) {
    vec2 b = vec2(0.001,-0.001);
    return normalize(b.xyy*casting(p+b.xyy)+b.yyx*casting(p+b.yyx)+b.yxy*casting(p+b.yxy)+b.xxx*casting(p+b.xxx));
}

vec2 bellRay(vec3 ro, vec3 rd, float farD) {
    float best = farD;
    float which = -1.0;
    for (int k = 0; k < 5; k++) {
        vec4 b = bell(k);
        vec3 q = (ro-b.xyz)/b.w;
        vec3 v = q-vec3(0.0,0.55,0.0);
        float nearD = -dot(v,rd);
        float h = nearD*nearD+1.68-dot(v,v);
        if (h <= 0.0 || nearD < -1.3 || (nearD-sqrt(h))*b.w > best) { continue; }
        q = vec3(turn(q.xy,-lean(k)),q.z);
        vec3 dir = vec3(turn(rd.xy,-lean(k)),rd.z);
        float a = max(0.0,nearD-sqrt(h));
        float e = min(nearD+sqrt(h),best/b.w);
        for (int i = 0; i < 53; i++) {
            if (a > e) { break; }
            vec3 pos = q+a*dir;
            float d = casting(pos);
            if (d < 0.00048) {
                best = a*b.w;
                which = float(k);
                break;
            }
            a += d*0.875;
        }
    }
    return vec2(best,which);
}

float ridge(float d, float w) { return exp(-sq(d/w)); }

// Periodic chisel relief. UV.x is azimuth in turns, with the seam behind
// the bell. Alternate scalloped rosette nest between the ribs.
float emboss(vec2 uv) {
    float a = uv.x;
    float y = uv.y;
    float g = 0.0;
    if (y < 0.476) {
        float x = 2.0*abs(fract(a*19.0)-0.5);
        float s = (y-0.071)/0.362;
        float edge = pow(max(0.0,1.0-sq(s)),0.60)*(1.0-0.191*cos(6.71*s));
        float d = x-edge*0.89;
        float furrow = ridge(d+0.326,0.016);
        float behind = ridge(x-0.993,0.023)*ridge(s-0.668,0.282);
        g = 0.009*furrow+0.008*behind+0.028*sat(-d)*(1.0+0.2*cos(28.0*x));
        g += 0.009*ridge(d,0.046)+0.0045*ridge(d+0.145,0.022);
        g *= smoothstep(0.0,0.08,s)*(1.0-smoothstep(0.95,1.0,s));
        g += 0.005*ridge(y-0.094,0.006);
        g += 0.008*ridge(y-0.445,0.009);
    }
    if ((y > 0.45 && y < 0.68) || (y > 1.015 && y < 1.19)) {
        vec2 point = vec2(fract(a*14.0)-0.5,(y-0.56)*3.42);
        if (y > 1.0) { point = vec2(fract(a*18.0)-0.5,(y-1.105)*5.0); }
        float z = abs(point.y);
        float u = abs(point.x);
        g += 0.007*ridge(z-0.253,0.019)+0.004*ridge(z-0.341,0.012);
        float rad = length(point);
        float rosette = cos(8.0*atan(point.y,point.x));
        g += 0.0065*ridge(rad-0.138-0.043*rosette,0.02)+0.009*ridge(rad,0.058);
        vec2 scroll = vec2(u-0.361,z-0.099);
        float path = fract(7.5*length(scroll)+atan(scroll.y,scroll.x)*0.159155);
        g += 0.004*ridge(path-0.5,0.124)*smoothstep(0.19,0.26,u)*(1.0-smoothstep(0.115,0.156,length(scroll)));
    }
    if (y > 0.68 && y < 1.01) {
        vec2 p = vec2((fract(a*6.0+0.185)-0.5)*0.843,y-0.864);
        vec2 bead = clamp(floor(p*10.5+vec2(0.5)),vec2(-1.0),vec2(1.0))/10.5;
        float gap = length(p-bead);
        g += 0.034*sqrt(sat(1.0-sq(gap/0.036)))+0.004*ridge(gap-0.038,0.003);
    }
    if (y > 1.17) {
        g += 0.006*ridge(y-1.201,0.008)+0.008*ridge(y-1.264,0.009);
        float cable = cos(150.79645*a+28.0*y);
        g += (0.004+0.003*cable)*smoothstep(1.292,1.314,y);
    }
    return g;
}

vec3 bronze(vec3 point, vec3 ray, float dist, int j) {
    vec4 b = bell(j);
    vec3 q = (point-b.xyz)/b.w;
    vec3 p = vec3(turn(q.xy,-lean(j)),q.z);
    vec3 n = castNormal(p);
    float a = atan(p.x,-p.z)*0.159154943;
    vec2 uv = vec2(a,p.y);
    vec3 v = vec3(turn(ray.xy,-lean(j)),ray.z);
    if (p.y > 0.104 && p.y < 1.16 && dist < 24.0) {
        // Intersect recessed relief in a local tangent frame. Fade to
        // normal detail at grazing angles where the profile takes over.
        float stop = -dot(n,v);
        float limit = smoothstep(0.16,0.47,stop)/max(0.25,stop);
        vec2 driftUV = vec2(dot(v.xz,vec2(-p.z,p.x))/(6.2831853*max(0.08,dot(p.xz,p.xz))),v.y);
        driftUV *= -limit;
        float top = 0.036;
        for (int k = 0; k < 7; k++) {
            float delta = top-emboss(uv+driftUV*top);
            top -= 0.52*clamp(delta,-0.004,0.011);
        }
        uv += driftUV*top;
    }
    float r = length(p.xz);
    float e = clamp(0.00079*dist/b.w,0.00183,0.0112);
    vec2 da = vec2(e/(6.28318*max(r,0.18)),0.0);
    vec2 dh = vec2(0.0,e);
    float g = emboss(uv);
    vec2 grad = vec2(emboss(uv+da)-emboss(uv-da),emboss(uv+dh)-emboss(uv-dh))/(2.0*e);
    vec3 tangent = normalize(vec3(-p.z,0.0,p.x)+vec3(0.0001,0.0,0.0001));
    vec2 metal = vec2(uv.x*5.7+float(j)*7.2,uv.y);
    float stain = fbm(metal*7.0);
    float pit = fbm(metal*52.0+vec2(stain*3.91));
    float grain = noise2(metal*vec2(407.0,183.0));
    float oxide = smoothstep(0.767-0.342*patina,0.798-0.342*patina,stain*0.83+pit*0.3+grain*0.076-0.125-g*7.0);
    float wear = sat((pit-0.28)*1.7+0.42*grain+g*29.0);
    float chip = smoothstep(0.64,0.83,pit)*0.66;
    float rim = sat(length(grad)*1.16)*(1.0-0.42*smoothstep(13.0,24.0,dist));
    vec2 scar = vec2(grain-0.5,pit-0.5);
    grad += scar*(0.147+chip*0.3);
    vec3 cut = tangent*grad.x+vec3(0.0,grad.y,0.0);
    n = normalize(n-(0.923-0.38*smoothstep(11.5,26.0,dist))*(cut-n*dot(n,cut)));
    n = vec3(turn(n.xy,lean(j)),n.z);
    vec3 refl = reflect(ray,n);
    vec3 sun = sunway();
    float diff = max(0.0,dot(n,sun));
    float fres = 1.0-sat(dot(-ray,n));
    float fleck = pow(sat(dot(refl,sun)),52.0);
    float glint = pow(sat(dot(refl,sun)),618.0);
    float warmth = sat(0.35+0.65*n.y);
    vec3 umber = mix(vec3(0.021,0.016,0.014),vec3(0.112,0.083,0.052),wear*wear);
    vec3 alloy = mix(umber,vec3(0.073,0.215,0.152)*(0.4+1.5*pit),oxide);
    float gild = (0.21+wear*0.68+rim*0.37)*(1.0-0.93*oxide);
    vec3 col = alloy*(vec3(0.32,0.39,0.54)+warmth*vec3(0.33,0.32,0.247)+vec3(2.2,1.03,0.21)*diff);
    col += vec3(1.11,0.532,0.155)*(0.226*rim*warmth+3.64*fleck+7.6*glint+1.27*diff*diff)*gild;
    col += vec3(0.1,0.075,0.052)*sat(refl.y)*(0.125+0.72*gild);
    col += vec3(0.47,0.258,0.143)*pow(fres,3.0)*(0.58+1.55*diff);
    col *= 0.76+0.25*grain+0.15*wear;
    col *= mix(0.54,1.0,smoothstep(-0.01,0.20,point.y));
    float fog = (0.58+mist)*(0.000399*dist*dist)*(0.549+1.44*exp(-1.65*max(0.0,point.y)));
    vec3 haze = vec3(0.78,0.403,0.314)+vec3(0.74,0.25,0.082)*exp(-length(ray-sun)*6.7);
    return mix(haze,col,exp(-fog));
}

vec3 lakeNormal(vec3 p, float t) {
    vec2 flow = p.xz*vec2(0.964,2.53);
    vec2 adv = vec2(0.624*cos(t),0.96*sin(t));
    float chop = fbm(flow*1.49+adv);
    float run = fbm(flow*3.42-adv+vec2(0.38*chop));
    vec2 tilt = vec2((chop-0.48)*0.592,run-0.50);
    for (int j = 0; j < 3; j++) {
        vec4 b = bell(j);
        vec2 outward = p.xz-b.xz;
        float x = length(outward)-b.w;
        float pulse = 0.59+0.41*cos(t*2.0-float(j)*3.0-x*2.3);
        tilt += normalize(outward)*cos(19.0*x-6.0*t+chop)*pulse*exp(-abs(x)*1.24)*(0.09+rings*0.46);
    }
    float catspaw = noise2(12.0*flow+adv*2.04);
    tilt += vec2(catspaw-0.5,noise2(20.0*flow-adv)-0.5)*0.135/(1.0+sq(p.z*0.17));
    tilt *= (0.032+0.134*ripples)/(1.0+max(0.0,p.z)*0.011);
    return normalize(vec3(tilt.x,1.0,tilt.y));
}

// The inside and outside faces of the weathered bow converge on one stem.
vec4 prow(vec3 ro, vec3 ray, float t) {
    vec2 plan = turn(ray.xz,-0.105+0.042*sin(t));
    vec3 rd = vec3(plan.x,ray.y+0.018*sin(2.0*t),plan.y);
    float z = 2.14;
    float roof = -0.39+0.018*cos(3.0*t);
    float deck = (roof-0.105)/rd.y;
    float lip = roof/rd.y;
    if (rd.y > -0.041 || lip*rd.z > z) { return vec4(0.0); }
    float side = sign(rd.x);
    float slope = abs(rd.x)+0.266*rd.z;
    float inner = (0.266*z-0.081)/max(0.01,slope);
    if (slope*lip > 0.266*z) { return vec4(0.0); }
    float hit = max(lip,min(inner,deck));
    vec3 p = rd*hit;
    float rim = smoothstep(-0.003,0.006,0.081+lip*slope-0.266*z);
    float wall = smoothstep(0.0,0.008,deck-inner);
    float s = mix(p.x,p.y*0.81+side*1.2,wall);
    s = mix(s,slope*lip*1.251,rim);
    vec2 grain = vec2(s,p.z);
    float burl = fbm(grain*vec2(32.0,2.74));
    float knots = fbm(grain*vec2(119.0,14.0)+vec2(burl*1.91));
    float stain = smoothstep(0.22,0.75,knots)*0.47+0.40*burl;
    float board = floor(s*10.3+0.53);
    float bead = length(vec2(fract(s*10.3+0.53)-0.52,fract(p.z*3.5)*3.0-1.5));
    stain += hashCell(vec2(board,5.0))*0.24;
    float joint = ridge(fract(s*10.3+0.53)-0.5,0.029);
    float wet = smoothstep(0.54,0.76,knots)*0.46+0.066*rim;
    vec3 teak = mix(vec3(0.037,0.015,0.008),vec3(0.312,0.117,0.061),stain*stain);
    teak *= 0.906+0.421*rim-0.63*wall-0.45*joint;
    teak += vec3(0.294,0.181,0.145)*wet*(0.7+side*0.27);
    teak += vec3(1.963,0.645,0.167)*(1.0-side)*rim*wet;
    float nail = 1.0-smoothstep(0.039,0.064,bead);
    teak = mix(teak,vec3(0.117,0.081,0.055)*knots,nail);
    teak += vec3(0.186,0.094,0.037)*ridge(bead-0.031,0.014);
    teak *= mix(0.68,1.06,smoothstep(0.0,0.08,abs(slope*hit-0.266*z+0.081)));
    return vec4(teak,hit);
}

// Shallow radial bowls and curled rims float just above the water. Find
// the bent leaf height along the eye ray before shading the veins.
vec4 lilies(vec3 ro, vec3 rd, vec3 water, float t) {
    if (water.z > 12.5 || rd.y > -0.031) { return vec4(0.0); }
    vec2 grid = (ro.xz+rd.xz*((0.014-ro.y)/rd.y))*1.76;
    vec4 best = vec4(0.0,0.0,0.0,1e3);
    float shade = 0.0;
    vec2 start = floor(grid)-vec2(1.0);
    for (int j = 0; j < 9; j++) {
        vec2 tile = start+vec2(float(j%3),float(j/3));
        float id = hashCell(tile);
        vec2 center = (tile+vec2(0.25+0.54*id,0.25+0.50*hashCell(tile+vec2(3.0))))/1.76;
        if (abs(center.x) < 1.13+0.38*center.y+0.25*sin(center.y*1.51)-0.605*sign(center.x) || center.y > 6.16 || id < 0.13) { continue; }
        float a = id*148.1;
        center += 0.057*vec2(cos(t+a),sin(2.0*t+a));
        float rad = (0.166+0.156*hashCell(tile+vec2(0.0,24.0)))*(0.63+0.59*petals);
        vec2 q = (water.xz-center)/rad;
        float y0 = 0.014+0.009*sin(2.0*t+a);
        float pivot = (y0-ro.y)/rd.y;
        vec2 pivotPt = (ro.xz+rd.xz*pivot-center)/rad;
        float len = length(pivotPt);
        shade = max(shade,1.0-smoothstep(0.872,1.23,len));
        if (len < 1.45) {
            float angle = atan(pivotPt.y,pivotPt.x)+a;
            float h = 0.019*sq(len)*(0.67+0.42*cos(angle*5.0)+0.22*sin(angle*14.0));
            float z = pivot+h/rd.y;
            q = (ro.xz+rd.xz*z-center)/rad;
            float l = length(q);
            float az = atan(q.y,q.x)+a;
            float notch = 1.0-0.965*smoothstep(0.981,0.996,cos(az));
            float lip = notch+0.036*cos(14.0*az)+0.014*sin(37.0*az);
            if (l < lip && z < best.a) {
                float capillary = ridge(sin(12.0*az+0.29*sin(35.0*l)),0.143);
                float wax = fbm(q*8.77+vec2(a));
                float drop = noise2(q*46.0);
                float dew = smoothstep(0.841,0.97,drop);
                float rim = smoothstep(lip-0.033,lip,l);
                float glow = sat(0.43+0.21*cos(az*5.0)+0.41*wax-0.36*l+0.14*capillary);
                vec3 leaf = mix(vec3(0.033,0.052,0.011),vec3(0.418,0.457,0.083),glow*(0.51+id*0.96));
                leaf += vec3(0.286,0.142,0.039)*(rim+0.28*capillary);
                leaf += vec3(0.97,0.665,0.38)*dew*(0.43+glow);
                best = vec4(leaf,z);
            }
        }
    }
    // A blossom above the surface can project several cells away
    // from the ray's intersection with the water at grazing incidence.
    vec2 first = (ro.xz+rd.xz*((0.021-ro.y)/rd.y))*1.76;
    vec2 last = (ro.xz+rd.xz*((0.19-ro.y)/rd.y))*1.76;
    start = floor(min(first,last)-vec2(0.26));
    vec2 endCell = floor(max(first,last)+vec2(0.26));
    int columns = int(endCell.x-start.x)+1;
    int cells = columns*(int(endCell.y-start.y)+1);
    for (int j = 0; j < 121; j++) {
        if (j >= cells) { break; }
        vec2 tile = start+vec2(float(j%columns),float(j/columns));
        float id = hashCell(tile);
        vec2 center = (tile+vec2(0.25+0.54*id,0.25+0.50*hashCell(tile+vec2(3.0))))/1.76;
        if (abs(center.x) < 1.13+0.38*center.y+0.25*sin(center.y*1.51)-0.605*sign(center.x) || center.y > 6.16 || id < 0.795) { continue; }
        float a = id*148.1;
        center += 0.057*vec2(cos(t+a),sin(2.0*t+a));
        float y0 = 0.014+0.009*sin(2.0*t+a);
        vec3 bloom = vec3(center.x,y0+0.043,center.y);
        vec3 to = bloom-ro;
        float testD = dot(to,rd);
        if (length(to-testD*rd) > 0.169) { continue; }
        for (int k = 0; k < 16; k++) {
            float turnA = float(k)*2.4+a;
            float incline = 0.48+float(k)*0.052+0.094*cos(2.0*t+a);
            vec3 side = vec3(cos(turnA),0.0,sin(turnA));
            vec3 axis = side*cos(incline)+vec3(0.0,sin(incline),0.0);
            vec3 across = vec3(side.z,0.0,-side.x);
            vec3 norm = cross(axis,across);
            vec3 base = to+0.048*axis;
            vec3 w = vec3(dot(base,across),dot(base,norm),dot(base,axis))/vec3(0.026,0.009,0.068);
            vec3 v = vec3(dot(rd,across),dot(rd,norm),dot(rd,axis))/vec3(0.026,0.009,0.068);
            float b = dot(w,v)/dot(v,v);
            vec3 c = w-b*v;
            float hh = 1.0-dot(c,c);
            if (hh > 0.0) {
                float d = b-sqrt(hh/dot(v,v));
                if (d < best.a) {
                    float core = smoothstep(-0.6,0.68,d*v.z-w.z);
                    vec3 petal = mix(vec3(0.68,0.196,0.038),vec3(2.61,1.85,1.32),core);
                    best = vec4(petal*(0.465+0.42*hh),d);
                }
            }
        }
    }
    if (best.a < 990.0) { return best; }
    return vec4(shade,0.0,0.0,0.0);
}

vec4 draw(vec2 uv) {
    float t = clockPhase();
    vec3 ro = camera();
    vec3 rd = viewRay(uv);
    vec4 boat = prow(ro,rd,t);
    if (boat.a > 0.0) { return boat; }
    float dist = 184.0;
    if (rd.y < -0.001) { dist = min(dist,-ro.y/rd.y); }
    vec2 object = bellRay(ro,rd,dist);
    vec3 p = ro+rd*dist;
    vec4 leaf = lilies(ro,rd,p,t);
    if (leaf.a > 0.0 && leaf.a < object.x) { return leaf; }
    if (object.y >= 0.0) { return vec4(bronze(ro+rd*object.x,rd,object.x,int(object.y)),object.x); }
    if (dist >= 184.0) { return vec4(hills(ro,rd,t),dist); }
    vec3 n = lakeNormal(p,t);
    vec3 bounce = reflect(rd,n);
    bounce.y = max(0.001,bounce.y);
    vec2 mirrored = bellRay(p,bounce,185.0);
    vec3 color = vec3(0.0);
    if (mirrored.y >= 0.0) {
        color = bronze(p+bounce*mirrored.x,bounce,dist+mirrored.x,int(mirrored.y));
    } else {
        color = hills(p,bounce,t);
    }
    float fres = 0.294+0.703*pow(1.0-sat(dot(-rd,n)),2.55);
    vec3 tide = vec3(0.011,0.062,0.046)*(0.76+0.45*noise2(p.xz));
    color = mix(tide,color,fres);
    color += vec3(1.44,0.627,0.079)*pow(sat(dot(sunway(),bounce)),789.0);
    // Detached petal boats with small menisci, carried by the breeze.
    vec2 flotsam = p.xz*vec2(1.66,1.73)+vec2(0.32*cos(t),0.44*sin(t));
    vec2 tile = floor(flotsam);
    float seed = hashCell(tile);
    if (seed > 0.695 && dist < 12.0) {
        vec2 pos = fract(flotsam)-vec2(0.35,0.46);
        pos = turn(pos,seed*57.36+0.42*sin(2.0*t+seed));
        float fold = length(vec2(pos.x,pos.y*1.65+0.016*cos(pos.x*34.0)));
        float edge = 1.0-smoothstep(0.043,0.064,fold);
        vec3 blush = mix(vec3(1.85,0.574,0.394),vec3(2.12,1.77,1.14),sat(pos.x*9.0+0.5));
        color = mix(color,blush,edge*(1.0-smoothstep(6.0,12.0,dist))*petals);
    }
    return vec4(color*(1.0-0.66*leaf.x),dist);
}

void main() { fragColor = draw(v_texCoord); }

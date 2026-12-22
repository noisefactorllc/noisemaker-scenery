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
uniform float wind;
uniform float spray;
uniform float daylight;
uniform float caustics;
uniform float breakers;
uniform float cloudsHigh;
uniform float focus;
uniform highp sampler2D depthTex;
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

float tau() { return fract(time)*6.28318530718; }
float bell(float x) { return exp(-x*x); }

vec3 camera() {
    float t = tau();
    return vec3(1.917*(travel-0.5),0.711+0.517*altitude+0.117*sin(4.0*t),1.717*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = tau();
    float tall = 1.0-smoothstep(0.61,1.4,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.11);
    p = turn(p,0.021*sin(3.0*t)+0.015*sin(t));
    vec2 yz = turn(vec2(p.y,0.917-0.341*tall),0.009+0.013*sin(t)+0.009*sin(5.0*t)-0.142*tall);
    vec2 xz = turn(vec2(p.x,yz.y),0.111*(travel-0.5)+0.039*sin(t)-0.251*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float polarity(float x) { return 2.0*step(0.0,x)-1.0; }

vec3 reciprocal(vec3 ray) {
    vec3 direction = 2.0*step(vec3(0.0),ray)-vec3(1.0);
    return direction/max(abs(ray),vec3(0.0000001));
}

vec4 vessel(int i, float t) {
    float f = float(i);
    float a = hashCell(vec2(3.0,f));
    float b = hashCell(vec2(7.0,f));
    float z = 39.7+10.71*(f-2.0)+16.0*a;
    float x = z*(0.537+0.081*(f-2.0))+5.1*sin(t*2.0+f);
    float yaw = 0.33+0.151*b;
    if (i == 0) {
        x = 1.691+0.337*sin(t)+0.314*sin(2.0*t);
        z = 8.031+0.311*sin(2.0*t)+0.261*cos(t);
        yaw = -0.233+0.053*sin(t+0.21);
    }
    if (i == 1) {
        x = -12.117+0.531*sin(t+0.39);
        z = 19.73+1.87*sin(t*2.0+1.7);
        yaw = -0.171+0.231*cos(t);
    }
    return vec4(x,0.039*sin(4.0*t+f)+0.021*cos(7.0*t+3.0*f),z,yaw);
}
vec3 boatRay(vec3 p, vec4 boat, float a) {
    vec2 q = turn(p.xz,-boat.w);
    return vec3(turn(vec2(q.x,p.y),a),q.y);
}

// The luff and leech meet at a swept tip. The concave foot tightens in a gust.
vec2 edges(float v) {
    float curl = sq(sq(v));
    return vec2(-2.717+4.717*v+0.973*curl,1.179+0.181*v+0.297*v*v+1.316*curl);
}
float tension(float u, float v) {
    return 0.443+0.874*(1.0-v)*u*(1.0-u);
}
float panel(float u, float v, float t) {
    float s = sin(3.14159265*u)*(1.0-v);
    return -s*(0.351+0.217*wind+0.057*sin(t*4.0+v*7.419))-0.19*v;
}
vec4 cloth(vec3 o, vec3 d, vec4 h, int i, float t, bool mirror) {
    if (d.z < 0.051) { return h; }
    float dist = -o.z / d.z;
    vec2 p = o.xy + d.xy * dist;
    if (p.y < -0.187 || p.y > 5.13 || abs(p.x) > 3.74 || dist > h.a + 1.84 || dist < 0.0) { return h; }
    float v = sat((p.y - 0.51) * 0.26041667);
    float u = 0.5;
    for (int k = 0; k < 5; k++) {
        vec2 ab = edges(v);
        u = sat((p.x - ab.x) / max(0.001, ab.y - ab.x));
        dist = (panel(u, v, t) - o.z) / d.z;
        p = o.xy + d.xy * dist;
        v = sat((p.y - tension(u, v)) * 0.26041667);
    }
    vec2 edge = edges(v);
    float y = p.y - tension(u, v) - 3.84 * v;
    float margin = min(p.x - edge.x, edge.y - p.x);
    float trim = min(margin, 3.84 * v);
    if (y > 0.012 || y < -0.012 || margin < -0.013 || dist < 0.01 || dist >= h.a) { return h; }

    float a = v + 0.028 * sin(v * 6.283185 + 0.78 * u);
    float band = abs(a - 0.275);

    // Rich sunlit vermilion-tangerine hero sail, warm saffron-gold left canoe sail
    vec3 base = vec3(4.31, 0.211, 0.007);
    if (i == 1) { base = vec3(3.18, 1.32, 0.065); }
    if (i > 1) {
        base = mix(vec3(2.25, 0.14, 0.025), vec3(2.85, 1.18, 0.12), hashCell(vec2(float(i), 9.0)));
    }
    vec3 creamStripe = vec3(3.893, 3.011, 1.947);
    if ((u > 0.885 || abs(v - 0.845) < 0.032 || v > 0.942) && i != 1) {
        base = creamStripe;
    }

    if (mirror) {
        float folded = 0.77+0.17*sin(28.11*u+v*5.31)+0.11*cos(v*21.11);
        float tapa = 1.0-smoothstep(0.081,0.113,band);
        base = mix(base,vec3(0.827,0.293,0.074),tapa*(1.0-smoothstep(0.83,0.93,u)));
        return vec4(base*folded,dist);
    }
    float seam = abs(fract(12.0 * u) - 0.5);
    float batten = abs(fract(6.0 * v + 0.5) - 0.5);
    float weave = noise2(vec2(480.0 * u, 340.0 * v));
    // Diagonal billow creases radiating from clew and tack
    float crease = 0.5 + 0.5 * sin(24.0 * (u * 0.65 - v * 0.85) + 2.4 * noise2(vec2(u * 11.0, v * 9.0)));
    float fold = noise2(vec2(u * 42.0 + v * 1.1, 6.2 * v));

    float translucency = 0.62 + 0.42 * sin(u * 3.14159) + 0.24 * fold + 0.16 * crease;
    translucency *= 0.84 + 0.24 * smoothstep(0.0, 0.43, seam);
    translucency *= 0.64 + 0.36 * (1.0 - smoothstep(0.435, 0.496, seam));

    float hem = bell((u-0.881)*137.0)+bell((v-0.812)*187.0);
    float seamLight = bell((seam-0.421)*53.1)+0.717*bell((seam-0.451)*87.3);
    float foldDark = cos(4.0*t+v*11.7+u*5.311);
    translucency *= 0.791+0.179*foldDark+0.313*seamLight+0.213*sin(u*75.39+0.619*fold);
    vec3 paint = base*(1.0-0.671*hem);
    if (band < 0.112 && u < 0.885) {
        // Intricate Polynesian bark-cloth (tapa) rosette & chevron geometric motif
        vec2 tile = vec2(6.331*u-1.917*(a-0.275),(a-0.275)*6.13);
        if (band > 0.082) { tile *= 2.0; }
        vec2 q = abs(fract(tile + vec2(0.0, 0.5)) - vec2(0.5));
        float diamond = abs(q.x + q.y - 0.50);
        float rosette = abs(length(vec2(min(q.x, q.y) * 2.55, max(q.x, q.y) - 0.24)) - 0.152);
        float chevron = abs(abs(q.x - q.y) - 0.163);
        float theta = atan(q.y,q.x+0.000001);
        float ray = 0.5+0.5*cos(8.0*theta);
        float flower = abs(length(q)-0.081-0.291*ray);
        if (band<0.082) { chevron = min(flower,abs(q.x-q.y)*1.379); }
        float leaf = abs(q.x*q.x+q.y*q.y-0.071);
        float motif = 1.0 - smoothstep(0.011, 0.041, min(diamond, min(rosette, chevron)));
        motif = max(motif,(1.0-smoothstep(0.013,0.027,leaf))*sat(1.7-12.0*abs(q.x-q.y)));
        if (band > 0.103 || abs(band - 0.082) < 0.0065) { motif = 1.0; }
        vec3 darkBark = vec3(0.183, 0.047, 0.011);
        vec3 warmTapa = vec3(2.45, 1.56, 0.64);
        paint = mix(darkBark, warmTapa, motif);
    }

    float shirr = noise2(vec2(215.0 * u, 6.5 * v + fold * 0.55));
    paint *= translucency * (0.72 + 0.38 * shirr + 0.14 * weave);
    // Warm sunlit subsurface orange glow near billowing center-lower belly
    paint += vec3(1.18, 0.351, 0.041) * sq(1.0 - u) * sat(1.65 - 1.85 * v) * daylight;
    paint *= 1.0 - 0.38 * bell(20.0 * (batten - 0.012));

    if (batten < 0.022 || trim < 0.026) {
        float m = min(trim * 32.0, batten * 34.0);
        paint = vec3(0.24, 0.078, 0.022) * (0.45 + 0.65 * weave) + vec3(1.15, 0.74, 0.36) * bell(4.2 * (m - 0.31));
        if (seam > 0.38) { paint = mix(paint, creamStripe, 0.52); }
    }
    return vec4(paint, dist);
}

vec3 timber(vec3 p, vec3 n, vec3 ray) {
    float seam = p.y+0.11*p.z-0.017*p.x*p.x;
    float grain = noise2(vec2(3.71*p.x,331.73*seam));
    float rib = noise2(vec2(11.31*p.x,97.11*seam+0.61*grain));
    vec3 v = normalize(n+vec3(0.037*(grain-0.5),0.071*(rib-0.5),0.01));
    vec3 r = reflect(ray,v);
    float sky = smoothstep(-0.19,0.71,r.y);
    float fres = 0.037+0.791*pow(sat(1.0+dot(v,ray)),4.0);
    float sun = pow(sat(dot(r,normalize(vec3(0.791,0.511,0.317)))),83.31);
    float top = sat(dot(v,vec3(0.71,0.63,-0.286)));
    vec3 varnish = vec3(0.071,0.023,0.009)*(0.17+0.63*sq(grain)+0.591*sq(rib));
    vec3 glint = mix(vec3(0.019,0.147,0.173),vec3(0.617,1.071,1.511),sky);
    return varnish*(0.137+top)+glint*(fres+0.027*grain)+vec3(8.71,6.11,3.171)*sun;
}
vec4 hull(vec3 eye, vec3 d, vec4 h, int i) {
    vec3 o = eye;
    vec3 scale = vec3(3.891,0.327,0.461);
    if (i == 1) {
        o += vec3(1.319,0.071,2.107);
        scale = vec3(1.89,0.211,0.181);
    }
    vec3 inv = reciprocal(d);
    vec3 ta = (-scale*vec3(1.0,2.46,1.0)-o)*inv;
    vec3 tb = (scale*vec3(1.0,2.46,1.0)-o)*inv;
    vec3 front = min(ta,tb);
    vec3 back = max(ta,tb);
    float z = max(0.001,max(front.x,max(front.y,front.z)));
    float end = min(h.a,min(back.x,min(back.y,back.z)));
    for (int k = 0; k < 18; k++) {
        if (z > end) { break; }
        vec3 p = o+z*d;
        float f = clamp(p.x/scale.x,-1.0,1.0);
        float up = 0.377*f*f+0.967*sq(f*f);
        float y = p.y/scale.y-up;
        float taper = 1.0-0.903*sq(f);
        vec2 q = vec2(y,p.z/scale.z/taper);
        float r = length(q);
        float tip = 1.0-smoothstep(0.803,1.0,abs(f));
        float gap = max(r-1.0,max(y-0.85,0.81-y-1.93*tip));
        if (gap < 0.012) {
            float du = (0.754+3.868*f*f)*f;
            float dx = (-q.x*du+1.806*f*sq(q.y)/taper)/scale.x;
            vec3 n = normalize(vec3(dx,q.x/scale.y,q.y/(taper*scale.z)));
            if (y > 0.831) { n = normalize(vec3(-0.29*f,1.0,0.0)); }
            vec3 c = timber(p,n,d);
            float rail = bell((y-0.661)*17.3)+0.591*bell((y-0.79)*43.71);
            float carve = bell((y-0.417-0.031*cos(51.17*p.x))*41.71);
            float gild = 0.37+0.611*noise2(vec2(p.x*10.73,y*47.9));
            c += vec3(0.791,0.281,0.053)*gild*(rail+0.31*carve);
            c += vec3(1.131,0.391,0.071)*smoothstep(0.71,0.85,y)*(0.11+1.39*sat(n.y));
            if (y > 0.819) { c = mix(c,vec3(0.051,0.023,0.011),1.0-smoothstep(0.267,0.419,abs(q.y))); }
            return vec4(c,z);
        }
        z += max(0.003,0.631*gap*min(scale.y,taper*scale.z));
    }
    return h;
}

vec4 spar(vec3 o, vec3 d, vec4 h, vec3 a, vec3 b, float r) {
    vec3 axis = b-a;
    vec3 p = a-o;
    vec3 proj = axis-d*dot(d,axis);
    float u = sat(-dot(p,proj)/max(dot(proj,proj),0.00001));
    vec3 v = p+axis*u;
    float z = dot(v,d);
    vec3 delta = z*d-v;
    float gap = r*r-dot(delta,delta);
    if (gap < 0.0 || z > h.a+r) { return h; }
    float dist = z-sqrt(gap);
    if (dist >= h.a || dist <= 0.0) { return h; }
    vec3 n = normalize(dist*d-v);
    vec3 c = timber(o+dist*d,n,d)*1.71;
    if (r<0.009) { c = mix(c,vec3(0.891,0.511,0.231),0.51); }
    if (r>0.009 && r<0.041) { c += vec3(0.317,0.091,0.029)*(0.57+sat(n.y)); }
    if (r>0.041 && (u < 0.14 || u > 0.86)) { c = vec3(0.96,0.569,0.183)*(0.317+0.341*sin(u*199.7)+0.616*sat(n.y)); }
    if (r>0.049) {
        vec3 pt = o+dist*d;
        float light = sat(dot(n,vec3(0.611,0.717,-0.481)));
        float grain = noise2(vec2(131.1*(pt.x+pt.y),pt.z*7.33));
        float rim = pow(sat(dot(reflect(d,n),normalize(vec3(0.571,0.677,0.217)))),29.0);
        float tie = min(abs(pt.z+2.071),abs(pt.z+0.351));
        vec3 color = vec3(0.793,0.231,0.041)*(0.271+1.171*grain)*(0.211+1.271*light);
        if (tie<0.167) {
            float turnA = atan(n.y,n.x+0.00001);
            float wrap = 0.5+0.5*cos(pt.z*241.0+turnA);
            color = vec3(1.711,1.061,0.381)*(0.37+light)*(0.17+1.171*wrap);
            rim *= 0.271;
        }
        c = color+vec3(4.911,3.391,1.97)*rim;
    }
    return vec4(c,dist);
}

// Intersect only the nearby segments of each curved yard. These use
// the same edge and tension functions as the sail, including its billow.
vec4 yard(vec3 o, vec3 d, vec4 prior, float t) {
    vec4 hit = prior;
    if (d.z<0.051) { return hit; }
    float slope = d.y/d.z;
    float y = o.y-o.z*slope;
    float v = (y-0.443)/max(0.117,3.84+0.19*slope);
    if (v>1.031 || v< -0.147) { return hit; }
    float row = floor(clamp(v,0.0,0.999)*18.0);
    for (int j = 0; j<3; j++) {
        float a = clamp((row+float(j)-1.0)/18.0,0.0,1.0);
        float b = min(a+1.0/18.0,1.0);
        if (a>=b) { continue; }
        vec2 left = edges(a);
        vec2 right = edges(b);
        float da = -0.19*a-0.003;
        float db = -0.19*b-0.003;
        hit = spar(o,d,hit,vec3(left.x,0.443+3.84*a,da),vec3(right.x,0.443+3.84*b,db),0.019-0.013*a);
        hit = spar(o,d,hit,vec3(left.y,0.443+3.84*a,da),vec3(right.y,0.443+3.84*b,db),0.027-0.017*a);
    }
    if (y>0.291-abs(slope) && y<0.711+abs(slope)) {
        vec3 pt = vec3(-2.717,0.443,0.0);
        for (int j = 1; j<=11; j++) {
            float u = float(j)/11.0;
            vec3 b = vec3(-2.717+3.896*u,tension(u,0.0),panel(u,0.0,t));
            hit = spar(o,d,hit,pt,b,0.031);
            pt = b;
        }
    }
    return hit;
}
vec4 regatta(vec3 eye, vec3 ray, vec4 scene, float t, int count) {
    vec4 hit = scene;
    for (int i = 0; i < 9; i++) {
        if (i >= count) { break; }
        if (i>=2 && (ray.y>0.117 || ray.x<0.239)) { break; }
        vec4 boat = vessel(i,t);
        vec3 w = boat.xyz-eye;
        float mid = dot(w,ray);
        vec3 delta = w-mid*ray;
        if (mid > hit.a+5.81 || dot(delta,delta) > 32.1) { continue; }
        float rock = 0.026*sin(t*4.0+float(i)*2.311)+0.019*sin(2.0*t);
        vec3 o = boatRay(-w,boat,rock);
        vec3 d = boatRay(ray,boat,rock);
        vec4 obj = vec4(vec3(0.0),hit.a);
        obj = cloth(o,d,obj,i,t,count<9);
        obj = hull(o,d,obj,0);
        if (i < 2) {
            obj = hull(o,d,obj,1);
            float refT = -o.z/max(0.011,d.z);
            if (abs(o.y+refT*d.y)<0.711+2.317*abs(d.y)/max(0.11,d.z)) {
                for (int k = 0; k < 2; k++) {
                    float x = float(k)*2.031-1.83;
                    vec3 a = vec3(x,0.179,0.127);
                    for (int j = 1; j<=9; j++) {
                        float u = float(j)/9.0;
                        float arch = sin(3.14159265*u);
                        vec3 b = vec3(x-0.891*u+0.117*arch,0.179+0.253*arch-0.093*sq(sq(u)),0.127-2.235*u);
                        float radius = 0.057+0.021*smoothstep(0.83,0.96,u)+0.017*bell((u-0.217)*11.3);
                        obj = spar(o,d,obj,a,b,radius);
                        a = b;
                    }
                }
            }
            obj = yard(o,d,obj,t);
            obj = spar(o,d,obj,vec3(1.177,0.14,0.0),vec3(1.179,0.471,0.0),0.043);
            obj = spar(o,d,obj,vec3(-2.717,0.19,0.0),vec3(-2.717,0.461,0.0),0.034);
            obj = spar(o,d,obj,vec3(2.119,0.229,0.021),vec3(edges(0.571).y,2.635,-0.109),0.0073);
            obj = spar(o,d,obj,vec3(-3.591,0.579,0.0),vec3(2.973,4.283,-0.19),0.0061);
        }
        if (obj.a < hit.a) {
            hit = vec4(mix(obj.rgb,vec3(0.247,0.627,1.06),1.0-exp(-max(0.0,obj.a-11.1)*0.0064)),obj.a);
        }
    }
    return hit;
}

float seaDepth(vec2 uv) {
    ivec2 cell = ivec2(uv*vec2(textureSize(depthTex,0)));
    return texelFetch(depthTex,cell,0).x;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float z = seaDepth(uv);
    vec4 prior = vec4(0.0,0.0,0.0,z);
    if (z<3.011 || ray.x< -0.881) { return vec4(0.0); }
    vec4 h = regatta(eye,ray,prior,tau(),9);
    if (h.a>=z) { return vec4(0.0); }
    return h;
}

void main() { fragColor = draw(v_texCoord); }

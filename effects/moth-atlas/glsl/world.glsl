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
uniform float flight;
uniform float wingbeat;
uniform float silkTint;
uniform float lanterns;
uniform float mist;
uniform float ripples;
uniform float motes;
uniform float focus;
uniform highp sampler2D valleyTex;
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

float phase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float a = phase();
    return vec3(0.179*(travel-0.5)+0.041*sin(2.0*a),0.304+0.091*(altitude-0.5)+0.018*sin(a*3.0),0.413*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.33);
    p = turn(p,0.014*sin(t));
    vec2 yz = turn(vec2(p.y,1.011),-0.231+0.023*(altitude-0.5));
    vec2 xz = turn(vec2(p.x,yz.y),0.051*(travel-0.5)-0.017*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float fourth(float a) { return sq(sq(a)); }
float repeatAt(float v) { return abs(fract(v+0.5)-0.5); }
vec4 orb(vec3 eye, vec3 rd, vec3 p, vec3 rad) {
    vec3 o = (eye-p)/rad;
    vec3 r = rd/rad;
    float a = dot(r,r);
    float b = -dot(o,r)/a;
    vec3 u = o+b*r;
    float disc = 1.0-dot(u,u);
    if (b < 0.0 || disc <= 0.0) { return vec4(0.0,0.0,0.0,120.0); }
    float h = sqrt(disc/a);
    return vec4(normalize((u-r*h)/rad),b-h);
}
vec3 nearest(vec3 eye, vec3 rd, vec3 root, vec3 tip) {
    vec3 axis = tip-root;
    vec3 side = axis-rd*dot(rd,axis);
    float u = sat(dot(eye-root,side)/max(0.00000001,dot(side,side)));
    vec3 t = mix(root,tip,u)-eye;
    float d = dot(t,rd);
    return vec3(length(t-d*rd),u,d);
}

// Eye spots consist of an ink ring, a translucent crescent and a pearly inner window.
vec3 eyeSpot(vec3 base, vec2 delta, float fold) {
    float r = length(delta);
    if (r > 1.79) { return base; }
    vec3 c = base*(1.0-0.36*exp(-sq((r-0.99)*3.31)));
    vec3 rim = vec3(0.039,0.019,0.009);
    c = mix(c,rim,1.0-smoothstep(0.971,1.051,r));
    float eye = length(delta-vec2(-0.126,-0.047));
    float cut = length(delta-vec2(0.46,0.279));
    vec3 amber = mix(vec3(0.067,0.031,0.009),vec3(2.91,1.331,0.109),smoothstep(0.461,0.69,cut));
    amber *= 0.59+0.81*fold;
    c = mix(c,amber,1.0-smoothstep(0.793,0.861,eye));
    c = mix(c,vec3(1.81,1.79,1.016),1.0-smoothstep(0.476,0.621,length(delta+vec2(0.289,0.121))));
    c += vec3(1.361,1.161,0.71)*exp(-71.0*dot(delta-vec2(0.34,0.14),delta-vec2(0.34,0.14)));
    return c;
}
// Wing coordinates are continuous from the thorax to the scalloped edge.
vec3 silk(vec2 p, float w, float h, float margin, float upper, float key, float scatter, float side) {
    float r = length(p);
    float a = atan(p.y,p.x);
    float rad = noise2(p*613.0);
    float scale = noise2(vec2(491.0*a,83.0*r));
    float bend = a+0.243*p.x-0.149*p.y+0.041*sin(5.97*r+2.11*a);
    float vein = repeatAt(7.91*bend);
    float secondary = repeatAt(16.5*bend+0.043*sin(14.1*r));
    float rib = 1.0-smoothstep(0.003,0.019,vein*r);
    float veinlet = 1.0-smoothstep(0.006,0.041,secondary*r);
    float trim = min(upper,abs(margin));
    vec3 membrane = mix(vec3(0.151,0.299,0.051),vec3(0.391,0.813,0.441),silkTint);
    membrane *= 0.41+0.841*scatter+0.21*key;
    membrane *= 0.67+0.211*cos(48.1*bend)+0.39*rad+0.29*scale;
    membrane += vec3(0.21,0.173,0.047)*(0.5+0.5*cos(11.41*r+2.03*a))*scatter;
    membrane = mix(membrane,vec3(0.679,0.623,0.221),0.29*veinlet);
    float rootVein = abs(dot(p,normalize(vec2(0.213,-1.0)))-0.049*sin(p.x*6.761));
    if (w > 0.5) { rootVein = abs(dot(p,normalize(vec2(1.0,0.714)))-0.051*sin(h*8.13)); }
    membrane *= (1.0-rib*0.54)*(1.0-0.51*exp(-201.0*rootVein));
    membrane += vec3(0.421,0.38,0.196)*(1.0-smoothstep(0.0,0.008,abs(0.014-vein*r)));
    if (w < 0.5) {
        float hook = length((p-vec2(0.143,-0.034))*vec2(2.79,7.3));
        membrane *= 1.0-0.37*(1.0-smoothstep(0.017,0.079,abs(hook-0.831)));
        membrane = eyeSpot(membrane,(p-vec2(0.437,0.131))*vec2(21.9,14.31),scatter);
        membrane = mix(membrane,vec3(0.094,0.041,0.024),1.0-smoothstep(0.009,0.041,upper));
    } else {
        membrane = eyeSpot(membrane,(p-vec2(0.267,-0.44))*vec2(16.21,17.41),scatter);
        membrane += vec3(0.351,0.251,0.073)*exp(-sq(12.0*(h-0.93)));
    }
    float edge = exp(-241.0*max(0.0,trim));
    membrane *= 0.413+0.587*smoothstep(0.041,0.299,r);
    membrane += vec3(1.911,1.49,0.573)*edge*(0.63+0.49*rad);
    return membrane*(0.691+0.34*scatter+0.18*key+0.071*side);
}

// Solve a cambered membrane in the moving hinge frame. Each fore and hind wing
// has its own beat delay, twist, veins and eyespot.
vec4 wing(vec3 eye, vec3 rd, float side, float w, float t, vec4 bg) {
    float flutter = t*7.0+0.67*sin(t*3.0)-0.61*w+0.14*side;
    float swing = (0.18+0.673*wingbeat)*sin(flutter)-0.141+0.141*w;
    vec3 across = vec3(side*cos(swing),0.0,sin(swing));
    vec3 up = vec3(0.0,1.0,0.0);
    vec3 normal = vec3(-side*sin(swing),0.0,cos(swing));
    vec3 o = vec3(dot(eye,across),dot(eye,up),dot(eye,normal))-vec3(0.0,-0.009*w,0.036*w);
    vec3 r = vec3(dot(rd,across),dot(rd,up),dot(rd,normal));
    float k = -0.14+0.21*cos(flutter);
    float l = -0.071+0.23*w*cos(t*7.0);
    float a = k*r.x*r.x+l*r.y*r.y;
    float b = 2.0*(k*r.x*o.x+l*r.y*o.y)-r.z;
    float c = k*o.x*o.x+l*o.y*o.y-o.z;
    float disc = b*b-4.0*a*c;
    if (disc < 0.0000001) { return bg; }
    float stable = -0.5*(b+mix(-1.0,1.0,step(0.0,b))*sqrt(disc));
    vec4 hit = bg;
    for (int j = 0; j < 2; j++) {
        float d = c/stable;
        if (j == 1) {
            if (abs(a) < 0.000001) { continue; }
            d = stable/a;
        }
        if (d < 0.0 || d >= hit.a) { continue; }
        vec3 p = o+r*d;
        if (p.x < 0.0 || p.x > 1.0) { continue; }
        float u = p.x;
        float h = -p.y;
        float margin = 0.0;
        float upper = 0.0;
        if (w < 0.5) {
            float tip = sqrt(max(0.0,1.0-fourth(u)));
            float lead = 0.038+0.291*(1.0-exp(-6.1*u))+0.131*sin(3.471*u);
            float mid = lead-0.229;
            float top = mid+0.229*tip;
            float bottom = mid-(0.249+0.246*sq(sin(2.431*u+0.117)))*tip;
            bottom += 0.0081*sin(67.0*u)*smoothstep(0.43,0.81,u);
            upper = top-p.y;
            margin = min(p.y-bottom,upper);
        } else {
            if (h < 0.0 || h > 1.19) { continue; }
            float tail = smoothstep(0.59,0.919,h);
            float center = 0.239+0.071*sin(h*6.17)+0.043*tail*sin(h*16.41);
            float halfSpan = (0.091+0.236*sin(3.89*h+0.31))*(1.0-tail);
            halfSpan = max(0.0,halfSpan)+tail*(0.019+0.007*sin(29.0*h))*smoothstep(0.0,0.079,1.19-h);
            halfSpan += 0.013*sin(41.0*h+1.411)*(1.0-tail);
            margin = halfSpan-abs(u-center);
            upper = h;
        }
        if (margin < 0.0 || upper < 0.0) { continue; }
        vec3 n = normalize(normal-2.0*k*u*across-2.0*l*p.y*up);
        float key = sat(0.27+0.79*dot(n,normalize(vec3(0.41,0.77,0.39))));
        float scatter = sat(0.258+0.741*dot(n,normalize(vec3(-0.721,0.41,0.871))));
        vec3 cWing = silk(p.xy,w,h,margin,upper,key,scatter,side);
        float alpha = 0.871+0.051*sq(1.0-abs(dot(n,rd)))+0.067*key;
        hit = vec4(mix(bg.rgb,cWing,alpha),d);
    }
    return hit;
}

vec4 down(vec3 eye, vec3 rd, vec4 bg, float t) {
    vec4 hit = bg;
    for (int j = 0; j < 5; j++) {
        vec3 root = vec3(0.0,-0.319,-0.034);
        vec3 size = vec3(0.063,0.303,0.061);
        if (j == 1) { root = vec3(0.0,-0.079,-0.047); size = vec3(0.11,0.149,0.097); }
        if (j == 2) { root = vec3(0.0,0.061,-0.059); size = vec3(0.079,0.069,0.071); }
        if (j > 2) { root = vec3(0.127*float(j)-0.444,0.084,-0.104); size = vec3(0.0271); }
        vec4 face = orb(eye,rd,root,size);
        if (face.a >= 120.0 || face.a >= hit.a) { continue; }
        vec3 p = eye+rd*face.a-root;
        vec3 n = face.xyz;
        float a = atan(n.x,-n.z);
        float fur = fbm(vec2(a*24.0,p.y*24.7+sin(a*3.51)));
        float stripe = 0.76+0.26*smoothstep(0.011,0.197,repeatAt(p.y*17.81+0.141*sin(3.11*a)));
        float rim = fourth(1.0-sat(-dot(n,rd)));
        float lit = sat(dot(n,normalize(vec3(0.31,0.84,0.81)))+0.311);
        vec3 col = mix(vec3(0.131,0.083,0.019),vec3(1.196,1.051,0.514),fur);
        col *= stripe*(0.241+1.69*lit+2.861*rim);
        if (j == 1) { col *= 1.37; }
        if (j > 2) {
            col = vec3(0.013,0.006,0.003)+vec3(2.941,1.891,0.61)*rim;
            col += vec3(4.1)*pow(sat(dot(reflect(rd,n),normalize(vec3(0.31,0.61,-0.57)))),14.0);
        }
        hit = vec4(col,face.a);
    }
    // The antenna rachis and combs curl toward each other, and catch the backlight.
    for (int j = 0; j < 2; j++) {
        float s = 2.0*float(j)-1.0;
        float d = (-0.153-eye.z)/max(0.001,rd.z);
        if (d > hit.a) { continue; }
        vec3 q = eye+d*rd;
        vec2 uv = turn(vec2(q.x*s-0.033,q.y-0.071),0.49+0.149*sin(3.0*t+s));
        float v = uv.y/0.323;
        if (v > 0.0 && v < 1.0) {
            float x = abs(uv.x-0.031*v*v);
            float width = 0.043*pow(sin(3.14159265*v),0.719);
            float hairs = 1.0-smoothstep(0.073,0.291,repeatAt((uv.y-x*0.47)*81.3));
            float alpha = max(1.0-smoothstep(0.001,0.0047,x),hairs*(1.0-smoothstep(width,width+0.004,x)));
            if (alpha > 0.046) { hit = vec4(mix(hit.rgb,vec3(1.411,1.087,0.516),alpha),d); }
        }
    }
    return hit;
}
vec4 mothFlight(vec3 eye, vec3 rd, vec4 bg) {
    float t = phase();
    float frame = smoothstep(0.59,1.56,resolution.x/resolution.y);
    float z = 2.119+0.111*sin(t)+0.081*cos(2.0*t);
    float x = (-0.277+1.129*(flight-0.51))*(0.21+0.79*frame);
    float h = 0.219+0.371*z+0.087*sin(2.0*t+0.011)+0.021*cos(t*7.0)+0.073*sin(t);
    vec3 center = vec3(x,h,z);
    float radius = 0.487+0.157*frame;
    vec3 o = (eye-center)/radius;
    float distanceTo = -dot(o,rd);
    if (length(o+distanceTo*rd) > 1.36 || distanceTo*radius > bg.a+0.946) { return bg; }
    float roll = 0.31+0.213*cos(t)+0.073*sin(3.0*t);
    float bank = 0.281*sin(t*2.0)+0.131*cos(t);
    vec3 rel = vec3(turn(o.xy,roll),o.z);
    vec3 dir = vec3(turn(rd.xy,roll),rd.z);
    vec2 xz = turn(rel.xz,bank);
    vec2 xzDir = turn(dir.xz,bank);
    vec3 localEye = vec3(xz.x,turn(vec2(rel.y,xz.y),-0.359));
    vec3 localRay = vec3(xzDir.x,turn(vec2(dir.y,xzDir.y),-0.359));
    vec4 hit = vec4(bg.rgb,bg.a/radius);
    for (int j = 1; j >= 0; j--) {
        hit = wing(localEye,localRay,-1.0,float(j),t,hit);
        hit = wing(localEye,localRay,1.0,float(j),t,hit);
    }
    hit = down(localEye,localRay,hit,t);
    return vec4(hit.rgb,hit.a*radius);
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(valleyTex,0)));
    vec4 bed = texelFetch(valleyTex,pixel,0);
    return mothFlight(camera(),viewRay(uv),bed);
}

void main() { fragColor = draw(v_texCoord); }

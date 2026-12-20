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
uniform float sag;
uniform float sunrise;
uniform float overgrowth;
uniform float haze;
uniform float enamel;
uniform float swing;
uniform highp sampler2D worldTex;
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

float cycle() { return 6.28318530718*fract(time); }
float wrap(float v, float per) { return per*fract(v/per+0.5)-0.5*per; }
float bell(float v) { return exp(-v*v); }
float lineHeight(float z) {
    float x = wrap(z-10.0,48.0)/24.0;
    return (x*x-1.0)*(1.171+0.511*sag);
}
vec3 camera() {
    float z = 48.0*fract(travel);
    float t = cycle();
    return vec3(-2.031+0.17*sin(3.0*t)+0.191*(approach-0.5),lineHeight(z)-3.041+(altitude-0.5)*1.1,z);
}
vec3 viewRay(vec2 uv) {
    float t = cycle();
    float tall = 1.0-smoothstep(0.69,1.59,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.157*resolution.x);
    p = turn(p,0.023*sin(3.0*t+0.431)+0.009*cos(t));
    vec2 yz = turn(vec2(p.y,1.11-0.32*tall),0.117+0.037*sin(2.0*t+0.171)+0.031*tall);
    vec2 xz = turn(vec2(p.x,yz.y),-0.067-0.17*(approach-0.5)-0.071*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.277,0.042+0.073*sunrise,1.0)); }

vec3 expose(vec3 c) {
    vec3 light = max(c,vec3(0.0));
    float peak = max(light.r,max(light.g,light.b));
    float y = dot(light,vec3(0.24,0.68,0.08));
    float hot = smoothstep(1.2,6.0,y);
    vec3 x = mix(light,vec3(y),0.26*hot);
    vec3 film = x*(x+vec3(0.046))/(x*(x+vec3(0.25))+vec3(0.32));
    vec3 colorGain = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}

float box(vec3 p, vec3 b) {
    vec3 v = abs(p)-b;
    return length(max(v,vec3(0.0)))+min(max(v.x,max(v.y,v.z)),0.0);
}
vec2 slab(vec3 p, vec3 ray, vec3 b) {
    vec3 inv = vec3(1.0)/(ray+vec3(0.000001));
    vec3 h = -p*inv;
    vec3 e = abs(inv)*b;
    vec3 a = h-e;
    vec3 z = h+e;
    return vec2(max(max(a.x,a.y),a.z),min(min(z.x,z.y),z.z));
}
vec3 distant(vec3 c, float k) {
    return mix(c,vec3(0.281,0.377,0.417),1.0-exp(-max(k-4.0,0.0)*0.0131*haze));
}
// Solve the closest approach to each tension span in the plane of the ray.
// Account for the kink in slope at the rail saddle by clamping each span.
vec4 cables(vec3 eye, vec3 ray, vec4 bg) {
    if (ray.y < 0.001) { return bg; }
    vec2 slope = ray.xy/max(ray.z,0.011);
    vec4 result = bg;
    float z0 = 34.0+48.0*floor((eye.z-34.0)/48.0)-eye.z;
    for (int j = 0; j < 3; j++) {
        float start = z0+48.0*float(j);
        if (start >= result.a*ray.z) { break; }
        for (int i = 0; i < 4; i++) {
            float x = -2.611+5.222*floor(float(i)*0.5);
            float extra = 2.0*fract(float(i)*0.5);
            float dx = x-eye.x+extra*0.079;
            if (dx*slope.x < -0.007) { continue; }
            float t = clamp(dot(vec2(dx,-0.717-eye.y),slope)/max(dot(slope,slope),0.0001),max(0.0,start),start+48.0);
            for (int k = 0; k < 4; k++) {
                float u = (t-start-24.0)/24.0;
                float a = 1.171+0.511*sag;
                vec2 tangent = slope-vec2(0.0,a*u/12.0);
                vec2 delta = vec2(dx,a*(u*u-1.0)+extra*0.077-eye.y)-t*slope;
                t = clamp(t+dot(delta,tangent)/max(dot(tangent,tangent),0.0001),max(0.0,start),start+48.0);
            }
            float d = t/max(0.01,ray.z);
            if (d >= result.a || d < 0.05) { continue; }
            vec2 off = vec2(dx,lineHeight(eye.z+t)+extra*0.077-eye.y)-t*slope;
            float aa = clamp(d/max(200.0,resolution.y),0.002,0.141);
            float width = 0.029-0.013*extra;
            float mask = sat((width+aa*0.5-length(off))/aa)*sat(2.0*width/aa);
            float sheen = bell((off.x+off.y+0.011)*67.0);
            float rope = 0.47+0.531*sin(119.380520836*(eye.z+t)+63.31*off.x);
            vec3 c = vec3(0.011,0.013,0.017)+vec3(0.871,0.493,0.171)*sheen*(0.27+0.711*rope);
            float coverage = mask*(1.0-smoothstep(63.0,93.0,d));
            float nearest = result.a;
            if (coverage > 0.51) { nearest = d; }
            result = vec4(mix(result.rgb,distant(c,d),coverage),nearest);
        }
    }
    return result;
}
float ironwork(vec3 p) {
    float h = clamp(-p.y,0.0,14.0);
    float span = 0.46+0.053*h;
    vec3 q = abs(p);
    float leg = box(vec3(q.x-span,p.y+6.25,q.z-span),vec3(0.073,7.061,0.073));
    float band = abs(wrap(p.y+0.41,1.61));
    float bar = max(abs(max(q.x,q.z)-span)-0.051,band-0.061);
    float stepY = 0.805-abs(wrap(p.y+0.41,1.61));
    vec2 diag = abs(vec2(q.x,q.z)-vec2(span*stepY/0.805));
    float brace = min(max(diag.x*0.63-0.043,abs(q.z-span)-0.043),max(diag.y*0.63-0.043,abs(q.x-span)-0.043));
    float pin = max(max(abs(q.x-span),abs(q.z-span))-0.093,band-0.151);
    float web = max(min(min(bar,pin),brace),abs(p.y+6.541)-6.31);
    // In the open span, advance to the closest truss member or the
    // boundary of the machine housing instead of evaluating both decks.
    if (p.y > -11.21 && p.y < -0.21) {
        return min(min(leg,web),min(-0.11-p.y,p.y+11.31));
    }
    float deck = box(p+vec3(0.0,12.911,0.0),vec3(2.99,0.14,2.231));
    float foot = box(p+vec3(0.0,14.57,0.0),vec3(2.13,1.611,1.611));
    float guard = max(abs(max(q.x-2.91,q.z-2.151))-0.024,min(abs(p.y+12.131)-0.031,max(abs(p.y+12.461)-0.321,abs(wrap(p.x+p.z,0.61))-0.031)));
    float beam = box(vec3(p.x,p.y-0.511,q.z-0.531),vec3(3.173,0.083,0.057));
    float cap = box(vec3(p.x,p.y-1.31,q.z-0.531),vec3(3.173,0.061,0.051));
    float crossBar = max(max(abs(abs(wrap(p.x,1.21))-0.621*abs(p.y-0.911)*2.39)-0.071,abs(q.z-0.531)-0.047),abs(p.y-0.911)-0.419);
    float axle = box(vec3(q.x-2.611,p.y-0.187,p.z),vec3(0.071,0.277,0.491));
    float bolt = max(length(vec2(q.x-2.61,p.y-0.711))-0.291,q.z-0.51);
    float upright = box(vec3(q.x-3.091,p.y-0.911,q.z-0.471),vec3(0.061,0.391,0.071));
    float joint = box(vec3(q.x-1.41,p.y-0.91,q.z-0.47),vec3(0.061,0.391,0.071));
    float mount = min(min(axle,bolt),min(joint,upright));
    float roller = box(vec3(q.x-2.611,p.y-0.291,p.z),vec3(0.331,0.18,0.911));
    float booth = box(p+vec3(0.211,12.13,0.39),vec3(0.611,0.651,0.671));
    float hood = box(p+vec3(0.211,11.48,0.39),vec3(0.71,0.047,0.741));
    float frame = max(max(abs(p.z+1.13)-0.039,abs(p.y+12.171)-0.611),abs(p.x+0.191)-0.49);
    float inner = max(max(abs(p.z+1.13)-0.081,abs(p.y+12.171)-0.541),abs(p.x+0.191)-0.431);
    float panel = max(frame,-inner);
    float works = min(min(panel,min(hood,booth)),min(leg,web));
    return min(works,min(min(guard,min(deck,foot)),min(min(cap,beam),min(max(crossBar,q.x-3.091),min(mount,roller)))));
}
vec4 pylon(vec3 eye, vec3 ray, vec4 src) {
    vec4 col = src;
    float base = 48.0*floor((eye.z+11.45)/48.0)+34.0;
    for (int i = 0; i < 2; i++) {
        vec3 origin = eye-vec3(0.0,0.0,base+48.0*float(i));
        vec2 bounds = slab(origin+vec3(0.0,7.0,0.0),ray,vec3(3.31,9.19,2.31));
        float d = max(0.09,bounds.x);
        float end = min(col.a,bounds.y);
        if (d > end) { continue; }
        for (int j = 0; j < 88; j++) {
            if (d > end) { break; }
            vec3 p = origin+d*ray;
            float h = ironwork(p);
            if (h < 0.002+0.0004*d) {
                vec3 e = vec3(0.009,0.0,0.0);
                vec3 n = normalize(vec3(ironwork(p+e),ironwork(p+e.yxy),ironwork(p+e.yyx))-vec3(h-0.00001));
                float worn = fbm((p.xy+p.zy*0.41)*7.317);
                float glint = pow(sat(dot(reflect(ray,n),sun())),21.0);
                vec3 oxide = mix(vec3(0.031,0.057,0.061),vec3(0.331,0.139,0.051),smoothstep(0.411,0.639,worn));
                float l = sat(dot(n,sun()));
                vec3 c = oxide*(vec3(0.311,0.417,0.491)*(0.611+0.311*n.y)+vec3(3.17,1.57,0.691)*l);
                c += vec3(3.711,1.731,0.571)*(glint+0.097*l*bell(h*67.11));
                float y = abs(wrap(p.y+0.41,1.61));
                float leg = 0.46+0.053*clamp(-p.y,0.0,14.0);
                float boss = abs(abs(p.x)-leg);
                float bolt = length(vec2(boss,abs(y-0.083)));
                c += vec3(0.39,0.19,0.061)*bell(43.0*bolt)*smoothstep(-11.7,-11.4,p.y);
                c *= 0.53+0.811*worn;
                if (p.y < -11.3) {
                    float slat = 0.071+0.539*smoothstep(0.001,0.017,abs(wrap(p.x,0.179)));
                    c *= slat;
                    if (abs(p.x+0.211) < 0.617 && p.z < -1.01 && p.z > -1.091 && p.y > -12.71) {
                        c = vec3(0.031,0.081,0.087)*(0.711+worn);
                    }
                }
                float amount = 1.0-smoothstep(41.0,71.0,d);
                col = vec4(mix(col.rgb,distant(c,d),amount),d);
                break;
            }
            d += max(0.0091,h*0.77);
        }
    }
    return col;
}

// A relay mast stands on the isolated eastern summit. Render the narrow
// truss and antennae at output density so the obstruction lamp stays visible.
vec4 relay(vec3 eye, vec3 ray, vec4 src) {
    if (ray.x < 0.11) { return src; }
    vec4 result = src;
    float dz = 48.0*fract((40.0-eye.z)/48.0)-2.0;
    for (int i = 0; i < 2; i++) {
        float z = dz+48.0*float(i);
        float d = z/max(0.019,ray.z);
        if (d>result.a || d<1.0 || d>79.0) { continue; }
        vec2 p = eye.xy+ray.xy*d-vec2(15.1,-6.71);
        if (abs(p.x)>1.19 || p.y< -0.391 || p.y>5.891) { continue; }
        float u = sat(p.y/4.71);
        float w = 0.56-0.51*u;
        float post = abs(abs(p.x)-w)-0.071;
        float brace = abs(p.x-w*4.0*(abs(fract(p.y*0.73)-0.5)-0.25))*0.51-0.031;
        float beam = max(max(abs(p.x)-w,abs(wrap(p.y,0.711))-0.041),abs(p.y-2.21)-2.39);
        float iron = max(min(post,min(beam,brace)),abs(p.y-2.31)-2.511);
        float rim = min(length(p-vec2(-0.27,2.71))-0.239,length(p-vec2(0.23,3.67))-0.163);
        float strut = min(iron,min(rim,max(abs(p.x)-0.037,abs(p.y-4.91)-0.691)));
        float aa = d/max(resolution.y,171.0);
        float f = 1.0-smoothstep(-aa*0.73,aa*0.73,strut);
        vec3 base = mix(vec3(0.431,0.027,0.011),vec3(0.531,0.631,0.731),step(0.5,fract(0.79*p.y)));
        if (rim < 0.011) { base = vec3(0.73,0.697,0.617); }
        base *= 0.47+0.49*sat(0.39-p.x*2.11);
        float led = bell(length(p-vec2(0.0,5.57))*11.71)*pow(sat(0.5+0.5*cos(4.0*cycle())),7.0);
        vec3 c = mix(src.rgb,distant(base,d),f)+vec3(15.0,1.31,0.11)*led;
        result = vec4(mix(src.rgb,c,1.0-smoothstep(53.0,79.0,d)),src.a);
    }
    return result;
}

float girth(float y) {
    return 0.093*sq(sat(-y))+0.047*sq(sat(y));
}
float cabin(vec3 p) {
    vec3 q = abs(p);
    float taper = girth(p.y);
    float body = box(p,vec3(0.907-taper,1.019,1.126-taper))-0.211;
    float vent = box(p-vec3(0.0,1.241,0.0),vec3(0.617,0.057,0.811))-0.031;
    float roof = box(p-vec3(0.0,1.071,0.0),vec3(0.973,0.017,1.191))-0.119;
    float base = box(p+vec3(0.0,1.23,0.0),vec3(0.731,0.081,0.931))-0.021;
    float lamp = max(length(p.xy+vec2(0.0,0.551))-0.207,abs(p.z+1.331)-0.091);
    float loopX = length(vec2(p.x+0.092,p.y-2.241));
    float arm = max(max(abs(loopX-0.867)-0.084,-0.13-p.x),q.z-0.071);
    float grip = box(p-vec3(0.0,3.173,0.0),vec3(0.139,0.11,0.611));
    float wheel = max(length(vec2(q.z-0.371,p.y-3.277))-0.163,q.x-0.181);
    return min(min(min(arm,wheel),min(vent,grip)),min(min(lamp,roof),min(base,body)));
}
vec3 mirrorSky(vec3 r) {
    vec3 v = normalize(vec3(0.459,-0.009,-1.0));
    float u = min(length(r-v),length(r+v)*1.19);
    float crest = fbm(vec2(7.11*r.x,3.71*r.z));
    float cloud = fbm(r.xy*vec2(6.11,14.71)+vec2(r.z*4.71));
    float edge = -0.091+0.63*(crest-0.51)+0.093*(cloud-0.49);
    vec3 hill = vec3(0.011,0.041,0.063)*(0.13+1.71*cloud);
    vec3 c = mix(vec3(0.061,0.113,0.171),vec3(1.319,0.431,0.117),bell(u*2.137));
    c *= 0.13+0.81*smoothstep(0.317,0.679,cloud);
    c += vec3(1.71,0.831,0.271)*bell(17.0*(cloud-0.619))*bell(3.11*u);
    c += vec3(11.71,7.71,3.71)*bell(21.71*u);
    return mix(hill,c,smoothstep(edge-0.007,edge+0.007,r.y));
}
vec3 lacquer(vec3 p, vec3 ray, vec3 n) {
    vec3 q = abs(p);
    float end = smoothstep(0.391,0.839,abs(n.z));
    float x = mix(p.z,p.x,end);
    vec2 uv = vec2(x,p.y);
    float grit = noise2(uv*133.1);
    float rough = fbm(uv*21.91);
    float seam = abs(wrap(x,0.649+0.027*end));
    float y = p.y-0.401;
    float win = max(abs(y)-0.573,0.041-seam);
    win = max(win,length(max(vec2(abs(y)-0.481,0.131-seam),vec2(0.0)))-0.091);
    float bead = min(1.179,abs(p.y-0.401));
    float mould = min(abs(bead-0.571),abs(p.y+1.039));
    float lamp = length(p.xy+vec2(0.0,0.551));
    bool front = p.z < -1.313;
    float weather = sat(0.17+0.591*rough+0.117*grit);
    float rivet = length(vec2(wrap(x,0.17),mould));
    vec3 r = reflect(ray,n);
    vec3 base = vec3(0.711,0.027,0.007)*enamel;
    float metal = 0.0;
    float glass = 0.0;
    bool hardware = p.y > 1.231 || p.y < -1.219;
    if (hardware || mould < 0.041 || (p.y > -0.11 && p.y < 0.91) || (seam < 0.017 && end < 0.21)) {
        base = vec3(0.047,0.061,0.063);
        metal = 1.0;
        if ((!hardware && (win < 0.031 || mould < 0.029)) || rivet < 0.021) {
            base = vec3(0.821,0.417,0.11);
        }
    }
    if (p.y > 1.331 && p.y < 3.047) {
        float band = length(vec2(p.x+0.092,p.y-2.241));
        float rib = bell((band-0.941)*117.0)+bell((band-0.801)*117.0);
        base += vec3(0.437,0.191,0.041)*rib;
    }
    if (p.y > 3.047 && abs(p.x) > 0.157) {
        float axle = length(vec2(q.z-0.371,p.y-3.277));
        if (abs(axle-0.111) < 0.017 || axle < 0.041) { base = vec3(0.631,0.39,0.091); }
    }
    vec3 normal = n;
    if (win < 0.0) {
        normal = normalize(n+vec3(0.053*x+0.023*wrap(x,0.649+0.027*end),y*0.131,0.0));
        glass = 1.0-smoothstep(-0.023,0.0,win);
    }
    if (front && lamp < 0.211) {
        base = vec3(0.631,0.319,0.071);
        if (lamp<0.169 && abs(p.x)>0.013 && abs(p.y+0.551)>0.013) {
            return vec3(4.911,2.1,0.617)*bell(lamp*8.11)+base;
        }
    }
    float holes = smoothstep(0.79,0.93,grit+0.491*(rough-0.631));
    base = mix(base,vec3(0.47,0.421,0.351),holes);
    float wear = 0.27+1.23*weather;
    float key = sat(dot(n,sun()));
    vec3 lit = vec3(0.351,0.511,0.611)*sat(0.731+0.39*n.y)+vec3(4.51,2.11,0.711)*key;
    float rim = pow(1.0-sat(dot(-ray,n)),3.0);
    float glint = pow(sat(dot(r,sun())),93.0);
    vec3 col = base*lit*wear+vec3(7.11,3.51,1.391)*glint*weather;
    if (p.y < -0.23 && p.y > -1.01 && end < 0.51) {
        float handle = max(abs(p.y+0.391)-0.051,abs(x-0.121)-0.081);
        if (handle < 0.0) { col = vec3(0.519,0.311,0.09)*(0.49+0.31*sin(p.y*73.1)); }
    }
    vec3 reflected = mirrorSky(reflect(ray,normal));
    col += reflected*(0.041+0.13*metal+0.211*rim);
    col += vec3(1.311,0.711,0.111)*bell(131.1*(mould-0.023))*weather;
    if (glass > 0.0) {
        vec3 inside = vec3(0.001,0.007,0.017);
        inside += reflected*(0.59+0.471*rim);
        col = mix(col,inside,glass);
    }
    if (p.y < -0.237 && p.y > -1.13) {
        float bolt = length(vec2(wrap(x,0.133),abs(p.y+0.641)-0.37));
        float catching = bell(bolt*139.71);
        col += vec3(1.331,0.811,0.471)*catching;
        float grille = length(vec2(x-0.631,p.y+0.631));
        if (end < 0.1 && grille < 0.127) {
            col = vec3(0.577,0.217,0.063)*(0.071+bell((grille-0.131)*111.3)+0.17*sq(sin(p.y*113.71)));
        }
    }
    return col;
}
vec4 gondolas(vec3 eye, vec3 ray, vec4 bg) {
    if (ray.x < -0.11) { return bg; }
    vec4 result = bg;
    float u = 24.0*fract((11.171-2.0*eye.z)/24.0)-2.0;
    for (int i = 0; i < 4; i++) {
        float dz = u+24.0*float(i);
        if (dz > 81.0) { break; }
        float z = eye.z+dz;
        vec3 q = eye-vec3(2.611,lineHeight(z),z);
        float angle = 0.071*swing*sin(0.26179939*z+cycle()*3.0);
        vec3 origin = vec3(turn(q.xy,angle),q.z)+vec3(0.0,3.211,0.0);
        vec3 dir = vec3(turn(ray.xy,angle),ray.z);
        vec2 bounds = slab(origin-vec3(0.0,1.011,0.0),dir,vec3(1.191,2.511,1.491));
        float d = max(0.11,bounds.x);
        float stop = min(bounds.y,result.a);
        if (d>stop) { continue; }
        for (int j = 0; j < 53; j++) {
            if (d > stop) { break; }
            vec3 p = origin+d*dir;
            float h = cabin(p);
            if (h < 0.001+0.00031*d) {
                vec3 e = vec3(0.0071,0.0,0.0);
                vec3 a = vec3(cabin(p+e),cabin(p+e.yxy),cabin(p+e.yyx));
                vec3 b = vec3(cabin(p-e),cabin(p-e.yxy),cabin(p-e.yyx));
                vec3 n = normalize(a-b+vec3(0.000001));
                vec3 c = lacquer(p,dir,n);
                float opacity = 1.0-smoothstep(57.0,79.0,d);
                result = vec4(mix(result.rgb,distant(c,d),opacity),d);
                break;
            }
            d += max(h*0.91,0.0041);
        }
    }
    return result;
}

vec4 kernel(float f) {
    float g = 1.0-f;
    return vec4(-0.5*f*g*g, g*(1.0+f*(1.0-1.5*f)), f*(1.0+g*(1.0-1.5*g)), -0.5*g*f*f);
}
vec4 reconstruct(vec2 uv) {
    ivec2 size = ivec2(textureSize(worldTex,0));
    vec2 p = uv*vec2(size)-vec2(0.5);
    ivec2 base = ivec2(floor(p));
    vec4 wx = kernel(fract(p.x));
    vec4 wy = kernel(fract(p.y));
    vec3 v = vec3(0.0);
    vec3 hi = vec3(0.0);
    vec3 lo = vec3(100.0);
    for (int j = 0; j < 4; j++) {
        for (int i = 0; i < 4; i++) {
            ivec2 pos = clamp(base+ivec2(i-1,j-1),ivec2(0),size-ivec2(1));
            vec3 c = texelFetch(worldTex,pos,0).rgb;
            if (i > 0 && i < 3 && j > 0 && j < 3) {
                lo = min(lo,c);
                hi = max(hi,c);
            }
            v += c*wx[i]*wy[j];
        }
    }
    float z = texelFetch(worldTex,clamp(ivec2(p+vec2(0.5)),ivec2(0),size-ivec2(1)),0).a;
    return vec4(clamp(v,lo,hi),z);
}

vec4 draw(vec2 uv) {
    vec4 c = reconstruct(uv);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    c = pylon(eye,ray,relay(eye,ray,c));
    c = cables(eye,ray,c);
    c = gondolas(eye,ray,c);
    float grain = (hashCell(floor(uv*resolution))-0.5)*0.009;
    return vec4(clamp(expose(c.rgb)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }

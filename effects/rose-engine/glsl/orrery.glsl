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
uniform highp sampler2D sceneTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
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

float sat(float a) {
    return clamp(a,0.0,1.0);
}

float sq(float x) {
    return x*x;
}

vec2 unit(float a) {
    return vec2(cos(a),sin(a));
}

vec2 spin(vec2 p, float a) {
    vec2 cs = unit(a);
    return vec2(dot(vec2(cs.x,-cs.y),p),dot(cs.yx,p));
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

vec3 brass(float s) {
    float f = sat(s);
    return vec3(0.013,0.007,0.004)+vec3(0.41,0.198,0.061)*sq(f)+vec3(1.75,1.1,0.49)*sq(sq(sq(f)));
}
// The carrier turns independently of the engraved scale. Its pinions
// roll on the scale's teeth. Compose the relative rotations in the
// carrier frame to keep the teeth in register as the axis precesses.
vec3 escapement(vec3 base, vec2 v, float t, float a) {
    float r = length(v);
    if (r<0.227 || r>0.343) { return base; }
    float theta = angleOf(v);
    float carrier = t+0.31*sin(2.0*t)+0.27*precession;
    float along = sector(theta-carrier,8.0);
    float axis = theta-along;
    vec2 hub = 0.287*unit(axis);
    vec2 p = v-hub;
    float rho = length(p);
    float roll = axis+6.0*(axis+t)-0.19634954;
    float phi = angleOf(p)-roll;
    float engraving = 0.59+0.23*cos(3.0*theta+t)+0.13*sin(9.0*theta-2.0*t);
    float pitch = cos(96.0*(theta+t));
    float spur = max(0.24-r,r-0.246-0.0034*clamp(1.66*pitch,-1.0,1.0));
    vec3 c = mix(base,vec3(0.003,0.002,0.001),ink(spur-0.0017,a));
    c = mix(c,brass(engraving+0.17*glow(spur,0.0016)),ink(spur,a));
    // Slender bows connect the jewel bearings. The links are open so
    // the moving patterns in the stained glass remain visible.
    float gap = abs(along);
    float bow = r-0.286+0.021*sin(8.0*gap);
    float link = max(abs(bow)-0.0021,gap-0.397);
    float rails = min(abs(r-0.333),abs(r-0.337));
    float pin = max(abs(r-0.308)-0.024,abs(gap-0.392699)*r-0.0018);
    float brace = min(link,min(rails-0.00104,pin));
    c = mix(c,vec3(0.004,0.003,0.002),ink(brace-0.0016,a));
    c = mix(c,brass(0.061+engraving+0.16*sin(48.0*theta)),ink(brace,a));
    if (rho<0.055) {
        float tooth = clamp(1.71*cos(16.0*phi),-1.0,1.0);
        float edge = rho-0.0407-0.0034*tooth;
        float spoke = abs(sector(phi-0.39*rho/0.041,6.0))*rho;
        float lattice = min(spoke-0.00195,min(rho-0.011,0.0317-rho));
        float part = max(edge,lattice);
        float bright = 0.55+0.17*cos(phi*3.0)+0.18*cos(theta*4.0)+0.13*tooth;
        float polishLine = glow(part+0.00138,0.00089);
        c *= 1.0-0.78*ink(part-0.003,0.0027);
        c = mix(c,brass(bright+0.38*polishLine),ink(part,a));
        float chamfer = min(abs(rho-0.0347),abs(rho-0.0097));
        c = mix(c,brass(0.63+0.24*cos(angleOf(p)-t)),ink(chamfer-0.00092,a));
        float spec = glow(length(p-vec2(-0.0021,0.0024)),0.00146);
        vec3 ruby = mix(vec3(0.32,0.009,0.008),vec3(0.006,0.214,0.291),0.5+0.5*cos(axis*4.0));
        c = mix(c,ruby+vec3(1.9,1.6,1.33)*spec,ink(rho-0.006,a));
    }
    return c;
}

vec3 globe(vec2 p, vec2 sunward, float r, float h) {
    vec2 u = p/r;
    vec3 n = vec3(u,sqrt(max(0.0,1.0-dot(u,u))));
    vec3 l = normalize(vec3(sunward,0.11));
    float sun = dot(n,l);
    float edge = 1.0-n.z;
    vec3 reflected = 2.0*n.z*n-vec3(0.0,0.0,1.0);
    float band = sin(reflected.y*18.0+h*4.0);
    float portal = glow(reflected.y-0.34,0.19)*sq(sin(6.0*reflected.x));
    float glint = sat(dot(l,reflected));
    vec3 jewel = vec3(0.005,0.006,0.013)+vec3(0.11,0.16,0.241)*portal;
    jewel += brass(sat(sun+0.04*band))*0.54+vec3(1.71,1.25,0.79)*sq(sq(sq(glint)));
    jewel += vec3(0.42,0.164,0.043)*sq(edge)*sat(sun+0.31);
    jewel += vec3(0.23,0.117,0.04)*glow(abs(u.y)-0.27,0.041)*sat(0.54+sun);
    float t = 6.2831853*fract(time);
    vec2 equator = spin(u,h*0.84+0.35*cos(2.0*t));
    float roll = 0.5+0.5*sin((h+3.0)*t+3.17*equator.x+8.7*equator.y);
    vec3 enamel = mix(vec3(0.28,0.033,0.008),vec3(0.015,0.142,0.226),0.5+0.5*cos(3.14*h));
    jewel += enamel*sat(0.49+sun)*(0.36+0.64*roll);
    jewel += vec3(0.46,0.291,0.069)*glow(abs(equator.y)-0.381,0.043)*sat(sun+0.38);
    return jewel;
}
vec3 orrery(vec3 under, vec2 v, float a, float t) {
    vec3 c = under;
    float r = length(v);
    float theta = angleOf(v);
    float clock = theta+t;
    float major = r*abs(sector(clock,24.0));
    float minor = r*abs(sector(clock,144.0));
    float rim = min(abs(r-0.241),abs(r-0.222));
    float scaleBand = max(abs(r-0.2315)-0.009,0.0);
    float graduations = min(max(abs(r-0.231)-0.007,major-0.00131),max(abs(r-0.236)-0.003,minor-0.00068));
    float etched = abs(length(unit(sector(clock+0.1308997,24.0))*r-vec2(0.23,0.0))-0.004);
    float engraved = 0.48+0.22*cos(3.0*theta)+0.16*sin(11.0*clock)+0.09*cos(59.0*clock);
    c = mix(c,brass(0.41*engraved),ink(scaleBand-0.002,a));
    c = mix(c,brass(0.24+engraved),ink(min(graduations,etched-0.00058),a));
    c = mix(c,brass(engraved+0.35*glow(rim,0.0012)),ink(rim-0.0023,a));
    c += vec3(0.38,0.165,0.032)*glow(rim-0.00074,0.00044);
    float limb = r-0.061;
    float ray = theta-0.54+2.0*t;
    if (r<0.184) {
        vec2 field = unit(theta)*vec2(21.0)+vec2(r*33.0)*unit(2.0*t);
        float wisps = fbm(field);
        float coronaFalloff = exp(-abs(limb)*(41.0-16.0*corona));
        c *= 1.0-0.91*glow(limb,0.064);
        c += vec3(2.07,0.791,0.178)*sq(wisps)*(0.31+corona)*coronaFalloff*ink(r-0.153,0.03);
        // Arching streams of plasma follow moving magnetic loops. Sweep
        // their footpoints along the black limb before the near orbits.
        float warp = 0.18*sin(theta*4.0+3.0*t)+0.16*sin(6.0*theta-2.0*t);
        float radius = 0.016+0.014*corona;
        float phase = theta-2.0*t+warp;
        vec2 local = unit(sector(phase,7.0))*r;
        float circle = length((local-vec2(0.057,0.0))*vec2(0.65,1.26));
        float braid = circle-radius*(0.45+0.59*wisps);
        float prominence = glow(braid,0.00166)+0.71*glow(braid+0.006,0.0013);
        float rise = 0.51+0.49*cos(38.0*theta-8.0*t+11.0*warp);
        float flare = (0.13+corona)*sq(wisps+0.23*rise)*ink(r-0.124,0.036);
        c += vec3(2.76,0.63,0.061)*prominence*flare;
        c += vec3(0.94,0.413,0.036)*sq(rise)*flare*glow(limb,0.029);

    }
    c = mix(c,vec3(0.0004,0.0006,0.0014),ink(limb,a));
    float bead = glow(1.0-cos(ray),0.0032);
    float flaring = (0.09+bead)*(0.31+corona);
    c += vec3(2.74,1.21,0.347)*(0.64+0.37*cos(ray))*glow(limb,0.00154);
    c += vec3(4.23,2.8,1.64)*flaring*glow(limb,0.0042);
    // Use the signed height of the projected orbit at each intersection.
    // The near half of a tilted rail can pass behind a closer planet.
    // A rim can cover a fraction of a pixel. Store premultiplied colour
    // and coverage together, including the outline around the brass.
    vec4 layers[8];
    float depths[8];
    int hits = 0;
    float eclipse = ink(limb,a);
    for (int i = 0; i<4; i++) {
        float k = float(i);
        float tilt = 0.22+0.45*inclination+0.154*sin((2.0+k)*t+1.4*k);
        float axis = t+1.27*k+0.91*precession+0.32*cos(2.0*t+1.36*k);
        float amplitude = sqrt(1.0-tilt*tilt);
        vec2 u = spin(v,-axis);
        float rad = 0.214-0.025*k;
        vec2 plane = vec2(u.x,u.y/tilt);
        float len = length(plane);
        float d = (len-rad)*max(len,0.001)/max(0.001,length(vec2(plane.x,plane.y/tilt)));
        float wire = min(abs(d)-0.0015,abs(d-0.0045)-0.00047);
        float z = plane.y*amplitude;
        if (wire<0.001+a) {
            float sheen = 0.44+0.23*cos(41.0*u.x+1.6*k)+0.17*sin(88.0*u.y+t);
            float notch = abs(sector(angleOf(plane)+t,32.0))*rad;
            sheen += 0.19*glow(notch,0.00141);
            float fill = ink(wire,a);
            float outline = ink(wire-0.001,a)*(1.0-fill);
            vec3 metal = brass(sheen+0.41*glow(d+0.00065,0.0009));
            vec3 color = vec3(0.008,0.005,0.003)*outline+metal*fill;
            float visibility = 1.0-eclipse*step(z,0.0);
            layers[hits] = vec4(color,outline+fill)*visibility;
            depths[hits] = z;
            hits++;
        }
        float phi = (k+2.0)*t+1.7*k+0.38*sin(3.0*t+1.3*k);
        vec2 centreMoon = spin(unit(phi)*vec2(rad,rad*tilt),axis);
        vec2 offset = v-centreMoon;
        float radius = 0.013+0.0031*k;
        float depth = rad*sin(phi)*amplitude+sqrt(max(0.0,radius*radius-dot(offset,offset)));
        if (length(offset)<radius+a) {
            float opacity = ink(length(offset)-radius,a)*(1.0-eclipse*step(depth,0.0));
            vec3 sphere = globe(offset,-normalize(centreMoon),radius,k);
            layers[hits] = vec4(sphere,1.0)*opacity;
            depths[hits] = depth;
            hits++;
        }
    }
    // Sort just the visible fragments, then composite from back to front.
    for (int j = 1; j<hits; j++) {
        float z = depths[j];
        vec4 layer = layers[j];
        int index = j;
        for (int m = j; m>0; m--) {
            if (depths[m-1]<=z) { break; }
            layers[m] = layers[m-1];
            depths[m] = depths[m-1];
            index = m-1;
        }
        depths[index] = z;
        layers[index] = layer;
    }
    for (int j = 0; j<hits; j++) {
        vec4 layer = layers[j];
        c = layer.rgb+(1.0-layer.a)*c;
    }
    vec2 spot = v-0.061*unit(0.54-2.0*t);
    c += vec3(1.58,1.01,0.47)*corona*glow(length(spot*vec2(0.089,1.0)),0.0017)*ink(r-0.21,0.02);
    return c;
}
vec4 draw(vec2 pixel) {
    vec2 p = nave(pixel);
    vec2 v = vec2(p.x+0.157*(travel-0.5),p.y);
    float a = scaleView();
    float t = 6.2831853*fract(time);
    vec3 c = texelFetch(sceneTex,ivec2(pixel),0).rgb;
    // Integrate shafts along lines to the clerestory.
    vec2 towardLight = (vec2(0.16*sin(t),0.33+0.061*cos(3.0*t))-p)*(0.84+0.29*approach)/a;
    vec3 shaft = vec3(0.0);
    float grain = hashCell(floor(pixel));
    for (int i = 0; i<15; i++) {
        vec2 pos = pixel+towardLight*((float(i)+grain)*0.048);
        ivec2 b = clamp(ivec2(pos),ivec2(0),ivec2(resolution)-ivec2(1));
        shaft += texelFetch(sceneTex,b,0).rgb;
    }
    c += shaft*incense*0.029;
    float scale = 0.87+0.016*sin(t)-0.037*approach;
    float extent = 0.338*scale;
    float ceiling = nave(0.976*resolution).y-extent;
    float wanted = 0.128-0.084*(altitude-0.5)+0.021*sin(t*3.0);
    float top = 0.5*(wanted+ceiling-sqrt(sq(wanted-ceiling)+0.000196));
    float low = extent-0.201;
    float hub = 0.5*(top+low+sqrt(sq(top-low)+0.000121));
    v.y = p.y-hub;
    v.x += 0.026*sin(2.0*t+0.7);
    v /= scale;
    float chain = abs(abs(v.x)-0.156);
    if (v.y>0.292) {
        c = mix(c,brass(0.49+0.34*sin(v.y*610.0)),ink(abs(chain-0.00132)-0.00098,a));
    }
    if (length(v)<0.35) {
        c = escapement(c,v,t,a/scale);
        if (length(v)<0.259) { c = orrery(c,v,a/scale,t); }
    }
    return vec4(c,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }

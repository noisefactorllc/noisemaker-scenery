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
uniform float orbit;
uniform float polish;
uniform float lamps;
uniform float veil;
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

vec3 camera() {
    return vec3(0.31*(travel-0.5),0.44*(altitude-0.5),-5.54+0.21*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.31);
    film = turn(film,0.041*(travel-0.5));
    vec2 yz = turn(vec2(film.y,0.785),0.557-0.046*(altitude-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),0.177*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float azimuth(vec2 p) { return atan(p.y,p.x)*0.159154943+0.25; }
float spiral() { return -fract(time)+0.007*(travel-0.5); }
float squareWave(float x) { return abs(fract(x)-0.5); }
vec2 cylinder(vec3 eye, vec3 ray, float radius) {
    float a = max(0.0001,dot(ray.xz,ray.xz));
    float b = dot(eye.xz,ray.xz);
    float c = dot(eye.xz,eye.xz)-radius*radius;
    float det = b*b-a*c;
    if (det <= 0.0) { return vec2(199.0); }
    float root = sqrt(det);
    return (vec2(-b)+vec2(-root,root))/a;
}

float lightLevel(vec3 p) {
    return 0.71+0.29*sin(6.28318531*spiral()+0.61*p.y+0.49*p.x);
}
vec3 brass(vec3 p, vec3 n, vec3 ray, float patina) {
    vec3 reflection = reflect(ray,n);
    float glint = pow(sat(dot(reflection,normalize(vec3(-0.61,0.77,0.321)))),19.0);
    float strip = 1.0-smoothstep(0.0,0.081,abs(reflection.y-0.56));
    float rim = sq(1.0-sat(-dot(ray,n)));
    float hot = 0.11+0.87*sat(n.y*0.86-0.56*n.x);
    float lamp = pow(sat(dot(reflection,normalize(vec3(0.2,-2.11,0.0)-p))),18.0);
    float wear = 0.39+0.91*patina;
    vec3 gold = mix(vec3(0.18,0.033,0.009),vec3(0.91,0.42,0.093),patina);
    vec3 col = gold*wear*(0.33*hot+0.34*rim+0.014+0.036*lightLevel(p));
    col += vec3(1.81,0.94,0.316)*wear*(0.39*strip+2.91*glint+1.41*lamp);
    return col*(0.43+1.12*polish);
}

// Radial coordinates repeat once per revolution, as the viewer drops two floors.
float course(vec3 p) {
    return (p.y+1.91)/3.27+2.0*spiral();
}

vec3 stacks(vec3 p, vec3 rd) {
    float bearing = azimuth(p.xz)+spiral();
    float shelf = course(p);
    float y = fract(shelf);
    float id = floor(2.0*fract(shelf*0.5));
    float slot = bearing*22.0;
    float x = fract(slot)-0.5;
    float row = floor(8.0*y);

    float patina = 0.17+0.71*noise2(vec2(119.0*x,146.0*y));
    float rib = abs(x);
    vec3 inward = normalize(vec3(-p.x,0.0,-p.z));
    vec3 tangent = vec3(-inward.z,0.0,inward.x);
    float lampX = (0.5-rib)*2.47;
    float lampY = (y-0.61)*3.27;
    float d = length(vec2(lampX,lampY));
    float shine = 0.11+1.37*lamps/(0.31+5.41*d*d);
    vec3 wine = vec3(0.182,0.004,0.002);
    vec3 gilded = vec3(1.06,0.61,0.161);
    float back = smoothstep(0.05,0.31,y)*smoothstep(0.0,0.091,0.5-abs(x));
    vec3 col = wine;
    if (rib < 0.421) {
        float salt = hashCell(vec2(floor(22.0*fract(bearing)),id+row));
        float dy = fract(y*8.0);
        float u = (x+0.5)*(23.0+floor(7.9*salt))+0.46*salt;
        float key = floor(u)+101.0*row;
        float a = hashCell(vec2(key,42.0*floor(22.0*fract(bearing))+id));
        float b = hashCell(vec2(key,18.0+row));
        float height = 0.61+0.31*b;
        float h = dy/height;
        float w = abs(fract(u+0.24*(a-0.46)*dy)-0.5);
        float spine = 0.16+0.88*sqrt(sat(1.0-4.21*sq(w)));
        vec3 leather = mix(vec3(0.031,0.004,0.003),vec3(0.58,0.014,0.005),a);
        if (a < 0.073) { leather = vec3(0.014,0.105,0.096); }
        leather = mix(leather,vec3(0.42,0.12,0.021),step(0.91,b));
        float bands = smoothstep(0.39,0.468,squareWave(h*3.0+0.48));
        float foil = smoothstep(0.29,0.45,squareWave(13.0*h+6.14*a))*step(0.56,h)*step(h,0.81)*step(w,0.31);
        float stamp = 1.0-smoothstep(0.041,0.109,abs(length(vec2(w,(h-0.33)*3.1))-0.19));
        leather += gilded*(0.39*bands+0.38*foil+0.39*stamp)*(0.19+1.11*patina)*(0.24+a);
        col = leather*spine*back*(0.19+0.93*patina);
        if (dy > height || w > 0.479) { col = wine*0.061; }
        if (dy < 0.091) {
            col = wine*(0.29+0.79*patina)+gilded*exp(-76.0*abs(dy-0.063));
        }
        col *= 0.63+0.39*smoothstep(0.021,0.23,dy);
        col *= 0.79+1.29*shine;
    } else {
        float groove = sin(219.91149*x);
        float fluting = sat(0.39+0.57*groove);
        col = wine*(0.21+0.47*patina+1.69*fluting);
        col += vec3(0.27,0.023,0.021)*sq(fluting)*shine;
        float trim = min(abs(0.435-rib),squareWave(y+0.51));
        if (trim < 0.007 || y < 0.069 || y > 0.91) {
            vec3 normal = normalize(inward+0.76*tangent*groove+vec3(0.0,sin(248.0*y),0.0));
            col = brass(p,normal,rd,patina)*2.41;
        }
    }
    col += vec3(1.7,0.46,0.062)*lamps*(0.86*exp(-6.61*d)+0.081*exp(-1.21*d));
    return col;
}

vec3 sconce(vec3 p, vec3 rd, float h, float x) {
    float r = length(vec2(x,h));
    float shade = sqrt(sat(1.0-sq(r/0.186)));
    vec3 col = vec3(6.9,2.36,0.581)*(0.24+0.77*shade)*(0.26+lamps);
    float bezel = min(abs(h+0.041),abs(x-0.114*shade));
    if (bezel < 0.012 || abs(h) > 0.156 || r > 0.162) {
        col = vec3(0.79,0.26,0.051)*(0.043+0.26*shade+0.26*sq(cos(147.0*h)));
    }
    return col;
}

float baluster(float u, float y) {
    float x = (fract(u)-0.5)*0.59;
    float d = length(vec2(x,y));
    float angle = azimuth(vec2(x,y+0.000001));
    float wheel = min(abs(d-0.213)-0.012,abs(d-0.169)-0.006);
    float radial = max(d-0.208,squareWave(angle*10.0)*d*0.71-0.006);
    float rail = min(0.294-abs(x)-0.021,abs(abs(y)-0.274)-0.029);
    float brace = min(rail,min(wheel,min(radial,d-0.041)));
    return min(brace,abs(y-0.343)-0.041);
}

vec4 archive(vec3 eye, vec3 rd) {
    float t = cylinder(eye,rd,8.67).y;
    vec3 p = eye+rd*t;
    vec3 color = stacks(p,rd);
    float s = cylinder(eye,rd,8.32).y;
    vec3 lamp = eye+rd*s;
    float lampX = squareWave((azimuth(lamp.xz)+spiral())*22.0+0.5)*2.382;
    float lampY = (fract(course(lamp))-0.61)*3.27;
    if (length(vec2(lampX,lampY)) < 0.186 || (abs(lampY) < 0.24 && lampX < 0.044)) {
        color = sconce(lamp,rd,lampY,lampX);
        t = s;
    }
    float glare = length(vec2(lampX,lampY));
    color += vec3(1.41,0.34,0.032)*lamps*(0.081/(0.012+glare*glare)+0.14*exp(-1.8*glare));
    float rimT = cylinder(eye,rd,6.62).y;
    vec3 rim = eye+rd*rimT;
    float edge = course(rim);
    float gate = fract(edge);
    float a = azimuth(rim.xz)+spiral();
    float u = a*72.0;
    float y = gate*3.27-0.42;
    float bar = baluster(u,y);
    float noise = 0.21+0.59*noise2(vec2(5.0*fract(u),36.0*y));
    vec3 n = normalize(vec3(-rim.x,sin(y*41.0)*6.1,-rim.z));
    vec3 brasswork = brass(rim,n,rd,noise);
    if (gate < 0.027 || gate > 0.916) {
        return vec4(brasswork*(0.21+0.53*sq(sin(131.0*gate))),rimT);
    }
    if (bar < 0.0 && y < 0.41) {
        return vec4(brasswork*(0.69+0.42*sin(u*6.28318531)),rimT);
    }
    float floorY = (floor(edge)-2.0*spiral())*3.27-1.91;
    float floorT = (rim.y-floorY)/max(0.0001,-rd.y)+rimT;
    if (floorT < t && rd.y < 0.0) {
        vec3 q = eye+rd*floorT;
        float radius = length(q.xz);
        float v = azimuth(q.xz)+spiral();
        float grain = noise2(vec2(fract(v)*331.0,radius*68.21));
        float inlay = exp(-87.0*abs(radius-6.91))+exp(-87.0*abs(radius-8.01));
        color = vec3(0.161,0.033,0.009)*(0.13+0.26*grain)+vec3(0.81,0.29,0.063)*inlay;
        color += vec3(1.81,0.47,0.079)*lamps*exp(-22.0*squareWave(v*22.0+0.5))*grain;
        t = floorT;
    }
    return vec4(color,t);
}

float stairsAngle(vec3 p) {
    return azimuth(p.xz)+0.007*(travel-0.5);
}
float pitchHeight(vec3 p) {
    return 13.08*(fract((p.y+1.91)/13.08+stairsAngle(p)+0.5)-0.5);
}

vec4 sphereHit(vec3 eye, vec3 ray, vec3 center, float radius) {
    vec3 q = eye-center;
    float b = dot(q,ray);
    vec3 h = q-b*ray;
    float delta = radius*radius-dot(h,h);
    if (delta <= 0.0 || b >= 0.0) { return vec4(0.0,0.0,0.0,199.0); }
    float f = sqrt(delta);
    return vec4((h-f*ray)/radius,-b-f);
}


vec3 patinated(vec3 p, vec3 n, vec3 rd, vec2 uv) {
    float mottling = noise2(uv*35.0);
    float pits = noise2(uv*329.0);
    float grain = noise2(uv*vec2(46.0,147.0));
    float grime = sat(0.31*mottling+0.49*pits+0.34*grain-0.027);
    vec3 bent = normalize(n+vec3(0.19*pits-0.095,0.13*mottling-0.065,0.11*grain-0.055));
    vec3 r = reflect(rd,bent);
    float y = sat(0.47+0.53*r.y);
    float a = azimuth(r.xz)+spiral();
    float c = squareWave(22.0*a);
    float lamp = exp(-5.4*c-12.0*abs(y-0.67));
    float window = pow(sat(dot(r,normalize(vec3(-0.39,0.93,0.24)))),11.0);
    vec3 sheen = brass(p,bent,rd,grime);
    vec3 light = vec3(1.0,0.49,0.173)*(0.052+lamp*3.6+0.11*y+window*2.7);
    return (sheen*0.51+light*(0.12+0.49*grime))*(0.41+0.62*grime);
}

// The newel heads echo the etched meridians of the brass model overhead.
vec3 finial(vec3 p, vec3 n, vec3 rd) {
    float a = azimuth(n.xz);
    vec2 uv = vec2(2.0*a,asin(clamp(n.y,-1.0,1.0))*0.31830989);
    float meridian = squareWave(a*16.0);
    float circle = squareWave(uv.y*9.0+0.5);
    float ecliptic = squareWave(dot(n,vec3(0.21,0.64,-0.37))*5.0);
    float line = min(circle,min(meridian,ecliptic));
    float gold = 1.0-smoothstep(0.012,0.059,line);
    float equator = 1.0-smoothstep(0.002,0.019,abs(abs(n.y)-0.062));
    vec3 col = patinated(p,n,rd,uv*0.46);
    return col*(0.59+0.91*gold+1.29*equator)+vec3(0.39,0.19,0.048)*(0.46*gold+equator);
}

// The helix and the camera share a screw motion. Cut a horizontal tread
// at each rise and use the radial planes for the risers between treads.
vec4 steps(vec3 eye, vec3 rd, vec4 behind) {
    vec4 hit = behind;
    vec2 inside = cylinder(eye,rd,3.88);
    float last = min(cylinder(eye,rd,6.65).y,hit.a);
    float dy = 0.068125;
    float clocking = 0.007*(travel-0.5);
    if (rd.y < -0.001) {
        float tick = floor((eye.y+5.51)/dy);
        float stride = -dy/rd.y;
        float dist = (eye.y+5.51-dy*tick)/(-rd.y);
        for (int i = 0; i < 128; i++) {
            if (dist > last) { break; }
            if (dist > inside.x && dist < inside.y) {
                float skip = ceil((inside.y-dist)/stride);
                dist += skip*stride;
                tick -= skip;
                if (dist > last) { break; }
            }
            vec3 p = eye+rd*dist;
            float angle = -stairsAngle(p);
            float v = 96.0*(fract(angle+tick/96.0+0.5)-0.5);
            float radius = length(p.xz);
            if (abs(v) <= 0.5 && radius >= 3.88 && radius <= 6.65) {
                float u = radius-3.88;
                float rim = min(u,2.77-u);
                float dentil = squareWave(14.0*u);
                float metal = noise2(vec2(37.0*u,11.0*v+tick));
                float lattice = abs(length(vec2(dentil,v*3.8))-0.41);
                float swirl = min(lattice,abs(0.23-abs(v+0.11*sin(u*32.64))));
                vec3 hot = brass(p,vec3(0.0,1.0,0.0),rd,metal);
                hot /= vec3(1.0)+hot*1.41;
                vec3 col = vec3(0.051,0.019,0.014)*(0.58+1.13*metal);
                col += hot*(0.38*(1.0-smoothstep(0.03,0.105,swirl))+0.63*smoothstep(0.38,0.47,abs(v)));
                if (rim < 0.086) { col += hot*0.51; }
                col += vec3(0.17,0.047,0.012)*metal*sq(sin(6.283185*angle*11.0+69.11504*fract(time)));
                hit = vec4(col*(0.26+0.74*smoothstep(0.0,0.19,rim)),dist);
                break;
            }
            if (abs(v) < 6.0) {
                vec2 edge = turn(vec2(0.0,-1.0),6.28318531*((tick-0.5)/96.0-clocking));
                vec2 right = vec2(-edge.y,edge.x);
                float denom = dot(rd.xz,right);
                if (abs(denom) > 0.00001) {
                    float t = -dot(eye.xz,right)/denom;
                    vec3 q = eye+rd*t;
                    float r = dot(q.xz,edge);
                    if (t >= dist && t < min(dist+stride,last) && r > 3.88 && r < 6.65) {
                        float lathe = sq(sin(104.0*r));
                        hit = vec4(vec3(0.069,0.024,0.009)*(0.23+lathe),t);
                        break;
                    }
                }
            }
            dist += stride;
            tick -= 1.0;
        }
    }
    for (int j = 0; j < 3; j++) {
        float radius = 3.88+0.051*(float(j)-1.0);
        vec2 roots = cylinder(eye,rd,radius);
        for (int i = 0; i < 2; i++) {
            float t = roots[i];
            if (t < 0.0 || t > hit.a) { continue; }
            vec3 p = eye+t*rd;
            float v = 6.54*(fract((p.y+5.51)/6.54-stairsAngle(p)+0.5)-0.5);
            float u = -stairsAngle(p)*48.0;
            float dist = baluster(u,(v-0.47)*0.81);
            float cap = abs(v-0.935);
            if (cap > 0.081 && (j != 1 || v > 0.87 || (dist > 0.0 && v > 0.104) || v < -0.23)) { continue; }
            float d = 0.18+0.63*noise2(vec2(8.0*u,39.0*v));
            vec3 n = normalize(vec3(p.x,53.0*(v-0.935),p.z));
            if (cap > 0.081) {
                n = normalize(vec3(p.x+4.1*sin(19.0*u),sin(v*23.0)*5.2,p.z));
            }
            if (dot(n,rd) > 0.0) { n = -n; }
            vec3 metal = brass(p,n,rd,d);
            float rim = 0.46+0.44*sq(sin(106.0*v));
            if (v > -0.18 && v < 0.014) { rim = 0.067; }
            hit = vec4(metal*rim,t);
        }
    }
    // A second rail hugs the edge of the stair beside the galleries.
    float outer = cylinder(eye,rd,6.51).y;
    if (outer < hit.a) {
        vec3 p = eye+outer*rd;
        float v = 6.54*(fract((p.y+5.51)/6.54-stairsAngle(p)+0.5)-0.5);
        float u = stairsAngle(p)*72.0;
        float d = baluster(u,(v-0.49)*0.84);
        if ((d < 0.0 && v <= 0.87) || abs(v-0.92) < 0.048 || abs(v) < 0.103) {
            vec3 n = normalize(vec3(-p.x,4.9*sin(41.0*v),-p.z));
            vec3 gilt = brass(p,n,rd,0.26+0.39*noise2(vec2(6.0*u,v*41.0)));
            hit = vec4(gilt*(0.34+0.41*sq(sin(72.0*v))),outer);
        }
    }
    float chainR = cylinder(eye,rd,6.39).y;
    if (chainR < hit.a) {
        vec3 p = eye+chainR*rd;
        float v = 6.54*(fract((p.y+5.51)/6.54-stairsAngle(p)+0.5)-0.5);
        float x = 1.67*squareWave(stairsAngle(p)*24.0+0.5);
        float d = length(vec2(x,v-1.48));
        if (d < 0.144 || (x < 0.023 && v > 0.89 && v < 1.56)) {
            vec3 lit = vec3(0.116,0.043,0.013);
            if (d < 0.125 && abs(v-1.48) < 0.103) {
                lit += vec3(5.7,2.08,0.42)*lamps;
            }
            hit = vec4(lit,chainR);
        }
        float shine = lamps*0.031/(0.019+d*d);
        hit = vec4(hit.rgb+vec3(1.06,0.32,0.061)*shine,hit.a);
    }
    // Solid boss at the top of every fourth post, repeated on deeper turns.
    for (int j = 0; j < 12; j++) {
        float a = float(j)/12.0-0.029;
        vec2 q = turn(vec2(0.0,-3.88),6.28318531*(a-clocking));
        float t = dot(q-eye.xz,rd.xz)/max(0.0001,dot(rd.xz,rd.xz));
        if (t < 0.0 || t > hit.a+0.36) { continue; }
        float top = -4.376+6.54*a;
        top += 6.54*floor((eye.y+rd.y*t-top)/6.54+0.5);
        vec3 center = vec3(q.x,top,q.y);
        vec4 h = sphereHit(eye,rd,center,0.129);
        if (h.a < hit.a) {
            vec3 p = eye+rd*h.a;
            hit = vec4(finial(p,h.xyz,rd),h.a);
        }
        vec4 base = sphereHit(eye,rd,center-vec3(0.0,0.138,0.0),0.102);
        if (base.a < hit.a) {
            float rib = sin(base.y*19.0);
            vec3 n = normalize(base.xyz+vec3(0.0,0.37*rib,0.0));
            hit = vec4(brass(eye+base.a*rd,n,rd,0.65)*(0.79+0.66*rib),base.a);
        }
    }

    // The near rail has a horizontal lip wide enough to catch a moving reflection.
    if (rd.y < -0.001) {
        float dist = (-0.894-eye.y)/rd.y;
        for (int k = 0; k < 5; k++) {
            vec3 pos = eye+dist*rd;
            float r2 = max(dot(pos.xz,pos.xz),0.01);
            float tangent = rd.y+2.08175*(pos.x*rd.z-pos.z*rd.x)/r2;
            if (abs(tangent) < 0.001) { break; }
            dist -= (pos.y+0.894+13.08*stairsAngle(pos))/tangent;
        }
        vec3 p = eye+dist*rd;
        float u = stairsAngle(p);
        float v = length(p.xz)-5.09;
        if (u > -0.095 && u < 0.046 && dist > 0.0 && dist < hit.a && abs(v) <= 0.073 && abs(pitchHeight(p)-1.016) < 0.007) {
            vec3 n = normalize(vec3(-0.411*p.z,5.09,0.411*p.x)+vec3(p.x,0.0,p.z)*sin(61.0*v)*0.16);
            vec3 bronze = patinated(p,n,rd,vec2(u*34.0,v));
            float trim = 1.0-smoothstep(0.002,0.005,abs(abs(v)-0.058));
            hit = vec4(bronze+vec3(0.46,0.21,0.093)*trim,dist);
        }
    }
    for (int j = 0; j < 3; j++) {
        float radius = 5.09+0.067*(float(j)-1.0);
        vec2 roots = cylinder(eye,rd,radius);
        for (int i = 0; i < 2; i++) {
            float t = roots[i];
            if (t < 0.0 || t > hit.a) { continue; }
            vec3 p = eye+t*rd;
            if (stairsAngle(p) > 0.046 || stairsAngle(p) < -0.095) { continue; }
            float v = pitchHeight(p);
            float u = stairsAngle(p)*48.0;
            float dist = baluster(u,(v-0.47)*0.81);
            float cap = abs(v-0.935);
            if (cap > 0.081 && (j != 1 || v > 0.87 || (dist > 0.0 && v > 0.104) || v < -0.23)) { continue; }
            float d = noise2(vec2(21.0*u,105.0*v));
            vec3 n = normalize(vec3(p.x,53.0*(v-0.935),p.z));
            if (cap > 0.081) {
                n = normalize(vec3(p.x+4.1*sin(19.0*u),sin(v*23.0)*5.2,p.z));
            }
            if (dot(n,rd) > 0.0) { n = -n; }
            vec3 metal = brass(p,n,rd,d);
            float rim = 0.26+0.34*sq(sin(106.0*v));
            if (cap < 0.081) {
                metal = patinated(p,n,rd,vec2(u*0.74,v));
                rim = 0.51+0.36*sq(sin(106.0*v));
            }
            if (v > -0.18 && v < 0.014) { rim = 0.067; }
            hit = vec4(metal*rim,t);
        }
    }
    for (int j = 0; j < 2; j++) {
        float a = float(j)/16.0-0.022;
        vec2 q = turn(vec2(0.0,-5.09),6.28318531*(a-clocking));
        float t = dot(q-eye.xz,rd.xz)/max(0.0001,dot(rd.xz,rd.xz));
        if (t < 0.0 || t > hit.a+0.36) { continue; }
        float top = -0.776-13.08*a;
        top += 13.08*floor((eye.y+rd.y*t-top)/13.08+0.5);
        vec3 center = vec3(q.x,top,q.y);
        vec4 h = sphereHit(eye,rd,center,0.129);
        if (h.a < hit.a) {
            vec3 p = eye+rd*h.a;
            hit = vec4(finial(p,h.xyz,rd),h.a);
        }
        vec4 base = sphereHit(eye,rd,center-vec3(0.0,0.138,0.0),0.102);
        if (base.a < hit.a) {
            float rib = sin(base.y*19.0);
            vec3 n = normalize(base.xyz+vec3(0.0,0.37*rib,0.0));
            hit = vec4(brass(eye+base.a*rd,n,rd,0.65)*(0.79+0.66*rib),base.a);
        }
    }
    return hit;
}

// Intersect the axial caps and the inside and outside faces of a band.
// Return the visible face normal and its distance along the eye ray.
vec4 bandHit(vec3 q, vec3 rd, vec3 axis, float radius, float halfWidth, float thickness, float limit) {
    float a = dot(q,axis);
    float b = dot(rd,axis);
    vec3 u = q-axis*a;
    vec3 v = rd-axis*b;
    float den = dot(v,v);
    vec4 hit = vec4(0.0,0.0,0.0,limit);
    if (abs(b) > 0.00001) {
        float t = (-a-sign(b)*halfWidth)/b;
        if (t > 0.0 && t < hit.a && abs(length(q+rd*t-axis*(a+t*b))-radius) < thickness) {
            hit = vec4(-axis*sign(b),t);
        }
    }
    if (den > 0.00001) {
        float center = -dot(u,v)/den;
        vec3 delta = u+v*center;
        float d = dot(delta,delta);
        for (int i = 0; i < 2; i++) {
            float side = 1.0-2.0*float(i);
            float r = radius+side*thickness;
            if (r*r > d) {
                float t = center-side*sqrt((r*r-d)/den);
                if (t > 0.0 && t < hit.a && abs(a+t*b) < halfWidth) {
                    hit = vec4((u+t*v)*(side/r),t);
                }
            }
        }
    }
    return hit;
}

vec4 orreryHit(vec3 eye, vec3 rd, vec4 behind, vec3 origin, float scale, float t) {
    vec3 q = (eye-origin)/scale;
    float reach = dot(-q,rd);
    vec3 offset = q+reach*rd;
    if (reach < 0.0 || dot(offset,offset) > 6.36 || (reach-2.53)*scale > behind.a) { return behind; }
    vec4 hit = vec4(behind.rgb,behind.a/scale);
    vec4 sun = sphereHit(q,rd,vec3(0.0),0.508);
    vec3 gold = vec3(1.0,0.472,0.132);
    if (sun.a < hit.a) {
        vec3 n = sun.xyz;
        float u = azimuth(n.xz);
        float line = min(squareWave(u*16.0+0.5),squareWave(n.y*5.0+0.5));
        float hot = noise2(vec2(27.0*cos(u*6.28318531+t)+n.y*7.1,34.0*n.y+17.0*sin(u*6.28318531+t)));
        vec3 plasma = gold*(0.58+2.48*hot+1.54*sat(-dot(rd,n)))*(0.53+lamps);
        plasma *= 0.011+0.989*smoothstep(0.014,0.057,line);
        hit = vec4(plasma,sun.a);
    }
    float phase = t+orbit*0.76;
    float ink = 0.0;
    float cut = 0.0;
    float polishKey = 0.0;
    vec3 normal = vec3(0.0);
    for (int j = 0; j < 10; j++) {
        if (j > 4 && scale < 0.85) { break; }
        float i = float(j);
        float theta = phase+2.113*i;
        float lean = 0.68+1.12*sin(theta+i);
        float ring = 2.04-0.141*i;
        float width = 0.037+0.013*sin(i*4.2);
        if (j == 0) { lean = -0.069+0.15*(orbit-0.5); width = 0.161; }
        if (j == 1) { lean = 1.5707963; width = 0.049; }
        if (j == 2) { lean = 0.851; width = 0.091; }
        vec3 axis = vec3(cos(theta)*sin(lean),cos(lean),sin(theta)*sin(lean));
        vec3 tangent = vec3(-sin(theta),0.0,cos(theta));
        vec3 bitangent = cross(tangent,axis);
        vec4 h = bandHit(q,rd,axis,ring,width,0.019,hit.a);
        if (h.a < hit.a) {
            vec3 pos = q+rd*h.a;
            float u = azimuth(vec2(dot(pos,bitangent),dot(pos,tangent)));
            float v = dot(pos,axis)/width;
            float tooth = squareWave(u*153.0)*0.71;
            float edge = abs(v);
            float line = abs(edge-0.776);
            float disc = floor(20.0*fract(u));
            vec2 stamp = vec2((fract(u*20.0)-0.5)*2.24,v);
            float crest = length(stamp);
            float lunar = min(0.47-crest,length(stamp+vec2(0.36*sin(disc*1.5707963),0.0))-0.379);
            float filigree = min(abs(crest-0.59),abs(v-0.47*cos(6.28318531*60.0*u)));
            ink = 0.0;
            cut = 0.0;
            if (edge > 0.73 && tooth < 0.128) { cut = 0.66; }
            if (line < 0.046 || edge > 0.94) { ink = 0.71; }
            if (j == 0 || j == 2) {
                if (lunar > 0.0 || filigree < 0.039) { ink = 1.0; } else if (edge < 0.72) { cut = 0.75; }
            }
            polishKey = noise2(vec2(224.0*u,7.0*v));
            normal = normalize(h.xyz+axis*0.094*sin(11.0*v));
            hit = vec4(vec3(0.0),h.a);
        }
        if (j < 5) {
            float a = 0.497+i*0.367;
            vec3 pos = (tangent*cos(a)+bitangent*sin(a))*ring;
            vec4 planet = sphereHit(q,rd,pos,0.121-0.015*i);
            if (planet.a < hit.a) {
                normal = planet.xyz;
                cut = 0.3;
                ink = 0.41;
                polishKey = 0.23+0.72*sq(sin(13.0*planet.y));
                hit = vec4(vec3(0.0),planet.a);
            }
        }
    }
    if (dot(normal,normal) > 0.5) {
        vec3 p = q+rd*hit.a;
        vec3 facing = normalize(-p);
        float lit = sat(dot(facing,normal));
        float rim = sq(1.0-sat(-dot(rd,normal)));
        vec3 metal = brass(p+vec3(0.0,-2.11,0.0),normal,rd,0.16+0.71*polishKey);
        metal += gold*(0.031+0.35*lit+0.053*rim)*(0.45+0.68*polishKey);
        hit = vec4(metal*(1.29-cut)+gold*ink*(0.41+0.86*lit),hit.a);
    }
    return vec4(hit.rgb,hit.a*scale);
}

vec4 mobile(vec3 eye, vec3 rd, vec4 before, vec3 anchor, float size, float t) {
    vec4 hit = orreryHit(eye,rd,before,anchor,size,t);
    vec3 q = (eye-anchor)/size;
    float wire = cylinder(q,rd,0.021).x;
    if (wire > 0.0 && wire*size < hit.a) {
        vec3 p = q+rd*wire;
        if (p.y >= -2.31) {
            float joint = sq(sin(51.0*p.y));
            hit = vec4(vec3(0.41,0.18,0.051)*(0.14+0.78*joint),wire*size);
        }
    }
    if (abs(q.x*rd.z-q.z*rd.x) < 0.19) {
        for (int k = 0; k < 10; k++) {
            float signY = 2.0*step(5.0,float(k))-1.0;
            float f = fract(0.2*float(k));
            vec3 pos = vec3(0.0,signY*(1.81+f*0.65),0.0);
            vec4 h = sphereHit(q,rd,pos,0.062+0.058*sq(cos(f*7.91)));
            if (h.a*size < hit.a) {
                hit = vec4(brass(q+rd*h.a,h.xyz,rd,0.71),h.a*size);
            }
        }
    }
    return hit;
}

vec4 draw(vec2 uv) {
    float t = 6.28318531*fract(time);
    vec3 rd = viewRay(uv);
    vec3 eye = camera();
    vec4 hit = steps(eye,rd,archive(eye,rd));
    vec3 anchor = vec3(-0.158,-2.09+0.102*cos(t),0.17);
    hit = mobile(eye,rd,hit,anchor,0.966,t);
    hit = mobile(eye,rd,hit,vec3(-1.68,-6.84+0.46*sin(t),0.79),0.41,t+1.21);
    hit = mobile(eye,rd,hit,vec3(0.77,-9.86,1.41),0.36,t+4.71);
    hit = mobile(eye,rd,hit,vec3(0.0,-16.33,2.62),0.67,t-1.37);
    vec3 p = eye+rd*hit.a;
    // Integrate through the air column. Keep gallery lamps visible in the haze.
    float smoke = 1.0-exp(-0.021*veil*hit.a*(0.42+0.83*smoothstep(7.0,43.0,-p.y)));
    vec3 mist = vec3(0.21,0.081,0.043)+vec3(0.97,0.351,0.102)*smoothstep(9.0,64.0,-p.y);
    vec3 col = mix(hit.rgb,mist,smoke);
    vec3 offset = anchor-eye;
    float along = min(hit.a,dot(offset,rd));
    float distanceSun = length(offset-rd*along);
    col += vec3(0.98,0.41,0.113)*exp(-1.9*distanceSun)*lamps;
    float shafts = 0.0;
    for (int i = 0; i < 9; i++) {
        float dist = (float(i)+0.5)*min(13.0,hit.a)/9.0;
        vec3 a = eye+dist*rd;
        vec2 b = vec2(a.x+0.43*a.y+3.59,a.z+1.46+0.097*a.y);
        float shadow = noise2(b*vec2(3.6,0.91)+vec2(0.0,sin(t)));
        float ray = sq(shadow)*exp(-0.49*dot(b,b));
        shafts += ray;
    }
    col += vec3(1.14,0.65,0.28)*shafts*veil*min(13.0,hit.a)*0.105;
    return vec4(col*vec3(1.08,0.945,0.97),hit.a);
}

void main() { fragColor = draw(v_texCoord); }

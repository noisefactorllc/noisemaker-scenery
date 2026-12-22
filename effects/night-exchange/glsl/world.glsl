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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float energy;
uniform float transit;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
uniform highp sampler2D binsTex;
uniform highp sampler2D cloudTex;
uniform highp sampler2D mirrorTex;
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
    return vec3(-0.437+0.73*(travel-0.5),1.219+0.581*(altitude-0.5),-1.39+2.31*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float t = 6.28318530718*fract(time);
    float tall = 1.0-smoothstep(0.641,1.47,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.327);
    film = turn(film,0.013*sin(t));
    vec2 yz = turn(vec2(film.y,0.973-0.127*tall),-0.149+0.061*(altitude-0.5)+0.013*sin(t));
    vec2 xz = turn(vec2(film.x,yz.y),0.079*(travel-0.5)-0.071+0.27*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 reciprocal(vec3 d) {
    return (2.0*step(vec3(0.0),d)-vec3(1.0))/max(abs(d),vec3(0.000001));
}
vec2 clipSlabs(vec3 o, vec3 d, vec3 ext, vec2 span) {
    vec3 inv = reciprocal(d);
    vec3 a = (-ext-o)*inv;
    vec3 b = (ext-o)*inv;
    vec3 enter = min(a,b);
    vec3 leave = max(a,b);
    return vec2(max(max(enter.x,enter.y),max(enter.z,span.x)),min(min(leave.x,leave.y),min(leave.z,span.y)));
}

vec3 trace(vec3 eye, vec3 ray, int row, float start, float limit, ivec2 sunCell) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 dir = ray;
    vec2 slope = dir.xy/max(vec2(0.000001),abs(dir.xy)+vec2(max(dir.z,0.0)));
    ivec2 cell = clamp(ivec2((slope+vec2(1.0))*vec2(48.0,32.0)),ivec2(0),ivec2(95,63));
    if (row == 128) { cell = sunCell; }
    for (int g = 0; g<9; g++) {
        vec4 bits = texelFetch(binsTex,cell+ivec2(96*g,row),0);
        if (dir.z<=0.0 && row<128) { bits = vec4(16777215.0); }
        if (dot(bits,vec4(1.0))<0.5) { continue; }
        for (int lane = 0; lane<4; lane++) {
            uint mask = uint(bits[lane]);
            for (int j = 0; j<24; j++) {
                if (mask==0u) { break; }
                uint first = mask & (~mask+1u);
                mask = mask & (mask-1u);
                int i = 96*g+24*lane+int(floatBitsToUint(float(first))>>23u)-127;
                vec4 center = texelFetch(boundsTex,ivec2(0,i),0);
                vec3 rel = eye-center.xyz;
                vec3 box = texelFetch(boundsTex,ivec2(1,i),0).xyz;
                vec2 test = clipSlabs(rel,ray,box,vec2(start,best.x));
                if (test.y<=test.x) { continue; }
                vec4 u = texelFetch(poseTex,ivec2(1,i),0);
                vec4 v = texelFetch(poseTex,ivec2(2,i),0);
                vec4 w = texelFetch(poseTex,ivec2(3,i),0);
                vec3 o = vec3(dot(rel,u.xyz),dot(rel,v.xyz),dot(rel,w.xyz));
                vec3 d = vec3(dot(ray,u.xyz),dot(ray,v.xyz),dot(ray,w.xyz));
                vec2 slab = clipSlabs(o,d,vec3(u.w,v.w,w.w),vec2(-1000.0,1000.0));
                if (center.w==18.0) {
                    // Plate and hot-driven rivets share the same local frame.
                    slab = clipSlabs(o,d,vec3(u.w,v.w,0.414),vec2(-1000.0,1000.0));
                    if (d.z>0.00001) {
                        float atPlate = (-0.411-o.z)/d.z;
                        vec2 face = o.xy+d.xy*atPlate;
                        float base = floor(face.y/0.237+0.5)*0.237;
                        float col = 2.0*step(0.0,face.x)-1.0;
                        for (int j0 = 0; j0<2; j0++) {
                            float x = col*(0.392-float(j0)*0.113);
                            vec3 delta = o-vec3(x,base,-0.411);
                            float mid = -dot(delta,d)/dot(d,d);
                            vec3 radial = delta+d*mid;
                            float gap = 0.001936-dot(radial,radial);
                            if (gap<0.0 || abs(base)>3.13) { continue; }
                            float dt = sqrt(gap/dot(d,d));
                            if (mid-dt>start && mid-dt<slab.x) { slab = vec2(mid-dt,mid+dt); }
                        }
                    }
                }
                if (center.w==16.0) {
                    float aa = dot(d.xz,d.xz);
                    float mid = -dot(o.xz,d.xz)/max(0.0000001,aa);
                    vec2 radial = o.xz+mid*d.xz;
                    float gap = u.w*u.w-dot(radial,radial);
                    if (gap<=0.0) { continue; }
                    float dt = sqrt(gap/max(0.0000001,aa));
                    slab = vec2(max(mid-dt,slab.x),min(mid+dt,slab.y));
                }
                if (center.w==15.0 && slab.x<slab.y && slab.x<best.x) {
                    // Cut away the deep channels on both sides of the web.
                    vec2 web = clipSlabs(o,d,vec3(u.w*0.29,v.w,w.w),vec2(-1000.0,1000.0));
                    vec2 flange = clipSlabs(o-vec3(0.0,0.0,w.w*0.879),d,vec3(u.w,v.w,w.w*0.121),vec2(-1000.0,1000.0));
                    vec2 rear = clipSlabs(o+vec3(0.0,0.0,w.w*0.879),d,vec3(u.w,v.w,w.w*0.121),vec2(-1000.0,1000.0));
                    slab = vec2(1000.0);
                    if (web.x>start && web.x<web.y) { slab = web; }
                    if (flange.x>start && flange.x<min(flange.y,slab.x)) { slab = flange; }
                    if (rear.x>start && rear.x<min(rear.y,slab.x)) { slab = rear; }
                }
                if (slab.x>start && slab.x<min(slab.y,best.x)) {
                    best = vec3(slab.x,float(i),slab.y-slab.x);
                }
            }
        }
    }
    return best;
}
vec3 sun() { return normalize(vec3(-0.42,0.28,1.0)); }
float transmission(vec3 p) {
    vec2 xy = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    ivec2 base = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec4 z = vec4(texelFetch(solarTex,base,0).x,texelFetch(solarTex,base+ivec2(1,0),0).x,
                  texelFetch(solarTex,base+ivec2(0,1),0).x,texelFetch(solarTex,base+ivec2(1,1),0).x);
    vec4 amount = smoothstep(vec4(-0.15),vec4(0.36),vec4(p.z)-z+vec4(0.29));
    float light = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    float border = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}
vec3 horizon(vec3 eye, vec3 ray, float t) {
    vec2 slope = ray.xy/max(ray.z,0.15);
    float sky = fbm(slope*vec2(5.0,8.0)+vec2(0.12*cos(t),0.12*sin(t)));
    vec3 col = vec3(0.076,0.239,0.36)*sq(0.6+sky);
    for (int j = 0; j < 5; j++) {
        float k = float(j);
        vec2 p = eye.xy+slope*(155.0-24.0*k-eye.z);
        float u = p.x*0.104+k*5.17;
        float id = hashCell(vec2(floor(u),k));
        float flank = abs(fract(u)-0.5);
        float top = (14.0+66.0*sq(id))*(1.09-0.183*k);
        float roof = top-p.y;
        float w = 0.28+0.18*id;
        float edge = w-flank;
        if (edge > 0.0 && roof > 0.0) {
            vec2 floorUV = p*vec2(1.46,1.73);
            float arch = abs(fract(p.y*0.236)-0.51);
            float lamp = hashCell(floor(floorUV));
            vec2 cell = abs(fract(floorUV)-vec2(0.5));
            float lit = step(max(cell.x,cell.y),0.213)*smoothstep(0.53,0.96,lamp);
            vec3 wall = vec3(0.007,0.048,0.071)*(0.27+0.69*flank+0.34*fract(p.x));
            wall += vec3(0.08,0.29,0.56)*exp(-edge*58.0);
            wall += mix(vec3(0.31,0.87,1.0),vec3(1.2,0.49,0.12),id)*lit;
            wall += vec3(1.31,0.009,0.04)*exp(-abs(roof-0.67)*6.9)*step(0.61,id);
            wall *= 0.64+0.36*smoothstep(0.039,0.09,arch);
            wall += vec3(0.014,0.34,0.58)*exp(-46.0*abs(edge-0.17))*smoothstep(0.58,0.72,id);
            wall += vec3(0.62,0.088,0.021)*exp(-24.0*arch)*step(0.73,id);
            col = mix(wall,vec3(0.067,0.27,0.44),0.69-0.152*k);
        }
        float mast = abs(flank-0.12);
        if (id < 0.24) { continue; }
        if (mast < 0.009 && abs(roof) < 5.1) { col *= 0.24; }
        col += vec3(1.02,0.003,0.008)*exp(-12.0*mast-3.7*abs(roof+5.1));
    }
    // Trace the tank farm and stacks at the end of the tracks.
    if (slope.x>0.096 && slope.x<1.37) {
        float best = 197.0;
        for (int j = 0; j < 11; j++) {
            float f = float(j);
            float seed = hashCell(vec2(f,591.0));
            float r = 1.411+3.389*seed;
            float z = 97.0-17.9*hashCell(vec2(f,371.0));
            float xx = 19.61+6.91*f;
            vec2 center = vec2(xx,z)-eye.xz;
            float aa = dot(ray.xz,ray.xz);
            float mid = dot(center,ray.xz)/max(0.0001,aa);
            vec2 dt = ray.xz*mid-center;
            float gap = r*r-dot(dt,dt);
            if (gap<0.0) { continue; }
            float dist = mid-sqrt(gap/max(0.0001,aa));
            if (dist>=best || dist<0.0) { continue; }
            vec3 surface = ray*dist+eye;
            float top = 17.11+39.11*seed;
            if (j==4 || j==7) { top += 14.71; }
            float h = top-surface.y;
            if (h<0.0) { continue; }
            vec2 radial = normalize(surface.xz-vec2(xx,z));
            float angle = atan(radial.x,radial.y+0.000001);
            float rib = abs(fract(angle*19.09859)-0.51);
            float ring = abs(fract(h*0.1391)-0.5);
            float stain = noise2(vec2(33.7*angle,0.37*h));
            float rim = pow(abs(dot(radial,vec2(ray.z,-ray.x))),3.71);
            float rungs = exp(-24.41*rib);
            float balcony = exp(-32.91*ring);
            float hot = exp(-3.17*abs(h-3.01));
            vec3 tank = vec3(0.011,0.043,0.061)*(0.41+0.53*stain+0.89*rungs);
            tank += vec3(0.076,0.376,0.56)*(0.53+0.671*stain)*(rim+0.316*balcony);
            tank += vec3(1.391,0.013,0.093)*hot*step(0.221,seed);
            tank += vec3(0.19,1.47,2.61)*rungs*step(0.74,stain)*smoothstep(0.03,0.07,ring);
            float windows = exp(-5.3*abs(fract(0.61*h)-0.5))*step(0.593,stain);
            tank += vec3(0.109,0.537,0.791)*rungs*windows;
            col = mix(tank,vec3(0.053,0.171,0.249),0.291+0.31*sky);
            best = dist;
        }
    }
    return col*(0.62+0.58*sky);
}
vec3 objectLight(vec3 p, vec3 ray, vec3 hit, float t, float sunlit) {
    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex, ivec2(0, i), 0);
    vec4 u = texelFetch(poseTex, ivec2(1, i), 0);
    vec4 v = texelFetch(poseTex, ivec2(2, i), 0);
    vec4 w = texelFetch(poseTex, ivec2(3, i), 0);
    vec3 rel = p - origin.xyz;
    vec3 q = vec3(dot(u.xyz, rel), dot(v.xyz, rel), dot(w.xyz, rel));
    vec3 size = vec3(u.w, v.w, w.w);
    vec3 st = q / size;
    float key = origin.w;

    vec3 edge = size - abs(q);
    vec3 normal = u.xyz * mix(-1.0, 1.0, step(0.0, q.x));
    if (edge.y < edge.x) { normal = v.xyz * mix(-1.0, 1.0, step(0.0, q.y)); }
    if (edge.z < min(edge.x, edge.y)) { normal = w.xyz * mix(-1.0, 1.0, step(0.0, q.z)); }

    if (key==15.0 && abs(q.x)<size.x*0.317 && abs(q.z)<size.z*0.763) {
        normal = u.xyz*(2.0*step(0.0,q.x)-1.0);
        edge.x = 0.0;
    }
    vec2 face = vec2(q.x,q.y);
    if (edge.x<edge.z) { face = vec2(q.z,q.y); }
    if (edge.y < min(edge.x,edge.z)) { face = q.xz; }
    // Low/mid-frequency weathered steel patina & vertical rain-runoff streaks
    float patina = noise2(face*2.8)*0.61+noise2(face*6.11)*0.39;
    float rustPatch = noise2(face * 6.4 + vec2(patina * 1.3, -patina * 0.9));
    float rainRun = noise2(vec2(face.x * 26.0, face.y * 2.4));
    float fineBrush = noise2(face * 48.0);
    vec3 n = normalize(normal + vec3((rainRun - 0.5) * 0.14, (fineBrush - 0.5) * 0.08, (patina - 0.5) * 0.14));

    vec3 refl = reflect(ray, n);
    float fres = 0.08 + 0.92 * pow(1.0 - sat(-dot(n, ray)), 3.2);
    float skySheen = pow(sat(refl.y * 0.65 + 0.35), 2.2) * fres;

    vec3 gunmetal = vec3(0.016, 0.025, 0.036);
    vec3 oxideRust = vec3(0.165, 0.052, 0.018);
    vec3 cyanTube = vec3(0.035, 0.96, 1.78);
    vec3 amberLamp = vec3(2.95, 1.32, 0.32);

    float rivetRow = length(vec2(abs(q.x)-size.x+0.055,fract(q.y * 5.4)-0.5));
    float rivetDot = 1.0-smoothstep(0.027,0.061,rivetRow);
    float flangeRim = 1.0-smoothstep(0.001,0.017,max(min(edge.x,edge.y),max(min(edge.y,edge.z),min(edge.x,edge.z))));

    vec3 color = mix(gunmetal, oxideRust, smoothstep(0.46, 0.78, rustPatch) * 0.68);
    color *= (0.68 + 0.42 * rainRun) * (0.58 + 0.48 * abs(n.z));
    // Glossy rain-slicked specular sheen catching midnight cyan sky & under-bridge fluorescent tubes
    color += vec3(0.06, 0.22, 0.34) * skySheen * (0.55 + 0.65 * rainRun);
    color += cyanTube * energy * (0.045 + 0.24 * skySheen + 0.14 * rainRun) * exp(-1.15 * abs(4.12 - p.y));
    color += oxideRust * (flangeRim * 0.28 + rivetDot * 0.55) + vec3(0.18, 0.36, 0.48) * rivetDot * skySheen * 0.65;

    // Warm caged industrial bulkhead lantern spill on left foreground steel girder
    float lampDist = distance(p,vec3(-3.361,2.51,4.266));
    float lampFall = exp(-3.51*lampDist);
    color += amberLamp * lampFall * (0.047 + 0.21 * fres + 0.061 * rainRun);

    if (key==15.0) {
        float slot = abs(q.z)/size.z;
        float gap = abs(q.x)/size.x;
        float nearEdge = exp(-18.0*abs(gap-0.917));
        float hole = length(vec2(31.0*q.x,6.1*(fract(q.y*5.31)-0.5)));
        float head = 1.0-smoothstep(0.87,1.19,hole);
        float edgeDot = exp(-4.61*sq(hole-0.91))*rainRun;
        color = mix(vec3(0.014,0.019,0.022),oxideRust*1.91,sq(rustPatch));
        color *= (0.19+1.11*slot)*(0.381+0.91*fineBrush)*(1.0-0.91*head);
        color += (0.091+0.391*rustPatch)*vec3(0.341,0.521,0.671)*(nearEdge+edgeDot);
        color += cyanTube*energy*exp(-3.51*abs(p.y-4.011))*0.27*sq(patina);
    }
    if (key < 0.2) {
        // Heavy riveted bridge deck plate & steel truss beams
        float plateSeam = abs(fract((p.z+p.x)*1.41)-0.5);
        float lip = exp(-123.0*abs(edge.y-0.023))+exp(-127.0*abs(edge.x-0.024));
        color *= 0.41+0.77*rustPatch;
        color += vec3(0.481,0.147,0.043)*lip*patina;
        color += vec3(0.21,0.49,0.671)*flangeRim*sq(fineBrush);
        color += cyanTube * energy * (0.073 + 0.41 * skySheen) * exp(-28.0 * edge.y) * 0.32;
        color += vec3(0.28,0.13,0.042)*exp(-83.0*plateSeam)*0.21;
    }
    if (key > 3.9 && key < 5.1) {
        // Motion-streaked speeding commuter train with luminous warm golden cabin windows
        vec2 pane = vec2(fract(0.81 * q.x + 0.5) - 0.5, q.y - 0.14);
        float frame = max(abs(pane.x) * 2.52, abs(pane.y) * 1.88);
        float coachLit = 0.42 + 0.88 * noise2(vec2(floor(q.x * 0.81 + 0.5), floor(43.0 * key)));
        // Horizontal speed-blur streaks across illuminated train glass
        float streak = 0.57+0.43*noise2(vec2(q.x*0.73,q.y*21.0));
        float mullion = smoothstep(0.015, 0.042, abs(pane.x - 0.16));
        float ceilingBar = exp(-51.0 * abs(q.y - 0.44));
        float winMask = 1.0-smoothstep(0.819,1.031,frame);
        vec3 trainSteel = vec3(0.026, 0.038, 0.054) * (0.65 + 0.45 * streak) + vec3(0.12, 0.34, 0.48) * skySheen;
        vec3 winGlow = vec3(2.85, 1.38, 0.32) * (0.24 + 0.59 * streak + 2.6 * ceilingBar) * mullion * coachLit;
        float inset = q.x+0.417*dot(ray,u.xyz);
        float corner = abs(fract(inset*0.89)-0.5);
        float post = 1.0-0.93*exp(-43.18*corner);
        float grip = 1.0-0.89*exp(-137.0*abs(q.y-0.347));
        float sill = smoothstep(-0.113,-0.061,q.y);
        float transom = 1.0-0.79*exp(-93.0*abs(q.y+0.011));
        float seat = smoothstep(-0.34,0.091,q.y+0.176*noise2(vec2(inset*3.08,38.0)));
        float travelBand = exp(-9.77*abs(q.y-0.29));
        float longSeat = noise2(vec2(inset*2.63,q.y*2.91));
        float blade = abs(fract(0.821*inset+0.071)-0.47);
        float strut = 0.91*smoothstep(0.007,0.039,blade)+0.09;
        float strap = length(vec2(fract(inset*1.41)-0.5,q.y-0.283));
        float handle = 1.0-0.63*exp(-79.1*abs(strap-0.091));
        float tint = 0.21+0.87*longSeat+0.26*rainRun;
        color = mix(trainSteel,winGlow*post*strut*grip*transom*handle*(0.17+0.93*seat)*(0.69+0.39*sill)*tint,winMask);
        color += vec3(0.083,0.36,0.47)*exp(-17.17*abs(q.y+0.131))*patina;
        color += vec3(1.471,0.931,0.37)*exp(-57.7*abs(q.y-0.413))*streak;
        color += vec3(1.12,0.481,0.091)*travelBand*(0.43+1.37*streak);
        color += vec3(0.13,0.16,0.21)*sq(sin(q.y*56.3))*smoothstep(0.41,0.73,-q.y);
        // Subtle warm crimson livery stripe beneath windows
        color += vec3(0.42, 0.065, 0.022) * exp(-14.0 * abs(q.y + 0.66));
        color *= 0.28 + 0.72 * smoothstep(0.013, 0.042, abs(abs(q.x) - 2.86));
        color *= 0.32 + 0.68 * smoothstep(0.01, 0.18, size.x - abs(q.x));
    }
    if (key == 12.0) {
        // Dark rain-slicked weathered concrete viaduct support piers
        float waterStain = noise2(vec2(p.x*6.31+p.z*5.14,p.y*1.11));
        float collar = abs(fract(0.58 * p.z + origin.x * 0.91) - 0.5);
        color = mix(vec3(0.028, 0.038, 0.042), vec3(0.095, 0.088, 0.078), patina * 0.65) * (0.19+0.91*waterStain)*(0.33+0.91*fineBrush);
        color += cyanTube * energy * 0.28 * exp(-1.1 * abs(4.2 - p.y)) * (0.45 + 0.55 * rainRun);
        color += amberLamp*lampFall*0.177;
        color += vec3(0.029,0.073,0.013)*waterStain*exp(-1.39*abs(p.y-0.211))*patina;
        color += vec3(0.134,0.31,0.317)*(0.071+0.731*sq(rainRun))*flangeRim;
        color += vec3(0.161,0.111,0.073)*sq(waterStain)*sq(fineBrush);
        color *= 0.72 + 0.38 * smoothstep(0.025, 0.055, collar);
    }
    if (key == 8.0) {
        color = vec3(0.022, 0.028, 0.036) * (0.55 + 0.45 * sq(sin(42.0 * q.x))) + vec3(0.08, 0.22, 0.32) * skySheen;
    }
    if (key == 8.5) {
        color = vec3(0.032, 0.058, 0.082) * (0.65 + 0.35 * rainRun) + vec3(0.14, 0.38, 0.54) * skySheen;
    }
    if (key == 9.0) {
        float tyre = length(vec2(abs(q.x) - 0.461, q.y));
        color *= 0.25 + 0.45 * step(0.28, tyre);
        color += vec3(0.45, 0.24, 0.06) * exp(-46.0 * abs(tyre - 0.24));
    }
    if (key == 11.0) { color = vec3(11.5, 5.8, 0.85); }
    if (key > 2.0 && key < 3.1) {
        // Heavy riveted foreground I-beam column & safety railing with glossy wet rivets & warm amber lantern catchlight
        float seam = min(abs(edge.x - 0.084) + step(edge.x, 0.002), abs(edge.z - 0.076) + step(edge.z, 0.002));
        vec2 nut = vec2(seam * 4.61, fract(3.49 * q.y) - 0.5);
        float d = length(nut);
        vec2 domed = vec2((abs(face.x)-size.x+0.063)/0.043,(fract(q.y*4.03)-0.5)*5.91);
        float cap = 1.0-smoothstep(0.87,1.09,length(domed));
        float flash = exp(-5.3*dot(domed-vec2(0.367,0.461),domed-vec2(0.367,0.461)));
        float streak = noise2(vec2((q.x + q.z) * 28.0, q.y * 1.4));
        float moss = noise2(vec2((q.x + q.z) * 4.2, q.y * 0.65));
        color = mix(vec3(0.015, 0.020, 0.026), oxideRust * 0.92, smoothstep(0.42, 0.80, rustPatch) * 0.65);
        color *= 0.58 + 0.52 * streak;
        color += vec3(0.065, 0.095, 0.032) * smoothstep(0.55, 0.88, moss) * (1.0 - smoothstep(0.0, 1.2, p.y)) * 0.45;
        color *= 0.52 + 0.48 * smoothstep(0.003, 0.015, abs(seam - 0.026));
        color = mix(color,vec3(0.009,0.011,0.014)+vec3(0.13,0.191,0.231)*flash,cap);
        color += (1.0-smoothstep(0.057,0.093,d))*vec3(0.079,0.047,0.02)*sat(0.35+2.8*nut.y-1.4*nut.x);
        color *= 0.77+0.273*fineBrush;
        color += vec3(0.171,0.273,0.391)*sq(patina)*(0.391+0.311*fineBrush)*pow(sat(n.z*-0.81),3.0);
        float hot = exp(-3.78*lampDist);
        color += amberLamp*(0.191+0.69*fres+0.749*sq(fineBrush))*hot;
        vec3 plate = p-vec3(-3.191,1.74,4.44);
        color += vec3(0.931,0.023,0.014)*exp(-4.19*abs(plate.x)-1.71*abs(plate.y)-3.31*abs(plate.z))*(0.217+0.71*streak);
        color += vec3(0.039,0.211,0.271)*energy*(0.121+0.19*sq(fineBrush))*exp(-0.81*abs(p.y-3.97));
        color += vec3(1.95, 0.06, 0.08) * (0.28 + 0.72 * fres) * exp(-1.8 * distance(p, vec3(-2.24,1.92,10.31)));
    }
    if (key==18.0) {
        float row = floor(q.y/0.237+0.5)*0.237;
        float col = 0.279+0.113*step(0.3355,abs(q.x));
        vec3 dome = vec3(abs(q.x)-col,q.y-row,q.z+0.411);
        float occlusion = 1.0-0.86*exp(-42.7*abs(length(dome.xy)-0.041));
        float seam = abs(abs(q.x)-0.219);
        float drip = noise2(face*vec2(103.71,3.491));
        float gleam = noise2(face*149.17);
        float oxide = smoothstep(0.391,0.731,0.317*patina+0.433*rustPatch+0.24*drip);
        vec3 metal = mix(vec3(0.017,0.033,0.049),vec3(0.153,0.051,0.018),oxide);
        metal *= (0.37+0.731*drip+0.36*gleam)*smoothstep(0.0,0.011,seam);
        vec3 wash = vec3(0.087,0.337,0.509)*energy*exp(-1.14*abs(q.y-1.91));
        vec3 ruby = vec3(1.71,0.023,0.026)*exp(-5.17*abs(q.x-0.303)-3.37*abs(q.y+0.831));
        vec3 light = amberLamp*exp(-3.63*lampDist);
        color = metal+(wash+ruby+light)*(0.117+0.361*drip+0.63*sq(gleam));
        color *= occlusion*(0.83+0.17*sq(fineBrush));
        color += (wash+vec3(0.071,0.17,0.27))*exp(-239.0*abs(seam-0.017));
        if (q.z< -0.4141) {
            vec3 normalBolt = normalize(dome);
            float rim = pow(sat(1.0+normalBolt.z),2.0);
            float spec = pow(sat(dot(normalBolt,normalize(vec3(0.49,0.71,-0.631)))),16.0);
            color = vec3(0.007,0.009,0.013)+(vec3(0.163,0.237,0.297)+wash+light+ruby)*(0.057+0.319*rim+1.31*spec);
        }
    }
    if (key==0.21 || key==0.31) {
        float rim = exp(-286.0*abs(edge.x-0.004));
        color = vec3(0.009,0.017,0.027)*(0.381+0.917*patina);
        color += vec3(0.111,0.343,0.481)*(0.071+1.17*rim)*(0.21+1.431*rainRun)*abs(normal.y);
        color += vec3(0.493,0.043,0.017)*(0.071+rim)*sq(fineBrush);
    }
    if (key<0.201 && p.y>8.9) {
        color += vec3(0.073,0.237,0.293)*sq(patina)*flangeRim*(0.47+0.531*normal.y);
    }
    if (key>2.0 && key<3.1 && origin.z>9.0) {
        float damp = noise2(face*vec2(13.0,1.136));
        vec3 cement = mix(vec3(0.033,0.051,0.053),vec3(0.116,0.121,0.107),patina);
        float wash = exp(-0.517*abs(3.93-p.y))*(0.441+0.461*abs(normal.x)-0.331*normal.x);
        float joint = exp(-87.0*abs(fract(1.069*p.y)-0.491));
        color = (cement*(0.29+0.61*damp)+cyanTube*wash*energy*0.617)*(0.791+0.361*fineBrush)*(1.0-0.79*joint);
        float run = noise2(vec2(face.x*26.31,face.y*2.431));
        color *= (0.31+0.69*smoothstep(0.031,0.991,p.y))*(0.31+0.84*damp+0.37*run);
        color += vec3(0.037,0.149,0.162)*sq(patina)*wash;
        color += vec3(0.083,0.069,0.026)*sq(run)*exp(-2.73*abs(p.y-0.191));
    }
    if (key==6.0) { color = vec3(0.071,1.61,1.89)*(2.71+4.81*energy); }
    if (key == 7.0) {
        float r = length(q.xy - vec2(0.0, 0.16));
        color = vec3(0.011,0.013,0.016)*(0.171+0.931*patina)+vec3(31.0,0.26,0.103)*exp(-721.0*r*r);
    }
    if (key == 14.0) {
        vec2 cell = abs(fract(face*vec2(0.81,0.691))-vec2(0.5));
        float lit = (1.0-smoothstep(0.31,0.34,max(cell.x,cell.y)))*step(0.519,hashCell(floor(face*vec2(0.81,0.691))));
        float bars = smoothstep(0.027,0.081,abs(fract(face.x*4.05)-0.491));
        color += amberLamp*lit*bars*(0.103+0.371*patina)*mix(vec3(1.0),vec3(0.291,0.657,1.417),step(0.637,hashCell(floor(face))));
    }
    if (key==16.0) {
        float tube = sq(1.0-abs(dot(normalize(q.xz),normalize(ray.xz))));
        float cap = exp(-16.0*abs(fract(0.641*p.y)-0.5));
        color = vec3(0.021,0.034,0.039)*(0.481+rainRun)+vec3(0.131,0.591,0.811)*(tube+0.371*cap)*patina;
    }
    if (key == 13.0) { color = vec3(0.031,0.019,0.013)*(0.55+0.71*patina); }
    return color*(0.61+0.39*sunlit);
}

float floorAt(vec2 p) {
    vec2 pixel = clamp(p/0.084+vec2(319.5,85.5),vec2(0.0),vec2(638.999,510.999));
    ivec2 i = ivec2(floor(pixel));
    vec2 f = fract(pixel);
    return mix(mix(texelFetch(landTex,i,0).r,texelFetch(landTex,i+ivec2(1,0),0).r,f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0).r,texelFetch(landTex,i+ivec2(1,1),0).r,f.x),f.y);
}
// Each bend is a pair of tangent parabolas. A segment stores
// vertex height in X, curvature, vertex Z and its far boundary.
vec4 ribbon(int segment) {
    if (segment == 0) { return vec4(2.939,-0.026875,0.0,6.0); }
    if (segment == 1) { return vec4(1.004,0.026875,12.0,12.0); }
    if (segment == 2) { return vec4(1.004,0.019,12.0,20.0); }
    if (segment == 3) { return vec4(3.436,-0.019,28.0,28.0); }
    if (segment == 4) { return vec4(3.436,-0.009,28.0,38.0); }
    if (segment == 5) { return vec4(1.636,0.009,48.0,48.0); }
    return vec4(1.636,0.000123,48.0,181.0);
}

float trackAxis(float z) {
    int k = int(step(6.0,z)+step(12.0,z)+step(20.0,z)+step(28.0,z)+step(38.0,z)+step(48.0,z));
    vec4 s = ribbon(k);
    return s.x+s.y*sq(z-s.z);
}
float trackGap(float x) {
    return abs(abs(x-1.647)-1.647)-0.926;
}

// Solve each web against the ray, including the turning point
// when the ray enters and leaves the same side between sleepers.
vec3 railHit(vec3 eye, vec3 ray, float groundT) {
    float topT = (eye.y-0.203)/max(0.0001,-ray.y);
    vec3 result = vec3(groundT,0.0,0.0);
    if (topT>=groundT || topT>118.0 || ray.z<0.001) { return result; }
    vec3 top = eye+topT*ray;
    float dist = abs(trackGap(top.x-trackAxis(top.z)));
    if (dist<0.061) { return vec3(topT,1.0,dist); }
    float last = -10.0;
    for (int k = 0;  k<7; k++) {
        vec4 curve = ribbon(k);
        float entry = max(topT,(last-eye.z)/ray.z);
        float leave = min(result.x,(curve.w-eye.z)/ray.z);
        last = curve.w;
        if (leave<=entry) { continue; }
        vec3 p = eye+ray*entry;
        float a = -curve.y*ray.z*ray.z;
        float b = ray.x-2.0*curve.y*ray.z*(p.z-curve.z);
        float c = p.x-curve.x-curve.y*sq(p.z-curve.z);
        float width = (leave-entry)*(abs(b)+abs(a)*(leave-entry))+0.063;
        if (abs(trackGap(c))>width) { continue; }
        for (int j = 0;  j<4; j++) {
            float offset = 3.294*floor(float(j)*0.5)+0.926*(4.0*fract(float(j)*0.5)-1.0);
            float diff = c-offset;
            if (abs(diff)>width) { continue; }
            float rel = diff-0.046*(2.0*step(0.0,diff)-1.0);
            float discr = b*b-4.0*a*rel;
            if (discr<0.0) { continue; }
            float q = -0.5*(b+(2.0*step(0.0,b)-1.0)*sqrt(discr));
            float dt = q/a;
            if (abs(q)>0.0000001 && rel/q>0.0 && (dt<0.0 || rel/q<dt)) { dt = rel/q; }
            if (dt>=0.0 && dt+entry<=leave && dt+entry<result.x) {
                float h = (eye.y+ray.y*(dt+entry)-0.031)/0.172;
                result = vec3(dt+entry,2.0,h);
            }
        }
    }
    return result;
}
vec4 mirror(vec2 uv) {
    ivec2 size = ivec2(textureSize(mirrorTex,0));
    vec2 pos = clamp(uv*vec2(size)-vec2(0.5),vec2(0.0),vec2(size)-vec2(1.0));
    ivec2 i = ivec2(pos);
    ivec2 j = min(i+ivec2(1),size-ivec2(1));
    vec2 f = fract(pos);
    vec4 a = mix(texelFetch(mirrorTex,i,0),texelFetch(mirrorTex,ivec2(j.x,i.y),0),f.x);
    vec4 b = mix(texelFetch(mirrorTex,ivec2(i.x,j.y),0),texelFetch(mirrorTex,j,0),f.x);
    return mix(a,b,f.y);
}

// The rain rings perturb the reflected ray only inside puddles.
vec2 rings(vec2 p, float speed) {
    vec2 id = floor(p);
    float seed = hashCell(id);
    vec2 local = fract(p)-vec2(0.5)-0.347*(vec2(seed,hashCell(id+vec2(33.0,5.0)))-vec2(0.5));
    float r = length(local);
    float age = fract(speed*fract(time)+seed);
    float dr = r-0.319*age;
    float a = sq(sin(3.14159265*age))*(1.0-smoothstep(0.273,0.321,r));
    return local*(a*exp(-137.1*dr*dr)*sin(123.7*dr)/max(0.001,r));
}

vec3 ballast(vec3 p, vec3 ray, float dist, vec3 rail, vec2 uv) {
    float x = p.x-trackAxis(p.z);
    float gap = abs(trackGap(x));
    float offset = min(abs(x),abs(x-3.294));
    float rough = floorAt(p.xz);
    float grit = noise2(p.xz*43.11);
    float stain = noise2(p.xz*2.73);
    float ground = smoothstep(0.931,1.213,offset);
    float flood = smoothstep(0.247,0.471,0.531-1.37*rough+0.317*(stain-0.5)+0.104*(grit-0.5));
    float wave = noise2(p.xz*vec2(11.83,24.81));
    vec2 slope = (vec2(grit,wave)-vec2(0.5))*(0.041+1.931*(1.0-flood));
    slope += (rings(p.xz*1.573,4.0)+0.443*rings(p.zx*2.317,5.0).yx)*flood*motes;
    vec2 off = vec2(slope.x*0.010,slope.y*0.032);
    if (rail.y>0.0) { off *= 0.21; }
    vec4 reflected = mirror(uv+off);
    vec3 refl = reflected.rgb;
    vec3 side = mirror(uv+off*0.38+vec2(0.0,0.001)).rgb;
    refl = mix(refl,side,0.28);
    // Distant glints spread vertically through the wave slopes.
    float reach = smoothstep(14.0,39.0,reflected.w-dist)*flood;
    if (reach>0.011) {
        vec2 dv = vec2(0.0007,0.0031+wave*0.005);
        vec3 spread = mirror(uv+off+dv).rgb+mirror(uv+off-dv).rgb;
        spread += mirror(uv+off+dv*2.37).rgb+mirror(uv+off-dv*2.37).rgb;
        refl = mix(refl,spread*0.223,0.737*reach);
    }
    float fresnel = 0.377+0.831*sq(1.0+ray.y);
    float grain = noise2(p.xz*92.71);
    vec3 dirt = mix(vec3(0.023,0.039,0.057),vec3(0.131,0.073,0.038),stain)*sq(0.247+grain);
    float cracks = abs(fract(p.x*0.97+0.024*wave)-0.5);
    float trough = exp(-51.0*cracks)*ground;
    dirt *= 1.0-0.91*trough;
    float seam = abs(fract(p.z*1.316)-0.5);
    float ties = (1.0-smoothstep(0.121,0.164,seam))*(1.0-smoothstep(1.187,1.33,offset));
    float wood = noise2(p.xz*vec2(3.51,91.0));
    vec3 timber = vec3(0.069,0.031,0.014)*(wood+0.31*grain)+refl*0.063;
    vec3 color = mix(dirt,refl*fresnel,flood*0.77+0.11)*(0.823+0.43*grit);
    if (offset<1.341 && rail.y==0.0) {
        // Damp angular stones around the fastening plates.
        vec2 cell = 21.7*vec2(x,p.z)+vec2(0.63*stain,0.41*wave);
        vec2 uvRock = fract(cell)-vec2(0.5);
        float id = hashCell(floor(cell));
        float edge = max(abs(uvRock.x)+0.53*abs(uvRock.y),abs(uvRock.y)-0.31*uvRock.x);
        float facet = smoothstep(0.531,0.89,id+0.53*uvRock.y+0.11*grain);
        float close = 1.0-smoothstep(9.0,20.0,dist);
        float rock = (1.0-smoothstep(0.329,0.51,edge))*close;
        color = mix(color,vec3(0.071,0.116,0.149)*(0.119+0.671*facet)*grit+refl*0.31,rock*0.87);
    }
    color = mix(color,timber,ties*0.93);
    color *= 0.26+0.74*smoothstep(0.041,0.173,gap);
    float lamp = exp(-0.841*abs(p.z-1.63)-4.23*abs(p.x+0.129));
    color += vec3(2.391,1.103,0.237)*lamp*sq(wave)*(0.12+0.731*flood);
    float foot = max(abs(gap-0.099),0.91*seam);
    float plate = (1.0-smoothstep(0.092,0.111,foot))*ties;
    color = mix(color,vec3(0.043,0.051,0.063)*(0.471+grain)+refl*(0.097+0.171*wave),plate);
    float stud = length(vec2(abs(gap-0.121),0.76*seam));
    color += vec3(0.431,0.513,0.591)*ties*(1.0-smoothstep(0.021,0.037,stud))*(0.08+grain);
    float sideLamp = min(abs(p.x+2.24),abs(p.x-8.51));
    color += vec3(0.39,0.006,0.009)*sq(wave)*exp(-4.9*sideLamp)*(0.29+flood);
    color += vec3(1.68,0.57,0.059)*exp(-1.91*abs(p.x+3.21)-0.69*abs(p.z-2.61))*wave*grain;
    float joint = min(abs(fract(p.x*0.861)-0.5),abs(fract(p.z*0.719)-0.5));
    color *= 1.0-0.931*(1.0-smoothstep(0.003,0.016,joint))*ground*(1.0-0.64*flood);
    if (rail.y == 1.0) {
        float bevel = smoothstep(0.029,0.061,rail.z);
        color = vec3(0.019,0.028,0.031)*(0.46+grain)+refl*(0.61+0.349*bevel);
        color += vec3(0.291,0.631,0.751)*(0.12+1.16*grain*bevel);
    } else if (rail.y>1.0) {
        float rust = smoothstep(0.22,0.731,stain+0.291*(grain-0.5));
        color = mix(vec3(0.006,0.009,0.014),vec3(0.102,0.039,0.014),rust);
        color *= 0.11+0.64*grain+0.48*step(0.83,rail.z);
        color += refl*0.071;
    }
    float left = exp(-7.11*abs(p.x+1.291));
    float right = exp(-3.41*abs(p.x-8.51));
    color += vec3(3.13,0.023,0.037)*left*exp(-0.41*abs(p.z-4.31))*(0.011+sq(wave))*flood;
    float cyan = exp(-7.67*abs(p.x-0.183))*exp(-0.961*abs(p.z-3.031));
    color += vec3(0.06,1.31,1.61)*cyan*sq(grit)*flood;
    float chip = noise2(p.xz*21.7);
    color += vec3(0.111,0.211,0.231)*sq(chip)*sq(grain)*ground;
    color += vec3(0.116,0.317,0.417)*sq(grain)*pow(sat(abs(slope.y)),3.0)*flood;
    color += vec3(0.031,0.89,1.31)*energy*right*grain*sq(wave);
    if (rail.y==1.0) {
        float glint = exp(-118.0*abs(rail.z-0.041));
        vec3 warmth = mix(vec3(1.71,0.391,0.041),vec3(0.074,0.791,1.331),smoothstep(-0.81,0.719,sin(0.931*p.z)));
        color += warmth*glint*(0.241+0.791*wave)*energy;
        color += vec3(1.61,0.031,0.041)*glint*exp(-3.19*abs(p.z-6.3));
    }
    float puddleEdge = 4.0*flood*(1.0-flood);
    color += vec3(0.151,0.31,0.411)*sq(grit)*puddleEdge*ground*grain;
    float border = min(p.x+3.641,9.14-p.x);
    return mix(dirt*0.417,color,smoothstep(-0.068,0.061,border));
}
vec4 column(vec2 uv) {
    ivec2 size = ivec2(textureSize(cloudTex,0));
    vec2 pos = clamp(uv*vec2(size)-vec2(0.5),vec2(0.0),vec2(size)-vec2(1.0));
    ivec2 i = ivec2(pos);
    ivec2 j = min(i+ivec2(1),size-ivec2(1));
    vec2 f = fract(pos);
    vec4 a = mix(texelFetch(cloudTex,i,0),texelFetch(cloudTex,ivec2(j.x,i.y),0),f.x);
    vec4 b = mix(texelFetch(cloudTex,ivec2(i.x,j.y),0),texelFetch(cloudTex,j,0),f.x);
    return mix(a,b,f.y);
}
vec3 air(vec3 eye, vec3 ray, vec3 col, float depth, vec2 uv) {
    vec4 weights = clamp((vec4(depth)-vec4(2.0,9.0,23.0,51.0))/vec4(7.0,14.0,28.0,56.0),vec4(0.0),vec4(1.0));
    float density = dot(column(uv),weights*vec4(0.79,1.13,1.73,0.0));
    float extinction = min(90.0,depth)*(0.0014+0.0067*veil)+density*(0.293+1.271*veil);
    float beam = exp(-6.91*abs(ray.y-0.046));
    vec3 mist = vec3(0.053,0.324,0.486)*(0.207+0.237*beam+0.439*density);
    vec3 color = mix(col,mist,1.0-exp(-extinction));
    for (int j = 0; j<10;j++) {
        float f = float(j);
        float z = 3.61+6.7*floor(f*0.5);
        if (j==0) { continue; }
        vec3 pos = vec3(-2.24+10.75*step(0.25,fract(f*0.5)),1.92,z)-eye;
        float d = length(pos);
        float r = length(pos-ray*d);
        color += vec3(1.03,0.004,0.011)*(exp(-r*15.6)+0.073*exp(-1.91*r))*smoothstep(d-0.591,d-0.014,depth);
    }
    vec3 amber = vec3(-3.361,2.51,4.266)-eye;
    float r = length(amber-ray*length(amber));
    color += vec3(1.33,0.591,0.103)*exp(-7.1*r)*smoothstep(length(amber)-0.36,length(amber)-0.089,depth);
    // Pools of directed light beneath the rain-wet trusses.
    if (ray.y > -0.23) {
        float along = max(0.031,ray.z-1.12461*ray.x);
        float approachT = (12.89-eye.z+1.12461*eye.x)/along;
        vec3 p = eye+ray*approachT;
        float idx = floor((p.x-1.099)/5.316+0.5);
        float edge = max(0.0,abs((p.x-1.099)-idx*5.316)-0.911);
        float lit = smoothstep(approachT-1.3,approachT-0.3,depth)*smoothstep(-1.0,0.0,idx)*(1.0-smoothstep(7.0,9.0,idx));
        float pool = exp(-1.391*edge-0.39*abs(p.y-3.4))*smoothstep(0.0,0.76,4.51-p.y);
        float glow = exp(-6.13*length(vec2(edge,p.y-4.02)));
        color += vec3(0.017,1.39,1.79)*lit*energy*(glow*0.671+pool*(0.043+0.281*density));
    }
    float plume = column(uv).w*smoothstep(11.91,14.61,depth);
    if (ray.x>0.101 && ray.y>0.106) { plume *= smoothstep(41.0,83.0,depth); }
    color = mix(color,vec3(0.313,0.491,0.591)*(0.71+0.38*plume),1.0-exp(-1.37*veil*plume));
    return color;
}
vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float flood = min(180.0,(eye.y-0.031)/max(0.0001,-ray.y));
    vec3 rail = railHit(eye,ray,flood);
    vec3 hit = trace(eye,ray,0,0.0,rail.x,ivec2(0));
    float depth = hit.x;
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (hit.y>=0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (depth<180.0) {
        color = ballast(p,ray,depth,rail,uv);
    } else {
        color = horizon(eye,ray,t);
    }
    return vec4(air(eye,ray,color,depth,uv),depth);
}

void main() { fragColor = draw(v_texCoord); }

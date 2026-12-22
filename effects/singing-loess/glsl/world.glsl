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
uniform float suspension;
uniform float striation;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
uniform highp sampler2D wallsTex;
uniform highp sampler2D ribsTex;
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

float passage(float z) {
    float a = 0.25*z+6.28318530718*fract(time);
    return 0.611*sin(2.0*a)+0.321*sin(3.0*a+0.713)+0.157*sin(5.0*a-0.617);
}

vec3 camera() {
    float phase = 6.28318530718*fract(time);
    float z = 0.571+0.397*(approach-0.5);
    float x = mix(passage(z),passage(5.37),0.433)+0.25*(travel-0.5)+0.109*sin(3.0*phase);
    return vec3(x,1.041+0.56*altitude+0.079*cos(3.0*phase),z);
}

vec3 viewRay(vec2 uv) {
    vec3 eye = camera();
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.31);
    float phase = 6.28318530718*fract(time);
    film = turn(film,-0.029*sin(2.0*phase+0.58));
    vec2 yz = turn(vec2(film.y,0.937),-0.013-0.041*sin(3.0*phase));
    float turnAngle = 0.201*(passage(5.37)-eye.x)-0.047+0.019*sin(phase);
    vec2 xz = turn(vec2(film.x,yz.y),turnAngle);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec2 shaftBase() {
    return vec2(passage(5.37)+0.923,5.37);
}

vec2 shaft(vec3 p) {
    return p.xz-vec2(0.197,-0.137)*p.y-shaftBase();
}

vec3 sun() { return normalize(vec3(0.197,1.0,-0.137)); }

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

vec2 cutCrystal(vec3 o, vec3 d, vec3 ext) {
    vec2 span = clipSlabs(o,d,ext,vec2(-4096.0,4096.0));
    if (span.y<=max(span.x,0.0)) { return span; }
    vec3 face = vec3(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.042+o.z*0.028);
    vec3 rate = vec3(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.042+d.z*0.028);
    vec3 halfSize = vec3(vec2(0.55*ext.x+0.74*ext.z),ext.y-0.12*ext.y);
    return clipSlabs(face,rate,halfSize,span);
}

vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = reciprocal(ray);
    for (int g = 0; g < 7; g++) {
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 t0g = (lo.xyz-eye)*inv;
        vec3 t1g = (hi.xyz-eye)*inv;
        vec3 entry = min(t0g,t1g);
        vec3 exitT = max(t0g,t1g);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {
            vec3 rel = eye-texelFetch(poseTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(poseTex,ivec2(1,i),0);
            if (u.w<0.00001) { continue; }
            vec4 v = texelFetch(poseTex,ivec2(2,i),0);
            vec4 w = texelFetch(poseTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 extent = vec3(u.w,v.w,w.w);
            vec2 span = cutCrystal(o,d,extent);
            float nearT = span.x;
            float farT = span.y;
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}
float transmission(vec3 p) {
    vec2 xy = (p.xz-p.y*sun().xz/sun().y)/0.037+vec2(255.5,31.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    ivec2 base = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec4 z = vec4(texelFetch(solarTex,base,0).x,texelFetch(solarTex,base+ivec2(1,0),0).x,
                  texelFetch(solarTex,base+ivec2(0,1),0).x,texelFetch(solarTex,base+ivec2(1,1),0).x);
    vec4 amount = smoothstep(vec4(-0.011),vec4(0.071),vec4(p.y)-z+vec4(0.039));
    float light = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    float border = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}

float floorAt(vec2 p) {
    vec2 pixel = clamp(p/0.084+vec2(319.5,85.5),vec2(0.0),vec2(638.999,510.999));
    ivec2 i = ivec2(floor(pixel));
    vec2 f = fract(pixel);
    return mix(mix(texelFetch(landTex,i,0).r,texelFetch(landTex,i+ivec2(1,0),0).r,f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0).r,texelFetch(landTex,i+ivec2(1,1),0).r,f.x),f.y);
}

// Along a ray each bilinear ledge is quadratic. Solve for its
// earliest entry, including rays tangent to the lip of a fold.
float entryAt(vec4 h, vec2 a, vec2 b, float x, float dx, float side) {
    vec2 grad = h.yz-vec2(h.x);
    float crossTerm = h.w+h.x-h.y-h.z;
    float c = side*(x-h.x-dot(grad,a)-crossTerm*a.x*a.y);
    if (c<=0.0) { return 0.0; }
    float slope = side*(dot(grad+crossTerm*a.yx,b)-dx);
    float curve = -side*crossTerm*b.x*b.y;
    float disc = slope*slope-4.0*c*curve;
    if (disc<0.0) { return 2.0; }
    float den = slope+sqrt(disc);
    if (den<2.0*c) { return 2.0; }
    return (2.0*c)/den;
}

// Only the interval below the tallest crest and above the lowest
// hollow can hit the sand. Solve the bilinear tile there as for rock.
float terrain(vec3 eye, vec3 ray, float limit) {
    if (ray.y>=-0.000001) { return 180.0; }
    float start = (0.249-eye.y)/ray.y;
    float stopT = min(min(limit,38.0),(0.081-eye.y)/ray.y);
    if (start>=stopT) { return 180.0; }
    vec2 q = (eye.xz+start*ray.xz)/0.084+vec2(319.5,85.5);
    vec2 v = ray.xz/0.084;
    vec2 positive = step(vec2(0.0),v);
    vec2 side = 2.0*positive-vec2(1.0);
    vec2 stride = vec2(1.0)/max(abs(v),vec2(0.0000001));
    vec2 edges = abs(positive-fract(q))*stride;
    vec2 cell = floor(q);
    float offset = 0.0;
    for (int i = 0; i<136; i++) {
        if (cell.x<0.0 || cell.y<0.0 || cell.x>=639.0 || cell.y>=511.0) { break; }
        float endT = min(min(edges.x,edges.y),stopT-start);
        ivec2 id = ivec2(cell);
        vec4 h = vec4(texelFetch(landTex,id,0).r,texelFetch(landTex,id+ivec2(1,0),0).r,
                      texelFetch(landTex,id+ivec2(0,1),0).r,texelFetch(landTex,id+ivec2(1),0).r);
        float dt = endT-offset;
        float root = entryAt(h,q-cell+offset*v,dt*v,0.249+offset*ray.y,dt*ray.y,1.0);
        if (root<=1.0) { return start+offset+dt*root; }
        if (endT>=stopT-start) { break; }
        if (edges.x<=edges.y) { edges.x += stride.x; cell.x += side.x; }
        else { edges.y += stride.y; cell.y += side.y; }
        offset = endT;
    }
    return 180.0;
}

vec2 crossRib(vec3 point, vec3 ray, float span, vec2 mask) {
    vec2 uv = point.zy*20.0;
    vec2 v = ray.zy*20.0;
    vec2 positive = step(vec2(0.0),v);
    vec2 side = 2.0*positive-vec2(1.0);
    vec2 stride = vec2(1.0)/max(abs(v),vec2(0.0000001));
    vec2 edge = abs(positive-fract(uv))*stride;
    vec2 cell = floor(uv);
    float start = 0.0;
    for (int i = 0; i<20; i++) {
        float endT = min(min(edge.x,edge.y),span);
        float dt = max(0.0,endT-start);
        if (cell.y<0.0 || cell.x<0.0 || cell.y>=192.0 || cell.x>=640.0) { break; }
        ivec2 index = ivec2(cell);
        vec2 h0 = texelFetch(wallsTex,index,0).xy;
        vec2 h1 = texelFetch(wallsTex,index+ivec2(1,0),0).xy;
        vec2 h2 = texelFetch(wallsTex,index+ivec2(0,1),0).xy;
        vec2 h3 = texelFetch(wallsTex,index+ivec2(1),0).xy;
        vec2 a = uv-cell+start*v;
        vec2 b = dt*v;
        float x = point.x+start*ray.x;
        float dx = dt*ray.x;
        float l = 2.0;
        float r = 2.0;
        if (mask.x>0.0) { l = entryAt(vec4(h0.x,h1.x,h2.x,h3.x),a,b,x,dx,1.0); }
        if (mask.y>0.0) { r = entryAt(vec4(h0.y,h1.y,h2.y,h3.y),a,b,x,dx,-1.0); }
        if (min(l,r)<=1.0) { return vec2(start+dt*min(l,r),2.0*step(l,r)-1.0); }
        if (endT>=span) { break; }
        if (edge.x<=edge.y) { edge.x += stride.x; cell.x += side.x; }
        else { edge.y += stride.y; cell.y += side.y; }
        start = endT;
    }
    return vec2(180.0,0.0);
}

vec2 wallDepth(vec3 eye, vec3 ray, float limit) {
    vec2 q = eye.zy*2.5;
    vec2 v = ray.zy*2.5;
    vec2 positive = step(vec2(0.0),v);
    vec2 side = 2.0*positive-vec2(1.0);
    vec2 stride = vec2(1.0)/max(abs(v),vec2(0.0000001));
    vec2 edges = abs(positive-fract(q))*stride;
    vec2 cell = floor(q);
    float start = 0.0;
    for (int i = 0; i<106; i++) {
        if (cell.y<0.0 || cell.y>=24.0 || cell.x>=80.0 || cell.x<0.0 || start>=limit) { break; }
        float endT = min(min(edges.x,edges.y),limit);
        vec2 bounds = texelFetch(ribsTex,ivec2(cell),0).xy;
        vec2 interval = vec2(eye.x)+vec2(start,endT)*ray.x;
        float lo = min(interval.x,interval.y);
        float hi = max(interval.x,interval.y);
        vec2 mask = vec2(step(lo,bounds.x+0.0001),step(bounds.y-0.0001,hi));
        if (mask.x+mask.y>0.0) {
            vec2 hit = crossRib(eye+start*ray,ray,endT-start,mask);
            if (hit.x<100.0) { return vec2(start+hit.x,hit.y); }
        }
        if (edges.x<=edges.y) { edges.x += stride.x; cell.x += side.x; }
        else { edges.y += stride.y; cell.y += side.y; }
        start = endT;
    }
    return vec2(180.0,0.0);
}

vec2 cliff(vec2 zy) {
    vec2 p = clamp(zy*20.0,vec2(0.0),vec2(639.999,191.999));
    ivec2 i = ivec2(p);
    vec2 f = fract(p);
    vec2 a = mix(texelFetch(wallsTex,i,0).xy,texelFetch(wallsTex,i+ivec2(1,0),0).xy,f.x);
    vec2 b = mix(texelFetch(wallsTex,i+ivec2(0,1),0).xy,texelFetch(wallsTex,i+ivec2(1),0).xy,f.x);
    return mix(a,b,f.y);
}

float canyon(vec3 p) {
    vec2 d = cliff(p.zy);
    return min(p.x-d.x,d.y-p.x);
}

float slNoise2PY(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    float y0 = i.y - repY * floor(i.y / repY);
    float y1 = (i.y + 1.0) - repY * floor((i.y + 1.0) / repY);
    return mix(
        mix(hashCell(vec2(i.x, y0)), hashCell(vec2(i.x + 1.0, y0)), u.x),
        mix(hashCell(vec2(i.x, y1)), hashCell(vec2(i.x + 1.0, y1)), u.x),
        u.y
    );
}

// Bent bedding planes intersect the exposed face. Their displacement
// gradient lies in the tangent plane, including under a hanging shelf.
vec3 sandstone(vec3 p, vec3 ray, float dist, float side, float t) {
    vec2 d = vec2(0.031,0.0);
    float nearEye = smoothstep(1.37,5.73,dist);
    float dy = canyon(p+d.yxy)-canyon(p-d.yxy);
    float dz = canyon(p+d.yyx)-canyon(p-d.yyx);
    vec3 n = normalize(vec3(0.062*side,dy,dz));
    float scale = dist/min(resolution.y,resolution.x*1.31);
    float cone = scale/max(0.12,abs(dot(n,ray)));
    float a = p.z*0.25+t;
    float y = p.y;
    float axis = y+0.117*side*p.x;
    float ph = 4.0*a+axis*0.93;
    vec2 q = vec2(p.x+3.81*sin(a),axis+3.81*cos(a));
    float weather = noise2(q*2.37)+0.39*noise2(q*4.77);
    float pinch = 0.187*sin(ph)+0.087*sin(7.0*a-1.41*axis);
    float v = axis+0.79*pinch+0.029*weather;
    float roll = a*2.0+0.19*axis;
    float grainAxis = 0.617*p.x+2.13*sin(roll)+0.291*cos(3.0*a);
    float warpY = 1.0+0.79*(0.174*cos(ph)-0.123*cos(7.0*a-1.41*axis));
    vec3 grad = vec3(side*0.117*warpY,warpY,0.79*(0.187*cos(ph)+0.152*cos(7.0*a-1.41*axis)));
    vec3 across = grad-n*dot(grad,n);
    float width = cone*max(0.19,length(across));
    float field = 0.79*noise2(vec2(0.261*grainAxis,v*5.11))+0.21*weather;
    float plane = 2.0*field-1.0;
    float broad = noise2(vec2(v*9.7,0.27*grainAxis));
    float bed = v*18.73+0.319*field+0.179*broad;
    float edge = 2.0*noise2(vec2(0.431*grainAxis,bed))-1.0;
    float cut = 1.0-smoothstep(0.023,0.107,width);
    float fine = 1.0-smoothstep(0.006,0.031,width);
    float hair = 1.0-smoothstep(0.0017,0.0117,width);
    float micro = noise2(vec2(1.31*grainAxis,v*103.0));
    float fineBed = 2.0*noise2(vec2(0.93*grainAxis,bed*3.913+0.27*edge))-1.0;
    float wire = 2.0*noise2(vec2(1.47*grainAxis,bed*10.47+0.61*micro))-1.0;
    float grainA = noise2(vec2(47.19*grainAxis,117.0*v+0.47*micro));
    float grainB = noise2(vec2(17.371*grainAxis,167.0*v+0.73*grainA));
    float grit = (0.57*grainA+0.43*grainB-0.5)*(1.0-smoothstep(0.0031,0.023,cone));
    float flake = 0.21*edge*cut+0.39*fine*fineBed+0.57*hair*wire;
    // Bedding follows the fold. Fine chips break across it along
    // two oblique planes so a close view still resolves sandy mineral.
    vec2 facet = vec2(0.91*p.x+3.17*sin(a)-0.371*y,0.331*p.x+0.81*y-3.13*cos(a));
    float planeZ = a*(3761.0/6.28318530718);
    float zp = floor(planeZ);
    float zn = zp+1.0;
    vec2 xy = vec2(0.93*p.x+0.37*y,0.93*y-0.37*p.x)*171.37;
    vec2 strideZ = vec2(17.0,-11.0);
    float g0 = noise2(xy+strideZ*(zp-3761.0*floor(zp/3761.0)));
    float g1 = noise2(xy+strideZ*(zn-3761.0*floor(zn/3761.0)));
    float pin = mix(g0,g1,smoothstep(0.0,1.0,fract(planeZ)));
    float sand = noise2(vec2(facet.y+0.39*facet.x,facet.x-0.39*facet.y)*223.1);
    float fiss = noise2(vec2(facet.x*37.0+pin,bed*14.71+0.73*sand));
    float skin = (1.0-smoothstep(2.13,5.39,dist))*(1.0-smoothstep(0.0023,0.013,scale));
    float gritHigh = (1.091*pin+0.371*sand+0.61*fiss-1.036)*skin;
    float torn = 0.367*gritHigh+0.117*grit;
    vec3 normal = normalize(n+across*((0.277+0.529*striation)*flake+torn));
    float occlusion = sat(canyon(p+n*0.491)/0.491);
    float shell = sat(0.339+0.317*plane+0.431*broad+0.17*edge*cut);
    float slope = sat(normal.y*0.981+0.13);
    float rind = sat(0.57+0.47*flake+0.411*grit);
    float ka = 0.49+0.511*weather;
    vec3 oxide = mix(vec3(0.137,0.014,0.006),vec3(0.71,0.157,0.073),shell);
    vec3 facing = mix(vec3(0.78,0.327,0.196),vec3(1.17,0.317,0.073),smoothstep(1.7,7.37,p.z));
    float pocket = exp(-1.39*abs(shaft(p).y));
    float bounce = smoothstep(1.37,9.1,dist);
    float sunlit = pow(sat(0.81*dot(normal,sun())+0.138),2.0);
    float foot = exp(-0.73*y);
    vec3 lower = vec3(1.11,0.117,0.021)*(0.031+0.311*bounce)*sat(0.211-0.771*normal.y);
    vec3 col = oxide*(0.147+0.39*slope+0.17*bounce);
    col += facing*(0.37+0.59*shell)*(0.19*slope+sunlit*(0.119+0.79*pocket));
    col += vec3(0.117,0.027,0.004)*bounce*(0.19+0.67*shell)*occlusion;
    col += lower*ka+vec3(0.91,0.273,0.062)*foot*(0.019+0.121*pocket);
    col *= (0.41+0.59*occlusion)*(0.47+0.79*rind+0.43*grit);
    float layers = 0.31*cut*edge+0.417*micro*fine+0.39*flake;
    col *= 0.71+striation*mix(0.231,layers,0.53+0.47*nearEye)+0.21*ka;
    float rim = sq(1.0-abs(dot(n,ray)));
    col += vec3(2.19,0.723,0.29)*rim*(0.009+pocket*0.191)*sat(0.53+normal.y);
    float stepLight = exp(-sq((p.z-7.41+0.7*p.y+0.24*p.x)*1.9));
    float wet = smoothstep(0.17,0.913,dist*0.151);
    float broken = noise2(vec2(0.71*grainAxis,bed*1.91));
    float scratch = 1.0-smoothstep(0.01,0.13+2.0*width,abs(micro-0.43));
    col *= (0.619+0.41*nearEye)*(0.619+0.49*broken+0.37*grit+0.137*hair*scratch);
    float ledge = smoothstep(0.21,0.791,normal.y+0.39*flake);
    float bounceWall = sat(0.491-0.79*normal.z);
    float furnace = exp(-sq((p.z-9.73+0.51*y)*0.49));
    float beam = exp(-0.731*dot(shaft(p),shaft(p)));
    col *= 0.67+0.89*sq(bounceWall);
    col += vec3(0.437,0.159,0.091)*(0.17+0.219*bounceWall)*ledge*(1.0-nearEye)*(0.379+broken);
    col += vec3(2.17,0.517,0.139)*furnace*sq(sat(0.33+normal.y))*(0.3+0.71*shell);
    col += vec3(2.47,1.71,0.97)*beam*beam*(0.39+0.67*ledge);
    col += vec3(3.17,1.39,0.59)*smoothstep(2.91,4.31,y)*beam*beam*beam;
    col += vec3(1.71,0.371,0.057)*wet*(0.037+0.77*stepLight)*sat(0.19+dot(normal,sun()))*(0.31+0.83*broad);
    col += vec3(0.063,0.015,0.009)*(1.0-nearEye)*(0.63+0.17*shell+0.37*grit+0.37*flake)*occlusion;
    float sandFill = smoothstep(0.31,0.82,skin);
    col += vec3(0.099,0.027,0.013)*sandFill*sq(sat(0.73+normal.y))*sq(0.31+fiss);
    float deep = smoothstep(8.7,12.3,p.z+0.69*y);
    col += vec3(2.19,0.551,0.13)*deep*(0.033+0.79*ledge+0.39*rim);
    col *= 1.0+0.711*gritHigh+0.17*(edge+flake)*beam;
    return max(col,vec3(0.0001));
}

// The light footprint on the dune shares the axis of the suspended column.
vec3 duneFloor(vec3 p, vec3 ray, float t, float sunlit) {
    vec2 d = vec2(0.075, 0.0);
    vec3 norm = normalize(vec3(floorAt(p.xz - d) - floorAt(p.xz + d), 0.150, floorAt(p.xz - d.yx) - floorAt(p.xz + d.yx)));
    float u = 0.25 * p.z + t;
    vec2 sand = vec2(p.x + 1.45 * cos(u), 3.6 * sin(u));
    float ripple = 0.5 + 0.5 * sin(u * 67.0 + p.x * 4.8 + fbm(sand * 0.97) * 7.1);
    float fineGrain = fbm(sand * 18.0);

    // Split the footprint where shelves occlude the aperture.
    vec2 s = shaft(p);
    float w = s.y+0.373*s.x+0.097*sin(6.07*s.x+1.71*sin(t))+0.11*fineGrain;
    float crossCut = w+0.131*sin(2.71*s.x+0.23*sin(t));
    float scallop = 0.167*sin(w*8.37+s.x)+0.087*sin(s.y*13.0+1.47*s.x);
    float spotA = 0.515*(length(vec2(crossCut*1.89,0.863*(s.x+0.171)+scallop))-1.0);
    float curve = s.y-3.43-0.373*p.x+0.14*sin(p.x*7.1);
    float spotB = 0.301*(length(vec2(3.27*curve,0.713*(s.x+0.341)+0.41*curve))-1.0);
    float pinch = 0.041*noise2(sand*17.0)+0.27*noise2(sand*1.73);
    float cut = min(spotA,spotB*1.31)+pinch-0.087;
    float sunPool = (1.0-smoothstep(-0.093,0.061,cut))*sunlit;
    float sandAO = smoothstep(0.0,0.97,canyon(p));
    float shade = 0.097+0.143*sandAO+0.571*exp(-1.731*max(0.0,spotA));
    vec3 sandLight = vec3(0.97,0.349,0.109)*shade*(0.67+0.271*sq(ripple));
    sandLight += vec3(3.791,1.57,0.513)*(sunPool+0.091*exp(-abs(cut)*3.19));
    float coarse = noise2(sand*73.0);
    float grains = smoothstep(0.67,0.91,coarse);
    return sandLight*(0.277+0.679*fineGrain+0.29*dot(norm,sun())+0.211*coarse-0.217*grains);
}

vec3 objectLight(vec3 p, vec3 ray, vec3 hit, float t, float sunlit) {

    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex,ivec2(0,i),0);
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 rel = p-origin.xyz;
    vec3 q = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    vec3 size = vec3(u.w,v.w,w.w);
    vec3 st = q/size;
    float key = origin.w;

    vec3 edge = size-abs(q);
    vec3 normal = u.xyz*(2.0*step(0.0,q.x)-1.0);
    if (edge.y < edge.x) { normal = v.xyz*(2.0*step(0.0,q.y)-1.0); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*(2.0*step(0.0,q.z)-1.0); }

    float cut = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*(2.0*step(0.0,q.x)-1.0)*u.xyz+(2.0*step(0.0,q.z)-1.0)*w.xyz);
    }
    float tip = q.y+q.x*0.042+q.z*0.028;
    if (size.y-0.12*size.y-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = (2.0*step(0.0,tip)-1.0)*normalize(v.xyz+0.042*u.xyz+0.028*w.xyz);
    }

    float facing = abs(dot(ray,normal));
    float diffuse = sat(dot(normal,sun()));
    float fresnel = sq(sq(1.0-facing));
    float spec = max(0.0,dot(reflect(ray,normal),sun()));
    float anchor = sat((p.y-floorAt(p.xz))*1.7);

    vec2 face = vec2(q.x+0.69*q.z,q.y+0.42*q.z);
    float vein = fbm(face*vec2(4.1,2.0)+vec2(key*11.0));
    float grain = fbm(face*vec2(23.0,16.0)+vec2(vein*2.7));
    float light = (0.21+0.83*diffuse*sunlit)*(0.41+0.59*anchor);
    float rim = 0.13+0.87*fresnel;
    float rhythm = 0.5+0.5*cos(t*2.0+key*5.0-1.4*p.y);
    vec3 base = mix(vec3(0.11576,0.02965,0.03106),vec3(1.10816,0.40651,0.10024),smoothstep(0.27,0.71,vein));
    vec3 color = base*light*(0.29+1.12*grain);

    float beds = sin(58.0*p.y+vein*19.0+3.0*grain);
    float fractures = smoothstep(0.34,0.52,abs(vein+grain*0.43-0.62));
    float flake = smoothstep(0.1,0.86,grain+0.12*beds);
    color *= 0.51+0.87*flake+0.43*fractures;
    color += vec3(2.2,1.96706,1.30275)*(0.18+0.72*sunlit)*rim*sq(grain)*0.59;
    color += vec3(1.10816,0.40651,0.10024)*sat(normal.y)*flake*sunlit;

    float band = sin(4.1*p.y+0.61*grain+1.7*vein);
    color = mix(color,color*vec3(2.2,1.14,0.68),0.5+0.5*band);
    color += vec3(2.2,1.96706,1.30275)*(0.8+grain)*exp(-41.0*abs(band))*rim;

    return color*(0.23+0.77*anchor);

}

// Intersect the light column in its own skewed coordinates and
// clip the integration to the nearest visible surface.
vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {
    float air = 1.0-exp(-0.013*min(depth,31.0)*(0.23+veil));
    vec3 outCol = mix(col,vec3(1.19,0.37,0.17),air);
    vec2 v = (ray.xz-ray.y*vec2(0.197,-0.137))*vec2(4.91,3.71);
    vec2 u = shaft(eye)*vec2(4.91,3.71);
    float inv = 1.0/max(0.00001,dot(v,v));
    float mid = -dot(u,v)*inv;
    vec2 delta = u+v*mid;
    float radius = 5.71-dot(delta,delta);
    if (radius<=0.0) { return outCol; }
    float halfLen = sqrt(radius*inv);
    float a = max(0.0,mid-halfLen);
    float b = min(depth,mid+halfLen);
    if (b<=a) { return outCol; }
    float sum = 0.0;
    for (int j = 0; j<8; j++) {
        float d = mix(a,b,(float(j)+0.427+offset*0.146)/8.0);
        vec3 p = eye+ray*d;
        vec2 pos = u+v*d;
        float fog = exp(-dot(pos,pos));
        float dust = slNoise2PY(vec2(11.7*pos.x,p.y*14.0+fract(time)*16.0),16.0);
        float shadows = transmission(p);
        sum += fog*(0.309+0.713*sq(dust))*(0.29+0.71*shadows);
    }
    vec3 focusP = eye+ray*mid;
    float grains = slNoise2PY(vec2(delta.x*53.1,focusP.y*111.0+fract(time)*47.0),47.0);
    float falls = slNoise2PY(vec2(delta.x*119.0,focusP.y*73.0+fract(time)*67.0),67.0);
    float glint = 0.57*pow(grains,13.0)+0.39*pow(falls,9.0);
    float lift = glint*exp(-0.63*dot(delta,delta))*motes*smoothstep(0.0,0.191,b-a);
    return outCol+vec3(3.37,2.11,1.17)*(sum*(b-a)*0.167*(0.23+veil)+lift);
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec3 hit = trace(eye,ray,180.0);
    vec2 cliffHit = wallDepth(eye,ray,hit.x);
    float landT = terrain(eye,ray,min(hit.x,cliffHit.x));
    float wall = cliffHit.x;
    float depth = min(wall,min(hit.x,landT));
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (wall < min(hit.x,landT)) {
        color = sandstone(p,ray,wall,cliffHit.y,t);
    } else if (landT < hit.x) {
        color = duneFloor(p,ray,t,transmission(p));
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else {
        color = vec3(9.1,6.3,3.1);
    }
    float dither = hashCell(floor(uv*resolution));
    return vec4(mist(eye,ray,color,depth,t,dither),depth);
}

void main() { fragColor = draw(v_texCoord); }

#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float sway;
uniform float altitude;
uniform float lanterns;
uniform float twilight;
uniform float ripples;
uniform float mist;
uniform float windows;
uniform highp sampler2D vaporTex;
uniform highp sampler2D wavesTex;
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
    for (int i = 0; i < 4; i++) {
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

float phase() { return 6.28318531*fract(time); }
float repeatAt(float x,float period) { return x-period*floor(x/period); }
float centerAt(float x,float period) { return x-period*floor(x/period+0.5); }

float bridgeZ(float z) { return centerAt(z-16.5,24.0); }

vec3 camera() {
    float t = phase();
    return vec3(1.39*(sway-0.5)+0.109*sin(t),1.421+0.49*(altitude-0.5)+0.035*sin(2.0*t),24.0*fract(travel));
}
vec3 viewRay(vec2 uv) {
    vec3 eye = camera();
    vec2 plane = turn((uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.28),0.008*sin(phase()+0.32));
    vec3 fwd = normalize(vec3(-eye.x*0.709,0.379+0.23*(altitude-0.5),18.0));
    vec3 right = normalize(cross(vec3(0.0,1.0,0.0),fwd));
    return normalize(fwd*0.977+right*plane.x+cross(fwd,right)*plane.y);
}
vec2 volumeAt(vec3 p) {
    vec3 q = min(fract(p)*64.0,vec3(63.99991));
    float z = floor(q.z);
    vec2 tile = vec2(z-8.0*floor(z/8.0),floor(z/8.0));
    vec2 coord = q.xy+tile*65.0;
    ivec2 i = ivec2(coord);
    vec2 u = fract(coord);
    vec4 a = mix(texelFetch(vaporTex,i,0),texelFetch(vaporTex,i+ivec2(1,0),0),u.x);
    vec4 b = mix(texelFetch(vaporTex,i+ivec2(0,1),0),texelFetch(vaporTex,i+ivec2(1,1),0),u.x);
    vec4 f = mix(a,b,u.y);
    return mix(f.xz,f.yw,fract(q.z));
}
// Trace the actual ripple mesh on a periodic grid. The vertical bracket
// bounds the crest, so steep rays traverse very few cells.
vec3 water(vec3 eye, vec3 rd) {
    if (rd.y>=-0.017) { return vec3(129.0,0.0,0.0); }
    vec2 g = eye.xz*vec2(25.6,21.33333333)+vec2(128.0,0.0);
    vec2 v = rd.xz*vec2(25.6,21.33333333);
    vec2 dir = step(vec2(0.0),v);
    vec2 inv = (2.0*dir-vec2(1.0))/max(abs(v),vec2(0.0000001));
    float height = 0.0291*(0.089+0.574*ripples);
    float enter = (eye.y-height)/(-rd.y);
    float endT = min(79.0,(eye.y+height)/(-rd.y));
    for (int k = 0; k<81; k++) {
        if (enter>=endT) { break; }
        vec2 tile = floor(g+v*(enter+0.000013));
        if (tile.x<0.0 || tile.x>=256.0) { break; }
        vec2 leave = (tile+dir-g)*inv;
        float next = min(leave.x,leave.y);
        ivec2 i = ivec2(int(tile.x),int(repeatAt(tile.y,512.0)));
        ivec2 j = ivec2(i.x,int(repeatAt(tile.y+1.0,512.0)));
        vec3 a = texelFetch(wavesTex,i,0).xyz;
        vec3 b = texelFetch(wavesTex,i+ivec2(1,0),0).xyz;
        vec3 c = texelFetch(wavesTex,j,0).xyz;
        vec3 d = texelFetch(wavesTex,j+ivec2(1,0),0).xyz;
        vec2 u = g+v*enter-tile;
        float mixed = a.x-b.x-c.x+d.x;
        vec2 slope = vec2(b.x-a.x,c.x-a.x);
        float gap = eye.y+rd.y*enter-a.x-dot(u,slope)-mixed*u.x*u.y;
        float speed = rd.y-dot(v,slope)-mixed*dot(u,v.yx);
        float det = sq(speed)+4.0*mixed*v.x*v.y*gap;
        if (det>=0.0 || gap<=0.0) {
            float stepT = max(0.0,2.0*gap)/max(0.00000001,sqrt(max(0.0,det))-speed);
            if (enter+stepT<=next) {
                vec2 h = u+v*stepT;
                vec2 n = mix(mix(a.yz,b.yz,h.x),mix(c.yz,d.yz,h.x),h.y);
                return vec3(enter+stepT,n);
            }
        }
        enter = max(enter+0.000012,next);
    }
    return vec3(129.0,0.0,0.0);
}
// Each primitive returns ray distance, material, local face and object key.
vec3 safeInv(vec3 ray) {
    return (step(vec3(0.0),ray)*2.0-vec3(1.0))/max(abs(ray),vec3(0.0000001));
}
vec3 slabs(vec3 o,vec3 inv,vec3 center,vec3 radii) {
    vec3 mid = (center-o)*inv;
    vec3 ext = abs(inv)*radii;
    vec3 a = mid-ext;
    vec3 b = mid+ext;
    float lo = max(a.x,max(a.y,a.z));
    float side = 1.0-2.0*step(0.0,inv.x);
    if (lo==a.y) { side = 2.0-4.0*step(0.0,inv.y); }
    if (lo==a.z) { side = 3.0-6.0*step(0.0,inv.z); }
    return vec3(lo,min(b.x,min(b.y,b.z)),side);
}
vec4 box(vec3 o,vec3 inv,vec3 center,vec3 radii,float mat,float key,vec4 hit) {
    vec3 band = slabs(o,inv,center,radii);
    if (band.x>0.00001 && band.x<min(band.y,hit.x)) { return vec4(band.x,mat,band.z,key); }
    return hit;
}
vec3 norm(float face) {
    float side = step(0.0,face)*2.0-1.0;
    if (abs(face)==1.0) { return vec3(side,0.0,0.0); }
    if (abs(face)==2.0) { return vec3(0.0,side,0.0); }
    return vec3(0.0,0.0,side);
}
vec2 ellipse(vec3 local, vec3 rd, vec3 radii) {
    vec3 o = local/radii;
    vec3 d = rd/radii;
    float k = dot(d,d);
    float a = -dot(d,o)/k;
    vec3 p = o+d*a;
    float det = (1.0-dot(p,p))/k;
    if (det<=0.0) { return vec2(129.0,-1.0); }
    float r = sqrt(det);
    return vec2(a-r,a+r);
}
float moduleAt(float z) { return floor((z-1.5)/6.0); }
float bayCenter(float index) { return 4.5+6.0*index; }
float bayType(float index) { return repeatAt(index,4.0); }
float style(float index,float side) { return hashCell(vec2(bayType(index),side)); }
float upperFloor(float index,float side) {
    return 5.39+1.381*style(index,side)+0.47*step(0.01,bayType(index))+side*(0.437-0.311*bayType(index));
}
float deck(float index) {
    if (bayType(index)==1.0) { return 1.0; }
    return 0.0;
}
float sideOf(float x) { return 2.0*step(0.0,x)-1.0; }

// Intersect the bridge and parapet as a pitched extrusion with a
// cylindrical opening. A ray inside the arch meets the far intrados.
vec4 vault(vec3 o,vec3 rd,vec3 inv,vec4 hit,float layer) {
    float extra = 0.093*layer;
    vec3 band = slabs(o,inv,vec3(0.0,1.926,0.0),vec3(5.41,2.171,1.063+extra));
    if (band.y<=max(0.0,band.x) || band.x>=hit.x) { return hit; }
    float top = 4.098+extra;
    float face = band.z;
    float lo = band.x;
    float hi = band.y;
    for (int j = 0; j<2; j++) {
        float side = float(j)*2.0-1.0;
        float d = rd.y+0.311*side*rd.x;
        float h = top+0.231-o.y-0.311*side*o.x;
        if (abs(d)<0.0000001) {
            if (h<0.0) { return hit; }
        } else if (d<0.0) {
            if (h/d>lo) { lo = h/d; face = 2.0; }
        } else { hi = min(hi,h/d); }
    }
    if (lo>=hi) { return hit; }
    vec2 p = o.xy-vec2(0.0,-0.12);
    float d2 = max(0.0000001,dot(rd.xy,rd.xy));
    float k = -dot(p,rd.xy)/d2;
    vec2 q = p+k*rd.xy;
    float det = (sq(2.941+0.531*layer)-dot(q,q))/d2;
    float t = max(0.00001,lo);
    if (det>0.0 && abs(t-k)<sqrt(det)) {
        t = k+sqrt(det);
        face = 4.0;
    }
    if (t<hi && t<hit.x && t>0.00001) { return vec4(t,10.0,face,layer); }
    return hit;
}
vec4 bridge(vec3 ro,vec3 rd,vec3 inv,vec4 hit) {
    float dist = 16.5+24.0*floor((ro.z-16.5+22.42)/24.0)-ro.z;
    vec4 best = hit;
    for (int i = 0; i<4; i++) {
        float z = dist+24.0*float(i);
        if (z-1.56>=best.x*rd.z || z>79.0) { break; }
        if (z< -1.56) { continue; }
        vec3 o = vec3(ro.x,ro.y,-z);
        vec3 mid = o+z*rd*inv.z;
        if (mid.y>5.87 || abs(mid.x)>7.6) { continue; }
        best = vault(o,rd,inv,best,0.0);
        best = vault(o,rd,inv,best,1.0);
        if (mid.y>2.1 && mid.y<5.84) {
            for (int j = 0; j<7; j++) {
                float x = (float(j)-3.0)*1.31;
                float h = 4.08-0.311*max(0.0,abs(x)-0.74);
                best = box(o,inv,vec3(x,h,-1.094),vec3(0.067,0.292,0.125),11.0,h,best);
                best = box(o,inv,vec3(x,h+0.263,-1.094),vec3(0.087,0.061,0.153),11.0,h,best);
            }
        }
    }
    return best;
}
// Parabolic rise along the ridge and a sweep across the eave.
// Clip the tiled sheet analytically at its top, underside and verge.
vec4 eave(vec3 o,vec3 d,vec3 inv,float edge,float level,float pitch,float upturn,vec4 hit) {
    vec3 bound = slabs(o,inv,vec3(edge+1.42,level+1.25,0.0),vec3(1.42,1.62,3.0));
    if (bound.y<=max(0.0,bound.x) || bound.x>=hit.x) { return hit; }
    float s = max(bound.x,0.0);
    vec3 p = o+s*d;
    float x = p.x-edge;
    float slope = 0.151*pitch;
    float a = -(upturn*sq(d.z)+slope*sq(d.x));
    float b = d.y-pitch*(0.57+0.302*x)*d.x-2.0*upturn*p.z*d.z;
    float c = p.y-level-pitch*0.57*x-slope*x*x-upturn*sq(p.z);
    float t = 129.0;
    float face = bound.z;
    if (c > -0.126 && c<0.0) { t = s; }
    for (int j = 0; j<2; j++) {
        float q = c+0.126*float(j);
        float disc = b*b-4.0*a*q;
        if (disc<0.0) { continue; }
        float root = (-b+sqrt(disc))/(2.0*a);
        float farRoot = (-b-sqrt(disc))/(2.0*a);
        if (root<0.0) { root = farRoot; }
        if (root>=0.0 && s+root<t) { t = s+root; face = 2.0-4.0*float(j); }
    }
    if (t<min(hit.x,bound.y)) { return vec4(t,6.0,face,edge); }
    return hit;
}
vec4 front(vec3 o,vec3 d,vec3 inv,float index,float side,vec4 hit) {
    float id = style(index,side);
    float roof = upperFloor(index,side);
    float edge = 3.821+0.366*id;
    float wall = 4.964+0.691*id;
    vec4 best = box(o,inv,vec3(wall+1.97,2.36,0.0),vec3(1.97,1.291,3.0),3.0,id,hit);
    best = box(o,inv,vec3(edge+1.622,0.617,0.0),vec3(1.49,0.711,3.0),1.0,id,best);
    best = box(o,inv,vec3(edge+0.82,1.264,0.0),vec3(0.901,0.134,3.0),2.0,id,best);
    float gap = deck(index);
    float offset = 0.419*(0.91+side);
    float u = 3.0-(0.78+0.5*offset)*gap;
    best = box(o,inv,vec3(edge,1.943,(0.78+0.5*offset)*gap),vec3(0.067,0.063,u),2.0,id,best);
    best = box(o,inv,vec3(edge,1.461,(0.78+0.5*offset)*gap),vec3(0.067,0.063,u),2.0,id,best);
    best = box(o,inv,vec3(edge+0.719,3.522,0.0),vec3(0.797,0.121,3.0),2.0,id,best);
    best = eave(o,d,inv,edge-0.52,3.63,0.389,0.019+0.017*id,best);
    float floorH = roof-3.691;
    float upperX = edge+0.367+0.582*id;
    best = box(o,inv,vec3(upperX+1.64,3.691+0.5*floorH,0.0),vec3(1.64,0.5*floorH,3.0),4.0,id,best);
    best = box(o,inv,vec3(upperX+1.54,roof+0.141,0.0),vec3(1.54,0.327,3.0),5.0,id,best);
    // Firebreaks wrap up under the high end tiles.
    best = box(o,inv,vec3(upperX+1.031,roof+0.516,0.0),vec3(0.947,0.336,3.0),5.0,id,best);
    best = box(o,inv,vec3(upperX+0.089,roof+0.117,-2.943),vec3(0.221,0.837,0.057),5.0,id,best);
    best = box(o,inv,vec3(upperX+0.911,roof+1.078,-2.949),vec3(0.716,0.389,0.051),5.0,id,best);
    best = eave(o,d,inv,upperX-0.79,roof+0.092,0.574,0.043+0.029*id,best);
    for (int j = 0; j<5; j++) {
        float z = -2.811+1.4055*float(j);
        best = box(o,inv,vec3(edge,2.46,z),vec3(0.076,1.241,0.081),2.0,id,best);
        best = box(o,inv,vec3(edge,3.438,z),vec3(0.224,0.071,0.141),2.0,id,best);
        best = box(o,inv,vec3(edge,3.301,z),vec3(0.101,0.077,0.188),2.0,id,best);
        best = box(o,inv,vec3(upperX,3.826+0.5*floorH,z),vec3(0.082,0.5*floorH,0.087),2.0,id,best);
        if (gap<0.5 || j>1) {
            best = box(o,inv,vec3(edge,0.611,z),vec3(0.094,0.751,0.106),2.0,id,best);
        }
    }
    best = box(o,inv,vec3(edge-0.017,1.677,(0.78+0.5*offset)*gap),vec3(0.036,0.027,u),2.0,id,best);
    float railT = (edge-o.x)*inv.x;
    if (railT>0.0 && railT<best.x+0.51) {
        vec3 p = o+railT*d;
        if (p.y>1.37 && p.y<2.01 && p.z> -3.0+(1.56+offset)*gap && p.z<3.0) {
            float bar = clamp(floor(p.z*5.0),-15.0,14.0);
            best = box(o,inv,vec3(edge,1.711,(bar+0.5)/5.0),vec3(0.029,0.222,0.024),2.0,id,best);
        }
    }
    if (gap>0.0) {
        best = box(o,inv,vec3(edge-0.461,0.631,-0.387+offset),vec3(0.567,0.716,0.311),1.0,id,best);
        for (int j = 0; j<9; j++) {
            float k = float(j);
            float h = 0.123+k*0.151;
            best = box(o,inv,vec3(edge-0.464,h*0.5,-2.804+0.244*k+offset),vec3(0.578,0.5*h+0.023,0.137),7.0,id,best);
        }
    }
    return best;
}
// Coordinates, swaying supports and emission all use the same lantern index.
vec3 pendant(float index,float side,float code) {
    float level = floor(code*0.25);
    float nz = code-4.0*level;
    float z = -2.19+1.46*nz;
    float id = style(index,side);
    float t = phase()+side+bayType(index)*7.39+1.577*code;
    float x = 3.472+0.366*id;
    float h = 3.069+0.022*sq(z)-0.041*cos(2.0*t);
    if (level>0.0) {
        x = 3.69+0.937*id;
        h = upperFloor(index,side)-0.369+0.041*sq(z)-0.437*(level-1.0);
    }
    return vec3(x+0.046*sin(t),h,z+0.044*cos(t));
}
float strings(float index,float side) {
    float row = bayType(index);
    if (row==2.0) { return 0.0; }
    if ((row==1.0 && side<0.0) || (row==3.0 && side>0.0) || (row==0.0 && side>0.0)) { return 16.0; }
    return 4.0;
}
vec4 lanternHit(vec3 o,vec3 d,vec3 inv,float index,float side,vec4 bg) {
    vec4 hit = bg;
    float count = strings(index,side);
    for (int i = 0; i<16; i++) {
        float code = float(i);
        if (code>=count) { break; }
        vec3 c = pendant(index,side,code);
        float z = (c.z-o.z)*inv.z;
        if (z< -0.43 || z>hit.x+0.43) { continue; }
        vec3 q = o+d*z-c;
        if (abs(q.x)>0.51 || abs(q.y)>0.841) { continue; }
        float r = 0.184-0.057*step(3.9,code);
        float dist = ellipse(o-c,d,vec3(r,r*0.844,r)).x;
        if (dist>0.0 && dist<hit.x) { hit = vec4(dist,20.0,0.0,code); }
        hit = box(o,inv,c+vec3(0.0,r+0.201,0.0),vec3(0.005,0.258,0.005),22.0,code,hit);
        if (i<4) {
            hit = box(o,inv,c-vec3(0.0,0.159,0.0),vec3(0.026,0.022,0.026),21.0,code,hit);
            vec3 local = o-c;
            float shear = 0.204*sin(phase()+code*6.21+side);
            vec3 axis = vec3(local.x+shear*local.y,local.y,local.z);
            vec3 ray = vec3(d.x+shear*d.y,d.y,d.z);
            hit = box(axis,safeInv(ray),vec3(0.0,-0.231,0.0),vec3(0.012,0.098,0.012),21.0,code,hit);
        }
    }
    return hit;
}
vec4 wharf(vec3 o,vec3 d,vec3 inv,vec4 bg) {
    vec4 best = box(o,inv,vec3(5.551,1.219,0.0),vec3(1.436,1.329,3.0),1.0,0.53,bg);
    best = box(o,inv,vec3(6.073,2.69,0.0),vec3(1.064,2.97,3.0),5.0,0.32,best);
    for (int j = 0; j<3; j++) {
        float k = float(j);
        float h = 5.88+0.501*k;
        float span = 2.966-0.937*k;
        best = box(o,inv,vec3(6.103,h,0.0),vec3(1.091,0.321,span),5.0,0.41,best);
        best = box(o,inv,vec3(5.311,h+0.28,0.0),vec3(0.461,0.071,span+0.03),6.0,4.85,best);
    }
    best = box(o,inv,vec3(5.017,3.218,0.0),vec3(0.076,0.103,3.0),2.0,0.21,best);
    for (int j = -1; j<=1; j++) {
        best = box(o,inv,vec3(5.011,4.489,float(j)*1.711),vec3(0.079,1.181,0.091),2.0,0.52,best);
    }
    return best;
}
// A willow rooted in the back corner of the bridge approach.
// Slant the bole over the water and break its crown into irregular sprays.
vec4 willow(vec3 o,vec3 d,vec3 inv,vec4 hit) {
    vec3 center = vec3(3.71,4.631,1.943);
    vec3 band = slabs(o,inv,center,vec3(1.536,1.654,0.994));
    vec3 trunk = vec3(o.x-4.271+0.217*(o.y-2.479),o.y-3.641,o.z-1.939);
    vec3 axis = vec3(d.x+0.217*d.y,d.y,d.z);
    vec4 h = box(trunk,safeInv(axis),vec3(0.0),vec3(0.086,1.17,0.089),42.0,0.0,hit);
    if (band.x>=min(band.y,h.x)) { return h; }
    for (int i = 0; i<34; i++) {
        float k = float(i);
        float theta = k*2.397;
        float id = hashCell(vec2(17.0,k));
        float r = (0.197+0.724*id);
        vec3 spray = center+vec3(r*cos(theta)+0.052*sin(phase()+k),(0.651*sin(k*3.37)+0.321*cos(theta))*r,0.521*sin(theta));
        vec3 size = vec3(0.503-0.22*id,0.341+0.233*id,0.391);
        vec2 span = ellipse(o-spray,d,size);
        if (span.x>=h.x) { continue; }
        vec3 local = (o+d*span.x-spray)/size;
        float leaves = noise2(local.xy*vec2(13.133,9.711)+vec2(k,local.z*5.41));
        float clump = noise2(local.xz*3.41+vec2(local.y,k));
        if (0.71*clump+leaves>0.614+0.083*abs(local.y)) { h = vec4(span.x,41.0,leaves,clump); }
    }
    return h;
}
// Flare the gunwales and cut the bow and stern back at the chine.
vec4 bow(vec3 o,vec3 d,vec3 inv,float upper,vec4 bg) {
    vec3 band = slabs(o,inv,vec3(0.0,0.144+0.204*upper,0.0),vec3(0.741,0.191-0.144*upper,2.181+0.048*upper));
    float a = band.x;
    float b = min(bg.x,band.y);
    float side = band.z;
    if (b<=max(0.0,a)) { return bg; }
    for (int i = 0; i<6; i++) {
        float sx = 2.0*float(i%2)-1.0;
        float sz = (float(i/2)-1.0)*0.324;
        float h = 0.513+upper*0.054+abs(sz)*1.021-sx*o.x-sz*o.z+0.42*o.y;
        float slope = sx*d.x+sz*d.z-0.42*d.y;
        if (abs(slope)<0.0000001) {
            if (h<0.0) { return bg; }
        } else if (slope>0.0) { b = min(b,h/slope); }
        else if (h/slope>a) { a = h/slope; side = sx; }
    }
    if (a>0.0 && a<b) { return vec4(a,30.0+upper,side,0.0); }
    return bg;
}
vec3 berth(float side) {
    return vec3(3.151+0.057*sin(phase()+side),0.033*sin(2.0*phase()+side),0.044-1.16*side);
}
vec3 hullScale(float side) {
    return vec3(1.517+side*0.091,1.269,1.279);
}
vec4 skiff(vec3 o,vec3 ray,vec3 rcp,float side,vec4 bg) {
    vec3 scale = hullScale(side);
    vec3 q = (o-berth(side))*scale;
    vec3 d = ray*scale;
    vec3 inv = rcp/scale;
    vec4 h = bow(q,d,inv,0.0,bg);
    h = bow(q,d,inv,1.0,h);
    for (int i = 0; i<3; i++) {
        float z = 1.11*float(i)-0.896;
        h = box(q,inv,vec3(-0.552,0.69,z),vec3(0.031,0.387,0.037),30.0,0.0,h);
        h = box(q,inv,vec3(0.552,0.69,z),vec3(0.031,0.387,0.037),30.0,0.0,h);
        h = box(q,inv,vec3(0.0,0.541,z),vec3(0.54,0.061,0.144),31.0,0.0,h);
        h = box(q,inv,vec3(0.0,1.424,z),vec3(0.31,0.031,0.048),30.0,0.0,h);
    }
    for (int j = 0; j<2; j++) {
        float k = 2.0*float(j)-1.0;
        h = box(q,inv,vec3(k*0.629,0.441,0.0),vec3(0.046,0.091,1.104),30.0,0.0,h);
        h = box(q,inv,vec3(k*0.623,0.889,0.216),vec3(0.04,0.061,1.44),30.0,0.0,h);
        h = box(q,inv,vec3(k*0.511,0.517,-1.257),vec3(0.047,0.134,0.039),30.0,0.0,h);
    }
    vec3 local = q-vec3(-0.209,1.241,-0.897);
    float lampT = ellipse(local,d,vec3(0.047,0.073,0.047)).x;
    if (lampT>0.0 && lampT<h.x) { h = vec4(lampT,33.0,0.0,0.0); }
    h = box(q,inv,vec3(-0.209,1.374,-0.897),vec3(0.006,0.099,0.006),30.0,0.0,h);
    vec3 deckBand = slabs(q,inv,vec3(0.0,1.031,0.206),vec3(0.722,0.639,1.481));
    if (deckBand.x<min(deckBand.y,h.x)) {
        vec3 a = q-vec3(0.0,0.486,0.0);
        vec2 outer = ellipse(a,d,vec3(0.714,1.098,1211.0));
        vec2 inner = ellipse(a,d,vec3(0.664,1.053,1211.0));
        float dist = max(deckBand.x,outer.x);
        if (dist>inner.x && dist<inner.y) { dist = inner.y; }
        if (dist>0.0 && dist<min(h.x,min(outer.y,deckBand.y))) { h = vec4(dist,32.0,2.0,0.0); }
    }
    return h;
}
vec4 trace(vec3 ro,vec3 rd,float limit) {
    vec3 inv = safeInv(rd);
    vec4 hit = bridge(ro,rd,inv,vec4(limit,0.0,0.0,0.0));
    float first = moduleAt(ro.z);
    for (int j = 0; j<15; j++) {
        float index = first+float(j);
        float center = bayCenter(index);
        float a = max(0.0,(center-3.0-ro.z)*inv.z);
        if (a>=hit.x) { break; }
        float b = min(hit.x,(center+3.0-ro.z)*inv.z);
        vec2 u = ro.xy+rd.xy*a;
        vec2 v = ro.xy+rd.xy*b;
        if (min(u.y,v.y)>11.93) { break; }
        float reach = 2.871;
        float row = bayType(index);
        if (row==3.0) { reach = 1.81; }
        if (row==2.0) { reach = 2.03; }
        for (int k = 0; k<2; k++) {
            float side = float(k)*2.0-1.0;
            if (max(side*u.x,side*v.x)<reach) { continue; }
            vec3 o = vec3(side*ro.x,ro.y,ro.z-center);
            vec3 d = vec3(side*rd.x,rd.y,rd.z);
            vec3 r = vec3(side*inv.x,inv.y,inv.z);
            if (row==3.0 && min(u.y,v.y)<1.76) { hit = skiff(o,d,r,side,hit); }
            if (row==2.0) {
                hit = wharf(o,d,r,hit);
                if (side>0.0) { hit = willow(o,d,r,hit); }
            } else {
                hit = front(o,d,r,index,side,hit);
                if (max(u.y,v.y)>2.27) { hit = lanternHit(o,d,r,index,side,hit); }
            }
        }
    }
    return hit;
}
float paperColor(float index,float side,float code) {
    float n = hashCell(vec2(bayType(index)*17.0+code,side));
    return step(0.826,n);
}
float flicker(float index,float side,float code) {
    return (0.23+1.04*lanterns)*(0.944+0.056*sin(2.0*phase()+bayType(index)*1.9+code*1.4+side));
}
vec3 lamp(vec3 q,vec3 n,float index,float side) {
    if (strings(index,side)<1.0) { return vec3(0.0); }
    float j = clamp(floor(q.z/1.46+2.0),0.0,3.0);
    vec3 c = pendant(index,side,j);
    if (q.y>4.313 && strings(index,side)>4.0) {
        j += 8.0;
        c = pendant(index,side,j);
    }
    vec3 toLight = c-q;
    float dist = dot(toLight,toLight);
    float diff = 0.16+0.84*sat(dot(n,toLight)/sqrt(max(0.001,dist)));
    vec3 light = mix(vec3(1.82,0.416,0.087),vec3(1.921,0.967,0.219),paperColor(index,side,j));
    return light*diff*flicker(index,side,j)/(0.316+1.311*dist);
}
vec3 timber(vec3 p,vec3 q,vec3 n,float material,float id,float index,float side) {
    vec2 st = q.zy;
    if (abs(n.z)>0.5) { st = q.xy; }
    if (abs(n.y)>0.5) { st = q.zx; }
    float pulp = fbm(st*vec2(8.1,1.86));
    float fibre = noise2(vec2(st.x*81.0+1.8*pulp,st.y*9.9));
    float worn = noise2(st*41.0);
    vec3 timberCol = vec3(0.139,0.083,0.051)*(0.31+0.781*pulp+0.4*fibre);
    vec3 ambient = vec3(0.092,0.15,0.211)*(0.35+0.721*twilight);
    vec3 light = lamp(q,n,index,side);
    vec3 lit = ambient+0.66*light;
    if (material==6.0) {
        float line = sin(q.z*38.616+0.08);
        float roll = sq(0.5+0.5*line);
        float top = sat(n.y);
        float sheen = 0.076+0.24*sat(1.39*roll-0.81)*(0.47+0.71*fibre);
        float joints = smoothstep(0.081,0.19,abs(fract(q.x*3.41)-0.51));
        vec3 tile = vec3(0.056,0.071,0.098)*(0.41+roll+0.56*pulp);
        return tile*(vec3(0.113)+lit+vec3(1.61*sheen*top))*(0.64+0.36*joints);
    }
    if (material==5.0) {
        float cloud = fbm(st*1.71);
        float weather = fbm(st*vec2(8.11,1.31));
        float chalk = 0.61+0.42*cloud+0.21*fibre-0.4*smoothstep(0.47,0.79,weather);
        return vec3(0.416,0.454,0.471)*chalk*(ambient+0.14*light);
    }
    if (material==2.0) {
        float scuff = 0.12*pow(worn,3.0);
        float joinery = smoothstep(0.006,0.013,abs(centerAt(st.y,0.113)));
        float handrail = exp(-sq(14.0*(q.y-1.871)));
        vec3 varnish = vec3(0.033,0.049,0.061)*(0.69*sat(n.y)+0.53*handrail);
        float rail = exp(-sq((p.y-1.69)*5.7));
        varnish *= 0.21+0.79*rail;
        vec3 highlight = vec3(0.171,0.091,0.043)*sq(sat(0.5+0.43*n.z))*rail*fibre;
        return (timberCol+vec3(scuff))*lit*(0.73+0.23*n.y)*(0.63+0.37*joinery)+varnish+highlight;
    }
    float sill = 1.971;
    float cap = 3.294;
    if (material==4.0) { sill = 4.411; cap = upperFloor(index,side)-0.131; }
    float u = q.z+3.0;
    float v = (q.y-sill)/(cap-sill);
    float panel = abs(centerAt(u-0.75,1.5));
    float board = abs(centerAt(u,0.1875));
    float seam = abs(centerAt(q.y-sill,0.239));
    float trim = min(abs(q.y-sill),abs(q.y-cap));
    vec3 facade = timberCol*lit*(0.59+0.29*smoothstep(0.0,0.017,board));
    if (panel<0.619 && v>0.0 && v<1.0) {
        float margin = min(board-0.014,seam-0.011);
        float diamond = abs(centerAt(q.y+panel*0.731,0.239));
        if (v>0.719) { margin = min(margin,diamond-0.014); }
        if (v<0.24 || v>0.796) {
            float frame = max(abs(centerAt(u,0.1875))*1.97,abs(centerAt(q.y-sill,0.239))*1.51);
            margin = min(margin,abs(frame-0.107)-0.014);
        }
        float pane = smoothstep(-0.006,0.006,margin);
        float gold = hashCell(vec2(41.0*bayType(index)+floor(u/1.5),side*material));
        float lampOn = smoothstep(0.624,0.941,gold+0.086*id);
        vec3 glass = vec3(0.017,0.027,0.039)*(0.27+0.29*pulp);
        vec3 warm = vec3(1.29,0.413,0.068)*windows*lampOn*(0.124+0.15*fibre+0.871*sq(v)+0.613*sq(sin(6.13*panel))*smoothstep(0.49,0.91,v));
        glass += warm*sq(sat(1.11-panel*0.91));
        facade = mix(facade*0.71,glass,pane);
    }
    if (trim<0.064 || panel>0.641) { facade = timberCol*lit*(0.49+0.32*step(0.041,trim)); }
    return facade;
}
vec3 masonry(vec3 p,vec3 q,vec3 n,float material,float face) {
    float vaultDist = bridgeZ(p.z);
    float radius = length(p.xy+vec2(0.0,0.12));
    float angle = atan(p.x,p.y+0.12);
    vec2 coord = q.zy;
    if (abs(n.y)>0.5) { coord = q.xz; }
    if (abs(n.z)>0.5 || material>=10.0) { coord = p.xy; }
    float course = 0.292;
    float block = 0.653;
    float trim = 0.0;
    if (material==10.0) {
        float lip = p.y+0.311*max(0.0,abs(p.x)-0.741);
        if (radius<3.547) {
            coord = vec2(angle*3.07,radius-2.941);
            if (face==4.0) { coord = vec2(angle*3.07,vaultDist); }
            block = 0.269;
            course = 0.51;
            trim = 0.41*(1.0-smoothstep(0.01,0.061,abs(radius-3.446)));
        }
        if (lip>3.686) {
            coord = vec2(p.x,lip-3.686);
            course = 0.206;
            trim = 0.19*smoothstep(3.89,4.07,lip);
        }
    }
    float rough = fbm(coord*6.53);
    float chip = noise2(coord*97.0);
    vec2 grid = coord/vec2(block,course)+vec2(0.074*(rough-0.46)+0.011*(chip-0.54));
    grid += vec2(0.5*floor(grid.y),0.0);
    vec2 cell = floor(grid);
    float tone = hashCell(cell);
    if (material==7.0) { tone *= 0.43; }
    vec2 rim = min(fract(grid),vec2(1.0)-fract(grid))*vec2(block,course);
    float bed = min(rim.x,rim.y);
    float seam = 0.191+0.813*smoothstep(0.002,0.016,bed);
    vec3 stone = mix(vec3(0.142,0.109,0.084),vec3(0.407,0.267,0.174),tone);
    stone *= seam*(0.54+0.53*rough+0.31*chip);
    float damp = smoothstep(0.014,0.513,p.y+0.211*rough);
    stone *= 0.38+0.62*damp;
    float moss = smoothstep(0.557,0.776,rough+0.189*chip+0.219*(1.0-seam))*(1.0-smoothstep(0.046,1.61,p.y));
    stone = mix(stone,stone*vec3(0.213,0.589,0.191),moss);
    vec3 dusk = vec3(0.164,0.216,0.314)*(0.39+0.81*twilight)*(0.73+0.42*n.y);
    float light = exp(-sq((abs(p.x)-2.69)*0.917)-sq(vaultDist*0.63));
    if (face==4.0) { light += 0.72*exp(-sq(vaultDist)); }
    vec3 tungsten = vec3(1.691,0.697,0.137)*light*lanterns/(0.67+0.77*p.y*p.y);
    if (material==7.0) { tungsten += vec3(0.31,0.12,0.047)*lanterns; }
    float stain = fbm(coord*vec2(9.17,2.71));
    stone *= 0.47+0.79*stain;
    if (material==10.0 || material==11.0) {
        float edge = p.y+0.311*max(0.0,abs(p.x)-0.74);
        float wash = exp(-sq(8.79*(edge-3.734)));
        if (material==10.0) {
            wash += exp(-sq(17.0*(radius-3.511))*(1.0-smoothstep(0.21,3.01,p.y)));
            float opening = sq(sat(1.0-0.441*abs(vaultDist)));
            tungsten += vec3(1.141,0.477,0.079)*opening*sat(1.5-p.y);
        }
        tungsten += vec3(0.56,0.311,0.059)*wash*lanterns*sq(0.413+0.59*stain);
    }
    float shelter = 1.0-0.61*smoothstep(0.86,1.29,p.y)*(1.0-smoothstep(1.27,1.54,p.y))*step(material,1.01);
    return stone*(dusk+tungsten)*(1.0+trim)*shelter;
}
vec3 lanternShade(vec3 q,vec3 rd,float index,float side,float code,float material) {
    if (material==22.0) { return vec3(0.023,0.009,0.001); }
    vec3 local = q-pendant(index,side,code);
    float r = 0.184-0.057*step(3.9,code);
    vec3 p = local/vec3(r,r*0.844,r);
    float power = flicker(index,side,code);
    if (material==21.0) {
        float thread = sq(sin(394.1*(local.x+0.4*local.z)));
        return mix(vec3(0.791,0.083,0.011),vec3(1.61,0.779,0.081),smoothstep(-0.284,-0.117,local.y))*(0.51+0.34*thread)*power;
    }
    float rib = 0.291+0.709*smoothstep(-0.929,-0.263,cos(atan(p.z,p.x)*16.0));
    float silk = 0.91+0.09*sq(sin(p.y*93.0));
    float facing = sat(dot(normalize(p),-rd));
    float heart = exp(-sq((p.y+0.131)*2.23))*sq(facing);
    float gold = paperColor(index,side,code);
    vec3 ruby = mix(vec3(0.743,0.0061,0.007),vec3(3.71,0.331,0.041),heart);
    vec3 amber = mix(vec3(1.41,0.301,0.036),vec3(3.91,1.38,0.221),heart);
    vec3 light = mix(ruby,amber,gold)*power*rib*silk*(0.541+0.671*facing);
    light += vec3(0.784,0.317,0.031)*exp(-sq((abs(p.y)-0.76)*18.0));
    return mix(light,vec3(0.027,0.007,0.002),smoothstep(0.791,0.876,abs(p.y)));
}
vec3 shade(vec3 p,vec3 rd,vec4 hit) {
    float index = moduleAt(p.z);
    float side = sideOf(p.x);
    vec3 q = vec3(abs(p.x),p.y,p.z-bayCenter(index));
    vec3 n = norm(hit.z);
    float mat = hit.y;
    if (mat==1.0 || mat==7.0 || mat==10.0 || mat==11.0) { return masonry(p,q,n,mat,hit.z); }
    if (mat==41.0) { return vec3(0.012,0.017,0.014)*sq(0.21+hit.z+0.57*hit.w)*smoothstep(2.791,5.313,q.y); }
    if (mat==42.0) { return vec3(0.037,0.019,0.013); }
    if (mat<=6.0) { return timber(p,q,n,mat,hit.w,index,side); }
    if (mat<=22.0) { return lanternShade(q,vec3(rd.x*side,rd.y,rd.z),index,side,hit.w,mat); }
    vec3 boat = (q-berth(side))*hullScale(side);
    if (mat==33.0) { return vec3(2.331,0.53,0.061)*lanterns; }
    float grain = fbm(vec2(boat.z*2.93,37.0*boat.y+2.4*boat.x));
    float board = 0.47+0.53*smoothstep(0.006,0.021,abs(centerAt(boat.y,0.101)));
    vec3 hull = vec3(0.074,0.039,0.017)*(0.24+0.87*grain)*board;
    float diag = length(boat-vec3(-0.209,1.241,-0.897));
    vec3 lampTint = vec3(1.42,0.471,0.061)*lanterns/(0.79+sq(2.61*diag));
    if (mat==32.0) {
        float strip = 0.47+0.67*smoothstep(0.011,0.023,abs(centerAt(boat.z,0.211)));
        hull = vec3(0.014,0.023,0.033)*(0.41+0.71*grain)*strip*(0.631+0.36*sq(sin(171.0*boat.z)));
    }
    if (mat==32.0 && abs(boat.z+1.241)<0.061) { hull *= vec3(0.51,0.29,0.21); }
    return hull*(vec3(0.41+0.291*n.y)+lampTint);
}
vec3 dusk(vec3 rd) {
    float t = phase();
    vec3 p = rd*1.237+vec3(0.21*cos(t),0.0,0.17*sin(t));
    vec2 low = volumeAt(p);
    vec2 high = volumeAt(3.64*p+vec3(0.37*low.x));
    float veil = smoothstep(0.317,0.761,0.681*low.x+0.319*high.x);
    vec3 sky = mix(vec3(0.123,0.217,0.367),vec3(0.016,0.071,0.181),sat(1.71*rd.y));
    sky += vec3(0.079,0.079,0.093)*veil*(0.71+0.27*high.x-0.047*low.y);
    return sky*(0.31+0.794*twilight);
}
vec3 humidAir(vec3 o,vec3 d,float depth,vec3 bg) {
    float range = min(depth,72.0);
    float weight = 1.0-exp(-sq(range*(0.009+0.017*mist)));
    vec3 horizon = vec3(0.102,0.148,0.214)*(0.59+0.56*twilight);
    vec3 base = mix(bg,horizon,weight);
    float stepT = min(range,31.0)/8.0;
    vec3 light = vec3(0.0);
    float trans = 1.0;
    for (int k = 0; k<8; k++) {
        vec3 p = o+d*(float(k)+0.51)*stepT;
        if (p.y>3.71) { break; }
        float local = bridgeZ(p.z);
        float bank = exp(-sq((abs(p.x)-3.31)*1.31));
        float shaft = exp(-sq(local*0.221));
        vec3 coord = vec3(p.x*0.21+fract(time),p.y*0.261,p.z/12.0);
        vec2 v = volumeAt(coord);
        vec2 curl = volumeAt(3.0*coord+vec3(0.47*v.x));
        float haze = smoothstep(0.411,0.726,v.x+0.71*(curl.x-0.52))*exp(-sq((p.y-0.601-1.147*(curl.x-0.51))*1.329));
        float dens = haze*(0.013+0.161*shaft+0.118*bank);
        float opacity = 1.0-exp(-stepT*dens*mist);
        vec3 scatter = vec3(0.189,0.214,0.281)*twilight+vec3(0.471,0.199,0.077)*(bank+0.37*shaft)*lanterns;
        light += trans*opacity*scatter;
        trans *= 1.0-opacity;
    }
    return base*trans+light;
}
vec3 scenery(vec3 o,vec3 rd,vec4 hit) {
    vec3 rgb = vec3(0.0);
    if (hit.y<0.5) {
        rgb = dusk(rd);
        if (rd.y>0.069) { return rgb; }
    } else {
        rgb = shade(o+hit.x*rd,rd,hit);
    }
    return humidAir(o,rd,hit.x,rgb);
}
vec3 sampan(vec3 eye,vec3 rd,vec3 bg) {
    float t = phase();
    vec2 v = turn(rd.xy,0.029*sin(t+0.5));
    if (v.y> -0.27) { return bg; }
    vec3 d = vec3(v,rd.z);
    vec3 inv = safeInv(d);
    vec3 o = vec3(0.0,0.911+0.031*sin(2.0*t),0.0);
    vec4 hit = vec4(8.0,0.0,0.0,0.0);
    // Taper the planked bow and sweep the rails toward the stem.
    vec3 dx = vec3(abs(d.x)+0.241*d.z,d.y,d.z);
    vec3 rail = safeInv(dx);
    hit = box(o,rail,vec3(0.0,0.031,1.29),vec3(0.947,0.054,0.712),1.0,0.0,hit);
    hit = box(o,inv,vec3(0.0,0.105,1.981),vec3(0.513,0.058,0.063),2.0,0.0,hit);
    hit = box(o,rail,vec3(0.945,0.081,1.29),vec3(0.051,0.093,0.767),2.0,0.0,hit);
    hit = box(o,inv,vec3(0.0,0.097,1.29),vec3(0.009,0.021,0.718),3.0,0.0,hit);
    if (hit.y==0.0) { return bg; }
    vec3 p = o+d*hit.x;
    vec3 n = norm(hit.z);
    float grain = fbm(vec2(p.x*15.0,p.z*71.0));
    float line = 0.43+0.57*smoothstep(0.001,0.009,abs(centerAt(p.z,0.194)));
    vec3 wood = vec3(0.066,0.034,0.021)*(0.27+0.89*grain)*line;
    if (hit.y>1.5) { wood = vec3(0.048,0.026,0.011)*(0.51+grain); }
    float wet = sat(n.y)*sat(0.249+0.79*grain);
    float sheen = exp(-sq(93.0*(abs(p.x)+0.241*p.z-0.916)));
    wood += vec3(0.197,0.073,0.031)*sheen*lanterns*sat(n.y);
    if (hit.y==2.0) {
        float spike = length(vec2(abs(p.x)-0.945+0.241*p.z,centerAt(p.z-1.914,0.343)));
        if (spike<0.021) { wood = vec3(0.039,0.037,0.028)*(0.21+0.841*smoothstep(0.0,0.02,spike)); }
    }
    if (hit.y==3.0) { wood *= 1.01+0.59*sin(319.1*(p.x+p.z)); }
    return wood*(0.61+0.29*n.y)+vec3(0.043,0.059,0.086)*sq(wet)*twilight;
}
// Broaden each reflected lantern by the unresolved capillary
// slope. Evaluate the same hanging position and reject occluded lights.
vec3 glints(vec3 p,vec3 rd,float limit) {
    float first = moduleAt(p.z);
    float side = sideOf(rd.x);
    vec3 sum = vec3(0.0);
    for (int j = 0; j<5; j++) {
        float index = first+float(j);
        float center = bayCenter(index);
        if (center-p.z-3.0>min(24.0,limit+1.2)*rd.z) { break; }
        if (bayType(index)==2.0) { continue; }
        float x = 3.472+0.366*style(index,side);
        float d = side*(p.x+rd.x*(center-p.z)/rd.z)-x;
        if (abs(d)>1.34+abs(3.0*rd.x/rd.z)) { continue; }
        for (int k = 0; k<4; k++) {
            float code = float(k);
            vec3 l = pendant(index,side,code);
            vec3 axis = vec3(side*l.x,l.y,center+l.z)-p;
            float dist = length(axis);
            if (dist>limit+1.17 || axis.z<0.1) { continue; }
            vec3 dif = rd-axis/dist;
            float power = exp(-sq(40.0*dif.x)-sq(18.1*dif.y)-sq(26.1*dif.z));
            vec3 rgb = mix(vec3(3.16,0.369,0.053),vec3(3.16,1.094,0.131),paperColor(index,side,code));
            sum += rgb*(flicker(index,side,code)*power/(1.0+0.005*sq(dist)));
        }
    }
    return sum;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec3 waves = water(eye,ray);
    vec4 hit = trace(eye,ray,min(79.0,waves.x));
    vec3 col = vec3(0.0);
    if (hit.y==0.0 && waves.x<79.0) {
        vec3 p = eye+ray*waves.x;
        vec3 normal = normalize(vec3(-waves.y,1.0,-waves.z));
        vec3 rd = reflect(ray,normal);
        rd = normalize(vec3(rd.x,max(0.012,rd.y),rd.z));
        vec4 echo = trace(p,rd,78.0);
        vec3 light = scenery(p,rd,echo);
        light += 0.469*glints(p,rd,echo.x);
        float fresnel = 0.177+0.771*pow(1.0-sat(dot(normal,-ray)),3.71);
        vec3 deep = vec3(0.006,0.013,0.016)*(0.67+0.51*twilight);
        col = humidAir(eye,ray,waves.x,mix(deep,light,fresnel));
    } else { col = scenery(eye,ray,hit); }
    return vec4(max(vec3(0.0),sampan(eye,ray,col)),1.0);
}

void main() { fragColor = draw(v_texCoord); }
